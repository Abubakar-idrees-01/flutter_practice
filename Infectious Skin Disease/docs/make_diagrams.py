"""Draws docs/img/pipeline.svg and docs/img/training.svg (plain SVG, no libraries).
Run:  python3 docs/make_diagrams.py
"""
import os

TEAL, INK, SOFT, PAPER, RED = "#0E5E6F", "#172126", "#5a666b", "#f5f6f4", "#c0392b"
HERE = os.path.dirname(os.path.abspath(__file__))


def boxes(title, steps, w=900, box_w=150, h=300, note=None):
    n = len(steps)
    gap = (w - n * box_w) / (n + 1)
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" '
           'font-family="Segoe UI, Roboto, Arial, sans-serif">',
           f'<rect width="{w}" height="{h}" fill="white"/>',
           f'<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" '
           f'orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{TEAL}"/></marker></defs>',
           f'<text x="{w / 2}" y="38" text-anchor="middle" font-size="20" font-weight="700" fill="{INK}">{title}</text>']
    for k, (head, lines) in enumerate(steps):
        x = gap + k * (box_w + gap)
        out.append(f'<rect x="{x:.1f}" y="70" width="{box_w}" height="170" rx="16" fill="{PAPER}" '
                   f'stroke="{TEAL}" stroke-width="1.5"/>')
        out.append(f'<circle cx="{x + 24:.1f}" cy="94" r="13" fill="{TEAL}"/>'
                   f'<text x="{x + 24:.1f}" y="99" text-anchor="middle" font-size="13" font-weight="700" '
                   f'fill="white">{k + 1}</text>')
        out.append(f'<text x="{x + box_w / 2:.1f}" y="136" text-anchor="middle" font-size="16" '
                   f'font-weight="700" fill="{INK}">{head}</text>')
        for j, line in enumerate(lines):
            out.append(f'<text x="{x + box_w / 2:.1f}" y="{162 + j * 18}" text-anchor="middle" '
                       f'font-size="12.5" fill="{SOFT}">{line}</text>')
        if k < n - 1:
            x2 = x + box_w + gap
            out.append(f'<line x1="{x + box_w + 4:.1f}" y1="155" x2="{x2 - 4:.1f}" y2="155" '
                       f'stroke="{TEAL}" stroke-width="2.5" marker-end="url(#a)"/>')
    if note:
        out.append(f'<text x="{w / 2}" y="{h - 22}" text-anchor="middle" font-size="13" fill="{SOFT}">{note}</text>')
    out.append("</svg>")
    return "\n".join(out)


def main():
    os.makedirs(os.path.join(HERE, "img"), exist_ok=True)
    pipeline = boxes(
        "From photo to answer, all on the phone",
        [("Photo", ["camera or gallery", "up to 1600 px"]),
         ("Prepare", ["upright (EXIF)", "centre square", "224 × 224 px"]),
         ("Model", ["MobileNetV3-Large", "TFLite file", "offline"]),
         ("4 scores", ["calibrated", "add up to 100%"]),
         ("Answer", ["top ≥ threshold:", "name it", "else: Not sure"])],
        note="Nothing is uploaded. The same preparation steps were used in training (checked by a test).")
    training = boxes(
        "From web photos to the phone model",
        [("1,429 photos", ["Dataset_1 +", "Dataset_2", "4 classes"]),
         ("Find copies", ["fingerprint +", "pixel check", "→ 679 groups"]),
         ("Split", ["5 folds by group", "copies never", "cross folds"]),
         ("Train × 5", ["MobileNetV3", "head, then", "fine-tune"]),
         ("Evaluate", ["every picture", "tested once", "+ calibration"]),
         ("Export", ["fold 0 model", "→ TFLite", "→ app"])],
        box_w=128,
        note="18 photos filed under two different labels were dropped. A naive photo split is trained too, only to compare.")
    open(os.path.join(HERE, "img", "pipeline.svg"), "w").write(pipeline)
    open(os.path.join(HERE, "img", "training.svg"), "w").write(training)
    print("img/pipeline.svg img/training.svg")


if __name__ == "__main__":
    main()
