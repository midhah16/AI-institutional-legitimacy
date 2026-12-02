"""
step09_revision_analyses.py
---------------------------------------------------------------------------
Pre-submission revision analyses for the JITP manuscript
"Artificial Intelligence and Institutional Legitimacy".

Problem 1 - Overlap between general AI attitudes and the outcomes.
    Model 5 = fully adjusted Model 4 + AICHANGE (expected overall 20-year
    impact of AI on the U.S.). If personal harm and concern keep their
    associations after holding general AI expectations constant, the
    institution-specific interpretation is supported.

Problem 4 - Uncertainty of adjusted predicted probabilities.
    Respondent-level bootstrap (resampling respondents with replacement,
    refitting the weighted model each time) gives percentile 95% CIs for
    average marginal predictions and key contrasts. Also a sensitivity
    model excluding the 15 respondents in the "In some other way" gender
    category, whose coefficients were unstable.

Also: replication check against the MATLAB Step05 coefficients.

Requirements: Python 3.9+, numpy, pandas (nothing else).
Run from anywhere:  python codes/python/step09_revision_analyses.py
Options:            --boot 500   (bootstrap replicates; default 500)
                    --seed 20241
Outputs go to:      output/python_revision/
---------------------------------------------------------------------------
"""
from __future__ import annotations

import argparse
import math
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd

# ------------------------------------------------------------------ paths
ROOT = Path(__file__).resolve().parents[2]          # D:\PROJECT PEW USA
COHORT = ROOT / "output" / "ATP_W152_Form1_Cleaned_Cohort.csv"
RAW = ROOT / "W152_Aug24" / "ATP W152.csv"
MATLAB_COEF = ROOT / "output" / "Step05_Full_Model_Coefficients.csv"
OUT = ROOT / "output" / "python_revision"

Z975 = 1.959963984540054

# ------------------------------------------------------- variable coding
# (variable, label, {code: category label}, reference code) -- the first
# code listed is the reference category, matching the MATLAB scripts.
PREDICTORS = [
    ("F_AGECAT", "Age", [(1, "18-29"), (2, "30-49"), (3, "50-64"), (4, "65+")]),
    ("F_GENDER", "Gender", [(1, "Man"), (2, "Woman"), (3, "Another way")]),
    ("F_EDUCCAT2", "Education", [(1, "Less than high school"), (2, "High school graduate"),
                                 (3, "Some college"), (4, "Associate degree"),
                                 (5, "College graduate"), (6, "Postgraduate")]),
    ("F_RACETHNMOD", "RaceEthnicity", [(1, "White non-Hispanic"), (2, "Black non-Hispanic"),
                                       (3, "Hispanic"), (4, "Other"), (5, "Asian non-Hispanic")]),
    ("F_INC_TIER2", "Income", [(1, "Lower income"), (2, "Middle income"), (3, "Upper income")]),
    ("F_PARTYSUM_FINAL", "Party", [(1, "Republican or lean Republican"),
                                   (2, "Democrat or lean Democratic")]),
    ("F_IDEO", "Ideology", [(3, "Moderate"), (1, "Very conservative"), (2, "Conservative"),
                            (4, "Liberal"), (5, "Very liberal")]),
    ("AI_HEARD_W152", "AIFamiliarity", [(3, "Nothing at all"), (2, "A little"), (1, "A lot")]),
    ("USEAI_W152", "AIUse", [(5, "Less often"), (4, "Several times a week"),
                             (3, "About once a day"), (2, "Several times a day"),
                             (1, "Almost constantly")]),
    ("CNCEXC_W152", "ConcernExcitement", [(3, "Equally concerned and excited"),
                                          (1, "More excited than concerned"),
                                          (2, "More concerned than excited")]),
    ("PERSBENHRM_W152", "PersonalBenefitHarm", [(2, "Benefit more likely"), (3, "Not sure"),
                                                (1, "Harm more likely")]),
    ("TRSTAIPRS_W152", "TrustAI", [(1, "Yes, it will"), (3, "Not sure"),
                                   (2, "No, it will not")]),
]
# AICHANGE recoded like the outcomes: 1-2 positive, 3 mixed, 4-5 negative, 6 not sure.
AICHANGE = ("AICHANGE4", "GeneralAIImpact", [(2, "Mixed"), (1, "Positive"),
                                             (3, "Negative"), (4, "Not sure")])

