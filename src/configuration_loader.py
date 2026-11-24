import os
import pandas as pd
from metrics import Metrics
from trainer import Trainer, set_seed, TrainConfig
from dataclasses import asdict
from IPython.display import display
import ast

class ModelLog:
    """
        Given a path, it append one row to the log file,
        these row represent the metrics of the model trained with a specific configuration
    """
    def __init__(self, path):
        self.path = path
        if os.path.exists(path):
            self.df = pd.read_csv(path) # read old experiment log
        else:
            self.df = pd.DataFrame() # empty dataframe to store the metrics of the new experiment

    """
        given an experiment name, a configuration and a seed,
        it return True if the model has already been trained and logged
    """
    def is_done(self, experiment, config, seed):
        if self.df.empty:
            return False
        mask = (
            (self.df["experiment"] == experiment) & # condense row bollean in and
            (self.df["config"] == config) &
            (self.df["seed"] == seed)
        )
        return bool(mask.any()) # return True if any row matches the experiment, config, and seed

    """
        given a dictionary as row, it append it to the log file
    """
    def add(self, row):
        self.df = pd.concat([self.df, pd.DataFrame([row])], ignore_index=True) # concatenate the new row to the old dataframe
        folder = os.path.dirname(self.path)
        if folder:
            os.makedirs(folder, exist_ok=True) # create the folder if it does not exist
        self.df.to_csv(self.path, index=False) # save the dataframe to the log file

    """
        given an experiment name, it return a summary of the metrics of the models trained with different configurations
    """
    def summary(self, experiment=None):
        d = self.df if experiment is None else self.df[self.df["experiment"] == experiment]
        return (
            d.groupby(["experiment", "config"])[["val_auroc", "val_auprc", "test_auroc", "test_auprc", "test_auroc_4views", "test_auprc_4views", "test_f1"]]
             .agg(["mean", "std"])
             .sort_values(("val_auroc", "mean"), ascending=False)
             .round(4)
        )

"""
    Given:
    - A logger object (ModelLog)
    - An experiment name (str)
    - A configuration of TrainConfig object
    - A model class
    - A dictionary of model parameters
    - A data loader (PairData)
    - A TrainConfig object
    - A list of seeds (int)
    It train the model and return a dictionary with the metrics of the model
"""

def run_config(log, experiment, config, model_cls, model_kwargs, pdata, cfg, seeds):
    trainer = Trainer(cfg, verbose=False) # create a trainer object with the given configuration
    y_val = pdata.arrays("val")[1] # lable of validation set
    y_test = pdata.arrays("test")[1]

    for seed in seeds:
        if log.is_done(experiment, config, seed): # skip if the model with cfg and seed has already been trained and logged
            print(f"[SKIP] {config} | seed {seed}")
            continue

        # Train model
        set_seed(seed)
        model = model_cls(pdata.input_dim, **model_kwargs) # input dim and model parameters (from dict to 1D list)
        history, best = trainer.fit(model, pdata, seed)

        # Predict on validation and test sets with the best model
        val_preds = trainer.predict_views(model, pdata, "val")
        test_preds = trainer.predict_views(model, pdata, "test")

        # Compute metrics on validation and test sets
        thr = Metrics.youden_threshold(y_val, val_preds["original"]) # compute on validation set
        m_val = Metrics(y_val, val_preds["original"]).ranking_no_thr()
        m_test = Metrics(y_test, test_preds["original"]).all_metrics(thr)
        m_test_mean = Metrics(y_test, test_preds["mean_4_views"]).ranking_no_thr()

        # Save on log csv file
        row = {
            "experiment": experiment,
            "config": config,
            "seed": seed,
            "model": model_cls.__name__,
            "params": sum(p.numel() for p in model.parameters()),
            "model_kwargs": str(model_kwargs), # dictionary of model parameters
            "train_cfg": str(asdict(cfg)),     # all training configuration parameters
            "train_views": len(pdata.train_views), # number of views used for data augmentation
            "best_epoch": best["epoch"],
            "val_auroc": m_val["auroc"],
            "val_auprc": m_val["auprc"],
            "test_auroc": m_test["auroc"],
            "test_auprc": m_test["auprc"],
            "test_f1": m_test["f1"],
            "test_mcc": m_test["mcc"],
            "test_auroc_4views": m_test_mean["auroc"],
            "test_auprc_4views": m_test_mean["auprc"],
        }
        # add a column for each model parameter and training configuration parameter to the row dictionary
        for name, value in model_kwargs.items():
            row["m_" + name] = value

        for name, value in asdict(cfg).items():
            row["t_" + name] = value

        log.add(row)
        print(f"[DONE] {config} | seed {seed} -> val_auroc: {row['val_auroc']:.4f} | test_auroc: {row['test_auroc']:.4f}")

"""
    return the best configuration for a given experiment based on the highest mean validation AUROC
"""
def choose_best_config(log, experiment_name):
    d = log.df[log.df["experiment"] == experiment_name]
    table = d.groupby("config")[["val_auroc", "val_auprc", "test_auroc", "test_auprc"]].agg(["mean", "std"])
    table = table.sort_values(("val_auroc", "mean"), ascending=False) # auroc mean over seeds
    display(table.round(4))

    best = table.index[0]
    print(f"chosen (highest mean val AUROC): {best}")
    return d[d["config"] == best].iloc[0]

"""
    givem model parameters and training configuration return a str of join dict
"""
def config_name(model_kwargs, cfg):
    return str(model_kwargs) + str(cfg.return_dict())

"""
    rebuild model parameters and training configuration from a row of the log
"""
def config_from_row(row):
    model_kwargs = ast.literal_eval(row["model_kwargs"])
    cfg = TrainConfig.from_dict(ast.literal_eval(row["train_cfg"]))
    return model_kwargs, cfg