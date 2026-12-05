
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

5. _Evaluation_: the chosen configuration of each model is evaluated on the test set with AUROC and AUPRC, and with accuracy, balanced accuracy, precision, recall, F1 and MCC at a threshold chosen on validation. Models are compared with a random baseline, a degree-only predictor and a logistic regression.

The entire pipeline can be executed using `Google Colab` #footnote[https://colab.research.google.com/]. All the experiments results have been obtained using a `NVIDIA` T4 GPU provided by Colab. Note that no usage limits have been exceeded during the experiments. Furthermore, for data exploration and graph analysis, the CPU version of the notebooks has been used.

== Data and preprocessing <sec:data>

This section describes the dataset used in the project, the data exploration performed to get some insights, the data splitting and negative sampling strategies, and the data augmentation techniques used to increase the size of the training set.

=== Datasets

The dataset used in the project, contains lncRNA-snoRNA pairs derived from `RNAInter v4` @kang2022rnainter. The original dataset only contains positive pairs (known interactions).

The number of final unique sequences is $781$: $482$ lncRNAs (mean length $652 "nt"$) and $299$ snoRNAs (mean length $114 "nt"$), mostly from mouse ($1309$ of the $1516$ positive pairs) and human ($207$). All sequences are at most $1022 "nt"$ long, the input limit of RNA-FM. The distribution of sequence lengths is shown in @fig:seq-lengths.

#align(center)[
  #figure(
    image("../img/data-distribution.png", width: 60%),
    caption: [
      Distribution of sequence lengths in the dataset
    ],
  )<fig:seq-lengths>
]

=== Data splitting

The dataset is split into _training_, _validation_ and _test_ sets with a $70\-10\-20$ ratio. @tab:splits reports the number of pairs in each split for both the balanced and imbalanced datasets. The split is performed based on RNAInter interactions (like splitting on the edges). This ensures that each individual interaction appears only once across the sets. However, a single molecule may be involved in multiple interactions, especially if it acts as a hub. Since the split is not based on molecules (nodes), it is possible for the entities involved in a given interaction to have already been encountered by the model. Infact, if we consider the $548$ pairs in the test set, $61%$ of them have both RNAs seen in training, $34%$ one, and $4%$ ($22$ pairs) none. The test set measures the prediction of new interactions mostly between known RNAs.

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
  caption: [Number of pairs per split (positives / negatives).\ The positives and the 1:1 negatives are the same in both datasets.],
) <tab:splits>

=== Graph analysis

By using the `networkx`#footnote[https://networkx.org/en/] library, we analyzed the positive pairs as a graph with one node per RNA and one edge per positive pair. The obtained graph is *bipartite* (edges are only between different types of node), with $781$ nodes and $1516$ edges. The analysis have identified $19$ connected components, with the largest containing $79\%$ of the nodes, so the graph is not fully connected. @fig:node-degree shows the degree distribution of the graph. The mean degree is $3.88$, and the degree distribution has a long tail: there are a few nodes with very high degree (hubs), while most nodes have low degree. @tab:top-hubs summarizes the top $10$ hubs by _degree_, _gene-level degree_, _private partners_, _PageRank (PR)_, and _betweenness (BT)_. The *hubs* ($1.3%$ of the nodes) are very important for the prediction task, since they are more likely to be involved in interactions (touches $30%$ of edges), e.g _Dancr_ is involved in $69$ interactions.

#figure(
  pad(x: -0.8cm, image("../img/lncRNA-snoRNA_cytoscape_network.pdf", width: 98%)),
  caption: [
    Visiualization of the graph with Cytoscape (Organic Layout). Size of the nodes is proportional to their degree, and the color indicates the RNA type (red: lncRNA, blue: snoRNA)
  ],
)<fig:graph-plot>

To better understand the influence of hubs, we first applied two measures of centrality (other than degree): _PageRank_ and _betweenness_. The hubs found by these measures largely coincide with the degree hubs ($80\-90%$ of the top $10$). This shows that the hubs are not only highly connected, but they also act as bridges between different parts of the graph. Furthermore, to check whether the hubs reflect biology or artifacts of dataset construction, we performed two checks: *gene collapse* and *exclusive partners*:
1. *Gene collapse*: In RNAInter, one gene-level interaction is expanded into multiple transcript level pairs. Collapsing transcripts that share the same gene (`symbol`) into a single node, reduces the graph from $781$ to $509$ nodes ($-34.8\%$) and from $1516$ to $939$ edges ($-38.1\%$). Interestingly, the top `lncRNA` hubs keep almost the same degree, while `snoRNA` hubs lose a large fraction of their connections (_Snora44_ drops from $43$ to $24$). This shows that many partners of `snoRNA` hubs are multiple isoforms of the same `lncRNA` genes.

