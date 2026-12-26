"""IA : résumé des compétences, embeddings, explication des résultats de recherche.

Fournisseurs : OpenAI (ou toute API compatible), Ollama (Llama en local), ou mode hors ligne
(règles + vecteurs simples) pour développer sans clé ni coût.
"""
from __future__ import annotations

import hashlib
import json
import math
import re
import unicodedata
from typing import Any

import httpx

from . import config

# ---------------------------------------------------------------- appels bas niveau


def _chat(system: str, user: str) -> str:
    if config.LLM_PROVIDER == "openai":
        r = httpx.post(
            f"{config.OPENAI_BASE_URL}/chat/completions",
            headers={"Authorization": f"Bearer {config.OPENAI_API_KEY}"},
            json={
                "model": config.OPENAI_MODEL,
                "temperature": 0.2,
                "response_format": {"type": "json_object"},
                "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}],
            },
            timeout=60,
        )
        r.raise_for_status()
        return r.json()["choices"][0]["message"]["content"]
    if config.LLM_PROVIDER == "ollama":
        r = httpx.post(
            f"{config.OLLAMA_URL}/api/chat",
            json={
                "model": config.OLLAMA_MODEL,
                "stream": False,
                "format": "json",
                "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}],
            },
            timeout=180,
        )
        r.raise_for_status()
        return r.json()["message"]["content"]
    raise RuntimeError("offline")


def _embed_remote(text: str) -> list[float]:
    if config.LLM_PROVIDER == "openai":
        r = httpx.post(
            f"{config.OPENAI_BASE_URL}/embeddings",
            headers={"Authorization": f"Bearer {config.OPENAI_API_KEY}"},
            json={"model": config.OPENAI_EMBED_MODEL, "input": text},
            timeout=60,
        )
        r.raise_for_status()
        return r.json()["data"][0]["embedding"]
    r = httpx.post(
        f"{config.OLLAMA_URL}/api/embeddings", json={"model": config.OLLAMA_EMBED_MODEL, "prompt": text}, timeout=120
    )
    r.raise_for_status()
    return r.json()["embedding"]


# ---------------------------------------------------------------- mode hors ligne

# mot-clé (sans accents, minuscules) -> (compétence, catégorie)
SKILL_RULES: list[tuple[str, str, str]] = [
    ("intelligence artificielle", "Intelligence artificielle", "IA & Data"),
    ("machine learning", "Machine learning", "IA & Data"),
    ("apprentissage automatique", "Machine learning", "IA & Data"),
    ("deep learning", "Deep learning", "IA & Data"),
    ("reseaux de neurones", "Deep learning", "IA & Data"),
    ("nlp", "Traitement du langage naturel", "IA & Data"),
    ("langage naturel", "Traitement du langage naturel", "IA & Data"),
    ("vision", "Vision par ordinateur", "IA & Data"),
    ("data", "Analyse de données", "IA & Data"),
    ("donnees", "Analyse de données", "IA & Data"),
    ("big data", "Big Data", "IA & Data"),
    ("statistique", "Statistiques", "IA & Data"),
    ("securite", "Cybersécurité", "Sécurité"),
    ("cyber", "Cybersécurité", "Sécurité"),
    ("cryptographie", "Cryptographie", "Sécurité"),
    ("pentest", "Tests d'intrusion", "Sécurité"),
    ("intrusion", "Tests d'intrusion", "Sécurité"),
    ("reseau", "Réseaux informatiques", "Infrastructure"),
    ("cloud", "Cloud computing", "Infrastructure"),
    ("devops", "DevOps", "Infrastructure"),
    ("docker", "Conteneurs (Docker)", "Infrastructure"),
    ("kubernetes", "Kubernetes", "Infrastructure"),
    ("linux", "Administration Linux", "Infrastructure"),
    ("blockchain", "Blockchain", "Blockchain"),
    ("solidity", "Smart contracts (Solidity)", "Blockchain"),
    ("smart contract", "Smart contracts (Solidity)", "Blockchain"),
    ("mobile", "Développement mobile", "Développement"),
    ("android", "Développement Android", "Développement"),
    ("flutter", "Flutter", "Développement"),
    ("kotlin", "Kotlin", "Développement"),
    ("web", "Développement web", "Développement"),
    ("java", "Java", "Développement"),
    ("python", "Python", "Développement"),
    ("genie logiciel", "Génie logiciel", "Développement"),
    ("uml", "Modélisation UML", "Développement"),
    ("base de donnees", "Bases de données", "Développement"),
    ("sql", "SQL", "Développement"),
    ("algorithm", "Algorithmique", "Fondamentaux"),
    ("compilation", "Compilation", "Fondamentaux"),
    ("systeme", "Systèmes d'exploitation", "Fondamentaux"),
    ("gestion de projet", "Gestion de projet", "Transversal"),
    ("agile", "Méthodes agiles", "Transversal"),
    ("scrum", "Méthodes agiles", "Transversal"),
    ("anglais", "Anglais professionnel", "Transversal"),
    ("communication", "Communication", "Transversal"),
    ("entrepreneuriat", "Entrepreneuriat", "Transversal"),
]

