"""Test the locked formula R = Leg + Base on 4,184 legs instead of 10 photos.

The nine images gave four exact hits for

    D_hat = Leg + Base        (Step = (Leg + Base) / 3,  T3 = B +- D_hat)

The same claim can be tested with real statistical power on the exported legs,
because leg_v5.csv already carries all three numbers at B:

    legPips   the impulse leg into B
    baseSize  the base's own height
    R         the distance from B to the reversal (the label, used only to score)

What settles it is one regression through the origin:

    R = a * Leg + b * Base

  a ~= 1, b ~= 1     -> the locked formula is the law
  a ~= 1, b ~= 0.25  -> the other cluster in the table is the law
  b ~= 0             -> the base does not extend the move at all

No threshold, no binning, no if/else: two coefficients and their confidence
intervals. The candidate laws are then scored the way the images were scored
(|error| <= 5% / 20%), so the numbers are directly comparable to the table.

Usage:
    python scripts/plus_test.py data/leg_v5.csv
"""
from __future__ import annotations

import argparse
import csv
import math

import numpy as np


def pip_of(sym: str) -> float:
    s = sym.upper()
    if s.startswith("XAU") or s.startswith("GOLD"):
        return 0.1
    if s.endswith("JPY"):
        return 0.01
    return 0.0001


def fnum(r, k):
    try:
        v = float(r.get(k, "") or 0.0)
    except ValueError:
        return 0.0
    return v if math.isfinite(v) else 0.0


def load(path, collision_only=True):
    L, B, R, sym, atr = [], [], [], [], []
    for r in csv.DictReader(open(path, encoding="utf-8")):
        if collision_only and int(fnum(r, "collision")) != 1:
            continue
        pip = pip_of(r["symbol"])
        leg = fnum(r, "legPips")
        base = fnum(r, "baseSize") / pip
        rr = fnum(r, "R") / pip
        a = fnum(r, "ATR14") / pip
        if leg <= 0 or base <= 0 or rr <= 0:
            continue
        L.append(leg); B.append(base); R.append(rr); sym.append(r["symbol"]); atr.append(a)
    return (np.array(L), np.array(B), np.array(R), np.array(sym), np.array(atr))


def fit_origin(L, B, R):
    """Least squares R = a*L + b*B with no intercept (both are lengths)."""
    X = np.column_stack([L, B])
    coef, *_ = np.linalg.lstsq(X, R, rcond=None)
    pred = X @ coef
    ss_res = float(((R - pred) ** 2).sum())
    ss_tot = float(((R - R.mean()) ** 2).sum())
    resid = R - pred
    n, k = len(R), 2
    sigma2 = ss_res / max(1, n - k)
    cov = sigma2 * np.linalg.inv(X.T @ X)
    se = np.sqrt(np.diag(cov))
    return coef, se, 1.0 - ss_res / ss_tot, float(np.std(np.log(np.maximum(pred, 1e-9) / R)))


def score(name, pred, R):
    ratio = pred / R
    e = np.abs(ratio - 1.0)
    print(f"  {name:<28}{np.median(ratio):>8.2f}"
          f"{100*np.mean(e <= 0.05):>8.1f}%{100*np.mean(e <= 0.20):>8.1f}%"
          f"{100*np.mean(e <= 0.35):>8.1f}%{np.std(np.log(ratio)):>8.3f}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--all-rows", action="store_true")
    a = ap.parse_args()

    L, B, R, sym, atr = load(a.csv, collision_only=not a.all_rows)
    print(f"rows: {len(R)}"
          f"{'  (every leg)' if a.all_rows else '  (collision rows)'}")

    coef, se, r2, sd = fit_origin(L, B, R)
    print("\nTHE DECIDING FIT   R = a*Leg + b*Base")
    print(f"  a = {coef[0]:.3f} +- {1.96*se[0]:.3f}")
    print(f"  b = {coef[1]:.3f} +- {1.96*se[1]:.3f}")
    print(f"  R^2 = {r2:.3f}   sigma(ln(pred/R)) = {sd:.3f}")

    print("\nCANDIDATE LAWS, scored like the nine images "
          "(share of rows inside 5% / 20% / 35%)")
    print(f"  {'law':<28}{'med ratio':>8}{'<=5%':>8}{'<=20%':>8}{'<=35%':>8}{'sd':>8}")
    score("R = Leg + Base", L + B, R)
    score("R = Leg + Base/4", L + B / 4.0, R)
    score("R = Leg", L, R)
    score("R = 2*Leg", 2.0 * L, R)
    score("R = Leg + 2*Base", L + 2.0 * B, R)
    score("R = 1.61*3*ATR (shipped)", 3.0 * 1.61 * atr, R)
    score("R = a*Leg + b*Base (fitted)", coef[0] * L + coef[1] * B, R)

    print("\nPER SYMBOL  (does one pair of coefficients hold everywhere?)")
    print(f"  {'symbol':<8}{'n':>6}{'a':>9}{'b':>9}{'R^2':>8}")
    for s in sorted(set(sym)):
        m = sym == s
        if m.sum() < 50:
            continue
        c, _, r2s, _ = fit_origin(L[m], B[m], R[m])
        print(f"  {s:<8}{int(m.sum()):>6}{c[0]:>9.3f}{c[1]:>9.3f}{r2s:>8.3f}")

    print("\nTHE CASE THE TABLES FLAGGED  (Base > Leg):")
    m = B > L
    if m.sum() >= 20:
        c, _, r2s, _ = fit_origin(L[m], B[m], R[m])
        print(f"  n={int(m.sum())}   R = {c[0]:.3f}*Leg + {c[1]:.3f}*Base   R^2={r2s:.3f}")
        for name, pred in (("Leg + Base", L[m] + B[m]), ("Leg + Base/4", L[m] + B[m] / 4.0)):
            print(f"    {name:<14} median ratio {np.median(pred / R[m]):.2f}  "
                  f"<=20%: {100*np.mean(np.abs(pred / R[m] - 1) <= 0.20):.0f}%")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
