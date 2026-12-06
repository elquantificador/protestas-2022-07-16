// ============================================================
// Plantilla de la revista de El Quantificador
//
// Define el diseño de una edición: portada, índice, encabezado y pie,
// apertura de cada artículo y estilos del texto. Los artículos se
// convierten con Pandoc (scripts/convert.py) y llaman a las funciones
// de este archivo: #lead, #grafico y #referencias.
// ============================================================

// Colores del sistema de El Quantificador
#let azul = rgb("#006b8f")
#let rojo = rgb("#a8363d")
#let texto = rgb("#3b3b3b")
#let titulos = rgb("#333333")
#let gris = rgb("#5b6671")
#let linea = rgb("#e3e8ed")

#let grafico-contador = counter("grafico")
#let alto-maximo-grafico = 15cm

// Línea horizontal que Pandoc escribe como #horizontalrule
#let horizontalrule = block(
  above: 1.4em,
  below: 1.4em,
  line(length: 100%, stroke: 0.6pt + linea),
)

// Primer párrafo del artículo, en un tamaño mayor
#let lead(body) = block(
  above: 1.2em,
  below: 1.6em,
  text(size: 12.5pt, fill: titulos, body),
)

// Gráfico a todo el ancho de la columna. Arriba va el título ("Gráfico N: ...")
// y abajo la fuente y la nota, en gris pequeño. Flota: se coloca arriba o abajo
// de la primera página donde cabe y el texto rellena el resto, para no dejar
// huecos. Una imagen más alta que el límite se reduce, y una de baja
// resolución no se amplía más allá de `ancho-max`.
#let grafico(ruta, alt: "", caption: none, note: none, ancho-max: none, alto-max: alto-maximo-grafico) = place(
  auto,
  float: true,
  clearance: 1.8em,
  block(width: 100%, breakable: false, {
    grafico-contador.step()
    set align(left)
    set par(justify: false, leading: 0.6em, spacing: 0.7em)
    {
      set text(size: 9.5pt, weight: 700, fill: titulos)
      if caption != none {
        caption
      } else {
        [Gráfico #context grafico-contador.display().]
      }
    }
    v(7pt)
    layout(size => {
      let ancho = if ancho-max != none and ancho-max < size.width { ancho-max } else { size.width }
      let medida = measure(image(ruta))
      if medida.height / medida.width * ancho > alto-max {
        align(center, image(ruta, height: alto-max, alt: alt))
      } else {
        align(center, image(ruta, width: ancho, alt: alt))
      }
    })
    if note != none {
      v(6pt)
      set text(size: 8pt, fill: gris)
      note
    }
  }),
)

// Lista de referencias de un artículo
#let referencias(body) = {
  set text(size: 8.8pt)
  set par(justify: false, leading: 0.6em, spacing: 0.8em)
  set enum(indent: 0pt, body-indent: 0.7em, spacing: 0.8em)
  body
}

// Portada de la edición
#let portada(edicion, issn, editorial) = page(
  header: none,
  footer: none,
  margin: (top: 4cm, bottom: 3.5cm, x: 3cm),
  {
    image("assets/logo.png", width: 11cm)
    v(5.5cm)
    rect(width: 4.5cm, height: 7pt, fill: azul)
    v(0.9cm)
    text(size: 13pt, fill: gris)[Edición]
    v(0.2cm)
    // El nombre de la edición se reduce lo necesario para ocupar una sola línea
    layout(size => {
      let etiqueta(tam) = text(size: tam, weight: 700, fill: titulos, hyphenate: false, edicion)
      let ancho = measure(etiqueta(34pt)).width
      etiqueta(if ancho > size.width { 34pt * (size.width / ancho) * 0.97 } else { 34pt })
    })
    v(1fr)
    line(length: 100%, stroke: 0.6pt + linea)
    v(0.3cm)
    grid(
      columns: (1fr, auto),
      text(size: 10.5pt, fill: gris)[#editorial],
      text(size: 10.5pt, fill: gris)[ISSN #issn],
    )
  },
)

// Índice con título, autor y página de cada artículo
#let indice() = {
  pagebreak(weak: true)
  text(size: 24pt, weight: 700, fill: titulos)[Índice]
  v(0.4cm)
  rect(width: 3cm, height: 5pt, fill: azul)
  v(1cm)
  context {
    for entrada in query(<articulo>) {
      let pagina = entrada.location().page()
      block(width: 100%, above: 0pt, below: 1.3em, breakable: false, link(
        entrada.location(),
        grid(
          columns: (1fr, auto),
          column-gutter: 1.2em,
          {
            text(size: 11pt, weight: 600, fill: titulos, entrada.value.titulo)
            linebreak()
            text(size: 9.5pt, fill: gris, entrada.value.autores.join(", ", last: " y "))
          },
          align(right, text(size: 11pt, weight: 600, fill: azul)[#pagina]),
        ),
      ))
    }
  }
}

// Apertura y cuerpo de un artículo. `meta` es el meta.yaml del artículo.
#let articulo(meta, body) = {
  pagebreak(weak: true)
  [#metadata((
    titulo: meta.title,
    corto: meta.short_title,
    autores: meta.authors,
  )) <articulo>]
  grafico-contador.update(0)
  counter(footnote).update(0)

  image("assets/logo.png", height: 0.95cm)
  v(0.4cm)
  rect(width: 100%, height: 6pt, fill: azul)
  v(0.6cm)
  for categoria in meta.categories {
    box(
      fill: rojo,
      radius: 20pt,
      inset: (x: 9pt, y: 4.5pt),
      text(size: 8.5pt, weight: 600, fill: white, categoria),
    )
    h(5pt)
  }
  v(0.55cm)
  heading(level: 1, meta.title)
  v(0.45cm)
  text(size: 10pt, fill: gris, [#meta.authors.join(", ", last: " y ") · #meta.date_display])
  v(0.5cm)
  line(length: 100%, stroke: 0.6pt + linea)
  v(0.7cm, weak: true)
  body
}

// Fecha "AAAA-MM-DD" como datetime. El PDF lleva siempre la fecha de
// publicación y no la de compilación, así que se regenera sin cambios.
#let fecha-typst(texto) = {
  let partes = texto.split("-").map(int)
  datetime(year: partes.at(0), month: partes.at(1), day: partes.at(2))
}

