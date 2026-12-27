# CertiChain — Vérification intelligente des diplômes

> Le diplôme qui prouve lui-même qu'il est vrai.

CertiChain est une application mobile qui rend les diplômes **infalsifiables** et **vérifiables en quelques secondes**.
L'université émet un diplôme numérique et inscrit son empreinte sur la blockchain **Polygon**. L'étudiant le
partage par **QR code**, et l'entreprise le vérifie instantanément. Une **IA (Llama)** résume les
compétences certifiées et permet de chercher des candidats en langage naturel.

Projet du module **Développement mobile 2026/2027**, ENSI, II3 Génie logiciel, encadré par **Mme Amina Jarraya**.
Sujet 2 : *CertiChain, vérification intelligente des diplômes et certificats*.

## Équipe

- Zeyneb Mhedhbi
- Salma Rezgui
- Tasnim Bouzamoucha

**Version en ligne :** le serveur tourne sur https://certichain-api-m8zu.onrender.com et l'app s'y connecte
par défaut : il suffit d'installer l'app (iPhone ou APK Android) et de se connecter avec un
[compte de démonstration](#comptes-de-démonstration). Détails dans [Version en ligne](#version-en-ligne).

**Vidéos de démonstration :**
- [Démo complète de l'application sur iPhone](https://drive.google.com/file/d/1cyggdWdzA7C0JvlpEo1Kw6oVI4h_-l0W/view?usp=sharing) (6 min) : création d'une université et d'un étudiant, identifiants et codes reçus par e-mail, émission, partage avec moyenne cachée, vérification, PDF falsifié détecté, recherche IA, révocation et journal
- [Transactions du contrat sur Polygonscan](https://drive.google.com/file/d/1eyLOZuRS80dZLOftonbPIbI3-2-VEgRU/view?usp=sharing)

---

## Sommaire

1. [Fonctionnalités](#fonctionnalités)
2. [Architecture](#architecture)
3. [Technologies](#technologies)
4. [Structure du dépôt](#structure-du-dépôt)
5. [Installation (une seule fois)](#installation-une-seule-fois)
6. [Lancer le projet](#lancer-le-projet)
7. [Version en ligne](#version-en-ligne)
8. [Comptes de démonstration](#comptes-de-démonstration)
9. [Blockchain Polygon Amoy](#blockchain-polygon-amoy)
10. [Intelligence artificielle](#intelligence-artificielle)
11. [Tests](#tests)
12. [Dépannage](#dépannage)

---

## Fonctionnalités

### Ce que demande le sujet, et où c'est fait

| Exigence du sujet | Réalisation |
| --- | --- |
| L'université émet un diplôme numérique | Espace Institut → « Émettre un diplôme » |
| Le hash est inscrit sur la blockchain | Contrat Solidity déployé sur Polygon Amoy, signé par l'université |
| L'étudiant partage par QR code | Espace Étudiant → « Partager » (QR à durée limitée) |
| L'entreprise vérifie | Espace Entreprise → scan QR ou import PDF, verdict immédiat |
| Un LLM résume les compétences | Llama 3.2 en local, avec filtre anti-hallucination |
| Recherche de candidats en langage naturel | Espace Entreprise → « Trouver des candidats » |

### Accueil et connexion

- Page d'accueil animée avec 4 espaces : **Ministère**, **Institut**, **Étudiant**, **Entreprise**.
- Chaque espace n'accepte que les comptes de son rôle (message « Mauvais espace » sinon).
- Champs vides à l'ouverture : un toucher sur « E-mail » propose les **comptes enregistrés** de cet espace
  (« Se souvenir de moi », stockage chiffré dans le trousseau de l'iPhone / Keystore Android) ; chaque compte
  peut être oublié d'un geste.
- Vérification du format de l'e-mail avant l'envoi.
- **Code de vérification par e-mail** (6 chiffres, valable 10 minutes, 5 essais) : à chaque connexion pour les
  espaces Ministère et Institut, et à la première connexion d'un nouveau compte pour valider son adresse.
- Déconnexion avec confirmation dans chaque espace.
- L'app se connecte directement au serveur en ligne, sans réglage.

### Espace Ministère

- Liste des universités avec leur adresse blockchain et leur statut.
- **Ajouter une université** : création du compte et d'un portefeuille blockchain, accréditation sur Polygon,
  envoi de POL pour ses frais.
- **Retirer une accréditation** : inscrit sur la blockchain ; ses diplômes deviennent « Université non accréditée ».
- Gestion des entreprises (comptes recruteurs).
- Chaque nouveau compte (université ou entreprise) reçoit **ses identifiants par e-mail**, avec un mot de passe
  aléatoire.

### Espace Institut (université)

- Liste des diplômes émis et de leur statut.
- **Ajouter un étudiant** (visible ou non par les recruteurs) : l'étudiant reçoit ses identifiants par e-mail.
- **Émettre un diplôme** : diplôme, spécialité, année, mention, moyenne, date de naissance, modules, projet de
  fin d'études → empreinte inscrite sur Polygon, PDF officiel généré, compétences analysées par l'IA.
- **Révoquer** un diplôme avec un motif (définitif, inscrit sur la blockchain).

### Espace Étudiant

- Portefeuille de diplômes avec verdict blockchain, champs, compétences IA, empreinte et lien vers la transaction.
- **Divulgation sélective** : choisir les champs montrés (ex. cacher la moyenne). Les champs cachés restent
  prouvés grâce à l'arbre de Merkle.
- **QR code à durée limitée** (1 h, 24 h, 7 jours, 30 jours), code copiable, liste des partages, retrait d'un partage.
- Télécharger ou partager le **PDF officiel** (avec QR code intégré).
- Générer une **copie falsifiée de démonstration** pour tester la détection (menu ⋮ du diplôme).
- **Journal** : qui a vérifié le diplôme, quand, et comment (QR ou PDF).
- Choisir d'être **visible ou non** dans la recherche des recruteurs.

### Espace Entreprise

- Page d'accueil « Vérifier un diplôme » avec des choix clairs : **Scanner un QR code** (caméra en plein écran),
  **Saisir le code**, **Importer un PDF**, **Trouver des candidats**.
- **Importer un PDF** : les champs sont relus et comparés à la blockchain.
- **Verdict animé** avec vibration : Authentique · Falsifié · Révoqué (avec motif) · Université non accréditée ·
  QR expiré · Inconnu.
- **Trouver des candidats** en langage naturel (ex. « Développeur mobile Flutter »), résultats classés et
  expliqués par l'IA, parmi les étudiants qui l'ont accepté.

---

## Architecture

```mermaid
flowchart LR
    A["App mobile Flutter<br/>iPhone et Android<br/>4 espaces"] -- "HTTP / JSON" --> B["Backend FastAPI<br/>JWT, Merkle, PDF + QR<br/>SQLite"]
    B -- "web3.py" --> C["Polygon Amoy<br/>Contrat CertiChain.sol"]
    B -- "Ollama" --> D["IA locale<br/>Llama 3.2 + nomic-embed-text"]
```

L'app ne parle jamais directement à la blockchain. Le serveur calcule l'empreinte, signe avec la clé de
l'université et interroge le contrat.

**Émettre et vérifier un diplôme :**

1. L'université saisit le diplôme. Chaque champ reçoit un sel aléatoire, puis tous les champs forment un
   **arbre de Merkle** (keccak256). Sa racine est l'empreinte du diplôme.
2. L'université **signe** cette empreinte avec son portefeuille et l'inscrit dans le contrat sur Polygon.
3. L'étudiant partage un QR code qui contient seulement les champs choisis, avec leurs preuves de Merkle.
4. L'entreprise scanne ou importe le PDF. Le serveur recalcule l'empreinte et demande au contrat qui l'a émise et
   si elle est révoquée. Un seul caractère modifié dans le PDF donne « Falsifié ».

Seule l'empreinte est publique : nom, notes et date de naissance ne vont jamais sur la blockchain.

---

## Technologies

| Partie | Technologies |
| --- | --- |
| App mobile | Flutter (Dart), mobile_scanner, qr_flutter, flutter_secure_storage, file_picker, share_plus, url_launcher |
| Serveur | Python 3, FastAPI, SQLModel + SQLite, PyJWT, ReportLab, pypdf, qrcode, web3.py, eth-account |
| Blockchain | Solidity 0.8.24, Hardhat, Polygon Amoy (chaîne 80002) |
| IA | Ollama, Llama 3.2, nomic-embed-text |
| Outils | VS Code (tâches automatisées), Xcode, Git / GitHub |

---

## Structure du dépôt

```
certichain/
├── mobile/        Application Flutter (écrans, services, widgets)
│   └── lib/
│       ├── screens/   accueil, ministère, institut, étudiant, entreprise, partage, vérification
│       ├── services/  api.dart (appels au serveur)
│       └── widgets/   verdict animé, cartes de compétences et de champs
├── backend/       Serveur FastAPI
│   ├── app/           main.py (routes), chain.py (blockchain), merkle, pdf, llm, wallets, seed
│   └── tests/         tests pytest
├── contracts/     Contrat Solidity, tests Hardhat, script de déploiement
├── scripts/       Scripts lancés par les tâches VS Code
├── docs/          Documentation détaillée
├── .vscode/       Tâches VS Code (tout se lance en un clic)
└── render.yaml    Configuration du serveur en ligne (Render)
```

---

## Installation (une seule fois)

Testé sur **Mac (puce Apple)** avec un **iPhone** ; l'app fonctionne aussi sur Android.

**Prérequis :** Python 3.11 ou plus, Node.js 18 ou plus, Xcode, VS Code, et Homebrew pour Flutter et CocoaPods.

1. Ouvre le dossier `certichain` dans **VS Code**.
2. Lance les tâches dans l'ordre (**Terminal → Exécuter la tâche…**) :

| Tâche | Rôle |
| --- | --- |
| `1 · Vérifier l'installation` | Contrôle les outils et affiche l'IP du Mac |
| `1b · Installer Flutter et CocoaPods` | Installe les outils mobiles |
| `4 · Préparer l'app mobile (une fois)` | Génère les projets iOS et Android |
| `4b · Configurer Xcode (une fois)` | Prépare Xcode pour l'iPhone |
| `7 · Activer Llama (IA locale)` | Installe Ollama et télécharge les modèles |

3. **Installer l'app sur l'iPhone :** branche l'iPhone au Mac avec le câble et active le Mode développeur
   (Réglages → Confidentialité et sécurité). Lance la tâche **`9 · Installer l'app sur l'iPhone`** : elle installe
   une version qui s'ouvre ensuite **sans câble**. Quand l'app s'ouvre, tape `q` dans le terminal et débranche.
   Sur l'iPhone, fais confiance au certificat (Réglages → Général → VPN et gestion de l'appareil) et autorise
   « Réseau local » pour CertiChain (Réglages → Confidentialité et sécurité → Réseau local).
   Pour développer avec le câble branché, utilise plutôt la tâche `5 · Lancer l'app mobile`.
4. **Android :** la tâche **`10 · Construire l'APK Android`** produit `CertiChain.apk` sur le Bureau, à installer
   sur un téléphone Android (le SDK Android doit être installé avec Android Studio).

<details>
<summary>Sans VS Code : commandes à la main</summary>

```bash
# Serveur
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# App (autre terminal)
cd mobile
./setup.sh
flutter run
```
</details>

---

## Lancer le projet

**Avec le serveur en ligne (par défaut)** : rien à lancer. Ouvre l'app **CertiChain** sur le téléphone, avec
Internet (Wi-Fi ou 4G), et connecte-toi.

**Avec le serveur sur le Mac (développement)** :

1. Dans VS Code, lance la tâche **`2 · Lancer le backend`** et attends `Application startup complete`.
2. Mets le téléphone sur le **même Wi-Fi** que le Mac.
3. Lance l'app en lui donnant l'adresse du Mac (l'IP s'affiche avec la tâche 1) :
   `cd mobile && flutter run --dart-define=API_URL=http://<IP-du-Mac>:8000`

L'API locale est consultable dans le navigateur : http://localhost:8000/docs. Pour arrêter : **Ctrl+C** dans le
terminal de VS Code.

> Avec un compte Apple gratuit, l'app expire au bout de **7 jours**. Il suffit de rebrancher l'iPhone et de
> relancer la tâche 9.

---

## Version en ligne

Le backend est déployé sur **Render** (offre gratuite), directement depuis la branche `main` : chaque
publication sur `main` met le serveur en ligne à jour automatiquement.

| Élément | En ligne |
| --- | --- |
| Serveur | https://certichain-api-m8zu.onrender.com (état : `/health`) |
| Base de données | PostgreSQL Render (les données de démo y ont été copiées depuis SQLite) |
| Blockchain | Le même contrat sur Polygon Amoy |
| IA | Groq (modèle Llama 3.3 70B) ; vecteurs de recherche calculés sur le serveur |
| Disponibilité | UptimeRobot appelle `/health` toutes les 5 minutes pour éviter la mise en veille |
| E-mails | Relais Google Apps Script (`docs/relais-gmail.gs`) qui envoie depuis la boîte Gmail de l'équipe, ou API Brevo ; l'offre gratuite de Render bloque l'envoi SMTP |

- La configuration complète est dans [`render.yaml`](render.yaml), à la racine du dépôt. Les clés privées et la clé
  Groq sont saisies dans le tableau de bord Render, jamais dans le dépôt.
- E-mails : sans la variable `MAIL_RELAY_URL` (ou `BREVO_API_KEY`) (cas du Mac en local et des tests), aucun e-mail n'est envoyé et
  la connexion se fait sans code ; le mot de passe initial `demo1234` s'affiche alors à la création du compte.
  Les comptes de démonstration ont des e-mails fictifs : les codes du Ministère et des Instituts partent vers
  l'adresse réelle définie par `DEMO_CONTACT_ADMIN` et `DEMO_CONTACT_UNIVERSITY`. Les étudiants et entreprises
  créés dans l'app reçoivent leurs e-mails à l'adresse saisie à la création ; une adresse mal écrite, ou dont
  le domaine n'existe pas, est refusée (« Adresse e-mail non correcte »).
- Limites de l'offre gratuite : une première requête peut prendre environ une minute si le serveur était en
  veille, et la base PostgreSQL gratuite expire au bout de 30 jours.

---

## Comptes de démonstration

Mot de passe pour tous : **`demo1234`**

| Espace | E-mail | Nom |
| --- | --- | --- |
| Ministère | admin@certichain.tn | Ministère de l'Enseignement supérieur |
| Institut | scolarite@isi.tn | ISI |
| Institut | scolarite@ensi.tn | ENSI |
| Institut | scolarite@insat.tn | INSAT |
| Étudiant | yasmine@etudiant.tn | Yasmine Ben Salah (ISI) |
| Étudiant | ahmed@etudiant.tn | Ahmed Trabelsi (ISI) |
| Étudiant | sarra@etudiant.tn | Sarra Mejri (ISI) |
| Étudiant | karim@etudiant.tn | Karim Haddad (ISI, invisible aux recruteurs) |
| Étudiant | mohamed@etudiant.tn | Mohamed Ali Ben Amor (ENSI) |
| Étudiant | nour@etudiant.tn | Nour Chaabane (ENSI) |
| Étudiant | omar@etudiant.tn | Omar Jlassi (INSAT) |
| Entreprise | rh@techcorp.tn | TechCorp Tunisie |
| Entreprise | recrutement@datanova.tn | DataNova |
| Entreprise | talents@cloudsoft.tn | CloudSoft |

La tâche `6 · Créer les PDF de test` produit un vrai diplôme et sa copie falsifiée dans `demo/`, à importer
depuis l'espace Entreprise.

---

## Blockchain Polygon Amoy

Le contrat est déployé sur **Polygon Amoy**, le réseau de test public de Polygon :
[0x78CaeD999438724c374Bbf16669C8Ff080279757](https://amoy.polygonscan.com/address/0x78CaeD999438724c374Bbf16669C8Ff080279757).
Chaque émission et chaque révocation y est visible publiquement.

**Fonctions du contrat `CertiChain.sol` :** `addIssuer`, `removeIssuer`, `transferAuthority` (réservées au ministère), `issue`,
`issueBatch`, `revoke` (réservées à l'université émettrice), `verify` (ouverte à tous).

**Trois modes**, choisis par `CHAIN_MODE` dans `backend/.env` :

| Mode | Usage |
| --- | --- |
| `mock` | Blockchain simulée dans un fichier, pour développer sans Internet |
| `local` | Nœud Hardhat sur le Mac |
| `amoy` | Réseau public Polygon Amoy (mode actuel) |

**Déployer sa propre copie :**

1. Tâche `8a · Créer le portefeuille de test (Amoy)` : crée un portefeuille sur le Mac. La clé reste dans
   `contracts/.env` et n'est jamais affichée ; seule l'adresse publique s'affiche.
2. Demande des POL de test gratuits pour cette adresse sur [faucet.polygon.technology](https://faucet.polygon.technology).
3. Tâche `8 · Déployer sur Polygon Amoy`, puis relance la tâche 2.

Le serveur fixe un prix de transaction suffisant (30 gwei minimum) et bascule automatiquement entre plusieurs
serveurs publics Amoy si l'un d'eux refuse une requête.

---

## Intelligence artificielle

Sur le Mac, l'IA tourne **en local** avec Ollama : aucune donnée de diplôme ne quitte l'ordinateur. Sur le serveur
en ligne, elle utilise **Groq** (Llama 3.3 70B), avec les mêmes règles ci-dessous.

- **Compétences** : Llama 3.2 lit les modules et le projet de fin d'études et en déduit les compétences.
- **Anti-hallucination** : toute compétence absente du texte certifié est retirée et signalée « non vérifiée ».
- **Recherche** : score = 60 % de couverture des concepts demandés dans le diplôme certifié + 40 % de proximité
  sémantique (nomic-embed-text).
- **Explications** : une phrase par candidat, qui le cite par son prénom.

Autres fournisseurs possibles dans `backend/.env` : `LLM_PROVIDER=openai` (avec `OPENAI_API_KEY`) ou
`offline` (règles simples, sans modèle).

---

## Tests

| Partie | Commande | Résultat |
| --- | --- | --- |
| Contrat | `cd contracts && npx hardhat test` | 8 tests réussis |
| Serveur | tâche `3 · Tests du backend`, ou `cd backend && python -m pytest -q` | 11 tests réussis |
| App mobile | `cd mobile && flutter test` | 3 tests réussis |

Ils couvrent l'arbre de Merkle, le parcours complet, la détection d'un PDF falsifié, la révocation, les rôles,
le consentement à la recherche, les identifiants et codes envoyés par e-mail, le refus d'un compte dans le mauvais espace, l'écran d'accueil et la connexion par espace, l'ajout d'universités, d'étudiants et d'entreprises, et le refus d'une
université non accréditée.

---

## Dépannage

| Problème | Solution |
| --- | --- |
| « Serveur injoignable » dans l'app | Serveur en ligne : vérifie Internet et réessaie après une minute (réveil du serveur). Serveur sur le Mac : même Wi-Fi que le téléphone, et app lancée avec `--dart-define=API_URL=http://<IP-du-Mac>:8000` |
| L'app ne s'ouvre plus sur l'iPhone | Expiration après 7 jours (compte Apple gratuit) : rebranche l'iPhone et relance la tâche 9 |
| « Lost connection to device » | L'app lancée par la tâche 5 a besoin du câble ; pour filmer ou tester sans câble, utilise la tâche 9 |
| Xcode : « Flutter/Flutter.h file not found » | Ne pas compiler avec ▶ dans Xcode : ferme Xcode et lance la tâche 5 ou 9 (Flutter prépare les fichiers) |
| Erreur de compilation de l'app | Tâche `5d · Vérifier le code de l'app`, puis `5b · Diagnostic iOS` |
| Code de vérification non reçu | Regarder dans les spams (expéditeur « CertiChain »), puis « Renvoyer le code » ; le code est valable 10 minutes |
| Une émission prend quelques secondes | Normal sur Polygon : 5 à 10 secondes par transaction |

---

## Sécurité

- Mots de passe hachés (PBKDF2), sessions par jeton JWT, contrôle du rôle sur chaque route.
- Double authentification par code e-mail pour le Ministère et les Instituts ; codes stockés hachés, à usage
  unique, limités dans le temps et en nombre d'essais.
- Clés des universités chiffrées dans la base (format keystore Ethereum).
- Les fichiers `.env`, les bases de données et les clés sont exclus du dépôt (`.gitignore`).
- Les portefeuilles utilisés sont des portefeuilles **de test**, sans valeur réelle.
