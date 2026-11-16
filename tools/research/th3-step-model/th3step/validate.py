"""Validation: walk-forward, leave-one-symbol-out, paired bootstrap, null test.

Nothing here may look at the future: a fold trains only on rows EARLIER in time
(walk-forward) or from OTHER symbols (LOSO). The label is the only forward value.
"""
from __future__ import annotations

import math

import numpy as np

from .models import fit, predict

HIT_LO, HIT_HI = 2.5, 3.5           # R/Step band that counts as "the turn was the rung"


def folds_wf(rows, nfolds=8, min_train=200, min_test=50):
    n = len(rows)
    out = []
    for f in range(1, nfolds):
        a, b = int(n * f / nfolds), int(n * (f + 1) / nfolds)
        if a < min_train or (b - a) < min_test:
            continue
        out.append((rows[:a], rows[a:b]))
    return out


def folds_loso(rows):
    out = []
    for s in sorted({r["symbol"] for r in rows}):
        te = [r for r in rows if r["symbol"] == s]
        tr = [r for r in rows if r["symbol"] != s]
        if len(te) >= 50 and len(tr) >= 200:
            out.append((tr, te))
    return out


def predict_folds(spec, folds):
    """{key: step} pooled over folds; keys are (symbol, t)."""
    pred = {}
    for tr, te in folds:
        p = fit(spec, tr)
        if p is None:
            continue
        vals, keep = predict(spec, p, te)
        for r, v, k in zip(te, vals, keep):
            if k and v == v and v > 0:
                pred[(r["symbol"], r["t"])] = float(v)
    return pred


def per_row(pred, rows):
    """{key: (R/Step, is_hit, log error vs 3)} — everything later metrics need."""
    by = {(r["symbol"], r["t"]): r for r in rows}
    out = {}
    for k, v in pred.items():
        r = by.get(k)
        if not r or v <= 0:
            continue
        ratio = r["R"] / v
        out[k] = (ratio, HIT_LO <= ratio <= HIT_HI, math.log(ratio / 3.0))
    return out


def metrics(pr):
    if not pr:
        return {"n": 0, "sigma": float("nan"), "bias": float("nan"),
                "med": float("nan"), "hit": 0.0, "q50": float("nan")}
    e = np.array([v[2] for v in pr.values()])
    rat = np.array([v[0] for v in pr.values()])
    hit = np.array([v[1] for v in pr.values()], bool)
    return {"n": int(len(e)), "sigma": float(np.std(e)), "bias": float(np.mean(e)),
            "med": float(np.median(np.abs(e))), "hit": float(hit.mean()),
            "q50": float(np.median(rat))}


def paired_bootstrap(a, b, boots=800, seed=7):
    """Hit-rate difference a-b on the rows BOTH models answered."""
    ks = [k for k in a if k in b]
    if len(ks) < 50:
        return None
    ha = np.array([1.0 if a[k][1] else 0.0 for k in ks])
    hb = np.array([1.0 if b[k][1] else 0.0 for k in ks])
    d = ha - hb
    rng = np.random.default_rng(seed)
    idx = rng.integers(0, len(d), (boots, len(d)))
    m = d[idx].mean(axis=1)
    return {"diff": float(d.mean()), "lo": float(np.percentile(m, 2.5)),
            "hi": float(np.percentile(m, 97.5)), "n": int(len(d))}


def null_hit(rows, make_folds, n_draws=5, seed=11):
    """Shuffle the labels, refit, re-score: what 'no skill' scores on this data."""
    from .models import REGISTRY

    best = max(REGISTRY, key=lambda s: s.name == "A_atr")
    rng = np.random.default_rng(seed)
    hits = []
    for d in range(n_draws):
        shuffled = [dict(r) for r in rows]
        perm = rng.permutation(len(shuffled))
        for i, j in enumerate(perm):
            shuffled[i]["R"] = rows[j]["R"]
            shuffled[i]["step"] = rows[j]["R"] / 3.0
        pred = predict_folds(best, make_folds(shuffled))
        hits.append(metrics(per_row(pred, shuffled))["hit"])
    return float(np.mean(hits)), float(np.std(hits))
