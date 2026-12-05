= Results <sec:results>

This section presents the results of our experiments. We first show that the MLP with its grid configuration, is not able to learn from the frozen embeddings, and that hyperparameter tuning does not improve its performance. Then we show that more complex architectures do not improve over the baseline, and that the choice of embedding model does not change the result.

All the collected results are reproducible (fixed seed), and for each tested hyperparameter configuration the corrisponding metrics have been saved on a `CSV` file (available on the repository). Also for the best hyperparameter configuration of each architecture, we saved the predictions score on the test set, so that they can be used to compute any metric of interest.


== Baseline and hyperparameter tuning <sec:res-tuning>

The baseline MLP ($1024 times 4$) reaches a validation AUROC of $0.592$ and a test AUROC of $0.538 plus.minus 0.005$ over three seeds, with a test AUPRC of $0.552$. This is close to a random classifier, a logistic regression on k-mer frequencies reaches a test AUROC of $0.500$.

Our first attempt is to improve the baseline MLP by tuning its hyperparameters (see @sec:tuning). The chosen hyperparameters deviate from the baseline only in the size of the network ($512 times 2$ instead of $1024 times 4$) and in the absence of dropout and weight decay. Greedy search approaches leads to an improvement of the validation AUROC (range: $0.571-0.612$), but the test AUROC of the best configuration drops to $0.520$. Furthermore, across the $29$ configurations, validation and test AUROC are even negatively correlated ($-0.40$), the configurations that are best on validation tend to be worse on test. \
We also try to apply a random search, but it does not improve over the greedy one (validation AUROC $0.606$). Note that the differences between configurations are smaller than the noise of the validation and test AUROC ($plus.minus 0.033$, $plus.minus 0.025$).



#figure(
  image("../img/tested-hyperparam.png", width: 55%),
  caption: [Validation vs test AUROC (mean of three seeds) for every configuration of the greedy search and of the four architecture grids.],
) <fig:val-test>

@fig:val-test extends this view to all the searched configurations, using also the brute-force grid search on the four architectures. The validation AUROC ranges from $0.57$ to $0.66$, while the test AUROC stays in a cloud between $0.50$ and $0.56$ for every model, with no clear trend. The test AUPRC fluctuates between $0.51$ and $0.58$. In conclusion, the *hyperparameter tuning does not improve the performance* for every compared architecture, and the best hyperparameters are the ones that fit the most the validation set, but they do not generalize to the test set.


== Architectures <sec:res-architectures>

@tab:res-architectures compares the four architectures on the common grid of hyperparameters. According to the table, on mean validation AUROC, the Siamese MLP and the Pair attention are the best architectures ($0.645$, $0.658$), they perform sligtly better than the tuneaved MLP ($0.623$) and clearly better than the default MLP ($0.592$). On test set, the picture changes. The best architecture is the Residual MLP ($0.559$), while the MLP ($0.514$) and the Siamese MLP ($0.508$) are below the default MLP ($0.538$), and the Pair attention is at the same level ($0.536$). Especially, the Residual MLP has the highest test AUROC ($0.559$) with the lowest validation score among the tuned architectures, while the Siamese MLP has the second highest validation AUROC and the lowest test AUROC. *No clear pattern* emerges from the choice of hyperparameters, and the test AUROC still close to a random classifier ($0.5$).\
The table also shows the mean AUROC over all the $32$ configurations tested, this metric does not involve any parameters selection, and it is between $0.528$ and $0.539$, the same level as an logistic regression ($0.524$).

