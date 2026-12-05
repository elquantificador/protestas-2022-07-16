# ============================================================
# Exportar los datos de los gráficos interactivos
# Author: Daniel Sánchez Pazmiño
# Purpose: Escribir un JSON por gráfico del artículo para la versión
#   interactiva (Observable Plot) en elquantificador.org. Repite las
#   proporciones ponderadas de code/analysis/01_describe_protestas.R con
#   el mismo diseño muestral de LAPOP (UPM, estrato y weight1500) y guarda
#   el porcentaje, su intervalo de confianza de 95% y la etiqueta que
#   muestra el gráfico publicado.
# Inputs:  data/final/LAPOP 2004-2019 Manipulated Dataframe.Rdata
# Outputs: outputs/observable/grafico1.json, grafico2.json
# ============================================================

# 0. Setup ----

library(dplyr)
library(haven)
library(jsonlite)
library(purrr)
library(stringr)
library(survey)

output_dir <- "outputs/observable"
script_path <- "code/analysis/02_export_observable_json.R"

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

# Colores y textos copiados de los gráficos publicados

quant_blue <- "#09A4CC"
quant_grey <- "#5C7C94"
quant_red <- "#F44D54"

caption_grafico1 <- paste(
  "Fuente: El Barómetro de las Américas por el Proyecto de Opinión Pública",
  "de América Latina (LAPOP), www.LapopSurveys.org. Las barras representan",
  "intervalos de confianza del 95% con errores ajustados por diseño",
  "muestral multietapa estratificado. Las líneas punteadas representan",
  "protestas de importancia en el país. Las encuestas fueron realizadas de",
  "enero a marzo de cada año, excepto la ronda 2016, realizada de noviembre",
  "2016 a enero 2017. Las cifras representan el porcentaje de personas que",
  "han protestado en los últimos 12 meses sobre el total de personas en",
  "edad de votar (mayores a 16)."
)

caption_grafico2 <- paste(
  "Fuente: El Barómetro de las Américas por el Proyecto de Opinión Pública",
  "de América Latina (LAPOP), www.LapopSurveys.org. Las barras representan",
  "intervalos de confianza al 95% con errores ajustados por diseño muestral",
  "multietapa y estratificado. Las encuestas fueron realizadas de enero a",
  "marzo de cada año excepto la ronda 2016, realizada de noviembre 2016 a",
  "enero 2017. Las líneas punteadas en gris representan los límites",
  "inferiores y superiores del intervalo de confianza al 95%. El porcentaje",
  "que aprueba las protestas se calcula para quienes responden números",
  "mayores a 4 (del 1 al 10). El porcentaje que confía en el Presidente se",
  "calcula para quienes responden números mayores a 4 (del 1 al 7) mientras",
  "que la aprobación se calcula para quienes responden números mayores a 3",
  "(del 1 al 5). Los porcentajes son sobre el total de personas en edad de",
  "votar (mayores a 16) del Ecuador."
)

# 1. Read inputs ----

# La base guarda etiquetas de haven; las comparaciones numéricas de abajo
# necesitan los códigos sin etiquetas.

load("data/final/LAPOP 2004-2019 Manipulated Dataframe.Rdata")

lapop <- zap_labels(df)

# 2. Prepare data ----

# Aprobación de la protesta: respuestas mayores a 5 en la escala de 1 a 10,
# igual que en 01_describe_protestas.R.

lapop <- lapop |>
  mutate(
    prot_desap = if_else(e5 > 5, 1, 0),
    prot_desap_op = if_else(d2 > 5, 1, 0),
    pres_conf_dic = as.factor(pres_conf_dic)
  )

lapop_des <- svydesign(
  ids = ~upm,
  strata = ~estratopri,
  weights = ~weight1500,
  nest = TRUE,
  na.action = "na.exclude",
  data = lapop
)

# 3. Calculate estimates ----

# svyby() devuelve la proporción y su error estándar por año. Se pasan a
# porcentaje y el intervalo es +/- 1,96 errores estándar, como en el
# gráfico publicado.

yearly_share <- function(formula, estimate, se, series) {
  svyby(formula, ~year, design = lapop_des, svymean, na.rm = TRUE) |>
    as_tibble() |>
    transmute(
      category = as.character(year),
      series = series,
      value = round(100 * .data[[estimate]], 4),
      low = round(100 * (.data[[estimate]] - 1.96 * .data[[se]]), 4),
      high = round(100 * (.data[[estimate]] + 1.96 * .data[[se]]), 4)
    )
}

# Gráfico 1: la ronda 2004 no preguntó por participación y sale en cero,
# por eso se excluye igual que en el gráfico publicado. La etiqueta es
# round(protest, 4) * 100.

protest_share <- yearly_share(~protest, "protest", "se", "Participó") |>
  filter(value > 0) |>
  mutate(
    panel = "participacion",
    label = str_replace(as.character(round(value, 2)), "\\.", ",")
  )

