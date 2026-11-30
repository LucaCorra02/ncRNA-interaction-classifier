
// section/02_methods.typ
// Draft of the Methods section. Numbers come from results/runs.csv and notebooks 01-10.
// TODO markers: figures to export from the notebooks.

#let stage(title, body) = block(
  width: 100%,
  inset: 6pt,
  radius: 3pt,
  stroke: 0.6pt + luma(120),
)[
  #text(size: 8.5pt, weight: "bold", title) \
  #text(size: 8pt, body)
]

= Methods <sec:methods>

This section describes the pipeline used to try to solve the interaction prediction problem. The pipeline involves five primary stages:
1. _Data and preprocessing_: starting from assigned datasets, we perform a data exploration to get some insights. After that we split the data into training, validation and test sets, and we perform a negative sampling to create a balanced dataset (also an unbalanced version has been created). Finally, we augment the training set with other views of the data. Also a graph analysis is performed to understand the structure of the data.

2. _Embeddings extraction_: we use frozen embeddings from `RNA-FM` @chen2022interpretable and `biRNA-BERT` @tahmid2025birnabert to represent each RNA sequence as a fixed-length vector.

3. _Pair features_: The embeddings are pooled with mean and max pooling strategy, and the resulting vectors are concatenated to form a single vector for each RNA pair. Furthermore, a $2D$ view of the embeddings is created with `UMAP` and `t-SNE` to visualize the distribution of the data.

4. _Training_: we train four different architectures on the training set, using early stopping and three different seeds for each configuration. The hyperparameters of the models are tuned using a grid search ($2^5$ config) approach. The best model is selected based on the validation set performance.

5. _Evaluation_: the best model is evaluated on the test set, and the results are reported in terms of AUROC, AUPRC, accuracy, precision, recall and F1-score. The performance of the models is compared with a baseline model.

The entire pipeline can be executed using `Google Colab` #footnote[https://colab.research.google.com/]. All the experiments results have been obtained using a Nividia T4 GPU provided by Colab. Note that no usage limits have been exceeded during the experiments.

== Data and preprocessing <sec:data>

This section describes the dataset used in the project, the data exploration performed to get some insights, the data splitting and negative sampling strategies, and the data augmentation techniques used to increase the size of the training set.

=== Datasets

The dataset used in the project, contains lncRNA-snoRNA pairs derived from `RNAInter v4` @kang2022rnainter. The original dataset only contains positive pairs (known interactions).

The dataset contains $781$ unique sequences: $482$ lncRNAs (mean length $652 "nt"$) and $299$ snoRNAs (mean length $114 "nt"$), mostly from mouse ($1309$ of the $1516$ positive pairs) and human ($207$). All sequences are at most $1022 "nt"$ long, the input limit of RNA-FM. The distribution of sequence lengths is shown in @fig:seq-lengths

#align(center)[
  #figure(
    image("/report/img/data-distribution.png", width: 60%),
    caption: [
      Distribution of sequence lengths in the dataset
    ],
  )<fig:seq-lengths>
]

=== Graph analysis

By using the `networkx`#footnote[https://networkx.org/en/] library, we analyzed the positive pairs as a graph with one node per RNA and one edge per positive pair. The obtained graph is *bipartite* (edges are only between different types of node), with $781$ nodes and $1516$ edges. The analysis have identified $19$ connected components, with the largest containing $79\%$ of the nodes, so the graph is not fully connected.

Figure @fig:node-degree shows the degree distribution of the graph. The mean degree is $3.88$, and the degree distribution has a long tail: the ten largest hubs (1.3% of the nodes, e.g. _Dancr_ with 69 partners) touch 30% of the edges, and the hubs found by degree, PageRank and betweenness largely coincide (80--90% of the top 10). Part of this structure comes from the construction of the dataset: one gene-level interaction is expanded to the pairs of its transcripts, and collapsing transcripts by gene reduces the graph to 509 nodes and 939 edges. The graph motivates the degree predictor of @eq:degree and the analysis of the 1:10 dataset ().


Because hubs strongly influence negative sampling and model training, we ran two checks to assess whether they reflect true biological hubs or dataset-construction artifacts ():

