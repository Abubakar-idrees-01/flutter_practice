"""Step 4: turn the trained Keras model into a small TFLite file for the phone,
and prove the phone version gives the same answers.

  ./py.sh export_tflite.py --name main

Makes three versions and tests each on all test photos:
  fp32     - exact copy, biggest
  fp16     - weights stored as 16-bit floats, half the size
  dynamic  - weights stored as 8-bit integers, ~4x smaller, fast on phone CPUs
The smallest one that loses at most 0.2 accuracy points AND gives the same first
answer as the Keras model on at least 99.5% of test photos wins.
It is copied to app/assets/model/grocerymind.tflite together with labels,
class info and model_meta.json (threshold + test numbers shown in the app).
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import shutil
import time

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "3")

import keras  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
import tensorflow as tf  # noqa: E402

from train import ART, HERE, SIZE, WORK, split_indices  # noqa: E402

APP_ASSETS = os.path.join(HERE, "..", "app", "assets", "model")
MAX_DROP = 0.002
MIN_AGREE = 0.995


def calibrated(p, t: float):
    """Temperature scaling on probabilities (see evaluate.py): p**(1/T), re-normalised."""
    q = tf.pow(tf.maximum(p, 1e-12), 1.0 / t)
    return q / tf.reduce_sum(q, axis=-1, keepdims=True)


def convert(model: keras.Model, mode: str, work: str, temperature: float) -> bytes:
    """Keras -> SavedModel (fixed 1x224x224x3 input) -> TFLite.

    Going through a SavedModel bakes the trained weights into the file
    (converting the tf.function directly lost them in Keras 3)."""
    path = os.path.join(work, "saved_model")
    if not os.path.exists(path):
        archive = keras.export.ExportArchive()
        archive.track(model)
        archive.add_endpoint(
            name="serve",
            fn=lambda image: calibrated(model(image, training=False), temperature),
            input_signature=[tf.TensorSpec([1, SIZE, SIZE, 3], tf.float32, name="image")],
        )
        archive.write_out(path, verbose=False)
    conv = tf.lite.TFLiteConverter.from_saved_model(path)
    if mode == "fp16":
        conv.optimizations = [tf.lite.Optimize.DEFAULT]
        conv.target_spec.supported_types = [tf.float16]
    elif mode == "dynamic":
        conv.optimizations = [tf.lite.Optimize.DEFAULT]
    return conv.convert()


def run_tflite(blob: bytes, images: np.ndarray, threads: int = 4) -> tuple[np.ndarray, float]:
    interp = tf.lite.Interpreter(model_content=blob, num_threads=threads)
    interp.allocate_tensors()
    i_in = interp.get_input_details()[0]["index"]
    i_out = interp.get_output_details()[0]["index"]
    out, times = [], []
    for im in images:
        interp.set_tensor(i_in, im[None].astype(np.float32))
        t = time.perf_counter()
        interp.invoke()
        times.append(time.perf_counter() - t)
        out.append(interp.get_tensor(i_out)[0].copy())
    return np.stack(out), float(np.median(times[5:]) * 1000)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", default="main")
    args = ap.parse_args()

    run_dir = os.path.join(WORK, "runs", args.name)
    out_dir = os.path.join(ART, "eval", args.name)
    metrics = json.load(open(os.path.join(out_dir, "metrics.json")))
    info = json.load(open(os.path.join(run_dir, "train_info.json")))
    model = keras.models.load_model(os.path.join(run_dir, "best.keras"))

    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    x = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    idx = split_indices(meta, info["split"])["test"]
    imgs = np.asarray(x[idx])
    y = meta.label_id.to_numpy()[idx]
    keras_p = np.load(os.path.join(run_dir, "test_probs.npy"))
    keras_acc = float((keras_p.argmax(1) == y).mean())

    rows, blobs = [], {}
    export_dir = os.path.join(run_dir, "export")
    shutil.rmtree(export_dir, ignore_errors=True)
    for mode in ("fp32", "fp16", "dynamic"):
        blob = convert(model, mode, export_dir, metrics["temperature"])
        blobs[mode] = blob
        p, ms = run_tflite(blob, imgs)
        top3 = float(np.mean([y[i] in np.argsort(-p[i])[:3] for i in range(len(y))]))
        rows.append({
            "variant": mode,
            "size_mb": round(len(blob) / 1e6, 2),
            "accuracy": round(float((p.argmax(1) == y).mean()), 4),
            "top3": round(top3, 4),
            "same_top1_as_keras": round(float((p.argmax(1) == keras_p.argmax(1)).mean()), 4),
            "max_prob_difference": round(float(np.abs(p - keras_p).max()), 4),
            "median_ms_4_threads_laptop": round(ms, 1),
        })
        print(rows[-1])

    table = pd.DataFrame(rows)
    ok = table[(table.accuracy >= keras_acc - MAX_DROP) & (table.same_top1_as_keras >= MIN_AGREE)]
    ok = ok.sort_values("size_mb")
    best = ok.iloc[0].to_dict() if len(ok) else table.iloc[0].to_dict()
    report = {"keras_accuracy": round(keras_acc, 4), "variants": rows, "chosen": best["variant"]}
    json.dump(report, open(os.path.join(out_dir, "tflite.json"), "w"), indent=2)

    tfl = os.path.join(ART, "grocerymind.tflite")
    open(tfl, "wb").write(blobs[best["variant"]])
    if args.name == "main":
        os.makedirs(APP_ASSETS, exist_ok=True)
        shutil.copy(tfl, os.path.join(APP_ASSETS, "grocerymind.tflite"))
        shutil.copy(os.path.join(ART, "labels.txt"), APP_ASSETS)
        shutil.copy(os.path.join(HERE, "content", "class_info.json"), APP_ASSETS)
        app_meta = {
            "version": f"1.0 ({dt.date.today().isoformat()})",
            "architecture": "MobileNetV3-Large 224, ImageNet pre-trained, fine-tuned",
            "variant": best["variant"],
            "input": "1x224x224x3 float32 RGB, 0..255 (no scaling needed)",
            "threshold": metrics["threshold"],
            "temperature": metrics["temperature"],
            "test_accuracy": best["accuracy"],
            "test_top3": best["top3"],
            "classes": int(len(keras_p[0])),
        }
        json.dump(app_meta, open(os.path.join(APP_ASSETS, "model_meta.json"), "w"), indent=2)
        print("copied to app:", app_meta)
    print(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()
