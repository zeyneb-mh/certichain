#!/bin/bash
set -e
cd "$(dirname "$0")/../backend"
[ -d .venv ] || { echo "Lance d'abord la tâche 'Lancer le backend'"; exit 1; }
source .venv/bin/activate
python -m pytest -q tests
