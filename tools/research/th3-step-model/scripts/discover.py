"""Discover the step law from the data — the trader's objective, not a metric.

The previous fits asked "does T3 sit ON the reversal", which no formula can
answer (the reversal is only known afterwards; sigma(ln R/ruler) stays ~1.07 for
every ruler). A ladder faces a different question:

    for a step S, is T3 = 3S REACHED before the turn (R >= 3S) — and the farther
    it reaches, the more the trade pays.

So the objective is expected pips to the T3 fill:

    E(S) = mean over rows of  S_i * 1{R_i >= 3 S_i}

S -> 0 fills always and pays nothing; a huge step pays a lot and never fills.
The maximum of that product is a single number the data owns. The trader's own
rule — the reversal gives at least one full step back (Ret >= S) — is reported
next to it, so a law that breaks the rule cannot win silently.

Families (every ruler is computable at B, per row):
    S = k * ATR_ownerTF     the ATR law on the OWNING timeframe
    S = k * ATR_chart       what the engine used to do
    S = k * base            the hand-typed base
    S = leg / m             the octave family

Usage:
    python scripts/discover.py data/leg_v5.csv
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


def load(path):
    out = []
    for r in csv.DictReader(open(path, encoding="utf-8")):
        pip = pip_of(r["symbol"])
        d = {
            "sym": r["symbol"],
            "R": fnum(r, "R") / pip,
            "Ret": fnum(r, "Ret") / pip,
            "leg": fnum(r, "legPips"),
            "base": fnum(r, "baseSize") / pip,
            "atr_own": fnum(r, "thRung") / pip,
            "atr_chart": fnum(r, "ATR14") / pip,
            "coll": int(fnum(r, "collision")),
        }
        if d["R"] > 0:
            out.append(d)
    return out


def family(rows, ruler, grid, label, fmt="{:.2f}"):
    """Score every k in `grid` for one ruler: S = k * ruler (per row)."""
    kept = [r for r in rows if r[ruler] > 0]
    if len(kept) < 50:
        print(f"\n{label}: not enough rows ({len(kept)})")
        return None
    R = np.array([r["R"] for r in kept])
    Ret = np.array([r["Ret"] for r in kept])
    base = np.array([r[ruler] for r in kept])

    res = []
    for k in grid:
        s = k * base
        hit = R >= 3.0 * s
        res.append((k, float(np.median(s)), float(hit.mean()),
                    float((Ret >= s).mean()), float((s * hit).mean())))
    res.sort(key=lambda t: -t[4])
    best = res[0]

    print(f"\n{label}   n={len(kept)}")
    print(f"  {'k':>7}{'med step':>10}{'T3 fill%':>10}{'1-step back%':>14}{'E(S) pips':>11}")
    for k, med, fill, rule, ev in res[:5]:
        print(f"  {fmt.format(k):>7}{med:>9.2f}p{100*fill:>9.1f}%"
              f"{100*rule:>13.1f}%{ev:>10.1f}p")
    print(f"  -> BEST k = {fmt.format(best[0])}  step {best[1]:.2f}p  "
          f"fill {100*best[2]:.1f}%  back {100*best[3]:.1f}%  E {best[4]:.1f}p")
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--all-rows", action="store_true",
                    help="pool every leg instead of collision rows only")
    a = ap.parse_args()

    rows = load(a.csv)
    if not a.all_rows:
        coll = [r for r in rows if r["coll"] == 1]
        if len(coll) >= 50:
            rows = coll
    print(f"rows scored: {len(rows)}"
          f"{'' if a.all_rows else '  (collision rows only)'}")

    print("\n--- what the engine has shipped, for scale ---")
    for tag, key, k in (("ATR on chart TF  x1.61", "atr_chart", 1.61),
                        ("ATR on owner TF  x1.61", "atr_own", 1.61)):
        kept = [r for r in rows if r[key] > 0]
        if not kept:
            continue
        R = np.array([r["R"] for r in kept])
        Ret = np.array([r["Ret"] for r in kept])
        s = np.array([k * r[key] for r in kept])
        hit = R >= 3.0 * s
        print(f"  {tag:<24} med {np.median(s):6.1f}p  fill {100*hit.mean():5.1f}%"
              f"  back {100*(Ret>=s).mean():5.1f}%  E {(s*hit).mean():6.1f}p")

    family(rows, "atr_own", np.arange(0.25, 4.01, 0.05),
           "FAMILY  S = k * ATR(owner TF)")
    family(rows, "atr_chart", np.arange(0.25, 4.01, 0.05),
           "FAMILY  S = k * ATR(chart TF)")
    family(rows, "base", np.arange(0.10, 3.01, 0.05),
           "FAMILY  S = k * base")
    family(rows, "leg", [1.0 / m for m in range(2, 17)],
           "FAMILY  S = leg / m   (m shown as k=1/m)", fmt="{:.4f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
