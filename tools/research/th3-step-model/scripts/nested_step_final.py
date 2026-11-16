"""FINAL LAW CANDIDATE — S = c * sqrt(B * sqrt(L*P)), fitted on the label S*.

One formula, no regime branch. Exponents 1/4, 1/4, 1/2 = nested binary halving.
Coefficient fitted on the first 70% by row order, scored on the last 30%.

Usage: python scripts/nested_step_final.py data/leg_v5.csv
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
        L = fnum(r, "legPips")
        P = fnum(r, "basePrevLeg") / p
        B = fnum(r, "baseSize") / p
        S = fnum(r, "S") / p
        R = fnum(r, "R") / p
        if min(L, P, B, S, R) <= 0:
            continue
        out.append((L, P, B, S, R, r["symbol"]))
    return out


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "data/leg_v5.csv"
    rows = load(path)
    L, P, B = (np.array([r[i] for r in rows]) for i in (0, 1, 2))
    S, R = (np.array([r[i] for r in rows]) for i in (3, 4))
    n = len(rows); cut = int(n * 0.7)
    tr = np.arange(cut); te = np.arange(cut, n)
    print(f"rows={n}  train={len(tr)}  held-out={len(te)}")

    inner = np.sqrt(L * P)
    shape = np.sqrt(B * inner)
    c_fit = float(np.exp(np.mean(np.log(S[tr] / shape[tr]))))
    print(f"\nS* = c * sqrt(B * sqrt(L*P))     c_fit(train) = {c_fit:.6f}")
    print(f"  1/3 = {1/3:.6f}   diff = {100*(c_fit-1/3)/(1/3):+.2f}%")

    def verdict(c, idx):
        pred = c * shape
        e = np.log(S[idx] / pred[idx])
        sigma = np.std(np.log(R[idx] / (3 * pred[idx])))
        hit = np.mean((R[idx] / pred[idx] >= 2.5) & (R[idx] / pred[idx] <= 3.5))
        return (np.std(e), np.median(np.abs(e)), 100*np.mean(np.abs(e) <= .25),
                sigma, 100*hit)

    old = 0.5 * inner
    for nm, pred_fun in [("installed 0.5*sqrt(L*P)", lambda i: old),
                         ("nested, c = fitted", lambda i: c_fit * shape),
                         ("nested, c = 1/3", lambda i: (1/3) * shape)]:
        print(f"\n{nm}")
        for tag, idx in [("train", tr), ("held-out", te)]:
            if "installed" in nm:
                pred = old
                e = np.log(S[idx] / pred[idx])
                sigma = np.std(np.log(R[idx] / (3 * pred[idx])))
                hit = np.mean((R[idx] / pred[idx] >= 2.5) & (R[idx] / pred[idx] <= 3.5))
                vals = (np.std(e), np.median(np.abs(e)), 100*np.mean(np.abs(e) <= .25),
                        sigma, 100*hit)
            else:
                vals = verdict((c_fit if "fitted" in nm else 1/3), idx)
            print(f"  {tag:<9} sd(ln S/pred)={vals[0]:.3f} med|ln|={vals[1]:.3f}"
                  f" within25%={vals[2]:5.1f}%  judge sd={vals[3]:.3f} hit={vals[4]:5.1f}%")

    print("\nMULTIPLIER IDENTITY — U = sqrt(L*P)/B and m = S*/B = c*sqrt(U):")
    U = inner / B
    m = S / B
    print(f"  median U = {np.median(U):.3f}   median m = {np.median(m):.3f}")
    print(f"  med |ln(m / (c_fit*sqrt(U)))| = {np.median(np.abs(np.log(m/(c_fit*np.sqrt(U))))):.3f}")
    print("  m at the DSI halving grid U = 2^k (k=-2..2):")
    for k in range(-2, 3):
        u = 2.0 ** k
        print(f"    U=2^{k:+d}={u:5.2f} -> m={c_fit*math.sqrt(u):.3f}"
              f"   1/3={1/3:.3f} 1/2=.5 2/3=.667")

    print("\nPER-SYMBOL (nested, c_fit):")
    sym = np.array([r[5] for r in rows])
    for s in sorted(set(sym)):
        msk = sym == s
        if msk.sum() < 60:
            continue
        pred = c_fit * shape
        e = np.log(S[msk] / pred[msk])
        sigma = np.std(np.log(R[msk] / (3 * pred[msk])))
        hit = np.mean((R[msk] / pred[msk] >= 2.5) & (R[msk] / pred[msk] <= 3.5))
        print(f"  {s:<8} n={msk.sum():4} sd(ln)={e.std():.3f} judge sd={sigma:.3f} hit={100*hit:5.1f}%")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
