"""Envoi des e-mails (identifiants des nouveaux comptes, codes de vérification).

Deux fournisseurs possibles, tous deux en HTTPS (les ports SMTP sont bloqués sur l'offre gratuite de Render) :
- MAIL_RELAY_URL : petit script Google Apps Script (docs/relais-gmail.gs) qui envoie depuis la boîte Gmail ;
- BREVO_API_KEY : API Brevo.
Sans l'un ou l'autre, aucun e-mail n'est envoyé : le contenu est seulement écrit dans le journal du serveur,
et la vérification par code est désactivée (développement local, tests).
"""
from __future__ import annotations

import html
import threading

import httpx

from . import config


def enabled() -> bool:
    return bool(config.MAIL_RELAY_URL or config.BREVO_API_KEY)


def _layout(title: str, body_html: str) -> str:
    return f"""<div style="font-family:Helvetica,Arial,sans-serif;background:#F8F8F6;padding:24px">
  <div style="max-width:520px;margin:auto;background:#fff;border:1px solid #E7E5E0;border-radius:16px;padding:28px">
    <div style="font-size:22px;font-weight:bold;color:#1F2A44">CertiChain</div>
    <div style="color:#5B6472;font-size:13px;margin-bottom:20px">Le diplôme qui prouve lui-même qu'il est vrai</div>
    <div style="font-size:17px;font-weight:bold;color:#1F2A44;margin-bottom:12px">{html.escape(title)}</div>
    <div style="color:#1F2A44;font-size:15px;line-height:1.5">{body_html}</div>
  </div>
</div>"""


def send(to: str, subject: str, title: str, body_html: str, background: bool = True) -> bool:
    """Envoie un e-mail. Ne lève jamais d'erreur : un e-mail raté ne doit pas casser l'action de l'utilisateur."""
    if not to:
        return False
    if not enabled():
        print(f"[mail désactivé] à {to} : {subject}", flush=True)
        return False

    def _go():
        if config.MAIL_RELAY_URL:
            return _relay(to, subject, title, body_html)
        try:
            r = httpx.post(
                "https://api.brevo.com/v3/smtp/email",
                headers={"api-key": config.BREVO_API_KEY, "accept": "application/json"},
                json={
                    "sender": {"name": config.MAIL_FROM_NAME, "email": config.MAIL_FROM},
                    "to": [{"email": to}],
                    "subject": subject,
                    "htmlContent": _layout(title, body_html),
                },
                timeout=20,
            )
            if r.status_code >= 300:
                print(f"[mail] échec vers {to} : {r.status_code} {r.text[:200]}", flush=True)
                return False
            return True
        except Exception as e:  # réseau, clé invalide…
            print(f"[mail] échec vers {to} : {e.__class__.__name__}", flush=True)
            return False

    if background:
        threading.Thread(target=_go, daemon=True).start()
        return True
    return _go()


def _relay(to: str, subject: str, title: str, body_html: str) -> bool:
    try:
        r = httpx.post(
            config.MAIL_RELAY_URL,
            json={"app": "certichain", "to": to, "subject": subject, "name": config.MAIL_FROM_NAME,
                  "html": _layout(title, body_html)},
            timeout=30,
            follow_redirects=True,  # Apps Script répond par une redirection vers le résultat
        )
        ok = r.status_code < 300 and '"ok":true' in r.text.replace(" ", "")
        if not ok:
            print(f"[mail] relais : échec vers {to} : {r.status_code} {r.text[:200]}", flush=True)
        return ok
    except Exception as e:
        print(f"[mail] relais : échec vers {to} : {e.__class__.__name__}", flush=True)
        return False


ROLE_LABEL = {"admin": "Ministère", "university": "Institut", "student": "Étudiant", "employer": "Entreprise"}


def send_credentials(to: str, full_name: str, role: str, login_email: str, password: str) -> bool:
    space = ROLE_LABEL.get(role, role)
    body = (
        f"<p>Bonjour {html.escape(full_name)},</p>"
        f"<p>Un compte CertiChain vient d'être créé pour vous dans l'espace <b>{space}</b>.</p>"
        f"<p style='background:#F3F4F6;border-radius:12px;padding:12px 16px'>"
        f"E-mail : <b>{html.escape(login_email)}</b><br>Mot de passe : <b>{html.escape(password)}</b></p>"
        f"<p>Ouvrez l'application CertiChain, choisissez l'espace « {space} » et connectez-vous. "
        f"À la première connexion, un code de vérification vous sera envoyé par e-mail pour confirmer votre adresse.</p>"
    )
    return send(to, "Vos identifiants CertiChain", f"Bienvenue dans l'espace {space}", body)


def send_code(to: str, full_name: str, code: str, reason: str) -> bool:
    why = ("Pour confirmer votre adresse e-mail, saisissez ce code dans l'application :"
           if reason == "verify" else "Pour terminer votre connexion, saisissez ce code dans l'application :")
    body = (
        f"<p>Bonjour {html.escape(full_name)},</p><p>{why}</p>"
        f"<p style='font-size:32px;font-weight:bold;letter-spacing:8px;color:#3E5C88;text-align:center'>{code}</p>"
        f"<p style='color:#5B6472;font-size:13px'>Ce code est valable {config.OTP_TTL_MINUTES} minutes. "
        f"Si vous n'êtes pas à l'origine de cette demande, ignorez cet e-mail.</p>"
    )
    return send(to, f"Votre code CertiChain : {code}", "Code de vérification", body, background=False)
