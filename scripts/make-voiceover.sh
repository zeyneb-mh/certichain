#!/bin/bash
# Transforme les textes de demo/voix-off/*.txt en fichiers audio (.wav) avec une voix française du Mac.
# Les .txt servent aussi de sous-titres : ils restent en français correct. Seule la version lue
# reçoit quelques aides de prononciation (sigles, noms propres).
export LANG=fr_FR.UTF-8 LC_ALL=fr_FR.UTF-8
DIR="$(cd "$(dirname "$0")/.." && pwd)/demo/voix-off"
cd "$DIR"
VOICES=$(say -v '?')
VOICE=""
for V in "Thomas (Premium)" "Thomas (Enhanced)" "Thomas (Améliorée)" "Audrey (Premium)" "Audrey (Enhanced)" "Audrey (Améliorée)" "Amélie (Premium)" "Amélie (Enhanced)" "Thomas" "Audrey" "Amélie" "Jacques"; do
  if echo "$VOICES" | grep -q "^$V  *fr_"; then VOICE="$V"; break; fi
done
[ -z "$VOICE" ] && VOICE=$(echo "$VOICES" | grep " fr_FR" | head -1 | sed 's/  *fr_.*//')
if [ -z "$VOICE" ]; then
  echo "❌ Aucune voix française installée."
  echo "   Réglages Système → Accessibilité → Contenu énoncé → Voix du système → Gérer les voix → Français → Thomas (Améliorée)."
  exit 1
fi
echo "→ Voix utilisée : $VOICE"
case "$VOICE" in *Enhanced*|*Premium*|*Améliorée*) ;; *) echo "   (astuce : installe « Thomas (Améliorée) » pour une voix plus naturelle)";; esac
rm -f ./*.m4a
for T in *.txt; do
  OUT="${T%.txt}.wav"
  # texte lu à voix haute (UTF-8 passé directement, pour que les accents soient bien prononcés)
  SPOKEN=$(sed -e "s/SUP'COM/Supe com/g" -e "s/ENSI/Ensi/g" -e "s/QR code/code Q R/g" \
               -e "s/PDF/P D F/g" -e "s/FastAPI/Fast A P I/g" -e "s/Llama/Lama/g" \
               -e "s/DevOps/Dév ops/g" -e "s/TechCorp/Tèque corp/g" "$T")
  say -v "$VOICE" -r 170 --file-format=WAVE --data-format=LEI16@44100 -o "$OUT" "$SPOKEN"
  D=$(afinfo "$OUT" 2>/dev/null | awk '/estimated duration/ {printf "%.0f", $3}')
  echo "   ✓ $OUT  (${D}s)"
done
echo ""
echo "✅ Voix off prête dans demo/voix-off/ — dis « voix prête » à Claude pour le montage final."
open "$DIR"