# Gráfico 2, panel izquierdo: aprobación de la protesta

protest_approval <- bind_rows(
  yearly_share(
    ~prot_desap, "prot_desap", "se",
    "Aprueba las protestas en general"
  ),
  yearly_share(
    ~prot_desap_op, "prot_desap_op", "se",
    "Aprueba las protestas de grupos de oposición al gobierno"
  )
) |>
  mutate(panel = "protestas")

# Gráfico 2, panel derecho: la confianza en el Presidente no se preguntó en
# 2004 ni 2006

president_approval <- bind_rows(
  yearly_share(
    ~pres_conf_dic, "pres_conf_dicYes", "se.pres_conf_dicYes",
    "Confía en el Presidente"
  ) |>
    filter(!category %in% c("2004", "2006")),
  yearly_share(
    ~pres_aprov_dic, "pres_aprov_dicYes", "se.pres_aprov_dicYes",
    "Aprueba el trabajo del Presidente"
  )
) |>
  mutate(panel = "gobierno")

# 4. Write outputs ----

# Las líneas verticales y las etiquetas de gobierno usan las posiciones del
# eje de ggplot: el primer año es 1, el segundo 2 y así sucesivamente.

grafico1 <- list(
  id = "protestas-2022-grafico1",
  kind = "panel-ci",
  config = list(
    title = "Participación en protestas del Ecuador 2006-2019",
    subtitle = paste(
      "¿En los últimos 12 meses ha participado en una manifestación o",
      "protesta pública?"
    ),
    mark = "bar",
    panel = "panel",
    category = "category",
    series = "series",
    value = "value",
    low = "low",
    high = "high",
    label = "label",
    label_position = "inside",
    panels = list(list(
      id = "participacion",
      y_label = "% de personas mayores a 16 que han protestado",
      dividers = list(
        list(at = 0.5), list(at = 3.45), list(at = 5.55), list(at = 7.5)
      )
    )),
    divider_color = quant_red,
    divider_width = 2.5,
    palette = list("Participó" = quant_blue),
    bar_stroke = "#000000",
    bar_width = 0.7,
    hide_legend = TRUE,
    hide_value_axis = TRUE,
    value_domain = c(0, 25),
    value_label = "Personas que protestaron",
    value_unit = "%",
    decimals = 2,
    source_note = caption_grafico1
  ),
  source_script = script_path,
  data = protest_share
)

grafico2 <- list(
  id = "protestas-2022-grafico2",
  kind = "panel-ci",
  config = list(
    title = paste(
      "Actitudes políticas de los ecuatorianos en edad de votar 2006-2019"
    ),
    mark = "line",
    panel = "panel",
    category = "category",
    series = "series",
    value = "value",
    low = "low",
    high = "high",
    category_order = c(
      "2004", "2006", "2008", "2010", "2012", "2014", "2016", "2019"
    ),
    panels = list(
      list(
        id = "protestas",
        title = "Actitudes hacia protestas",
        subtitle = "Porcentaje que aprueba la protesta pacífica",
        y_label = "% de personas que aprueban protestas",
        value_domain = c(35, 74),
        value_ticks = c(40, 50, 60, 70),
        ci_color = quant_grey,
        palette = list(
          "Aprueba las protestas en general" = "#964B00",
          "Aprueba las protestas de grupos de oposición al gobierno" =
            quant_red
        )
      ),
      list(
        id = "gobierno",
        title = "Actitudes hacia el gobierno",
        subtitle = paste(
          "Porcentaje que aprueba o confia en el Presidente de la República"
        ),
        y_label = "% de aprobación",
        value_domain = c(5, 76),
        value_ticks = c(10, 20, 30, 40, 50, 60, 70),
        ci_color = "#7F7F7F",
        dividers = list(list(at = 2.5), list(at = 7.5)),
        annotations = list(
          list(x = 1.6, y = 38, text = "Gob. de\nGutiérrez-\nPalacio"),
          list(x = 5, y = 40, text = "Gob. de Correa"),
          list(x = 8.05, y = 66, text = "Gob. de\nMoreno")
        ),
        palette = list(
          "Confía en el Presidente" = "#61346B",
          "Aprueba el trabajo del Presidente" = "#BF69C2"
        )
      )
    ),
    divider_color = quant_grey,
    divider_width = 1,
    value_label = "Porcentaje",
    value_unit = "%",
    decimals = 1,
    height = 430,
    height_compact = 360,
    source_note = caption_grafico2
  ),
  source_script = script_path,
  data = bind_rows(protest_approval, president_approval)
)

walk2(
  list(grafico1, grafico2),
  c("grafico1.json", "grafico2.json"),
  \(payload, file_name) {
    write_json(
      payload,
      file.path(output_dir, file_name),
      auto_unbox = TRUE,
      pretty = TRUE,
      digits = NA
    )
  }
)

message("JSON de los gráficos interactivos escritos en ", output_dir)