OUTCOMES = [("Elections", "Elections_Impact4"),
            ("Economy", "Economy_Impact4"),
            ("Criminal justice", "Justice_Impact4")]
# Outcome codes in the cohort: 1 Positive, 2 Mixed, 3 Negative, 4 Not sure.
OUT_CODES = [2, 1, 3, 4]                 # Mixed first = reference
OUT_LABELS = ["Mixed", "Positive", "Negative", "Not sure"]

AME_PREDICTORS = ["PersonalBenefitHarm", "ConcernExcitement", "TrustAI",
                  "AIFamiliarity", "AIUse", "Party", "Ideology"]
CONTRASTS = [  # (predictor, category A, category B) -> A minus B, negative outcome
    ("PersonalBenefitHarm", "Harm more likely", "Benefit more likely"),
    ("ConcernExcitement", "More concerned than excited", "More excited than concerned"),
    ("Party", "Republican or lean Republican", "Democrat or lean Democratic"),
    ("TrustAI", "No, it will not", "Yes, it will"),
    ("AIFamiliarity", "A lot", "Nothing at all"),
]
KEY_TERMS = ["PersonalBenefitHarm", "ConcernExcitement", "TrustAI", "Party"]


# ------------------------------------------------------------- data prep
def load_data() -> pd.DataFrame:
    for p in (COHORT, RAW):
        if not p.exists():
            sys.exit(f"Required file not found: {p}")
    d = pd.read_csv(COHORT)
    raw = pd.read_csv(RAW, usecols=["QKEY", "AICHANGE_W152"])
    d = d.merge(raw, on="QKEY", how="left", validate="one_to_one")
    a = d["AICHANGE_W152"]
    d["AICHANGE4"] = np.select([a.isin([1, 2]), a.eq(3), a.isin([4, 5]), a.eq(6)],
                               [1, 2, 3, 4], default=np.nan)
    d.loc[d["AICHANGE4"] == 0, "AICHANGE4"] = np.nan
    return d


def design(d: pd.DataFrame, specs) -> tuple[np.ndarray, list[str], dict]:
    """Intercept + treatment dummies. Returns X, column names, and the
    column index of each predictor's dummies (for marginal predictions)."""
    cols, names, blocks = [np.ones(len(d))], ["(Intercept)"], {}
    for var, label, cats in specs:
        idx = []
        for code, cat in cats[1:]:
            cols.append((d[var].to_numpy() == code).astype(float))
            names.append(f"{label}_{cat}")
            idx.append(len(names) - 1)
        blocks[label] = (idx, [c for _, c in cats])
    return np.column_stack(cols), names, blocks


def outcome_matrix(y: np.ndarray) -> np.ndarray:
    Y = np.zeros((len(y), len(OUT_CODES)))
    for j, c in enumerate(OUT_CODES):
        Y[:, j] = (y == c)
    return Y


# --------------------------------------------- weighted multinomial logit
def probs(X: np.ndarray, B: np.ndarray) -> np.ndarray:
    """B: p x (K-1) for non-reference outcomes. Returns n x K (ref first)."""
    eta = np.column_stack([np.zeros(len(X)), X @ B])
    eta -= eta.max(axis=1, keepdims=True)
    e = np.exp(eta)
    return e / e.sum(axis=1, keepdims=True)


def fit_mnl(X, Y, w, B0=None, tol=1e-9, maxit=100):
    """Weighted ML by Newton-Raphson with step halving."""
    n, p = X.shape
    k = Y.shape[1] - 1
    B = np.zeros((p, k)) if B0 is None else B0.copy()

    def loglik(Bm):
        P = probs(X, Bm)
        return float(np.sum(w * np.log(np.clip((P * Y).sum(1), 1e-300, None))))

    ll = loglik(B)
    for it in range(maxit):
        P = probs(X, B)
        G = X.T @ (w[:, None] * (Y[:, 1:] - P[:, 1:]))          # p x k
        Pk = P[:, 1:]
        H = np.zeros((p * k, p * k))
        Xw = X * w[:, None]
        for a in range(k):
            for b in range(k):
                c = Pk[:, a] * ((a == b) - Pk[:, b])
                H[a*p:(a+1)*p, b*p:(b+1)*p] = -(Xw * c[:, None]).T @ X
        step = np.linalg.solve(H, -G.T.reshape(-1)).reshape(k, p).T
        t, new_ll = 1.0, None
        while t > 1e-6:
            new_ll = loglik(B + t * step)
            if new_ll >= ll - 1e-10:
                break
            t /= 2
        B = B + t * step
        if abs(new_ll - ll) < tol * (1 + abs(ll)):
            ll = new_ll
            break
        ll = new_ll
    return B, ll, H, it + 1


