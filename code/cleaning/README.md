# Cleaning

## Propósito

Descarga y limpieza de cada fuente. Un script por fuente y etapa.

## Contenido

- `01_clean_lapop.R`: une y recodifica las olas de LAPOP de `data/raw/` y
  escribe las bases por año en `data/intermediate/` y las combinadas en
  `data/final/`.

## Convención de nombres

`NN_download_<fuente>.R` y `NN_clean_<base>.R`.

## Dependencias

Lee `data/raw/`.
