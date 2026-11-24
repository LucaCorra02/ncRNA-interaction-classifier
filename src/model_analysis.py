import ast
import matplotlib.pyplot as plt
import pandas as pd
from metrics import Metrics
from trainer import Trainer, TrainConfig, set_seed
from configuration_loader import config_from_row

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
                "val_test_corr": configs["val_auroc"].corr(configs["test_auroc"]),
            }
        return pd.DataFrame.from_dict(rows, orient="index")


    """
        retrain the run of one row of the log (same configuration, same seed)
        and return its scores on a set of the data
    """
    def retrain_model(self, row, model_cls, pdata, split):
        model_kwargs, cfg = config_from_row(row) # get the params of the model
        seed = int(row["seed"])
        set_seed(seed)
        model = model_cls(pdata.input_dim, **model_kwargs)
        trainer = Trainer(cfg, verbose=False)
        trainer.fit(model, pdata, seed) # train the model
        return trainer.predict_views(model, pdata, split) # get the scores

    """
        plot AUROC and AUPRC curves of the best configuration of each model
    """
    def plot_roc_pr(self, models, pdata, split="test", view="original", seed=None, save_path=None):
        y = pdata.arrays(split)[1] # corresponding labels
        fig, axes = plt.subplots(1, 2, figsize=(12, 5))

        for name, model_cls in models.items():
            runs = self.chosen_runs(name)
            row = runs.iloc[0] if seed is None else runs[runs["seed"] == seed].iloc[0] # get the best config
            scores = self.retrain_model(row, model_cls, pdata, split)[view]

            met = Metrics(y, scores)
            areas = met.ranking_no_thr()
            fpr, tpr = met.curves()["roc"]
            rec, prec = met.curves()["pr"]
            print(f"{name}: seed {row['seed']} | {split} AUROC {areas['auroc']:.4f} (in the log: {row[split + '_auroc']:.4f})")
            axes[0].plot(fpr, tpr, lw=2, label=f"{name}  AUROC={areas['auroc']:.3f}")
            axes[1].plot(rec, prec, lw=2, label=f"{name}  AUPRC={areas['auprc']:.3f}")

        axes[0].plot([0, 1], [0, 1], ls="--", color="gray")
        axes[1].axhline(y.mean(), ls="--", color="gray")
        axes[0].set_xlabel("False Positive Rate", fontsize=13)
        axes[0].set_ylabel("True Positive Rate", fontsize=13)
        axes[1].set_xlabel("Recall", fontsize=13)
        axes[1].set_ylabel("Precision", fontsize=13)
        axes[0].legend(fontsize=11, loc="lower right")
        axes[1].legend(fontsize=11, loc="lower left")
        for ax in axes: ax.grid(True)
        fig.suptitle(f"Chosen configuration of each model, {split} set ({view})")
        plt.tight_layout()

        if save_path is not None:
            plt.savefig(save_path, dpi=150, bbox_inches="tight")
        plt.show()