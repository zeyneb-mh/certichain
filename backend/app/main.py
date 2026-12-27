"""API CertiChain — documentation interactive sur http://localhost:8000/docs"""
from __future__ import annotations

import secrets
from contextlib import asynccontextmanager
from datetime import timedelta
from typing import Any, Optional

from fastapi import Depends, FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from pydantic import BaseModel, Field as PField
from sqlmodel import Session, select

from . import config, llm, mailer, merkle, otp, pdf
from .accounts import create_university, create_user, initial_password, issuer_key, welcome
from .auth import check_password, create_token, current_user, optional_user, require_role
from .chain import get_chain
from .models import Diploma, Share, User, Verification, engine, get_session, init_db, now
from .seed import seed



@asynccontextmanager
async def lifespan(_app):
    init_db()
    if config.SEED:
        seed()
    _apply_demo_contacts()
    yield


DEMO_DOMAINS = ("@certichain.tn", "@isi.tn", "@ensi.tn", "@insat.tn")


def _apply_demo_contacts():
    """Les comptes de démonstration ont des e-mails fictifs : leurs codes partent vers les adresses réelles configurées."""
    targets = {"admin": config.DEMO_CONTACT_ADMIN, "university": config.DEMO_CONTACT_UNIVERSITY}
    if not any(targets.values()):
        return
    with Session(engine) as s:
        for role, contact in targets.items():
            if not contact:
                continue
            for u in s.exec(select(User).where(User.role == role)).all():
                if u.email.endswith(DEMO_DOMAINS) and u.contact_email != contact:
                    u.contact_email = contact
                    s.add(u)
        s.commit()


app = FastAPI(title="CertiChain API", version="1.0.0", description="Vérification intelligente des diplômes", lifespan=lifespan)
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

FIELD_KEYS = ["student_name", "date_of_birth", "degree", "specialty", "institution", "graduation_year", "honors", "gpa", "modules", "final_project"]
SENSITIVE = {"date_of_birth", "gpa"}


# ------------------------------------------------------------------ schémas


class LoginIn(BaseModel):
    email: str
    password: str
    role: Optional[str] = None  # espace choisi dans l'app : refus avant tout envoi de code si ce n'est pas le bon


class OtpIn(BaseModel):
    challenge: str
    code: str = ""


class IssuerIn(BaseModel):
    name: str
    address: str


class UniversityIn(BaseModel):
    name: str = PField(min_length=3)
    email: str
    password: Optional[str] = None


class EmployerIn(BaseModel):
    organization: str = PField(min_length=2)
    full_name: str = PField(min_length=2)
    email: str
    password: Optional[str] = None


class StudentIn(BaseModel):
    full_name: str = PField(min_length=2)
    email: str
    password: Optional[str] = None
    visible_to_recruiters: bool = True


class DiplomaIn(BaseModel):
    student_email: str
    degree: str
    specialty: str
    graduation_year: int
    honors: str
    gpa: Optional[float] = None
    date_of_birth: Optional[str] = None
    modules: list[str] = []
    final_project: str = ""


class RevokeIn(BaseModel):
    reason: str = PField(min_length=3)


class ShareIn(BaseModel):
    fields: list[str]
    ttl_hours: int = PField(default=24, ge=1, le=24 * 30)


class SearchIn(BaseModel):
    query: str = PField(min_length=3)
    limit: int = PField(default=5, ge=1, le=20)


class VisibilityIn(BaseModel):
    visible: bool


# ------------------------------------------------------------------ utilitaires


def user_out(u: User) -> dict:
    return {
        "id": u.id,
        "email": u.email,
        "full_name": u.full_name,
        "role": u.role,
        "organization": u.organization,
        "visible_to_recruiters": u.visible_to_recruiters,
    }


def tx_url(tx: str) -> str | None:
    return f"{config.EXPLORER_TX_URL}{tx}" if config.CHAIN_MODE == "amoy" and tx else None


def diploma_out(d: Diploma, with_private: bool = True) -> dict:
    out = {
        "id": d.id,
        "public_id": d.public_id,
        "title": f"{d.fields.get('degree')} — {d.fields.get('specialty')}",
        "institution": d.fields.get("institution"),
        "graduation_year": d.fields.get("graduation_year"),
        "root": d.root,
        "tx_hash": d.tx_hash,
        "tx_url": tx_url(d.tx_hash),
        "chain_mode": config.CHAIN_MODE,
        "revoked": d.revoked,
        "revoke_reason": d.revoke_reason,
        "skills": d.skills,
        "created_at": d.created_at.isoformat(),
    }
    if with_private:
        out["fields"] = d.fields
    return out