SYNONYMS = {
    "ia": "intelligence artificielle",
    "ai": "intelligence artificielle",
    "ml": "machine learning",
    "cybersecurite": "securite cyber",
    "cybersecurity": "securite cyber",
    "security": "securite",
    "dev": "developpement",
    "developer": "developpement",
    "developpeur": "developpement",
}


def _fold(text: str) -> str:
    text = unicodedata.normalize("NFKD", text.lower())
    return "".join(c for c in text if not unicodedata.combining(c))


def _diploma_text(fields: dict[str, Any]) -> str:
    parts = []
    for k in ("degree", "specialty", "honors", "final_project"):
        if fields.get(k):
            parts.append(str(fields[k]))
    parts += [str(m) for m in fields.get("modules", [])]
    return " . ".join(parts)


def _offline_skills(fields: dict[str, Any]) -> dict:
    text = _fold(_diploma_text(fields))
    found: dict[str, dict] = {}
    for kw, skill, cat in SKILL_RULES:
        if kw in text and skill not in found:
            hits = text.count(kw)
            found[skill] = {"name": skill, "category": cat, "level": "Avancé" if hits >= 2 else "Intermédiaire"}
    skills = list(found.values())
    top = ", ".join(s["name"] for s in skills[:4]) or "des compétences générales en informatique"
    summary = (
        f"Titulaire d'un {fields.get('degree', 'diplôme')} en {fields.get('specialty', '')} "
        f"({fields.get('institution', '')}, {fields.get('graduation_year', '')}). "
        f"Compétences principales : {top}."
    )
    return {"summary": summary, "skills": skills, "provider": "offline"}


def _offline_embed(text: str, dim: int = 384) -> list[float]:
    text = _fold(text)
    words = re.findall(r"[a-z0-9]+", text)
    words = " ".join(SYNONYMS.get(w, w) for w in words).split()
    vec = [0.0] * dim
    grams = words + [f"{a} {b}" for a, b in zip(words, words[1:])]
    for g in grams:
        if len(g) < 3:
            continue
        h = int(hashlib.md5(g.encode()).hexdigest(), 16)
        vec[h % dim] += 1.0 if " " not in g else 1.5
    norm = math.sqrt(sum(v * v for v in vec)) or 1.0
    return [v / norm for v in vec]


# ---------------------------------------------------------------- API publique du module

SKILLS_SYSTEM = """Tu es un expert RH. À partir du contenu d'un diplôme, tu produis un profil de compétences.
Réponds UNIQUEMENT en JSON : {"summary": "3 phrases max en français",
"skills": [{"name": "...", "category": "IA & Data|Sécurité|Développement|Infrastructure|Blockchain|Fondamentaux|Transversal", "level": "Intermédiaire|Avancé"}],
"summary_en": "same summary in English", "summary_ar": "نفس الملخص بالعربية"}
N'invente rien qui ne soit pas justifié par le diplôme. 6 à 12 compétences."""


def _concepts(text: str) -> set[str]:
    t = _fold(text)
    t = " ".join(SYNONYMS.get(w, w) for w in re.findall(r"[a-z0-9]+", t))
    return {skill for kw, skill, _ in SKILL_RULES if kw in t}


