"""Fit Step = f(Leg_AB, MotherBase) on the curated M-key samples ONLY.

Source of truth: the recorder's own `Dataset.csv`, written when the trader
presses M (Biotak/TH3Recorder.mqh -> Biotak/TH3/TH3DatasetPaths.mqh). Read from
the repo (`Samples/TH3_Dataset/Dataset.csv`) and from every terminal that carries
one; merged by `Sample_ID`. The 4,184-row exporter set under `data/` is NOT read
here, so a machine-guessed `baseZone` cannot enter this fit.

The translation to the pipeline schema is `from_dataset_csv.convert` — the one
owner of pips -> price. This file only adds discovery, the merge, the fit gate
and the report.

The gate is the point: a coefficient on a noisy base needs a stated n before it
means anything, so this refuses to print a formula it cannot support and prints
the number of samples still missing instead.

Usage
  python scripts/train_manual_curated.py
  python scripts/train_manual_curated.py --source "<path>/Dataset.csv"
  python scripts/train_manual_curated.py --json runs/curated.json
"""
from __future__ import annotations

import argparse
import csv
import glob
import json
import math
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "scripts"))

from from_dataset_csv import convert  # noqa: E402  (the one pip->price owner)

REPO_CSV = os.path.normpath(os.path.join(HERE, "..", "..", "..",
                                         "Samples", "TH3_Dataset", "Dataset.csv"))
TERMINAL_GLOB = os.path.join(os.environ.get("APPDATA", ""), "MetaQuotes", "Terminal",
                             "*", "MQL4", "Files", "TH3_Dataset", "Dataset.csv")

# Two predictors need 5 rows of slack; every extra feature buys 4 more.
MIN_EXTRA_PER_FEATURE = 4
MIN_ROWS = 5
SE_TARGET = 0.10          # a coefficient CI this tight is worth quoting
SIGMA_PRIOR = 0.50        # the exporter fit's residual, used for the power line only


def sources(explicit):
    if explicit:
        return [os.path.abspath(explicit)]
    out = [REPO_CSV] if os.path.exists(REPO_CSV) else []
    out += sorted(p for p in glob.glob(TERMINAL_GLOB) if os.path.exists(p))
    return out


def read_rows(path):
    with open(path, newline="", encoding="utf-8-sig") as fh:
        return list(csv.DictReader(fh))


def merge(paths):
    """One row per Sample_ID; the first source that carries it wins."""
    seen, out, dup = {}, [], 0
    for p in paths:
        for r in read_rows(p):
            sid = (r.get("Sample_ID") or "").strip()
            if not sid:
                continue
            if sid in seen:
                dup += 1
                continue
            seen[sid] = p
            r["_source"] = p
            out.append(r)
    out.sort(key=lambda r: (r.get("Capture_Stamp") or "", r.get("Sample_ID") or ""))
    return out, dup


def describe(raw):
    """Per-sample facts the fit needs, printed even when nothing can be fitted."""
    rows = []
    for r in raw:
        def num(k):
            try:
                return float(r.get(k) or 0.0)
            except ValueError:
                return 0.0

        pip = num("Pip_Size")
        leg = num("Leg_AB") or num("Leg_CD")
        label_raw = (r.get("R_Turn_Pips") or "").strip()
        label = "missing"
        if label_raw:
            try:
                float(label_raw)
                label = "closed"
            except ValueError:
                label = label_raw
        t3_err = num("Error_Pips")
        rows.append(dict(id=r.get("Sample_ID"), sym=r.get("Symbol"), tf=r.get("TF"),
                         leg=leg, n=num("Bars_CD"), mother=num("Mother_Pips"),
                         zone=num("Base_Zone_Pips"), rung=num("Rung_Pips"),
                         atr=num("ATR14_Pips"), label=label,
                         t3_err=t3_err, pip=pip,
                         turn=(r.get("Actual_Turn") or "").strip(),
                         prior=(r.get("Base_PrevLeg_Pips") or "").strip()))
    return rows