1. *Transcript-to-gene collapse.* In RNAInter, one gene-level interaction is expanded into multiple transcript-level pairs. Collapsing transcripts that share the same gene `symbol` into a single node (97 genes have more than one transcript) reduces the graph from *781 to 509 nodes* ($-34.8\%$) and from *1,516 to 939 edges* ($-38.1\%$). Interestingly, the top `lncRNA` hubs keep almost the same degree (e.g., _Dancr_ drops only from 69 to 63, and _2410006H16Rik_ stays at 57), while `snoRNA` hubs lose a large fraction of their connections (_Snora44_ drops from 43 to 24, _Snora81_ from 37 to 27, and _Snora74a_ from 28 to 21). This shows that many partners of `snoRNA` hubs are multiple isoforms of the same `lncRNA` genes—and in fact two distinct isoforms of _Dancr_ alone occupy the top two positions in the transcript graph.
2. *Exclusive (degree-1) partners.* For each hub, we measured the percentage of its neighbors that have degree 1 (leaf nodes connected only to that hub). While `lncRNA` hubs have few exclusive partners (*1.5%–17.9%*), `snoRNA` hubs show *39.3%–62.2%* exclusive partners. This creates clear star-like clusters in the Cytoscape layout (), a pattern typical of single-RNA targeted experiments further amplified by `lncRNA` isoforms.



#block(breakable: false)[
  #show figure.caption: it => {
    set text(size: 10.5pt)
    it
  }

  #grid(
    columns: (1.6fr, 1.6fr),
    column-gutter: 6pt,
    align: center ,

    [
      #figure(
        {
          set text(size: 7.5pt)
          table(
            columns: 8,
            align: (left, left, left, right, right, right, right, right),
            stroke: none,
            inset: (x: 2.5pt, y: 4pt),
            table.hline(stroke: 0.8pt),
            table.header(
              [*Seq ID*], [*Symbol*], [*Cat.*], [*Deg*], [*G.Deg*], [*Priv%*], [*PR*], [*Betw*],
            ),
            table.hline(stroke: 0.4pt),
            [Sa7ebb…], [_Dancr_], [lnc], [69], [63], [4.3], [0.016], [0.050],
            [Sa2267…], [_Dancr_], [lnc], [67], [63], [1.5], [0.015], [0.046],
            [`Sbdaeb…`], [_AY036118_], [lnc], [58], [57], [17.2], [0.016], [0.099],
            [`S8c3cd…`], [_2410006H16Rik_], [lnc], [57], [57], [8.8], [0.014], [0.140],
            [`S24d90…`], [_Snhg3_], [lnc], [49], [47], [8.2], [0.012], [0.078],
            [`S1e4e7…`], [_Snora44_], [sno], [43], [24], [46.5], [0.014], [0.068],
            [`S52448…`], [_Snora81_], [sno], [37], [27], [62.2], [0.015], [0.054],
            [`Sec49e…`], [_D830013O20Rik_], [lnc], [28], [27], [3.6], [0.007], [0.019],
            [`S44fc1…`], [_Snhg7_], [lnc], [28], [27], [17.9], [0.007], [0.024],
            [`S2bb8d…`], [_Snora74a_], [sno], [28], [21], [39.3], [0.009], [0.038],
            table.hline(stroke: 0.8pt),
          )
        },
        caption: [Top 10 hubs by degree, gene-level degree, private partners (%), PageRank (PR), and betweenness (Betw).],
      ) <tab:top-hubs>
    ],
    [
      #figure(
        image("/report/img/node-degree.png", width: 100%),
        caption: [Distribution of sequence lengths in the dataset.],
      ) <fig:node-degree>
    ],
  )
]









The graph is bipartite (every edge joins a lncRNA and a snoRNA), with 781 nodes, 1516 edges, mean degree 3.88 and 19 connected components; the largest contains 79% of the nodes. The degree distribution has a long tail: the ten largest hubs (1.3% of the nodes, e.g. _Dancr_ with 69 partners) touch 30% of the edges, and the hubs found by degree, PageRank and betweenness largely coincide (80--90% of the top 10). Part of this structure comes from the construction of the dataset: one gene-level interaction is expanded to the pairs of its transcripts, and collapsing transcripts by gene reduces the graph to 509 nodes and 939 edges. The graph motivates the degree predictor of @eq:degree and the analysis of the 1:10 dataset ().


