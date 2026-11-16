#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
th3-abcd-export.py - the OFFLINE mirror of tests/Biotak_TH3_Export.mq4.

It reads the terminal's own MQL4 history files (history/<server>/<SYM><TF>.hst,
148-byte header + 60-byte records), runs the SAME six-condition pivot detector
(TH3SixPivotsScanTF, TH3Pivots_A.mqh) over 400-bar windows, builds one row per
consecutive ABCD quadruple and writes the CSV eval_step_models.py reads.

Why a mirror: the MQL script is the product-side exporter and must be run
inside a live terminal; this file lets the fit run on the same data without
touching MT4. Every rule below is a literal port - the file names the MQL
function it mirrors next to each step, so a divergence is a named site.

Zero lookahead: every feature uses bars up to the pivot D's covering bar
(tConfirm). Only R / barsToExtreme look forward, and they start strictly after
tConfirm.

Label (fixed definition, stated once):
  after tConfirm, price makes the post-D move (down when D is a high, up when
  D is a low).  R = distance from pD to the running extreme of that move at the
  first bar whose counter-direction extreme retraces >= 38.2% of the move.
  barsToExtreme = bars from tConfirm to the bar that printed the extreme.
  S* = R / 3.
"""
from __future__ import annotations

import argparse
import glob
import os
import struct
import sys
from dataclasses import dataclass

import numpy as np

HST_HEADER = 148
HST_RECORD = 60          # build 600+ .hst: int32 time, pad, 4 doubles, int64 vol, ...
ATR_PERIOD = 14

# ---- the detector's own literals, copied from TH3Pivots_A.mqh ----
TH3_P6_SIDE_RANGE = 0.60
TH3_P6_SIDE_MAX = 4
TH3_P6_RUN_CANDLES = 3
TH3_P6_RUN_EXT = 2.40
TH3_P6_STD_LO = 0.80
TH3_P6_STD_HI = 1.20
TH3_P6_CONFIRM = 0.80
TH3_P6_MASTER = 0.80
TH3_P6_HYPO = 1.00
TH3_P6_CLOSE_THIRD = 1.0 / 3.0
TH3_P6_MAX_WAIT = 20

FIB_RETRACE = 0.382
FIB_DIVISOR = 3.0        # S* = R / 3

SYMBOLS = ["XAUUSD", "EURUSD", "GBPUSD", "AUDUSD", "USDJPY"]
TFS = [5, 15, 60, 240]
# the fractal chain, for the owner-TF rung (the scan itself only needs TFS)
OWNER_TFS = [1, 5, 15, 60, 240, 1440, 10080, 43200]

# ATR14 is the COLLISION ATR: ATR14 of the last closed chart-TF bar before tConfirm.
# baseZone = range of the nBarsCD bars immediately BEFORE the leg (a base sized by the
#            leg's own duration, so it carries no free parameter).
# basePrevLeg = height of the structural swing immediately before the leg.
# ATR_H1/H4/D1 = ATR14 on those rulers at tConfirm, so the fit can pick the ruler itself.
# R / barsToExtreme are the ONLY forward columns, and label_R has no step in it.
COLUMNS = [
    "symbol", "tf", "tD", "tConfirm", "pA", "pB", "pC", "pD",
    "legAB", "legBC", "legCD", "nBarsCD", "ATR14", "ER", "baseInput",
    "baseZone", "basePrevLeg", "ATR_H1", "ATR_H4", "ATR_D1",
    "R", "barsToExtreme", "ownerTF", "thRung",
]

# one row per pivot D, with only the impulse leg into it (the user's model):
# C is the last OPPOSITE pivot before D, so CD is the leg that reaches D.
LEG_COLUMNS = [
    "symbol", "tf", "tD", "tConfirm", "pC", "pD",
    "legCD", "nBarsCD", "ATR14", "ER", "baseInput",
    "baseZone", "basePrevLeg", "ATR_H1", "ATR_H4", "ATR_D1",
    "R", "Rev", "Ret", "S", "barsToExtreme", "ownerTF", "thRung",
    # P-TH3-REC-13 (2026-11-15): THE COLLISION, EXACTLY. The step is wanted at
    # the moment B touches a past shelf, BEFORE the move — so every column the
    # trader names has to exist: the shelf's own price, how far B went through
    # it, the base's real height, and the leg's size/time. Only R/Rev/Ret/S read
    # the future; everything else stops at B.
    "shelfPrice", "shelfBars", "overshootPips", "collision", "baseSize",
    "legPips", "legBars", "legMinutes", "legTF", "ATR_legTF",
    # the two candidate laws the trader proposed, both computable at B:
    "stepOct", "T3Oct", "stepImp", "T3Imp", "T3AtrPips",
]

# the ATR law's constant, kept in one place so the export and the engine agree
STEP_ATR_MULT = 1.61


def pip_of(symbol: str) -> float:
    """The pip the trader counts in (price units)."""
    s = symbol.upper()
    if s.startswith("XAU") or s.startswith("GOLD"):
        return 0.1
    if s.endswith("JPY"):
        return 0.01
    return 0.0001


def leg_tf_minutes(duration_min: float, chart_tf: int) -> int:
    """The timeframe the leg LIVES on, from its own duration.

    A 12.5-hour leg is not a D1 structure: on D1 it is half a candle, and its
    ATR is the range of a whole day — that is how a 74-pip rung got attached to
    a 110-pip leg. The rule here has no constant to tune: take the largest
    standard TF on which the leg still spans at least EIGHT bars, so the leg is
    a structure on that ruler rather than a single bar.
    """
    for tfm in (1440, 240, 60, 15, 5, 1):
        if tfm <= duration_min / 8.0:
            return tfm
    return chart_tf


@dataclass
class Bars:
    time: np.ndarray
    open: np.ndarray
    high: np.ndarray
    low: np.ndarray
    close: np.ndarray
    atr: np.ndarray      # iATR(NULL, tf, 14, shift) mirror


def load_hst(path: str) -> Bars | None:
    size = os.path.getsize(path)
    if size <= HST_HEADER:
        return None
    n = (size - HST_HEADER) // HST_RECORD
    if n < 20:
        return None
    with open(path, "rb") as fh:
        fh.seek(HST_HEADER)
        raw = fh.read(n * HST_RECORD)
    rec = np.frombuffer(raw, dtype=np.uint8).reshape(n, HST_RECORD)
    t = rec[:, 0:4].copy().view("<i4").reshape(n).astype(np.int64)
    f = rec[:, 8:40].copy().view("<f8").reshape(n, 4)
    # MEASURED on the terminal's own files: the four doubles are
    # open, high, low, close (the olhc reading violates high>=low on 100%
    # of XAUUSD M15 bars). The loader must not assume the doc order.
    o, h, l, c = f[:, 0], f[:, 1], f[:, 2], f[:, 3]
    keep = (t > 0) & (h > 0) & (l > 0) & (c > 0)
    if keep.sum() < 20:
        return None
    t, o, l, h, c = t[keep], o[keep], l[keep], h[keep], c[keep]
    order = np.argsort(t, kind="stable")
    t, o, l, h, c = t[order], o[order], l[order], h[order], c[order]
    # iATR mirror. MT4's built-in ATR is the simple mean of the last N true
    # ranges (the Wilder recursion belongs to the ATR.mq4 sample, not to
    # iATR). Bars before N have no ATR -> 0, which the detector skips.
    tr = np.zeros(n2 := len(t), dtype=np.float64)
    tr[0] = h[0] - l[0]
    prev_c = c[:-1]
    tr[1:] = np.maximum.reduce([
        h[1:] - l[1:],
        np.abs(h[1:] - prev_c),
        np.abs(l[1:] - prev_c),
    ])
    atr = np.zeros(n2, dtype=np.float64)
    if n2 >= ATR_PERIOD:
        csum = np.concatenate([[0.0], np.cumsum(tr)])
        atr[ATR_PERIOD - 1:] = (csum[ATR_PERIOD:] - csum[:-ATR_PERIOD]) / ATR_PERIOD
    return Bars(t, o, h, l, c, atr)


class TF:
    """One timeframe with the MT4 shift addressing the detector uses."""

    def __init__(self, bars: Bars):
        self.b = bars
        self.n = len(bars.time)
        self.time = bars.time
        self.open = bars.open
        self.high = bars.high
        self.low = bars.low
        self.close = bars.close
        self.atr = bars.atr
        self._t_index = {int(t): i for i, t in enumerate(bars.time)}

    # shift -> chronological index (MT4: shift 0 = newest)
    def ci(self, shift: int) -> int:
        return self.n - 1 - shift

    def t(self, shift):
        return self.time[self.ci(shift)]

    def o(self, shift):
        return self.open[self.ci(shift)]

    def h(self, shift):
        return self.high[self.ci(shift)]

    def l(self, shift):
        return self.low[self.ci(shift)]

    def c(self, shift):
        return self.close[self.ci(shift)]

    def a(self, shift):
        return self.atr[self.ci(shift)]

    def shift_of_time(self, t: int) -> int:
        i = self._t_index.get(int(t))
        return -1 if i is None else self.n - 1 - i

    def atr_before(self, t_confirm: int) -> float:
        """ATR14 of the last CLOSED bar before tConfirm.

        iBarShift semantics: the bar that CONTAINS tConfirm is the last bar
        whose open is <= tConfirm; the closed bars before it end at index-1.
        """
        import bisect
        i = bisect.bisect_right(self.time, int(t_confirm)) - 1
        i -= 1
        if i < ATR_PERIOD - 1:
            return 0.0
        return float(self.atr[i])


def bar_anatomy(tf: TF, idx: int, atr: float):
    """TH3P6BarAnatomy, MQL shift idx."""
    h, l, o, c = tf.h(idx), tf.l(idx), tf.o(idx), tf.c(idx)
    if h <= 0 or l <= 0 or h <= l or atr <= 0:
        return False, 0.0, 0.0, False
    rng = h - l
    body = abs(c - o)
    up = h - max(o, c)
    lo = min(o, c) - l
    body_ratio = body / rng
    shadow_ratio = max(up, lo) / rng
    return True, body_ratio, shadow_ratio, (body_ratio >= TH3_P6_MASTER or shadow_ratio >= TH3_P6_MASTER)


def run_ok(tf: TF, ext_idx: int, atr: float, is_high: bool):
    """TH3P6RunOk."""
    run_bars = 0
    j = ext_idx
    while j >= 1:
        pc, cc = tf.c(j - 1), tf.c(j)
        if pc <= 0 or cc <= 0:
            break
        moved = (pc < cc) if is_high else (pc > cc)
        if not moved:
            break
        run_bars += 1
        j -= 1
    if run_bars < 1:
        return False, False
    run_start = ext_idx - run_bars
    c0, c1 = tf.c(run_start), tf.c(ext_idx)
    run_ext = abs(c1 - c0) / atr if (c0 > 0 and c1 > 0 and atr > 0) else 0.0

    std_run = 0
    k = ext_idx
    while k > ext_idx - run_bars and k >= 0:
        a2 = tf.a(k)
        if a2 <= 0:
            break
        rng = tf.h(k) - tf.l(k)
        x = rng / a2
        if x < TH3_P6_STD_LO or x > TH3_P6_STD_HI:
            break
        std_run += 1
        k -= 1

    side_bars = 0
    k2 = run_start - 1
    while k2 >= 0 and side_bars < 8:
        a3 = tf.a(k2)
        h, l = tf.h(k2), tf.l(k2)
        if h <= 0 or l <= 0 or a3 <= 0:
            break
        if (h - l) > TH3_P6_SIDE_RANGE * a3:
            break
        side_bars += 1
        k2 -= 1
    base = side_bars >= TH3_P6_SIDE_MAX
    return (std_run >= TH3_P6_RUN_CANDLES or run_ext >= TH3_P6_RUN_EXT), base


def find_cover(tf: TF, ext_idx: int, ext_price: float, is_high: bool,
               is_master: bool, from_idx: int, to_idx: int) -> int:
    """TH3P6FindCover."""
    a_ext = tf.a(ext_idx)
    if a_ext <= 0:
        return -1
    ext_high, ext_low = tf.h(ext_idx), tf.l(ext_idx)
    for j in range(from_idx, to_idx - 1, -1):
        h, l = tf.h(j), tf.l(j)
        if h <= 0 or l <= 0:
            continue
        if is_master:
            if h >= ext_high and l <= ext_low:
                return j
        else:
            if is_high and l <= ext_high - TH3_P6_HYPO * a_ext:
                return j
            if (not is_high) and h >= ext_low + TH3_P6_HYPO * a_ext:
                return j
    return -1


def close_third(tf: TF, cover_idx: int, is_high: bool) -> bool:
    """TH3P6CloseThird."""
    h, l, c = tf.h(cover_idx), tf.l(cover_idx), tf.c(cover_idx)
    if h <= 0 or l <= 0 or h <= l:
        return False
    pos = (c - l) / (h - l)
    return pos <= TH3_P6_CLOSE_THIRD if is_high else pos >= 1.0 - TH3_P6_CLOSE_THIRD


def key_price(tf: TF, ext_idx: int, ext_p: float, is_high: bool, is_master: bool) -> float:
    """TH3P6KeyPrice."""
    if is_master:
        e = tf.l(ext_idx) if is_high else tf.h(ext_idx)
        return float(e) if e > 0 else 0.0
    a = tf.a(ext_idx)
    if a <= 0:
        return 0.0
    return float(ext_p - TH3_P6_HYPO * a if is_high else ext_p + TH3_P6_HYPO * a)


def scan_tf(tf: TF, lookback: int, end_shift: int):
    """TH3SixPivotsScanTF, with endTime expressed as an end shift."""
    n = tf.n
    if n < 20:
        return []
    last = end_shift
    if n - last < 15:
        return []
    depth = min(lookback, n - last - 13)
    if depth < 5:
        return []

    out = []
    state = 0
    ext_idx = 0
    ext_p = 0.0
    pend_wait = 0

    for i in range(last + depth - 1, last - 1, -1):
        a = tf.a(i)
        if a <= 0:
            continue
        h, l = tf.h(i), tf.l(i)
        if h <= 0 or l <= 0:
            continue

        if state == 0:
            if ext_p == 0:
                ext_p, ext_idx, state, pend_wait = h, i, 1, 0
            elif h > ext_p:
                ext_idx, ext_p, state, pend_wait = i, h, 1, 0
            elif l < ext_p:
                ext_idx, ext_p, state, pend_wait = i, l, -1, 0
            continue

        if state > 0:
            if h > ext_p:
                ext_idx, ext_p, pend_wait = i, h, 0
                continue
            if ext_p - l >= TH3_P6_CONFIRM * a:
                ok_a, body, shadow, master = bar_anatomy(tf, ext_idx, tf.a(ext_idx))
                if ok_a:
                    ok, base = run_ok(tf, ext_idx, a, True)
                    if ok and not master:
                        cov0 = find_cover(tf, ext_idx, ext_p, True, False, i, i)
                        if cov0 < 0 and pend_wait < TH3_P6_MAX_WAIT:
                            pend_wait += 1
                            continue
                        if cov0 < 0:
                            state, ext_idx, ext_p, pend_wait = -1, i, l, 0
                            continue
                    if ok:
                        cov_idx = find_cover(tf, ext_idx, ext_p, True, master, ext_idx - 1, i)
                        if cov_idx >= 0 and close_third(tf, cov_idx, True):
                            kp = key_price(tf, ext_idx, ext_p, True, master)
                            if kp <= 0:
                                state, ext_idx, ext_p, pend_wait = -1, i, l, 0
                                continue
                            out.append({
                                "time": int(tf.t(ext_idx)),
                                "price": float(ext_p),
                                "isHigh": True,
                                "confirm": int(tf.t(cov_idx)),
                                "ext_shift": ext_idx,
                                "confirm_shift": cov_idx,
                                "master": master,
                                "base": base,
                                "key": kp,
                            })
                state, ext_idx, ext_p, pend_wait = -1, i, l, 0
        else:
            if l < ext_p:
                ext_idx, ext_p, pend_wait = i, l, 0
                continue
            if h - ext_p >= TH3_P6_CONFIRM * a:
                ok_a, body, shadow, master = bar_anatomy(tf, ext_idx, tf.a(ext_idx))
                if ok_a:
                    ok, base = run_ok(tf, ext_idx, a, False)
                    if ok and not master:
                        cov0 = find_cover(tf, ext_idx, ext_p, False, False, i, i)
                        if cov0 < 0 and pend_wait < TH3_P6_MAX_WAIT:
                            pend_wait += 1
                            continue
                        if cov0 < 0:
                            state, ext_idx, ext_p, pend_wait = 1, i, h, 0
                            continue
                    if ok:
                        cov_idx = find_cover(tf, ext_idx, ext_p, False, master, ext_idx - 1, i)
                        if cov_idx >= 0 and close_third(tf, cov_idx, False):
                            kp = key_price(tf, ext_idx, ext_p, False, master)
                            if kp <= 0:
                                state, ext_idx, ext_p, pend_wait = 1, i, h, 0
                                continue
                            out.append({
                                "time": int(tf.t(ext_idx)),
                                "price": float(ext_p),
                                "isHigh": False,
                                "confirm": int(tf.t(cov_idx)),
                                "ext_shift": ext_idx,
                                "confirm_shift": cov_idx,
                                "master": master,
                                "base": base,
                                "key": kp,
                            })
                state, ext_idx, ext_p, pend_wait = 1, i, h, 0

    return out


def scan_all(tf: TF, lookback: int = 400, step: int = 200, edge_skip: int = 20):
    """Slide the product's 400-bar window back over the whole history."""
    n = tf.n
    found = {}
    end_shift = 0
    while True:
        piv = scan_tf(tf, lookback, end_shift)
        old_edge = end_shift + lookback - 1
        for p in piv:
            # the state machine starts cold at the window's OLD edge (largest
            # shift); a pivot inside that first strip saw too little context.
            if p["ext_shift"] > old_edge - edge_skip:
                continue
            found[(p["time"], p["isHigh"])] = p
        end_shift += step
        if n - (end_shift + 13) < 20:
            break
    return sorted(found.values(), key=lambda p: (p["time"], p["isHigh"]))