def ground_skills(fields: dict[str, Any], skills: list[dict]) -> tuple[list[dict], list[str]]:
    """Anti-hallucination : retire les compétences du LLM qui ne s'appuient sur rien dans le diplôme certifié.
    Une compétence est gardée si elle ne relève d'aucun domaine connu (ex. « Développement logiciel »)
    ou si au moins un de ses domaines apparaît réellement dans le diplôme."""
    certified = _concepts(_diploma_text(fields))
    kept, removed = [], []
    for s in skills:
        c = _concepts(s.get("name", ""))
        if not c or c & certified:
            kept.append(s)
        else:
            removed.append(s.get("name", ""))
    return kept, removed


def summarize_skills(fields: dict[str, Any]) -> dict:
    if config.LLM_PROVIDER == "offline":
        return _offline_skills(fields)
    try:
        content = json.dumps({k: v for k, v in fields.items() if k not in ("date_of_birth",)}, ensure_ascii=False)
        data = json.loads(_chat(SKILLS_SYSTEM, content))
        data["skills"], data["removed_unverified"] = ground_skills(fields, data.get("skills", []))
        data["provider"] = config.LLM_PROVIDER
        return data
    except Exception:
        return _offline_skills(fields)


def profile_text(fields: dict[str, Any], skills: dict | None) -> str:
    names = ", ".join(s["name"] for s in (skills or {}).get("skills", []))
    return f"{_diploma_text(fields)} . Compétences : {names}"


def embed(text: str) -> list[float]:
    if "groq.com" in config.OPENAI_BASE_URL:  # Groq ne propose pas d'embeddings : vecteurs locaux
        return _offline_embed(text)
    if config.LLM_PROVIDER == "offline":
        return _offline_embed(text)
    try:
        return _embed_remote(text)
    except Exception:
        return _offline_embed(text)


def query_concepts(query: str) -> set[str]:
    """Compétences visées par une requête en langage naturel (mode hors ligne)."""
    q = _fold(query)
    q = " ".join(SYNONYMS.get(w, w) for w in re.findall(r"[a-z0-9]+", q))
    return {skill for kw, skill, _ in SKILL_RULES if kw in q}


def concept_score(query: str, profile: str) -> float | None:
    """Part des compétences demandées que le profil (diplôme + compétences) couvre réellement."""
    wanted = query_concepts(query)
    if not wanted:
        return None
    return len(wanted & query_concepts(profile)) / len(wanted)


def cosine(a: list[float], b: list[float]) -> float:
    if len(a) != len(b):
        return 0.0
    dot = sum(x * y for x, y in zip(a, b))
    na = math.sqrt(sum(x * x for x in a)) or 1.0
    nb = math.sqrt(sum(y * y for y in b)) or 1.0
    return dot / (na * nb)


EXPLAIN_SYSTEM = """Tu aides un recruteur. Pour chaque candidat, explique en UNE phrase courte en français
pourquoi il correspond (ou pas) à la requête, en citant ses compétences réelles.
Commence la phrase par le prénom du candidat. N'écris jamais son identifiant ni le mot « candidat ».
Réponds en JSON : {"explanations": {"<id>": "phrase", ...}} où <id> est la valeur du champ "id"."""


def explain_matches(query: str, candidates: list[dict]) -> dict[str, str]:
    def offline() -> dict[str, str]:
        q = _fold(query)
        q = " ".join(SYNONYMS.get(w, w) for w in re.findall(r"[a-z0-9]+", q))
        out = {}
        for c in candidates:
            matched = [s for s in c["skills"] if any(w in _fold(s) for w in q.split() if len(w) > 3)]
            if matched:
                out[str(c["id"])] = "Correspond grâce à : " + ", ".join(matched[:4]) + "."
            else:
                out[str(c["id"])] = "Profil proche : " + ", ".join(c["skills"][:3]) + "."
        return out

    if config.LLM_PROVIDER == "offline" or not candidates:
        return offline()
    try:
        payload = json.dumps({"requete": query, "candidats": candidates}, ensure_ascii=False)
        return json.loads(_chat(EXPLAIN_SYSTEM, payload)).get("explanations", {}) or offline()
    except Exception:
        return offline()
