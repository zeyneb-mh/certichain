#!/bin/bash
# Corrige l'échec de signature iOS (« resource fork, Finder information… not allowed ») :
# 1) installe Flutter avec git (sans l'attribut protégé com.apple.provenance de la version Homebrew)
# 2) place le dossier de compilation hors de Documents (synchronisé par iCloud)
# 3) recompile l'app iOS
set -e
FL="$HOME/development/flutter"
if [ ! -x "$FL/bin/flutter" ]; then
  echo "→ Téléchargement de Flutter (stable) avec git… (quelques minutes)"
  mkdir -p "$HOME/development"
  for i in 1 2 3; do git clone --depth 1 -b stable https://github.com/flutter/flutter.git "$FL" && break; rm -rf "$FL"; echo "⚠️  nouvel essai ($i/3)…"; sleep 5; done
fi
export PATH="$FL/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "→ Préparation de Flutter et des fichiers iOS (≈1 Go la première fois)…"
flutter --version
flutter precache --ios
FW="$FL/bin/cache/artifacts/engine/ios/Flutter.xcframework/ios-arm64/Flutter.framework/Flutter"
echo "   attributs sur Flutter.framework : $(xattr "$FW" 2>/dev/null | tr '\n' ' ')(vide = parfait)"

cd "$(dirname "$0")/../mobile"
OUT="$HOME/.certichain-build"
if [ "$(readlink build 2>/dev/null)" != "$OUT" ]; then
  echo "→ Dossier de compilation déplacé hors de Documents : $OUT"
  rm -rf build build.nosync "$OUT"; mkdir -p "$OUT"; ln -s "$OUT" build
fi
xattr -cr . 2>/dev/null || true
flutter pub get
echo "→ Compilation iOS (3 à 6 min)…"
LOG=../demo/ios-build.log
if flutter build ios --debug -v > "$LOG" 2>&1; then
  echo ""; echo "✅ Compilation iOS réussie ! Lance maintenant la tâche « 5 · Lancer l'app mobile » et choisis l'iPhone."
else
  grep -nE "error:|Error:|not allowed|Failed to codesign" "$LOG" | grep -v XAMPP | tail -20 > ../demo/ios-errors.txt
  echo "❌ Échec — dis « fait » à Claude."; cat ../demo/ios-errors.txt | tail -8
fi
