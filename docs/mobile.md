# Application mobile — CertiChain

Application **Flutter** (Dart) pour iPhone et Android. Elle réunit les quatre acteurs du projet
dans une seule app : le ministère, l'institut, l'étudiant et l'entreprise. Toutes les données
viennent de l'API du serveur ; l'app ne parle jamais directement à la blockchain.

## Structure du code (`mobile/lib/`)

| Fichier | Rôle |
| --- | --- |
| `main.dart` | Démarrage, thème clair/sombre, choix de l'écran selon le rôle connecté |
| `services/api.dart` | Appels HTTP à l'API, jeton de connexion, code reçu par e-mail |
| `widgets/common.dart` | Verdict animé avec vibration, cartes de champs et de compétences |
| `screens/login_screen.dart` | Accueil avec les 4 espaces, connexion par espace, « Se souvenir de moi » |
| `screens/admin_screen.dart` | Ministère : universités accréditées, ajout et retrait, entreprises |
| `screens/university_home.dart` | Institut : étudiants, émission et révocation des diplômes |
| `screens/student_home.dart` | Étudiant : portefeuille de diplômes, journal des vérifications, visibilité |
| `screens/diploma_detail_screen.dart` | Détail d'un diplôme, PDF officiel, copie falsifiée de démonstration |
| `screens/share_screen.dart` | Partage par QR code : champs montrés, durée de validité, retrait |
| `screens/employer_home.dart` | Entreprise : scan de QR code, import de PDF, recherche de candidats |
| `screens/verify_result_screen.dart` | Résultat d'une vérification |

## Parcours dans l'app

1. **Accueil** : quatre cartes de couleur. Toucher une carte ouvre l'espace correspondant
   (transition animée de la carte vers l'en-tête).
2. **Connexion** : chaque espace n'accepte que les comptes de son rôle. Un compte d'un autre rôle
   est refusé avec le message « Mauvais espace » ; des champs vides affichent « Champs manquants ».
3. **Espace du rôle** : après connexion, `main.dart` ouvre l'écran du rôle renvoyé par le serveur
   (`admin`, `university`, `student` ou `employer`).

## Choix techniques

- **Sécurité** : le jeton de connexion et les identifiants mémorisés (« Se souvenir de moi ») sont
  gardés dans le trousseau de l'iPhone avec `flutter_secure_storage`, jamais en clair.
- **Vérification** : `mobile_scanner` lit les QR codes, `file_picker` importe un PDF ; le verdict
  est affiché par un bandeau animé, avec une vibration différente selon le résultat.
- **Partage** : `qr_flutter` génère le QR code ; `share_plus` et `path_provider` partagent le PDF.
- **Textes** : l'app parle de « registre sécurisé » plutôt que de blockchain, pour rester claire
  pour tous les utilisateurs ; côté étudiant, le statut est « Certificat vérifié ».
- **Serveur** : l'app utilise le serveur en ligne (Render). Pour le serveur du Mac, lancer l'app
  avec `--dart-define=API_URL=http://<IP-du-Mac>:8000`.

## Lancer l'app

Le serveur doit tourner (tâche VS Code « 2 · Lancer le backend »), sur le même Wi-Fi que l'iPhone.

- Première fois : tâches « 4 · Préparer l'app mobile » et « 4b · Configurer Xcode ».
- Avec le câble branché (développement) : tâche « 5 · Lancer l'app mobile ».
- Version qui s'ouvre ensuite sans câble : tâche « 9 · Installer l'app sur l'iPhone ».
- Android : tâche « 10 · Construire l'APK Android » (fichier `CertiChain.apk` sur le Bureau).

Éviter de compiler avec ▶ dans Xcode : Flutter doit d'abord préparer ses fichiers, sinon Xcode
affiche « Flutter/Flutter.h file not found ».

## Tests

```bash
cd mobile
flutter test
```

Les tests vérifient l'écran d'accueil (les 4 espaces), l'ouverture d'un espace et le message
affiché quand on se connecte sans e-mail ni mot de passe.
