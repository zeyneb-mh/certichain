from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import JSON, Column
from sqlmodel import Field, Session, SQLModel, create_engine

from . import config


def now() -> datetime:
    return datetime.now(timezone.utc)


class User(SQLModel, table=True):
    id: Optional[int] = Field(default=None, primary_key=True)
    email: str = Field(index=True, unique=True)
    full_name: str
    role: str  # admin | university | student | employer
    password_hash: str
    organization: str = ""  # nom de l'université ou de l'entreprise
    chain_address: str = ""  # adresse blockchain (universités)
    chain_key: str = ""  # clé privée du portefeuille de l'université, CHIFFRÉE (jamais en clair)
    visible_to_recruiters: bool = False
    contact_email: str = ""  # adresse où envoyer les e-mails, si différente de l'e-mail de connexion
    email_verified: bool = True  # False pour un compte créé dans l'app, jusqu'au premier code reçu


class Diploma(SQLModel, table=True):
    id: Optional[int] = Field(default=None, primary_key=True)
    public_id: str = Field(index=True, unique=True)  # imprimé sur le PDF
    student_id: int = Field(foreign_key="user.id")
    university_id: int = Field(foreign_key="user.id")
    fields: dict = Field(sa_column=Column(JSON))
    salts: dict = Field(sa_column=Column(JSON))
    root: str  # 0x… racine de Merkle
    tx_hash: str = ""
    skills: Optional[dict] = Field(default=None, sa_column=Column(JSON))
    embedding: Optional[list] = Field(default=None, sa_column=Column(JSON))
    revoked: bool = False
    revoke_reason: str = ""
    created_at: datetime = Field(default_factory=now)


class Share(SQLModel, table=True):
    id: Optional[int] = Field(default=None, primary_key=True)
    token: str = Field(index=True, unique=True)
    diploma_id: int = Field(foreign_key="diploma.id")
    disclosed_fields: list = Field(sa_column=Column(JSON))
    expires_at: datetime
    revoked: bool = False
    created_at: datetime = Field(default_factory=now)


class LoginCode(SQLModel, table=True):
    """Code à 6 chiffres envoyé par e-mail (validation de l'adresse ou double authentification)."""
    id: Optional[int] = Field(default=None, primary_key=True)
    challenge: str = Field(index=True, unique=True)
    user_id: int = Field(foreign_key="user.id")
    code_hash: str
    reason: str = "2fa"  # verify | 2fa
    attempts: int = 0
    used: bool = False
    expires_at: datetime
    created_at: datetime = Field(default_factory=now)


class Verification(SQLModel, table=True):
    id: Optional[int] = Field(default=None, primary_key=True)
    diploma_id: int = Field(foreign_key="diploma.id")
    share_id: Optional[int] = Field(default=None, foreign_key="share.id")
    verifier_id: Optional[int] = Field(default=None, foreign_key="user.id")
    verifier_label: str = "Anonyme"
    method: str = "qr"  # qr | pdf
    verdict: str  # authentic | revoked | tampered | unknown | expired
    created_at: datetime = Field(default_factory=now)


IS_SQLITE = config.DATABASE_URL.startswith("sqlite")
engine = create_engine(
    config.DATABASE_URL,
    connect_args={"check_same_thread": False} if IS_SQLITE else {},
    pool_pre_ping=True,
)


def init_db():
    SQLModel.metadata.create_all(engine)
    # migration douce (SQLite et PostgreSQL) : ajoute les colonnes apparues après la création de la base
    from sqlalchemy import inspect

    cols = {c["name"] for c in inspect(engine).get_columns("user")}
    true = "1" if IS_SQLITE else "TRUE"
    added = {
        "chain_key": "VARCHAR DEFAULT ''",
        "contact_email": "VARCHAR DEFAULT ''",
        "email_verified": f"BOOLEAN DEFAULT {true}",
    }
    with engine.begin() as conn:
        for name, ddl in added.items():
            if name not in cols:
                conn.exec_driver_sql(f'ALTER TABLE "user" ADD COLUMN {name} {ddl}')


def get_session():
    with Session(engine) as session:
        yield session