2. *Exclusive partners*: For each hub, we measured the percentage of its neighbors that have degree $1$ (leaf nodes connected only to that hub). While `lncRNA` hubs have few exclusive partners ($1.5\%-17.9\%$), `snoRNA` hubs show $39.3\%\-62.2\%$ exclusive partners. This creates clear star-like clusters in the `Cytoscape`#footnote[https://cytoscape.org/] plot (@fig:graph-plot), a pattern typical of single RNA targeted experiments (further amplified by `lncRNA` isoforms).

#block(breakable: false)[
  #show figure.caption: it => {
    set text(size: 10.5pt)
    it
  }

  #grid(
    columns: (1.6fr, 1.6fr),
    column-gutter: 6pt,
    align: center,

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
            table.header([*Seq ID*], [*Symbol*], [*Cat.*], [*Deg*], [*G.Deg*], [*Priv%*], [*PR*], [*BT*]),
            table.hline(stroke: 0.4pt),
            [Sa7ebb…], [_Dancr_], [lnc], [69], [63], [4.3], [0.016], [0.050],
            [Sa2267…], [_Dancr_], [lnc], [67], [63], [1.5], [0.015], [0.046],
            [Sbdaeb…], [_AY0361..._], [lnc], [58], [57], [17.2], [0.016], [0.099],
            [S8c3cd…], [_241000..._], [lnc], [57], [57], [8.8], [0.014], [0.140],
            [S24d90…], [_Snhg3_], [lnc], [49], [47], [8.2], [0.012], [0.078],
            [S1e4e7…], [_Snora44_], [sno], [43], [24], [46.5], [0.014], [0.068],
            [S52448…], [_Snora81_], [sno], [37], [27], [62.2], [0.015], [0.054],
            [Sec49e…], [_D83001..._], [lnc], [28], [27], [3.6], [0.007], [0.019],
            [S44fc1…], [_Snhg7_], [lnc], [28], [27], [17.9], [0.007], [0.024],
            [S2bb8d…], [_Snora74a_], [sno], [28], [21], [39.3], [0.009], [0.038],
            table.hline(stroke: 0.8pt),
          )
        },
        caption: [Top 10 hubs by degree, gene-level deg, private partners, PageRank (PR), and betweenness (BT).],
      ) <tab:top-hubs>
    ],
    [
      #figure(
        image("../img/node-degree.png", width: 100%),
        caption: [Degree distribution of the interaction graph.],
      ) <fig:node-degree>
    ],
  )
]

=== Negative sampling <sec:negative-sampling>

The `RNAInter v4` dataset contains only positive pairs, so we need to create negative pairs to train a model. We create two datasets: a balanced one with one negative per positive ($1:1$), and an imbalanced one with ten negatives per positive ($1:10$). For each positive pair $(r_i, r_j)$ the *negative pairs are created* by keeping $r_i$ and replacing $r_j$ with a RNA molecule $r^'$ such that: $(r_i, r^')$ is not a known interaction, $r'$ is of the same category and species of $r_j$, $r'$ is not an isoform of the gene of $r_i$; no pair appears twice. The negative pairs are drawn from the same split among the RNAs of the positive pairs, so that RNAs with many partners are drawn more often.

The aim of this construction is to have a *degree matching* between positives and negatives. In this way a model cannot learn to predict interactions based on the degree of the RNAs, but must learn to recognize the features of interacting pairs. To measure this shortcut, we define a *degree predictor*, which ignores the sequences and scores a pair with the sum of the training degrees of its two RNAs ($d(r)$):
$ s(r_i, r_j) = d(r_i) + d(r_j) $
This model act as a comparison baseline for the $1:10$ dataset, where the degree can be exploited to create a shorcut to predict interactions.

=== Data augmentation

Each training pair $(r_i,r_j)$ is presented in four *views*:
$
  (r_i, r_j), (r_j, r_i), (r_i^(-1), r_j^(-1)), (r_j^(-1), r_i^(-1))
