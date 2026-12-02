= Results <sec:results>

This section presents the results of our experiments. We first show that the baseline MLP is not able to learn from the frozen embeddings, and that hyperparameter tuning does not improve its performance. Then we show that more complex architectures do not improve over the baseline, and that the choice of embedding model does not change the result.

All the collected results are reproducible (fixed seed), and for each tested hyperparameter configuration the corrisponding metrics have been saved on a `CSV` file. Also for the best hyperparameter configuration of each architecture, we saved the predictions score on the test set, so that they can be used to compute any metric of interest.

== Baseline and hyperparameter tuning <sec:res-tuning>

The baseline MLP (dimension: $1024 times 4$) reaches a validation AUROC of $0.588$ and a test AUROC of $0.531 plus.minus 0.024$ over $5$ seeds. The test AUPRC is $0.5544 plus.minus 0.030$. This metric is close to a random classifier, infact the `k-mer` baseline as a test AUROC of $0.500$.

Our first attempt is to improve the baseline MLP by tuning its hyperparameters (see @sec:tuning). The chosen hyperparameters deviate from the baseline only in the number of hidden units ($512 times 2$), and in the absence of dropout and weight decay. Greedy search approaches leads to an improvement of the validation AUROC (range: $0.571-0.612$), but the test AUROC of the best configuration drops to $0.520$. Furthermore, across the $29$ configurations, validation and test AUROC are even negatively correlated ($-0.40$), the configurations that are best on validation tend to be worse on test. \
We also try to apply a random search, but it does not improve over the greedy one (validation AUROC $0.606$). Note that the differences between configurations are smaller than the noise of the validation and test AUROC ($plus.minus 0.033$, $plus.minus 0.025$).

@fig:val-test extends this view to all the searched configurations, using also the brute-force grid search on the four architectures. The validation AUROC ranges from $0.57$ to $0.65$, while the test AUROC stays in a cloud between $0.50$ and $0.56$ for every model, with no clear trend. The test AUPRC fluctuates between $0.51$ and $0.55$. In conclusion, the *hyperparameter tuning does not improve the performance* for every compared architecture, and the best hyperparameters are the ones that fit the most the validation set, but they do not generalize to the test set.

#figure(
  image("/report/img/tested-hyperparam.png", width: 65%),
  caption: [Validation vs test AUROC (mean of three seeds) for every configuration of the greedy search and of the four architecture grids. The dashed line is a random classifier.],
) <fig:val-test>


