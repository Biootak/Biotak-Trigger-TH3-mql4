"""Measure the proposed 1-Leg + Manual Base pipeline on the exported legs.

The proposal claims (a) the leg's prior-swing recovery ratio `rho = L / L_prior`
decides the step through `S_wave = L / (8 * rho^1.3)`, and (b) the typed base
divides through a continuous ramp before the geometric mean.

This script answers what the data can answer, on the SAME rows and the SAME
scoring as `collision_test.py`:

  1. does rho carry information about R / L at all (median R/L per rho bucket)?
  2. how do the candidate T3s score: octave L*3/8, ATR, rho^1.3, rho^1.0, rho^1.6?

`basePrevLeg` is the exporter's "height of the structural swing immediately
before the leg" (tools/th3-abcd-export.py:66) — the same quantity the proposal
calls `L_prior`, so rho is computable for 4162 of 4184 rows.

Nothing here touches the product. It reads a CSV and prints numbers.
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


def score(rows, key):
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
        return None
    return (np.median(errs), math.exp(np.median(errs)),
            100 * np.mean(hit), 100 * np.mean(near), 100 * np.mean(rule), len(errs))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv", nargs="?",
                    default="data/leg_v5.csv")
    a = ap.parse_args()

    rows = []
    for r in csv.DictReader(open(a.csv, encoding="utf-8")):
        pip = pip_of(r["symbol"])
        leg = fnum(r, "legPips")
        # basePrevLeg is a PRICE distance (like baseZone); legPips is pips.
        # Without this division rho is pips/price and clamps to 1.0 on every row.
        prior = fnum(r, "basePrevLeg") / pip
        rho = max(0.25, min(1.0, leg / prior)) if prior > 0 and leg > 0 else 1.0
        d = {
            "sym": r["symbol"], "tf": r.get("tf", ""),
            "_R": fnum(r, "R") / pip,
            "_S": fnum(r, "S") / pip,
            "base": fnum(r, "baseSize") / pip,
            "leg": leg,
            "prior": prior,
            "rho": rho,
            "ov": fnum(r, "overshootPips"),
            "coll": int(fnum(r, "collision")),
        }
        d["T3Oct"] = 3 * leg / 8.0
        d["T3Atr"] = fnum(r, "T3AtrPips")
        for e in (1.0, 1.3, 1.6):
            d[f"T3rho{e}"] = 3 * leg / (8.0 * (rho ** e)) if leg > 0 else 0.0
        if d["_R"] <= 0 or d["leg"] <= 0:
            continue
        rows.append(d)

    print(f"rows with R and leg: {len(rows)}")
    withprior = [r for r in rows if r["prior"] > 0]
    print(f"with a prior swing (rho real): {len(withprior)} "
          f"({100*len(withprior)/max(1,len(rows)):.1f}%)")
    print(f"typed base present (baseInput>0): 0 by export — see report\n")

    keys = [("T3Oct", "octave  3*leg/8"),
            ("T3Atr", "ATR     3*1.61*ATR"),
            ("T3rho1.0", "rho^1.0 3*leg/(8rho)"),
            ("T3rho1.3", "rho^1.3 3*leg/(8rho^1.3)"),
            ("T3rho1.6", "rho^1.6 3*leg/(8rho^1.6)")]

    subsets = [("ALL ROWS", rows),
               ("COLLISION <=1.0 x base",
                [r for r in rows if r["base"] > 0 and abs(r["ov"]) <= r["base"]])]

    for title, sub in subsets:
        print(f"\n{title}  n={len(sub)}")
        print(f"  {'candidate':<24}{'med|ln(T3/R)|':>15}{'miss x':>8}"
              f"{'hit<=R':>8}{'within25%':>11}{'3up+1back':>11}")
        for key, label in keys:
            s = score(sub, key)
            if not s:
                continue
            med, missx, hit, near, rule, n = s
            print(f"  {label:<24}{med:>15.3f}{missx:>8.2f}"
                  f"{hit:>7.1f}%{near:>10.1f}%{rule:>10.1f}%")

    print("\nDOES RHO DECIDE R / L ?  (collision rows, rho buckets)")
    sub = [r for r in withprior
           if r["base"] > 0 and abs(r["ov"]) <= r["base"]]
    buckets = [(0.25, 0.50), (0.50, 0.70), (0.70, 0.85), (0.85, 1.01)]
    print(f"  {'rho':<14}{'n':>6}{'med R/L':>10}{'med R/(3.44L)':>15}")
    for lo, hi in buckets:
        b = [r for r in sub if lo <= r["rho"] < hi]
        if not b:
            continue
        rl = np.median([r["_R"] / r["leg"] for r in b])
        print(f"  [{lo:.2f},{hi:.2f}){'':<3}{len(b):>6}{rl:>10.2f}{rl/3.44:>15.2f}")

    rho = np.array([r["rho"] for r in sub])
    rl = np.array([r["_R"] / r["leg"] for r in sub])
    if len(rho) > 10:
        print(f"  pearson(rho, R/L) = {np.corrcoef(rho, rl)[0,1]:+.3f}"
              f"   spearman = {np.corrcoef(np.argsort(np.argsort(rho)), np.argsort(np.argsort(rl)))[0,1]:+.3f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
