import ast
import matplotlib.pyplot as plt
import pandas as pd
from metrics import Metrics
from trainer import Trainer, TrainConfig, set_seed
from configuration_loader import config_from_row
from sklearn.metrics import roc_auc_score
import numpy as np
import seaborn as sns

METRICS = ["val_auroc", "val_auprc", "test_auroc", "test_auprc", "test_auroc_4views", "test_auprc_4views"]


class ModelAnalysis:
    """
        given a log of experiments, it allows to analyze the performance of different models and configurations
        gropus is a dict {"model name": list of exp name}
        rule is the metric used to choose the best configuration for each model
    """
    def __init__(self, log, groups, rule="val_auroc"):
        self.log = log
        self.groups = groups
        self.rule = rule
        self.retrained = {} # dict of retrained models {model name: results of train on best configuration}

    """
        given a model name, it return the dataframe of the experiments of that model
    """
    def runs_by_model(self, name):
        experiments = self.groups[name]
        if isinstance(experiments, str): experiments = [experiments]
        return self.log.df[self.log.df["experiment"].isin(experiments)] # all the results of the experiments of the model

    """
        return a dataframe with one row per configuration of a model
        the metrics are the means over its seed
    """
    def config_means(self, name):
        runs = self.runs_by_model(name) # every run
        keys = ["experiment", "config"]
        info = runs.groupby(keys)[["model", "params"]].first()
        metrics = runs.groupby(keys)[METRICS].mean() # mean over seed
        metrics["seeds"] = runs.groupby(keys).size() # number of seeds
        return info.join(metrics).reset_index()

    """
        the configuration of a model that has been chosen as the best
    """
    def config_chosen(self, name):
        configs = self.config_means(name)
        return configs.sort_values(self.rule, ascending=False).iloc[0]

    """
        return the best runs of experiments of a model
    """
    def chosen_runs(self, name):
        best = self.config_chosen(name)
        runs = self.runs_by_model(name)
        return runs[(runs["experiment"] == best["experiment"]) & (runs["config"] == best["config"])] # return best runs


    """
        one row per model:
        - chosen col are the best configuration chosen by the rule (means over its seed)
        - all col are the mean over all the experiments of the mode (no selection rule)
    """
    def compare(self):
        rows = {}
        for name in self.groups:
            configs = self.config_means(name)
            chosen = self.config_chosen(name)
            rows[name] = {
                "configs": len(configs),
                "raw_config": chosen["config"],
                "val_auroc_min": configs["val_auroc"].min(),
                "val_auroc_median": configs["val_auroc"].median(),
                "val_auroc_max": configs["val_auroc"].max(),
                "chosen_params": chosen["params"],
                "chosen_val_auroc": chosen["val_auroc"],
                "chosen_val_auprc": chosen["val_auprc"],
                "chosen_test_auroc": chosen["test_auroc"],
                "chosen_test_auprc": chosen["test_auprc"],
                "all_test_auroc": configs["test_auroc"].mean(),
                "all_test_auprc": configs["test_auprc"].mean(),
                "all_test_auroc_4views": configs["test_auroc_4views"].mean(),
                "all_test_auprc_4views": configs["test_auprc_4views"].mean(),
                "val_test_corr": configs["val_auroc"].corr(configs["test_auroc"]) if len(configs) > 1 else float("nan"),
            }
        return pd.DataFrame.from_dict(rows, orient="index")


    """
        retrain the run of one row of the log (same configuration, same seed)
        and return its hystory and scores on a specified split (test, val, train)
    """
    def retrain_model(self, row, model_cls, pdata, split):
        model_kwargs, cfg = config_from_row(row) # get the params of the model
        seed = int(row["seed"])
        set_seed(seed)
        model = model_cls(pdata.input_dim, **model_kwargs)
        trainer = Trainer(cfg, verbose=False)
        # hystory contains the curves value per epoch
        hystory, _ = trainer.fit(model, pdata, seed) # retrain the model
        return hystory, trainer.predict_views(model, pdata, split), trainer.predict_views(model, pdata, "val") # get the scores also on val set

    """
        retrain every seed of the chosen configuration of a model
        the retrain result are cached
    """
    def retrain_all_seed(self, name, model_cls, pdata, split="test"):
        if name in self.retrained: return self.retrained[name] # already retrained

        y = pdata.arrays("test")[1] # corresponding labels
        results = []
        for _, row in self.chosen_runs(name).iterrows():
            history, scores, validation_score = self.retrain_model(row, model_cls, pdata, split) # single seed retrain
            auroc = Metrics(y, scores["original"]).ranking_no_thr()["auroc"]
            print(f"Retrain {name}: seed {row['seed']} | test AUROC {auroc:.4f} (in the log: {row['test_auroc']:.4f})")
            results.append({"row": row, "history": history, "scores": scores, "validation_score": validation_score})
            self.retrained[name] = results
        return self.retrained[name]

    """
        plot the ROC and PR curves on the test set of the chosen configuration of each model
        the curves value are the mean over the seeds of the chosen configuration
        the band is the standard deviation over the seeds
    """
    def plot_roc_pr(self, models, pdata, view="original", save_path=None):
        y = pdata.arrays("test")[1] # get the labels of the test set
        grid = np.linspace(0, 1, 101) # 100 points same distance in the interval [0, 1] to read the curves value

        fig, axes = plt.subplots(1, 2, figsize=(12, 5))

        for name, model_cls in models.items(): # for each model
            tprs, precs, aurocs, auprcs = [], [], [], [] # metric value for each seed
            for result in self.retrain_all_seed(name, model_cls, pdata, "test"): # for each seed
                met = Metrics(y, result["scores"][view])
                fpr, tpr = met.curves()["roc"]
                rec, prec = met.curves()["pr"]
                # we apply linear interpolation to have same metrics arrays length for each seed
                tprs.append(np.interp(grid, fpr, tpr))
                precs.append(np.interp(grid, rec[::-1], prec[::-1])) # we reverse the arrays because the recall is decreasing
                areas = met.ranking_no_thr()
                aurocs.append(areas["auroc"])
                auprcs.append(areas["auprc"])

            # we compute the mean and std over the seeds
            mean, std = np.mean(tprs, axis=0), np.std(tprs, axis=0) # mean and std over the seeds
            line, = axes[0].plot(grid, mean, lw=2, label=f"{name}  AUROC={np.mean(aurocs):.3f} +- {np.std(aurocs, ddof=1):.3f}") # plot the mean curve
            axes[0].fill_between(grid, mean - std, mean + std, color=line.get_color(), alpha=0.10) # color band for the std

            m, s = np.mean(precs, axis=0), np.std(precs, axis=0)
            line, = axes[1].plot(grid, m, lw=2, label=f"{name}  AUPRC={np.mean(auprcs):.3f} +- {np.std(auprcs, ddof=1):.3f}")
            axes[1].fill_between(grid, m - s, m + s, color=line.get_color(), alpha=0.10)

        axes[0].plot([0, 1], [0, 1], ls="--", color="gray")
        axes[1].axhline(y.mean(), ls="--", color="gray")
        axes[0].set_xlabel("False Positive Rate", fontsize=13)
        axes[0].set_ylabel("True Positive Rate", fontsize=13)
        axes[1].set_xlabel("Recall", fontsize=13)
        axes[1].set_ylabel("Precision", fontsize=13)
        axes[0].legend(fontsize=11, loc="lower right")
        axes[1].legend(fontsize=11, loc="upper right")
        for ax in axes: ax.grid(True)

        fig.suptitle(f"chosen configuration of each model, test set ({view}), mean +- std over seeds")
        plt.tight_layout()
        if save_path is not None:
            plt.savefig(save_path, dpi=150, bbox_inches="tight")
        plt.show()

    
    """
        training curves of the chosen configuration of each model
        left: loss curves (train), right: validation AUROC curves
        plot are for a specific seed
    """
    def plot_training(self, models, pdata, split="test", seed=None, save_path=None):
        fig, axes = plt.subplots(len(models), 2, figsize=(12, 3.5 * len(models)), squeeze=False)

        for i, (name, model_cls) in enumerate(models.items()):
            results = self.retrain_all_seed(name, model_cls, pdata, split)
            if seed is None:
                result = results[0]
            else:
                for r in results:
                    if r["row"]["seed"] == seed:
                        result = r
                        break

            history = result["history"]
            run_seed = result["row"]["seed"]
            epochs = range(1, len(history["train_loss"]) + 1)
            best = int(result["row"]["best_epoch"]) # best epoch with max val AUROC
            last = len(history["train_loss"]) # early stopping epoch

            loss_ax, auroc_ax = axes[i]
            loss_ax.plot(epochs, history["train_loss"], color="C0", lw=2, label="train")
            loss_ax.plot(epochs, history["val_loss"], color="C1", lw=2, label="validation")

            y_val = pdata.arrays("val")[1] # get the labels of the validation set
            p = y_val.mean() # mean num of positive labels
            ref = -(p * np.log(p) + (1 - p) * np.log(1 - p)) # loss of a model that always predicts p
            loss_ax.axhline(ref, color="black", lw=1, ls="-.", label=f"constant predictor ({ref:.3f})")
            auroc_ax.plot(epochs, history["val_auroc"], color="C2", lw=2, label="validation AUROC")

            for ax in (loss_ax, auroc_ax):
                ax.axvline(best, color="gray", ls="--", label=f"best epoch ({best})")
                ax.axvline(last, color="red", ls=":", label=f"stopped ({last})")
                ax.set_xlabel("Epoch")
                ax.grid(True)
                ax.legend(fontsize=8)

            loss_ax.set(title=f"{name}, seed {run_seed}: loss", ylabel="BCE loss")
            auroc_ax.set(title=f"{name}, seed {run_seed}: validation AUROC", ylabel="Validation AUROC")

        plt.tight_layout()
        if save_path is not None:
            plt.savefig(save_path, dpi=150, bbox_inches="tight")
        plt.show()

    """
        normalized confusion matrix on the test set of the chosen configuration
        of each model, mean over the seeds
    """
    def plot_confusion(self, models, pdata, save_path=None):
        y_val = pdata.arrays("val")[1]
        y_test = pdata.arrays("test")[1]
        fig, axes = plt.subplots(1, len(models), figsize=(4 * len(models), 3.6), squeeze=False)
        for ax, (name, model_cls) in zip(axes[0], models.items()):
            matrices = []
            for result in self.retrain_all_seed(name, model_cls, pdata):
                thr = Metrics.youden_threshold(y_val, result["validation_score"]["original"])
                matrices.append(Metrics(y_test, result["scores"]["original"]).confusion(thr, normalize="true"))

            sns.heatmap(np.mean(matrices, axis=0), annot=True, fmt=".2f", cmap="Blues", vmin=0, vmax=1,
                        cbar=False, ax=ax, xticklabels=["pred 0", "pred 1"], yticklabels=["true 0", "true 1"])
            ax.set_title(name)

        plt.tight_layout()
        if save_path is not None:
            plt.savefig(save_path, dpi=150, bbox_inches="tight")
        plt.show()

    """
        return metrics with trheshold, like accuracy, precision, recall, f1, etc.
        metrics are computed on the test set (orginal and over all 4 views), with the best config model
        the threshold is computed on the validation set with Youden
    """
    def threshold_metrics(self, models, pdata, fixed_threshold=None):
        y_val = pdata.arrays("val")[1] # labels of the validation set
        y_test = pdata.arrays("test")[1] # labels of the test set
        rows = []
        for name, model_cls in models.items():
            for result in self.retrain_all_seed(name, model_cls, pdata):
                for view in ["original", "mean_4_views"]:
                    # threshold chosen on the validation scores of the same view
                    thr = fixed_threshold
                    if fixed_threshold is None:
                        thr = Metrics.youden_threshold(y_val, result["validation_score"][view])
                    metrics = Metrics(y_test, result["scores"][view]).all_metrics(thr) # metrics on the test set
                    metrics["model"] = name
                    metrics["view"] = view
                    rows.append(metrics)
        return pd.DataFrame(rows).groupby(["model", "view"]).mean(numeric_only=True)

    """
        return the difference of AUROC between two models on the same test set
        the confidence interval is computed with paired bootstrap
    """
    @staticmethod
    def paired_bootstrap(y, a, b, n_boot=2000, seed=0):
        rng = np.random.default_rng(seed)
        diffs = []
        for _ in range(n_boot):
            idx = rng.integers(0, len(y), len(y)) # some test pairs are repeated, some are left out
            diffs.append(roc_auc_score(y[idx], a[idx]) - roc_auc_score(y[idx], b[idx])) # get auroc difference on the same resampled test pairs
        low, high = np.percentile(diffs, [2.5, 97.5])
        return roc_auc_score(y, a) - roc_auc_score(y, b), low, high


    """
        save the test predictions of the chosen configuration of each model, one row per model
        the predictions are divided by the view (origianl, swap, reverse, revswap)
    """
    def save_predictions(self, models, pdata, path, split="test"):
        n_seen, _ = pdata.n_seen(split)
        tables = []
        for name, model_cls in models.items():
            for result in self.retrain_all_seed(name, model_cls, pdata, split): # get it from the cache
                table = pdata.splits[split][["pair_id", "interaction_id", "label"]].copy() # get pari info and label
                table.insert(0, "model", name)
                table.insert(1, "seed", int(result["row"]["seed"]))
                table["n_seen"] = n_seen
                # for every view, we add the score of the model on that view
                for view, scores in result["scores"].items(): table[view] = scores
                tables.append(table)

        predictions = pd.concat(tables, ignore_index=True) # concatenate all the models predictions
        predictions.to_csv(path, index=False)
        print(f"saved pred: {len(predictions)} to {path}")
        return predictions