def owner_tf_minutes(tf_min: int, cd_bars: int) -> int:
    """TH3ClosedOwnerTFEx - the fractal chain by minute ratio."""
    chain = [1, 5, 15, 60, 240, 1440, 10080, 43200]

    def up(x):
        if x in chain:
            i = chain.index(x)
            return chain[min(i + 1, len(chain) - 1)]
        for v in chain:
            if v > x:
                return v
        return chain[-1]

    if cd_bars <= 7 or tf_min <= 0:
        return max(tf_min, 1)
    owner, bars = tf_min, cd_bars
    for _ in range(6):
        nxt = up(owner)
        if nxt == owner:
            return owner
        bars = int(round(bars * owner / nxt))
        owner = nxt
        if bars <= 7:
            return owner
    return owner


def label_R(tf: TF, start_shift: int, p_d: float, is_high: bool):
    """The post-D move, its extreme, and the first 38.2% retracement.

    The retracement is tested on bars AFTER the bar that printed the
    extreme: within the extreme bar the high/low order is unknown, so
    testing it there would end the move on its own bar (measured: that
    put the median barsToExtreme at 0 and turned R into one bar's range).
    """
    start = start_shift - 1          # strictly after the start bar
    if start < 1:
        return None
    extreme = None
    extreme_shift = None
    if is_high:
        for j in range(start, 0, -1):
            lo = float(tf.l(j))
            if extreme is None or lo < extreme:
                extreme, extreme_shift = lo, j
                continue
            amp = p_d - extreme
            if amp > 0:
                retr = (float(tf.h(j)) - extreme) / amp
                if retr >= FIB_RETRACE:
                    return amp, extreme_shift, j
    else:
        for j in range(start, 0, -1):
            hi = float(tf.h(j))
            if extreme is None or hi > extreme:
                extreme, extreme_shift = hi, j
                continue
            amp = extreme - p_d
            if amp > 0:
                retr = (extreme - float(tf.l(j))) / amp
                if retr >= FIB_RETRACE:
                    return amp, extreme_shift, j
    return None


