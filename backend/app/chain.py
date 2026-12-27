"""Accès à la blockchain. Trois modes :
- mock  : blockchain simulée (fichier JSON), pour développer sans rien installer ;
- local : nœud Hardhat (npx hardhat node) + contrat déployé ;
- amoy  : réseau de test public Polygon Amoy.
"""
from __future__ import annotations

import json
import secrets
import threading
import time
from dataclasses import dataclass
from pathlib import Path

from . import config


@dataclass
class ChainRecord:
    exists: bool
    issuer: str = ""
    issuer_name: str = ""
    issued_at: int = 0
    revoked: bool = False
    revoke_reason: str = ""
    issuer_active: bool = False


class MockChain:
    """Reproduit exactement les règles du smart contract, en mémoire + fichier."""

    mode = "mock"

    def __init__(self, path: Path):
        self.path = path
        self.lock = threading.Lock()
        self.state = {"issuers": {}, "records": {}}
        if path.exists():
            self.state = json.loads(path.read_text())
        self.university_address = "0x70997970C51812dc3A010C7d01b50e0d17dc79C8"

    def _save(self):
        self.path.write_text(json.dumps(self.state, indent=1))

    def _tx(self) -> str:
        return "0x" + secrets.token_hex(32)

    def add_issuer(self, address: str, name: str, wait: bool = True) -> str:
        with self.lock:
            self.state["issuers"][address.lower()] = {"name": name, "active": True}
            self._save()
        return self._tx()

    def remove_issuer(self, address: str) -> str:
        with self.lock:
            if address.lower() in self.state["issuers"]:
                self.state["issuers"][address.lower()]["active"] = False
                self._save()
        return self._tx()

    def fund(self, address: str, amount: float, wait: bool = True) -> str:
        return self._tx()  # pas de frais en mode simulé

    def issuer_info(self, address: str) -> tuple[str, bool]:
        iss = self.state["issuers"].get(address.lower(), {})
        return iss.get("name", ""), bool(iss.get("active"))

    def issue(self, root: bytes, issuer: str | None = None, issuer_key: str | None = None) -> str:
        issuer = (issuer or self.university_address).lower()
        with self.lock:
            if not self.state["issuers"].get(issuer, {}).get("active"):
                raise PermissionError("Université non accréditée")
            key = "0x" + root.hex()
            if key in self.state["records"]:
                raise ValueError("Diplôme déjà émis")
            self.state["records"][key] = {"issuer": issuer, "issuedAt": int(time.time()), "revoked": False, "reason": ""}
            self._save()
        return self._tx()

    def revoke(self, root: bytes, reason: str, issuer: str | None = None, issuer_key: str | None = None) -> str:
        issuer = (issuer or self.university_address).lower()
        with self.lock:
            rec = self.state["records"].get("0x" + root.hex())
            if not rec:
                raise ValueError("Diplôme inconnu")
            if rec["issuer"] != issuer:
                raise PermissionError("Seule l'université émettrice peut révoquer")
            rec["revoked"], rec["reason"] = True, reason
            self._save()
        return self._tx()

    def verify(self, root: bytes) -> ChainRecord:
        rec = self.state["records"].get("0x" + root.hex())
        if not rec:
            return ChainRecord(exists=False)
        iss = self.state["issuers"].get(rec["issuer"], {})
        return ChainRecord(True, rec["issuer"], iss.get("name", ""), rec["issuedAt"], rec["revoked"], rec["reason"], iss.get("active", False))


