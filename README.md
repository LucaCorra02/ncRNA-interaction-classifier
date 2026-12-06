# lncRNA–snoRNA Interaction Prediction

Project for the Bioinformatics course, A.S 2026–2027
(Università degli Studi di Milano), **Group C**: [Luca Corradini](https://github.com/LucaCorra02), [Andrea Galliano](https://github.com/Gallja).

Given a lncRNA and a snoRNA, we predict whether they interact, using frozen embeddings from two RNA language models (`RNA-FM`, `biRNA-BERT`) and small neural classifiers. Please refer to the ![report](report/Corradini-Galliano-report.pdf.pdf) for further details.

![Model architecture](report/img/architecture.png)

*Model architecture: each sequence is embedded by `RNA-FM` (or `biRNA-BERT`), mean and max pooled, and the two vectors are concatenated and passed to a feed-forward network that predicts the interaction.*

## Repository structure

```bash
├── notebooks/                      # Step-by-step pipeline (run in order)
├── src/                            # Shared modules imported by notebooks
│   ├── pair_data.py                # Dataset, 4 views, scaler, balanced batches
│   ├── models.py                   # MLP, Residual, Siamese, Pair attention
│   ├── trainer.py                  # AdamW, warmup+cosine, AUROC early stop
│   ├── metrics.py                  # AUROC, AUPRC, Youden threshold, curves
│   ├── configuration_loader.py     # Run logging (runs.csv) & model selection
│   └── model_analysis.py           # Tables, ROC/PR plots, paired bootstrap
├── results/                        # Saved experiment logs and predictions
│   ├── runs.csv                    # Per-run config, seed, val/test metrics
│   ├── test_predictions.csv        # Test scores of chosen models (RNA-FM)
│   └── test_predictions_birna.csv  # Test scores of chosen models (biRNA-BERT)
└── report/                         # Typst source (main.typ, section/, img/)
```

The dataset (`lncRNA-snoRNA.zip`), the embeddings (`*.pkl`) and the working files are not in the repository (see `.gitignore`).

## Notebooks

| # | Notebook | What it does | Runtime |
|---|---|---|---|
| 01 | `data_exploration` | Dataset, split overlap (seen RNAs), negatives, augmentation, writes the FASTA for $03$ | CPU |
| 02 | `graph_analysis` | Interaction graph, hubs, centrality, gene collapse, exports the graph for Cytoscape | CPU |
| 03 | `embeddings` | Pooled `RNA-FM` and `biRNA-BERT` embeddings &rightarrow; `*_pooled.pkl` | T4 |
| 04 | `baseline_experiments` | Baseline MLP, k-mer baseline, per-view, threshold and seen-RNA metrics | T4 |
| 05 | `test_hyperparameters` | Greedy and random search on the MLP | T4 |
| 06 | `test_architecture` | Common grid for the 4 architectures, paired bootstrap, logistic regression | T4 |
| 07 | `augmentation_analysis` | Test views, interaction level, seen RNAs, training with 1/2/4 views | T4 |
| 08 | `birna_bert_comparison` | Same models on `biRNA-BERT`, bootstrap, re-tuning | T4 |
| 09 | `unbalanced_dataset` | 1:10 dataset, degree predictor, hub saturation, balanced batches | T4 |
| 10 | `embeddings_visualization` | `PCA` / `UMAP` / `t-SNE` of the embeddings and of the classifiers' last layer | T4 |

## Code in `src/`

| File | Main classes / functions | What they do |
|---|---|---|
| `pair_data.py` | `PairData` | Loads the pairs and the pooled embeddings, builds the 4 views (original, swapped, reversed, swapped+reversed), fits the `StandardScaler` on the training rows only. `arrays(split)` returns the scaled features and labels, `loader(split)` the PyTorch DataLoader, `n_seen(split)` how many RNAs of each pair appear in training (0, 1, 2). |
| | `BalancedBatches` | Sampler with half positives and half negatives in every batch (used on the 1:10 dataset). |
| | `kmer_table` | 3- and 4-mer frequencies for the k-mer baseline. |
| `models.py` | `MLPBase`, `ResidualMLP`, `SiameseMLP`, `PairAttention` | The four architectures: same input (pair vector), one logit as output. `get_model_info` returns the number of parameters. |
| `trainer.py` | `TrainConfig` | All training hyperparameters (learning rate, weight decay, batch size, epochs, warm-up, patience, balanced batches). |
| | `Trainer` | `fit` trains with BCE and AdamW (warm-up + cosine decay), evaluates on validation after every epoch, stops early on the validation AUROC and restores the best weights. `predict_views` scores every view of a split. |
| | `set_seed` | Fixes the seeds of Python, NumPy and PyTorch. |
| `metrics.py` | `Metrics` | AUROC and AUPRC, Youden threshold, threshold metrics (accuracy, balanced accuracy, precision, recall, F1, MCC), confusion matrix, ROC/PR curves, metrics by group. |
| `configuration_loader.py` | `ModelLog` | Reads and appends `results/runs.csv`. A run already in the log (same experiment, configuration and seed) is skipped, so a notebook can be run again without training everything again. |
| | `run_config`, `choose_best_config` | Train one configuration on all seeds and log it; choose the configuration with the highest mean validation AUROC. |
| `model_analysis.py` | `ModelAnalysis` | Compares experiments from the log (chosen configuration and mean over all configurations), retrains the chosen configurations to get their scores, plots ROC/PR and training curves, computes the threshold metrics, the paired bootstrap test and saves the test predictions. |

## Running on Google Colab

1. Open a notebook in Colab and select the runtime in the table (*Runtime → Change runtime type → T4 GPU*).
2. Upload to `/content` (Files panel):
   - `lncRNA-snoRNA.zip` (course dataset): the notebooks extract it into `/content/data/`;
   - the `src/` folder → `/content/src/` (upload it again after every change to a `.py` file);
   - `results/runs.csv` → `/content/results/runs.csv` (notebooks 05–10 read the chosen configurations from it and append new runs);
   - from notebook 04 on, the embeddings → `/content/work/lncRNA-snoRNA_rnafm_pooled.pkl` (and `_birna_pooled.pkl` for 08 and 10).
3. Run notebook 03 once to create the embeddings, then download the `.pkl` files.
4. Colab does not keep files between sessions: download `runs.csv` and the `.pkl` files before closing.

Paths are set automatically: on Colab the root is `/content`, locally it is the repository folder.

## Results in short

- **1:1 dataset**: hyperparameter tuning (greedy, random, grid), four architectures, data augmentation and a second language model all stay close to random on test (AUROC $0.51–0.56$, logistic regression $0.524$). Validation gains (up to $0.66$) do not transfer to the test set.

- **1:10 dataset**: the AUROC rises to $0.65–0.67$, but a predictor that only counts the partners of each RNA reaches $0.666$. Hubs run out of valid negatives, so the degree becomes a shortcut. On the degree matched pairs the models fall back to $0.54–0.56$.