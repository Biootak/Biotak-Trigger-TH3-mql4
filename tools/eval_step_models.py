#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
eval_step_models.py - fit and judge the TH3 step estimators on the exported
ABCD dataset (tools/th3-abcd-export.py / tests/Biotak_TH3_Export.mq4).

Target: y = ln(S*/CD), S* = R/3.  Every model predicts a step in price
units and is homogeneous of degree 1 in price (features are ratios).

  M0  S = CD / K0                          one constant (K0 = geom mean CD/S*)
  M1  S = CD / TH3ClosedK(BC/AB)           the current ratio K table (reference)
  M2  ln(S/CD) = b0 + b1 ln(CD/AB) + b2 ln(CD/BC)
  M3  M2 + b3 ln(CD/ATR14) + b4 ER
  M4  M3, then snapped to the gear ladder x thRung (current snap)
  M5  M3 + b5 ln(Base/CD) on rows with Base>0 (not estimable here: no base)

Fits: ridge with lambda chosen by inner CV (5 contiguous time blocks).
Robust alternative: Huber IRLS, same lambda, reported beside ridge.

Validation (metrics on TEST rows only):
  a) walk-forward by tConfirm, expanding window, min 60 train rows;
  b) leave-one-symbol-out.
Reported per model x validation: median |ln(R/(3S))|, sigma of that residual,
hit rate for R/S in [2.5, 3.5], R/S histogram, paired bootstrap 95% CI of
(hit model - hit M0), and the ceiling 2*Phi(0.168/sigma)-1.
Null: shuffle the fitted S; the R/S histogram must lose its peak at 3.