def sandwich_se(X, Y, w, B, H):
    """Robust (linearization) SEs: H^-1 (sum w_i^2 s_i s_i') H^-1."""
    P = probs(X, B)
    p, k = B.shape
    R = Y[:, 1:] - P[:, 1:]                                      # n x k
    S = np.concatenate([X * (w * R[:, a])[:, None] for a in range(k)], axis=1)
    meat = S.T @ S
    Hinv = np.linalg.inv(-H)
    V = Hinv @ meat @ Hinv
    model_V = Hinv
    return (np.sqrt(np.diag(V)).reshape(k, p).T,
            np.sqrt(np.diag(model_V)).reshape(k, p).T)


def null_loglik(Y, w):
    pi = (Y * w[:, None]).sum(0) / w.sum()
    return float(np.sum(w * np.log((Y * pi).sum(1))))


def ame(X, B, w, blocks, predictor):
    """Average marginal (standardized) probabilities for each category."""
    idx, cats = blocks[predictor]
    out = {}
    for j, cat in enumerate(cats):
        Xc = X.copy()
        Xc[:, idx] = 0.0
        if j > 0:
            Xc[:, idx[j - 1]] = 1.0
        P = probs(Xc, B)
        out[cat] = (P * w[:, None]).sum(0) / w.sum()
    return out                                                   # cat -> K vector


def all_ames(X, B, w, blocks):
    return {pr: ame(X, B, w, blocks, pr) for pr in AME_PREDICTORS if pr in blocks}


# ---------------------------------------------------------------- driver
def coef_table(names, B, se_r, se_m, outcome, model):
    rows = []
    for a, lab in enumerate(OUT_LABELS[1:]):
        for i, nm in enumerate(names):
            b, s = B[i, a], se_r[i, a]
            z = b / s if s > 0 else np.nan
            rows.append(dict(Outcome=outcome, Model=model, Contrast=f"{lab} vs Mixed",
                             Term=nm, LogOdds=b, SE_Robust=s, SE_ModelBased=se_m[i, a],
                             RRR=math.exp(b), RRR_CI_Lower=math.exp(b - Z975 * s),
                             RRR_CI_Upper=math.exp(b + Z975 * s),
                             P_Robust=math.erfc(abs(z) / math.sqrt(2))))
    return rows


