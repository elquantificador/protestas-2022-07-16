# ============================================================
# Generar el PDF de un artículo con el diseño de la revista
# Author: Daniel Sanchez
# Purpose: Convierte el artículo de un repositorio construido desde esta
#          plantilla en outputs/pdf/<fecha>-<slug>.pdf, con el diseño en Typst
#          de El Quantificador. El texto se toma tal cual está en el artículo:
#          no se reescribe ni se resume. Al final escribe en el PDF los
#          metadatos de autoría y licencia (CC BY-NC 4.0).
# Inputs:  <repo>/article/index.md (o index.Rmd, con --knit), article/references.bib,
#          article/citation-es.csl, article/images/, code/pdf/typst/,
#          code/pdf/filters/, code/pdf/fonts/; con --graficos, los
#          <imagen>-web.pdf que dibuja revista/scripts/graficos.py del sitio
# Outputs: <repo>/outputs/pdf/<fecha>-<slug>.pdf,
#          code/pdf/build/<slug>/ (intermedios, no se versionan)
# ============================================================

# %% 0. Setup
import argparse
import hashlib
import logging
import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any
from xml.sax.saxutils import escape

import fitz  # PyMuPDF
import yaml

PACKAGE = Path(__file__).resolve().parent
TYPST = os.environ.get("TYPST", "typst")
PANDOC = os.environ.get("PANDOC", "pandoc")
RSCRIPT = os.environ.get("RSCRIPT", "Rscript")

# Datos de la revista, los mismos que editions.yaml del sitio
ISSN = "2953-6456"
PUBLISHER = "Laboratorio LIDE"
SITE_URL = "https://elquantificador.org"

LICENSE_URL = "https://creativecommons.org/licenses/by-nc/4.0/"
POLICY_URL = "https://elquantificador.org/politica-de-uso-de-contenido/"
HOLDER = "Laboratorio de Investigación para el Desarrollo del Ecuador (LIDE)"
CREATOR = "El Quantificador, revista (Typst)"
# Mismo lector que usa convert.py del sitio: los $ son dólares, no fórmulas.
READER = "markdown-tex_math_dollars-implicit_figures-auto_identifiers"
MONTHS = [
    "enero", "febrero", "marzo", "abril", "mayo", "junio",
    "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre",
]  # fmt: skip
MD_IMAGE = re.compile(r"(!\[[^\]]*\]\()([^)\s]+)((?:\s+\"[^\"]*\")?\))")
FRONT = re.compile(r"^﻿?---[ \t]*\n(.*?)\n---[ \t]*\n", re.S)

logger = logging.getLogger("articulo_pdf")


# %% 1. Leer el artículo
def split_front_matter(text: str) -> tuple[dict[str, Any], str]:
    match = FRONT.match(text)
    if match is None:
        return {}, text
    return yaml.safe_load(match.group(1)) or {}, text[match.end() :]


def display_date(iso: str) -> str:
    year, month, day = iso.split("-")
    return f"{int(day)} de {MONTHS[int(month) - 1]} de {year}"


def knit(repo: Path) -> None:
    # Renderiza article/index.Rmd a article/index.md. Las cifras del texto son
    # código de R, así que solo se pueden leer después de correr el análisis.
    source = repo / "article" / "index.Rmd"
    target = repo / "article" / "index.md"
    command = [
        RSCRIPT,
        "-e",
        f'knitr::knit("{source.as_posix()}", output = "{target.as_posix()}", quiet = TRUE)',
    ]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8")
    if result.returncode != 0:
        raise SystemExit(f"knitr falló al renderizar {source.name}:\n{result.stderr}")


def author_names(names: list[str], site: Path | None) -> list[str]:
    # Los autores pueden escribirse con su nombre o con su slug de
    # content/los-quantificadores/ del sitio. El slug solo se resuelve si se
    # indica la carpeta del sitio.
    resolved = []
    for entry in names:
        page = site / "content" / "los-quantificadores" / f"{entry}.md" if site else None
        if page is not None and page.exists():
            meta, _ = split_front_matter(page.read_text(encoding="utf-8"))
            resolved.append(str(meta["name"]))
        else:
            if re.fullmatch(r"[a-z0-9-]+", entry):
                logger.warning("autor sin nombre resuelto, se usa tal cual: %s", entry)
            resolved.append(entry)
    return resolved


# %% 2. Preparar el texto
def heading_shift(markdown: str) -> int:
    # La plantilla reserva el nivel 1 para el título, así que las secciones
    # deben quedar en el nivel 2.
    levels = [len(m.group(1)) for m in re.finditer(r"^(#{1,6}) ", markdown, re.M)]
    return 2 - min(levels) if levels else 0


