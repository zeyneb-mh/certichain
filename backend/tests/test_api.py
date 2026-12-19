import io

import pytest
from fastapi.testclient import TestClient
from pypdf import PdfWriter

from app import merkle
from app.main import app


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as c:
        yield c


def login(client, email):
    r = client.post("/auth/login", json={"email": email, "password": "demo1234"})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['token']}"}


def test_merkle_selective_disclosure():
    fields = {"a": 1, "b": "x", "c": [1, 2], "d": "secret"}
    salts = {k: merkle.new_salt() for k in fields}
    root = merkle.compute_root(fields, salts)
    disc = merkle.build_disclosure(fields, salts, ["a", "c"])
    assert "d" not in disc["disclosed"] and "d" in disc["hidden"]
    assert merkle.root_from_disclosure(disc) == root
    disc["disclosed"]["a"]["value"] = 2  # falsification
    assert merkle.root_from_disclosure(disc) != root


def test_full_flow(client):
    student = login(client, "yasmine@etudiant.tn")
    diplomas = client.get("/me/diplomas", headers=student).json()
    assert len(diplomas) == 1
    d = diplomas[0]
    assert d["skills"]["skills"], "les compétences doivent être générées"

    # partage sans les notes ni la date de naissance
    share = client.post(f"/diplomas/{d['id']}/share", headers=student,
                        json={"fields": ["student_name", "degree", "specialty", "institution", "graduation_year", "honors"], "ttl_hours": 24}).json()

    employer = login(client, "rh@techcorp.tn")
    v = client.get(f"/verify/{share['token']}", headers=employer).json()
    assert v["verdict"] == "authentic"
    assert "gpa" in v["hidden_fields"] and "gpa" not in v["disclosed"]

    # journal vu par l'étudiante
    log = client.get("/me/verifications", headers=student).json()
    assert log[0]["verifier"] == "TechCorp Tunisie"

    # l'étudiante retire le QR
    client.delete(f"/shares/{share['id']}", headers=student)
    assert client.get(f"/verify/{share['token']}").json()["verdict"] == "expired"


def _forge(pdf_bytes, old, new):
    writer = PdfWriter(clone_from=io.BytesIO(pdf_bytes))
    page = writer.pages[0]
    content = page.get_contents()
    content.set_data(content.get_data().replace(old.encode(), new.encode()))
    page.replace_contents(content)
    out = io.BytesIO()
    writer.write(out)
    return out.getvalue()


def test_pdf_tamper_detection(client):
    student = login(client, "yasmine@etudiant.tn")
    d = client.get("/me/diplomas", headers=student).json()[0]
    original = client.get(f"/diplomas/{d['id']}/pdf", headers=student).content
    employer = login(client, "rh@techcorp.tn")

    ok = client.post("/verify/pdf", headers=employer, files={"file": ("d.pdf", original, "application/pdf")}).json()
    assert ok["verdict"] == "authentic", ok

    fake = _forge(original, "(Bien)", "(Tres bien)")
    bad = client.post("/verify/pdf", headers=employer, files={"file": ("f.pdf", fake, "application/pdf")}).json()
    assert bad["verdict"] == "tampered"
    modified = [f for f in bad["fields"] if f["status"] == "modified"]
    assert [f["field"] for f in modified] == ["honors"]


def test_search_respects_consent(client):
    employer = login(client, "rh@techcorp.tn")
    r = client.post("/search", headers=employer, json={"query": "compétences en intelligence artificielle et cybersécurité"}).json()
    names = [c["name"] for c in r["results"]]
    assert names[0] == "Yasmine Ben Salah", names
    assert "Karim Haddad" not in names  # pas de consentement
    assert r["results"][0]["why"]