#figure(
  {
    set text(size: 8.5pt)
    table(
      columns: 8,
      align: (left, right, center, center, center, center, center, center),
      stroke: none,
      inset: (x: 4pt, y: 3.5pt),
      table.hline(stroke: 0.8pt),
      table.header(
        [*Model*],
        [*Params*],
        [*Val AUROC*],
        [*Test AUROC*],
        [*Test AUPRC*],
        [*MCC*],
        [*AUROC \ $4$ views*],
        [*AUROC \ all*],
      ),
      table.hline(stroke: 0.4pt),
      [MLP (default)], [$5.78$M], [$0.592$], [$0.538 plus.minus 0.005$], [$0.552$], [$0.035$], [$0.543$], [--],
      [MLP], [$2.10$M], [$0.623$], [$0.514 plus.minus 0.012$], [$0.521$], [$0.001$], [$0.540$], [$0.528$],
      [Residual MLP], [$0.86$M], [$0.615$], [$0.559 plus.minus 0.001$], [$0.555$], [$0.072$], [$0.560$], [$0.534$],
      [Siamese MLP], [$0.23$M], [$0.645$], [$0.508 plus.minus 0.002$], [$0.534$], [$0.012$], [$0.534$], [$0.539$],
      [Pair attention], [$0.09$M], [$0.658$], [$0.536 plus.minus 0.043$], [$0.529$], [$0.065$], [$0.548$], [$0.531$],
      table.hline(stroke: 0.4pt),
      [Logistic reg], [--], [$0.535$], [$0.524$], [$0.557$], [--], [--], [--],

      table.hline(stroke: 0.8pt),
    )
  },
  caption: [Architectures on the $1:1$ dataset. Chosen configuration (highest mean validation AUROC): test AUROC $plus.minus$ standard deviation over seeds, MCC at the validation Youden threshold, AUROC with the mean score of the four views. *AUROC all*: mean test AUROC over the $32$ configurations of the grid],
) <tab:res-architectures>

*Threshold metrics* are computed on the test set using the threshold chosen on validation (Youden index). By analyzing the obtained results, we can re-affirm that the models are closer to a random classifier, infact the MCC is close to zero, which indicates that the models are not able to distinguish between positive and negative samples. We decided to rely on the MCC instead of the F1 score, since is misleading in this case: a model that always predicts the positive class reaches $F_1 = 0.67$, more than any model ($0.48$--$0.63$). We also observe that the two rows of the normalised confusion matrices are almost equal, the prediction does not depend on the true class.

A paired bootstrap test is performed to check if the difference of the test AUROC between each architecture and the tuned MLP is significant. Only $2$ of $9$ comparisons are significant at $95%$: Residual MLP seed $42$ ($"diff": +0.056$, CI $[0.008, 0.106]$) and pair attention seed $67$ ($"diff": +0.071$, CI $[0.025, 0.121]$). No model emerges as clearly higher than the baseline.

#figure(
  image("../img/roc-pr-1:1.png", width: 80%),
  caption: [
    ROC v.s PR curves on the $1:1$ test set. Each curve is the mean of three seeds.
  ],
)<fig:roc-pr-1:1>


@fig:roc-pr-1:1 shows the ROC and PR curves for the four architectures on the $1:1$ dataset. The curves are computed using the test set on the original views. The ROC curves are close to the diagonal (random classifier), there is no clear difference between the architectures, only the Residual MLP is slightly better. Also the PR curves are close to the baseline. At very low recall, where the models rank the top confidence predictions, the Siamese MLP shows a high precision on this small set, while the other architectures are close to the random baseline.




We also check whether the models overfit. @fig:training-curves-1:1 shows an example of training and validation loss curves for the MLP (default) and the Pair attention, the architectures with the highest and the lowest number of parameters, respectively. Both models overfit regardless of their size (more parameters than training pairs). However, overfitting is a symptom and not the cause, since a logistic regression reaches a similar test AUROC ($0.524$).\
We can also observe that the Pair attention model reaches a much higher validation loss ($2.3$), but its validation AUROC keeps improving until epoch $34$. The loss grows because the model becomes *overconfident*: since the chosen configuration has no weight decay, model's logits grow large in magnitude and the predictions are close to $0$ or $1$, which leads to a high loss. However, since the AUROC does not rely on the exact value of the predictions it keeps improvin. This is also why early stopping monitors the validation AUROC instead of the loss.

#figure(
  image("../img/training-1:1.png", width: 80%),
  caption: [
    Training and validation loss curves for default MLP and Pair attention on $1:1$ dataset. The curves are computed using the best hyperparameter configuration for each architecture for a specific seed.
  ],
)<fig:training-curves-1:1>

== Classifier latent space <sec:res-latent>

