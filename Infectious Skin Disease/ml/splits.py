"""Step 3: decide which photo goes to train / val / test.

Two ways of splitting, so the eval report can compare them:

  grouped (the honest one, used for every reported number and the app):
    * Label-conflict photos are dropped (find_duplicates.py, strict rule).
    * Folds are assigned to the remaining groups. After that, any group whose
      photos still carry two labels is left out too (in this data: one group,
      the same palms photo filed 4x as Chickenpox and 2x as Measles; its copies
      were stretched, so only the loose group rule linked them).
    * Each duplicate GROUP gets one of 5 folds (StratifiedGroupKFold, so every
      fold has about the same class mix). All copies of a picture share a fold.
    * Run k: test = fold k, val = ~12% of the other groups, train = the rest.
    * Val and test keep ONE copy per picture (so a picture is counted once);
      train keeps every copy (copies act like free augmentation).

  naive (what you get from a plain random split of Dataset_Gabungan):
    * Random 72/8/20 split of all 1,429 photos, copies and conflicts included.
    * Only used to show how much duplicates inflate the score.

Run:  ./py.sh splits.py         (writes the 'fold' column into work/meta.csv)
"""
from __future__ import annotations

import os

import numpy as np
import pandas as pd
from sklearn.model_selection import StratifiedGroupKFold, train_test_split

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, "work")
SEED = 42
N_FOLDS = 5


def one_per_picture(meta: pd.DataFrame, idx: np.ndarray) -> np.ndarray:
    """Keep the first copy of each (group, label) - so a picture counts once."""
    sub = meta.loc[idx]
    return sub.drop_duplicates(["group", "label"]).index.to_numpy()


def usable(meta: pd.DataFrame) -> pd.DataFrame:
    """Photos that may be used: no label conflict, and a single-label group."""
    ok = meta[~meta.conflict]
    return ok[ok.groupby("group").label.transform("nunique") == 1]


def grouped(meta: pd.DataFrame, k: int) -> dict[str, np.ndarray]:
    ok = usable(meta)
    test = ok.index[ok.fold == k].to_numpy()
    rest = ok[ok.fold != k]
    # val: one inner fold (about 1/8 of the remaining groups)
    inner = StratifiedGroupKFold(8, shuffle=True, random_state=SEED + k)
    _, v = next(inner.split(rest, rest.label, rest.group))
    val = rest.index[v].to_numpy()
    train = rest.index[~rest.index.isin(val)].to_numpy()
    return {"train": train, "val": one_per_picture(meta, val), "test": one_per_picture(meta, test)}


def naive(meta: pd.DataFrame) -> dict[str, np.ndarray]:
    idx = meta.index.to_numpy()
    tr, te = train_test_split(idx, test_size=0.2, stratify=meta.label, random_state=SEED)
    tr, va = train_test_split(tr, test_size=0.1, stratify=meta.label[tr], random_state=SEED)
    return {"train": tr, "val": va, "test": te}


def get(meta: pd.DataFrame, split: str) -> dict[str, np.ndarray]:
    """split = 'fold0'..'fold4' or 'naive'."""
    if split == "naive":
        return naive(meta)
    return grouped(meta, int(split.removeprefix("fold")))


def main() -> None:
    path = os.path.join(WORK, "meta.csv")
    meta = pd.read_csv(path)
    meta["fold"] = -1
    ok = meta[~meta.conflict]
    sgkf = StratifiedGroupKFold(N_FOLDS, shuffle=True, random_state=SEED)
    for k, (_, te) in enumerate(sgkf.split(ok, ok.label, ok.group)):
        meta.loc[ok.index[te], "fold"] = k
    meta.to_csv(path, index=False)

    for name in [f"fold{k}" for k in range(N_FOLDS)] + ["naive"]:
        sp = get(meta, name)
        counts = {s: len(v) for s, v in sp.items()}
        tr_groups = set(meta.group[sp["train"]])
        leak = np.mean([g in tr_groups for g in meta.group[sp["test"]]])
        test_mix = meta.label[sp["test"]].value_counts().reindex(sorted(meta.label.unique())).tolist()
        print(f"{name:6s} {counts}  test classes {test_mix}  test photos with a copy in train: {leak:.0%}")


if __name__ == "__main__":
    main()
