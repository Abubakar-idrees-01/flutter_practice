"""Shared look for every chart in the reports (validated colour-blind-safe palette)."""
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

# Fixed order: category -> colour. Never re-ordered between charts.
CATEGORY_COLORS = {
    "Fruit": "#257de0",
    "Vegetables": "#f47230",
    "Dairy & Drinks": "#00b894",
    "Pantry": "#f2a600",
}
ACCENT = "#257de0"
GOOD = "#008a17"
BAD = "#d64545"
TEXT = "#1f1f1f"
MUTED = "#6b6b6b"
GRID = "#e6e6e6"


def apply() -> None:
    plt.rcParams.update(
        {
            "figure.dpi": 150,
            "savefig.dpi": 150,
            "savefig.bbox": "tight",
            "font.size": 9,
            "axes.titlesize": 11,
            "axes.titleweight": "bold",
            "axes.titlelocation": "left",
            "axes.edgecolor": GRID,
            "axes.labelcolor": MUTED,
            "axes.grid": True,
            "grid.color": GRID,
            "grid.linewidth": 0.8,
            "axes.axisbelow": True,
            "axes.spines.top": False,
            "axes.spines.right": False,
            "xtick.color": MUTED,
            "ytick.color": TEXT,
            "text.color": TEXT,
            "legend.frameon": False,
        }
    )