def ensure_skills(d: Diploma, session: Session) -> None:
    # recalcul si absent, ou si le profil a été produit par un LLM avant le filtre anti-hallucination
    stale = d.skills is not None and d.skills.get("provider") not in (None, "offline") and "removed_unverified" not in d.skills
    if d.skills is None or stale:
        d.skills = llm.summarize_skills(d.fields)
        d.embedding = llm.embed(llm.profile_text(d.fields, d.skills))
        session.add(d)
        session.commit()
        session.refresh(d)


def chain_verdict(root_hex: str) -> dict:
    rec = get_chain().verify(bytes.fromhex(root_hex[2:]))
    if not rec.exists:
        verdict = "unknown"
    elif rec.revoked:
        verdict = "revoked"
    elif not rec.issuer_active:
        verdict = "issuer_inactive"
    else:
        verdict = "authentic"
    return {
        "verdict": verdict,
        "issuer": rec.issuer,
        "issuer_name": rec.issuer_name,
        "issued_at": rec.issued_at,
        "revoke_reason": rec.revoke_reason,
    }


def log_verification(session, diploma: Diploma, verdict: str, method: str, viewer: User | None, share: Share | None):
    session.add(
        Verification(
            diploma_id=diploma.id,
            share_id=share.id if share else None,
            verifier_id=viewer.id if viewer else None,
            verifier_label=(viewer.organization or viewer.full_name) if viewer else "Vérification publique",
            method=method,
            verdict=verdict,
        )
    )
    session.commit()


NO_FUNDS = ("Le portefeuille de votre établissement n'a plus assez de POL de test pour payer les frais "
            "de la blockchain. Demandez au Ministère de lui en envoyer (faucet Amoy), puis réessayez.")


def _chain_error(e: Exception) -> HTTPException:
    if "insufficient funds" in str(e).lower():
        return HTTPException(402, NO_FUNDS)
    return HTTPException(503, "Registre sécurisé momentanément indisponible, réessayez dans un instant.")


def issue_diploma(session: Session, university: User, student: User, data: dict[str, Any]) -> Diploma:
    fields = {k: data[k] for k in FIELD_KEYS if data.get(k) not in (None, "", [])}
    fields["student_name"] = student.full_name
    fields["institution"] = university.organization
    salts = {k: merkle.new_salt() for k in fields}
    root = merkle.compute_root(fields, salts)
    tx = get_chain().issue(root, university.chain_address or None, issuer_key(university))
    d = Diploma(
        public_id=f"CC-{fields['graduation_year']}-{secrets.token_hex(3).upper()}",
        student_id=student.id,
        university_id=university.id,
        fields=fields,
        salts=salts,
        root="0x" + root.hex(),
        tx_hash=tx,
    )
    session.add(d)
    session.commit()
    session.refresh(d)
    ensure_skills(d, session)
    return d


# ------------------------------------------------------------------ général


@app.get("/health")
def health():
    return {"status": "ok", "chain_mode": config.CHAIN_MODE, "llm_provider": config.LLM_PROVIDER, "mail": mailer.enabled()}


@app.post("/auth/login")
def login(body: LoginIn, session: Session = Depends(get_session)):
    user = session.exec(select(User).where(User.email == body.email.lower().strip())).first()
    if not user or not check_password(body.password, user.password_hash):
        raise HTTPException(401, "E-mail ou mot de passe incorrect")
    if body.role and body.role != user.role:
        space = mailer.ROLE_LABEL.get(user.role, user.role)
        raise HTTPException(403, f"Mauvais espace : ce compte appartient à l'espace « {space} ».")
    reason = otp.needed(user)
    if reason:
        pending = otp.start(session, user, reason)
        if pending:
            return pending
        # envoi impossible (service d'e-mail indisponible) : on ne bloque pas l'accès
        print(f"[otp] code non envoyé à {user.email} : connexion sans code", flush=True)
    return {"token": create_token(user), "user": user_out(user)}


@app.post("/auth/verify-otp")
def verify_otp(body: OtpIn, session: Session = Depends(get_session)):
    user = otp.verify(session, body.challenge, body.code)
    return {"token": create_token(user), "user": user_out(user)}


