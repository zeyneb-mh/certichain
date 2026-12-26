"""Configuration lue depuis les variables d'environnement (fichier .env)."""
import os
from pathlib import Path

from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(BASE_DIR / ".env")


def _get(name: str, default: str = "") -> str:
    return os.environ.get(name, default).strip()


# Sécurité
SECRET_KEY = _get("SECRET_KEY", "change-me-en-production-certichain")
TOKEN_TTL_HOURS = int(_get("TOKEN_TTL_HOURS", "12"))

# URL publique du backend (utilisée dans les QR codes)
PUBLIC_BASE_URL = _get("PUBLIC_BASE_URL", "http://localhost:8000")

# Base de données
DATABASE_URL = _get("DATABASE_URL", f"sqlite:///{BASE_DIR / 'certichain.db'}")
# Render fournit une URL « postgres://… » : SQLAlchemy attend « postgresql://… »
if DATABASE_URL.startswith("postgres://"):
    DATABASE_URL = "postgresql://" + DATABASE_URL[len("postgres://"):]
# Données de démo au démarrage (mettre SEED=0 en ligne : la base y est importée depuis le Mac)
if DATABASE_URL.startswith("postgresql://"):  # pilote psycopg2 (installé par requirements.txt)
    DATABASE_URL = "postgresql+psycopg2://" + DATABASE_URL[len("postgresql://"):]
SEED = _get("SEED", "1") != "0"

# Blockchain : mock | local | amoy
CHAIN_MODE = _get("CHAIN_MODE", "mock").lower()
RPC_URL = _get("RPC_URL", "http://127.0.0.1:8545")
DEPLOYMENT_FILE = BASE_DIR / "deployment.json"
# Adresse du contrat déployé (sinon lue dans deployment.json)
CONTRACT_ADDRESS = _get("CONTRACT_ADDRESS")
# Clés par défaut = comptes de test PUBLICS de Hardhat (#0 autorité, #1 université). Uniquement pour le mode local.
AUTHORITY_PRIVATE_KEY = _get(
    "AUTHORITY_PRIVATE_KEY", "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
)
UNIVERSITY_PRIVATE_KEY = _get(
    "UNIVERSITY_PRIVATE_KEY", "0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d"
)
# POL (ou ETH en local) envoyés par le ministère à chaque nouvelle université pour payer ses transactions
UNIVERSITY_FUNDING = float(_get("UNIVERSITY_FUNDING", "0.1"))
UNIVERSITY_MIN_BALANCE = float(_get("UNIVERSITY_MIN_BALANCE", "0.05"))
DEFAULT_NEW_PASSWORD = _get("DEFAULT_NEW_PASSWORD", "demo1234")

# E-mails (Brevo) : identifiants des nouveaux comptes et codes de vérification
BREVO_API_KEY = _get("BREVO_API_KEY")
# ou : relais Google Apps Script qui envoie depuis la boîte Gmail (adresse de l'application web, gardée secrète)
MAIL_RELAY_URL = _get("MAIL_RELAY_URL")
MAIL_FROM = _get("MAIL_FROM", "mhedhbizeynebb@gmail.com")
MAIL_FROM_NAME = _get("MAIL_FROM_NAME", "CertiChain")
OTP_TTL_MINUTES = int(_get("OTP_TTL_MINUTES", "10"))
# rôles qui reçoivent un code à chaque connexion (les autres : seulement pour valider leur e-mail)
OTP_ROLES = {r.strip() for r in _get("OTP_ROLES", "admin,university").split(",") if r.strip()}
# adresses où envoyer les codes des comptes de démonstration (leurs e-mails de connexion sont fictifs)
DEMO_CONTACT_ADMIN = _get("DEMO_CONTACT_ADMIN", "mhedhbizeynebb@gmail.com")
DEMO_CONTACT_UNIVERSITY = _get("DEMO_CONTACT_UNIVERSITY", "mhedhbizeynebb@gmail.com")
EXPLORER_TX_URL = _get("EXPLORER_TX_URL", "https://amoy.polygonscan.com/tx/")

# IA : openai | ollama | offline (auto = openai si clé, sinon offline)
LLM_PROVIDER = _get("LLM_PROVIDER", "auto").lower()
OPENAI_API_KEY = _get("OPENAI_API_KEY")
OPENAI_BASE_URL = _get("OPENAI_BASE_URL", "https://api.openai.com/v1")
OPENAI_MODEL = _get("OPENAI_MODEL", "gpt-4o-mini")
OPENAI_EMBED_MODEL = _get("OPENAI_EMBED_MODEL", "text-embedding-3-small")
OLLAMA_URL = _get("OLLAMA_URL", "http://localhost:11434")
OLLAMA_MODEL = _get("OLLAMA_MODEL", "llama3.1")
OLLAMA_EMBED_MODEL = _get("OLLAMA_EMBED_MODEL", "nomic-embed-text")

if LLM_PROVIDER == "auto":
    LLM_PROVIDER = "openai" if OPENAI_API_KEY else "offline"

# Llama activé le 08/12/2026
