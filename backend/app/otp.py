"""Codes de vérification envoyés par e-mail (validation de l'adresse et double authentification)."""
from __future__ import annotations

import hashlib
import hmac
import secrets
from datetime import timedelta, timezone

from fastapi import HTTPException
from sqlmodel import Session, select

from . import config, mailer
from .models import LoginCode, User, now

MAX_ATTEMPTS = 5


def _hash(challenge: str, code: str) -> str:
    return hashlib.sha256(f"{config.SECRET_KEY}:{challenge}:{code}".encode()).hexdigest()


def mask(email: str) -> str:
    name, _, domain = email.partition("@")
    shown = name[:2] if len(name) > 3 else name[:1]
    return f"{shown}{'•' * max(2, len(name) - len(shown))}@{domain}"


def needed(user: User) -> str | None:
    """Raison du code à demander (verify | 2fa), ou None si la connexion peut se faire directement."""
    if not mailer.enabled():
        return None
    if not user.email_verified:
        return "verify"
    if user.role in config.OTP_ROLES:
        return "2fa"
    return None


def start(session: Session, user: User, reason: str) -> dict | None:
    """Crée un code, l'envoie et retourne la réponse « code requis » (None si l'envoi a échoué)."""
    for old in session.exec(select(LoginCode).where(LoginCode.user_id == user.id, LoginCode.used == False)).all():  # noqa: E712
        old.used = True
        session.add(old)
    challenge = secrets.token_urlsafe(24)
    code = f"{secrets.randbelow(1_000_000):06d}"
    session.add(LoginCode(challenge=challenge, user_id=user.id, code_hash=_hash(challenge, code), reason=reason,
                          expires_at=now() + timedelta(minutes=config.OTP_TTL_MINUTES)))
    session.commit()
    to = user.contact_email or user.email
    if not mailer.send_code(to, user.full_name, code, reason):
        return None
    return {"otp_required": True, "challenge": challenge, "reason": reason, "sent_to": mask(to),
            "ttl_minutes": config.OTP_TTL_MINUTES}


def _get(session: Session, challenge: str) -> LoginCode:
    lc = session.exec(select(LoginCode).where(LoginCode.challenge == challenge)).first()
    if not lc or lc.used:
        raise HTTPException(400, "Code expiré : reconnectez-vous")
    expires = lc.expires_at if lc.expires_at.tzinfo else lc.expires_at.replace(tzinfo=timezone.utc)
    if expires < now():
        raise HTTPException(400, "Code expiré : demandez un nouveau code")
    return lc


def verify(session: Session, challenge: str, code: str) -> User:
    lc = _get(session, challenge)
    if lc.attempts >= MAX_ATTEMPTS:
        raise HTTPException(429, "Trop d'essais : demandez un nouveau code")
    lc.attempts += 1
    if not hmac.compare_digest(lc.code_hash, _hash(challenge, code.strip())):
        session.add(lc)
        session.commit()
        left = MAX_ATTEMPTS - lc.attempts
        raise HTTPException(401, f"Code incorrect ({left} essai{'s' if left > 1 else ''} restant{'s' if left > 1 else ''})")
    lc.used = True
    user = session.get(User, lc.user_id)
    user.email_verified = True
    session.add(lc)
    session.add(user)
    session.commit()
    session.refresh(user)
    return user


def resend(session: Session, challenge: str) -> dict:
    lc = _get(session, challenge)
    user = session.get(User, lc.user_id)
    out = start(session, user, lc.reason)
    if not out:
        raise HTTPException(503, "Envoi de l'e-mail impossible pour le moment")
    return out
