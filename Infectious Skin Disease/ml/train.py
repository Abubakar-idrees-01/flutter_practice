"""Step 4: train the SkinSight image model (CPU friendly, ~10 min a run).

Model: MobileNetV3-Large pre-trained on ImageNet (it already "knows" edges,
colours and textures) + a new last layer for our 4 classes.

Two stages (transfer learning):
  A. "head"      - backbone frozen, only the new last layer learns.
  B. "fine-tune" - the top part of the backbone also learns, with a small
                   learning rate, so it adapts to skin photos.

Splits (--split, see splits.py):
  fold0..fold4 - duplicate-aware cross-validation; fold0 is the app's model.
  naive        - plain random photo split (copies leak); only for comparison.

Run:  ./py.sh train.py --split fold0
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

import splits  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")
SIZE = 224
SEED = 42


def augmenter() -> keras.Sequential:
    # A rash has no "up", so any rotation/flip is fine. No hue shifts:
    # redness is part of what the model must see.
    return keras.Sequential(
        [
            keras.layers.RandomFlip("horizontal_and_vertical"),
            keras.layers.RandomRotation(0.5, fill_mode="reflect"),
            keras.layers.RandomZoom(height_factor=(-0.3, 0.1), fill_mode="reflect"),
            keras.layers.RandomTranslation(0.1, 0.1, fill_mode="reflect"),
            keras.layers.RandomBrightness(0.2, value_range=(0, 255)),
            keras.layers.RandomContrast(0.2),
        ],
        name="augment",
    )


def make_ds(x, y, idx, n_cls, batch, train):
    ds = tf.data.Dataset.from_tensor_slices((x[idx], y[idx]))
    if train:
        ds = ds.shuffle(len(idx), seed=SEED, reshuffle_each_iteration=True)
    ds = ds.batch(batch)
    aug = augmenter()

    def finish(img, lab):
        img = tf.cast(img, tf.float32)
        if train:
            img = tf.clip_by_value(aug(img, training=True), 0.0, 255.0)
        return img, tf.one_hot(lab, n_cls)

    return ds.map(finish, num_parallel_calls=tf.data.AUTOTUNE).prefetch(2)


def build_model(n_cls: int):
    base = keras.applications.MobileNetV3Large(
        input_shape=(SIZE, SIZE, 3), include_top=False, weights="imagenet",
        pooling="avg", include_preprocessing=True)  # model takes raw 0..255 RGB
    base.trainable = False
    inp = keras.Input((SIZE, SIZE, 3), name="image")
    feat = base(inp, training=False)  # BatchNorm always in inference mode
    feat = keras.layers.Dropout(0.4, name="dropout")(feat)
    out = keras.layers.Dense(n_cls, activation="softmax", name="probs")(feat)
    return keras.Model(inp, out, name="skinsight"), base


def class_weights(y: np.ndarray, n_cls: int) -> dict[int, float]:
    counts = np.bincount(y, minlength=n_cls).astype(float)
    w = np.median(counts) / np.maximum(counts, 1)  # rare classes count more
    return {i: float(w[i]) for i in range(n_cls)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--split", default="fold0")
    ap.add_argument("--head-epochs", type=int, default=8)
    ap.add_argument("--ft-epochs", type=int, default=15)
    ap.add_argument("--unfreeze-from", default="expanded_conv_10",
                    help="first backbone layer-name prefix that is fine-tuned")
    ap.add_argument("--batch", type=int, default=32)
    args = ap.parse_args()

    keras.utils.set_random_seed(SEED)
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    labels = [l for l in open(os.path.join(ART, "labels.txt")).read().splitlines() if l]
    n_cls = len(labels)
    x = np.load(os.path.join(WORK, "images_224.npy"))
    y = meta.label_id.to_numpy(np.int64)
    sp = splits.get(meta, args.split)
    print({k: len(v) for k, v in sp.items()})

    run_dir = os.path.join(WORK, "runs", args.split)
    os.makedirs(run_dir, exist_ok=True)
    tr = make_ds(x, y, sp["train"], n_cls, args.batch, train=True)
    va = make_ds(x, y, sp["val"], n_cls, 64, train=False)
    cw = class_weights(y[sp["train"]], n_cls)

    model, base = build_model(n_cls)
    loss = keras.losses.CategoricalCrossentropy(label_smoothing=0.05)
    ckpt = os.path.join(run_dir, "best.keras")
    log_path = os.path.join(run_dir, "history.csv")

    def callbacks(append, best=None):
        # val_loss, not val_accuracy: with ~70 val photos accuracy moves in
        # 1.4% steps and is too jumpy to pick the best epoch.
        return [
            keras.callbacks.ModelCheckpoint(ckpt, monitor="val_loss", save_best_only=True,
                                            initial_value_threshold=best),
            keras.callbacks.CSVLogger(log_path, append=append),
            keras.callbacks.EarlyStopping(monitor="val_loss", patience=5, restore_best_weights=True),
        ]

    t0 = time.time()
    model.compile(optimizer=keras.optimizers.Adam(2e-3), loss=loss, metrics=["accuracy"])
    model.fit(tr, validation_data=va, epochs=args.head_epochs, class_weight=cw,
              callbacks=callbacks(False), verbose=2)

    base.trainable = True
    unfreeze = False
    for layer in base.layers:
        if layer.name.startswith(args.unfreeze_from):
            unfreeze = True
        layer.trainable = unfreeze and not isinstance(layer, keras.layers.BatchNormalization)
    n_train = sum(int(np.prod(w.shape)) for w in model.trainable_weights)
    print(f"fine-tuning {n_train:,} weights")
    steps = args.ft_epochs * int(np.ceil(len(sp["train"]) / args.batch))
    lr = keras.optimizers.schedules.CosineDecay(2e-4, steps, alpha=0.05)
    model.compile(optimizer=keras.optimizers.Adam(lr), loss=loss, metrics=["accuracy"])
    # The model always comes from stage B (its best validation epoch). The first
    # version also let a stage-A epoch win; with ~60 noisy validation pictures
    # fold1 then kept a head-only model (see docs/EVAL_REPORT.md, section 3).
    model.fit(tr, validation_data=va, epochs=args.head_epochs + args.ft_epochs,
              initial_epoch=args.head_epochs, class_weight=cw,
              callbacks=callbacks(True), verbose=2)

    model = keras.models.load_model(ckpt)
    res = model.evaluate(va, verbose=0, return_dict=True)
    info = {
        "split": args.split,
        "train_images": int(len(sp["train"])),
        "val_images": int(len(sp["val"])),
        "test_images": int(len(sp["test"])),
        "head_epochs": args.head_epochs,
        "ft_epochs": args.ft_epochs,
        "unfreeze_from": args.unfreeze_from,
        "trainable_weights_ft": n_train,
        "minutes_total": round((time.time() - t0) / 60, 1),
        "best_val": {k: round(float(v), 4) for k, v in res.items()},
    }
    with open(os.path.join(run_dir, "train_info.json"), "w") as f:
        json.dump(info, f, indent=2)
    print(json.dumps(info, indent=2))


if __name__ == "__main__":
    main()
