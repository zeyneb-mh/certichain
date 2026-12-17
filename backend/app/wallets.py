"""Portefeuilles blockchain des universités.

La clé privée de chaque université est stockée au format « keystore » standard d'Ethereum
(le même que MetaMask / Geth) : chiffrée en AES-128, mot de passe dérivé de SECRET_KEY (PBKDF2).
Elle n'est jamais renvoyée par l'API.
"""
from __future__ import annotations

import json

from eth_account import Account

from . import config


def _password() -> str:
    return "certichain-wallets:" + config.SECRET_KEY


def new_wallet() -> tuple[str, str]:
    """Renvoie (adresse, clé privée hex) d'un nouveau portefeuille."""
    acct = Account.create()
    return acct.address, "0x" + bytes(acct.key).hex().removeprefix("0x")


def encrypt_key(private_key: str) -> str:
    keystore = Account.encrypt(private_key, _password(), kdf="pbkdf2", iterations=100_000)
    return json.dumps(keystore)


def decrypt_key(token: str) -> str | None:
    if not token:
        return None
    try:
        return "0x" + bytes(Account.decrypt(json.loads(token), _password())).hex().removeprefix("0x")
    except Exception:
        return None