To conclude the analysis of the latent space learned by our models (@sec:embeddings-visualization), we investigate the representations learned by the supervised classifiers. We extract the final hidden layer of the MLP and Siamese MLP, and compute pairwise cosine distances between all test pairs. The resulting distributions are compared to those obtained from the raw `RNA-FM` embeddings (@fig:hist-cosine). Contrary to the raw embeddings, interacting (positive) and non-interacting (negative) pairs do not form clearly separated clusters. This overlap is also evident in the 2D projections of the latent space. The similar behavior of _Base-MLP_ and _Siamese-MLP_ confirms that the main bottleneck does not lie in the architecture of the final classifier, but rather in the inherent difficulty of distinguishing specific interactions from frozen embeddings once trivial shortcuts have been eliminated through degree matching. This specific hypothesis will be analyzed later in this chapter.

#figure(
  grid(
    columns: (1.3fr, 1.3fr),
    column-gutter: 0pt,
    align: center + horizon,
    image("../img/hist-MLP-Base.png", width: 85%),
    image("../img/hist-MLP-Siamese.png", width: 85%),
  ),
  caption: [Histograms of embeddings of second to last layer in _Base-MLP_ and _Siamese-MLP_.]
) <fig:confronto2>



== Data augmentation views <sec:res-augmentation>

In this section we analyze the effect of data augmentation in training and of averaging the scores of the four views at test time. We also check if the models are able to memorize the RNAs that appear in many positive training pairs, and if the results depend on the number of isoforms of each interaction.

*Test views*: For each view of a test pair, the model produces a score (also the mean of the four views is computed). Results shows that the differences between the single views differ by up to $0.055$ (Siamese MLP, original vs reversed), since the reversed sequences have different embeddings. Furthermore, this test clearly confirms the simmetry of the Siamese MLP, which gives the same score to a pair and to its swapped version. The mean of the four views is never the worst view, and it improves the original view for the MLP ($0.514 -> 0.540$), the Pair attention ($0.536 -> 0.548$) and the Siamese MLP ($0.508 -> 0.534$), while it leaves the Residual MLP unchanged ($0.559 -> 0.560$).

*Training views*: To better understand the effect of data augmentation in training, we retrained the chosen configuration of each model with $1$, $2$ (original plus swapped, or plus reversed) or $4$ views, and scored each model in both ways (@tab:res-augmentation). Scored on the original view, more training views not show a consistent improvement trend: the best level is $1$ view for the MLP and the Siamese MLP and $4$ views for the other two models. Scored with the mean of the four views, training on four views is the best level for three of the four models. Augmentation in training alone has no consistent effect (it helps two models and hurts the other two), and averaging the views alone never helps, together, they give the best result for the Residual MLP and the Pair attention, and almost the best for the MLP.
#figure(
  {
    set text(size: 8.5pt)
    table(
      columns: 9,
      align: (left, center, center, center, center, center, center, center, center),
      stroke: none,
      inset: (x: 4pt, y: 3.5pt),
      table.hline(stroke: 0.8pt),
      table.header(
        table.cell(rowspan: 2)[*Model*],
        table.cell(colspan: 2)[*1 view*],
        table.cell(colspan: 2)[*2 views \(+rev)*],
        table.cell(colspan: 2)[*2 views (+swap)*],
        table.cell(colspan: 2)[*4 views*],
        [Orig.], [Mean], [Orig.], [Mean], [Orig.], [Mean], [Orig.], [Mean],
      ),
      table.hline(stroke: 0.4pt),
      [MLP], [*$0.543$*], [$0.532$], [$0.532$], [$0.523$], [$0.518$], [$0.520$], [$0.514$], [*$0.540$*],
      [Residual MLP], [$0.532$], [$0.515$], [$0.549$], [$0.542$], [$0.523$], [$0.530$], [*$0.559$*], [*$0.560$*],
      [Siamese MLP], [*$0.565$*], [$0.539$], [$0.527$], [*$0.542$*], [$0.526$], [$0.521$], [$0.508$], [$0.534$],
      [Pair attention], [$0.517$], [$0.516$], [*$0.536$*], [$0.533$], [$0.529$], [$0.527$], [*$0.536$*], [*$0.548$*],
      table.hline(stroke: 0.8pt),
    )
  },
  caption: [Test AUROC of the chosen configurations retrained with $1$, $2$ or $4$ training views, \ scored on the original view (Orig.) or as the mean of the four views (Mean).],
) <tab:res-augmentation>

