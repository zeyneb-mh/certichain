"""Télécharge le vrai PDF du diplôme de Yasmine, fabrique une copie falsifiée
("Bien" -> "Tres bien") et les copie dans l'émulateur Android (dossier Download)."""
import io, os, shutil, subprocess, sys
from pathlib import Path

import httpx
from pypdf import PdfWriter

API = "http://localhost:8000"
OUT = Path(__file__).resolve().parent.parent / "demo"
OUT.mkdir(exist_ok=True)

try:
    tok = httpx.post(f"{API}/auth/login", json={"email": "yasmine@etudiant.tn", "password": "demo1234"}, timeout=30).json()["token"]
except Exception:
    sys.exit("❌ Le backend ne répond pas : lance d'abord la tâche « 2 · Lancer le backend ».")
h = {"Authorization": f"Bearer {tok}"}
d = httpx.get(f"{API}/me/diplomas", headers=h, timeout=30).json()[0]
original = httpx.get(f"{API}/diplomas/{d['id']}/pdf", headers=h, timeout=60).content
honors = d["fields"]["honors"]

# pypdf 7 : la page doit appartenir au writer avant d'être modifiée
w = PdfWriter(clone_from=io.BytesIO(original))
page = w.pages[0]
content = page.get_contents()
fake_value = "Tres bien" if honors != "Tres bien" else "Passable"
content.set_data(content.get_data().replace(f"({honors})".encode(), f"({fake_value})".encode()))
page.replace_contents(content)
buf = io.BytesIO(); w.write(buf)

real_p, fake_p = OUT / "diplome_yasmine_VRAI.pdf", OUT / "diplome_yasmine_FALSIFIE.pdf"
real_p.write_bytes(original); fake_p.write_bytes(buf.getvalue())
print(f"✅ PDF créés dans {OUT}")
print(f"   - {real_p.name}  (mention « {honors} »)")
print(f"   - {fake_p.name}  (mention changée en « {fake_value} »)")

adb = shutil.which("adb") or os.path.expanduser("~/Library/Android/sdk/platform-tools/adb")
if os.path.exists(adb):
    for p in (real_p, fake_p):
        r = subprocess.run([adb, "push", str(p), f"/sdcard/Download/{p.name}"], capture_output=True, text=True)
        print(("📱 Copié dans l'émulateur : " if r.returncode == 0 else "⚠️  Copie dans l'émulateur impossible (émulateur éteint ?) : ") + p.name)
    print("\nDans l'app : Entreprise → onglet PDF → Choisir un PDF → dossier Download.")
else:
    print("⚠️  adb introuvable : glisse les PDF sur la fenêtre de l'émulateur pour les copier.")