$
where $r^(-1)$ is the sequence read from $3'$ to $5'$ (sequence read in reverse). This agumentation aim to increase the size of the training set and to encourage the model to be invariant to the order of the sequences and to the direction of the sequences. Reversing both sequences keeps their relative alignment and local motifs while producing a different embedding (thanks to positional encoding). The training set grows from $2180$ to $8720$ rows.

Note that Validation, early stopping and model selection use the original view only. On the test set we report the original view and the mean score over the four views (regardless of the number of views used in training).

== Embeddings extraction <sec:embeddings>

Each RNA sequence is represented as a fixed-length vector using frozen embeddings from two pre-trained models. The first model used is `RNA-FM` @chen2022interpretable, a transformer-based encoder comprising $12$ bidirectional attention layers. It was trained on over $23$ million ncRNA sequences via self-supervised masked-token prediction, yielding embeddings of dimension $H = 640$. Each nucleotide is tokenized individually, producing a hidden representation matrix $X in R^(L * H)$ for sequence length $L$. The second model is `biRNA-BERT` @tahmid2025birnabert, a `BERT` encoder with H = 768, trained with both nucleotide and BPE tokens; we use one token per nucleotide. In the project it was used as a second backbone to test whether the results depend on the language model. If the limit were `RNA-FM`, a different model should improve the classifiers.

In both cases, the embeddings are extracted from the last layer of the models, and the resulting vectors are pooled with mean and max *pooling strategy*. The resulting vectors are concatenated to form a single vector ($4*H$ dim) for each RNA pair:
$
  v(a,b) = ["mean"(a), "max"(a), "mean"(b), "max"(b)]
$
Mean pooling summarises the overall composition of the sequence, while max pooling keeps the strongest local signals, such as a motif present anywhere in the sequence. Both discard *where* a signal is, the classifier cannot see which regions of the two RNAs could pair.

By computing the cosine similarity between two random sequences, we find out that the pooled embeddings are strongly *anisotropic*. The mean cosine similarity is $0.962, sigma=±0.026$ for `RNA-FM` and $0.987, sigma =±0.006$ for `biRNA-BERT`. This means that all vectors point in almost the same direction, and the differences between RNAs lie in small deviations from a common component. As in the course pipeline, the features are standardised (per dimension) with a scaler fitted on the training rows only, including the four views, and then applied to validation and test. Standardisation removes the common component and puts all dimensions on the same scale.

=== Embeddings visualization
Projecting frozen embeddings into a 2D space using *PCA* (linear), *UMAP* and *t-SNE* (non-linear) serves as a diagnostic check before training: it makes it possible to assess whether the categories (*_lncRNA_* and *_snoRNA_*) naturally separate and whether any substructures or *artifacts* emerge. Furthermore, the parallel use of *RNA-FM* (single-nucletide tokenization @chen2022interpretable) and *biRNA-BERT* (single-nucleotide tokenization + BPE to capture local motifs @tahmid2025birnabert), makes it possible to evaluate the impact of different architectures, distinguishing the intrinsic properties of the data from those specific to each model.
In @fig:confronto we can see the *PCA*, *UMAP* and *t-SNE* plots of the raw embeddings generated by *_RNA-FM_*:

#figure(
  grid(
    columns: (1fr, 1fr, 1fr),
    column-gutter: 8pt,
    align: center + horizon,
    image("../img/PCA-RNA-FM.png", width: 100%),
    image("../img/UMAP-RNA-FM.png", width: 100%),
    image("../img/tSNE-RNA-FM.png", width: 100%),
  ),
  caption: [Comparison between 2D plots.]
) <fig:confronto>

All three projections show a clear separation between the two categories, with minimal overlap and internal subclusters that are consistent across *UMAP* and *t-SNE*. This result is in line with the findings of Tahmid et al. @tahmid2025birnabert, although the separation is even more pronounced in the present case due to the presence of only two classes and sequences of $<= 1.022$ _nt_ (number of nucleotides per sequence).

The first check performed to rule out an artifact introduced by 2D dimensionality reduction was to examine the histogram of cosine distances in the latent space, which confirms the presence of a structural separation.

#align(center)[
  #figure(
    image("../img/hist-RNA-FM.png", width: 50%),
    caption: [
      Presence of a structural separation: pairs belonging to the same category have an average distance that is almost half that of pairs belonging to opposite categories
    ],
  )
]

Thanks to this plot, we can say that we have confirmed the high anisotropy of the frozen embeddings.

