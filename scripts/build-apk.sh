#!/bin/bash
# Construit le fichier APK (installation Android) de CertiChain et le pose sur le Bureau.
set -e
export PATH="$HOME/development/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
SDK="$HOME/Library/Android/sdk"
if [ ! -d "$SDK/platforms" ] && [ -z "$ANDROID_HOME" ]; then
  echo ""
  echo "❌ Le SDK Android n'est pas installé sur ce Mac."
  echo "   1) Installe Android Studio : https://developer.android.com/studio"
  echo "   2) Ouvre-le une fois et laisse-le installer le « Android SDK » (assistant de démarrage)."
  echo "   3) Relance cette tâche."
  exit 1
fi
cd "$HOME/Documents/certichain/mobile"
yes | flutter doctor --android-licenses >/dev/null 2>&1 || true
flutter pub get
flutter build apk --release
OUT="$HOME/Desktop/CertiChain.apk"
cp build/app/outputs/flutter-apk/app-release.apk "$OUT"
echo ""
echo "✅ APK prêt : $OUT ($(du -h "$OUT" | cut -f1))"
echo "   L'app se connecte au serveur en ligne : https://certichain-api-m8zu.onrender.com"
open -R "$OUT"
