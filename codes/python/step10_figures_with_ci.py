"""
step10_figures_with_ci.py
---------------------------------------------------------------------------
Redraws manuscript Figures 3-5 (adjusted probability of a negative
expectation) with respondent-level bootstrap 95% confidence intervals from
step09_revision_analyses.py (fully adjusted Model 4).

Same grayscale design as step08_manuscript_figures.m; 600-dpi TIFF output.

Requirements: numpy, pandas, matplotlib, pillow
Run (after step09):  python codes/python/step10_figures_with_ci.py
Outputs:             output/python_revision/figures/
---------------------------------------------------------------------------
"""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "output" / "python_revision" / "Step09_Adjusted_Probabilities_BootstrapCI.csv"
OUT = ROOT / "output" / "python_revision" / "figures"
MODEL = "Model 4 (published sample)"

INSTITUTIONS = ["Elections", "Economy", "Criminal justice"]
GRAY3 = [(0.18,) * 3, (0.52,) * 3, (0.84,) * 3]

FIGURES = [
    ("Figure3_Negative_By_Personal_Benefit_Harm", "PersonalBenefitHarm",
     ["Benefit more likely", "Not sure", "Harm more likely"],
     ["Benefit more likely", "Not sure", "Harm more likely"], GRAY3),
    ("Figure4_Negative_By_Concern_Excitement", "ConcernExcitement",
     ["More excited than concerned", "Equally concerned and excited", "More concerned than excited"],
     ["More excited than concerned", "Equally concerned and excited", "More concerned than excited"], GRAY3),
    ("Figure5_Negative_By_Party", "Party",
     ["Democrat or lean Democratic", "Republican or lean Republican"],
     ["Democrat or Democratic-leaning", "Republican or Republican-leaning"], GRAY3[:2]),
]

plt.rcParams.update({"font.family": "sans-serif",
                     "font.sans-serif": ["Arial", "Liberation Sans", "DejaVu Sans"],
                     "font.size": 10, "axes.linewidth": 0.8})


def main():
    if not SRC.exists():
        raise SystemExit(f"Run step09_revision_analyses.py first; missing {SRC}")
    OUT.mkdir(parents=True, exist_ok=True)
    d = pd.read_csv(SRC)
    d = d[(d["Model"] == MODEL) & (d["Response"] == "Negative")]

    for fname, predictor, cats, labels, colors in FIGURES:
        sub = d[d["Predictor"] == predictor]
        k = len(cats)
        width = 0.78 / k
        x = np.arange(len(INSTITUTIONS))
        fig, ax = plt.subplots(figsize=(7.2, 4.6))
        for j, (cat, lab, col) in enumerate(zip(cats, labels, colors)):
            rows = [sub[(sub["Category"] == cat) & (sub["Outcome"] == inst)].iloc[0]
                    for inst in INSTITUTIONS]
            est = np.array([r["Adjusted_Percent"] for r in rows])
            lo = np.array([r["CI_Lower"] for r in rows])
            hi = np.array([r["CI_Upper"] for r in rows])
            pos = x - 0.39 + width * (j + 0.5)
            ax.bar(pos, est, width, color=col, edgecolor="black", linewidth=0.65, label=lab)
            ax.errorbar(pos, est, yerr=[est - lo, hi - est], fmt="none",
                        ecolor="black", elinewidth=0.9, capsize=3, capthick=0.9)
            for p, e, h in zip(pos, est, hi):
                ax.text(p, h + 1.2, f"{e:.1f}", ha="center", va="bottom", fontsize=8.5)
        ax.set_xticks(x, INSTITUTIONS)
        ax.set_ylabel("Adjusted probability of a negative expectation (%)")
        ax.set_ylim(0, 80)
        ax.yaxis.grid(True, color="0.88", linewidth=0.6)
        ax.set_axisbelow(True)
        for s in ("top", "right"):
            ax.spines[s].set_visible(False)
        ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.09), ncol=k,
                  frameon=False, fontsize=9)
        fig.tight_layout()
        png = OUT / f"{fname}.png"
        fig.savefig(png, dpi=600)
        plt.close(fig)
        Image.open(png).convert("L").save(OUT / f"{fname}.tif", dpi=(600, 600),
                                          compression="tiff_lzw")
        print("saved", OUT / f"{fname}.tif")


if __name__ == "__main__":
    main()
