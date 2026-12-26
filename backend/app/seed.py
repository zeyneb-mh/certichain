"""Données de démonstration. Mot de passe de tous les comptes : demo1234

Le seed est « idempotent » : à chaque démarrage, il ajoute ce qui manque (par e-mail),
sans rien effacer. On peut donc compléter ces listes et redémarrer le backend.
"""
from sqlmodel import Session, select

from . import config, wallets
from .accounts import create_university
from .auth import hash_password
from .chain import get_chain
from .models import Diploma, User, engine

PASSWORD = "demo1234"

# Université par défaut : son portefeuille est celui du .env (UNIVERSITY_PRIVATE_KEY), accrédité au déploiement.
DEFAULT_UNIVERSITY = dict(email="scolarite@isi.tn", full_name="Service de scolarité ISI", role="university",
                          organization="Institut Supérieur d'Informatique")

# Autres universités : un portefeuille est créé, accrédité et financé automatiquement.
UNIVERSITIES = [
    ("scolarite@ensi.tn", "École Nationale des Sciences de l'Informatique"),
    ("scolarite@insat.tn", "Institut National des Sciences Appliquées et de Technologie"),
]

USERS = [
    dict(email="admin@certichain.tn", full_name="Ministère de l'Enseignement supérieur", role="admin", organization="Ministère"),
    dict(email="yasmine@etudiant.tn", full_name="Yasmine Ben Salah", role="student", visible_to_recruiters=True),
    dict(email="ahmed@etudiant.tn", full_name="Ahmed Trabelsi", role="student", visible_to_recruiters=True),
    dict(email="sarra@etudiant.tn", full_name="Sarra Mejri", role="student", visible_to_recruiters=True),
    dict(email="karim@etudiant.tn", full_name="Karim Haddad", role="student", visible_to_recruiters=False),
    dict(email="mohamed@etudiant.tn", full_name="Mohamed Ali Ben Amor", role="student", visible_to_recruiters=True),
    dict(email="nour@etudiant.tn", full_name="Nour Chaabane", role="student", visible_to_recruiters=True),
    dict(email="omar@etudiant.tn", full_name="Omar Jlassi", role="student", visible_to_recruiters=True),
    dict(email="rh@techcorp.tn", full_name="Leila Gharbi", role="employer", organization="TechCorp Tunisie"),
    dict(email="recrutement@datanova.tn", full_name="Hichem Mansouri", role="employer", organization="DataNova"),
    dict(email="talents@cloudsoft.tn", full_name="Ines Ferchichi", role="employer", organization="CloudSoft"),
]

