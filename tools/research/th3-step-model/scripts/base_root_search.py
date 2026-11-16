"""BASE-ROOT SEARCH — does the BASE set the step, and which fractal multiplier?

Trader's claim (2026-11-16, continuation of the half-unit law):
  "I resize the base and the step does not move. The BASE is the origin. The
   move is a MULTIPLE of it: 1/3, 1/2, 2/3, 1, 3/2, 5/3 ... these are means,
   2/3 is a geometric mean, all of them are means in a smaller fractal;
   0.5 is the smaller fractal, 0.25 is smaller than 0.5."

Nothing here reads the future. L, P, B are known at B; R/Ret/S* only score.

Usage: python scripts/base_root_search.py data/leg_v5.csv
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


def pip_of(sym: str) -> float:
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
        L = fnum(r, "legPips")                 # already pips in the CSV
        P = fnum(r, "basePrevLeg") / p         # price -> pips
        B = fnum(r, "baseSize") / p            # price -> pips
        Bi = fnum(r, "baseInput")              # hand-typed input, already pips
        Bz = fnum(r, "baseZone") / p           # price -> pips
        R = fnum(r, "R") / p
        Ret = fnum(r, "Ret") / p
        S = fnum(r, "S") / p
        if min(L, P, R, S) <= 0:
            continue
        out.append(dict(sym=r["symbol"], L=L, P=P, B=B, Bi=Bi, Bz=Bz,
                        R=R, Ret=Ret, S=S))
    return out


LADDER = [1 / 3, 1 / 2, 2 / 3, 1.0, 3 / 2, 5 / 3, 2.0, 3.0]


def score(name, pred, rows, mask=None):
    S = np.array([r["S"] for r in rows])
    R = np.array([r["R"] for r in rows])
    p = np.asarray(pred, float)
    ok = np.isfinite(p) & (p > 0)
    if mask is not None:
        ok &= mask
    if ok.sum() < 50:
        print(f"  {name:<34} n={ok.sum():4}  (too few)")
        return
    e = np.log(p[ok] / S[ok])
    hit = R[ok] >= 3 * p[ok]
    print(f"  {name:<34} n={ok.sum():4}  sd(ln)={e.std():.3f}"
          f"  med|ln|={np.median(np.abs(e)):.3f}"
          f"  within25%={100*np.mean(np.abs(e) <= .25):5.1f}%"
          f"  T3hit={100*hit.mean():5.1f}%")


def vec(rows, key):
    return np.array([r[key] for r in rows])


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "data/leg_v5.csv"
    rows = load(path)
    L, P, B, Bi, Bz = (vec(rows, k) for k in ("L", "P", "B", "Bi", "Bz"))
    S, R = vec(rows, "S"), vec(rows, "R")
    print(f"rows={len(rows)}  coverage: B={np.mean(B>0):.3f}"
          f" Bi={np.mean(Bi>0):.3f} Bz={np.mean(Bz>0):.3f} P={np.mean(P>0):.3f}")

    print("\n[1] FIXED SHAPES — which single ruler carries S*?")
    for nm, p in [
        ("0.5*sqrt(L*P)  [installed]", 0.5 * np.sqrt(L * P)),
        ("0.5*sqrt(L*B)", 0.5 * np.sqrt(L * B)),
        ("0.5*sqrt(P*B)", 0.5 * np.sqrt(P * B)),
        ("(L*P*B)^(1/3)", np.cbrt(L * P * B)),
        ("B (base alone, c fit)", None),
        ("B/2", B / 2),
        ("B*2/3", B * 2 / 3),
        ("L/8", L / 8),
        ("3L/8", 3 * L / 8),
    ]:
        if p is None:
            m = B > 0
            c = float(np.exp(np.mean(np.log(S[m] / B[m]))))
            p = c * B
            print(f"  fitted c for B alone = {c:.4f}")
        score(nm, p, rows)

    print("\n[2] LOG-LINEAR EXPONENTS — ln S* = a + b lnL + c lnP + d lnB")
    for nm, cols in [
        ("L,P", (L, P)),
        ("L,B", (L, B)),
        ("P,B", (P, B)),
        ("L,P,B", (L, P, B)),
        ("B only", (B,)),
    ]:
        m = np.all(np.column_stack(cols) > 0, axis=1)
        X = np.column_stack([np.ones(m.sum())] + [np.log(c[m]) for c in cols])
        y = np.log(S[m])
        w = np.linalg.lstsq(X, y, rcond=None)[0]
        pred = np.full(len(rows), np.nan)
        pred[m] = np.exp(X @ w)
        print(f"  {nm:<8} a={w[0]:+.3f} " + " ".join(
            f"b{i+1}={w[i+1]:+.3f}" for i in range(len(cols)))
            + f"   resid sd={np.std(y - X@w):.3f}")
        score("   -> " + nm, pred, rows)

    print("\n[3] IS S*/B A FRACTAL MULTIPLIER? (fraction within +/-10% of ladder rung)")
    m = B > 0
    ratio = S[m] / B[m]
    lr = np.log(ratio)
    for v in LADDER:
        print(f"  m={v:6.3f} ({v:.3g}): {100*np.mean(np.abs(lr-np.log(v)) <= .10):5.1f}%"
              f"   median S*/B={np.median(ratio):.3f}")
    print(f"  sd(ln(S*/B)) = {lr.std():.3f}  (uniform null on a decade ~0.288)")

    print("\n[4] LADDER SNAP TESTS — S = B * nearest(m in ladder to f(L,P,B))")
    for nm, x in [
        ("L/B", L / np.where(B > 0, B, np.nan)),
        ("sqrt(L/B)", np.sqrt(L / np.where(B > 0, B, np.nan))),
        ("0.5*sqrt(L/P)", 0.5 * np.sqrt(L / np.where(P > 0, P, np.nan))),
        ("sqrt(P/B)", np.sqrt(P / np.where(B > 0, B, np.nan))),
        ("0.5*sqrt(L*B)/B", 0.5 * np.sqrt(L / np.where(B > 0, B, np.nan))),
    ]:
        p = np.full(len(rows), np.nan)
        ok = np.isfinite(x)
        # nearest rung in log space
        lv = np.array(LADDER)
        for i in np.where(ok)[0]:
            xx = max(float(x[i]), 1e-9)
            p[i] = B[i] * lv[np.argmin(np.abs(np.log(xx / lv)))]
        score(f"B*snap({nm})", p, rows)

    print("\n[5] WALK-FORWARD for the exponent fit L,P,B (first 70% -> last 30%)")
    cut = int(len(rows) * 0.7)
    for nm, cols in [("L,P", (L, P)), ("L,P,B", (L, P, B))]:
        mm = np.all(np.column_stack(cols) > 0, axis=1)
        tr = np.where(mm)[0]
        tr = tr[tr < cut]
        X = np.column_stack([np.ones(len(tr))] + [np.log(c[tr]) for c in cols])
        w = np.linalg.lstsq(X, np.log(S[tr]), rcond=None)[0]
        te = np.where(mm)[0]
        te = te[te >= cut]
        Xt = np.column_stack([np.ones(len(te))] + [np.log(c[te]) for c in cols])
        pred = np.full(len(rows), np.nan)
        pred[te] = np.exp(Xt @ w)
        print(f"  {nm}: exponents " + " ".join(f"{v:+.3f}" for v in w[1:]))
        score("   held-out " + nm, pred, rows)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
