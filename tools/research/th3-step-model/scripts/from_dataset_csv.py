"""Turn the recorder's own Dataset.csv into the pipeline's row schema.

The trader's model is ONE leg (A->B) plus a typed BASE, captured by pressing
**M**. `Samples/TH3_Dataset/Dataset.csv` is that capture (Biotak/TH3Recorder.mqh
-> Biotak/TH3/TH3DatasetPaths.mqh). The judge (`python -m th3step.judge`) speaks a
different schema — `legCD`, `baseInput`, `R`, `Ret`, ... — because it was written
against the offline exporter. This script is the one translation between them, so
a hand-typed sample can be fitted the same day it is recorded.

Units: EVERY pip column in Dataset.csv is pips (the recorder divides by `pip`),
while the pipeline works in PRICE units (`baseZone`, `legCD`, `R` are price
distances in the exporter). The division is done here, once, with the row's OWN
`Pip_Size` — not a per-symbol guess — so a 3-digit JPY or a gold contract cannot
silently be 10x off.

Nothing here invents a value: a column the recorder left empty becomes 0, which
`th3step.data.load` reads as ABSENT (see its docstring), never as a measured zero.

Usage
  python scripts/from_dataset_csv.py                      # repo copy -> data/leg_from_dataset.csv
  python scripts/from_dataset_csv.py --in  "<path>/Dataset.csv" --out data/leg_mine.csv
  python -m th3step.judge data/leg_from_dataset.csv --boots 600
"""
from __future__ import annotations

import argparse
import csv
import os
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_IN = os.path.normpath(os.path.join(
    HERE, "..", "..", "..", "Samples", "TH3_Dataset", "Dataset.csv"))

TF_MIN = {"M1": 1, "M5": 5, "M15": 15, "M30": 30, "H1": 60, "H4": 240,
          "D1": 1440, "W1": 10080, "MN1": 43200}

# The columns the pipeline reads, in the order this script writes them.
OUT_COLS = ["symbol", "tf", "tD", "tConfirm",
            "legAB", "legBC", "legCD", "nBarsCD", "ER",
            "baseZone", "basePrevLeg", "baseInput",
            "ATR14", "ATR_H1", "ATR_H4", "ATR_D1", "thRung",
            "R", "Rev", "Ret", "S", "barsToExtreme", "ownerTF"]


def num(row, key):
    try:
        return float(row.get(key, "") or 0.0)
    except ValueError:
        return 0.0


def tf_minutes(name):
    return TF_MIN.get((name or "").strip().upper(), 0)


def convert(rows):
    out, stats = [], {"rows": 0, "no_leg": 0, "no_label": 0,
                      "base": 0, "prior": 0, "ret": 0}
    for r in rows:
        stats["rows"] += 1
        pip = num(r, "Pip_Size")
        if pip <= 0:                       # an old row without the column
            sym = (r.get("Symbol") or "").upper()
            pip = 0.1 if sym.startswith("XAU") else (0.01 if sym.endswith("JPY") else 0.0001)
        # P-TH3-REC-11: in the one-leg model the trader's two clicks ARE the leg
        # and the recorder writes it to Leg_AB (Leg_CD stays empty).
        leg = num(r, "Leg_AB") or num(r, "Leg_CD")
        leg_px = leg * pip
        if leg_px <= 0:
            stats["no_leg"] += 1
            continue
        R = num(r, "R_Turn_Pips") * pip
        if R <= 0:
            # unlabelled: the move after B had not finished, or the label pivot
            # is not confirmed. A row without a label cannot train anything.
            stats["no_label"] += 1
            continue
        ret = num(r, "Ret_Pips") * pip
        base_in = num(r, "Mother_Pips") * pip
        prior = num(r, "Base_PrevLeg_Pips") * pip
        row = {
            "symbol": r.get("Symbol", ""),
            "tf": tf_minutes(r.get("TF")),
            "tD": r.get("B_Time", "").strip(),
            "tConfirm": r.get("B_Time", "").strip(),
            "legAB": 0.0, "legBC": 0.0, "legCD": leg_px,
            "nBarsCD": num(r, "Bars_CD"),
            "ER": num(r, "ER"),
            "baseZone": num(r, "Base_Zone_Pips") * pip,
            "basePrevLeg": prior,
            "baseInput": base_in,
            "ATR14": num(r, "ATR14_Pips") * pip,
            "ATR_H1": num(r, "ATR_H1_Pips") * pip,
            "ATR_H4": num(r, "ATR_H4_Pips") * pip,
            "ATR_D1": num(r, "ATR_D1_Pips") * pip,
            "thRung": num(r, "Rung_Pips") * pip,
            "R": R,
            "Rev": 0.0,                    # not recorded: Rev is R by definition-ish, unused by models
            "Ret": ret,
            # P-TH3-REC-12: the label the exporter scores with.
            "S": min(R / 3.0, ret) if ret > 0 else R / 3.0,
            "barsToExtreme": 0.0,
            "ownerTF": 0,
        }
        stats["base"] += 1 if base_in > 0 else 0
        stats["prior"] += 1 if prior > 0 else 0
        stats["ret"] += 1 if ret > 0 else 0
        out.append(row)
    return out, stats


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src", default=DEFAULT_IN)
    ap.add_argument("--out", dest="dst",
                    default=os.path.join(HERE, "data", "leg_from_dataset.csv"))
    a = ap.parse_args()
    if not os.path.exists(a.src):
        print(f"[from-dataset] no Dataset.csv at {a.src}\n"
              f"  press M on a chart, then: node tools/th3-dataset-sync.js")
        return 1
    with open(a.src, newline="", encoding="utf-8-sig") as fh:
        rows = list(csv.DictReader(fh))
    out, st = convert(rows)
    os.makedirs(os.path.dirname(a.dst), exist_ok=True)
    with open(a.dst, "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=OUT_COLS)
        w.writeheader()
        w.writerows(out)
    n = max(1, len(out))
    print(f"[from-dataset] {a.src}")
    print(f"  read {st['rows']} row(s) -> {len(out)} labelled "
          f"(skipped: {st['no_leg']} no leg, {st['no_label']} no label)")
    print(f"  typed base present {st['base']} ({100*st['base']/n:.1f}%)  "
          f"prior swing {st['prior']} ({100*st['prior']/n:.1f}%)  "
          f"Ret {st['ret']} ({100*st['ret']/n:.1f}%)")
    print(f"  wrote {a.dst}")
    if st["base"] == 0:
        print("  NOTE: not one row carries a typed base — the base term cannot be "
              "fitted yet. Type the base before pressing M.")
    if len(out) < 40:
        print(f"  NOTE: {len(out)} row(s). A fit on fewer than ~40 is a guess with "
              f"a decimal point.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