However, this separation alone does not demonstrate that deep biological signals (such as conserved motifs, secondary structures, or functions) have been captured, as it could be driven by superficial properties such as sequence length.
Indeed, coloring the *UMAP* and the *t-SNE* projections according to the number of nucleotides reveals a gradient consistent with the cluster separation, indicating that the macro-level separation is strongly influenced by sequence length and its related effect on pooling, as we can see in @fig:intra-cat-graph.

#figure(
  grid(
    columns: (1fr, 1fr),
    column-gutter: 8pt,
    align: center + horizon,
    image("../img/intra-cat-UMAP.png", width: 100%),
    image("../img/intra-cat-tSNE.png", width: 100%)
  ),
  caption: [
    UMAP and t-SNE projections of RNA-FM pooled embeddings colored by RNA category and sequence length in nucleotides.
  ]
)<fig:intra-cat-graph>

Applying the same analysis to biRNA-BERT yields qualitatively similar results: the two categories are clearly separated both in the 2D projections and in cosine distances, reproducing the same sequence-length dependency (with slight variations in cluster compactness due to the different tokenization).

Moving on to the latent space learned by the two supervised classifiers under investigation (_Base-MLP_ and _Siamese-MLP_), extracted from the final hidden layer for the test pairs, a scenario opposite to that observed with the raw embeddings emerges: interacting (positive) and non-interacting (negative) pairs do not form clearly separated clusters. To rule out the possibility that this overlap, which is also evident in the 2D projections, is an artifact of dimensionality reduction, @fig:confronto2 shows the histograms of cosine distances computed directly in the latent space learned by both models. The intra-class and inter-class distributions almost completely overlap, with nearly identical means. The similar behavior of _Base-MLP_ and _Siamese-MLP_ confirms that the main bottleneck does not lie in the architecture of the final classifier, but rather in the inherent difficulty of distinguishing specific interactions from frozen embeddings once trivial shortcuts have been eliminated through degree matching.

#figure(
  grid(
    columns: (1fr, 1fr),
    column-gutter: 8pt,
    align: center + horizon,
    image("../img/hist-MLP-Base.png", width: 100%),
    image("../img/hist-MLP-Siamese.png", width: 100%),
  ),
  caption: [Histograms of embeddings of second to last layer in _Base-MLP_ and _Siamese-MLP_.]
) <fig:confronto2>

== Used architectures <sec:architectures>

All architectures have the same input and output, in this way they can be compared directly. The input is the embedding of the pair, and the output is a single logit. Each proposed architecture is compared with the baseline MLP, and each tests a hypothesis on why the baseline fails. The architectures are implemented in `PyTorch` #footnote[https://pytorch.org/].

- *MLP (baseline)*: Is a simple feed-forward network. Each layer is a stack of blocks, each composed of: $"Linear" -> "BatchNorm" -> "ReLU" -> "Dropout"$, followed by a linear output layer. The default configuration has $4$ layers of $1024$ units ($5.8$M parameters).

- *Residual MLP*: Has the same underlying layers as the MLP, but with a *skip connection* around every hidden layer after the first. Each layer learns a correction to the identity:
  $ bold(h)_(l+1) = bold(h)_l + F_l (bold(h)_l) $
  Our hypothesis is that the MLP fails because of optimisation issues, and the skip connections help the gradient flow through the network.

- *Siamese MLP*: The main idea behind this architecture is to learn a representation of each RNA independently, and then compare them explicitly (not just concatenating the embeddings). The architecture is composed by a *shared encoder* (same weights) $"Linear" -> "LayerNorm" -> "ReLU" -> "Dropout blocks"$ that maps each RNA to $bold(h)_a$ and $bold(h)_b$. Finally, a head receives the concatenation of three terms and returns a single logit:
  $ z = [h_a + h_b, abs(h_a - h_b), h_a dot.o h_b] $

  where $dot$ is the element-wise product. The model is symmetric by construction, $f(a, b) = f(b, a)$. Sharing the encoder also reduces the parameters.


