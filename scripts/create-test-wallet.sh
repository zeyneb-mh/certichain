#!/bin/bash
# Crée un portefeuille de TEST pour Polygon Amoy, directement sur ce Mac.
# La clé privée est écrite dans contracts/.env (jamais affichée, jamais envoyée).
# Seule l'adresse publique est affichée (et copiée dans le presse-papiers).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PY="$ROOT/backend/.venv/bin/python"
ENVF="$ROOT/contracts/.env"
[ -f "$ENVF" ] || cp "$ROOT/contracts/.env.example" "$ENVF"

ADDR=$(ENVF="$ENVF" "$PY" - <<'PYEOF'
import os, re
from eth_account import Account
p = os.environ["ENVF"]
txt = open(p).read()
m = re.search(r"^DEPLOYER_PRIVATE_KEY=(0x[0-9a-fA-F]{64})\s*$", txt, re.M)
if m:
    acct = Account.from_key(m.group(1))          # portefeuille déjà présent : on le garde
else:
    acct = Account.create()
    key = "0x" + acct.key.hex().removeprefix("0x")
    lines = [l for l in txt.splitlines() if not l.startswith("DEPLOYER_PRIVATE_KEY=")]
    if not any(l.startswith("AMOY_RPC_URL=") and len(l) > 13 for l in lines):
        lines = [l for l in lines if not l.startswith("AMOY_RPC_URL=")]
        lines.append("AMOY_RPC_URL=https://polygon-amoy.drpc.org")
    lines.append("DEPLOYER_PRIVATE_KEY=" + key)
    open(p, "w").write("\n".join(lines) + "\n")
print(acct.address)
PYEOF
)
chmod 600 "$ENVF"
echo "$ADDR" > "$ROOT/contracts/wallet-address.txt"
printf "%s" "$ADDR" | pbcopy 2>/dev/null || true

echo ""
echo "✅ Portefeuille de test prêt (clé enregistrée dans contracts/.env, non affichée)."
echo ""
echo "   Adresse publique : $ADDR"
echo "   (déjà copiée dans le presse-papiers)"
echo ""
echo "→ Étape suivante : demande des POL de test gratuits pour cette adresse."
echo "  Le site du faucet s'ouvre : choisis « Amoy », colle l'adresse (Cmd+V), valide."
echo "  Il faut environ 0,2 POL. Puis lance la tâche « 8 · Déployer sur Polygon Amoy »."
echo ""
echo "  Voir le solde : https://amoy.polygonscan.com/address/$ADDR"
open "https://faucet.polygon.technology/" 2>/dev/null || true
