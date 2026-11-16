"""NESTED-BASE FRACTAL FIT — which power law in (L, P, B) holds out?

Official score = the project's judge metric:
  sigma = sd(ln(R / (3*Step))),  hit = P(2.5 <= R/Step <= 3.5)
Fitted on the FIRST 70% by row order, scored on the LAST 30% (no future leak).

Shapes are homogeneous degree 1 (so a pip is a pip on gold and on EURUSD):
  S = c * L^a * P^b * B^(1-a-b)
Exponent grid uses the binary/third fractions the trader named: 0,1/4,1/3,1/2,
2/3,3/4,1. The coefficient c is the only fitted number.

Usage: python scripts/base_fractal_fit.py data/leg_v5.csv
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
        R = fnum(r, "R") / p
        if min(L, P, B, R) <= 0:
            continue
        out.append((L, P, B, R, r["symbol"]))
    return out


GRID = (0.0, 1/4, 1/3, 1/2, 2/3, 3/4, 1.0)


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "data/leg_v5.csv"
    rows = load(path)
    L = np.array([r[0] for r in rows]); P = np.array([r[1] for r in rows])
    B = np.array([r[2] for r in rows]); R = np.array([r[3] for r in rows])
    sym = np.array([r[4] for r in rows])
    n = len(rows)
    cut = int(n * 0.7)
    tr = np.arange(cut); te = np.arange(cut, n)
    print(f"rows={n}  train={len(tr)}  held-out={len(te)}")

    def metric(pred, idx):
        rr = np.log(R[idx] / (3 * pred[idx]))
        hit = np.mean((R[idx] / pred[idx] >= 2.5) & (R[idx] / pred[idx] <= 3.5))
        return rr.std(), 100 * hit

    out = []
    for a in GRID:
        for b in GRID:
            c = 1 - a - b
            if c < -1e-9:
                continue
            shape = np.power(L, a) * np.power(P, b) * np.power(B, c)
            # fit coefficient as geometric mean of Step_own/shape on train.
            # Step_own = min(R/3, Ret) is not loaded here; use R/3 (S* equals
            # R/3 on 88% of rows and the difference only scales c, not shape).
            step_train = R[tr] / 3.0
            cf = float(np.exp(np.mean(np.log(step_train / shape[tr]))))
            pred = cf * shape
            s_tr, h_tr = metric(pred, tr)
            s_te, h_te = metric(pred, te)
            out.append((s_te, h_te, s_tr, h_tr, a, b, c, cf))

    out.sort()
    print("\nTOP 15 by held-out sigma (a=leg, b=parent, c=base exponent):")
    print(f"  {'a':>5} {'b':>5} {'c':>5} {'c0':>9} | {'tr sd':>7} {'tr hit':>7} | {'te sd':>7} {'te hit':>7}")
    for s_te, h_te, s_tr, h_tr, a, b, c, cf in out[:15]:
        print(f"  {a:5.3f} {b:5.3f} {c:5.3f} {cf:9.4f} | {s_tr:7.3f} {h_tr:6.1f}% | {s_te:7.3f} {h_te:6.1f}%")

    print("\nNAMED SHAPES:")
    named = [
        ("installed 0.5*sqrt(L*P)", 0.0, 0.5, 0.5),
        ("B alone", 0.0, 0.0, 1.0),
        ("sqrt(B*L)", 0.5, 0.0, 0.5),
        ("sqrt(B*P)", 0.0, 0.5, 0.5),
        ("nested sqrt(B*sqrt(LP))", 0.25, 0.25, 0.5),
        ("(L*P*B)^(1/3)", 1/3, 1/3, 1/3),
        ("B*sqrt(L/P)", 0.5, -0.5, 1.0),
    ]
    for nm, a, b, c in named:
        shape = np.power(L, a) * np.power(P, b) * np.power(B, c)
        cf = float(np.exp(np.mean(np.log((R[tr] / 3) / shape[tr]))))
        pred = cf * shape
        s_tr, h_tr = metric(pred, tr)
        s_te, h_te = metric(pred, te)
        print(f"  {nm:<28} c0={cf:8.4f} | tr {s_tr:.3f}/{h_tr:5.1f}% | te {s_te:.3f}/{h_te:5.1f}%")

    print("\nPER-SYMBOL for the nested shape sqrt(B*sqrt(LP)):")
    a, b, c = 0.25, 0.25, 0.5
    shape = np.power(L, a) * np.power(P, b) * np.power(B, c)
    cf = float(np.exp(np.mean(np.log((R[tr] / 3) / shape[tr]))))
    pred = cf * shape
    for s in sorted(set(sym)):
        m = sym == s
        if m.sum() < 60:
            continue
        e = np.log(R[m] / (3 * pred[m]))
        hit = np.mean((R[m] / pred[m] >= 2.5) & (R[m] / pred[m] <= 3.5))
        print(f"  {s:<8} n={m.sum():4} sd={e.std():.3f} hit={100*hit:5.1f}%")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