We analysed the positive pairs as a graph with one node per RNA and one edge per positive pair (networkx). The graph is bipartite (every edge joins a lncRNA and a snoRNA), with 781 nodes, 1516 edges, mean degree 3.88 and 19 connected components; the largest contains 79% of the nodes. The degree distribution has a long tail: the ten largest hubs (1.3% of the nodes, e.g. _Dancr_ with 69 partners) touch 30% of the edges, and the hubs found by degree, PageRank and betweenness largely coincide (80--90% of the top 10). Part of this structure comes from the construction of the dataset: one gene-level interaction is expanded to the pairs of its transcripts, and collapsing transcripts by gene reduces the graph to 509 nodes and 939 edges. The graph motivates the degree predictor of @eq:degree and the analysis of the 1:10 dataset ().


=== Data splitting


Positive pairs are experimentally supported interactions; for each positive the dataset provides one negative (balanced dataset, 1:1) or ten (imbalanced dataset, 1:10). The split (70/10/20) is made by RNAInter interaction: all the transcript pairs of one interaction belong to the same split, while the same RNA can appear in different splits. @tab:splits reports the number of pairs.

#figure(
  table(
    columns: 4,
    align: (left, center, center, center),
    stroke: none,
    table.hline(),
    table.header([*Dataset*], [*Train*], [*Validation*], [*Test*]),
    table.hline(stroke: 0.5pt),
    [1:1], [1090 / 1090], [152 / 152], [274 / 274],
    [1:10], [1090 / 10 896], [152 / 1372], [274 / 2464],
    table.hline(),
  ),
  caption: [Number of pairs per split (positives / negatives). The positives and the 1:1 negatives are the same in both datasets.],
) <tab:splits>

The pairs involve 781 unique sequences: 482 lncRNAs (119--1022 nt) and 299 snoRNAs (35--271 nt), mostly from mouse (1309 of the 1516 positive pairs) and human (207). All sequences are at most 1022 nt long, the input limit of RNA-FM. Since RNAs are shared across splits, 61% of the test pairs have both RNAs seen in training, 34% one, and 4% (22 pairs) none: the test set measures the prediction of new interactions mostly between known RNAs.

=== Negative sampling

Known interaction databases contain only positives, so negatives are constructed. For each positive $(x, y)$ the dataset keeps $x$ and replaces $y$ with $y'$ of the same category and species, drawn from the same split among the RNAs of the positive pairs, so that RNAs with many partners are drawn more often. The pair $(x, y')$ must not be a known interaction, $y'$ must not be an isoform of the gene of $x$, and no pair is repeated.

The aim of this *degree matching* is that every RNA appears about as often among the negatives as among the positives. Otherwise a model could learn which RNAs are frequent instead of which pairs interact. We measure this shortcut with a *degree predictor*, which ignores the sequences and scores a pair with the sum of the training degrees of its RNAs:

$ s(x, y) = d(x) + d(y) $ <eq:degree>

where $d(dot)$ is the number of positive partners in the training set.

=== Interaction graph


// TODO: Figure with the degree distribution (notebook 02), if space allows.

=== Data augmentation

Each training pair is presented in four *views*: original $(x, y)$, swapped $(y, x)$, reversed $(x^(-1), y^(-1))$ and swapped-reversed $(y^(-1), x^(-1))$, where $x^(-1)$ is the sequence read from 3′ to 5′. Swapping teaches the symmetry of the interaction to models that are not symmetric by construction. Reversing both sequences keeps their relative alignment and local motifs while producing a different embedding, since the reversed sequence is embedded separately. The training set grows from 2180 to 8720 rows.

Validation, early stopping and model selection use the original view only. On the test set we report the original view and the mean score over the four views (test-time augmentation); the mean is always taken over all four views, whatever views were used in training.

