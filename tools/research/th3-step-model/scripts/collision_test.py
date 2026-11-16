"""Judge the STEP on collision rows only, with only what is known at B.

The previous study pooled every zigzag leg, including the majority that never
touched a past shelf; that is what pushed sigma to 1.08. Here every candidate is
a number you can compute the instant B prints:

    T3AtrPips = 3 * 1.61 * ATR of the leg's own TF
    T3Oct     = 3/8 of the leg           (T3 on 0.382, T5 on 0.618)
    T3Imp     = 3 * base^2 / leg

No column here reads the future: the target R (the move to the reversal) is used
only to SCORE them.
"""
from __future__ import annotations

import argparse
import csv
import math

import numpy as np

CANDIDATES = [
    ("T3AtrPips", "ATR law  3x1.61xATR"),
    ("T3Oct", "octave   leg*3/8"),
    ("T3Imp", "impulse  3*base^2/leg"),
]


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


def report(rows, title):
    if not rows:
        print(f"  {title}: no rows")
        return
    print(f"  {title}  n={len(rows)}")
    print(f"    {'candidate':<26}{'med|ln(T3/R)|':>15}{'miss x':>8}"
          f"{'hit<=R':>8}{'within 25%':>12}{'3up+1back':>11}")
    for key, label in CANDIDATES:
        errs, hit, near, rule = [], [], [], []
        for r in rows:
            t3, R, S = r[key], r["_R"], r["_S"]
            if t3 <= 0 or R <= 0:
                continue
            errs.append(abs(math.log(t3 / R)))
            hit.append(1 if t3 <= R else 0)
            near.append(1 if 0.75 <= t3 / R <= 1.25 else 0)
            rule.append(1 if t3 / 3.0 <= S else 0)
        if not errs:
            continue
        print(f"    {label:<26}{np.median(errs):>15.3f}"
              f"{math.exp(np.median(errs)):>8.2f}"
              f"{100*np.mean(hit):>7.1f}%{100*np.mean(near):>11.1f}%"
              f"{100*np.mean(rule):>10.1f}%")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--tol", type=float, nargs="*", default=[0.25, 0.5, 1.0, 2.0],
                    help="collision tolerance, in units of the base's own height")
    a = ap.parse_args()

    raw = list(csv.DictReader(open(a.csv, encoding="utf-8")))
    rows = []
    for r in raw:
        sym = r["symbol"]
        pip = pip_of(sym)
        d = {
            "sym": sym, "tf": r.get("tf", ""),
            "_R": fnum(r, "R") / pip,
            "_S": fnum(r, "S") / pip,
            "base": fnum(r, "baseSize") / pip,
            "leg": fnum(r, "legPips"),
            "ov": fnum(r, "overshootPips"),
            "coll": int(fnum(r, "collision")),
            "legTF": fnum(r, "legTF"),
        }
        for key, _ in CANDIDATES:
            d[key] = fnum(r, key)
        if d["_R"] <= 0:
            continue
        rows.append(d)

    print(f"rows: {len(rows)}   with a shelf: {sum(1 for r in rows if r['leg'] > 0)}")
    print(f"collision column (|overshoot| <= base height): "
          f"{sum(r['coll'] for r in rows)} rows "
          f"({100*np.mean([r['coll'] for r in rows]):.1f}%)\n")

    print("ALL ROWS (the contaminated set the old study used):")
    report(rows, "")
    print()

    print("COLLISION SWEEP — tolerance as a multiple of the base's own height:")
    for k in a.tol:
        sub = [r for r in rows if r["base"] > 0 and abs(r["ov"]) <= k * r["base"]]
        print(f"\n|overshoot| <= {k:g} x base")
        report(sub, "")

    print("\nDISTRIBUTION of the overshoot (pips), to choose the band from data:")
    ov = np.array([r["ov"] for r in rows if r["leg"] > 0])
    for q in (5, 25, 50, 75, 95):
        print(f"  q{q:<3}{np.percentile(ov, q):>10.1f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