*Interaction level*: One RNAInter interaction can give up to $4$ transcript pairs. The $274$ positive test pairs come from $187$ interactions (`interaction_id`), while each negative is a single pair. Averaging the scores of the pairs of each interaction ($187 space ("positive interaction")+ 274 space ("negative pairs") = 461$ interactions) leaves the AUROC almost unchanged: $0.506$--$0.555$ v.s $0.508$--$0.559$ with transcripts. The AUPRC drops from about $0.53$ to $0.42$--$0.45$, but the _random_ level also drops from $0.5$ to $0.406$ ($187 / 461 = 0.406$). In conclusion, the number of isoforms of each interaction does not affect the results.


*Seen RNAs*: The hypothesis is that a model could memorize the RNAs that appear in many positive training pairs and predict an interaction whithout even looking at the sequence. This phenomenon could happen on test pairs that contain $1$ or $2$ RNAs seen in training. Our dataset, on a total of $548$ test pairs, shows that $337$ pairs have $2$ seen RNAs, $189$ pairs have $1$ seen RNA and only $22$ pairs have $0$ seen RNAs. However, by computing the AUROC on these three groups we can see that it's similar. This may happen because the negative pairs are degree matched, so every RNA appears about as often in negative as in positive pairs, and its identity carries no information about the label.

== biRNA-BERT backbone <sec:res-birna>

Since the hyperparameter tuning and the choice of architecture do not improve the performance, we investigate if a different embedding model can improve the results. After computing the embeddings for each transcript with `biRNA-BERT`, we first measure the *cosine similarity* between the embeddings of two random sequences. The result is that the `biRNA-BERT` embeddings are even more anisotropic than `RNA-FM` ones (mean cosine similarity $0.987$ vs $0.962$).

Then, we retrain each model using the same hyperparameter configuration chosen on `RNA-FM`. @tab:res-birna shows that the change of backbone does not clearly improve or worsen the performance: the MLP and the Siamese MLP improve slightly, the Residual MLP and the Pair attention get worse. The validation AUROC drops for every model ($0.58$--$0.63$, against $0.62$--$0.66$) since no hyperparameter tuning was performed on the new embeddings.\
The threshold metrics give the same picture as with `RNA-FM`. MCC is close to zero ($-0.009$--$0.069$), precision is between $0.49$ and $0.54$.

#figure(
  {
    set text(size: 8.5pt)
    table(
      columns: 7,
      align: (left, center, center, center, center, center, center, center),
      stroke: none,
      inset: (x: 4pt, y: 3.5pt),
      table.hline(stroke: 0.8pt),
      table.header(
        table.cell(rowspan: 2)[*Model*],
        table.cell(colspan: 3)[*Test AUROC*],
        table.cell(colspan: 3)[*Test AUPRC*],
        [RNA-FM], [biRNA], [$Delta$], [RNA-FM], [biRNA], [$Delta$],
      ),
      table.hline(stroke: 0.4pt),
      [MLP], [$0.514$], [$0.537$], [$+0.023$], [$0.521$], [$0.530$], [$+0.009$],
      [Residual MLP], [$0.559$], [$0.511$], [$-0.048$], [$0.555$], [$0.502$], [$-0.053$],
      [Siamese MLP], [$0.508$], [$0.550$], [$+0.042$], [$0.534$], [$0.554$], [$+0.020$],
      [Pair attention], [$0.536$], [$0.500$], [$-0.036$], [$0.529$], [$0.494$], [$-0.035$],
      table.hline(stroke: 0.8pt),
    )
  },
  caption: [Test metrics of the configurations chosen on `RNA-FM`,\ retrained on `biRNA-BERT` embeddings (mean of three seeds).],
) <tab:res-birna>

*Bootstrap and tuning*: The paired bootstrap compares each model with itself on the two backbones (same configuration, seed and test pairs). Only $4$ of $12$ tests are significant. The only promising model is the Siamese MLP, with two significant seeds out of three ($+0.058$ and $+0.073$). We chose this model and the baseline MLP to perform a hyperparameter tuning (grid search) on `biRNA-BERT` embeddings. @tab:birna-retune compares the two grids. By looking at the mean over all the configurations, biRNA-BERT is slightly worse than RNA-FM for both models, in AUROC and especially in AUPRC. The chosen configurations have a slightly higher AUROC with biRNA-BERT, but this comes from the choice noise.

