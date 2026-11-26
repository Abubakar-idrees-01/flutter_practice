# Licences of the training data

Checked on 2026-11-27.

| Source | Classes used | Licence | Can we sell an app trained on it? |
| --- | --- | --- | --- |
| Grocery Store Dataset (Klasson et al., 2019) — github.com/marcusklasson/GroceryStoreDataset | 81 → 42 (fruit, vegetables, dairy & drinks) | **MIT** — Copyright (c) 2019 Marcus Klasson | Yes, keep the copyright notice in the app's About screen |
| Freiburg Groceries Dataset (Jund et al., 2016) — github.com/PhilJd/freiburg_groceries_dataset | 23 (pantry items) | **None published** → all rights reserved by default | Not safely. For study only. Replace with our own photos, or ask the authors |

## What this means in practice

1. Studying, coursework, portfolio, a private repo: fine.
2. Putting the app on the Play Store: either
   - retrain without the 23 Freiburg classes (`./py.sh prepare_data.py --drop-source freiburg`, then train again), or
   - collect our own photos for those classes (better — local Pakistani brands), or
   - email the Freiburg authors for written permission.
3. The `samples/` folder holds a few dataset photos for testing. The repo is
   private; do not make it public with those Freiburg photos inside.

## Citations

- M. Klasson, C. Zhang, H. Kjellström. *A Hierarchical Grocery Store Image Dataset with Visual and Semantic Labels.* WACV 2019.
- P. Jund, N. Abdo, A. Eitel, W. Burgard. *The Freiburg Groceries Dataset.* arXiv:1611.05799, 2016.