@app.post("/auth/resend-otp")
def resend_otp(body: OtpIn, session: Session = Depends(get_session)):
    return otp.resend(session, body.challenge)


@app.get("/me")
def me(user: User = Depends(current_user)):
    return user_out(user)


# ------------------------------------------------------------------ autorité (admin)


@app.get("/issuers")
def list_issuers(_: User = Depends(require_role("admin")), session: Session = Depends(get_session)):
    unis = session.exec(select(User).where(User.role == "university")).all()
    chain = get_chain()
    out = []
    for u in unis:
        try:
            active = chain.issuer_info(u.chain_address)[1] if u.chain_address else False
        except Exception:
            active = None
        out.append({"id": u.id, "name": u.organization, "address": u.chain_address, "email": u.email, "active": active})
    return out


@app.post("/issuers")
def add_issuer(body: IssuerIn, _: User = Depends(require_role("admin"))):
    tx = get_chain().add_issuer(body.address, body.name)
    return {"tx_hash": tx}


@app.delete("/issuers/{address}")
def remove_issuer(address: str, _: User = Depends(require_role("admin"))):
    return {"tx_hash": get_chain().remove_issuer(address)}


@app.post("/admin/universities")
def add_university(body: UniversityIn, _: User = Depends(require_role("admin")), session: Session = Depends(get_session)):
    """Crée l'université, son portefeuille blockchain, l'accrédite et finance ses frais (Polygon)."""
    password = initial_password(body.password)
    uni, txs = create_university(session, body.name, body.email, password, wait=False)
    sent = welcome(uni, password)
    return {"id": uni.id, "name": uni.organization, "email": uni.email, "address": uni.chain_address,
            "password": None if sent else password, "email_sent": sent, "transactions": txs, "chain_mode": config.CHAIN_MODE}


@app.post("/admin/employers")
def add_employer(body: EmployerIn, _: User = Depends(require_role("admin")), session: Session = Depends(get_session)):
    password = initial_password(body.password)
    u = create_user(session, "employer", body.email, body.full_name, body.organization, password)
    sent = welcome(u, password)
    return {**user_out(u), "password": None if sent else password, "email_sent": sent}


@app.get("/admin/employers")
def list_employers(_: User = Depends(require_role("admin")), session: Session = Depends(get_session)):
    return [user_out(u) for u in session.exec(select(User).where(User.role == "employer")).all()]


# ------------------------------------------------------------------ université


@app.post("/diplomas")
def create_diploma(body: DiplomaIn, uni: User = Depends(require_role("university")), session: Session = Depends(get_session)):
    student = session.exec(select(User).where(User.email == body.student_email.lower().strip())).first()
    if not student or student.role != "student":
        raise HTTPException(404, "Étudiant introuvable")
    try:
        d = issue_diploma(session, uni, student, body.model_dump())
    except PermissionError as e:
        raise HTTPException(403, str(e))
    except (ValueError, HTTPException):
        raise
    except Exception as e:
        raise _chain_error(e)
    return diploma_out(d)


@app.post("/university/students")
def add_student(body: StudentIn, _: User = Depends(require_role("university", "admin")), session: Session = Depends(get_session)):
    password = initial_password(body.password)
    u = create_user(session, "student", body.email, body.full_name, password=password, visible=body.visible_to_recruiters)
    sent = welcome(u, password)
    return {**user_out(u), "password": None if sent else password, "email_sent": sent}


@app.get("/university/students")
def list_students(_: User = Depends(require_role("university", "admin")), session: Session = Depends(get_session)):
    return [user_out(u) for u in session.exec(select(User).where(User.role == "student").order_by(User.full_name)).all()]


@app.get("/university/diplomas")
def university_diplomas(uni: User = Depends(require_role("university")), session: Session = Depends(get_session)):
    ds = session.exec(select(Diploma).where(Diploma.university_id == uni.id).order_by(Diploma.created_at.desc())).all()
    return [diploma_out(d) for d in ds]


