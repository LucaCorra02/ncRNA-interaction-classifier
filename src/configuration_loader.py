import os
import pandas as pd
from metrics import Metrics
from trainer import Trainer, set_seed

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
            d.groupby(["experiment", "config"])[["val_auroc", "test_auroc", "test_auroc_4views", "test_f1"]]
             .agg(["mean", "std"])
             .sort_values(("val_auroc", "mean"), ascending=False)
             .round(4)
        )
