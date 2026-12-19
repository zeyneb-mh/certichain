#!/bin/bash
# Installe Flutter et CocoaPods avec Homebrew, puis vérifie la configuration
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
set -e
echo "→ Installation de Flutter (quelques minutes)…"
export HOMEBREW_NO_AUTO_UPDATE=1
if ! brew list --cask flutter >/dev/null 2>&1; then
  # brew reprend le téléchargement là où il s'est arrêté : on réessaie jusqu'à 5 fois
  for i in 1 2 3 4 5; do
    brew install --cask flutter && break
    echo "⚠️  Connexion coupée, nouvel essai ($i/5) dans 5 secondes…"; sleep 5
  done
  brew list --cask flutter >/dev/null 2>&1 || { echo "❌ Échec du téléchargement de Flutter. Vérifie ta connexion et relance la tâche."; exit 1; }
fi
echo "→ Installation de CocoaPods…"
brew list cocoapods >/dev/null 2>&1 || brew install cocoapods
echo "→ Acceptation des licences Android (réponds y si demandé)…"
yes | flutter doctor --android-licenses >/dev/null 2>&1 || true
echo ""
flutter doctor
echo ""
echo "✅ Flutter et CocoaPods installés. Pour l'iPhone, il faut encore Xcode depuis l'App Store."