- *Pair attention*: Our hypothesis is that the MLP fails because it cannot compare the two RNAs in a flexible way. To test this, we try to compute a *self-attention* between the two RNAs. To achieve this, we treat the pair as a sequence of four tokens, where each RNA is represented by two tokens (mean and max pooled embeddings), each projected to $d_"model"$. Also, we add a learned role embedding to each token, to identify the RNA and the pooling strategy. A Transformer encoder layer @vaswani2023attentionneed mixes the tokens with multi-head self-attention:
  $ "Attention"(Q, K, V) = "softmax"((Q K^top) / sqrt(d_k)) V $

  followed by a feed-forward block, residual connections and LayerNorm. With four tokens, the $4 times 4$ attention map of each head includes the attention between the tokens of the two RNAs and the weights change from pair to pair. The four output tokens are concatenated and passed to a two-layer head.\
  The main issue with this architecture is that the attention is computed on the pooled embeddings, so it can learn how to compare $4$ resumed vectors, but it cannot see which regions of the two RNAs could pair. The model has $0.09$M parameters.

== Training and hyperparameter tuning <sec:training>

All the architectures have been trained with the same procedure and configurations. This allows a fair comparison between the models, since the differences in performance depend only on the architecture and its hyperparameters. Each model is trained with the binary cross-entropy on its logit and the `AdamW` optimiser. The learning rate grows linearly for $4$ warm-up epochs and then follows a cosine decay. After every epoch the model is evaluated on the validation set (original view), and training stops when the *validation AUROC* has not improved for $10$ epochs, never before epoch $20$. The weights of the best epoch are then restored, the model will relay on those weights to make predictions in the inference phase.


=== Hyperparameter selection

Every tested hyperparameter configuration is trained with three different seeds $[42, 67, 98]$ to account for the stochasticity of the training procedure. The seeds are used to initialise the weights of the model, and to shuffle the training set before each epoch. The validation and test sets are never shuffled.

To choose the best configuration of hyperparameters, we rely on the *mean validation AUROC* computed on the validation set across the three seeds. To prevent data leakage, the test set is never used for any choice. Furthermore, due to the small size of the validation set ($304$ pairs), the selected configuration may be the one that suits best the noise of the validation set, rather than the one that generalises best to unseen data. For this reason, we also report the mean test metrics over all the configurations of the search, which involves no selection.

/*Note that, with $304$ validation pairs, the AUROC of a random classifier has a standard deviation of $0.033$: differences between configurations smaller than this are not meaningful*/

=== Search strategy <sec:tuning>

Three main strategies have been used to search for the best hyperparameters: a greedy search and a random search on the MLP, and a full grid search for comparing the architectures.

*Greedy search on the MLP*: We decide to use a greedy approach instead of a full grid search to cover all six hyperparameters in a reasonable time ($29$ configurations instead of the $864$ of a full grid). Each _set_ of hyperparameters control the three possible causes of a low test score: too little or too much *capacity* (underfitting or overfitting), not enough *regularisation* (overfitting) and a poor *optimisation* (bad convergence). The other settings (warm-up, patience, maximum epochs) are kept fixed. Each stage varies two hyperparameters that interact while the other are kept fixed. The next stage starts from the best configuration of the previous layer:
+ *Capacity:* `hidden size` ${128, 256, 512, 1024}$ $times$ `depth` ${1, 2, 4}$. The training set is small (default MLP has $5.8$M parameters), so we try smaller networks to avoid overfitting.
+ *Regularisation:* `dropout` ${0, 0.2, 0.4}$ $times$ `weight decay` ${0, 0.01, 0.1}$. They limit overfitting by switching off random units and penalising large weights.
+ *Optimisation:* `learning rate` ${1, 3, 5, 10} dot 10^(-4)$ $times$ `batch size` ${128, 512}$. They set the size and the noise of each update.

As a check, $5$ configurations were also sampled at random from the full space of hyperparameters.

*Common grid for the architectures:* All models (including the MLP) are also evaluated with a complete brute-force grid search on the hyperparameters. The best configuration have been searched on the same hyperparameter families, with two values each ($2^5 = 32$ configurations $times$ $3$ seeds $= 96$ runs). This allows a fair comparison between the architectures. \
`Dropout` ${0, 0.2}$, `learning rate` ${3 dot 10^(-4), 10^(-3)}$ and `weight decay` ${0, 0.01}$ are shared (values around the defaults, excluding those that were consistently worse in the greedy search). The batch size is fixed to $512$, since $128$ gave similar results. Width and depth depend on the architecture (@tab:search). The grid search is performed on the $1:1$ dataset, and the best configuration is then used to train the model on the $1:10$ dataset.