def label_R_pivot(piv: list, j: int, p_d: float, is_high: bool):
    """The post-D move, measured to the next OPPOSITE confirmed pivot.

    The 38.2% rule ended the move at the first small pullback (MEASURED on
    EURUSD M15, D = 1.12505: 23.8 pips after ONE bar, while the swing the chart
    shows went to 38 pips) — a label built on noise. The reversal is taken from
    the pivot list itself, so the label and the structure agree by construction
    and no percentage has to be chosen.

    Returns (R, extreme_shift, confirm_shift) or None while unconfirmed.
    """
    for i in range(j + 1, len(piv)):
        if piv[i]["isHigh"] == is_high:
            continue
        amp = abs(p_d - piv[i]["price"])
        if amp <= 0:
            continue
        return amp, piv[i]["ext_shift"], piv[i]["confirm_shift"], i
    return None


def effective_range(tf: TF, c_shift: int, d_shift: int) -> float:
    """sum |close[i]-close[i-1]| from C to D (the CD bars only)."""
    s = 0.0
    for j in range(c_shift - 1, d_shift - 1, -1):   # the bars C+1 .. D, in time order
        a, b = tf.c(j), tf.c(j + 1)
        if a > 0 and b > 0:
            s += abs(a - b)
    return s


def tf_series(tf: TF, tf_min: int, bars_by_tf: dict):
    if tf_min in bars_by_tf:
        return bars_by_tf[tf_min]
    return None