@app.post("/diplomas/{diploma_id}/revoke")
def revoke(diploma_id: int, body: RevokeIn, uni: User = Depends(require_role("university")), session: Session = Depends(get_session)):
    d = session.get(Diploma, diploma_id)
    if not d or d.university_id != uni.id:
        raise HTTPException(404, "Diplôme introuvable")
    if d.revoked:
        raise HTTPException(409, "Déjà révoqué")
    try:
        tx = get_chain().revoke(bytes.fromhex(d.root[2:]), body.reason, uni.chain_address or None, issuer_key(uni))
    except Exception as e:
        raise _chain_error(e)
    d.revoked, d.revoke_reason = True, body.reason
    session.add(d)
    session.commit()
    return {"tx_hash": tx, "diploma": diploma_out(d)}


# ------------------------------------------------------------------ étudiant


@app.get("/me/diplomas")
def my_diplomas(student: User = Depends(require_role("student")), session: Session = Depends(get_session)):
    ds = session.exec(select(Diploma).where(Diploma.student_id == student.id).order_by(Diploma.created_at.desc())).all()
    return [diploma_out(d) for d in ds]


@app.get("/diplomas/{diploma_id}")
def get_diploma(diploma_id: int, user: User = Depends(current_user), session: Session = Depends(get_session)):
    d = session.get(Diploma, diploma_id)
    if not d or user.id not in (d.student_id, d.university_id):
        raise HTTPException(404, "Diplôme introuvable")
    return {**diploma_out(d), "chain": chain_verdict(d.root)}


@app.get("/diplomas/{diploma_id}/skills")
def diploma_skills(diploma_id: int, user: User = Depends(current_user), session: Session = Depends(get_session)):
    d = session.get(Diploma, diploma_id)
    if not d or user.id not in (d.student_id, d.university_id):
        raise HTTPException(404, "Diplôme introuvable")
    ensure_skills(d, session)
    return d.skills


FORGED_HONORS = {"Passable": "Assez bien", "Assez bien": "Bien", "Bien": "Tres bien", "Très bien": "Excellent", "Tres bien": "Excellent"}


@app.get("/diplomas/{diploma_id}/pdf")
def diploma_pdf(diploma_id: int, forged: bool = False, user: User = Depends(current_user), session: Session = Depends(get_session)):
    """PDF officiel du diplôme. Avec ?forged=true : copie retouchée (mention augmentée) pour la DÉMO de détection."""
    d = session.get(Diploma, diploma_id)
    if not d or user.id not in (d.student_id, d.university_id):
        raise HTTPException(404, "Diplôme introuvable")
    data = pdf.render_pdf(d.public_id, d.fields, d.root, f"{config.PUBLIC_BASE_URL}/verify/id/{d.public_id}")
    name = d.public_id
    if forged:
        honors = str(d.fields.get("honors", ""))
        repl = [(honors, FORGED_HONORS.get(honors, "Excellent"))]
        gpa = d.fields.get("gpa")
        if gpa not in (None, ""):
            repl.append((str(gpa), str(min(20.0, round(float(gpa) + 2, 1)))))  # sinon : moyenne gonflée
        repl.append((str(d.fields.get("graduation_year", "")), str(int(d.fields.get("graduation_year", 2025) or 2025) + 1)))
        data = pdf.forge_pdf(data, repl)
        name += "-FALSIFIE-demo"
    return Response(data, media_type="application/pdf", headers={"Content-Disposition": f'attachment; filename="{name}.pdf"'})


@app.post("/diplomas/{diploma_id}/share")
def create_share(diploma_id: int, body: ShareIn, student: User = Depends(require_role("student")), session: Session = Depends(get_session)):
    d = session.get(Diploma, diploma_id)
    if not d or d.student_id != student.id:
        raise HTTPException(404, "Diplôme introuvable")
    disclosed = [f for f in body.fields if f in d.fields]
    if not disclosed:
        raise HTTPException(400, "Choisissez au moins un champ à montrer")
    s = Share(token=secrets.token_urlsafe(18), diploma_id=d.id, disclosed_fields=disclosed, expires_at=now() + timedelta(hours=body.ttl_hours))
    session.add(s)
    session.commit()
    session.refresh(s)
    return {
        "id": s.id,
        "token": s.token,
        "url": f"{config.PUBLIC_BASE_URL}/verify/{s.token}",
        "qr_payload": f"certichain://verify/{s.token}",
        "expires_at": s.expires_at.isoformat(),
        "fields": disclosed,
    }