#figure(
  table(
    columns: (auto, auto, auto, auto),
    align: (left, center, center, left),
    stroke: none,
    inset: (x: 6pt, y: 4pt),
    table.hline(stroke: 0.8pt),
    table.header([*Model*], [*Width*], [*Depth*], [*Why these values*]),
    table.hline(stroke: 0.4pt),
    [MLP], [$256, 512$], [$2, 4$], [best sizes of the greedy search],
    [Residual MLP], [$256, 512$], [$2, 4$], [same as MLP; needs $>= 2$ layers for a skip],
    [Siamese MLP], [$128, 256$], [$1, 2$], [encoder sees one RNA, half the input],
    [Pair attention], [$d_"model" = 64, 128$], [$1, 2$], [only $4$ tokens: a small model suffices],
    table.hline(stroke: 0.8pt),
  ),
  caption: [Architecture specific values of the common grid \
    (width: hidden size or $d_"model"$; depth: layers or encoder layers).],
) <tab:search>

== Evaluation <sec:evaluation>

Each model is evaluated on the test set with the same set of metrics, to allow a fair comparison. The evaluation is performed on the original view of the test set, and on the mean score over the four views.

=== Used metrics

*Ranking Metrics*: First, we evaluate the models with metrics that do not depend on a specific decision threshold. The main metrics are:
- *Area Under the Precision-Recall Curve (AUPRC)*: evaluates the trade-off between Precision and Recall. It measures the model’s ability to correctly identify positive interactions (Recall) while minimizing false alarms (Precision).
- *Area Under the Receiver Operating Characteristic Curve (AUROC)*: evaluates the trade-off between True Positive Rate (TPR) and False Positive Rate (FPR). It measures the model’s ability to distinguish between positive and negative interactions across different thresholds.

Each of these metrics is computed for each seed and then averaged to obtain a final score. The random baseline for AUROC is $0.5$, while for AUPRC it is the positive rate of the dataset (e.g., $0.5$ for $1:1$, $0.100$ for $1:10$).

*Threshold metrics*: In addition to ranking metrics, we also evaluate the models using threshold-based metrics. These metrics require selecting a specific decision threshold to classify interactions as positive or negative. The threshold is chosen based on the validation set by maximizing Youden's index @schisterman2008youden and then applied to the test set:
$
  t^* = op("arg max", limits: #true)_t ["TPR"(t) - "FPR"(t)]
$
metrics include:
- *Accuracy*: measures the overall correctness of the model's predictions.
- *Balanced Accuracy*: accounts for class imbalance by averaging the recall obtained on each class.
- *Precision*: measures the proportion of true positive predictions among all positive predictions.
- *Recall*: measures the proportion of true positive predictions among all actual positives (total).
- *F1 Score*: the harmonic mean of Precision and Recall, providing a single metric that balances both concerns.
- *Matthews Correlation Coefficient (MCC)*: a balanced measure that takes into account true and false positives and negatives, suitable for imbalanced datasets.

We also report per-view AUROC, interaction level metrics (averaging transcript pair scores so each interaction counts once), and AUROC grouped by how many RNAs in the pair were seen in training (0, 1, or 2). Models are compared against the random baseline, the degree predictor.

To check whether the difference between two models is real or due to the particular test pairs, we use a paired *bootstrap test*. We resample the test pairs with replacement $2000$ times, compute the AUROC of both models on the same resampled pairs, and take the central $95%$ of the differences as a confidence interval. If the interval have divergent signs, the difference is not significant. We use it to compare each architecture with the MLP, and `RNA-FM` with `biRNA-BERT`.

=== Imbalanced dataset evaluation

On the $1:10$ dataset, AUPRC is more informative than AUROC. AUROC checks whether a random positive is ranked above a random negative, and most of the $2464$ test negatives are easy pairs of RNAs with few partners, ranking them low raises the AUROC even without learning the interaction. AUPRC instead looks at the top of the ranking and measures how many of the predicted interactions are real.

We train the _"best"_ $1:1$ model (pair attention) and the baseline MLP on the $1:10$ split using their $1:1$ hyperparameters without retuning. Each model was trained with and without *balanced batches* (one epoch scans all negatives once, so each positive appears about ten times).

Since at a $1:10$ ratio RNAs hub run out of valid negative partners, the degree matching rules break down. To measure this, we compare the degree predictor against the models on both the full $1:10$ test set and on the $548$-pair subset shared with the $1:1$ test set, where degree matching holds and the degree predictor stays near random.
