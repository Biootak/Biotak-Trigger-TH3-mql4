"""Search for ONE step law that also says correction vs trend after B.

The trader's requirement (2026-11-16):
  one formula, every scenario of (leg A->B + mother base),
  deciding the step AND whether the move after B is a correction or a new trend.

Everything here is computed at B. The label R (distance to the reversal) is
used ONLY to score. rho = leg / prior-swing is the candidate regime variable:
a leg that ends a prior swing of similar size is a correction; a leg much
smaller than its prior swing leaves room for continuation.

Usage: python scripts/regime_unified.py data/leg_v5.csv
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
        Ret = fnum(r, "Ret") / p
        S = fnum(r, "S") / p
        B = fnum(r, "baseSize") / p
        prior = fnum(r, "basePrevLeg") / p
        if min(L, R, S, B) <= 0:
            continue
        out.append(dict(sym=r["symbol"], L=L, R=R, Ret=Ret, S=S, B=B,
                        prior=prior,
                        rho=L / prior if prior > 0 else np.nan,
                        ov=fnum(r, "overshootPips"),
                        er=fnum(r, "ER"), bars=fnum(r, "legBars"),
                        atr=fnum(r, "ATR_legTF") / p))
    return out


def main():
    rows = load("data/leg_v5.csv")
    L = np.array([r["L"] for r in rows])
    R = np.array([r["R"] for r in rows])
    S = np.array([r["S"] for r in rows])
    Ret = np.array([r["Ret"] for r in rows])
    B = np.array([r["B"] for r in rows])
    rho = np.array([r["rho"] for r in rows])
    rl = R / L
    print(f"rows {len(rows)}  prior-present {np.isfinite(rho).sum()}")

    # ---- 1. rho (raw, not clamped) vs regime -----------------------------
    print("\nRHO (leg / prior-swing) AS REGIME VARIABLE")
    print(f"  {'rho band':<16}{'n':>6}{'med R/L':>10}{'corr%':>8}{'trend%':>8}")
    bands = [(0, .25), (.25, .5), (.5, .7), (.7, .85), (.85, 1.0),
             (1.0, 1.25), (1.25, 1.6), (1.6, 2.5), (2.5, 99)]
    for lo, hi in bands:
        m = np.isfinite(rho) & (rho >= lo) & (rho < hi)
        if m.sum() < 30:
            continue
        print(f"  [{lo:4.2f},{hi:5.2f}){'':<4}{m.sum():>6}{np.median(rl[m]):>10.2f}"
              f"{100*np.mean(rl[m] < 1):>8.0f}{100*np.mean(rl[m] >= 2):>8.0f}")

    ok = np.isfinite(rho)
    lr = np.log(rho[ok])
    lrl = np.log(rl[ok])
    c = np.corrcoef(lr, lrl)[0, 1]
    slope, inter = np.polyfit(lr, lrl, 1)
    print(f"  log-log fit: ln(R/L) = {inter:+.3f} {slope:+.3f}*ln(rho)   r={c:+.3f}")
    print(f"  => R_hat = {math.exp(inter):.3f} * L * rho^({slope:+.3f})")

    # ---- 2. score ONE law: S = c*L*rho^a --------------------------------
    print("\nONE-LAW CANDIDATES  (T3 = 3S <= R -> hit; Ret >= S -> rule)")
    print(f"  {'law':<34}{'hit%':>8}{'rule%':>8}{'both%':>8}{'E':>9}")

    def score(name, pred):
        hit = R >= 3 * pred
        rule = Ret >= pred
        e = float(np.mean(pred[hit]))
        print(f"  {name:<34}{100*hit.mean():>8.1f}{100*rule.mean():>8.1f}"
              f"{100*np.mean(hit & rule):>8.1f}{e:>9.1f}")

    for a in (-0.8, -0.6, -0.4, -0.3, -0.2, 0.0):
        r2 = np.where(ok, np.clip(rho, 0.25, 4.0), 1.0)
        for cst in (0.25, 0.33, 0.375, 0.5, 0.67):
            if a == 0.0 and cst not in (0.375,):
                continue
            score(f"S={cst:.3f}*L*rho^({a:+.1f})", cst * L * r2 ** a)

    # ---- 3. the base as a SECOND regime input ----------------------------
    # rho missing -> fall back to base/leg. Check what base/leg says.
    print("\nBASE/LEG AS REGIME VARIABLE (all rows)")
    br = B / L
    bands2 = [(0, .3), (.3, .5), (.5, .8), (.8, 1.2), (1.2, 2), (2, 4), (4, 99)]
    for lo, hi in bands2:
        m = (br >= lo) & (br < hi)
        if m.sum() < 30:
            continue
        print(f"  [{lo:4.2f},{hi:5.2f}){'':<4}{m.sum():>6}{np.median(rl[m]):>10.2f}"
              f"{100*np.mean(rl[m] < 1):>8.0f}{100*np.mean(rl[m] >= 2):>8.0f}")

    # ---- 4. two-feature fit ----------------------------------------------
    X = np.column_stack([np.ones(ok.sum()), np.log(L[ok]),
                         np.log(np.clip(rho[ok], .25, 4)), np.log(B[ok] / L[ok])])
    y = np.log(S[ok])
    coef, *_ = np.linalg.lstsq(X, y, rcond=None)
    pred = np.exp(X @ coef)
    print("\nTWO-FACTOR FIT  ln S = b0 + b1 ln L + b2 ln rho + b3 ln(B/L)")
    print("  coef:", np.round(coef, 3),
          " resid sd:", round(float(np.std(y - X @ coef)), 3))
    print(f"  => S = {math.exp(coef[0]):.3f} * L^{coef[1]:+.3f} * "
          f"rho^{coef[2]:+.3f} * (B/L)^{coef[3]:+.3f}")


if __name__ == "__main__":
    main()