@app.get("/diplomas/{diploma_id}/shares")
def list_shares(diploma_id: int, student: User = Depends(require_role("student")), session: Session = Depends(get_session)):
    d = session.get(Diploma, diploma_id)
    if not d or d.student_id != student.id:
        raise HTTPException(404, "Diplôme introuvable")
    shares = session.exec(select(Share).where(Share.diploma_id == d.id).order_by(Share.created_at.desc())).all()
    return [
        {"id": s.id, "fields": s.disclosed_fields, "expires_at": s.expires_at.isoformat(), "revoked": s.revoked, "active": not s.revoked and s.expires_at > now()}
        for s in shares
    ]


@app.delete("/shares/{share_id}")
def revoke_share(share_id: int, student: User = Depends(require_role("student")), session: Session = Depends(get_session)):
    s = session.get(Share, share_id)
    d = session.get(Diploma, s.diploma_id) if s else None
    if not s or d.student_id != student.id:
        raise HTTPException(404, "Partage introuvable")
    s.revoked = True
    session.add(s)
    session.commit()
    return {"ok": True}


@app.get("/me/verifications")
def my_verifications(student: User = Depends(require_role("student")), session: Session = Depends(get_session)):
    rows = session.exec(
        select(Verification, Diploma)
        .where(Verification.diploma_id == Diploma.id, Diploma.student_id == student.id)
        .order_by(Verification.created_at.desc())
    ).all()
    return [
        {
            "id": v.id,
            "diploma": d.fields.get("degree"),
            "verifier": v.verifier_label,
            "method": v.method,
            "verdict": v.verdict,
            "at": v.created_at.isoformat(),
        }
        for v, d in rows
    ]


@app.patch("/me/visibility")
def set_visibility(body: VisibilityIn, student: User = Depends(require_role("student")), session: Session = Depends(get_session)):
    student.visible_to_recruiters = body.visible
    session.add(student)
    session.commit()
    return user_out(student)


# ------------------------------------------------------------------ vérification


def _strip_token(token: str) -> str:
    return token.rsplit("/", 1)[-1]


PRINTED_FIELDS = pdf.PRINTED  # exactement ce qui est imprimé sur le PDF officiel


def verify_printed_qr(d: Diploma, viewer: User | None, session: Session) -> dict:
    """QR du PDF : statut blockchain + toutes les informations certifiées, à comparer avec le document présenté."""
    chain = chain_verdict(d.root)
    log_verification(session, d, chain["verdict"], "qr", viewer, None)
    ensure_skills(d, session)
    shown = [k for k in PRINTED_FIELDS if k in d.fields]
    message = None
    if chain["verdict"] == "authentic":
        message = ("Ce diplôme existe bien dans le registre sécurisé. Comparez le document présenté avec les informations "
                   "certifiées ci-dessous : la moindre différence (mention, moyenne…) signifie qu'il a été falsifié. "
                   "Pour un contrôle automatique, importez le PDF.")
    return {
        "verdict": chain["verdict"],
        "message": message,
        "chain": chain,
        "root": d.root,
        "public_id": d.public_id,
        "disclosed": {k: d.fields[k] for k in shown},
        "hidden_fields": [k for k in FIELD_KEYS if k in d.fields and k not in shown],
        "skills": d.skills,
        "tx_url": tx_url(d.tx_hash),
    }


@app.get("/verify/{token}")
def verify_share(token: str, viewer: User | None = Depends(optional_user), session: Session = Depends(get_session)):
    token = _strip_token(token)
    s = session.exec(select(Share).where(Share.token == token)).first()
    if not s:
        # QR code imprimé sur le PDF officiel : il contient l'identifiant public du diplôme
        d = session.exec(select(Diploma).where(Diploma.public_id == token)).first()
        if d:
            return verify_printed_qr(d, viewer, session)
        return {"verdict": "unknown", "message": "QR code inconnu"}
    d = session.get(Diploma, s.diploma_id)
    if s.revoked or s.expires_at < now():
        log_verification(session, d, "expired", "qr", viewer, s)
        return {"verdict": "expired", "message": "Ce QR code a expiré ou a été retiré par l'étudiant"}

    # La preuve : champs montrés (valeur + sel) et empreintes des champs cachés.
    disclosure = merkle.build_disclosure(d.fields, d.salts, s.disclosed_fields)
    recomputed = "0x" + merkle.root_from_disclosure(disclosure).hex()
    chain = chain_verdict(recomputed)
    verdict = chain["verdict"] if recomputed == d.root else "tampered"
    log_verification(session, d, verdict, "qr", viewer, s)
    ensure_skills(d, session)
    return {
        "verdict": verdict,
        "chain": chain,
        "root": recomputed,
        "public_id": d.public_id,
        "disclosed": {k: v["value"] for k, v in disclosure["disclosed"].items()},
        "hidden_fields": list(disclosure["hidden"].keys()),
        "proof": disclosure,
        "skills": d.skills,
        "tx_url": tx_url(d.tx_hash),
        "expires_at": s.expires_at.isoformat(),
    }