numpy/scipy only - pandas/statsmodels are not installed on this machine; the
ridge and Huber fits below are the same estimators (closed form / IRLS).
"""
from __future__ import annotations

import argparse
import json
import os
import sys

import numpy as np
from scipy.stats import norm

HIT_LO, HIT_HI = 2.5, 3.5
CEIL_Z = 0.168
LAMBDAS = np.logspace(-4, 2, 25)
GEARS = np.array([0.50, 0.75, 1.00, 1.25, 1.50, 1.75, 2.00])
MAX_FOLD_TRAIN_GAP = 5


# ---------------------------------------------------------------- data
def read_csv(path):
    with open(path, encoding="utf-8") as fh:
        head = fh.readline().strip().split(",")
        rows = []
        for line in fh:
            parts = line.rstrip("\n").split(",")
            if len(parts) != len(head):
                continue
            rows.append(dict(zip(head, parts)))
    out = {}
    int_cols = ("tf", "tD", "tConfirm", "nBarsCD", "ownerTF", "barsToExtreme")
    float_cols = ("pA", "pB", "pC", "pD", "legAB", "legBC", "legCD", "ATR14",
                  "ER", "baseInput", "R", "thRung")
    for k in int_cols:
        if k in head:
            out[k] = np.array([int(float(r[k])) for r in rows])
    for k in float_cols:
        if k in head:
            out[k] = np.array([float(r[k]) for r in rows])
    out["symbol"] = np.array([r["symbol"] for r in rows])
    leg_mode = "legAB" not in head
    ok = (out["legCD"] > 0) & (out["ATR14"] > 0) & (out["R"] > 0)
    if not leg_mode:
        ok &= (out["legAB"] > 0) & (out["legBC"] > 0)
    for k, v in out.items():
        out[k] = v[ok]
    return out, leg_mode


def design(d, leg_mode=False):
    cd, atr, er = d["legCD"], d["ATR14"], d["ER"]
    base = np.maximum(d["baseInput"], 0.0)
    if leg_mode:
        # the user's model: ONE leg + its own energy. AB/BC do not exist.
        x3 = np.column_stack([np.log(cd / atr), er])
        x5 = np.column_stack([x3, np.log(np.where(base > 0, base / cd, 1.0))])
        return {"M3": x3, "M4": x3, "M5": x5}
    ab, bc = d["legAB"], d["legBC"]
    x2 = np.column_stack([np.log(cd / ab), np.log(cd / bc)])
    x3 = np.column_stack([x2[:, 0], x2[:, 1], np.log(cd / atr), er])
    x5 = np.column_stack([x3, np.log(np.where(base > 0, base / cd, 1.0))])
    return {"M2": x2, "M3": x3, "M4": x3, "M5": x5}


# ---------------------------------------------------------------- models
def th3_closed_k(ratio):
    k = np.where(ratio <= 0.85, 2.5,
                 np.where(ratio <= 1.20, 3.0,
                          np.where(ratio <= 1.80, 3.5, 1.666)))
    return np.where(ratio < 0.75, np.nan, k)


def ridge_fit(X, y, lam):
    mu = X.mean(axis=0)
    sd = X.std(axis=0)
    sd[sd <= 0] = 1.0
    Z = np.column_stack([np.ones(len(X)), (X - mu) / sd])
    p = Z.shape[1]
    pen = np.eye(p) * lam
    pen[0, 0] = 0.0
    beta = np.linalg.solve(Z.T @ Z + pen, Z.T @ y)
    return {"mu": mu, "sd": sd, "beta": beta}


def ridge_pred(m, X, cd):
    Z = np.column_stack([np.ones(len(X)), (X - m["mu"]) / m["sd"]])
    yhat = Z @ m["beta"]
    return cd * np.exp(yhat), yhat


def huber_fit(X, y, lam, delta=1.345, iters=60):
    mu = X.mean(axis=0)
    sd = X.std(axis=0)
    sd[sd <= 0] = 1.0
    Z = np.column_stack([np.ones(len(X)), (X - mu) / sd])
    p = Z.shape[1]
    pen = np.eye(p) * lam
    pen[0, 0] = 0.0
    beta = np.linalg.solve(Z.T @ Z + pen, Z.T @ y)
    for _ in range(iters):
        r = y - Z @ beta
        s = 1.4826 * np.median(np.abs(r - np.median(r))) + 1e-12
        w = np.minimum(1.0, delta * s / np.maximum(np.abs(r), 1e-12))
        ZW = Z * w[:, None]
        new = np.linalg.solve(Z.T @ ZW + pen, ZW.T @ y)
        if np.max(np.abs(new - beta)) < 1e-10:
            beta = new
            break
        beta = new
    return {"mu": mu, "sd": sd, "beta": beta}


def inner_lambda(X, y):
    """5 contiguous time blocks inside the training prefix."""
    n = len(X)
    if n < 15:
        return 1.0
    k = min(5, max(2, n // 15))
    bounds = [int(round(n * i / k)) for i in range(k + 1)]
    best, best_mse = 1.0, np.inf
    for lam in LAMBDAS:
        sse, cnt = 0.0, 0
        for f in range(k):
            a, b = bounds[f], bounds[f + 1]
            if b - a < 3 or a < 5:
                continue
            m = ridge_fit(X[:a], y[:a], lam)
            _, yhat = ridge_pred(m, X[a:b], np.ones(b - a))
            sse += float(np.sum((y[a:b] - yhat) ** 2))
            cnt += b - a
        if cnt and sse / cnt < best_mse:
            best, best_mse = lam, sse / cnt
    return best


def snap_gears(s, rung):
    s = np.asarray(s, dtype=float)
    rung = np.asarray(rung, dtype=float)
    out = np.full_like(s, np.nan)
    ok = np.isfinite(rung) & (rung > 0) & np.isfinite(s)
    target = s[ok] / rung[ok]
    idx = np.argmin(np.abs(GEARS[None, :] - target[:, None]), axis=1)
    out[ok] = GEARS[idx] * rung[ok]
    return out


# ---------------------------------------------------------------- folds
def walk_forward(idx, n_min_train=60, n_folds=5):
    order = idx[np.argsort(idx, kind="stable")]   # idx is already time-ordered
    n = len(order)
    if n <= n_min_train + 5:
        return []
    bounds = np.linspace(n_min_train, n, n_folds + 1).astype(int)
    folds = []
    for f in range(n_folds):
        a, b = int(bounds[f]), int(bounds[f + 1])
        if b - a < 3:
            continue
        folds.append((order[:a], order[a:b]))
    return folds


def loso_folds(idx, symbols):
    folds = []
    for s in sorted(set(symbols)):
        test = idx[symbols[idx] == s]
        train = idx[symbols[idx] != s]
        if len(test) >= 3 and len(train) >= 30:
            folds.append((train, test))
    return folds


# ---------------------------------------------------------------- metrics
def metrics(y, yhat, r, cd):
    """y = ln(R/(3CD)), residual ln(R/(3S)) = y - yhat."""
    e = y - yhat
    s = cd * np.exp(yhat)
    rs = r / s
    hit = np.mean((rs >= HIT_LO) & (rs <= HIT_HI))
    sigma = float(np.std(e, ddof=1)) if len(e) > 1 else float("nan")
    ceil = 2.0 * norm.cdf(CEIL_Z / sigma) - 1.0 if sigma and sigma > 0 else float("nan")
    hist, edges = np.histogram(rs, bins=np.arange(0.0, 8.01, 0.25))
    mode = float((edges[hist.argmax()] + edges[hist.argmax() + 1]) / 2) if hist.sum() else float("nan")
    return {
        "n": int(len(e)),
        "med_abs_log_err": float(np.median(np.abs(e))),
        "sigma": sigma,
        "hit": float(hit),
        "hit_n": int(np.sum((rs >= HIT_LO) & (rs <= HIT_HI))),
        "ceiling": float(ceil),
        "rs_median": float(np.median(rs)),
        "rs_mode_bin": mode,
        "hist": {"edges": [float(x) for x in edges], "counts": [int(x) for x in hist]},
        "rs": rs,
    }


def cluster_bootstrap_hit_diff(rs_model, rs_base, clusters, B=2000, seed=20261114):
    """The same statistic, resampling whole symbol x TF clusters. Overlapping
    ABCD rows share three pivots, so the row bootstrap is optimistic; this is
    the conservative reading."""
    rng = np.random.default_rng(seed + 1)
    uniq = sorted(set(clusters))
    if len(uniq) < 3:
        return None
    groups = [np.where(clusters == c)[0] for c in uniq]
    h1 = ((rs_model >= HIT_LO) & (rs_model <= HIT_HI)).astype(float)
    h0 = ((rs_base >= HIT_LO) & (rs_base <= HIT_HI)).astype(float)
    draws = np.empty(B)
    for b in range(B):
        pick = rng.integers(0, len(groups), len(groups))
        k = np.concatenate([groups[i] for i in pick])
        draws[b] = h1[k].mean() - h0[k].mean()
    lo, hi = np.percentile(draws, [2.5, 97.5])
    return {"diff": float(h1.mean() - h0.mean()), "lo": float(lo), "hi": float(hi),
            "strict_positive": bool(lo > 0.0), "clusters": len(uniq)}


def bootstrap_hit_diff(rs_model, rs_base, B=2000, seed=20261114):
    rng = np.random.default_rng(seed)
    n = len(rs_model)
    h1 = ((rs_model >= HIT_LO) & (rs_model <= HIT_HI)).astype(float)
    h0 = ((rs_base >= HIT_LO) & (rs_base <= HIT_HI)).astype(float)
    d0 = h1.mean() - h0.mean()
    draws = np.empty(B)
    for b in range(B):
        k = rng.integers(0, n, n)
        draws[b] = h1[k].mean() - h0[k].mean()
    lo, hi = np.percentile(draws, [2.5, 97.5])
    return {"diff": float(d0), "lo": float(lo), "hi": float(hi),
            "strict_positive": bool(lo > 0.0)}


def fit_predict(model, X, y, cd, d, tr, te, huber=False):
    if model == "M0":
        yhat_tr = np.full(len(tr), y[tr].mean())
        yhat_te = np.full(len(te), y[tr].mean())
        return yhat_te, {"lambda": 0.0, "coef": [float(y[tr].mean())]}
    lam = inner_lambda(X[tr], y[tr])
    m = (huber_fit if huber else ridge_fit)(X[tr], y[tr], lam)
    _, yhat_te = ridge_pred(m, X[te], cd[te])
    return yhat_te, {"lambda": float(lam),
                     "coef": [float(x) for x in m["beta"]]}


def run_validation(name, folds, d, y, Xs, models, huber=False, boot=2000):
    clusters = np.array([f"{s}:{t}" for s, t in zip(d["symbol"], d["tf"])])
    out = {m: {"yhat": [], "idx": []} for m in models}
    for tr, te in folds:
        for model in models:
            if model == "M1":
                k = th3_closed_k(d["legBC"][te] / d["legAB"][te])
                s = d["legCD"][te] / k
                yhat = np.log(np.where(np.isfinite(s) & (s > 0), s / d["legCD"][te], np.nan))
            else:
                X = Xs.get(model)
                yhat, _ = fit_predict(model, X, y, d["legCD"], d, tr, te, huber)
            if model == "M4":
                s = d["legCD"][te] * np.exp(yhat)
                s = snap_gears(s, d["thRung"][te])
                yhat = np.log(s / d["legCD"][te])
            out[model]["yhat"].append(yhat)
            out[model]["idx"].append(te)
    res = {}
    for model in models:
        yh = np.concatenate(out[model]["yhat"])
        ii = np.concatenate(out[model]["idx"])
        ok = np.isfinite(yh) & (d["legCD"][ii] > 0)
        yh, ii = yh[ok], ii[ok]
        res[model] = metrics(y[ii], yh, d["R"][ii], d["legCD"][ii])
        res[model]["_idx"] = ii
        res[model]["_yhat"] = yh
    # paired bootstrap vs M0, on the rows both models share
    for model in models:
        if model == "M0":
            continue
        common, im, ib = np.intersect1d(res[model]["_idx"], res["M0"]["_idx"], return_indices=True)
        if len(common) < 10:
            res[model]["vs_M0"] = {"diff": float("nan"), "lo": float("nan"),
                                   "hi": float("nan"), "strict_positive": False}
            continue
        sm = d["legCD"][common] * np.exp(res[model]["_yhat"][im])
        sb = d["legCD"][common] * np.exp(res["M0"]["_yhat"][ib])
        rs_m = d["R"][common] / sm
        rs_b = d["R"][common] / sb
        res[model]["vs_M0"] = bootstrap_hit_diff(rs_m, rs_b, B=boot)
        res[model]["vs_M0_cluster"] = cluster_bootstrap_hit_diff(
            rs_m, rs_b, clusters[common], B=boot)
    for model in models:
        res[model].pop("_idx", None)
        res[model].pop("_yhat", None)
        res[model].pop("rs", None)
    return res


def pooled_rs(res, model):
    return np.array(res[model]["_rs"]) if "_rs" in res[model] else None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--csv", default=os.path.join(os.path.dirname(__file__), "research",
                                                  "th3-step-model", "abcd_dataset.csv"))
    ap.add_argument("--boot", type=int, default=2000)
    ap.add_argument("--json", default="")
    args = ap.parse_args()

    d, leg_mode = read_csv(args.csv)
    n = len(d["tConfirm"])
    order = np.argsort(d["tConfirm"], kind="stable")
    for k, v in d.items():
        d[k] = v[order]
    y = np.log(d["R"] / (3.0 * d["legCD"]))
    Xs = design(d, leg_mode)
    idx = np.arange(n)

    print(f"dataset rows={n} symbols={sorted(set(d['symbol']))} "
          f"mode={'one-leg' if leg_mode else 'abcd'}")
    print(f"ln(S*/CD): mean={y.mean():+.4f} sd={y.std(ddof=1):.4f} "
          f"median={np.median(y):+.4f}")
    print(f"K0 = exp(-mean) = {np.exp(-y.mean()):.4f}")

    wf = walk_forward(idx)
    lo = loso_folds(idx, d["symbol"])
    models = ["M0", "M3", "M4"] if leg_mode else ["M0", "M1", "M2", "M3", "M4"]
    if (d["baseInput"] > 0).sum() >= 60:
        models.append("M5")
    else:
        print(f"M5: skipped, baseInput>0 rows = {(d['baseInput'] > 0).sum()} "
              "(the auto scan has no hand-typed base)")

    wf_res = run_validation("walk-forward", wf, d, y, Xs, models, boot=args.boot)
    lo_res = run_validation("leave-one-symbol-out", lo, d, y, Xs, models, boot=args.boot)
    hub_res = None
    if len(wf) and "M3" in models:
        hub_res = run_validation("walk-forward (Huber)", wf, d, y, Xs, ["M0", "M3"],
                                 huber=True, boot=args.boot)

    def table(title, res):
        print("\n" + "=" * 100)
        print(title)
        print(f"{'model':5s} {'n':>5s} {'med|e|':>8s} {'sigma':>7s} {'hit':>7s} "
              f"{'R/S med':>8s} {'peak':>6s} {'ceiling':>8s} {'vs M0 [95% CI]':>26s} "
              f"{'clustered':>26s}")
        for m in res:
            r = res[m]
            ci = r.get("vs_M0")
            cis = "-" if ci is None else f"{ci['diff']:+.3f} [{ci['lo']:+.3f},{ci['hi']:+.3f}]"
            cc = r.get("vs_M0_cluster")
            ccs = "-" if not cc else f"lo={cc['lo']:+.3f} ({cc['clusters']} cl)"
            print(f"{m:5s} {r['n']:5d} {r['med_abs_log_err']:8.4f} {r['sigma']:7.4f} "
                  f"{r['hit']:7.3f} {r['rs_median']:8.3f} {r['rs_mode_bin']:6.2f} "
                  f"{r['ceiling']:8.3f} {cis:>26s} {ccs:>26s}")
        print("hist of R/S (three heaviest bins):")
        for m in res:
            r = res[m]
            counts = r["hist"]["counts"]
            edges = r["hist"]["edges"]
            top = sorted(range(len(counts)), key=lambda i: -counts[i])[:3]
            parts = [f"{edges[i]:.2f}-{edges[i+1]:.2f}:{counts[i]}" for i in top]
            print(f"  {m:3s} peak={parts[0]:>18s} next={parts[1]:>18s} {parts[2]:>18s} "
                  f"hit_mass={r['hit']:.3f}")

    table("A) WALK-FORWARD BY TIME (expanding, min 60 train rows)", wf_res)
    table("B) LEAVE-ONE-SYMBOL-OUT", lo_res)
    if hub_res:
        table("C) HUBER ALTERNATIVE (walk-forward)", hub_res)

    # full-sample fit: the numbers the port carries
    print("\n" + "=" * 100)
    print("FULL-SAMPLE FIT (ridge, lambda by inner CV) - the coefficients to port")
    print(f"M0: ln(S/CD) = {y.mean():+.6f}   ->  K0 = {np.exp(-y.mean()):.6f}")
    full = {}
    for model in (["M3"] if leg_mode else ["M2", "M3"]):
        X = Xs[model]
        lam = inner_lambda(X, y)
        m = ridge_fit(X, y, lam)
        raw = m["beta"][1:] / m["sd"]
        raw0 = m["beta"][0] - float(np.sum(m["beta"][1:] * m["mu"] / m["sd"]))
        _, yhat = ridge_pred(m, X, d["legCD"])
        r = metrics(y, yhat, d["R"], d["legCD"])
        full[model] = {"lambda": float(lam), "intercept": float(raw0),
                       "coef": [float(x) for x in raw],
                       "med_abs_log_err": r["med_abs_log_err"], "sigma": r["sigma"],
                       "hit": r["hit"]}
        print(f"{model}: lambda={lam:.5f}  intercept={raw0:+.6f}  coef={np.round(raw, 6).tolist()}")
        print(f"    in-sample med|e|={r['med_abs_log_err']:.4f} sigma={r['sigma']:.4f} hit={r['hit']:.3f}")
    # per-fold stability of M3's coefficients
    if "M3" in models and len(wf) > 1:
        print("M3 per fold (lambda, intercept, b1..b4):")
        X = Xs["M3"]
        for f, (tr, te) in enumerate(wf, 1):
            lam = inner_lambda(X[tr], y[tr])
            m = ridge_fit(X[tr], y[tr], lam)
            raw = m["beta"][1:] / m["sd"]
            raw0 = m["beta"][0] - float(np.sum(m["beta"][1:] * m["mu"] / m["sd"]))
            print(f"  fold {f}: n_train={len(tr):3d} lam={lam:.5f} b0={raw0:+.4f} "
                  + " ".join(f"{x:+.4f}" for x in raw))


    rng = np.random.default_rng(20261114)
    s0 = d["legCD"] * np.exp(np.full(n, y.mean()))
    if s0 is not None:
        rs_real = d["R"] / s0
        rs_null = d["R"] / s0[rng.permutation(n)]
        def peak(x):
            h, e = np.histogram(x, bins=np.arange(0, 8.01, 0.25))
            i = h.argmax()
            return float((e[i] + e[i + 1]) / 2), float(np.mean((x >= HIT_LO) & (x <= HIT_HI)))
        pr, hr = peak(rs_real)
        pn, hn = peak(rs_null)
        print("\n" + "=" * 100)
        print("NULL TEST (full-sample M0 step, then the same steps shuffled across rows)")
        print(f"  real   : R/S peak at {pr:.2f}  hit={hr:.3f}")
        print(f"  shuffle: R/S peak at {pn:.2f}  hit={hn:.3f}")

    # decision
    print("\n" + "=" * 100)
    decision = "M0"
    for m in ["M2", "M3", "M4"]:
        if m not in models:
            continue
        a = wf_res[m]["vs_M0"]
        b = lo_res[m]["vs_M0"]
        ok = a["strict_positive"] and b["strict_positive"]
        print(f"adopt {m}? walk-forward CI lo={a['lo']:+.3f}, "
              f"LOSO CI lo={b['lo']:+.3f} -> {'YES' if ok else 'no'}")
        if ok:
            decision = m
            break
    print(f"DECISION: {decision}")

    out = {
        "dataset": {"rows": n, "symbols": sorted(set(d["symbol"])),
                    "y_mean": float(y.mean()), "y_sd": float(y.std(ddof=1)),
                    "K0": float(np.exp(-y.mean()))},
        "walk_forward": {m: {k: v for k, v in wf_res[m].items()} for m in models},
        "loso": {m: {k: v for k, v in lo_res[m].items()} for m in models},
        "huber_walk_forward": ({m: hub_res[m] for m in hub_res} if hub_res else None),
        "full_sample_fit": full,
        "decision": decision,
    }
    if args.json:
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump(out, fh, indent=1)
        print(f"json -> {args.json}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
