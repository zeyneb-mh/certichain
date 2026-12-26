"""Copie la base SQLite locale (backend/certichain.db) vers la base PostgreSQL en ligne (Render).

Usage :  DATABASE_URL_CIBLE="postgresql://..." python tools/copier_base_vers_postgres.py
Les clés des universités restent chiffrées : le serveur en ligne doit utiliser la même SECRET_KEY.
"""
import os
import sys
from pathlib import Path

from sqlalchemy import create_engine, text
from sqlmodel import Session, SQLModel, select

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from app.models import Diploma, Share, User, Verification  # noqa: E402

cible = os.environ.get("DATABASE_URL_CIBLE", "").strip()
if cible.startswith("postgres://"):
    cible = "postgresql://" + cible[len("postgres://"):]
if cible.startswith("postgresql://"):
    cible = "postgresql+psycopg2://" + cible[len("postgresql://"):]
if not cible.startswith("postgresql+psycopg2://"):
    sys.exit("❌ Adresse de la base en ligne manquante ou invalide (elle commence par postgresql://).")

source = create_engine(f"sqlite:///{Path(__file__).resolve().parent.parent / 'certichain.db'}")
dest = create_engine(cible, pool_pre_ping=True)
SQLModel.metadata.create_all(dest)

TABLES = [User, Diploma, Share, Verification]  # ordre imposé par les clés étrangères
with Session(source) as src, Session(dest) as dst:
    if dst.exec(select(User)).first():
        sys.exit("⚠️  La base en ligne contient déjà des données : copie annulée (rien n'a été modifié).")
    for model in TABLES:
        rows = src.exec(select(model)).all()
        for r in rows:
            dst.add(model(**r.model_dump()))
        dst.commit()
        print(f"  {model.__tablename__:<13} {len(rows)} ligne(s)")
    # les compteurs d'identifiants repartent après le plus grand id copié
    for model in TABLES:
        t = model.__tablename__
        dst.exec(text(f"SELECT setval(pg_get_serial_sequence('\"{t}\"', 'id'), COALESCE((SELECT MAX(id) FROM \"{t}\"), 1))"))
    dst.commit()
print("✅ Base copiée vers PostgreSQL.")
