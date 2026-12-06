# PDF del artículo

Genera el PDF de un artículo con el diseño de la revista de El Quantificador
(Typst). Cada repositorio de artículo trae esta carpeta desde la plantilla. El
generador escribe `outputs/pdf/<fecha>-<slug>.pdf` en el repositorio y no forma
parte de `MASTER.R`: se corre aparte, cuando el artículo ya está publicado.

## Uso

Desde la raíz del repositorio del artículo:

```text
python code/pdf/build_pdf.py . --site ../quantificador
```

- `.` es el repositorio del artículo. Puede ser otra ruta si corres el script
  desde otro repositorio.
- `--knit` renderiza `article/index.Rmd` a `article/index.md` con knitr antes de
  convertir. Sin `--knit`, se usa el `article/index.md` que ya exista.
- `--site` es opcional. Sirve para convertir los slugs de los autores
  (`daniel-sanchez`) en su nombre, leyendo `content/los-quantificadores/` del
  sitio.
- `--graficos` es opcional. Es la carpeta con los gráficos del artículo que la
  revista dibuja desde los datos del sitio con el tema común:
  `revista/build/content/<edición>/<slug>/img/` del sitio, después de
  `make extract graficos` en `revista/`. Cada imagen que tenga ahí su
  `<imagen>-web.pdf` se reemplaza por ese PDF vectorial, como en la revista; las
  demás quedan con la imagen de R.

```text
python code/pdf/build_pdf.py . --site ../quantificador   --graficos ../quantificador/revista/build/content/<edición>/<slug>/img
```

Herramientas: Typst 0.15.1, Pandoc 3.6.3, Python 3.10 o superior con PyYAML y
PyMuPDF (`pip install -r code/pdf/requirements.txt`) y R con knitr para `--knit`.
Las variables `TYPST`, `PANDOC` y `RSCRIPT` indican otra ruta si no están en el PATH.

## Front matter que necesita

`article/index.md` (o `index.Rmd`) debe tener, como mínimo:

```yaml
title: "Título del artículo"
date: '2026-06-05'
url: 'https://elquantificador.org/post/economia/2026-06-05-mi-articulo/'
categories: [Economía]
```

Opcionales: `slug` (el prefijo de fecha se quita si repite `date`), `short_title`
(pie de página), `description`, `tags`, `authors`, `edition`, `bibliography`, `csl` y `doc_id`.

Un artículo que ya está en una edición de la revista debe conservar su
identificador. Cópialo de `revista/build/content/<edición>/<slug>/meta.yaml` del
sitio al campo `doc_id` del front matter, o pásalo con `--doc-id`. Sin ninguno de
los dos, el identificador es una huella del título, la fecha, los autores y el texto.

## Verificación

```text
python code/pdf/check_pdf.py outputs/pdf/<fecha>-<slug>.pdf --expect-doc-id QNT-XXXX-XXXX-XXXX
```

Revisa el título, los autores, la licencia y el identificador en los metadatos,
el pie con el identificador, la marca de agua, la nota final y que el texto del
artículo aparezca en el PDF (las mismas reglas que `make check` de la revista). Usa
`pdftotext` (variable `PDFTOTEXT`). Un PDF que no pasa no se publica.

## Qué hace

1. Lee el front matter y el texto de `article/index.md`. El texto no se reescribe.
2. Copia las imágenes de `article/` a `code/pdf/build/<slug>/img/` y, con
   `--graficos`, el `<imagen>-web.pdf` de cada una que lo tenga.
3. Convierte el texto a Typst con Pandoc y los filtros de `filters/` (figuras con
   pie y nota, lista de referencias con `article/citation-es.csl`).
4. Compila con Typst usando solo las fuentes de `fonts/`.
5. Escribe en el PDF los metadatos de autoría y licencia CC BY-NC 4.0, el
   identificador del documento y la dirección de la versión original.

Los intermedios quedan en `code/pdf/build/` y no se versionan.

## Qué no incluye todavía

- Parches y omisiones de texto del sitio. Un artículo escrito aquí no los necesita.
