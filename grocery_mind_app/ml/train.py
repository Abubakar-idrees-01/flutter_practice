"""Step 2: train the GroceryMind image model (CPU friendly).

Model: MobileNetV3-Large pre-trained on ImageNet (it already "knows" shapes,
colours and textures) + a new last layer for our 65 classes.

Two stages (transfer learning):
  A. "head"      - backbone frozen, only the new last layer learns.  Fast.
  B. "fine-tune" - the top part of the backbone also learns, with a small
                   learning rate, so it adapts to groceries.

Splits (--split):
  random   - the dataset's own 70/20/10 split (the main model, used by the app).
  official - the "new shop visit" test: Klasson photos use the authors' official
             split, where test photos were taken on different visits from
             training photos. Freiburg photos keep the random split. Only used
             to measure how well the model generalises (see evaluate.py).

Run:  ../.venv/bin/python train.py --split random --name main
"""
from __future__ import annotations

import argparse
import json
import os
import time

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "2")

import keras  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
import tensorflow as tf  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")
SIZE = 224
SEED = 42


def split_indices(meta: pd.DataFrame, mode: str) -> dict[str, np.ndarray]:
    if mode == "random":
        return {s: meta.index[meta.split == s].to_numpy() for s in ("train", "val", "test")}
    # official: Klasson by its original split, Freiburg by the random one.
    k = meta.source == "klasson"
    out = {}
    for s in ("train", "val", "test"):
        out[s] = meta.index[(k & (meta.orig_split == s)) | (~k & (meta.split == s))].to_numpy()
    return out


def augmenter() -> keras.Sequential:
    return keras.Sequential(
        [
            keras.layers.RandomFlip("horizontal"),
            keras.layers.RandomRotation(0.06, fill_mode="reflect"),
            keras.layers.RandomZoom(height_factor=(-0.3, 0.05), fill_mode="reflect"),
            keras.layers.RandomTranslation(0.08, 0.08, fill_mode="reflect"),
            keras.layers.RandomBrightness(0.2, value_range=(0, 255)),
            keras.layers.RandomContrast(0.25),
        ],
        name="augment",
    )


def make_ds(x: np.ndarray, y: np.ndarray, idx: np.ndarray, n_cls: int, batch: int, train: bool):
    def fetch(i):
        return x[i], y[i]

    ds = tf.data.Dataset.from_tensor_slices(idx)
    if train:
        ds = ds.shuffle(len(idx), seed=SEED, reshuffle_each_iteration=True)
    ds = ds.batch(batch)
    ds = ds.map(
        lambda i: tf.numpy_function(fetch, [i], (tf.uint8, tf.int64)),
        num_parallel_calls=tf.data.AUTOTUNE,
    )

    aug = augmenter()

    def finish(img, lab):
        img = tf.cast(tf.ensure_shape(img, (None, SIZE, SIZE, 3)), tf.float32)
        if train:
            img = tf.clip_by_value(aug(img, training=True), 0.0, 255.0)
        lab = tf.one_hot(tf.ensure_shape(lab, (None,)), n_cls)
        return img, lab

    return ds.map(finish, num_parallel_calls=tf.data.AUTOTUNE).prefetch(2)


def build_model(n_cls: int) -> tuple[keras.Model, keras.Model]:
    base = keras.applications.MobileNetV3Large(
        input_shape=(SIZE, SIZE, 3),
        include_top=False,
        weights="imagenet",
        pooling="avg",
        include_preprocessing=True,  # model takes raw 0..255 RGB pixels
        minimalistic=False,
    )
    base.trainable = False
    inp = keras.Input((SIZE, SIZE, 3), name="image")
    feat = base(inp, training=False)  # BatchNorm always in inference mode
    feat = keras.layers.Dropout(0.3, name="dropout")(feat)
    out = keras.layers.Dense(n_cls, activation="softmax", name="probs")(feat)
    return keras.Model(inp, out, name="grocerymind"), base


