"""Génération du PDF du diplôme et détection d'un PDF falsifié."""
from __future__ import annotations

import io
import re
from typing import Any

import qrcode
from pypdf import PdfReader
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.utils import ImageReader
from reportlab.pdfgen import canvas

LABELS = {
    "student_name": "Titulaire",
    "date_of_birth": "Date de naissance",
    "degree": "Diplôme",
    "specialty": "Spécialité",
    "institution": "Établissement",
    "graduation_year": "Année",
    "honors": "Mention",
    "gpa": "Moyenne générale",
    "final_project": "Projet de fin d'études",
    "modules": "Modules",
}
PRINTED = ["student_name", "date_of_birth", "degree", "specialty", "institution", "graduation_year", "honors", "gpa", "final_project"]


def _fmt(value: Any) -> str:
    if isinstance(value, list):
        return ", ".join(map(str, value))
    return str(value)


def render_pdf(public_id: str, fields: dict[str, Any], root: str, verify_url: str) -> bytes:
    buf = io.BytesIO()
    w, h = landscape(A4)
    c = canvas.Canvas(buf, pagesize=(w, h))
    c.setTitle(f"Diplôme {public_id}")
    c.setSubject(f"certichain:{public_id}:{root}")
    c.setStrokeColorRGB(0.1, 0.3, 0.6)
    c.setLineWidth(4)
    c.rect(24, 24, w - 48, h - 48)
    c.setFont("Helvetica-Bold", 26)
    c.drawCentredString(w / 2, h - 90, _fmt(fields.get("institution", "")))
    c.setFont("Helvetica", 14)
    c.drawCentredString(w / 2, h - 118, "atteste que le diplôme suivant a été délivré")
    y = h - 170
    for key in PRINTED:
        if key not in fields:
            continue
        c.setFont("Helvetica-Bold", 12)
        c.drawString(80, y, f"{LABELS[key]} :")
        c.setFont("Helvetica", 12)
        c.drawString(260, y, _fmt(fields[key])[:95])
        y -= 24
    c.setFont("Helvetica", 9)
    c.drawString(80, 70, f"CertiChain ID : {public_id}")
    c.drawString(80, 56, f"Empreinte blockchain : {root}")
    img = qrcode.make(verify_url)
    ib = io.BytesIO()
    img.save(ib, format="PNG")
    ib.seek(0)
    c.drawImage(ImageReader(ib), w - 200, 50, 130, 130)
    c.setFont("Helvetica", 8)
    c.drawCentredString(w - 135, 42, "Scanner pour vérifier")
    c.showPage()
    c.save()
    return buf.getvalue()


def extract(pdf_bytes: bytes) -> tuple[str | None, dict[str, str]]:
    """Renvoie (identifiant CertiChain, {clé: valeur lue dans le PDF})."""
    reader = PdfReader(io.BytesIO(pdf_bytes))
    text = "\n".join(page.extract_text() or "" for page in reader.pages)
    m = re.search(r"CertiChain ID\s*:\s*([A-Z0-9-]+)", text)
    public_id = m.group(1) if m else None
    found: dict[str, str] = {}
    lines = [l.strip() for l in text.splitlines() if l.strip()]
    for key in PRINTED:
        label = LABELS[key] + " :"
        for i, line in enumerate(lines):
            if line.startswith(label):
                rest = line[len(label) :].strip()
                # selon le lecteur PDF, la valeur est sur la même ligne ou sur la suivante
                found[key] = rest or (lines[i + 1] if i + 1 < len(lines) else "")
                break
    return public_id, found


def compare(stored: dict[str, Any], read: dict[str, str]) -> list[dict]:
    """Liste champ par champ : conforme / modifié / absent."""
    report = []
    for key in PRINTED:
        if key not in stored:
            continue
        expected = _fmt(stored[key])[:95].strip()
        got = read.get(key)
        status = "missing" if got is None else ("ok" if " ".join(got.split()) == " ".join(expected.split()) else "modified")
        report.append({"field": key, "label": LABELS[key], "expected": expected, "found": got, "status": status})
    return report


def _pdf_forms(text: str) -> list[bytes]:
    """Les écritures possibles d'un texte dans un flux PDF (accents bruts ou en octal, ex. « è » = \\350)."""
    raw = text.encode("latin-1", errors="replace")
    octal = "".join(ch if ord(ch) < 128 else "\\%03o" % ord(ch) for ch in text).encode("latin-1")
    return list(dict.fromkeys([b"(" + raw + b")", b"(" + octal + b")"]))


def forge_pdf(pdf_bytes: bytes, replacements: list[tuple[str, str]]) -> bytes:
    """DÉMO uniquement : remplace un texte imprimé pour simuler un PDF retouché (premier remplacement trouvé)."""
    from pypdf import PdfWriter

    w = PdfWriter(clone_from=io.BytesIO(pdf_bytes))
    page = w.pages[0]
    content = page.get_contents()
    data = content.get_data()
    for old, new in replacements:
        for form in _pdf_forms(old):
            if form in data:
                content.set_data(data.replace(form, b"(" + new.encode("latin-1", errors="replace") + b")", 1))
                page.replace_contents(content)
                out = io.BytesIO()
                w.write(out)
                return out.getvalue()
    raise ValueError("Aucun texte à modifier trouvé dans le PDF")