# (e-mail de l'étudiant, e-mail de l'université, données du diplôme)
DIPLOMAS = [
    ("yasmine@etudiant.tn", "scolarite@isi.tn", dict(
        degree="Diplôme national d'ingénieur", specialty="Génie logiciel", graduation_year=2026, honors="Bien", gpa=15.2,
        date_of_birth="2003-04-12",
        modules=["Intelligence artificielle", "Machine learning", "Sécurité des systèmes d'information", "Cryptographie",
                 "Développement mobile", "Génie logiciel et UML", "Bases de données avancées"],
        final_project="Détection d'intrusions réseau par deep learning (réseaux de neurones LSTM)",
    )),
    ("ahmed@etudiant.tn", "scolarite@isi.tn", dict(
        degree="Diplôme national d'ingénieur", specialty="Génie logiciel", graduation_year=2026, honors="Assez bien", gpa=13.4,
        date_of_birth="2002-11-03",
        modules=["Développement mobile Android et Flutter", "Développement web", "Java avancé", "Bases de données",
                 "Méthodes agiles Scrum", "Cloud et DevOps avec Docker"],
        final_project="Application mobile Flutter de covoiturage avec paiement intégré",
    )),
    ("sarra@etudiant.tn", "scolarite@isi.tn", dict(
        degree="Licence en informatique", specialty="Réseaux et systèmes", graduation_year=2025, honors="Très bien", gpa=16.1,
        date_of_birth="2004-02-21",
        modules=["Réseaux informatiques", "Administration Linux", "Cybersécurité offensive et pentest", "Cryptographie",
                 "Cloud computing", "Kubernetes"],
        final_project="Plateforme de tests d'intrusion automatisés pour PME",
    )),
    ("karim@etudiant.tn", "scolarite@isi.tn", dict(
        degree="Mastère professionnel", specialty="Data science", graduation_year=2025, honors="Bien", gpa=14.7,
        date_of_birth="2000-07-30",
        modules=["Big data", "Statistiques", "Machine learning", "Python pour la data", "Visualisation de données"],
        final_project="Prédiction de la demande énergétique par apprentissage automatique",
    )),
    ("mohamed@etudiant.tn", "scolarite@ensi.tn", dict(
        degree="Diplôme national d'ingénieur", specialty="Génie logiciel (II3-GL)", graduation_year=2026, honors="Très bien", gpa=16.4,
        date_of_birth="2003-09-05",
        modules=["Intelligence artificielle", "Deep learning", "Architecture logicielle", "Cloud et DevOps avec Docker",
                 "Kubernetes", "Développement web"],
        final_project="Assistant intelligent de revue de code par LLM",
    )),
    ("nour@etudiant.tn", "scolarite@ensi.tn", dict(
        degree="Diplôme national d'ingénieur", specialty="Sécurité informatique", graduation_year=2026, honors="Bien", gpa=15.0,
        date_of_birth="2003-01-17",
        modules=["Cybersécurité", "Cryptographie", "Blockchain et smart contracts", "Tests d'intrusion", "Réseaux informatiques"],
        final_project="Audit de sécurité de smart contracts Solidity",
    )),
    ("omar@etudiant.tn", "scolarite@insat.tn", dict(
        degree="Diplôme national d'ingénieur", specialty="Réseaux et télécommunications", graduation_year=2025, honors="Assez bien",
        gpa=13.1, date_of_birth="2002-05-28",
        modules=["Réseaux informatiques", "Administration Linux", "Cloud computing", "Systèmes embarqués", "Big data"],
        final_project="Supervision intelligente d'un réseau 5G",
    )),
]


def _get(s: Session, email: str) -> User | None:
    return s.exec(select(User).where(User.email == email)).first()


def seed():
    from .main import issue_diploma  # import tardif (évite l'import circulaire)

    chain = get_chain()
    with Session(engine) as s:
        # 1) université par défaut (clé du .env)
        isi = _get(s, DEFAULT_UNIVERSITY["email"])
        if not isi:
            isi = User(password_hash=hash_password(PASSWORD), **DEFAULT_UNIVERSITY)
            isi.chain_address = chain.university_address
            if chain.mode != "mock":
                isi.chain_key = wallets.encrypt_key(config.UNIVERSITY_PRIVATE_KEY)
            s.add(isi)
            s.commit()
            if chain.mode == "mock":
                chain.add_issuer(isi.chain_address, isi.organization)

        # 2) autres universités : portefeuille généré, accrédité et financé
        for email, name in UNIVERSITIES:
            if not _get(s, email):
                try:
                    uni, _ = create_university(s, name, email, PASSWORD)
                    uni.email_verified = True  # compte de démonstration
                    s.add(uni)
                    s.commit()
                except Exception as e:  # ex. réseau Polygon indisponible : on n'empêche pas le démarrage
                    print(f"[seed] {name} non créée : {e}")

        # 3) admin, étudiants, entreprises
        for u in USERS:
            if not _get(s, u["email"]):
                s.add(User(password_hash=hash_password(PASSWORD), **u))
        s.commit()

        # 4) un diplôme par étudiant de la liste, s'il n'en a pas encore
        for student_email, uni_email, data in DIPLOMAS:
            student, uni = _get(s, student_email), _get(s, uni_email)
            if not student or not uni:
                continue
            if s.exec(select(Diploma).where(Diploma.student_id == student.id)).first():
                continue
            try:
                issue_diploma(s, uni, student, data)
            except Exception as e:
                print(f"[seed] diplôme de {student.full_name} non émis : {e}")
