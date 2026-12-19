#!/bin/bash
# Prépare sur le Bureau les 3 envois GitHub du trinôme, à partir du projet actuel (qui n'est pas modifié).
#   1-Zeyneb-Projet-complet/certichain → le projet complet à publier sur GitHub
#   2-Salma / 3-Tasnim                  → leurs instructions (petite contribution sur le site GitHub)
# Les PDF d'instructions déjà présents dans chaque dossier sont conservés.
set -e
SRC="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${OUT:-$HOME/Desktop/CertiChain-GitHub}"
TMP="$(mktemp -d)"
EXC=(--exclude=.venv --exclude=__pycache__ --exclude=.pytest_cache --exclude='*.db' --exclude='*.bak'
     --exclude=mock_chain.json --exclude=deployment.json --exclude=.env --exclude=node_modules
     --exclude=artifacts --exclude=cache --exclude=.DS_Store --exclude=build --exclude='build 2' --exclude=build.nosync
     --exclude=.dart_tool --exclude=Pods --exclude=ephemeral --exclude=.gradle --exclude=local.properties
     --exclude='.flutter-plugins*' --exclude='demo/*.log' --exclude=demo/ios-errors.txt)
mkdir -p "$OUT/1-Zeyneb-Projet-complet" "$OUT/2-Salma" "$OUT/3-Tasnim"
rm -rf "$OUT/1-Zeyneb-Projet-complet/certichain"
rsync -a "${EXC[@]}" "$SRC/" "$OUT/1-Zeyneb-Projet-complet/certichain/"
rm -rf "$TMP"
echo "✅ Projet prêt à publier : $OUT/1-Zeyneb-Projet-complet/certichain"
