# Repositorio de replicación de El Quantificador

Este repositorio reúne los datos, el código y el artículo de una publicación
de [El Quantificador](https://elquantificador.org/), el blog de análisis
cuantitativo del Laboratorio de Investigación para el Desarrollo del Ecuador
(LIDE). Esta plantilla propone una estructura común que se adapta a cada artículo.

Los datos propios de cada artículo (título, autoría, fuentes, estado y
salidas) están en [`documentation/ficha.md`](documentation/ficha.md).

## Cómo replicar

1. Clona el repositorio y abre el archivo `.Rproj` de la raíz con RStudio, o
   abre una terminal en la raíz del repositorio.
2. Instala los paquetes de R que figuran en `documentation/ficha.md`.
3. Corre desde la raíz:

   ```text
   Rscript MASTER.R
   ```

`MASTER.R` descarga los insumos a `data/raw/`, los limpia, calcula los
resultados y escribe tablas y figuras en `outputs/`. En un artículo nuevo,
también copia las figuras numeradas a `article/images/` y las tablas usadas en
el texto a `article/tables/`. En un artículo ya publicado, `article/` guarda la
versión publicada y el pipeline no la sobrescribe.

Adapta los scripts y `MASTER.R` a las fuentes y al análisis del artículo.
La plantilla contiene ejemplos con campos por completar; no es un análisis listo
para ejecutar. Documenta en la ficha los pasos manuales y las excepciones.

Para ver el artículo, abre `article/index.Rmd` en RStudio y usa Knit. La
versión publicada se genera desde el repositorio del sitio con `blogdown`. Si
el artículo ya se publicó, su texto está en `article/index.md` y su PDF en
`outputs/pdf/`.

## Requisitos

- R y los paquetes listados en `documentation/ficha.md`.
- Los scripts no instalan paquetes. Si falta alguno, R se detiene en
  `library()` y te dice cuál es.
- Para revisar el estilo del código: `lintr` y `styler`
  (`Rscript code/setup/style_project.R`).

## Estructura

```text
MASTER.R               Punto de entrada: ejecuta el pipeline en orden
article/               Artículo para el sitio (index.Rmd) y texto publicado
                       para el PDF (index.md)
code/cleaning/         Descarga y limpieza de cada fuente
code/analysis/         Cálculos, tablas y figuras
code/functions/        Funciones compartidas por más de un script
code/setup/            Herramientas fuera del pipeline (estilo y lint)
code/pdf/              Generador del PDF del artículo, fuera del pipeline
data/raw/              Descargas originales, sin modificar (no se versionan)
data/intermediate/     Bases limpias por fuente (no se versionan)
data/final/            Bases listas para el análisis (no se versionan)
documentation/         Ficha del artículo, fuentes, diccionarios y notas
outputs/graphs/        Figuras generadas por el código
outputs/tables/        Tablas generadas por el código
outputs/pdf/           PDF del artículo publicado (se versiona)
```

## Datos

Las fuentes de cada artículo están en `documentation/fuentes.csv`, con su
enlace oficial. Los datos crudos no se versionan: el script de descarga los
vuelve a obtener cuando es posible; documenta las descargas manuales en la ficha. Los datos de terceros conservan los términos de su fuente
(ver `DATA-NOTICE.md`).

## Publicación en el sitio

Copia el contenido de `article/` a `content/post/[categoria]/[slug]/` en el
repositorio del sitio. Revisa que `authors` coincida con un archivo de
`content/los-quantificadores/` y que `repository_url` apunte a este
repositorio. Incluye `article/tables/` y `citation-es.csl` para que los
valores en línea y las referencias se puedan renderizar en el sitio. Revisa
que las tablas copiadas no contengan datos personales y que la fuente permita
su publicación.

Si un gráfico del artículo se publica también en redes o en Visualizaciones,
se rehace en `graficos-el-quantificador` a partir de una tabla de
`data/final/` o `outputs/tables/`, con su propia fila en el catálogo.

## PDF del artículo

Cuando el artículo se publica, `article/index.md` guarda el texto tal como
salió en el sitio, con el identificador `doc_id` de su edición de la revista.
`outputs/pdf/<fecha>-<slug>.pdf` es el PDF generado a partir de ese texto.
Los dos se versionan, y el sitio publica el PDF desde este repositorio.

Para generarlo y revisarlo, desde la raíz del repositorio:

```text
python code/pdf/build_pdf.py . --site ../quantificador
python code/pdf/check_pdf.py outputs/pdf/<fecha>-<slug>.pdf --expect-doc-id QNT-XXXX-XXXX-XXXX
```

Un PDF que no pasa `check_pdf.py` no se publica. Luego, en el repositorio del
sitio, agrega `pdf_repo` al artículo en `revista/editions.yaml` y ejecuta
`revista/scripts/publish_site.py`. Los requisitos (Typst, Pandoc y Python) y el
front matter que necesita `index.md` están en
[`code/pdf/README.md`](code/pdf/README.md).

## Licencias y cómo citar

- **Código:** [MIT](LICENSE).
- **Texto, figuras y tablas:** [CC BY-NC 4.0](LICENSE-content).
- **Estilo de citas `article/citation-es.csl`:** CC BY-SA 3.0; sus créditos
  y licencia están en el archivo.
- **Datos de terceros:** conservan los términos de su fuente
  ([aviso](DATA-NOTICE.md)).
- **Nombre y logotipos:** todos los derechos reservados.

Las cifras y resultados pueden citarse libremente. Menciona a los autores y a
El Quantificador (LIDE) y enlaza la publicación original. Los usos comerciales
de gráficos, tablas o texto requieren autorización previa:
elquantificador@laboratoriolide.org. Ver también `CITATION.cff` y
`CONTRIBUTING.md`.
