"""On-device eval: the real APK on an Android device/emulator, scanning every
bundled sample photo, compared with the laptop model's answers.

  python3 device_check.py            (a device or emulator must be connected; app installed)

It taps "Try a sample photo", picks each photo, reads the answer through
Android's accessibility tree (no screenshots needed) and compares the top-3
labels and percentages with assets/samples/samples.json (written by
make_samples.py from the laptop model). Writes artifacts/eval/main/device_check.json.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ADB = os.path.expanduser(os.environ.get("ADB", "~/Android/Sdk/platform-tools/adb"))
PKG = "com.skyvela.grocery_mind"
SAMPLES = os.path.join(HERE, "..", "app", "assets", "samples", "samples.json")
OUT = os.path.join(HERE, "artifacts", "eval", "main", "device_check.json")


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


def tap_desc(prefix: str, tries: int = 20) -> None:
    for _ in range(tries):
        for desc, (x0, y0, x1, y1) in nodes():
            if desc.startswith(prefix):
                adb("shell", "input", "tap", str((x0 + x1) // 2), str((y0 + y1) // 2))
                return
        time.sleep(1.5)
    raise RuntimeError(f"not found on screen: {prefix!r}")


def read_result(tries: int = 25) -> tuple[list[tuple[str, int]], int | None]:
    for _ in range(tries):
        adb("shell", "input", "swipe", "540", "1900", "540", "600", "300")
        found = [d for d, _ in nodes() if d.startswith("Top 3 guesses")]
        ms = [d for d, _ in nodes() if d.startswith("Checked on your phone")]
        if found:
            parts = [p.strip() for p in found[0].split("\n")][1:7]
            top = [(parts[i], int(parts[i + 1].rstrip("%"))) for i in range(0, 6, 2)]
            millis = int(re.search(r"(\d+) ms", ms[0]).group(1)) if ms else None
            return top, millis
        time.sleep(1.5)
    raise RuntimeError("result never appeared")


def main() -> None:
    samples = json.load(open(SAMPLES))
    rows = []
    for i, s in enumerate(samples):
        adb("shell", "am", "force-stop", PKG)
        adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")
        time.sleep(4)
        tap_desc("No groceries nearby?")
        time.sleep(2.5)
        cells = [b for d, b in nodes() if d == "" and b[2] - b[0] == b[3] - b[1] and b[2] - b[0] > 200]
        cells.sort(key=lambda b: (b[1], b[0]))
        if i >= len(cells):  # scroll the grid for the last row
            adb("shell", "input", "swipe", "540", "2000", "540", "1200", "400")
            time.sleep(1.5)
            cells = sorted([b for d, b in nodes() if d == "" and b[2] - b[0] == b[3] - b[1] and b[2] - b[0] > 200],
                           key=lambda b: (b[1], b[0]))
            cell = cells[i - (len(samples) - len(cells))]
        else:
            cell = cells[i]
        adb("shell", "input", "tap", str((cell[0] + cell[2]) // 2), str((cell[1] + cell[3]) // 2))
        time.sleep(3)
        top, millis = read_result()
        laptop = [(l, min(99, round(p * 100))) for l, p in s["model_top3"]]
        same_labels = [t[0] for t in top] == [l for l, _ in laptop]
        max_diff = max(abs(a[1] - b[1]) for a, b in zip(top, laptop)) if same_labels else None
        rows.append({"file": s["file"], "true": s["label"], "phone": top, "laptop": laptop,
                     "same_top3_order": same_labels, "max_percent_diff": max_diff, "phone_ms": millis})
        print(rows[-1])

    summary = {
        "samples": len(rows),
        "same_top1": sum(r["phone"][0][0] == r["laptop"][0][0] for r in rows),
        "same_top3_order": sum(r["same_top3_order"] for r in rows),
        "max_percent_diff": max((r["max_percent_diff"] or 0) for r in rows),
        "median_phone_ms": sorted(r["phone_ms"] or 0 for r in rows)[len(rows) // 2],
        "device": adb("shell", "getprop", "ro.product.model").strip() + " (Android "
                  + adb("shell", "getprop", "ro.build.version.release").strip() + ")",
        "rows": rows,
    }
    json.dump(summary, open(OUT, "w"), indent=1)
    print({k: v for k, v in summary.items() if k != "rows"})


if __name__ == "__main__":
    main()
