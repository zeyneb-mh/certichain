#!/bin/bash
# Active Llama (IA locale, gratuite) via Ollama pour le résumé des compétences et la recherche.
export PATH="/opt/homebrew/bin:/usr/local/bin:/Applications/Ollama.app/Contents/Resources:$PATH"
cd "$(dirname "$0")/../backend"
MODEL="${1:-llama3.2}"

if ! command -v ollama >/dev/null; then
  echo "→ Installation d'Ollama…"; brew install ollama || { echo "❌ Installation d'Ollama impossible"; exit 1; }
fi
if ! curl -s http://localhost:11434/api/tags >/dev/null; then
  echo "→ Démarrage du serveur Ollama…"
  # service permanent (redémarre avec le Mac) ; sinon l'app Ollama ; sinon en arrière-plan
  brew services start ollama >/dev/null 2>&1 || open -a Ollama 2>/dev/null || (nohup ollama serve >/tmp/ollama.log 2>&1 &)
  for i in $(seq 1 20); do curl -s http://localhost:11434/api/tags >/dev/null && break; sleep 1; done
fi
curl -s http://localhost:11434/api/tags >/dev/null || { echo "❌ Ollama ne démarre pas. Ouvre l'app Ollama puis relance la tâche."; exit 1; }

echo "→ Téléchargement du modèle $MODEL (≈2 Go, la première fois seulement)…"
for i in 1 2 3 4 5; do ollama pull "$MODEL" && break; echo "⚠️  Coupure, nouvel essai ($i/5)…"; sleep 5; done
echo "→ Téléchargement du modèle d'embeddings nomic-embed-text (≈300 Mo)…"
for i in 1 2 3 4 5; do ollama pull nomic-embed-text && break; sleep 5; done

[ -f .env ] || cp .env.example .env
sed -i '' -e '/^LLM_PROVIDER=/d' -e '/^OLLAMA_MODEL=/d' -e '/^OLLAMA_EMBED_MODEL=/d' .env
printf "LLM_PROVIDER=ollama\nOLLAMA_MODEL=%s\nOLLAMA_EMBED_MODEL=nomic-embed-text\n" "$MODEL" >> .env

# Les compétences doivent être recalculées par Llama : on repart de données de démo neuves (l'ancienne base est gardée en .bak)
STAMP=$(date +%H%M%S)
[ -f certichain.db ] && mv certichain.db "certichain.db.$STAMP.bak"
[ -f mock_chain.json ] && mv mock_chain.json "mock_chain.json.$STAMP.bak"

echo ""
echo "✅ Llama activé. Redémarre le backend : Terminal → Restart Running Task… → 2 · Lancer le backend"
echo "   (le premier démarrage prend ~1 minute : Llama analyse les 4 diplômes de démo)"