def features(row, use_base, use_n, use_rung, use_atr):
    """ln-space design row; None when a needed value is absent."""
    x = [1.0, math.log(row["legCD"])]
    if use_base:
        b = row["baseInput"] if row["baseInput"] > 0 else row["baseZone"]
        if b <= 0:
            return None
        x.append(math.log(b))
    if use_n:
        if row["nBarsCD"] <= 0:
            return None
        x.append(math.log(row["nBarsCD"]))
    if use_rung:
        if row["thRung"] <= 0:
            return None
        x.append(math.log(row["thRung"]))
    if use_atr:
        if row["ATR14"] <= 0:
            return None
        x.append(math.log(row["ATR14"]))
    return x


def fit_ols(X, y):
    w, *_ = np.linalg.lstsq(X, y, rcond=None)
    resid = y - X @ w
    k = X.shape[1]
    dof = len(y) - k
    if dof <= 0:
        return w, resid, dof, None
    s2 = float(resid @ resid) / dof
    cov = s2 * np.linalg.inv(X.T @ X)
    se = np.sqrt(np.diag(cov))
    return w, resid, dof, se


def loo_sigma(X, y):
    n = len(y)
    if n < X.shape[1] + 2:
        return float("nan")
    err = []
    for i in range(n):
        m = np.ones(n, bool)
        m[i] = False
        w, *_ = np.linalg.lstsq(X[m], y[m], rcond=None)
        err.append(float(y[i] - X[i] @ w))
    return float(np.std(err))


def needed_n(X, target=SE_TARGET, sigma=SIGMA_PRIOR):
    """Rows needed so each coefficient's SE reaches `target` (one-predictor bound)."""
    out = []
    for j in range(1, X.shape[1]):
        sd = float(np.std(X[:, j]))
        if sd <= 0:
            out.append(float("nan"))
            continue
        out.append((sigma / (target * sd)) ** 2)
    return out


def score(rows, pred):
    S = np.array([r["S"] for r in rows])
    e = np.log(S / pred)
    ratio = S / pred
    return dict(sigma=float(np.std(e)), med=float(np.median(np.abs(e))),
                bias=float(np.mean(e)),
                hit=float(np.mean((ratio >= 2.5) & (ratio <= 3.5))))


MODELS = [
    ("C_leg",   "Step = k*L",                  dict(base=0, n=0, rung=0, atr=0)),
    ("C_LB",    "Step = a*L^k*B^j",            dict(base=1, n=0, rung=0, atr=0)),
    ("C_LNB",   "Step = a*L^k*N^m*B^j",        dict(base=1, n=1, rung=0, atr=0)),
    ("C_LNBT",  "Step = a*L^k*N^m*B^j*TH^q",   dict(base=1, n=1, rung=1, atr=0)),
    ("C_full",  "Step = a*L^k*N^m*B^j*TH^q*ATR^r",
                dict(base=1, n=1, rung=1, atr=1)),
]


