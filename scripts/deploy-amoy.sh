#!/bin/bash
# Déploie CertiChain sur Polygon Amoy (réseau de TEST public) et branche le backend dessus.
# Pré-requis : contracts/.env rempli (voir contracts/.env.example) avec la clé d'un portefeuille de TEST
# qui possède quelques POL de test (faucet gratuit).
set -e
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/contracts"

if [ ! -f .env ] || ! grep -q '^DEPLOYER_PRIVATE_KEY=0x[0-9a-fA-F]\{64\}' .env; then
  [ -f .env ] || cp .env.example .env
  echo "❌ Il manque le portefeuille de test dans contracts/.env"
  echo "   Lance d'abord la tâche « 8a · Créer le portefeuille de test (Amoy) »."
  exit 1
fi
set -a; source .env; set +a

echo "→ Recherche des serveurs Polygon Amoy qui répondent…"
RPCS=()
for U in https://polygon-amoy-bor-rpc.publicnode.com https://polygon-amoy.api.onfinality.io/public https://polygon-amoy-public.nodies.app https://polygon-amoy.drpc.org https://rpc-amoy.polygon.technology; do
  R=$(curl -s -m 12 -X POST -H 'Content-Type: application/json' -d '{"id":1,"jsonrpc":"2.0","method":"eth_chainId"}' "$U" || true)
  if echo "$R" | grep -qi '"0x13882"'; then RPCS+=("$U"); echo "   ✓ $U"; else echo "   ✗ $U ne répond pas"; fi
done
if [ ${#RPCS[@]} -eq 0 ]; then
  echo "❌ Aucun serveur Polygon Amoy joignable. Vérifie la connexion Internet du Mac (Wi-Fi), puis relance la tâche 8."
  exit 1
fi
export AMOY_RPC_URL="${RPCS[0]}"

echo "→ Vérification du solde du portefeuille de test…"
BAL=$("$ROOT/backend/.venv/bin/python" -c "
import os
from web3 import Web3
from eth_account import Account
w3 = Web3(Web3.HTTPProvider(os.environ['AMOY_RPC_URL'], request_kwargs={'timeout': 20}))
a = Account.from_key(os.environ['DEPLOYER_PRIVATE_KEY']).address
print(a, w3.from_wei(w3.eth.get_balance(a), 'ether'))
")
echo "   $BAL POL"
if python3 -c "import sys; sys.exit(0 if float('${BAL##* }') >= 0.1 else 1)"; then :; else
  echo "❌ Solde insuffisant : il faut au moins 0,1 POL de test (idéalement 0,2)."
  echo "   Va sur https://faucet.polygon.technology (réseau Amoy) avec l'adresse ci-dessus, puis relance la tâche 8."
  exit 1
fi

echo "→ Installation de Hardhat…";   npm install --no-audit --no-fund --silent
echo "→ Tests du contrat…";          npx hardhat test
echo "→ Déploiement sur Polygon Amoy (30 s à 2 min)…"
DEPLOYED=""
for U in "${RPCS[@]}"; do
  export AMOY_RPC_URL="$U"
  echo "   via $U"
  if perl -e "alarm shift; exec @ARGV" 240 npx hardhat run scripts/deploy.js --network amoy; then DEPLOYED="$U"; break; fi
  echo "   ⚠️  échec avec ce serveur, essai du suivant…"
  sleep 3
done
if [ -z "$DEPLOYED" ]; then
  echo "❌ Le déploiement a échoué sur tous les serveurs. Réessaie dans quelques minutes."
  exit 1
fi
sed -i '' -e '/^AMOY_RPC_URL=/d' .env && echo "AMOY_RPC_URL=$DEPLOYED" >> .env

cd "$ROOT/backend"
[ -f .env ] || cp .env.example .env
sed -i '' -e '/^CHAIN_MODE=/d' -e '/^RPC_URL=/d' -e '/^AUTHORITY_PRIVATE_KEY=/d' -e '/^UNIVERSITY_PRIVATE_KEY=/d' .env
printf "CHAIN_MODE=amoy\nRPC_URL=%s\nAUTHORITY_PRIVATE_KEY=%s\nUNIVERSITY_PRIVATE_KEY=%s\n" \
  "$AMOY_RPC_URL" "$DEPLOYER_PRIVATE_KEY" "$DEPLOYER_PRIVATE_KEY" >> .env
STAMP=$(date +%H%M%S)
[ -f certichain.db ] && mv certichain.db "certichain.db.$STAMP.bak"
[ -f mock_chain.json ] && mv mock_chain.json "mock_chain.json.$STAMP.bak"

ADDR=$(python3 -c "import json;print(json.load(open('deployment.json'))['address'])")
echo ""
echo "✅ Contrat déployé : https://amoy.polygonscan.com/address/$ADDR"
echo "   Redémarre le backend : Terminal → Restart Running Task… → 2 · Lancer le backend"
echo "   (au démarrage, les universités et diplômes de démo sont inscrits sur Amoy : 2 à 3 minutes)"
