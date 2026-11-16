"""FAIR COMPARISON of the three candidate step laws on the same held-out rows.

  A  installed  : S = 0.5*sqrt(L*P)
  B  on chart   : S = c * B^(2/3) * L^(1/3)   (c fitted, and literal 0.25)
  C  nested     : S = c * sqrt(B*sqrt(L*P))   (c fitted, and literal 1/3)

Coefficient fitted on the FIRST 70% against the label S* = min(R/3, Ret).
Scored on the LAST 30%. Judge metric = sd(ln(R/(3*S))), hit = R/S in [2.5,3.5].
"""
from __future__ import annotations

import csv
import math
import sys

import numpy as np


def fnum(r, k):
    try:
        v = float(r.get(k, "") or 0.0)
    except ValueError:
        return 0.0
    return v if math.isfinite(v) else 0.0


def pip_of(sym):
    s = sym.upper()
    if s.startswith("XAU") or s.startswith("GOLD"):
        return 0.1
    if s.endswith("JPY"):
        return 0.01
    return 0.0001


def load(path):
    out = []
    for r in csv.DictReader(open(path, encoding="utf-8")):
        p = pip_of(r["symbol"])
        L = fnum(r, "legPips"); P = fnum(r, "basePrevLeg") / p
        B = fnum(r, "baseSize") / p; S = fnum(r, "S") / p
        R = fnum(r, "R") / p; Ret = fnum(r, "Ret") / p
        if min(L, P, B, S, R) <= 0:
            continue
        out.append((L, P, B, S, R, Ret))
    return out


def main():
    rows = load(sys.argv[1] if len(sys.argv) > 1 else "data/leg_v5.csv")
    L, P, B, S, R, Ret = (np.array([r[i] for r in rows]) for i in range(6))
    n = len(rows); cut = int(n * 0.7)
    te = np.arange(cut, n)
    print(f"rows={n}  held-out={len(te)}")

    shapes = {
        "A installed 0.5*sqrt(LP)": 0.5 * np.sqrt(L * P),
        "B 0.25*B^(2/3)*L^(1/3)": np.power(B, 2/3) * np.power(L, 1/3),
        "C sqrt(B*sqrt(LP))": np.sqrt(B * np.sqrt(L * P)),
    }
    fixed = {"A installed 0.5*sqrt(LP)": 1.0,
             "B 0.25*B^(2/3)*L^(1/3)": 0.25,
             "C sqrt(B*sqrt(LP))": 1/3}
    print(f"\n{'law':<28} {'c_fit':>7} | "
          f"{'sd ln':>6} {'med|ln|':>7} {'<25%':>6} | {'judge sd':>8} {'hit':>6} {'T3fill':>7} {'both':>6}")
    for nm, sh in shapes.items():
        cf = float(np.exp(np.mean(np.log(S[:cut] / sh[:cut]))))
        for label, c in (("fit", cf), ("literal", fixed[nm])):
            pred = c * sh
            e = np.log(S[te] / pred[te])
            judge_sd = np.std(np.log(R[te] / (3 * pred[te])))
            ratio = R[te] / pred[te]
            hit = np.mean((ratio >= 2.5) & (ratio <= 3.5))
            fill = np.mean(R[te] >= 3 * pred[te])
            both = np.mean((R[te] >= 3 * pred[te]) & (Ret[te] >= pred[te]))
            print(f"{nm:<28} {c:7.4f} | {e.std():6.3f} {np.median(np.abs(e)):7.3f}"
                  f" {100*np.mean(np.abs(e)<=.25):5.1f}% | {judge_sd:8.3f}"
                  f" {100*hit:5.1f}% {100*fill:6.1f}% {100*both:5.1f}%")
            if nm.startswith("A"):
                break
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