// TODO: leggibile?
#figure(
  {
    set text(size: 8pt)
    table(
      columns: 9,
      align: (left, center, center, center, center, center, center, center, center),
      stroke: none,
      inset: (x: 3.5pt, y: 3pt),
      table.hline(stroke: 0.8pt),
      table.header(
        table.cell(rowspan: 2)[*Model*],
        table.cell(colspan: 4)[*Chosen config*],
        table.cell(colspan: 4)[*All configs (mean)*],
        table.hline(start: 1, end: 5, stroke: 0.4pt),
        table.hline(start: 5, end: 9, stroke: 0.4pt),
        [AUROC \ RNA-FM], [AUROC \ biRNA], [AUPRC \ RNA-FM], [AUPRC \ biRNA],
        [AUROC \ RNA-FM], [AUROC \ biRNA], [AUPRC \ RNA-FM], [AUPRC \ biRNA],
      ),
      table.vline(x: 5, stroke: 0.4pt),
      table.hline(stroke: 0.4pt),
      [MLP], [0.514], [0.528], [0.521], [0.526], [0.528], [0.518], [0.541], [0.517],
      [Siamese MLP], [0.508], [0.527], [0.534], [0.524], [0.539], [0.533], [0.551], [0.529],
      table.hline(stroke: 0.8pt),
    )
  },
  caption: [Test results after re-tuning on biRNA-BERT (_Chosen_: highest mean val AUROC; _All configs_: grid mean).],
) <tab:birna-retune>


*Overfitting*: With `biRNA-BERT` the models overfit even faster. For seed $42$ the best epoch is between $3$ and $9$ (against $9$--$34$ with `RNA-FM`), and every model stops at epoch $20$, the minimum allowed by early stopping. At that epoch, the training loss of the MLP is $0.03$ and its validation loss $2.5$, against about $0.2$ and $1.2$ with `RNA-FM`. A possible explanation is the stronger anisotropy of the embeddings, after standardisation the small differences between nearly identical vectors are amplified, which can help memorization.

== Unbalanced Dataset ($1:10$) <sec:res-imbalanced>

As described in @sec:data, the $1:10$ dataset is more realistic than the $1:1$. We start by testing if the degree of the RNAs is predictive of the interaction, and then we compare the models with the degree predictor (see more details in @sec:negative-sampling). This predictor reaches a test AUROC of $0.666$ and an AUPRC of $0.277$ (random: $0.100$), against $0.540$ on $1:1$. Our hypothesis for this behavior is that with ten negatives per positive and no repeated pairs, the hubs run out of valid negative partners. For example, a hub with $69$ positive partners (_Dancr_) would need $690$ negatives but gets only $159$. Since the total is fixed to ten negatives per positive, the missing negatives go to the RNAs with few partners. @tab:hubs shows this effect, RNAs with $1$--$2$ partners get $16.4$ negatives per positive. As a result, a pair with a hub is more often positive ($22%$ of positives in the top degree quartile of the test set), and the degree becomes predictive.

#figure(
  {
    set text(size: 8.5pt)
    grid(
      columns: 2,
      column-gutter: 1.5em,
      align: top,
      table(
        columns: 3,
        align: (left, center, center),
        stroke: none,
        inset: (x: 4pt, y: 3.5pt),
        table.hline(stroke: 0.8pt),
        table.header([*Partners*], [*RNAs*], [*Neg. per pos.*]),
        table.hline(stroke: 0.4pt),
        [$1$--$2$], [$491$], [$16.4$],
        [$3$--$4$], [$140$], [$10.4$],
        [$5$--$10$], [$86$], [$9.8$],
        [$11$--$27$], [$54$], [$8.3$],
        [$28$--$69$], [$10$], [$4.7$],
        table.hline(stroke: 0.8pt),
      ),
      table(
        columns: 3,
        align: (left, center, center),
        stroke: none,
        inset: (x: 4pt, y: 3.5pt),
        table.hline(stroke: 0.8pt),
        table.header([*Degree group*], [*1:1*], [*1:10*]),
        table.hline(stroke: 0.4pt),
        [$0$--$4$], [$0.497$], [$0.076$],
        [$4$--$8$], [$0.397$], [$0.046$],
        [$8$--$15$], [$0.547$], [$0.051$],
        [$15$--$62$], [$0.547$], [$0.224$],
        table.hline(stroke: 0.8pt),
      ),
    )
  },
  kind: table,
  caption: [ Left: mean number of negatives per positive for the RNAs of each group (target: $10$).\
    Right: share of positive pairs in each degree quartile of the test set.],
) <tab:hubs>

