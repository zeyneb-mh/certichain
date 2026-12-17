"""Arbre de Merkle des champs d'un diplôme -> divulgation sélective.

Chaque champ devient une feuille : keccak256(sel || clé || 0x00 || valeur JSON canonique).
La racine (bytes32) est la seule chose inscrite sur la blockchain.
Pour cacher un champ, on partage sa feuille (son empreinte) au lieu de sa valeur :
le vérificateur peut quand même recalculer la racine.
"""
from __future__ import annotations

import json
import secrets
from typing import Any

from eth_hash.auto import keccak


def canonical(value: Any) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def new_salt() -> str:
    return secrets.token_hex(16)


def leaf_hash(key: str, value: Any, salt: str) -> bytes:
    return keccak(bytes.fromhex(salt) + key.encode() + b"\x00" + canonical(value).encode())


def _pair(a: bytes, b: bytes) -> bytes:
    # Paires triées : la preuve ne dépend pas de l'ordre gauche/droite (comme OpenZeppelin).
    return keccak(a + b) if a <= b else keccak(b + a)


def root_from_leaves(leaves: list[bytes]) -> bytes:
    if not leaves:
        raise ValueError("aucune feuille")
    level = sorted(leaves)
    while len(level) > 1:
        nxt = [_pair(level[i], level[i + 1]) for i in range(0, len(level) - 1, 2)]
        if len(level) % 2:
            nxt.append(level[-1])
        level = nxt
    return level[0]


def compute_root(fields: dict[str, Any], salts: dict[str, str]) -> bytes:
    return root_from_leaves([leaf_hash(k, v, salts[k]) for k, v in fields.items()])


def build_disclosure(fields: dict[str, Any], salts: dict[str, str], disclosed: list[str]) -> dict:
    """Ce que reçoit le vérificateur : valeurs + sels des champs montrés, empreintes des champs cachés."""
    shown = {k: {"value": fields[k], "salt": salts[k]} for k in fields if k in disclosed}
    hidden = {k: "0x" + leaf_hash(k, fields[k], salts[k]).hex() for k in fields if k not in disclosed}
    return {"disclosed": shown, "hidden": hidden}


def root_from_disclosure(disclosure: dict) -> bytes:
    leaves = [leaf_hash(k, d["value"], d["salt"]) for k, d in disclosure["disclosed"].items()]
    leaves += [bytes.fromhex(h[2:]) for h in disclosure["hidden"].values()]
    return root_from_leaves(leaves)