#let url-licencia = "https://creativecommons.org/licenses/by-nc/4.0/deed.es"
#let url-politica = "https://elquantificador.org/politica-de-uso-de-contenido/"
#let url-revista = "https://elquantificador.org/revista/"

// Caja de las notas finales (colofón)
#let caja-colofon(body) = block(
  width: 100%,
  breakable: false,
  inset: (x: 12pt, y: 11pt),
  fill: rgb("#f7fafb"),
  stroke: (left: 2.5pt + azul),
  {
    set text(size: 8.5pt, fill: gris, hyphenate: false)
    set par(justify: false, leading: 0.6em, spacing: 0.75em)
    body
  },
)

// Nota final de un PDF de artículo: origen, licencia, cómo citar e identificador.
// `meta` es el meta.yaml del artículo.
#let colofon-articulo(meta, editorial) = {
  // Los gráficos que todavía flotan van antes de la nota final, que cierra el artículo.
  place.flush()
  let anio = meta.date.slice(0, 4)
  v(1.4cm, weak: true)
  caja-colofon[
    #text(size: 9.5pt, weight: 700, fill: titulos)[Sobre este documento]

    Publicado el #meta.date_display en El Quantificador (#editorial). Versión original: #link(meta.url).

    © #anio Laboratorio LIDE. Se distribuye bajo la licencia #link(url-licencia)[CC BY-NC 4.0]: puedes compartirlo y adaptarlo citando la fuente y sin fines comerciales. Más detalles en la #link(url-politica)[política de uso de contenido].

    Cómo citar: #meta.authors.join(", ", last: " y ") (#anio). #meta.title. Artículo. #emph[El Quantificador]. #link(meta.url).

    Identificador del documento: #text(weight: 700)[#meta.doc_id]. Si recibiste este PDF de otra fuente, la versión publicada está en #link(url-revista).
  ]
}

// Nota final de una edición: sus artículos con la dirección de cada uno, la
// licencia y el identificador de la edición. `metas` son los meta.yaml.
#let colofon-edicion(edicion, issn, editorial, metas, identificador) = {
  pagebreak(weak: true)
  caja-colofon[
    #text(size: 9.5pt, weight: 700, fill: titulos)[Sobre esta edición]

    El Quantificador, edición #edicion. #editorial. ISSN #issn.

    Artículos de esta edición y su versión original:

    #for m in metas [
      #m.title (#m.authors.join(", ", last: " y ")). #link(m.url).

    ]
    © #metas.map(m => m.date.slice(0, 4)).dedup().join("-") Laboratorio LIDE. Se distribuye bajo la licencia #link(url-licencia)[CC BY-NC 4.0]: puedes compartirla y adaptarla citando la fuente y sin fines comerciales. Más detalles en la #link(url-politica)[política de uso de contenido].

    Identificador de la edición: #text(weight: 700)[#identificador]. Si recibiste este PDF de otra fuente, la versión publicada está en #link(url-revista).
  ]
}