def zone_range(tf: TF, end_shift: int, nbars: int) -> float:
    """Height of the base the leg ran from: the range of the `nbars` bars
    immediately BEFORE `end_shift` (the leg's start bar).

    The window length is the leg's OWN duration, not a chosen number: the base a
    leg leaves is a fractal copy of the leg's time, so nothing here is a constant.
    """
    if nbars <= 0:
        return 0.0
    hi, lo = 0.0, float("inf")
    start = end_shift + 1
    for k in range(start, min(start + int(nbars), tf.n)):
        h, l = tf.h(k), tf.l(k)
        if h <= 0 or l <= 0:
            continue
        if h > hi:
            hi = h
        if l < lo:
            lo = l
    if hi <= 0 or lo == float("inf") or hi <= lo:
        return 0.0
    return hi - lo


def atr_at(bars_by_tf: dict, tf_min: int, t_confirm: int) -> float:
    """ATR14 on a higher ruler at the collision bar (0 when the file is absent)."""
    s = bars_by_tf.get(tf_min)
    if s is None:
        return 0.0
    return float(s.atr_before(t_confirm))


def build_rows(symbol: str, tf_min: int, tf: TF, bars_by_tf: dict, stats: dict,
               label_from: str = "confirm"):
    piv = scan_all(tf)
    stats["pivots"] += len(piv)
    rows = []
    for i in range(len(piv) - 3):
        a, b, c, d = piv[i:i + 4]
        if not (a["isHigh"] != b["isHigh"] and b["isHigh"] != c["isHigh"] and c["isHigh"] != d["isHigh"]):
            continue
        stats["quadruples"] += 1
        pA, pB, pC, pD = a["price"], b["price"], c["price"], d["price"]
        leg_ab = abs(pB - pA)
        leg_bc = abs(pC - pB)
        leg_cd = abs(pD - pC)
        if leg_ab <= 0 or leg_bc <= 0 or leg_cd <= 0:
            stats["bad_legs"] += 1
            continue
        cd_bars = abs(d["ext_shift"] - c["ext_shift"])
        if cd_bars <= 0:
            stats["bad_legs"] += 1
            continue
        atr14 = tf.atr_before(d["confirm"])
        if atr14 <= 0:
            stats["no_atr"] += 1
            continue
        er_sum = effective_range(tf, c["ext_shift"], d["ext_shift"])
        if er_sum <= 0:
            stats["no_er"] += 1
            continue
        lab_start = d["confirm_shift"] if label_from == "confirm" else d["ext_shift"]
        lab = label_R(tf, lab_start, pD, d["isHigh"])
        if lab is None:
            stats["unlabelled"] += 1
            continue
        R, ext_shift, end_shift = lab
        if R <= 0:
            stats["unlabelled"] += 1
            continue
        owner = owner_tf_minutes(tf_min, cd_bars)
        owner_series = tf_series(tf, owner, bars_by_tf)
        th_rung = 0.0
        if owner_series is not None:
            th_rung = owner_series.atr_before(d["confirm"])
        base_zone = zone_range(tf, c["ext_shift"], cd_bars)
        base_prev = leg_bc
        atr_h1 = atr_at(bars_by_tf, 60, d["confirm"])
        atr_h4 = atr_at(bars_by_tf, 240, d["confirm"])
        atr_d1 = atr_at(bars_by_tf, 1440, d["confirm"])
        rows.append({
            "symbol": symbol,
            "tf": tf_min,
            "tD": int(d["time"]),
            "tConfirm": int(d["confirm"]),
            "pA": pA, "pB": pB, "pC": pC, "pD": pD,
            "legAB": leg_ab, "legBC": leg_bc, "legCD": leg_cd,
            "nBarsCD": cd_bars,
            "ATR14": atr14,
            "ER": leg_cd / er_sum,
            "baseInput": 0.0,
            "baseZone": base_zone,
            "basePrevLeg": leg_bc,
            "ATR_H1": atr_h1, "ATR_H4": atr_h4, "ATR_D1": atr_d1,
            "R": R,
            "barsToExtreme": abs(d["ext_shift"] - ext_shift),
            "ownerTF": owner,
            "thRung": th_rung,
        })
        stats["rows"] += 1
    return rows


