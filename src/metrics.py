import numpy as np
import pandas as pd
from sklearn.metrics import (accuracy_score, balanced_accuracy_score, precision_score, recall_score,
                             f1_score, matthews_corrcoef, roc_auc_score, average_precision_score,
                             confusion_matrix, roc_curve, precision_recall_curve)


"""
    Recive the true label and the prediction of the model (but not the model itself)
    and return a dictionary with the metrics of the model
"""
class Metrics:

    def __init__(self, y_true, scores):
        assert len(y_true) == len(scores)
        self.y = np.asarray(y_true).astype(int)
        self.scores = np.asarray(scores, dtype=float)
        assert set(self.y) | {0,1} == {0,1}


    """
        Average the scores of the rows with the same key (e.g. interaction_id):
        a new Metrics with one row per key
    """
    @classmethod
    def by_key(cls, y_true, scores, keys):
        d = pd.DataFrame({
            "y": np.asarray(y_true), "score": np.asarray(scores, dtype=float),
            "key": np.asarray(keys)
        })
        g = d.groupby("key").agg(y=("y", "first"), score=("score", "mean")) # create a row for each key with avg 
        return cls(g["y"], g["score"])

    """
        Threshold that maximises TPR - FPR.
        To be computed on the VALIDATION scores
    """
    @staticmethod
    def youden_threshold(y_true, scores):
        fpr, tpr, t = roc_curve(y_true, scores)
        return float(t[np.argmax(tpr - fpr)])

    """
        Return threshold-free metrics: {"auroc", "auprc"}
    """
    def ranking_no_thr(self):
        return {
            "auroc": roc_auc_score(self.y, self.scores), # recive the probabilities not the logits
            "auprc": average_precision_score(self.y, self.scores)
        }

    """
        Metrics of the 0/1 predictions scores >= thr:
        {"accuracy", "balanced_accuracy", "precision", "recall", "f1", "mcc"}
    """
    def ranking_with_thr(self, thr=0.5):
        pred = (self.scores >= thr).astype(int)
        return {
            "accuracy": accuracy_score(self.y, pred),
            "balanced_accuracy": balanced_accuracy_score(self.y, pred),
            "precision": precision_score(self.y, pred, zero_division=0),
            "recall": recall_score(self.y, pred, zero_division=0),
            "f1": f1_score(self.y, pred, zero_division=0),
            "mcc": matthews_corrcoef(self.y, pred)
        }

    """
        return a single dict with all the metrics
    """
    def all_metrics(self, thr=0.5):
        return {
            "n": len(self.y), "positives": int(self.y.sum()), "threshold": float(thr),
            **self.ranking_no_thr(), **self.ranking_with_thr(thr)
        }

    """
        Return a 2 times 2 confusion matrix
    """
    def confusion(self, thr=0.5, normalize=None):
        pred = (self.scores >= thr).astype(int)
        return  confusion_matrix(self.y, pred, normalize=normalize)

    def curves(self):
        """Points of the ROC and PR curves, for the plots."""
        fpr, tpr, _ = roc_curve(self.y, self.scores)
        prec, rec, _ = precision_recall_curve(self.y, self.scores)
        return {"roc": (fpr, tpr), "pr": (rec, prec)}

    """
        Confidence interval of a ranking metric, by resampling the pairs
    """
    def bootstrap_ci(self, metric="auroc", n_boot=1000, level=0.95, seed=0):
        f = self.ranking_no_thr()[metric]
        rng = np.random.default_rng(seed)
        n, values = len(self.y), []
        for _ in range(n_boot):
            idx = rng.integers(0, n, n) # n indices drawn with replacement
            if len(np.unique(self.y[idx])) < 2: # one class only: metric not defined
                continue
            boot_m = type(self)(self.y[idx], self.scores[idx])
            values.append(boot_m.ranking_no_thr()[metric])
        alpha = (1 - level) / 2
        low, high = np.percentile(values, [100 * alpha, 100 * (1 - alpha)])
        return float(low), float(high)

    """
        One row per group (e.g. number of RNAs seen in training): pairs, positives, auroc
        usefull for overlap sequence in train/val/test
    """
    def by_group(self, groups):
        groups = np.asarray(groups)
        rows = []
        for g in np.unique(groups):
            mask = groups == g
            y, s = self.y[mask], self.scores[mask]
            auroc = roc_auc_score(y, s) if len(np.unique(y)) == 2 else np.nan
            rows.append({"group": g, "pairs": int(mask.sum()), "positives": int(y.sum()), "auroc": auroc})
        return pd.DataFrame(rows).set_index("group").sort_index(ascending=False)