class Web3Chain:
    def __init__(self, mode: str):
        from web3 import Web3

        self.mode = mode
        if not config.CONTRACT_ADDRESS and not config.DEPLOYMENT_FILE.exists():
            raise RuntimeError("deployment.json introuvable : déployez d'abord le contrat (npm run deploy:local)")
        dep = {"address": config.CONTRACT_ADDRESS} if config.CONTRACT_ADDRESS else json.loads(config.DEPLOYMENT_FILE.read_text())
        self.w3 = Web3(Web3.HTTPProvider(config.RPC_URL, request_kwargs={"timeout": 30}))
        abi = json.loads((Path(__file__).parent / "abi.json").read_text())
        self.contract = self.w3.eth.contract(address=Web3.to_checksum_address(dep["address"]), abi=abi)
        self.authority = self.w3.eth.account.from_key(config.AUTHORITY_PRIVATE_KEY)
        self.university = self.w3.eth.account.from_key(config.UNIVERSITY_PRIVATE_KEY)
        self.university_address = self.university.address

    AMOY_FALLBACK_RPCS = [
        "https://polygon-amoy-public.nodies.app",
        "https://polygon-amoy-bor-rpc.publicnode.com",
        "https://polygon-amoy.drpc.org",
    ]

    def _rpcs(self) -> list[str]:
        urls = [config.RPC_URL]
        if self.mode == "amoy":
            urls += [u for u in self.AMOY_FALLBACK_RPCS if u != config.RPC_URL]
        return urls

    def _switch_rpc(self) -> None:
        """Les serveurs publics gratuits limitent les requêtes : on passe au suivant."""
        from web3 import Web3

        urls = self._rpcs()
        self._rpc_i = (getattr(self, "_rpc_i", 0) + 1) % len(urls)
        self.w3.provider = Web3.HTTPProvider(urls[self._rpc_i], request_kwargs={"timeout": 30})

    def _log(self, msg: str) -> None:
        line = f"{time.strftime('%H:%M:%S')} [chain] {msg}"
        print(line, flush=True)
        try:
            with open(Path(__file__).resolve().parent.parent / "chain.log", "a") as f:
                f.write(line + "\n")
        except OSError:
            pass

    def _retry(self, action, attempts: int = 5, what: str = ""):
        last = None
        for i in range(attempts):
            try:
                return action()
            except RuntimeError:
                raise  # refus du contrat : inutile de réessayer
            except Exception as e:  # limite de requêtes, délai dépassé, serveur indisponible…
                last = e
                low = str(e).lower()
                if "exceeds allowance" in low or "insufficient funds" in low:
                    self._log(f"{what} : solde insuffisant ({str(e)[:120]})")
                    raise RuntimeError("Solde de POL insuffisant pour payer les frais") from e
                if "execution reverted" in low:
                    raise RuntimeError(f"Refusé par le contrat : {str(e)[:160]}") from e
                self._log(f"{what} essai {i + 1} échoué via {self.w3.provider.endpoint_uri} : {e.__class__.__name__}: {str(e)[:160]}")
                if len(self._rpcs()) > 1:
                    self._switch_rpc()
                time.sleep(1 + i)
        raise last

    def _fees(self) -> dict:
        """Prix du gas : prix du réseau + 15 % (au moins 30 gwei, Polygon bloque les prix trop bas)."""
        if self.mode != "amoy":
            return {}
        price = max(int(self._retry(lambda: self.w3.eth.gas_price, what="prix du gas") * 1.15), 30_000_000_000)
        return {"gasPrice": price}

    def _next_nonce(self, address: str) -> int:
        """Nonce suivant : d'après la chaîne, mais jamais en dessous de ce que ce serveur a déjà envoyé."""
        if not hasattr(self, "_sent_nonces"):
            self._sent_nonces, self._nonce_lock = {}, threading.Lock()
        chain_n = self._retry(lambda: self.w3.eth.get_transaction_count(address, "latest"), what="nonce")
        n = max(chain_n, self._sent_nonces.get(address, -1) + 1)
        self._sent_nonces[address] = n
        return n

    def _wait_receipt(self, h, what: str):
        receipt = self._retry(lambda: self.w3.eth.wait_for_transaction_receipt(h, timeout=60, poll_latency=1),
                              attempts=2, what=f"{what} (attente du bloc)")
        ok = receipt.status == 1
        self._log(f"{what} {'confirmée' if ok else 'REFUSÉE par le contrat'} (bloc {receipt.blockNumber})")
        if not ok:
            raise RuntimeError("Transaction refusée par le contrat")
        return receipt

    def _transact(self, build, account, wait: bool = True, what: str = "transaction") -> str:
        """Signe et envoie une transaction. wait=False : répond dès l'envoi, la confirmation se fait en arrière-plan."""
        if not hasattr(self, "_nonce_lock"):
            self._sent_nonces, self._nonce_lock = {}, threading.Lock()
        if self.mode == "amoy" and account.address != self.authority.address:
            self._top_up(account.address)
        with self._nonce_lock:
            fees = self._fees()
            nonce = self._next_nonce(account.address)
            tx_dict = self._retry(lambda: build(nonce, fees), what=f"{what} (préparation)")
            signed = account.sign_transaction(tx_dict)

            def send():
                try:
                    self.w3.eth.send_raw_transaction(signed.raw_transaction)
                except Exception as e:
                    msg = str(e).lower()
                    if "already known" not in msg and "nonce too low" not in msg:
                        raise

            self._retry(send, what=f"{what} (envoi)")
        h = signed.hash
        tx = "0x" + bytes(h).hex().removeprefix("0x")
        self._log(f"{what} envoyée : {tx} (nonce {nonce}, {fees.get('gasPrice', 0) // 10**9} gwei)")
        if wait:
            self._wait_receipt(h, what)
        else:
            threading.Thread(target=lambda: self._safe_wait(h, what), daemon=True).start()
        return tx

    def _top_up(self, address: str) -> None:
        """Une université presque à sec reçoit automatiquement des POL du ministère avant de signer."""
        bal = self._retry(lambda: self.w3.eth.get_balance(address), what="solde université")
        need = self.w3.to_wei(config.UNIVERSITY_MIN_BALANCE, "ether")
        if bal >= need:
            return
        self._log(f"solde de {address} faible ({self.w3.from_wei(bal, 'ether'):.4f} POL) : recharge de {config.UNIVERSITY_FUNDING} POL")
        try:
            self.fund(address, config.UNIVERSITY_FUNDING, wait=True)
        except Exception as e:  # ministère à sec : on tente quand même la transaction avec le solde restant
            self._log(f"recharge impossible ({e.__class__.__name__}) : le ministère manque de POL de test")
            return
        auth = self._retry(lambda: self.w3.eth.get_balance(self.authority.address), what="solde ministère")
        self._log(f"solde du ministère après recharge : {self.w3.from_wei(auth, 'ether'):.4f} POL")

    def _safe_wait(self, h, what):
        try:
            self._wait_receipt(h, what)
        except Exception as e:
            self._log(f"{what} : confirmation non reçue ({e.__class__.__name__}: {str(e)[:160]})")

    def _send(self, fn, account, wait: bool = True, what: str = "transaction") -> str:
        return self._transact(
            lambda nonce, fees: fn.build_transaction(
                {"from": account.address, "nonce": nonce, "chainId": self.w3.eth.chain_id, **fees}
            ),
            account, wait, what,
        )

    def add_issuer(self, address: str, name: str, wait: bool = True) -> str:
        from web3 import Web3

        return self._send(self.contract.functions.addIssuer(Web3.to_checksum_address(address), name), self.authority,
                          wait, f"accréditation de {name}")

    def remove_issuer(self, address: str) -> str:
        from web3 import Web3

        return self._send(self.contract.functions.removeIssuer(Web3.to_checksum_address(address)), self.authority,
                          True, "retrait d'accréditation")

    def _signer(self, issuer_key: str | None):
        # chaque université signe avec SA clé ; à défaut, la clé de l'université par défaut (.env)
        return self.w3.eth.account.from_key(issuer_key) if issuer_key else self.university

    def issue(self, root: bytes, issuer: str | None = None, issuer_key: str | None = None) -> str:
        return self._send(self.contract.functions.issue(root), self._signer(issuer_key), True, "émission")

    def revoke(self, root: bytes, reason: str, issuer: str | None = None, issuer_key: str | None = None) -> str:
        return self._send(self.contract.functions.revoke(root, reason), self._signer(issuer_key), True, "révocation")

    def fund(self, address: str, amount: float, wait: bool = True) -> str:
        """Le ministère envoie un peu de POL/ETH à une université pour payer ses frais de transaction."""
        from web3 import Web3

        return self._transact(
            lambda nonce, fees: {
                "from": self.authority.address,
                "to": Web3.to_checksum_address(address),
                "value": self.w3.to_wei(amount, "ether"),
                "nonce": nonce,
                "chainId": self.w3.eth.chain_id,
                "gas": 21000,
                "gasPrice": fees.get("gasPrice") or self.w3.eth.gas_price,
            },
            self.authority, wait, "envoi de POL",
        )

    def issuer_info(self, address: str) -> tuple[str, bool]:
        from web3 import Web3

        name, active = self._retry(what="lecture université", action=lambda: self.contract.functions.issuers(Web3.to_checksum_address(address)).call())
        return name, active

    def verify(self, root: bytes) -> ChainRecord:
        r = self._retry(lambda: self.contract.functions.verify(root).call(), what="vérification")
        return ChainRecord(r[0], r[1], r[2], int(r[3]), r[4], r[5], r[6])


_chain = None


def get_chain():
    global _chain
    if _chain is None:
        if config.CHAIN_MODE == "mock":
            _chain = MockChain(config.BASE_DIR / "mock_chain.json")
        else:
            _chain = Web3Chain(config.CHAIN_MODE)
    return _chain
