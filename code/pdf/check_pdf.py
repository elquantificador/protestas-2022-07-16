# ============================================================
# Verificar el PDF de un artículo
# Author: Daniel Sanchez
# Purpose: Revisa el PDF que escribió build_pdf.py con las mismas reglas que
#          `make check` de la revista del sitio: los metadatos (título,
#          autores, licencia CC BY-NC 4.0, identificador), el pie con el
#          identificador, la marca de agua, la nota final y que el texto
#          fuente aparezca en el PDF en fragmentos de 60 caracteres. Con
#          --expect-doc-id compara el identificador con el de la edición. Un
#          PDF que no pasa no se publica.
# Inputs:  <repo>/outputs/pdf/<fecha>-<slug>.pdf,
#          code/pdf/build/<slug>/{meta.yaml, reference.txt}
# Outputs: mensajes en la consola; termina con código 1 si hay problemas
# ============================================================

# %% 0. Setup
import argparse
import logging
import os
import re
import subprocess
import unicodedata
from pathlib import Path

import fitz  # PyMuPDF
import yaml

PACKAGE = Path(__file__).resolve().parent
PDFTOTEXT = os.environ.get("PDFTOTEXT", "pdftotext")
CHUNK = 60
CLOSING = "Sobre este documento"
LICENSE = "creativecommons.org/licenses/by-nc/4.0"

logger = logging.getLogger("check_pdf")


def squash(text: str) -> str:
    # Igual que check.py de la revista: se ignoran mayúsculas, espacios,
    # guiones y rayas (el PDF guiona al final de línea) y el estilo de comillas.
    text = unicodedata.normalize("NFKC", text).casefold()
    text = text.replace("…", "...")
    text = re.sub(r"[“”«»„‟]", '"', text)
    text = re.sub(r"[‘’‚‛´`]", "'", text)
    text = re.sub(r"[­\-‐-―−]", "", text)
    return re.sub(r"\s+", "", text)


# %% 1. Metadatos y marcas
def check_marks(pdf: Path, meta: dict, expect_doc_id: str | None) -> list[str]:
    problems: list[str] = []
    doc_id = meta["doc_id"]
    if expect_doc_id and doc_id != expect_doc_id:
        problems.append(f"identificador {doc_id}, la edición usa {expect_doc_id}")
    doc = fitz.open(pdf)
    info = doc.metadata
    xmp = doc.get_xml_metadata()
    custom = doc.xref_get_key(int(doc.xref_get_key(-1, "Info")[1].split()[0]), "DocumentID")[1]
    if info.get("title") != meta["title"]:
        problems.append(f"el título del PDF es {info.get('title')!r}")
    if info.get("author") != "; ".join(meta["authors"]) or not info.get("keywords"):
        problems.append(f"autores o palabras clave distintos: {info.get('author')!r}")
    for needle in (LICENSE, "xmpRights:Marked", doc_id):
        if needle not in xmp:
            problems.append(f"falta {needle} en el XMP")
    if doc_id not in custom:
        problems.append(f"el DocumentID del PDF es {custom}")
    pages = [page.get_text() for page in doc]
    if doc_id not in pages[0] or "elquantificador.org" not in pages[0]:
        problems.append("falta el pie con el identificador o la marca de agua")
    if CLOSING not in pages[-1]:
        problems.append(f"falta la nota final {CLOSING!r}")
    doc.close()
    return problems


# %% 2. Texto
def check_text(pdf: Path, reference: Path) -> list[str]:
    result = subprocess.run(
        [PDFTOTEXT, "-enc", "UTF-8", str(pdf), "-"],
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    haystack = squash(result.stdout)
    problems: list[str] = []
    missing = 0
    for line in reference.read_text(encoding="utf-8").splitlines():
        unit = squash(line)
        for start in range(0, len(unit), CHUNK):
            chunk = unit[start : start + CHUNK]
            if chunk in haystack:
                continue
            # Un salto de página puede partir el fragmento con el pie de página
            # en medio.
            split = any(
                chunk[:k] in haystack and chunk[k:] in haystack for k in range(1, len(chunk))
            )
            if not split:
                missing += 1
                if missing <= 5:
                    problems.append(f"no aparece «{line.strip()[:110]}»")
    if missing > 5:
        problems.append(f"{missing - 5} fragmentos más sin encontrar")
    return problems


# %% 3. Principal
def main() -> None:
    parser = argparse.ArgumentParser(description="Verifica el PDF de un artículo.")
    parser.add_argument("pdf", type=Path, help="PDF escrito por build_pdf.py")
    parser.add_argument("--slug", help="carpeta en code/pdf/build/; por defecto, el nombre del PDF sin la fecha")
    parser.add_argument("--expect-doc-id", help="identificador del artículo en la edición de la revista")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(message)s")

    slug = args.slug or re.sub(r"^\d{4}-\d{2}-\d{2}-", "", args.pdf.stem)
    build = PACKAGE / "build" / slug
    meta = yaml.safe_load((build / "meta.yaml").read_text(encoding="utf-8"))
    problems = check_marks(args.pdf, meta, args.expect_doc_id)
    problems += check_text(args.pdf, build / "reference.txt")
    pages = len(fitz.open(args.pdf))
    logger.info("%s: %d páginas, %s, %d problemas", args.pdf.name, pages, meta["doc_id"], len(problems))
    for problem in problems:
        logger.info("   %s", problem)
    if problems:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
