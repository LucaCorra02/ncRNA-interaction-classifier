import os
import pickle
from itertools import product
import numpy as np
import pandas as pd
import torch
from sklearn.preprocessing import StandardScaler
from torch.utils.data import DataLoader, TensorDataset

class BalancedBatches:
    def __init__(self, labels, batch_size, seed):
        self.pos = np.where(labels == 1)[0]
        self.neg = np.where(labels == 0)[0]
        self.half = batch_size // 2
        self.rng = np.random.default_rng(seed)

    def __len__(self):
        return len(self.neg) // self.half

    def __iter__(self):
        neg = self.rng.permutation(self.neg)
        for i in range(len(self)):
            pos = self.rng.choice(self.pos, self.half, replace=True)
            yield np.concatenate([pos, neg[i * self.half:(i + 1) * self.half]]).tolist()

class PairData:
    VIEWS = {"original": (False, False), "swapped": (True, False),      # name -> (swap x/y, reverse)
             "reversed": (False, True), "swapped_reversed": (True, True)}

    def __init__(self, pairs_path, emb_path, train_views=tuple(VIEWS)):
        assert pairs_path.endswith(".csv") and os.path.exists(pairs_path), f"{pairs_path} not found"
        assert emb_path.endswith(".pkl") and os.path.exists(emb_path), f"{emb_path} not found"
        unknown = [v for v in train_views if v not in self.VIEWS]
        assert len(unknown)==0, f"unknown views {unknown}: choose among {list(self.VIEWS)}"

        df = pd.read_csv(pairs_path) # read pairs.csv
        with open(emb_path, "rb") as f:
            emb = pickle.load(f)
        splits = {
            "train": df[df["split"] == "train"].reset_index(drop=True),
            "val": df[df["split"] == "val"].reset_index(drop=True),
            "test": df[df["split"] == "test"].reset_index(drop=True)
        }
        self.train_views = tuple(train_views) # views for data augmentation
        self.df = df
        self.emb = emb
        self.splits = splits
        self._check_embeddings() # check the integrity of the embeddings
        self._cache = {}
        X_train, _ = self._raw("train", self.train_views)
        self.scaler = StandardScaler().fit(X_train) # normalize features with mean=0, std=1 based on training data

    """
        Length of a pair vector = 2 x embedding size (2560 RNA-FM, 3072 biRNA-BERT).
        The models will be built with it, so the code works for both backbones.
    """
    @property
    def input_dim(self):
        emb_dim = len(next(iter(self.emb.values())))
        return emb_dim * 2

    """
        Pairs and positives per split, and training rows after augmentation (for a quick check).
    """
    def summary(self):
        recap = {}
        for s, df in self.splits.items():
            recap[s] = {"pairs": int(len(df)), "positives": int(df["label"].sum())}
            if s == "train":
                recap[s].update({"rows": int(len(df) * len(self.train_views))})
        return recap

    """
      Every sequence of the pairs AND its reversed copy s[::-1] must be a key of the
      embeddings; otherwise raise an error that says how many are missing.
    """
    def _check_embeddings(self):
        all_seqs = pd.unique(pd.concat([self.df["RNA_sequence_x"], self.df["RNA_sequence_y"]]))
        missing = [s for s in all_seqs if s not in self.emb or s[::-1] not in self.emb]
        #print("Unique sequences:", len(all_seqs), "  missing (forward or reversed):", len(missing))
        assert len(missing) == 0, "some sequences have no embedding, check notebook 2"

    """
        return a matrix where each row is emb[x] + emb[y] for a pair (x, y) in the split, for one view.
    """
    def _view(self, split, view):
        if (split, view) in self._cache: return self._cache[(split, view)]

        def pair_features(d, table, swap=False, rev=False):
            xs, ys = d["RNA_sequence_x"], d["RNA_sequence_y"] # the two columns of sequences
            if swap:
                xs, ys = ys, xs # swap x and y
            if rev:
                xs, ys = xs.str[::-1], ys.str[::-1] # reverse sequences
            return np.stack([np.concatenate([table[a], table[b]]) for a, b in zip(xs, ys)]).astype(np.float32)

        swap, rev = self.VIEWS[view]
        selected = self.splits[split]
        final_matrix = pair_features(selected, self.emb, swap, rev)
        self._cache[(split, view)] = final_matrix
        return final_matrix

    """
        For a specific split, return a tuple (X,y) where X is a view matrix and y is the labels vector.
        views can contains one or more view names
    """
    def _raw(self, split, views):
        x = np.concatenate([self._view(split, v) for v in views], axis=0)
        y = np.tile(self.splits[split]["label"], len(views)).astype(np.float32)
        return x, y

    """
        for a specific split value return the scaled features and the labels vector.
        if views is None, for training are all the 4, for val/test (no agumentation)
    """
    def arrays(self, split, views=None):
        if views is None:
            if split == "train":
                views = self.train_views
            else:
                views = ("original",)
        X, y = self._raw(split, views)
        X_scal = self.scaler.transform(X).astype(np.float32)
        return X_scal, y

    """
        return for each pair of the split how many of its RNA couple appear in the training pairs (0, 1 or 2)
    """
    def n_seen(self, split):
        tr = self.splits["train"]
        train_seqs = set(tr["RNA_sequence_x"]) | set(tr["RNA_sequence_y"]) # all training sequence
        d = self.splits[split]
        raw_metrics = (d["RNA_sequence_x"].isin(train_seqs).astype(int)
                + d["RNA_sequence_y"].isin(train_seqs).astype(int)).to_numpy()

        unique, counts = np.unique(raw_metrics, return_counts=True)
        metrics = dict(zip(unique, counts))
        df_m = pd.DataFrame(metrics.items(), columns=["Category", f"pair both in train and {split}"])
        total = df_m[f"pair both in train and {split}"].sum()
        df_m.insert(len(df_m)-1, "Perc", (df_m[f"pair both in train and {split}"] / total) * 100)

        return raw_metrics, df_m

    """
        return a DataLoader:
        - for training is a shuffled DataLoader with balanced batches if balanced=True
        - for val/test is a DataLoader with fixed order, so the score will line up with self.splits[split]
    """
    def loader(self, split, batch_size=512, seed=42, views=None, balanced=False):
        x, y = self.arrays(split, views)
        dataset = TensorDataset(torch.from_numpy(x), torch.from_numpy(y)) # create a dataset from the arrays
        if split != "train":
            return DataLoader(dataset, batch_size=batch_size, shuffle=False)
        if balanced:
            return DataLoader(dataset, batch_sampler=BalancedBatches(y, batch_size, seed))
        return DataLoader(dataset, batch_size=batch_size, shuffle=True, drop_last=True,
                          generator=torch.Generator().manual_seed(seed))


# TODO: Add kmer baseline
KMER_INDEX = {k: {"".join(p): i for i, p in enumerate(product("ACGU", repeat=k))} for k in (3, 4)}

"""
    Frequencies of the 3-mers and 4-mers of a sequence (64 + 256 = 320 numbers)
"""
def kmer_vector(seq):
    parts = []
    for k, idx in KMER_INDEX.items():
        v = np.zeros(len(idx), dtype=np.float32)
        for i in range(len(seq) - k + 1):
            j = idx.get(seq[i:i + k])
            if j is not None:
                v[j] += 1
        parts.append(v / max(v.sum(), 1))
    return np.concatenate(parts)

"""
    {sequence: k-mer vector} for every sequence of the pairs and its reversed copy:
    the same format as the embedding pickles, so PairData can use it as a backbone
"""
def kmer_table(pairs_path):
    df = pd.read_csv(pairs_path)
    seqs = pd.unique(pd.concat([df["RNA_sequence_x"], df["RNA_sequence_y"]]))
    return {s: kmer_vector(s) for seq in seqs for s in (seq, seq[::-1])}