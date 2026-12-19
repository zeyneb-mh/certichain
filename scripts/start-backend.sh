#!/bin/bash
# Installe (la première fois) puis lance le backend CertiChain sur http://localhost:8000
set -e
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "$(dirname "$0")/../backend"
if ! command -v python3 >/dev/null; then echo "❌ Python 3 manquant : installe-le depuis python.org ou avec 'brew install python'"; exit 1; fi
if [ ! -d .venv ]; then echo "→ Création de l'environnement Python…"; python3 -m venv .venv; fi
source .venv/bin/activate
echo "→ Installation des dépendances (la première fois, 1 à 2 minutes)…"
pip install -q --upgrade pip
pip install -q -r requirements.txt
[ -f .env ] || cp .env.example .env
echo ""
echo "✅ Backend prêt : ouvre http://localhost:8000/docs"
echo "   Comptes de démo : yasmine@etudiant.tn / rh@techcorp.tn / scolarite@isi.tn  (mot de passe demo1234)"
echo ""
exec uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
