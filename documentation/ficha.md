# Ficha del artículo

Completa esta ficha al crear el repositorio y mantenla al día. Es el único
lugar con datos propios del artículo; el README es igual en todos los
repositorios.

## Identificación

- **Título:** Una perspectiva cuantitativa sobre las protestas en Ecuador
- **Autoría:** Daniel Sánchez Pazmiño
- **Fecha de publicación:** 2022-07-16
- **Artículo publicado:** https://elquantificador.org/post/politica/perspectiva-cuantitativa-protestas-ecuador/
- **Categoría:** Política; Valores y comportamiento (el sitio lista ambas)
- **Edición:** Julio 2022-Enero 2023

## Estado

Publicado el 2022-07-16. El texto publicado está en `article/index.md` y el
PDF en `pdf/articulos/2022-07-16-protestas.pdf`. En el sitio, el repositorio
enlazado es `dsanchezp18/protests-article`; este es su repositorio en la
organización.

En 2026 el repositorio se adaptó a la plantilla: `MASTER.R` corre la limpieza
y el análisis de punta a punta y reproduce las dos figuras y las cifras del
artículo (ver "Reproducción").

## Pregunta y alcance

El artículo usa el Barómetro de las Américas de LAPOP para describir cómo se
comportan los ecuatorianos frente a las protestas tras los 18 días de
movilizaciones de junio de 2022: quiénes participan en protestas y cómo se
relaciona esa participación con el respeto al derecho a protestar, la
aprobación presidencial y la identificación política. La cobertura es
nacional; la batería de protestas va de 2006 a 2019 (la ronda 2016 se levantó
de noviembre de 2016 a enero de 2017). La unidad de análisis es la persona
encuestada en edad de votar (16 años o más). Las estimaciones usan el diseño
muestral de LAPOP: conglomerados `upm`, estratos `estratopri` y pesos
`weight1500`.

## Requisitos

- R 4.5.2 (versión con la que se verificó la corrida de 2026; el registro está
  en `outputs/tables/session_info.txt`).
- Paquetes de R: broom 1.0.12, car 3.1-5, haven 2.5.5, openxlsx 4.2.8.1,
  patchwork 1.3.2, purrr 1.2.1, survey 4.5, tidyverse 2.0.0.
- Otros programas o pasos manuales: no se requieren. Los scripts ya no
  instalan paquetes; si falta alguno, instálalo antes de correr `MASTER.R`.

## Fuentes de datos

| Fuente | Institución | Periodo | Acceso | Script |
|---|---|---|---|---|
| Barómetro de las Américas, bases públicas de Ecuador por ola (`.dta` y `.csv`) y base combinada 2004-2019 (`.Rdata`) | Latin American Public Opinion Project (LAPOP), Vanderbilt University | 2004 a 2021 (batería de protestas, 2006 a 2019) | Descarga manual desde LAPOP Lab | `code/cleaning/01_clean_lapop.R` |

Las bases del Barómetro de las Américas (AmericasBarometer) no se incluyen en
este repositorio. El acuerdo de uso de LAPOP Lab no permite distribuir,
compartir ni publicar los datos en ninguna forma; solo permite compartir el
código de replicación. Descárgalas gratis desde el sitio oficial de LAPOP Lab,
en el Center for Global Democracy de Vanderbilt University:
https://www.vanderbilt.edu/center-for-global-democracy/data/
Al entrar aceptas su acuerdo de uso. Toda publicación que use estos datos debe
incluir la nota: "These data were supplied by LAPOP Lab at Vanderbilt
University, which takes no responsibility for any interpretation of the data."

Coloca las bases de Ecuador por ola en `data/raw/dta/ecuAAAA.dta` (2004 a
2021) y las mismas olas en CSV en `data/raw/csv/dfAAAA.csv` (2004 a 2019).
`data/raw/rdata/LAPOP 2004-2019 Merged.Rdata` (objeto `df_all`) es la base
combinada 2004 a 2019 que armó el autor a partir de esas olas; su
construcción no está documentada en este repositorio. El código original las
bajaba de una copia en Google Drive que ya no existe; ese script está en
`documentation/archive/code/`.

## Salidas

- `data/intermediate/LAPOP AAAA Manipulated Dataframe.Rdata`: bases
  recodificadas por ola.
- `data/final/LAPOP 2004-2019 Manipulated Dataframe.Rdata`: base combinada
  que usa el análisis (`df`). También se escriben las combinadas 2004-2021 y
  2014-2016.
- `outputs/graphs/graf1-participacion-protestas.png`: participación en
  protestas por ola, 2006-2019 (gráfico 1 del artículo).
- `outputs/graphs/graf2-politica-y-protestas.png`: aprobación de las protestas
  y del Presidente por ola (gráfico 2 del artículo).
- `outputs/tables/session_info.txt`: registro de la corrida.
- Las figuras publicadas están en `article/images/` con los mismos nombres.

## Reproducción

Verificación de noviembre de 2026 con R 4.5.2:

- La base `data/final/LAPOP 2004-2019 Manipulated Dataframe.Rdata` que genera
  `01_clean_lapop.R` es idéntica, variable por variable (17 992 filas y 1 086
  columnas), a la que el autor versionó en 2022 y que el análisis descargaba
  de Drive.
- Las cifras coinciden con el texto: participación en protestas de 21,6 % en
  2006 y 7,7 % en 2019; aprobación de las protestas en general de 74 % entre
  quienes protestan y 57 % entre quienes no; aprobación de las protestas de la
  oposición de 62 % y 55 %.
- Las dos figuras coinciden visualmente con las de `article/images/`; los
  archivos no son idénticos byte a byte por cambios de versión de ggplot2.

## Cambios al adaptar el repositorio

- `code/protestas_data_manipulation.R` pasó a
  `code/cleaning/01_clean_lapop.R` y `code/protestas_analysis.R` a
  `code/analysis/01_describe_protestas.R`. Solo cambiaron rutas: el análisis
  lee la base combinada de `data/final/` en lugar de descargarla de Drive, y
  los bloques `if(!require()) install.packages()` se cambiaron por
  `library()`.
- `images/` pasó a `outputs/graphs/`; `report/` (texto en Rmd, HTML y DOCX) y
  los `.Rhistory` del autor pasaron a `documentation/archive/`.

## README anterior

Texto del README de este repositorio antes de adoptar el README estándar,
conservado sin cambios de contenido para no perder información. Las rutas que
menciona son las anteriores a la adaptación.

### Una perspectiva cuantitativa sobre las protestas en Ecuador

Este repositorio contiene el código y los archivos necesarios para analizar la participación en protestas en Ecuador utilizando los datos de LAPOP.

#### Requisitos
- R (se recomienda usar RStudio).
- Paquetes de R que se instalarán automáticamente al ejecutar los scripts.
- Opcionalmente LaTeX para compilar el artículo en PDF.

#### Cómo reproducir el análisis
1. Clona o descarga este repositorio.
2. Ejecuta `code/protestas_download.R` para descargar la base de datos desde Google Drive.
3. Corre `code/protestas_data_manipulation.R` para procesar y guardar las bases de datos.
4. Finalmente ejecuta `code/protestas_analysis.R` para generar las figuras y el artículo.

Para mas información, revisa el perfil de GitHub del [autor](https://github.com/dsanchezp18).
