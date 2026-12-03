// template.typ

// Helper esportabile anche nei file dentro section/
#let takeaway(title: "Key Finding", body) = block(
  width: 100%,
  inset: (x: 11pt, y: 9pt),
  radius: 2pt,
  fill: luma(246),
  stroke: (left: 2pt + luma(50)),
  breakable: false,
)[
  *#title.* #body
]

// Funzione principale di stile (usata con #show: report.with(...))
#let report(
  title: "",
  subtitle: "",
  authors: (),
  date: "",
  abstract: none,
  body,
) = {
  set page(
    paper: "a4",
    margin: (x: 2cm, y: 2cm),
    numbering: "1",
    number-align: center,
    header: context {
      if counter(page).get().first() > 1 [
        #set text(size: 8.5pt, fill: luma(110))
        _#title _
        #h(1fr)
        _#subtitle _
        #v(-6pt)
        #line(length: 100%, stroke: 0.4pt + luma(180))
      ]
    },
  )

  set text(
    font: ("New Computer Modern", "Latin Modern Roman"),
    size: 10pt,
    lang: "en",
  )
  show math.equation: set text(font: "New Computer Modern Math")
  show raw: set text(font: ("New Computer Modern Mono", "DejaVu Sans Mono"), size: 8.8pt)

  set par(justify: true, leading: 0.65em)
  set heading(numbering: "1.1")
  set math.equation(numbering: "(1)")

  show heading.where(level: 1): set text(size: 13pt, weight: "bold")
  show heading.where(level: 1): set block(above: 1.8em, below: 1.0em)

  show heading.where(level: 2): set text(size: 11.2pt, weight: "bold")
  show heading.where(level: 2): set block(above: 1.4em, below: 0.85em)

  show heading.where(level: 3): set text(size: 10.5pt, weight: "bold", style: "italic")
  show heading.where(level: 3): set block(above: 1.1em, below: 0.7em)

  show figure.caption: it => {
    set text(size: 9pt)
    pad(x: 0.8cm, it)
  }
  show figure.where(kind: table): set figure.caption(position: top)
  show link: set text(fill: rgb("#1a4b8c"))

  // Frontespizio
  align(center)[
    #text(size: 17pt, weight: "bold", title)
    #v(4pt)
    #text(size: 11pt, fill: luma(80), subtitle)
    #v(12pt)
    #grid(
      columns: authors.len(),
      column-gutter: 2.5cm,
      ..authors.map(a => [
        *#a.name* \
        #text(size: 9pt, fill: luma(90), a.affiliation)
      ])
    )
    #v(8pt)
    #text(size: 9.5pt, fill: luma(90), date)
  ]

  v(10pt)

  /*
  if abstract != none {
    pad(x: 1.2cm)[
      #set text(size: 9.5pt)
      #align(center)[*Abstract*]
      #v(2pt)
      #abstract
    ]
    v(8pt)
  }*/

  line(length: 100%, stroke: 0.9pt + luma(180))
  v(6pt)

  // Inserisce tutto il contenuto di main.typ (inclusi i file #include)
  body
}
