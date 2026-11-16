"""Formula registry: adding a candidate model is one entry, nothing else.

Every model is a pure function of the collision-time row. Two kinds exist so far:

  fixed_k    Step = legCD / K0                  (the product's formula today)
  loglinear  ln Step = a + sum(b_i * ln f_i)    (any set of named features)

`FIXED_K` models are fitted by their geometric mean; `LOG_LINEAR` models by ridge
with lambda chosen on contiguous inner CV blocks. Coefficients belong to the fit,
never to the source.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field

import numpy as np

# --------------------------------------------------------------- features
# Every entry is zero-lookahead: it reads only columns recorded at/ before tConfirm.
FEATURES = {
    "ln_cd": lambda r: r["legCD"] if r["legCD"] > 0 else None,      # travel
    "ln_atr": lambda r: r["ATR14"] if r["ATR14"] > 0 else None,      # local ruler
    "ln_nb": lambda r: r["nBarsCD"] if r["nBarsCD"] > 0 else None,   # duration
    "er": lambda r: r["ER"] if r["ER"] > 0 else None,                # efficiency
    "ln_base": lambda r: r["baseZone"] if r["baseZone"] > 0 else None,
    "ln_baseprev": lambda r: r["basePrevLeg"] if r["basePrevLeg"] > 0 else None,
    "ln_h1": lambda r: r["ATR_H1"] if r["ATR_H1"] > 0 else None,
    "ln_h4": lambda r: r["ATR_H4"] if r["ATR_H4"] > 0 else None,
    "ln_d1": lambda r: r["ATR_D1"] if r["ATR_D1"] > 0 else None,
}
LOGGED = {"ln_cd", "ln_atr", "ln_nb", "ln_base", "ln_baseprev", "ln_h1", "ln_h4", "ln_d1"}


@dataclass
class Spec:
    name: str
    version: str
    kind: str                       # "fixed_k" | "loglinear"
    feats: tuple = ()
    note: str = ""


REGISTRY: list[Spec] = []


def register(name, version, kind, feats=(), note=""):
    REGISTRY.append(Spec(name, version, kind, tuple(feats), note))


# The product's current ruler, for reference.
register("M0_cd_k", "1.0.0", "fixed_k", note="Step = legCD / K0 (today's product)")
# Volatility first: the direction the data points at.
register("A_atr", "1.0.0", "loglinear", ["ln_atr"], "Step = c * ATR14")
register("A_atr_cd", "1.0.0", "loglinear", ["ln_atr", "ln_cd"], "does the leg add anything?")
register("A_atr_base", "1.0.0", "loglinear", ["ln_atr", "ln_base"], "does the base add anything?")
register("A_atr_baseprev", "1.0.0", "loglinear", ["ln_atr", "ln_baseprev"], "base = prior swing")
register("A_rulers", "1.0.0", "loglinear", ["ln_atr", "ln_h1", "ln_h4", "ln_d1"], "which ruler?")
# P-TH3-STEP-24 (2026-11-15): the two families the chart's own choice sits in.
#   A_leg       — "the step is a fraction of the leg" (leg/8 is b=1, c=1/8).
#   A_leg_prior — "the step is a fraction of the leg, corrected by the prior
#                 swing": with rho = leg/prior that is exactly a power law in
#                 (leg, prior), so a fit of the two exponents tests the shape
#                 without any constant being typed in.
register("A_leg", "1.0.0", "loglinear", ["ln_cd"], "is the step a fraction of the leg?")
register("A_leg_prior", "1.0.0", "loglinear", ["ln_cd", "ln_baseprev"],
         "the rho family: leg corrected by the prior swing")
register("A_full", "1.0.0", "loglinear",
         ["ln_atr", "ln_cd", "ln_nb", "er", "ln_base"], "everything on the table")


def _nyquist_step(r):
    """P-TH3-STEP-25 candidate: the pasted 'continuous Nyquist-reflection' law.

    Step = legCD / K, K = max(1, (3 + 5 N^2/(N^2+400)) * rho^1.3),
    rho = clamp(legCD / priorSwing, 0.25, 1.0). Zero free coefficients,
    so the judge scores it as-is; no refit can rescue the shape.
    """
    leg = r["legCD"]
    n = max(1.0, r.get("nBarsCD", 0.0))
    prior = r.get("basePrevLeg", 0.0)
    rho = 1.0 if prior <= 0 else min(1.0, max(0.25, leg / prior))
    n2 = n * n
    k_base = 3.0 + 5.0 * (n2 / (n2 + 400.0))
    k_eff = max(1.0, k_base * rho ** 1.3)
    return leg / k_eff


DIRECT = {"N_nyquist": _nyquist_step}
register("N_nyquist", "1.0.0", "direct",
         note="the pasted continuous Nyquist-reflection law, scored as-is")


def _matrix(rows, feats):
    """Design matrix + keep-mask (rows where any feature is absent are dropped)."""
    keep, X = [], []
    for r in rows:
        vals = []
        ok = True
        for f in feats:
            v = FEATURES[f](r)
            if v is None or v <= 0:
                ok = False
                break
            vals.append(math.log(v) if f in LOGGED else v)
        if ok:
            keep.append(True)
            X.append([1.0] + vals)
        else:
            keep.append(False)
    return np.array(X, float), np.array(keep, bool)


def _ridge(X, y, lam):
    A = X.T @ X + lam * np.eye(X.shape[1])
    A[0, 0] -= lam
    return np.linalg.solve(A, X.T @ y)


def _inner_lambda(X, y, folds=4):
    n = len(y)
    if n < 80:
        return 0.1
    best, best_err = 1.0, np.inf
    for lam in (0.003, 0.01, 0.03, 0.1, 0.3, 1.0, 3.0):
        err = 0.0
        for f in range(folds):
            a, b = int(n * f / folds), int(n * (f + 1) / folds)
            tr = np.r_[0:a, b:n]
            if len(tr) < 50 or b - a < 10:
                continue
            w = _ridge(X[tr], y[tr], lam)
            err += float(np.sum((y[a:b] - X[a:b] @ w) ** 2))
        if err < best_err:
            best_err, best = err, lam
    return best


def fit(spec: Spec, rows):
    """Fit on the given rows; returns params or None when the data cannot answer."""
    if spec.kind == "direct":
        if len(rows) < 20:
            return None
        return {"fn": spec.name, "n": len(rows)}

    if spec.kind == "fixed_k":
        cd = np.array([r["legCD"] for r in rows])
        s = np.array([r["step"] for r in rows])
        if len(rows) < 20:
            return None
        return {"K0": float(np.exp(np.mean(np.log(cd / s)))), "n": len(rows)}

    # _matrix already returns only the usable rows, so X is compact and `keep`
    # is the mask that maps it back onto `rows`.
    X, keep = _matrix(rows, spec.feats)
    y = np.log(np.array([r["step"] for r in rows])[keep])
    if len(y) < 40:
        return None
    lam = _inner_lambda(X, y)
    w = _ridge(X, y, lam)
    return {"w": [float(x) for x in w], "lam": lam, "n": int(len(y)),
            "feats": list(spec.feats)}


def predict(spec: Spec, params, rows):
    """Step for every row; NaN where a feature is absent (those rows are skipped)."""
    if params is None:
        return np.full(len(rows), np.nan)
    if spec.kind == "direct":
        fn = DIRECT[params["fn"]]
        return np.array([fn(r) for r in rows]), np.ones(len(rows), bool)
    if spec.kind == "fixed_k":
        return np.array([r["legCD"] for r in rows]) / params["K0"], np.ones(len(rows), bool)
    X, keep = _matrix(rows, spec.feats)
    out = np.full(len(rows), np.nan)
    if keep.any():
        out[keep] = np.exp(X @ np.array(params["w"]))
    return out, keep


def formula_text(spec: Spec, params):
    """Human/MQL4-ready form of a fitted model (provenance travels with it)."""
    if params is None:
        return f"{spec.name}: unfitted"
    if spec.kind == "direct":
        return (f"{spec.name} v{spec.version}: Step = legCD / max(1, "
                f"(3 + 5 N^2/(N^2+400)) * rho^1.3), rho = clamp(legCD/prior, .25, 1)")
    if spec.kind == "fixed_k":
        return f"{spec.name} v{spec.version}: Step = legCD / {params['K0']:.6g}  (n={params['n']})"
    w = params["w"]
    terms = " + ".join(f"{w[i+1]:+.4f}*ln({f[3:] if f.startswith('ln_') else f})"
                       for i, f in enumerate(params["feats"]))
    return (f"{spec.name} v{spec.version}: ln Step = {w[0]:+.4f} {terms}"
            f"   [lam={params['lam']}, n={params['n']}]")
