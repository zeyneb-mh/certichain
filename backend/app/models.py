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


class Verification(SQLModel, table=True):
    id: Optional[int] = Field(default=None, primary_key=True)
    diploma_id: int = Field(foreign_key="diploma.id")
    share_id: Optional[int] = Field(default=None, foreign_key="share.id")
    verifier_id: Optional[int] = Field(default=None, foreign_key="user.id")
    verifier_label: str = "Anonyme"
    method: str = "qr"  # qr | pdf
    verdict: str  # authentic | revoked | tampered | unknown | expired
    created_at: datetime = Field(default_factory=now)


engine = create_engine(config.DATABASE_URL, connect_args={"check_same_thread": False})


def init_db():
    SQLModel.metadata.create_all(engine)
    # migration douce : ajoute les colonnes apparues après la création de la base
    with engine.begin() as conn:
        cols = [r[1] for r in conn.exec_driver_sql("PRAGMA table_info(user)").fetchall()]
        if "chain_key" not in cols:
            conn.exec_driver_sql("ALTER TABLE user ADD COLUMN chain_key VARCHAR DEFAULT ''")


def get_session():
    with Session(engine) as session:
        yield session
