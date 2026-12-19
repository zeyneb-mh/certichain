#!/bin/bash
# Prépare le projet Flutter : génère les dossiers ios/ et android/, puis ajoute
# les permissions caméra et l'autorisation HTTP local (backend en http://).
set -e
cd "$(dirname "$0")"

if [ ! -d ios ] || [ ! -d android ]; then
  flutter create --org tn.certichain --project-name certichain --platforms=ios,android .
fi
flutter pub get

# --- iOS : caméra, galerie de fichiers, et HTTP vers le Mac en réseau local
PLIST=ios/Runner/Info.plist
PB=/usr/libexec/PlistBuddy
$PB -c "Add :NSCameraUsageDescription string 'Scanner le QR code d un diplôme'" "$PLIST" 2>/dev/null || true
$PB -c "Add :NSAppTransportSecurity dict" "$PLIST" 2>/dev/null || true
$PB -c "Add :NSAppTransportSecurity:NSAllowsArbitraryLoads bool true" "$PLIST" 2>/dev/null || true
$PB -c "Add :NSLocalNetworkUsageDescription string 'Se connecter au serveur CertiChain sur le réseau local'" "$PLIST" 2>/dev/null || true
# iOS 15.5 minimum pour mobile_scanner
sed -i '' -E "s/^#? ?platform :ios, '[0-9.]+'/platform :ios, '15.5'/" ios/Podfile 2>/dev/null || true
sed -i '' -E "s/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;/IPHONEOS_DEPLOYMENT_TARGET = 15.5;/" ios/Runner.xcodeproj/project.pbxproj 2>/dev/null || true

# --- Android : caméra + HTTP en clair (backend local)
MANIFEST=android/app/src/main/AndroidManifest.xml
grep -q "android.permission.CAMERA" "$MANIFEST" || \
  perl -0pi -e 's|<application|<uses-permission android:name="android.permission.CAMERA"/>\n    <uses-permission android:name="android.permission.INTERNET"/>\n    <application android:usesCleartextTraffic="true"|' "$MANIFEST"

echo ""
echo "Prêt. Lance l'app avec :  flutter run"
