#!/bin/bash
# Vérifie les outils nécessaires au projet CertiChain
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/development/flutter/bin:$HOME/flutter/bin:$PATH"
check() { if command -v "$1" >/dev/null 2>&1; then echo "✅ $2 : $($1 $3 2>&1 | head -1)"; else echo "❌ $2 : non installé"; fi; }
echo "=== Vérification de l'installation ==="
check python3 "Python" --version
check brew "Homebrew" --version
check node "Node.js" --version
check flutter "Flutter" --version
check pod "CocoaPods" --version
if [ -d /Applications/Xcode.app ]; then echo "✅ Xcode : installé"; else echo "❌ Xcode : non installé (App Store)"; fi
