"""Création des comptes : universités (avec portefeuille blockchain), entreprises, étudiants."""
from __future__ import annotations

import re
import secrets

from fastapi import HTTPException
from sqlmodel import Session, select

from . import config, mailer, wallets
from .auth import hash_password
from .chain import get_chain
from .models import User

EMAIL_RE = re.compile(r"^[a-z0-9._%+\-]+@[a-z0-9\-]+(\.[a-z0-9\-]+)*\.[a-z]{2,}$")


def domain_accepts_mail(domain: str) -> bool:
    """Vrai si le domaine existe et peut recevoir des e-mails (enregistrement MX, sinon A).
    En cas de panne DNS, on ne bloque pas la création."""
    try:
        import dns.exception
        import dns.resolver
    except ImportError:
        return True
    resolver = dns.resolver.Resolver()
    resolver.lifetime = 4
    for rtype in ("MX", "A"):
        try:
            resolver.resolve(domain, rtype)
            return True
        except dns.resolver.NXDOMAIN:
            return False
        except dns.resolver.NoAnswer:
            continue
        except dns.exception.DNSException:
            return True
    return False


def _check_email(session: Session, email: str) -> str:
    email = email.strip().lower()
    if not EMAIL_RE.match(email):
        raise HTTPException(400, "Adresse e-mail non correcte")
    # les identifiants partent par e-mail : on refuse un domaine qui ne peut pas les recevoir
    if mailer.enabled() and not domain_accepts_mail(email.split("@", 1)[1]):
        raise HTTPException(400, f"Adresse e-mail non correcte : le domaine « {email.split('@', 1)[1]} » ne reçoit pas d'e-mails")
    if session.exec(select(User).where(User.email == email)).first():
        raise HTTPException(409, "Un compte existe déjà avec cet e-mail")
    return email


def initial_password(password: str | None) -> str:
    """Mot de passe du nouveau compte : celui saisi, sinon un mot de passe aléatoire envoyé par e-mail
    (ou le mot de passe de démonstration quand les e-mails ne sont pas configurés)."""
    if password:
        return password
    if mailer.enabled():
        alphabet = "abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789"
        return "".join(secrets.choice(alphabet) for _ in range(10))
    return config.DEFAULT_NEW_PASSWORD


def welcome(user: User, password: str) -> bool:
    """Envoie les identifiants au nouveau compte. Retourne True si un e-mail est parti."""
    return mailer.send_credentials(user.contact_email or user.email, user.full_name, user.role, user.email, password)


def issuer_key(uni: User) -> str | None:
    """Clé privée déchiffrée de l'université (None = clé par défaut du .env, ou mode simulé)."""
    return wallets.decrypt_key(uni.chain_key)


def create_university(session: Session, name: str, email: str, password: str | None = None,
                      wait: bool = True) -> tuple[User, dict]:
    """Crée le compte, génère le portefeuille, l'accrédite sur le smart contract et lui envoie de quoi payer ses frais."""
    email = _check_email(session, email)
    password = password or config.DEFAULT_NEW_PASSWORD
    chain = get_chain()
    address, key = wallets.new_wallet()
    txs = {"accreditation": chain.add_issuer(address, name, wait=wait)}
    if chain.mode != "mock" and config.UNIVERSITY_FUNDING > 0:
        try:
            txs["funding"] = chain.fund(address, config.UNIVERSITY_FUNDING, wait=wait)
        except Exception as e:  # solde du ministère insuffisant, réseau…
            if "insufficient funds" in str(e).lower():
                txs["funding_error"] = (
                    "Université accréditée, mais le portefeuille du Ministère n'a plus assez de POL de test "
                    "pour lui payer ses frais de transaction. Elle pourra se connecter et ajouter des étudiants, "
                    f"mais pas encore émettre de diplôme : envoyez-lui des POL de test (faucet Amoy) à l'adresse {address}."
                )
            else:
                txs["funding_error"] = (
                    "Université accréditée, mais l'envoi de ses frais de transaction a échoué "
                    f"(réseau Polygon indisponible ?). Envoyez-lui des POL de test à l'adresse {address}."
                )
    uni = User(
        email=email,
        full_name=f"Service de scolarité – {name}",
        role="university",
        organization=name,
        chain_address=address,
        chain_key=wallets.encrypt_key(key),
        password_hash=hash_password(password),
        email_verified=not mailer.enabled(),
    )
    session.add(uni)
    session.commit()
    session.refresh(uni)
    return uni, txs


def create_user(session: Session, role: str, email: str, full_name: str, organization: str = "",
                password: str | None = None, visible: bool = False) -> User:
    email = _check_email(session, email)
    password = password or config.DEFAULT_NEW_PASSWORD
    if not full_name.strip():
        raise HTTPException(400, "Le nom est obligatoire")
    user = User(
        email=email,
        full_name=full_name.strip(),
        role=role,
        organization=organization.strip(),
        visible_to_recruiters=visible,
        password_hash=hash_password(password),
        email_verified=not mailer.enabled(),
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    return user
