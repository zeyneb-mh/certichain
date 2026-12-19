#!/bin/bash
cd "$(dirname "$0")/.."
[ -x backend/.venv/bin/python ] || { echo "❌ Lance d'abord la tâche « 2 · Lancer le backend »."; exit 1; }
backend/.venv/bin/python scripts/make-demo-pdfs.py