// Reglas de toda la edición
// `portada: false` es para el PDF de un solo artículo, que no tiene portada y
// muestra el encabezado y el pie desde la primera página.
// `titulo`, `autores`, `fecha` (AAAA-MM-DD), `palabras` y `descripcion` son los
// metadatos del PDF. `identificador` y `anio` van en el pie de cada página.
#let revista(
  edicion: "",
  issn: "",
  editorial: "",
  portada: true,
  titulo: none,
  autores: (),
  fecha: none,
  palabras: (),
  descripcion: none,
  identificador: "",
  anio: "",
  body,
) = {
  set document(
    title: if titulo != none { titulo } else { "El Quantificador, edición " + edicion },
    author: if autores.len() > 0 { autores } else { editorial },
    keywords: palabras,
    description: descripcion,
    date: if fecha != none { fecha-typst(fecha) } else { auto },
  )
  // Costos altos para evitar viudas y huérfanas: una línea suelta al inicio o al
  // final de página.
  set text(
    font: "Open Sans",
    size: 10.5pt,
    lang: "es",
    region: "ec",
    fill: texto,
    hyphenate: true,
    costs: (widow: 1000%, orphan: 1000%, runt: 150%),
  )
  set par(justify: true, leading: 0.8em, spacing: 1.2em)
  set page(
    paper: "a4",
    margin: (top: 3.2cm, bottom: 3cm, x: 2.8cm),
    header-ascent: 40%,
    footer-descent: 40%,
    // Marca de agua tenue con la dirección del sitio, en todas las páginas
    // menos la portada.
    background: context {
      if not portada or counter(page).get().first() > 1 {
        place(
          center + horizon,
          rotate(
            -32deg,
            text(size: 46pt, weight: 700, tracking: 1pt, fill: azul.transparentize(93%))[elquantificador.org],
          ),
        )
      }
    },
    header: context {
      if not portada or counter(page).get().first() > 1 {
        set text(size: 8.5pt, fill: gris)
        grid(
          columns: (1fr, auto),
          [El Quantificador · Edición #edicion],
          [ISSN #issn],
        )
        v(-0.5em)
        line(length: 100%, stroke: 0.5pt + linea)
      }
    },
    footer: context {
      let actual = counter(page).get().first()
      if not portada or actual > 1 {
        set text(size: 8.5pt, fill: gris)
        let entradas = query(<articulo>).filter(e => e.location().page() <= actual)
        let corto = if entradas.len() > 0 { entradas.last().value.corto } else { "" }
        line(length: 100%, stroke: 0.5pt + linea)
        v(-0.2em)
        grid(
          columns: (1fr, auto),
          column-gutter: 1em,
          corto,
          [#actual / #counter(page).final().first()],
        )
        v(0.35em)
        text(size: 7pt)[© #anio Laboratorio LIDE · CC BY-NC 4.0 · elquantificador.org · #identificador]
      }
    },
  )

  show heading.where(level: 1): it => block(
    width: 100%,
    above: 0pt,
    below: 0pt,
    {
      set par(justify: false, leading: 0.5em)
      text(size: 25pt, weight: 700, fill: titulos, hyphenate: false, it.body)
    },
  )
  show heading.where(level: 2): it => block(
    above: 2em,
    below: 1em,
    sticky: true,
    {
      set par(justify: false)
      text(size: 14.5pt, weight: 700, fill: titulos, hyphenate: false, it.body)
    },
  )
  show heading.where(level: 3): it => block(
    above: 1.6em,
    below: 0.8em,
    sticky: true,
    {
      set par(justify: false)
      text(size: 12pt, weight: 700, fill: titulos, hyphenate: false, it.body)
    },
  )
  show heading.where(level: 4): it => block(above: 1.4em, below: 0.7em, sticky: true, {
    text(size: 10.5pt, weight: 700, fill: titulos, it.body)
  })

  show link: set text(fill: azul)
  show footnote: set text(fill: azul)
  set footnote.entry(
    separator: line(length: 25%, stroke: 0.5pt + linea),
    clearance: 1.2em,
    gap: 0.6em,
  )
  show footnote.entry: set text(size: 8.5pt)
  show footnote.entry: set par(justify: false)

  show figure.caption: it => align(left, text(size: 8.5pt, fill: gris, weight: 600, it))

  show quote.where(block: true): it => block(
    above: 1.2em,
    below: 1.2em,
    inset: (left: 12pt),
    stroke: (left: 2pt + azul),
    text(size: 10pt, it.body),
  )

  // Una tabla larga puede continuar en la página siguiente
  show figure.where(kind: table): set block(breakable: true)
  set table(
    stroke: (_, y) => if y == 0 {
      (top: 0.8pt + titulos, bottom: 0.5pt + titulos)
    } else {
      (bottom: 0.4pt + linea)
    },
    inset: (x: 6pt, y: 5pt),
  )
  show table: set text(size: 9pt)
  show table: set par(justify: false)

  body
}
