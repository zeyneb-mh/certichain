#!/bin/bash
# Compile l'app iOS en mode détaillé et enregistre le journal dans demo/ios-build.log
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "$(dirname "$0")/../mobile"
LOG=../demo/ios-build.log; mkdir -p ../demo
# Le dossier Documents est synchronisé par iCloud, qui ajoute des attributs aux fichiers compilés
# et fait échouer la signature. iCloud ignore les dossiers en ".nosync" : on y place le dossier build.
if [ ! -L build ]; then
  echo "→ Dossier de compilation déplacé hors de la synchro iCloud (build -> build.nosync)…"
  rm -rf build build.nosync && mkdir build.nosync && ln -s build.nosync build
fi
echo "→ Nettoyage des attributs iCloud/Finder du projet…"
xattr -cr . 2>/dev/null
# Flutter installé par Homebrew : ses fichiers (dont Flutter.framework) portent les attributs
# « fichier téléchargé » de macOS, qui suivent chaque copie et font échouer la signature.
FLUTTER_ROOT="$(cd "$(dirname "$(readlink -f "$(command -v flutter)")")/.." && pwd)"
echo "→ Nettoyage des attributs du SDK Flutter ($FLUTTER_ROOT/bin/cache)…"
xattr -cr "$FLUTTER_ROOT/bin/cache" 2>/dev/null
echo "   attributs restants sur Flutter.framework : $(xattr "$FLUTTER_ROOT/bin/cache/artifacts/engine/ios/Flutter.xcframework/ios-arm64/Flutter.framework/Flutter" 2>/dev/null | tr '\n' ' ')"
rm -rf build.nosync/ios
echo "→ Compilation iOS détaillée (2 à 5 min), journal : demo/ios-build.log"
flutter build ios --debug -v > "$LOG" 2>&1
CODE=$?
grep -nE "error:|Error:|FAILED|failed with|Command .* failed|errSec|not allowed|No such file" "$LOG" | grep -v "^.*warning" | tail -40 > ../demo/ios-errors.txt
if [ $CODE -eq 0 ]; then echo "✅ Compilation réussie ! Relance la tâche 5 et choisis l'iPhone."
else echo "❌ Échec (code $CODE). Les erreurs sont dans demo/ios-errors.txt — dis à Claude que c'est fait."; cat ../demo/ios-errors.txt | tail -15; fi
