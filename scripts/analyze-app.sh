#!/bin/bash
# Analyse le code Dart de l'app et enregistre les erreurs dans demo/analyze.txt (lu par Claude)
export PATH="$HOME/development/flutter/bin:/opt/homebrew/bin:$PATH"
cd "$(dirname "$0")/../mobile"
flutter pub get >/dev/null 2>&1
flutter analyze --no-fatal-infos --no-fatal-warnings > ../demo/analyze.txt 2>&1
grep -E "error •" ../demo/analyze.txt | head -30
echo ""
if grep -q "error •" ../demo/analyze.txt; then echo "❌ Erreurs trouvées — dis « fait » à Claude."; else echo "✅ Aucune erreur Dart."; fi