def main(argv):
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", default="")
    ap.add_argument("--json", default="")
    a = ap.parse_args(argv)

    paths = sources(a.source)
    if not paths:
        print("[curated] no Dataset.csv found.")
        print("  press M on a chart, then: node tools/th3-dataset-sync.js")
        return 2

    raw, dup = merge(paths)
    print(f"[curated] sources: {len(paths)}")
    for p in paths:
        print(f"  {p}")
    print(f"[curated] rows={len(raw)}  duplicate Sample_ID skipped={dup}")

    desc = describe(raw)
    print(f"\n{'id':<12}{'sym':<8}{'tf':<6}{'leg':>8}{'bars':>6}{'mother':>8}"
          f"{'zone':>8}{'rung':>8}{'atr':>7}  label")
    for d in desc:
        print(f"{d['id']:<12}{d['sym']:<8}{d['tf']:<6}{d['leg']:>8.1f}{d['n']:>6.0f}"
              f"{d['mother']:>8.1f}{d['zone']:>8.1f}{d['rung']:>8.1f}{d['atr']:>7.2f}  {d['label']}")

    labelled, stats = convert(raw)
    print(f"\n[labels] labelled rows={len(labelled)} of {len(raw)} "
          f"(unlabelled={stats['no_label']}, no_leg={stats['no_leg']})")
    if labelled:
        print(f"[labels] typed Mother base={stats['base']}  prior swing={stats['prior']}"
              f"  Ret={stats['ret']}")

    if not labelled:
        print("\n[NO FIT] every sample has an open/incomplete label "
              "(R_Turn_Pips not closed), so there is no target to learn from.")
        print("  Record samples after the reversal completes; the label closes then.")
        return 2

    syms = {r["symbol"] for r in labelled}
    tfs = {r["tf"] for r in labelled}
    print(f"[design] symbols={len(syms)} timeframes={len(tfs)}")
    if len(syms) < 2:
        print("  WARN: one symbol only - a per-symbol constant cannot be separated "
              "from the formula.")

    results = []
    for name, text, flags in MODELS:
        X, yy = [], []
        for r in labelled:
            x = features(r, flags["base"], flags["n"], flags["rung"], flags["atr"])
            if x is None:
                continue
            X.append(x)
            yy.append(math.log(r["S"]))
        k = len(X[0]) if X else 0
        need_rows = MIN_ROWS + MIN_EXTRA_PER_FEATURE * max(0, k - 2)
        if k == 0 or len(X) < need_rows:
            print(f"\n[{name}] skipped: {len(X)} usable rows for {k} parameters "
                  f"(needs {need_rows})")
            continue
        X = np.array(X, float)
        yy = np.array(yy, float)
        w, resid, dof, se = fit_ols(X, yy)
        if dof <= 0:
            print(f"\n[{name}] underdetermined (dof={dof}) - not quoted")
            continue
        used = [r for r in labelled
                if features(r, flags["base"], flags["n"], flags["rung"], flags["atr"])]
        pred = np.exp(X @ w)
        sc = score(used, pred)
        ss_tot = float(((yy - yy.mean()) ** 2).sum())
        r2 = 1.0 - float(resid @ resid) / ss_tot if ss_tot > 0 else float("nan")
        adj = 1.0 - (1.0 - r2) * (len(yy) - 1) / (len(yy) - X.shape[1]) if ss_tot > 0 else float("nan")
        tcrit = {1: 12.71, 2: 4.30, 3: 3.18, 4: 2.78, 5: 2.57, 6: 2.45, 7: 2.36,
                 8: 2.31, 9: 2.26, 10: 2.23, 15: 2.13, 20: 2.09, 30: 2.04}.get(dof, 1.96)
        ci = [(float(w[i]), float(w[i] - tcrit * se[i]), float(w[i] + tcrit * se[i]))
              for i in range(len(w))] if se is not None else []
        results.append(dict(name=name, text=text, n=len(yy), dof=int(dof),
                            coef=[c[0] for c in ci],
                            ci95=[[c[1], c[2]] for c in ci],
                            sigma=sc["sigma"], med=sc["med"], bias=sc["bias"],
                            hit=sc["hit"], r2=float(r2), adj_r2=float(adj),
                            loo=loo_sigma(X, yy), needed=needed_n(X)))
        print(f"\n[{name}] {text}")
        print(f"  n={len(yy)} dof={dof}  R2={r2:.3f} adjR2={adj:.3f}  "
              f"sigma={sc['sigma']:.3f} LOO_sigma={results[-1]['loo']:.3f}  "
              f"med|e|={sc['med']:.3f} bias={sc['bias']:+.3f} hit={sc['hit']:.1%}")
        names = ["const", "lnL", "lnB", "lnN", "lnTH", "lnATR"][:len(w)]
        for i, (nm, c) in enumerate(zip(names, ci)):
            print(f"  {nm:<6}{c[0]:+8.3f}  95% CI [{c[1]:+.3f}, {c[2]:+.3f}]")
        need = [x for x in results[-1]["needed"] if not math.isnan(x)]
        if need:
            print(f"  rows needed for SE<= {SE_TARGET:.2f} (prior sigma "
                  f"{SIGMA_PRIOR:.2f}): {int(math.ceil(max(need)))}")

    payload = dict(stamp=time.strftime("%Y-%m-%dT%H:%M:%S"), sources=paths,
                   rows=len(raw), labelled=len(labelled), stats=stats,
                   design=dict(symbols=sorted(syms), tfs=sorted(tfs)),
                   models=results)
    out = a.json or os.path.join(HERE, "runs", f"curated_{time.strftime('%Y%m%dT%H%M%S')}.json")
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, indent=1)
    print(f"\n[written] {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
