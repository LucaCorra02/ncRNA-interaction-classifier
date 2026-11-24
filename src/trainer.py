import copy
import math
import random
import time
from dataclasses import asdict, dataclass

import numpy as np
import torch
import torch.nn as nn
from sklearn.metrics import roc_auc_score

def set_seed(seed):
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    torch.cuda.manual_seed_all(seed)

@dataclass
class TrainConfig:
    batch_size: int = 512
    epochs: int = 50
    learning_rate: float = 5e-4
    weight_decay: float = 1e-2
    warmup_epochs: int = 4
    min_lr: float = 5e-5
    patience: int = 10
    min_epochs: int = 20
    balanced_batches: bool = False

    def return_dict(self):
        return asdict(self)

    """
        return a TrainConfig object from a dictionary of values
    """
    @classmethod
    def from_dict(cls, values):
        cfg = cls()
        for key, value in values.items():
            setattr(cfg, key, value)
        return cfg


def lr_lambda_for(cfg):
    """Learning-rate multiplier per epoch: linear warmup, then cosine down to cfg.min_lr."""
    def factor(epoch):
        if epoch < cfg.warmup_epochs:
            return (epoch + 1) / cfg.warmup_epochs
        t = (epoch - cfg.warmup_epochs) / max(1, cfg.epochs - cfg.warmup_epochs)
        floor = cfg.min_lr / cfg.learning_rate
        return floor + (1 - floor) * 0.5 * (1 + math.cos(math.pi * t))
    return factor

class Trainer:

    """
        Given a valid configuration a device, it return a global train function
    """
    def __init__(self, cfg=None, device=None, verbose=True):
        self.cfg = cfg or TrainConfig()
        self.device = device or ("cuda" if torch.cuda.is_available() else "cpu")
        self.verbose = verbose

    """
        Input:
            - model: a PyTorch model (MLPBase)
            - pdata: a PairData object
            - cfg: a TrainConfig object
            - seed: an integer for reproducibility
            - verbose: if True, print training progress
        Output:
            - history: a dictionary containing training and validation metrics for each epoch
            - best_model: a dictionary containing the best model state and the corresponding epoch
    """
    def fit(self, model, pdata, seed):
        model = model.to(self.device) # load model to gpu
        train_loader = pdata.loader("train", batch_size=self.cfg.batch_size, seed=seed, balanced=self.cfg.balanced_batches)
        ris = pdata.arrays("val")
        X_val,  y_val= ris[0], ris[1]
        X_val_t = torch.from_numpy(X_val).to(self.device) # embeddings of validation set
        y_val_t = torch.from_numpy(y_val).to(self.device) # labels of validation set

        optimizer = torch.optim.AdamW(model.parameters(), lr=self.cfg.learning_rate, weight_decay=self.cfg.weight_decay)
        scheduler = torch.optim.lr_scheduler.LambdaLR(optimizer, lr_lambda=lr_lambda_for(self.cfg))
        criterion = nn.BCEWithLogitsLoss()

        history = {"train_loss": [], "val_loss": [], "val_auroc": []}
        best_auroc, best_epoch, best_state, bad_epochs = -1.0, 0, None, 0
        t0 = time.time()
        for epoch in range(self.cfg.epochs):
            model.train()
            total, n_seen = 0.0, 0
            for xb, yb in train_loader: # each batch contains BATCH_SIZE samples (512, 2560)
                xb, yb = xb.to(self.device), yb.to(self.device)
                optimizer.zero_grad() # reset the gradients of the model parameters to zero, otherwise they would accumulate
                loss = criterion(model(xb), yb) # forward + loss computation
                loss.backward() # compute the gradients
                optimizer.step() # update the weights
                total += loss.item() * len(yb)
                n_seen += len(yb)
            lr_now = optimizer.param_groups[0]["lr"]
            scheduler.step() # learning rate is updated at the end of the epoch

            model.eval()
            with torch.no_grad():
                val_logits = model(X_val_t)
                val_loss = criterion(val_logits, y_val_t).item()
            val_auroc = roc_auc_score(y_val, torch.sigmoid(val_logits).cpu().numpy())
            history["train_loss"].append(total / n_seen)
            history["val_loss"].append(val_loss)
            history["val_auroc"].append(val_auroc)
            if self.verbose:
                print(
                    f"Epoch {epoch + 1:2d}  train loss {total / n_seen:.4f}  val loss {val_loss:.4f} "
                    f"val AUROC {val_auroc:.4f}  lr {lr_now:.1e}"
                )

            if val_auroc > best_auroc:
                best_auroc, best_epoch, bad_epochs = val_auroc, epoch + 1, 0
                best_state = copy.deepcopy(model.state_dict())
            else:
                bad_epochs += 1
                if bad_epochs >= self.cfg.patience and epoch + 1 >= self.cfg.min_epochs:
                    print("Early stopping")
                    break

        model.load_state_dict(best_state) # keep the best epoch
        best = {
            "val_auroc": float(best_auroc), "epoch": best_epoch,
            "epochs_run": epoch + 1, "seconds": round(time.time() - t0, 1)
        }
        return history, best

    """
        Given an embedding matrix X reuturn the model prediction for every RNA couple
    """
    def predict(self, model, X, batch_size=2048):
        model.eval()
        out = []
        with torch.no_grad():
            for i in range(0, len(X), batch_size): # work in batches
                xb = torch.from_numpy(X[i:i + batch_size]).to(self.device)
                out.append(torch.sigmoid(model(xb)).cpu().numpy()) # inferance phase
        return np.concatenate(out)

    """
        Scores of every view of a split, plus their mean: {"original": ..., ..., "mean_4_views": ...}
    """
    def predict_views(self, model, pdata, split):
        scores = {v: self.predict(model, pdata.arrays(split, views=(v,))[0]) for v in pdata.VIEWS}
        scores["mean_4_views"] = np.mean([scores[v] for v in pdata.VIEWS], axis=0)
        return scores