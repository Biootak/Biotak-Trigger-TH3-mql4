"""THE HALF-UNIT LAW — one formula for correction AND trend after B.

The trader's statement (2026-11-16):
  "one complete unit and one half unit move the market; behind the three-step
   rule there is a nested fractal law — each unit is halved, 0.333/0.666,
   binary division, nothing ever completes."

Translation into a testable claim:
  Let L  = the leg A->B (the complete unit at B)
  Let P  = the swing BEFORE the leg (the parent unit, halved into this one)
  The move after B is the geometric mean of the two, scaled by the 3-step
  whole-and-half ratio:

      R_hat = (3/2) * sqrt(L * P)        T3 = R_hat
      S     = (1/2) * sqrt(L * P)        T3 = 3*S , T5 = 5*S

  Averaging in LOG space with exponent 1/2 IS the binary division. When
  L << P (a small leg leaving a big prior swing) the step inherits the
  parent's scale -> TREND. When L >> P (a leg that consumed the parent) the
  step shrinks -> CORRECTION. One formula, no if/else, homogeneous degree 1.

The label R (distance from B to the reversal) is used ONLY to score.
Nothing here reads the future.

Usage: python scripts/fractal_half_unit.py data/leg_v5.csv
"""
from __future__ import annotations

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


def load(path):
    out = []
    for r in csv.DictReader(open(path, encoding="utf-8")):
        p = pip_of(r["symbol"])
        L = fnum(r, "legPips")
        R = fnum(r, "R") / p
        S = fnum(r, "S") / p
        Ret = fnum(r, "Ret") / p
        P = fnum(r, "basePrevLeg") / p
        B = fnum(r, "baseSize") / p
        if min(L, R, S, P, B) <= 0:
            continue
        out.append(dict(sym=r["symbol"], L=L, R=R, S=S, Ret=Ret, P=P, B=B))
    return out


def report(name, L, P, R, S, Ret):
    step = 0.5 * np.sqrt(L * P)
    t3 = 3.0 * step
    hit = R >= t3
    rule = Ret >= step
    err = np.abs(np.log(np.maximum(t3, 1e-9) / np.maximum(R, 1e-9)))
    err_s = np.abs(np.log(np.maximum(step, 1e-9) / np.maximum(S, 1e-9)))
    rho = L / P
    print(f"\n{name}   n={len(L)}")
    print(f"  S = 0.5*sqrt(L*P)   T3 = 1.5*sqrt(L*P) = 3S")
    print(f"  T3 filled before turn : {100*hit.mean():.1f}%")
    print(f"  Ret >= 1 step         : {100*rule.mean():.1f}%")
    print(f"  BOTH rules            : {100*np.mean(hit & rule):.1f}%")
    print(f"  median |ln(T3/R)|     : {np.median(err):.3f}  (x{math.exp(np.median(err)):.2f})")
    print(f"  median |ln(S/S*)|     : {np.median(err_s):.3f}")
    print(f"  within 25% of S*      : {100*np.mean(err_s <= .25):.1f}%")
    print("  regime split (known at B, rho = L/P):")
    for lo, hi, label in [(0, 0.5, "TREND  L<0.5P"), (0.5, 1, "trend-ish"),
                          (1, 2, "corr-ish"), (2, 1e9, "CORRECTION L>2P")]:
        m = (rho >= lo) & (rho < hi)
        if m.sum() < 20:
            continue
        print(f"    {label:<20} n={m.sum():4}  med R/L={np.median(R[m]/L[m]):5.2f}"
              f"  med step/L={np.median(step[m]/L[m]):5.2f}  T3 hit={100*hit[m].mean():5.1f}%")


def main():
    rows = load("data/leg_v5.csv")
    L = np.array([r["L"] for r in rows])
    P = np.array([r["P"] for r in rows])
    R = np.array([r["R"] for r in rows])
    S = np.array([r["S"] for r in rows])
    Ret = np.array([r["Ret"] for r in rows])
    sym = np.array([r["sym"] for r in rows])

    report("ALL 4,162 LEGS", L, P, R, S, Ret)

    # Walk-forward style: fit the coefficient on the first 70% by row order,
    # score the last 30%. The SHAPE (1/2) is fixed by the trader's rule.
    cut = int(len(L) * 0.7)
    print("\nCOEFFICIENT CHECK — is 1/2 the right constant? (fit on first 70%)")
    fit = np.sqrt(L[:cut] * P[:cut])
    c = float(np.mean(S[:cut] / fit))
    print(f"  fitted c = {c:.4f}   (nested-halving prediction 0.5)")
    step_test = c * np.sqrt(L[cut:] * P[cut:])
    err = np.abs(np.log(step_test / S[cut:]))
    print(f"  held-out n={len(step_test)}  med |ln(S/S*)|={np.median(err):.3f}"
          f"  within25%={100*np.mean(err<=.25):.1f}%")

    print("\nPER-SYMBOL (does the same 1/2 hold everywhere?)")
    for s in sorted(set(sym)):
        m = sym == s
        if m.sum() < 50:
            continue
        step = 0.5 * np.sqrt(L[m] * P[m])
        e = np.abs(np.log(step / S[m]))
        hit = R[m] >= 3 * step
        print(f"  {s:<8} n={m.sum():4}  med|ln|={np.median(e):.3f}"
              f"  within25%={100*np.mean(e<=.25):4.1f}%  T3hit={100*hit.mean():5.1f}%")

    print("\nCURATED M-KEY SAMPLES (ground truth typed by the trader)")
    curated = [("S3", 28.6, 47.9, 60.5, 32.0),
               ("S4", 293.1, 114.1, 354.0, 664.0),
               ("S5", 430.5, 250.3, 497.0, 390.0)]
    for name, l, p, rr, ret in curated:
        step = 0.5 * math.sqrt(l * p)
        print(f"  {name}: S=0.5*sqrt({l:.1f}*{p:.1f})={step:.1f}p"
              f"  T3=3S={3*step:.1f}  real R={rr:.1f}  err={100*(3*step-rr)/rr:+.1f}%"
              f"  Ret={ret:.0f} >= S: {'yes' if ret>=step else 'NO'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
