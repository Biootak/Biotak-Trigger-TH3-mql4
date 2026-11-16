"""Is the step the market's OWN swing unit, measured before B?

Hypothesis: the market rotates in a local unit — the median height of the recent
confirmed swings before B. That number is computable AT B (zero lookahead), and it
is the thing the eye calls "one step". Compare it against ATR on the same rows.

Every candidate is scored the same way: the spread of ln(target / ruler). Lower is
better; nothing else is fitted.
"""
from __future__ import annotations

import argparse
import csv
import importlib.util
import math
import os
import statistics as st
import sys

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
EXPORTER = os.path.join(ROOT, "tools", "th3-abcd-export.py")


def load_exporter():
    sys.argv = ["x"]
    spec = importlib.util.spec_from_file_location("ex", EXPORTER)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def sigma(vals):
    vals = [v for v in vals if v > 0]
    return float(np.std(np.log(vals))) if len(vals) > 3 else float("nan")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--window", type=int, default=20, help="swings to look back")
    a = ap.parse_args()

    ex = load_exporter()
    dirs = ex.terminal_history_dirs()
    rows = list(csv.DictReader(open(a.csv, encoding="utf-8")))

    groups = {}
    for r in rows:
        groups.setdefault((r["symbol"], int(r["tf"])), []).append(r)

    out = []
    for (sym, tfmin), legs in sorted(groups.items()):
        path = ex.best_hst(sym, tfmin, dirs)
        if not path:
            continue
        tf = ex.TF(ex.load_hst(path))
        piv = ex.scan_all(tf)
        if len(piv) < a.window + 2:
            continue
        prices = [p["price"] for p in piv]
        times = [p["time"] for p in piv]
        # swing heights between consecutive pivots
        swings = [(times[i], abs(prices[i] - prices[i - 1])) for i in range(1, len(piv))]

        for r in legs:
            tB = int(r["tD"])
            R = float(r["R"])
            S = float(r["S"])
            atr = float(r["ATR14"])
            if R <= 0 or S <= 0 or atr <= 0:
                continue
            past = [h for (t, h) in swings if t < tB]
            if len(past) < a.window:
                continue
            win = past[-a.window:]
            out.append({
                "sym": sym, "tf": tfmin, "R": R, "S": S, "atr": atr,
                "u_med": st.median(win),
                "u_last": past[-1],
                "u_mean3": sum(past[-3:]) / 3.0,
            })

    if not out:
        print("no rows")
        return 1

    print(f"rows matched: {len(out)}\n")
    print(f"{'ruler':<26}{'R/ruler med':>13}{'R sigma':>10}{'S/ruler med':>13}{'S sigma':>10}")
    print("-" * 72)
    for key, label in (("atr", "ATR14"), ("u_med", f"median of last {a.window} swings"),
                       ("u_last", "the last swing"), ("u_mean3", "mean of last 3 swings")):
        rv = [o["R"] / o[key] for o in out if o[key] > 0]
        sv = [o["S"] / o[key] for o in out if o[key] > 0]
        if not rv:
            print(f"{label:<26}  (no usable rows)")
            continue
        print(f"{label:<26}{np.median(rv):>13.2f}{sigma(rv):>10.3f}"
              f"{np.median(sv):>13.2f}{sigma(sv):>10.3f}")

    # per symbol, to see whether the winner is universal or a per-symbol table
    print(f"\n{'symbol':<8}{'S/ATR med':>11}{'sd':>7}{'S/umed med':>12}{'sd':>7}")
    for sym in sorted({o["sym"] for o in out}):
        sub = [o for o in out if o["sym"] == sym and o["u_med"] > 0]
        print(f"{sym:<8}{np.median([o['S']/o['atr'] for o in sub]):>11.2f}"
              f"{sigma([o['S']/o['atr'] for o in sub]):>7.2f}"
              f"{np.median([o['S']/o['u_med'] for o in sub]):>12.2f}"
              f"{sigma([o['S']/o['u_med'] for o in sub]):>7.2f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