def build_leg_rows(symbol: str, tf_min: int, tf: TF, bars_by_tf: dict, stats: dict,
                   label_from: str = "confirm"):
    """One row per pivot D: the impulse leg C->D, where C is the last
    opposite-direction pivot before D (a filtered zigzag can skip the
    pivot in between, so the immediate predecessor is not always opposite)."""
    piv = scan_all(tf)
    stats["pivots"] += len(piv)
    rows = []
    for j in range(1, len(piv)):
        d = piv[j]
        c = None
        for k in range(j - 1, -1, -1):
            if piv[k]["isHigh"] != d["isHigh"]:
                c = piv[k]
                break
        if c is None:
            continue
        stats["legs"] += 1
        pC, pD = c["price"], d["price"]
        leg_cd = abs(pD - pC)
        if leg_cd <= 0:
            stats["bad_legs"] += 1
            continue
        cd_bars = abs(d["ext_shift"] - c["ext_shift"])
        if cd_bars <= 0:
            stats["bad_legs"] += 1
            continue
        atr14 = tf.atr_before(d["confirm"])
        if atr14 <= 0:
            stats["no_atr"] += 1
            continue
        er_sum = effective_range(tf, c["ext_shift"], d["ext_shift"])
        if er_sum <= 0:
            stats["no_er"] += 1
            continue
        # P-TH3-REC-09: the label is the NEXT OPPOSITE CONFIRMED PIVOT — the same
        # six-condition machine that found D. Not a 38.2% pullback, which closes
        # the move on the first small bounce (measured: 23.8 pips after one bar
        # on EURUSD M15, while the swing the chart shows went 38 pips).
        # P-TH3-REC-11: the label is the NEXT OPPOSITE CONFIRMED PIVOT, found by the
        # same six-condition machine that found B — not a 38.2% pullback, which
        # closes the move on the first small bounce.
        lab = label_R_pivot(piv, j, pD, d["isHigh"])
        if lab is None:
            stats["unlabelled"] += 1
            continue
        R, ext_shift, end_shift, rev_i = lab
        # P-TH3-REC-12 (2026-11-15): THE STEP MUST SATISFY "3 UP, 1 BACK".
        # The trader's own rule: by the third rung the market has already turned
        # back at least one full step. A step derived from the amplitude alone can
        # violate it (measured, EURUSD M15: T3 = 33 pips while the swing went 39
        # and the bounce never gave a full step back against that grid).
        # The target is therefore the LARGEST step both conditions allow:
        #   S* = min(R/3, Ret)  — R/3 puts the third rung on the extreme,
        #                         Ret caps it so the reversal is >= one step.
        # Ret = the retrace from the reversal pivot to the next pivot (structure).
        ret = 0.0
        for k2 in range(rev_i + 1, len(piv)):
            if piv[k2]["isHigh"] != piv[rev_i]["isHigh"]:
                ret = abs(piv[rev_i]["price"] - piv[k2]["price"])
                break
        s_star = min(R / 3.0, ret) if ret > 0 else R / 3.0
        if R <= 0:
            stats["unlabelled"] += 1
            continue
        owner = owner_tf_minutes(tf_min, cd_bars)
        owner_series = tf_series(tf, owner, bars_by_tf)
        th_rung = owner_series.atr_before(d["confirm"]) if owner_series is not None else 0.0
        base_zone = zone_range(tf, c["ext_shift"], cd_bars)
        base_prev = abs(pC - piv[k - 1]["price"]) if k >= 1 else 0.0
        atr_h1 = atr_at(bars_by_tf, 60, d["confirm"])
        atr_h4 = atr_at(bars_by_tf, 240, d["confirm"])
        atr_d1 = atr_at(bars_by_tf, 1440, d["confirm"])
        # --- P-TH3-REC-13: THE COLLISION, AT B, WITH NO FUTURE ------------
        # The shelf is the last pivot of D's own type BEFORE the leg started —
        # the level the market broke away from and is now returning to. Its
        # price is a fact from the chart, not a window range.
        pip = pip_of(symbol)
        shelf_px, shelf_bars = 0.0, 0
        for t in range(k - 1, -1, -1):
            if piv[t]["isHigh"] == d["isHigh"]:
                shelf_px = piv[t]["price"]
                shelf_bars = abs(d["ext_shift"] - piv[t]["ext_shift"])
                break
        leg_dir = 1.0 if pD > pC else -1.0
        leg_pips = leg_cd / pip
        leg_minutes = abs(int(d["time"]) - int(c["time"])) / 60.0
        leg_tf = leg_tf_minutes(leg_minutes, tf_min)
        s_leg = tf_series(tf, leg_tf, bars_by_tf)
        atr_legtf = float(s_leg.atr_before(d["confirm"])) if s_leg is not None else atr14
        if atr_legtf <= 0:
            atr_legtf = atr14
        base_pips = base_zone / pip
        # how far B went THROUGH the shelf, in pips of the leg's own direction:
        # positive = overshoot, negative = stopped short of the shelf.
        overshoot_pips = ((pD - shelf_px) * leg_dir) / pip if shelf_px > 0 else 0.0
        collision = 1 if (shelf_px > 0 and base_zone > 0
                          and abs(overshoot_pips) <= base_pips) else 0
        step_oct = leg_pips / 8.0                 # T3 = 3/8, T5 = 5/8 of the leg
        step_imp = (base_pips * base_pips / leg_pips) if leg_pips > 0 else 0.0
        t3_atr = 3.0 * STEP_ATR_MULT * atr_legtf / pip
        rows.append({
            "symbol": symbol, "tf": tf_min,
            "tD": int(d["time"]), "tConfirm": int(d["confirm"]),
            "pC": pC, "pD": pD,
            "legCD": leg_cd, "nBarsCD": cd_bars,
            "ATR14": atr14, "ER": leg_cd / er_sum, "baseInput": 0.0,
            "baseZone": base_zone, "basePrevLeg": base_prev,
            "ATR_H1": atr_h1, "ATR_H4": atr_h4, "ATR_D1": atr_d1,
            "R": R, "Rev": abs(piv[rev_i]["price"] - pD), "Ret": ret, "S": s_star,
            "barsToExtreme": abs(d["ext_shift"] - ext_shift),
            "ownerTF": owner, "thRung": th_rung,
            "shelfPrice": shelf_px, "shelfBars": shelf_bars,
            "overshootPips": overshoot_pips, "collision": collision,
            "baseSize": base_zone,
            "legPips": leg_pips, "legBars": cd_bars,
            "legMinutes": leg_minutes, "legTF": leg_tf, "ATR_legTF": atr_legtf,
            "stepOct": step_oct, "T3Oct": 3.0 * step_oct,
            "stepImp": step_imp, "T3Imp": 3.0 * step_imp,
            "T3AtrPips": t3_atr,
        })
        stats["rows"] += 1
    return rows


