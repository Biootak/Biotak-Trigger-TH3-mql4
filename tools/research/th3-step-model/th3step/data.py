"""One home for the dataset contract: columns, roles, loading, validation.

A row is one confirmed pivot D plus everything that was knowable AT the
collision. Only `R` / `barsToExtreme` look forward; `step` is derived from R and
is therefore a label, never a feature.
"""
from __future__ import annotations

import csv
import hashlib
import math

# Every column the pipeline understands, grouped by role. Feature builders may
# only read `leg`, `base`, `vol`; the label group is forward-looking.
ROLES = {
    "id": ["symbol", "tf", "tD", "tConfirm"],
    "leg": ["legCD", "nBarsCD", "ER", "legAB", "legBC"],
    "base": ["baseZone", "basePrevLeg", "baseInput"],
    "vol": ["ATR14", "ATR_H1", "ATR_H4", "ATR_D1", "thRung"],
    "label": ["R", "Rev", "Ret", "S", "barsToExtreme"],
}
# Columns a formula is allowed to touch (label cols are deliberately absent).
FEATURE_COLS = ROLES["leg"] + ROLES["base"] + ROLES["vol"]
NUMERIC = FEATURE_COLS + ROLES["label"]


def num(v, default=0.0):
    try:
        x = float(v)
    except (TypeError, ValueError):
        return default
    return default if (math.isnan(x) or math.isinf(x)) else x


def sha(path, n=12):
    with open(path, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()[:n]


def load(path):
    """Rows with a usable label. Missing/absent columns become 0 (= absence)."""
    rows = []
    with open(path, newline="", encoding="utf-8") as fh:
        for r in csv.DictReader(fh):
            cd, atr, R = num(r.get("legCD")), num(r.get("ATR14")), num(r.get("R"))
            if not (cd > 0 and atr > 0 and R > 0):
                continue
            row = {"symbol": r.get("symbol", ""), "tf": num(r.get("tf")),
                   "t": num(r.get("tD")), "legCD": cd, "ATR14": atr, "R": R}
            # P-TH3-REC-12: the target is the largest step that keeps "3 up, 1 back":
            # S* = min(R/3, Ret). Without an S column this is the old R/3.
            s = num(r.get("S"))
            row["step"] = s if s > 0 else R / 3.0
            for c in NUMERIC:
                if c not in ("legCD", "ATR14", "R"):
                    row[c] = num(r.get(c))
            rows.append(row)
    return rows


def coverage(rows, col):
    """Share of rows where the column carries a positive value."""
    if not rows:
        return 0.0
    return sum(1 for r in rows if r.get(col, 0.0) > 0) / len(rows)


def inventory(rows):
    """What this dataset can actually test, printed by the judge."""
    out = {}
    for group, cols in ROLES.items():
        for c in cols:
            if c in ("symbol", "tf", "tD", "tConfirm"):
                continue
            cov = coverage(rows, c)
            if cov > 0.5:
                out[c] = round(cov, 3)
    return out