def test_issue_and_revoke(client):
    uni = login(client, "scolarite@isi.tn")
    d = client.post("/diplomas", headers=uni, json={
        "student_email": "ahmed@etudiant.tn", "degree": "Certificat", "specialty": "Blockchain",
        "graduation_year": 2026, "honors": "Passable", "modules": ["Blockchain et Solidity"]}).json()
    assert d["root"].startswith("0x")
    r = client.post(f"/diplomas/{d['id']}/revoke", headers=uni, json={"reason": "Erreur de saisie"})
    assert r.status_code == 200
    student = login(client, "ahmed@etudiant.tn")
    detail = client.get(f"/diplomas/{d['id']}", headers=student).json()
    assert detail["chain"]["verdict"] == "revoked"
    assert detail["chain"]["revoke_reason"] == "Erreur de saisie"


def test_roles_are_enforced(client):
    student = login(client, "yasmine@etudiant.tn")
    assert client.post("/search", headers=student, json={"query": "python dev"}).status_code == 403
    assert client.post("/diplomas", headers=student, json={}).status_code in (403, 422)


def test_admin_adds_university_student_employer(client):
    admin = login(client, "admin@certichain.tn")
    r = client.post("/admin/universities", headers=admin,
                    json={"name": "Faculté des Sciences de Tunis", "email": "scolarite@fst.tn"})
    assert r.status_code == 200, r.text
    uni_info = r.json()
    assert uni_info["address"].startswith("0x") and len(uni_info["address"]) == 42
    assert "chain_key" not in uni_info  # la clé privée ne sort jamais du backend
    unis = {u["email"]: u for u in client.get("/issuers", headers=admin).json()}
    assert unis["scolarite@fst.tn"]["active"] is True
    assert unis["scolarite@ensi.tn"]["active"] is True  # créée par le seed

    # doublon refusé
    assert client.post("/admin/universities", headers=admin, json={"name": "FST bis", "email": "scolarite@fst.tn"}).status_code == 409

    # entreprise
    r = client.post("/admin/employers", headers=admin, json={"organization": "NovaTech", "full_name": "Rim Ayari", "email": "rh@novatech.tn"})
    assert r.status_code == 200
    login(client, "rh@novatech.tn")

    # la nouvelle université ajoute une étudiante et lui émet un diplôme signé avec SA propre adresse
    fst = login(client, "scolarite@fst.tn")
    assert client.post("/university/students", headers=fst, json={"full_name": "Amal Kefi", "email": "amal@etudiant.tn"}).status_code == 200
    d = client.post("/diplomas", headers=fst, json={
        "student_email": "amal@etudiant.tn", "degree": "Licence", "specialty": "Informatique",
        "graduation_year": 2026, "honors": "Bien", "modules": ["Python", "Bases de données"]}).json()
    amal = login(client, "amal@etudiant.tn")
    detail = client.get(f"/diplomas/{d['id']}", headers=amal).json()
    assert detail["chain"]["verdict"] == "authentic"
    assert detail["chain"]["issuer"].lower() == uni_info["address"].lower()
    assert detail["chain"]["issuer_name"] == "Faculté des Sciences de Tunis"

    # une étudiante ne peut pas créer de comptes
    assert client.post("/admin/employers", headers=amal, json={"organization": "X", "full_name": "Y", "email": "x@y.tn"}).status_code == 403


def test_seed_has_ensi_diplomas(client):
    nour = login(client, "nour@etudiant.tn")
    d = client.get("/me/diplomas", headers=nour).json()
    assert d and d[0]["institution"] == "École Nationale des Sciences de l'Informatique"


def test_forged_pdf_endpoint_is_detected(client):
    student = login(client, "ahmed@etudiant.tn")
    d = client.get("/me/diplomas", headers=student).json()[0]
    fake = client.get(f"/diplomas/{d['id']}/pdf?forged=true", headers=student)
    assert fake.status_code == 200 and "FALSIFIE" in fake.headers["content-disposition"]
    employer = login(client, "rh@techcorp.tn")
    r = client.post("/verify/pdf", headers=employer, files={"file": ("f.pdf", fake.content, "application/pdf")}).json()
    assert r["verdict"] == "tampered"
    assert [f["field"] for f in r["fields"] if f["status"] == "modified"] == ["honors"]