def terminal_history_dirs() -> list[str]:
    appdata = os.environ.get("APPDATA", "")
    root = os.path.join(appdata, "MetaQuotes", "Terminal")
    out = []
    for d in glob.glob(os.path.join(root, "*")):
        h = os.path.join(d, "history")
        if os.path.isdir(h):
            out.extend([os.path.join(h, s) for s in os.listdir(h) if os.path.isdir(os.path.join(h, s))])
    return out


def best_hst(symbol: str, tf_min: int, dirs: list[str]) -> str | None:
    best, best_n = None, -1
    for d in dirs:
        p = os.path.join(d, f"{symbol}{tf_min}.hst")
        if not os.path.isfile(p):
            continue
        n = (os.path.getsize(p) - HST_HEADER) // HST_RECORD
        if n > best_n:
            best, best_n = p, n
    return best


def hst_in(dir_path: str, symbol: str, tf_min: int) -> str | None:
    p = os.path.join(dir_path, f"{symbol}{tf_min}.hst")
    return p if os.path.isfile(p) else None


def best_root(symbol: str, dirs: list[str], tfs: list[int]) -> str | None:
    """ONE root per symbol, so the pattern TF and the owner-TF rung share a
    clock. Mixing roots per TF puts a 10080 rung from one broker beside a
    pattern from another and the rung reads 0 (measured: 24/538 rows)."""
    best, best_n = None, -1
    for d in dirs:
        total = 0
        for t in tfs:
            p = hst_in(d, symbol, t)
            if p:
                total += max(0, (os.path.getsize(p) - HST_HEADER) // HST_RECORD)
        if total > best_n:
            best, best_n = d, total
    return best


def fmt(x) -> str:
    if isinstance(x, float):
        return f"{x:.10g}"
    return str(x)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "research",
                                                  "th3-step-model", "abcd_dataset.csv"))
    ap.add_argument("--symbols", default=",".join(SYMBOLS))
    ap.add_argument("--tfs", default=",".join(str(t) for t in TFS))
    ap.add_argument("--history-dir", default="", help="one history/<server> folder")
    ap.add_argument("--label-from", choices=["confirm", "pivot"], default="confirm",
                    help="label scan starts after tConfirm (spec) or after tD (sensitivity)")
    ap.add_argument("--mode", choices=["abcd", "leg"], default="abcd",
                    help="abcd = consecutive quadruples; leg = one impulse leg into every D")
    args = ap.parse_args()

    dirs = [args.history_dir] if args.history_dir else terminal_history_dirs()
    symbols = [s.strip() for s in args.symbols.split(",") if s.strip()]
    tfs = [int(t) for t in args.tfs.split(",") if t.strip()]
    stats = {k: 0 for k in ("pivots", "quadruples", "legs", "bad_legs", "no_atr",
                            "no_er", "unlabelled", "rows")}
    rows, missing = [], []

    for sym in symbols:
        # load every TF once: the owner-TF rung reads the other TFs too
        series = {}
        root = best_root(sym, dirs, tfs)
        for t in OWNER_TFS:
            p = hst_in(root, sym, t) if root else best_hst(sym, t, dirs)
            if not p:
                if t in tfs:
                    missing.append(f"{sym}{t}")
                continue
            bars = load_hst(p)
            if bars is None:
                if t in tfs:
                    missing.append(f"{sym}{t}(short)")
                continue
            series[t] = TF(bars)
        for t in tfs:
            if t not in series:
                continue
            if args.mode == "leg":
                rows.extend(build_leg_rows(sym, t, series[t], series, stats, args.label_from))
            else:
                rows.extend(build_rows(sym, t, series[t], series, stats, args.label_from))
            print(f"[export] {sym} {t:>4}: rows so far {len(rows)}", flush=True)

    cols = LEG_COLUMNS if args.mode == "leg" else COLUMNS
    out = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8", newline="") as fh:
        fh.write(",".join(cols) + "\n")
        for r in rows:
            fh.write(",".join(fmt(r[c]) for c in cols) + "\n")
    print(f"[export] mode={args.mode} wrote {out} rows={len(rows)}")
    print("[export] " + " ".join(f"{k}={v}" for k, v in stats.items()))
    if missing:
        print("[export] MISSING " + " ".join(missing))
    return 0


if __name__ == "__main__":
    sys.exit(main())