def copy_images(body: str, repo: Path, img_dir: Path, charts: Path | None) -> str:
    # Con --graficos, junto a cada imagen se copia su <imagen>-web.pdf, el
    # gráfico interactivo del sitio dibujado con el tema común. figuras.lua lo
    # usa en lugar de la imagen de R; un gráfico sin versión web sigue con ella.
    copied: dict[str, str] = {}

    def repl(match: re.Match[str]) -> str:
        path = match.group(2)
        if re.match(r"https?://", path):
            return match.group(0)
        source = repo / "article" / path
        if not source.exists():
            logger.warning("imagen no encontrada: %s", path)
            return match.group(0)
        if path not in copied:
            img_dir.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, img_dir / source.name)
            web = charts / f"{source.stem}-web.pdf" if charts else None
            if web and web.exists():
                shutil.copy2(web, img_dir / web.name)
            elif charts:
                logger.info("sin gráfico web, queda la imagen: %s", path)
            copied[path] = f"img/{source.name}"
        return f"{match.group(1)}{copied[path]}{match.group(3)}"

    return MD_IMAGE.sub(repl, body)


def fingerprint_id(title: str, date: str, authors: list[str], body: str) -> str:
    # Identificador estable: cambia solo si cambia el texto, el título, la
    # fecha o los autores.
    text = "\n".join([title, date, *authors, body])
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()[:12].upper()
    return f"QNT-{digest[:4]}-{digest[4:8]}-{digest[8:]}"


# %% 3. Convertir a Typst
def to_typst(article: Path, build: Path, body: str, bibliography: str | None, csl: str) -> str:
    source = build / "article.md"
    source.write_text(body, encoding="utf-8")
    command = [
        PANDOC, "-f", READER, "-t", "typst", "--wrap=none",
        f"--shift-heading-level-by={heading_shift(body)}",
    ]  # fmt: skip
    # Pandoc aplica citeproc y los filtros en el orden de la línea de comandos.
    # citeproc va primero para que referencias.lua reciba las citas ya resueltas.
    if bibliography:
        command += [
            "--citeproc",
            f"--bibliography={article / 'article' / bibliography}",
            f"--csl={article / 'article' / csl}",
        ]
    command += [
        f"--lua-filter={PACKAGE / 'filters' / 'figuras.lua'}",
        f"--lua-filter={PACKAGE / 'filters' / 'referencias.lua'}",
        str(source),
    ]
    # Las imágenes se escriben con ruta desde la raíz de Typst (code/pdf/), y
    # pandoc corre desde ahí para que figuras.lua encuentre cada archivo.
    env = {**os.environ, "REVISTA_DIR": build.relative_to(PACKAGE).as_posix()}
    result = subprocess.run(
        command, capture_output=True, text=True, encoding="utf-8", env=env, cwd=PACKAGE
    )
    if result.returncode != 0:
        raise SystemExit(f"pandoc falló:\n{result.stderr}")
    if result.stderr.strip():
        logger.warning("pandoc: %s", result.stderr.strip())
    return result.stdout


def to_reference(article: Path, build: Path, bibliography: str | None, csl: str) -> None:
    # Texto visible esperado, el mismo que escribe convert.py de la revista.
    # check_pdf.py lo compara con el texto del PDF.
    command = [PANDOC, "-f", READER, "-t", "plain", "--wrap=none"]
    if bibliography:
        command += [
            "--citeproc",
            f"--bibliography={article / 'article' / bibliography}",
            f"--csl={article / 'article' / csl}",
        ]
    command += [f"--lua-filter={PACKAGE / 'filters' / 'figuras.lua'}", str(build / "article.md")]
    env = {
        **os.environ,
        "REVISTA_DIR": build.relative_to(PACKAGE).as_posix(),
        "REVISTA_REF": "1",
    }
    result = subprocess.run(
        command, capture_output=True, text=True, encoding="utf-8", env=env, cwd=PACKAGE
    )
    if result.returncode != 0:
        raise SystemExit(f"pandoc falló al escribir el texto de referencia:\n{result.stderr}")
    (build / "reference.txt").write_text(result.stdout, encoding="utf-8")