def class_weights(y: np.ndarray, n_cls: int) -> dict[int, float]:
    counts = np.bincount(y, minlength=n_cls).astype(float)
    w = np.sqrt(np.median(counts) / np.maximum(counts, 1))  # soft re-balancing
    return {i: float(w[i]) for i in range(n_cls)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--split", choices=["random", "official"], default="random")
    ap.add_argument("--name", default="main")
    ap.add_argument("--head-epochs", type=int, default=6)
    ap.add_argument("--ft-epochs", type=int, default=12)
    ap.add_argument("--unfreeze-from", default="expanded_conv_10",
                    help="first backbone layer-name prefix that is fine-tuned")
    ap.add_argument("--batch", type=int, default=32)
    ap.add_argument("--limit", type=int, default=0, help="debug: use only N train images")
    args = ap.parse_args()

    keras.utils.set_random_seed(SEED)
    tf.config.threading.set_intra_op_parallelism_threads(os.cpu_count())

    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    labels = [l for l in open(os.path.join(ART, "labels.txt")).read().splitlines() if l]
    n_cls = len(labels)
    x = np.load(os.path.join(WORK, "images_224.npy"))
    y = meta.label_id.to_numpy(np.int64)
    sp = split_indices(meta, args.split)
    if args.limit:
        sp["train"] = np.random.default_rng(SEED).permutation(sp["train"])[: args.limit]
        sp["val"] = sp["val"][: args.limit // 3]
    print({k: len(v) for k, v in sp.items()})

    run_dir = os.path.join(WORK, "runs", args.name)
    os.makedirs(run_dir, exist_ok=True)
    tr = make_ds(x, y, sp["train"], n_cls, args.batch, train=True)
    va = make_ds(x, y, sp["val"], n_cls, 64, train=False)
    cw = class_weights(y[sp["train"]], n_cls)

    model, base = build_model(n_cls)
    loss = keras.losses.CategoricalCrossentropy(label_smoothing=0.05)
    metrics = ["accuracy", keras.metrics.TopKCategoricalAccuracy(3, name="top3")]
    ckpt = os.path.join(run_dir, "best.keras")
    log_path = os.path.join(run_dir, "history.csv")

    def callbacks(append: bool, best: float | None = None):
        return [
            keras.callbacks.ModelCheckpoint(ckpt, monitor="val_accuracy", save_best_only=True,
                                            initial_value_threshold=best),
            keras.callbacks.CSVLogger(log_path, append=append),
            keras.callbacks.EarlyStopping(monitor="val_accuracy", patience=4, restore_best_weights=True),
        ]

    t0 = time.time()
    # Stage A: head only.
    model.compile(optimizer=keras.optimizers.Adam(2e-3), loss=loss, metrics=metrics)
    hist = model.fit(tr, validation_data=va, epochs=args.head_epochs, class_weight=cw,
                     callbacks=callbacks(False), verbose=2)
    best_head = max(hist.history["val_accuracy"])
    t_head = time.time() - t0

    # Stage B: fine-tune the top of the backbone (BatchNorm layers stay frozen).
    base.trainable = True
    unfreeze = False
    for layer in base.layers:
        if layer.name.startswith(args.unfreeze_from):
            unfreeze = True
        layer.trainable = unfreeze and not isinstance(layer, keras.layers.BatchNormalization)
    n_train = sum(int(np.prod(w.shape)) for w in model.trainable_weights)
    print(f"fine-tuning {n_train:,} weights")
    steps = args.ft_epochs * int(np.ceil(len(sp["train"]) / args.batch))
    lr = keras.optimizers.schedules.CosineDecay(3e-4, steps, alpha=0.05)
    model.compile(optimizer=keras.optimizers.Adam(lr), loss=loss, metrics=metrics)
    model.fit(tr, validation_data=va, epochs=args.head_epochs + args.ft_epochs,
              initial_epoch=args.head_epochs, class_weight=cw,
              callbacks=callbacks(True, best_head), verbose=2)

    model = keras.models.load_model(ckpt)
    res = model.evaluate(va, verbose=0, return_dict=True)
    info = {
        "name": args.name,
        "split": args.split,
        "train_images": int(len(sp["train"])),
        "val_images": int(len(sp["val"])),
        "head_epochs": args.head_epochs,
        "ft_epochs": args.ft_epochs,
        "unfreeze_from": args.unfreeze_from,
        "minutes_total": round((time.time() - t0) / 60, 1),
        "minutes_head": round(t_head / 60, 1),
        "best_val": {k: round(float(v), 4) for k, v in res.items()},
    }
    with open(os.path.join(run_dir, "train_info.json"), "w") as f:
        json.dump(info, f, indent=2)
    print(json.dumps(info, indent=2))


if __name__ == "__main__":
    main()
