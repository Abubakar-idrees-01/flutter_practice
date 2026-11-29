"""On-device check: the real release APK on an Android device/emulator checks
every bundled sample picture; the scores are compared with the laptop's.

  python3 device_check.py                 (device/emulator connected, app installed)
  python3 device_check.py --summary-only  (recompute the summary from device.json)

It accepts the first-launch disclaimer if shown, taps "Try a sample picture",
picks each picture, reads the four scores through Android's accessibility tree
(no screenshots needed) and compares them with assets/samples/samples.json
(the laptop model's calibrated scores, from make_samples.py).
Writes ml/artifacts/eval/device.json.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ADB = os.path.expanduser(os.environ.get("ADB", "~/Android/Sdk/platform-tools/adb"))
PKG = "com.skyvela.skinsight"
SAMPLES = os.path.join(HERE, "..", "app", "assets", "samples", "samples.json")
OUT = os.path.join(HERE, "artifacts", "eval", "device.json")
SHORT = {"Chickenpox": "Chickenpox", "Measles": "Measles", "Mpox": "Monkeypox", "No rash": "Normal"}


def adb(*args: str) -> str:
    return subprocess.run([ADB, *args], capture_output=True, text=True, timeout=120).stdout


def nodes() -> list[tuple[str, tuple[int, int, int, int]]]:
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    xml = adb("shell", "cat", "/sdcard/ui.xml")
    out = []
    for node in re.findall(r"<node [^>]*>", xml):
        b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
        d = re.search(r'content-desc="([^"]*)"', node)
        if b:
            desc = (d.group(1) if d else "").replace("&#10;", "\n").replace("&amp;", "&")
            out.append((desc, tuple(int(v) for v in b.groups())))
    return out


def tap(box) -> None:
    x0, y0, x1, y1 = box
    adb("shell", "input", "tap", str((x0 + x1) // 2), str((y0 + y1) // 2))


def tap_desc(prefix: str, tries: int = 20) -> None:
    for _ in range(tries):
        for desc, box in nodes():
            if desc.startswith(prefix):
                tap(box)
                return
        time.sleep(1.5)
    raise RuntimeError(f"not found on screen: {prefix!r}")


def read_result(tries: int = 25) -> tuple[dict[str, int], int | None]:
    for _ in range(tries):
        adb("shell", "input", "swipe", "540", "1900", "540", "900", "300")
        ns = nodes()
        card = [d for d, _ in ns if d.startswith("All four scores")]
        ms = [d for d, _ in ns if d.startswith("Checked on your phone")]
        if card:
            lines = [l.strip() for l in card[0].split("\n")]
            scores = {}
            for i, l in enumerate(lines):
                if l in SHORT:
                    pct = next(x for x in lines[i + 1:] if re.fullmatch(r"\d+%", x))
                    scores[SHORT[l]] = int(pct.rstrip("%"))
            millis = int(re.search(r"(\d+) ms", ms[0]).group(1)) if ms else None
            if len(scores) == 4:
                return scores, millis
        time.sleep(1.5)
    raise RuntimeError("result never appeared")


def sample_cells():
    cells = [b for d, b in nodes() if d == "" and b[2] - b[0] == b[3] - b[1] and b[2] - b[0] > 200]
    return sorted(cells, key=lambda b: (b[1], b[0]))


def main() -> None:
    samples = json.load(open(SAMPLES))
    rows = []
    for i, s in enumerate(samples):
        adb("shell", "am", "force-stop", PKG)
        adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")
        time.sleep(4)
        for _ in range(30):  # wait for the app; on first launch accept the disclaimer
            descs = [d for d, _ in nodes()]
            if any(d.startswith("Try a sample picture") for d in descs):
                break
            if any(d.startswith("I understand") for d in descs):
                tap_desc("I understand")
                time.sleep(2)
                tap_desc("Start")
            time.sleep(2)
        tap_desc("Try a sample picture")
        time.sleep(2.5)
        cells = sample_cells()
        if i >= len(cells):  # scroll the grid for the last rows
            adb("shell", "input", "swipe", "540", "2000", "540", "1000", "400")
            time.sleep(1.5)
            cells = sample_cells()
            cell = cells[i - (len(samples) - len(cells))]
        else:
            cell = cells[i]
        tap(cell)
        time.sleep(3)
        phone, millis = read_result()
        laptop = {k: min(99, round(v * 100)) for k, v in s["laptop_scores"].items()}
        p_top, l_top = max(phone, key=phone.get), max(laptop, key=laptop.get)
        rows.append({"file": s["file"], "true": s["label"], "phone": phone, "laptop": laptop,
                     "same_top": p_top == l_top,
                     "max_percent_diff": max(abs(phone[k] - laptop[k]) for k in laptop), "phone_ms": millis})
        print(rows[-1])

    device = (adb("shell", "getprop", "ro.product.model").strip() + " emulator, Android "
              + adb("shell", "getprop", "ro.build.version.release").strip())
    summarize(rows, device)


def verdict(scores: dict[str, int], thr: int) -> str:
    top = max(scores, key=scores.get)
    return top if scores[top] >= thr else "Not sure"


def summarize(rows: list[dict], device: str) -> None:
    meta = json.load(open(os.path.join(HERE, "..", "app", "assets", "model", "model_meta.json")))
    thr = round(meta["threshold"] * 100)
    for r in rows:
        r["phone_shows"], r["laptop_shows"] = verdict(r["phone"], thr), verdict(r["laptop"], thr)
    ms = sorted(r["phone_ms"] for r in rows if r["phone_ms"])
    summary = {
        "device": device,
        "n": len(rows),
        "same_top": sum(r["same_top"] for r in rows),
        "same_shown": sum(r["phone_shows"] == r["laptop_shows"] for r in rows),
        "max_diff": max(r["max_percent_diff"] for r in rows) / 100,
        "timed": len(ms),
        "ms_range": [ms[0], ms[-1]] if ms else None,
        "rows": rows,
    }
    json.dump(summary, open(OUT, "w"), indent=1)
    print({k: v for k, v in summary.items() if k != "rows"})
    for r in rows:
        if r["phone_shows"] != r["laptop_shows"]:
            print("differs:", r["file"], "laptop:", r["laptop_shows"], "phone:", r["phone_shows"])


if __name__ == "__main__":
    import sys
    if "--summary-only" in sys.argv:  # recompute from the saved rows
        saved = json.load(open(OUT))
        summarize(saved["rows"], saved["device"])
    else:
        main()