def main_typ(meta_name: str, edition: str) -> str:
    # Archivo principal: la misma composición de un artículo suelto que usa la
    # revista en build/typ/articulos/.
    return f'''// Generado por code/pdf/build_pdf.py. No editar a mano.
#import "../../typst/quantificador.typ": *

#let meta = yaml("{meta_name}")
#let edicion = "{edition}"
#let issn = "{ISSN}"
#let editorial = "{PUBLISHER}"

#show: revista.with(
  edicion: edicion,
  issn: issn,
  editorial: editorial,
  portada: false,
  titulo: meta.title,
  autores: meta.authors,
  fecha: meta.date,
  palabras: (meta.categories + meta.tags).dedup(),
  descripcion: meta.description,
  identificador: meta.doc_id,
  anio: meta.date.slice(0, 4),
)

#articulo(meta)[#include "article.typ"]
#colofon-articulo(meta, editorial)
'''


# %% 4. Compilar y escribir metadatos
def compile_pdf(main: Path, target: Path, log: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    command = [
        TYPST, "compile", "--root", str(PACKAGE), "--font-path", str(PACKAGE / "fonts"),
        "--ignore-system-fonts", str(main), str(target),
    ]  # fmt: skip
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8")
    log.write_text(result.stderr, encoding="utf-8")
    if result.returncode != 0:
        raise SystemExit(f"Typst no compiló {main.name}:\n{result.stderr}")
    if result.stderr.strip():
        logger.warning("Typst: %s", result.stderr.strip())


def build_xmp(info: dict) -> str:
    rights = f"© {info['years']} Laboratorio LIDE. Licencia CC BY-NC 4.0"
    terms = (
        "Puedes compartir y adaptar este documento citando la fuente y sin fines "
        "comerciales. Licencia Creative Commons Atribución-NoComercial 4.0 Internacional."
    )

    def items(tag: str, kind: str, values: list[str], lang: bool = False) -> str:
        attr = ' xml:lang="x-default"' if lang else ""
        inner = "".join(f"<rdf:li{attr}>{escape(v)}</rdf:li>" for v in values)
        return f"<{tag}><rdf:{kind}>{inner}</rdf:{kind}></{tag}>"

    return "".join([
        '<?xpacket begin="﻿" id="W5M0MpCehiHzreSzNTczkc9d"?>',
        '<x:xmpmeta xmlns:x="adobe:ns:meta/">',
        '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">',
        '<rdf:Description rdf:about=""'
        ' xmlns:dc="http://purl.org/dc/elements/1.1/"'
        ' xmlns:xmp="http://ns.adobe.com/xap/1.0/"'
        ' xmlns:xmpRights="http://ns.adobe.com/xap/1.0/rights/"'
        ' xmlns:cc="http://creativecommons.org/ns#"'
        ' xmlns:pdf="http://ns.adobe.com/pdf/1.3/">',
        "<dc:format>application/pdf</dc:format>",
        items("dc:title", "Alt", [info["title"]], lang=True),
        items("dc:creator", "Seq", info["authors"]),
        items("dc:description", "Alt", [info["subject"]], lang=True),
        items("dc:subject", "Bag", info["keywords"]),
        items("dc:publisher", "Bag", [HOLDER]),
        items("dc:rights", "Alt", [rights], lang=True),
        items("dc:language", "Bag", ["es-EC"]),
        f"<dc:identifier>{escape(info['doc_id'])}</dc:identifier>",
        f"<dc:source>{escape(info['url'])}</dc:source>",
        f"<xmp:CreatorTool>{escape(CREATOR)}</xmp:CreatorTool>",
        "<xmpRights:Marked>True</xmpRights:Marked>",
        f"<xmpRights:WebStatement>{POLICY_URL}</xmpRights:WebStatement>",
        items("xmpRights:UsageTerms", "Alt", [terms], lang=True),
        f'<cc:license rdf:resource="{LICENSE_URL}"/>',
        "<cc:attributionName>Laboratorio LIDE</cc:attributionName>",
        f'<cc:attributionURL rdf:resource="{escape(info["url"])}"/>',
        f"<pdf:Keywords>{escape(', '.join(info['keywords']))}</pdf:Keywords>",
        "</rdf:Description>",
        "</rdf:RDF>",
        "</x:xmpmeta>",
        '<?xpacket end="w"?>',
    ])


def stamp(path: Path, info: dict) -> None:
    doc = fitz.open(path)
    metadata = dict(doc.metadata)
    metadata.update({
        "title": info["title"],
        "author": "; ".join(info["authors"]),
        "subject": info["subject"],
        "keywords": ", ".join(info["keywords"]),
        "creator": CREATOR,
    })  # fmt: skip
    doc.set_metadata(metadata)
    info_xref = int(doc.xref_get_key(-1, "Info")[1].split()[0])
    custom = {
        "Rights": f"© {info['years']} Laboratorio LIDE. CC BY-NC 4.0",
        "License": LICENSE_URL,
        "Source": info["url"],
        "DocumentID": info["doc_id"],
        "Publisher": HOLDER,
    }
    for key, value in custom.items():
        doc.xref_set_key(info_xref, key, fitz.get_pdf_str(value))
    doc.set_xml_metadata(build_xmp(info))
    doc.xref_set_key(doc.pdf_catalog(), "MarkInfo", "<</Marked true>>")
    doc.saveIncr()
    doc.close()


# %% 5. Principal
def main() -> None:
    parser = argparse.ArgumentParser(description="Genera el PDF de un artículo.")
    parser.add_argument("repo", type=Path, help="carpeta del repositorio del artículo")
    parser.add_argument("--knit", action="store_true", help="renderiza index.Rmd con knitr antes")
    parser.add_argument("--site", type=Path, help="carpeta del sitio, para resolver los slugs de autores")
    parser.add_argument(
        "--doc-id",
        help="identificador del documento; por defecto, `doc_id` del front matter o una huella del texto",
    )
    parser.add_argument(
        "--graficos",
        type=Path,
        help="carpeta con los <imagen>-web.pdf del artículo (revista/build/content/<edición>/<slug>/img/ del sitio)",
    )
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(message)s")

    repo = args.repo.resolve()
    if args.knit:
        knit(repo)
    source = repo / "article" / "index.md"
    if not source.exists():
        raise SystemExit(f"Falta {source}. Renderiza index.Rmd o usa --knit.")
    front, body = split_front_matter(source.read_text(encoding="utf-8"))
    for key in ("title", "date", "url", "categories"):
        if key not in front:
            raise SystemExit(f"Falta el campo `{key}` en el front matter de {source.name}")

    date = str(front["date"])[:10]
    slug = str(front.get("slug", repo.name))
    slug = re.sub(rf"^{date}-", "", slug)
    name = f"{date}-{slug}"
    authors = author_names([str(a) for a in front.get("authors", [])], args.site)
    build = PACKAGE / "build" / slug
    if build.exists():
        shutil.rmtree(build)
    build.mkdir(parents=True)

    charts = args.graficos.resolve() if args.graficos else None
    body = copy_images(body, repo, build / "img", charts)

    # `nocite` lista referencias que no se citan en el texto (`@*` las incluye
    # todas). Pandoc solo lo lee de un bloque de metadatos dentro del cuerpo.
    if "nocite" in front:
        nocite = yaml.safe_dump({"nocite": front["nocite"]}, allow_unicode=True)
        body = f"---\n{nocite}---\n\n{body}"
    bibliography = front.get("bibliography")
    csl = str(front.get("csl", "citation-es.csl"))
    typst_body = to_typst(repo, build, body, bibliography, csl)
    to_reference(repo, build, bibliography, csl)
    # Typst no hereda los imports del archivo principal, así que el cuerpo
    # importa la plantilla por sí mismo.
    preamble = '#import "../../typst/quantificador.typ": *\n\n'
    (build / "article.typ").write_text(preamble + typst_body, encoding="utf-8")

    keywords = list(dict.fromkeys([*map(str, front["categories"]), *map(str, front.get("tags", []))]))
    meta = {
        "title": str(front["title"]),
        "short_title": str(front.get("short_title", front["title"])),
        "date": date,
        "date_display": display_date(date),
        "authors": authors,
        "categories": [str(c) for c in front["categories"]],
        "tags": [str(t) for t in front.get("tags", [])],
        "description": str(front.get("description", "")).strip(),
        "url": str(front["url"]),
        # Un artículo ya publicado en la revista conserva el identificador de su
        # edición (build/content/<edición>/<slug>/meta.yaml del sitio), así que
        # se copia al front matter como `doc_id` o se pasa con --doc-id.
        "doc_id": str(
            args.doc_id or front.get("doc_id") or fingerprint_id(str(front["title"]), date, authors, body)
        ),
    }
    (build / "meta.yaml").write_text(
        yaml.safe_dump(meta, allow_unicode=True, sort_keys=False, width=1000), encoding="utf-8"
    )
    main = build / "main.typ"
    main.write_text(main_typ("meta.yaml", str(front.get("edition", ""))), encoding="utf-8")

    target = repo / "outputs" / "pdf" / f"{name}.pdf"
    compile_pdf(main, target, build / "compile.log")
    stamp(
        target,
        {
            "title": meta["title"],
            "authors": authors,
            "subject": meta["description"] or meta["title"],
            "keywords": keywords,
            "url": meta["url"],
            "doc_id": meta["doc_id"],
            "years": date[:4],
        },
    )
    logger.info("PDF escrito: %s (%s)", target, meta["doc_id"])


if __name__ == "__main__":
    main()