@app.get("/verify/id/{public_id}")
def verify_public_id(public_id: str, viewer: User | None = Depends(optional_user), session: Session = Depends(get_session)):
    """Lien imprimé sur le PDF : confirme l'existence et le statut, sans exposer les données."""
    d = session.exec(select(Diploma).where(Diploma.public_id == public_id)).first()
    if not d:
        return {"verdict": "unknown"}
    chain = chain_verdict(d.root)
    log_verification(session, d, chain["verdict"], "pdf-link", viewer, None)
    return {"verdict": chain["verdict"], "chain": chain, "public_id": public_id, "institution": d.fields.get("institution")}


@app.post("/verify/pdf")
async def verify_pdf(file: UploadFile = File(...), viewer: User = Depends(require_role("employer")), session: Session = Depends(get_session)):
    data = await file.read()
    try:
        public_id, read = pdf.extract(data)
    except Exception:
        raise HTTPException(400, "Fichier PDF illisible")
    if not public_id:
        return {"verdict": "unknown", "message": "Aucun identifiant CertiChain trouvé dans ce PDF", "fields": []}
    d = session.exec(select(Diploma).where(Diploma.public_id == public_id)).first()
    if not d:
        return {"verdict": "unknown", "message": f"L'identifiant {public_id} n'existe pas", "fields": []}
    report = pdf.compare(d.fields, read)
    chain = chain_verdict(d.root)
    verdict = "tampered" if any(r["status"] != "ok" for r in report) else chain["verdict"]
    log_verification(session, d, verdict, "pdf", viewer, None)
    return {"verdict": verdict, "public_id": public_id, "chain": chain, "fields": report}


# ------------------------------------------------------------------ recherche (entreprise)


@app.post("/search")
def search(body: SearchIn, _: User = Depends(require_role("employer")), session: Session = Depends(get_session)):
    rows = session.exec(
        select(Diploma, User).where(Diploma.student_id == User.id, User.visible_to_recruiters == True, Diploma.revoked == False)  # noqa: E712
    ).all()
    qvec = llm.embed(body.query)
    best: dict[int, dict] = {}
    for d, u in rows:
        ensure_skills(d, session)
        if len(d.embedding or []) != len(qvec):  # fournisseur d'IA changé (ex. Llama -> hors ligne)
            d.embedding = llm.embed(llm.profile_text(d.fields, d.skills))
            session.add(d)
            session.commit()
        score = llm.cosine(qvec, d.embedding or [])
        # Score hybride : similarité des embeddings + couverture réelle des compétences demandées
        # la couverture se calcule sur le diplôme CERTIFIÉ (modules, spécialité, PFE), pas sur la déduction de l'IA
        cs = llm.concept_score(body.query, llm._diploma_text(d.fields))
        if cs is not None:
            score = 0.6 * cs + 0.4 * score
        if u.id not in best or score > best[u.id]["score"]:
            best[u.id] = {
                "id": u.id,
                "name": u.full_name,
                "email": u.email,
                "diploma": f"{d.fields.get('degree')} — {d.fields.get('specialty')}",
                "institution": d.fields.get("institution"),
                "year": d.fields.get("graduation_year"),
                "skills": [s["name"] for s in (d.skills or {}).get("skills", [])],
                "score": round(score, 3),
                "verified": chain_verdict(d.root)["verdict"] == "authentic",
            }
    ranked = sorted(best.values(), key=lambda c: c["score"], reverse=True)[: body.limit]
    explanations = llm.explain_matches(
        body.query, [{"id": c["id"], "prenom": c["name"].split()[0], "skills": c["skills"]} for c in ranked]
    )
    for c in ranked:
        c["why"] = explanations.get(str(c["id"]), "")
        c["score_percent"] = max(0, min(100, round(c["score"] * 100)))
    return {"query": body.query, "results": ranked}