def run(n_boot: int, seed: int):
    t0 = time.time()
    OUT.mkdir(parents=True, exist_ok=True)
    d = load_data()
    rng = np.random.default_rng(seed)
    log = []

    def say(msg):
        print(msg, flush=True)
        log.append(msg)

    say(f"Project root: {ROOT}")
    say(f"Form 1 cohort: {len(d)}; AICHANGE missing: {int(d['AICHANGE4'].isna().sum())}")

    base_vars = [v for v, _, _ in PREDICTORS]
    coef_rows, fit_rows, ame_rows, con_rows, key_rows, rep_rows = [], [], [], [], [], []

    for outcome, ovar in OUTCOMES:
        say(f"\n=== {outcome} ===")
        ok = d[ovar].notna() & d["WEIGHT_W152"].gt(0)
        for v in base_vars:
            ok &= d[v].notna()
        d4 = d[ok].reset_index(drop=True)                      # MATLAB Model 4 sample
        d5 = d4[d4["AICHANGE4"].notna()].reset_index(drop=True)  # Model 5 sample
        dg = d4[d4["F_GENDER"] != 3].reset_index(drop=True)      # gender sensitivity

        fits = {}
        for model, dd, specs in [
            ("Model 4 (published sample)", d4, PREDICTORS),
            ("Model 4 (Model 5 sample)", d5, PREDICTORS),
            ("Model 5 (+ general AI impact)", d5, PREDICTORS + [AICHANGE]),
            ("Model 4 (excluding gender 'another way')", dg,
             [s if s[0] != "F_GENDER" else (s[0], s[1], s[2][:2]) for s in PREDICTORS]),
        ]:
            X, names, blocks = design(dd, specs)
            Y = outcome_matrix(dd[ovar].to_numpy())
            w = dd["WEIGHT_W152"].to_numpy(float)
            B, ll, H, iters = fit_mnl(X, Y, w)
            se_r, se_m = sandwich_se(X, Y, w, B, H)
            ll0 = null_loglik(Y, w)
            npar = B.size
            fit_rows.append(dict(Outcome=outcome, Model=model, N=len(dd), Parameters=npar,
                                 LogLik=ll, NullLogLik=ll0, AIC=-2*ll + 2*npar,
                                 McFadden_R2=1 - ll/ll0, Newton_Iterations=iters))
            coef_rows += coef_table(names, B, se_r, se_m, outcome, model)
            fits[model] = (X, Y, w, B, names, blocks, dd)
            say(f"{model:45s} N={len(dd):5d}  pseudo-R2={1-ll/ll0:.3f}  iters={iters}")

        # Model 4 vs Model 5 comparison: LR test on identical sample
        ll4 = [r for r in fit_rows if r["Outcome"] == outcome and r["Model"].startswith("Model 4 (Model 5")][0]["LogLik"]
        ll5 = [r for r in fit_rows if r["Outcome"] == outcome and r["Model"].startswith("Model 5")][0]["LogLik"]
        lr = 2 * (ll5 - ll4)
        say(f"Adding general AI impact: approx. LR chi2(9) = {lr:.1f}")

        # Replication check against MATLAB Step05 (Model 4 published sample)
        if MATLAB_COEF.exists():
            m = pd.read_csv(MATLAB_COEF)
            m = m[(m["Outcome"] == outcome) & (m["Model"] == "Model 4 - Full model")]
            X, Y, w, B, names, blocks, _ = fits["Model 4 (published sample)"]
            diffs, separated = [], []
            for a, lab in enumerate(OUT_LABELS[1:]):
                for i, nm in enumerate(names):
                    key = "(Intercept_" + lab + ")" if nm == "(Intercept)" else nm.replace("Yes, it will", "Yes, AI may be trusted").replace("No, it will not", "No, AI will not be trusted") + "_" + lab
                    hit = m[m["Coefficient"].str.strip('"') == key]
                    if len(hit):
                        # Terms with huge MATLAB SEs are not identified (a category with
                        # zero cases in an outcome = separation); both programs drift.
                        if hit["Standard_Error"].iloc[0] > 100:
                            separated.append(key)
                        else:
                            diffs.append(abs(hit["Log_Odds_Estimate"].iloc[0] - B[i, a]))
            rep_rows.append(dict(Outcome=outcome, Coefficients_Compared=len(diffs),
                                 Max_Abs_Diff_LogOdds=max(diffs) if diffs else np.nan,
                                 Non_Identified_Terms="; ".join(separated)))
            say(f"Replication vs MATLAB: {len(diffs)} coefficients compared, "
                f"max |diff| = {max(diffs) if diffs else float('nan'):.1e}"
                + (f"; not identified (separation): {', '.join(separated)}" if separated else ""))

        # Key RRRs (negative vs mixed) side by side
        for model in ("Model 4 (Model 5 sample)", "Model 5 (+ general AI impact)",
                      "Model 4 (excluding gender 'another way')"):
            for r in coef_rows:
                if (r["Outcome"] == outcome and r["Model"] == model and
                        r["Contrast"] == "Negative vs Mixed" and
                        any(r["Term"].startswith(k) for k in KEY_TERMS + ["GeneralAIImpact"])):
                    key_rows.append(dict(Outcome=outcome, Model=model, Term=r["Term"],
                                         RRR=r["RRR"], CI_Lower=r["RRR_CI_Lower"],
                                         CI_Upper=r["RRR_CI_Upper"], P=r["P_Robust"]))

        # Bootstrap AMEs for Model 4 (published sample) and Model 5
        for model in ("Model 4 (published sample)", "Model 5 (+ general AI impact)"):
            X, Y, w, B, names, blocks, dd = fits[model]
            point = all_ames(X, B, w, blocks)
            boots = []
            n = len(X)
            t1 = time.time()
            for b in range(n_boot):
                ix = rng.integers(0, n, n)
                Xb, Yb, wb = X[ix], Y[ix], w[ix]
                # skip replicates where a dummy column is all zero (rare categories)
                if np.any(Xb[:, 1:].sum(0) == 0) or np.any(Yb.sum(0) == 0):
                    continue
                try:
                    Bb, _, _, _ = fit_mnl(Xb, Yb, wb, B0=B, maxit=50)
                except np.linalg.LinAlgError:
                    continue
                boots.append(all_ames(Xb, Bb, wb, blocks))
                if (b + 1) % 100 == 0:
                    print(f"   {outcome} | {model[:7]} bootstrap {b+1}/{n_boot} "
                          f"({time.time()-t1:.0f}s)", flush=True)
            say(f"{model}: {len(boots)} usable bootstrap replicates")

            for pr, cats in point.items():
                for cat, pv in cats.items():
                    arr = np.array([bt[pr][cat] for bt in boots])      # B x K
                    for k, lab in enumerate(OUT_LABELS):
                        lo, hi = np.percentile(arr[:, k], [2.5, 97.5]) if len(arr) else (np.nan, np.nan)
                        ame_rows.append(dict(Outcome=outcome, Model=model, Predictor=pr,
                                             Category=cat, Response=lab,
                                             Adjusted_Percent=100*pv[k],
                                             CI_Lower=100*lo, CI_Upper=100*hi,
                                             Bootstrap_N=len(arr)))
            neg = OUT_LABELS.index("Negative")
            for pr, ca, cb in CONTRASTS:
                if pr not in point:
                    continue
                est = point[pr][ca][neg] - point[pr][cb][neg]
                arr = np.array([bt[pr][ca][neg] - bt[pr][cb][neg] for bt in boots])
                lo, hi = np.percentile(arr, [2.5, 97.5])
                excl0 = not (lo <= 0 <= hi)
                con_rows.append(dict(Outcome=outcome, Model=model, Predictor=pr,
                                     Contrast=f"{ca} minus {cb}", Response="Negative",
                                     Difference_pp=100*est, CI_Lower=100*lo, CI_Upper=100*hi,
                                     CI_Excludes_Zero=excl0, Bootstrap_N=len(arr)))
                say(f"  {pr:20s} {ca[:28]:28s} - {cb[:28]:28s}: "
                    f"{100*est:5.1f} pp [{100*lo:5.1f}, {100*hi:5.1f}]")

    # --------------------------------------------------------------- save
    pd.DataFrame(fit_rows).to_csv(OUT / "Step09_Model_Fit.csv", index=False)
    pd.DataFrame(coef_rows).to_csv(OUT / "Step09_All_Coefficients.csv", index=False)
    pd.DataFrame(key_rows).to_csv(OUT / "Step09_Key_RRR_Model4_vs_Model5.csv", index=False)
    pd.DataFrame(ame_rows).to_csv(OUT / "Step09_Adjusted_Probabilities_BootstrapCI.csv", index=False)
    pd.DataFrame(con_rows).to_csv(OUT / "Step09_Key_Contrasts_BootstrapCI.csv", index=False)
    pd.DataFrame(rep_rows).to_csv(OUT / "Step09_Replication_Check_vs_MATLAB.csv", index=False)
    say(f"\nBootstrap replicates requested: {n_boot}; seed: {seed}")
    say(f"Python {sys.version.split()[0]}, numpy {np.__version__}, pandas {pd.__version__}")
    say(f"Finished in {time.time()-t0:.0f} s. Results in: {OUT}")
    (OUT / "Step09_Run_Log.txt").write_text("\n".join(log), encoding="utf-8")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--boot", type=int, default=500, help="bootstrap replicates (default 500)")
    ap.add_argument("--seed", type=int, default=20241, help="random seed (default 20241)")
    args = ap.parse_args()
    run(args.boot, args.seed)
