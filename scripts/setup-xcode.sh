#!/bin/bash
# Configure Xcode pour Flutter (une seule fois). Le mot de passe du Mac sera demandé (sudo).
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
[ -d /Applications/Xcode.app ] || { echo "❌ Xcode n'est pas dans Applications : attends la fin du téléchargement."; exit 1; }
echo "🔑 Le Mac va demander ton mot de passe (rien ne s'affiche quand tu tapes, c'est normal)."
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept
sudo xcodebuild -runFirstLaunch
echo "→ Téléchargement de la plateforme iOS (plusieurs Go, la première fois)…"
xcodebuild -downloadPlatform iOS || echo "⚠️  Si ça échoue : ouvre Xcode → Settings → Components → iOS → Get"
cd mobile && flutter precache --ios >/dev/null 2>&1; cd ..
echo ""
flutter doctor
echo ""
IP=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1)
echo "📶 Adresse du backend pour l'iPhone (même Wi-Fi que le Mac) : http://$IP:8000"
