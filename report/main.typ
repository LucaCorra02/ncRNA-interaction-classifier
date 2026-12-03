// main.typ
#import "template.typ": report

#show: report.with(
  title: "Interaction Prediction: lncRNA–snoRNA",
  subtitle: "Bioinformatics Practice Report — Group C",
  authors: (
    (name: "Luca Corradini", affiliation: "Università degli Studi di Milano"),
    (name: "Andrea Galliano", affiliation: "Università degli Studi di Milano"),
  ),
  date: "December 7, 2026",
  abstract: [
    We investigate deep learning approaches for predicting lncRNA–snoRNA interactions from RNAInter v4 using frozen embeddings from RNA-FM and biRNA-BERT...
  ],
)

#include "section/01_introduction.typ"
#include "section/02_Metods.typ"
#include "section/03_Results.typ"


#block[
  #set text(size: 9.0pt)
  #set par(leading: 0.45em, spacing: 0.95em)
  #bibliography("refs.bib", style: "ieee")
]