Since no model emerge as clearly the best on $1:1$, we choose the MLP and the Pair attention (the tuned baseline and the architecture with the highest validation AUROC). We also test the effect of balanced batches, which contain the same number of positives and negatives. @tab:res-imbalanced shows the results of the models on the $1:10$ test set, compared with the degree predictor. The test AUROC rises from about $0.53$ to $0.65$--$0.67$, matching the degree predictor, while the AUPRC stays lower. However, on the $548$ degree matched pairs shared with the $1:1$ test set, the same models drop back to $0.535$--$0.560$, the same level as the degree predictor ($0.540$) and the $1:1$ models. Once the degree bias is removed, the gain disappears, the models learned the degree shortcut by recognizing hub RNAs from their fixed embeddings, rather than the actual interactions.

#figure(
  {
    set text(size: 8.5pt)
    table(
      columns: 6,
      align: (left, center, center, center, center, center),
      stroke: none,
      inset: (x: 4pt, y: 3.5pt),
      table.hline(stroke: 0.8pt),
      table.header(
        [*Model*], [*Test AUROC*], [*AUROC $-$ degree*], [*Test AUPRC*], [*AUPRC $-$ degree*], [*AUROC on \ 1:1 pairs*]
      ),
      table.hline(stroke: 0.4pt),
      [MLP], [$0.671 plus.minus 0.012$], [$+0.005$], [$0.236 plus.minus 0.021$], [$-0.041$], [$0.546$],
      [MLP, balanced], [$0.651 plus.minus 0.013$], [$-0.015$], [$0.213 plus.minus 0.020$], [$-0.064$], [$0.543$],
      [Pair attention], [$0.668 plus.minus 0.011$], [$+0.002$], [$0.265 plus.minus 0.033$], [$-0.012$], [$0.560$],
      [Pair attention, balanced],
      [$0.672 plus.minus 0.041$],
      [$+0.006$],
      [$0.232 plus.minus 0.056$],
      [$-0.045$],
      [$0.535$],
      table.hline(stroke: 0.4pt),
      [Degree predictor], [$0.666$], [--], [$0.277$], [--], [$0.540$],
      [Random], [$0.500$], [--], [$0.100$], [--], [$0.500$],
      table.hline(stroke: 0.8pt),
    )
  },
  caption: [Models on the $1:10$ test set (mean $plus.minus$ standard deviation over seeds) compared with the degree predictor. Last column: AUROC on the $548$ pairs of the degree-matched $1:1$ test set.],
) <tab:res-imbalanced>

@fig:roc-1to10 shows how the models rank positive pairs. Precision is high only at very low recall, where hub pairs dominate the top of the ranking, and drops toward the random baseline ($0.10$) past a recall of $0.6$. This explains why AUROC is misleading here: most extra negatives are low degree pairs that models can easily push to the bottom based on RNA identity alone. In contrast, AUPRC focuses on the top of the ranking, where positive and negative hub pairs compete.

#figure(
  image("../img/roc-pr-1:10.png", width: 80%),
  caption: [ROC (left) and precision-recall (right) curves on the $1:10$ test set, mean $plus.minus$ standard deviation over seeds.],
) <fig:roc-1to10>


*Threshold metrics*: On the original test view, the validation threshold yields a precision of $0.16$--$0.17$ (random: $0.10$), a recall of $0.55$--$0.63$, and an MCC of $0.14$--$0.17$. Unlike on $1:1$, accuracy ($0.63$--$0.69$) and balanced accuracy ($0.61$--$0.63$) generally diverge because accuracy is dominated by the $90%$ negative class.

*Balanced batches*: Balanced batches shift the optimal threshold ($0.24$--$0.50$ v.s $0.06$--$0.08$) without improving the test metrics. This happens because with balanced batches the model sees $50%$ positives instead of $9%$, so all its output probabilities are higher. \
Another effect of balanced batches is that models reach their best epoch earlier (mean $2.3$ and $4.3$ v.s $8.0$ and $10.0$ for Pair attention and MLP, respectively). An epoch ends when every negative has been seen once, so each positive is seen multiple times.
