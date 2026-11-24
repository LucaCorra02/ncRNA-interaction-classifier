import ast
import matplotlib.pyplot as plt
import pandas as pd
from metrics import Metrics
from trainer import Trainer, TrainConfig, set_seed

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