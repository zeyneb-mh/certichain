# Backend & Module IA — CertiChain

API REST développée avec **FastAPI**, **SQLModel (SQLite)**, **Web3.py** (Ethereum / Polygon Amoy), **ReportLab / pypdf** et un module **IA** compatible Ollama (Llama 3.2), OpenAI ou mode hors ligne (`offline`).

## 1. Architecture du backend (`backend/app/`)

- `config.py` : chargement des variables d'environnement depuis `.env`.
- `models.py` : modèles de base de données SQLite (`User`, `Diploma`, `Share`, `Verification`).
- `accounts.py` : création des comptes utilisateurs et des portefeuilles blockchain des universités.
- `auth.py` : hachage sécurisé des mots de passe et authentification par jeton **JWT**.
- `merkle.py` : calcul de l'arbre de Merkle (`keccak256`) et génération/vérification des preuves de divulgation sélective.
- `pdf.py` : génération du diplôme PDF A4 paysage avec QR code (`ReportLab`), extraction et comparaison champ par champ (`pypdf`), et simulation de falsification (`?forged=true` pour la démonstration).
- `wallets.py` : génération de portefeuilles Ethereum et chiffrement des clés privées au format *keystore* standard (AES-128 + PBKDF2 à 100 000 itérations).
- `chain.py` & `abi.json` : accès au smart contract `CertiChain.sol` selon 3 modes (`mock`, `local` Hardhat, `amoy` Polygon Amoy avec basculement RPC et recharge automatique de POL).
- `llm.py` : résumé des compétences avec filtre anti-hallucination (`ground_skills`), embeddings (384D en mode `offline`), recherche hybride (60 % concepts certifiés + 40 % similarité cosinus) et explications recruteurs.
- `main.py` : routes FastAPI et initialisation automatique au démarrage (`init_db()` + `seed()`).
- `seed.py` : jeu de données de démonstration idempotent (ISI, ENSI, INSAT, 7 étudiants, 3 entreprises ; mot de passe : `demo1234`).

## 2. Principales routes de l'API

| Espace / Rôle | Routes principales | Description |
| --- | --- | --- |
| **Général** | `GET /health`, `POST /auth/login`, `GET /me` | État du serveur, connexion (JWT) et profil connecté. |
| **Ministère (`admin`)** | `GET/POST /issuers`, `DELETE /issuers/{address}`, `POST /admin/universities`, `GET/POST /admin/employers` | Gestion des universités accréditées et des entreprises. |
| **Université (`university`)** | `POST /diplomas`, `GET /university/diplomas`, `POST /diplomas/{id}/revoke`, `GET/POST /university/students` | Ajout d'étudiants, émission et révocation de diplômes sur la blockchain. |
| **Étudiant (`student`)** | `GET /me/diplomas`, `GET /diplomas/{id}/pdf`, `POST/GET /diplomas/{id}/share`, `DELETE /shares/{id}`, `GET /me/verifications`, `PATCH /me/visibility` | Consultation, téléchargement PDF, partage par QR code sélectif et gestion du consentement. |
| **Vérification (Public / Entreprise)** | `GET /verify/{token}`, `GET /verify/id/{public_id}`, `POST /verify/pdf` | Vérification de QR codes (preuve Merkle) ou détection de falsification sur un PDF importé. |
| **Entreprise (`employer`)** | `POST /search` | Recherche sémantique de candidats visibles et non révoqués avec explications IA. |

## 3. Démarrage rapide

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

La documentation interactive Swagger est disponible sur `http://localhost:8000/docs`.

## 4. Modes de fonctionnement (`.env`)

- **`CHAIN_MODE`** :
  - `mock` : blockchain simulée dans `mock_chain.json` (idéal pour le développement).
  - `local` : nœud local Hardhat.
  - `amoy` : réseau de test public Polygon Amoy.
- **`LLM_PROVIDER`** :
  - `offline` : règles par mots-clés et vecteurs locaux (sans clé API ni installation).
  - `ollama` : modèle local (ex. Llama 3.2).
  - `openai` : API OpenAI ou compatible.

## 5. Tests automatisés

```bash
cd backend
pytest -v
```