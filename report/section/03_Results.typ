= Results <sec:results>

This section presents the results of our experiments. We first show that the baseline MLP is not able to learn from the frozen embeddings, and that hyperparameter tuning does not improve its performance. Then we show that more complex architectures do not improve over the baseline, and that the choice of embedding model does not change the result.

All the collected results are reproducible (fixed seed), and for each tested hyperparameter configuration the corrisponding metrics have been saved on a `CSV` file (available on the repository). Also for the best hyperparameter configuration of each architecture, we saved the predictions score on the test set, so that they can be used to compute any metric of interest.

== Baseline and hyperparameter tuning <sec:res-tuning>

The baseline MLP (dimension: $1024 times 4$) reaches a validation AUROC of $0.588$ and a test AUROC of $0.531 plus.minus 0.024$ over $5$ seeds. The test AUPRC is $0.554 plus.minus 0.030$. This metric is close to a random classifier, infact the `k-mer` baseline as a test AUROC of $0.500$.

Our first attempt is to improve the baseline MLP by tuning its hyperparameters (see @sec:tuning). The chosen hyperparameters deviate from the baseline only in the number of hidden units ($512 times 2$), and in the absence of dropout and weight decay. Greedy search approaches leads to an improvement of the validation AUROC (range: $0.571-0.612$), but the test AUROC of the best configuration drops to $0.520$. Furthermore, across the $29$ configurations, validation and test AUROC are even negatively correlated ($-0.40$), the configurations that are best on validation tend to be worse on test. \
We also try to apply a random search, but it does not improve over the greedy one (validation AUROC $0.606$). Note that the differences between configurations are smaller than the noise of the validation and test AUROC ($plus.minus 0.033$, $plus.minus 0.025$).

@fig:val-test extends this view to all the searched configurations, using also the brute-force grid search on the four architectures. The validation AUROC ranges from $0.57$ to $0.65$, while the test AUROC stays in a cloud between $0.50$ and $0.56$ for every model, with no clear trend. The test AUPRC fluctuates between $0.51$ and $0.55$. In conclusion, the *hyperparameter tuning does not improve the performance* for every compared architecture, and the best hyperparameters are the ones that fit the most the validation set, but they do not generalize to the test set.

#figure(
  image("../img/tested-hyperparam.png", width: 65%),
  caption: [Validation vs test AUROC (mean of three seeds) for every configuration of the greedy search and of the four architecture grids.],
) <fig:val-test>

== Architectures <sec:res-architectures>

@tab:res-architectures compares the four architectures on the common grid of hyperparameters. According to the table, on mean validation AUROC, the Siamese MLP and the Pair attention are the best architectures ($0.645$, $0.658$), they perform sligtly better than the tuneaved MLP ($0.623$) and significantly better than the default MLP ($0.588$). On test set, the picture changes. The best architecture is the Residual MLP ($0.559$), while the MLP ($0.514$) and the Siamese MLP ($0.508$) are below the default MLP ($0.538$), and the Pair attention is at the same level ($0.536$). Especially, the Residual MLP has the highest test AUROC ($0.559$) with the lowest validation score among the tuned architectures, while the Siamese MLP shows the opposite (highest validation, lowest test). *No clear pattern* emerges from the choice of hyperparameters, and the test AUROC still close to a random classifier ($0.5$).\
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
      [MLP (default)], [$5.78$M], [$0.588$], [$0.531 plus.minus 0.022$], [$0.554$], [$0.033$], [$0.539$], [--],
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

A paired bootstrap test is performed to check if the difference of the test AUROC between each architecture and the tuned MLP is significant. Only $2$ of $9$ comparisons are significant at $95%$: Residual MLP seed $42$ ($"diff": +0.056$, CI $[0.008, 0.106]$) and pair attention seed $67$ ($"diff": +0.071$, CI $[0.025, 0.121]$). No model emerges as significantly better than the baseline.

@fig:roc-pr-1:1 shows the ROC and PR curves for the four architectures on the $1:1$ dataset. The curves are computed using the test set on the original views. The ROC curves are close to the diagonal (random classifier), there is no clear difference between the architectures, only the Residual MLP is slightly better. Also the PR curves are close to the baseline. At very low recall, where the models rank the top confidence predictions, the Siamese MLP shows a high precision on this small set, while the other architectures are close to the random baseline.

#figure(
  image("../img/roc-pr-1:1.png", width: 100%),
  caption: [
    Comparison of the ROC and PR curves for the four architectures on the $1:1$ dataset. The curves are computed using the test set on the original views. Each curve is the mean of three seeds, and the shaded area is the standard deviation.
  ],
)<fig:roc-pr-1:1>

Another possible explanation of the poor performance is the *overfitting* of the models. @fig:training-curves-1:1 shows an example of training and validation loss curves for the MLP (default) and the Pair attention, the architectures with the highest and the lowest number of parameters, respectively. We can observe that the Pair attention model reaches a much higher validation loss ($2.3$), but its validation AUROC keeps improving until epoch $34$. The loss grows because the model becomes *overconfident*: since the chosen configuration has no weight decay, model's logits grow large in magnitude and the predictions are close to $0$ or $1$, which leads to a high loss. However, since the AUROC does not rely on the exact value of the predictions it keeps improvin. This is also why early stopping monitors the validation AUROC instead of the loss.

#figure(
  image("../img/training-1:1.png", width: 90%),
  caption: [
    Training and validation loss curves for default MLP and Pair attention on $1:1$ dataset. The curves are computed using the best hyperparameter configuration for each architecture for a specific seed.
  ],
)<fig:training-curves-1:1>