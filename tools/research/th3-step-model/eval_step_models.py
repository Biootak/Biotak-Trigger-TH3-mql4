"""Automatic judge for the TH3 step formula.

Reads leg_dataset.csv (one row per confirmed pivot D), fits every candidate model on
past data only, validates by walk-forward AND leave-one-symbol-out, and prints a
verdict. Nothing here is hand-picked: the coefficients come from the fit, lambda
from inner CV, and the winner from the stated decision rule.

    y   = ln(S*/legCD),  S* = R/3          (R = post-D move to first >=38.2% retrace)
    hit = R/S in [2.5, 3.5]

Models (all degree-1 homogeneous in price, zero lookahead features):
    M0    S = legCD / K0                       (current product formula)
    M_atr S = c * ATR14                        (one parameter)
    M3    y ~ 1 + ln(CD/ATR) + ln(nBars) + ER  (ridge, lambda by inner CV)
    M4    M3 then snap S to the TH gear ladder of thRung
Usage: python eval_step_models.py [csv] [--boots 2000]
"""
import csv
import sys

import numpy as np

CSV = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("-") else "leg_dataset.csv"
BOOTS = 2000
if "--boots" in sys.argv:
    BOOTS = int(sys.argv[sys.argv.index("--boots") + 1])
GEARS = np.array([0.50, 0.75, 1.00, 1.25, 1.50, 1.75, 2.00])


def num(r, k, d=np.nan):
    try:
        v = r[k]
        return float(v) if v not in ("", None) else d
    except (KeyError, ValueError):
        return d


def load(path):
    rows = list(csv.DictReader(open(path)))
    out = []
    for r in rows:
        cd, R, atr = num(r, "legCD"), num(r, "R"), num(r, "ATR14")
        if not (cd > 0 and R > 0 and atr > 0):
            continue
        out.append(dict(sym=r["symbol"], tf=num(r, "tf"), t=num(r, "tD"),
                        cd=cd, atr=atr, nb=max(num(r, "nBarsCD", 1.0), 1.0),
                        er=num(r, "ER", 0.5), R=R, rung=num(r, "thRung", 0.0)))
    return out


def features(d, with_abc=False):
    cd, atr, nb, er = d["cd"], d["atr"], d["nb"], d["er"]
    X = [1.0, np.log(cd / atr), np.log(nb), er]
    return np.array(X, float)


def fit_ridge(X, y, lam):
    A = X.T @ X + lam * np.eye(X.shape[1])
    A[0, 0] -= lam            # never shrink the intercept
    return np.linalg.solve(A, X.T @ y)


def inner_lambda(X, y, folds=4):
    """Pick lambda by contiguous-block inner CV (time-ordered)."""
    best, best_err = 1.0, np.inf
    n = len(y)
    if n < 80:
        return 0.1
    for lam in (0.003, 0.01, 0.03, 0.1, 0.3, 1.0, 3.0):
        err = 0.0
        for f in range(folds):
            a, b = int(n * f / folds), int(n * (f + 1) / folds)
            tr = np.r_[0:a, b:n]
            if len(tr) < 50 or b - a < 10:
                continue
            w = fit_ridge(X[tr], y[tr], lam)
            err += np.sum((y[a:b] - X[a:b] @ w) ** 2)
        if err < best_err:
            best_err, best = err, lam
    return best


def fit_predict(train, test):
    """Return {model: S} fitted on train rows, predicted for test rows."""
    cd_tr = np.array([d["cd"] for d in train]); R_tr = np.array([d["R"] for d in train])
    s_tr = R_tr / 3.0
    atr_tr = np.array([d["atr"] for d in train])
    X_tr = np.array([features(d) for d in train])
    y_tr = np.log(s_tr / cd_tr)

    K0 = float(np.exp(np.mean(np.log(cd_tr / s_tr))))
    c = float(np.exp(np.mean(np.log(s_tr / atr_tr))))
    lam = inner_lambda(X_tr, y_tr)
    w = fit_ridge(X_tr, y_tr, lam)

    out = {}
    S = {
        "M0": np.array([d["cd"] for d in test]) / K0,
        "M_atr": np.array([d["atr"] for d in test]) * c,
        "M3": np.array([d["cd"] * np.exp(features(d) @ w) for d in test]),
    }
    for k, v in S.items():
        out[k] = np.maximum(v, 1e-9)
    rung = np.array([d["rung"] for d in test])
    snapped = []
    for s, th in zip(out["M3"], rung):
        if th > 0:
            snapped.append(float(GEARS[np.argmin(np.abs(GEARS * th - s))]) * th)
        else:
            snapped.append(s)
    out["M4"] = np.maximum(np.array(snapped), 1e-9)
    return out, dict(K0=K0, c=c, lam=lam, w=w, n_train=len(train))


def score(dtest, S):
    R = np.array([d["R"] for d in dtest])
    e = np.log(R / (3.0 * S))
    hit = ((R / S >= 2.5) & (R / S <= 3.5)).astype(float)
    return dict(sigma=float(np.std(e)), med=float(np.median(np.abs(e))),
                hit=hit, ratio=R / S, err=e)


def folds_walkforward(data, nfolds=8, min_train=60):
    order = np.argsort([d["t"] for d in data])
    n = len(order)
    out = []
    for f in range(1, nfolds + 1):
        cut = int(n * (1 - (nfolds - f + 1) / (nfolds + 1)))
        if cut < min_train:
            continue
        tr = [data[i] for i in order[:cut]]
        te = [data[i] for i in order[cut:int(n * (1 - (nfolds - f) / (nfolds + 1)))]]
        if tr and len(te) >= 10:
            out.append((tr, te))
    return out


def folds_loso(data):
    out = []
    syms = sorted({d["sym"] for d in data})
    for s in syms:
        tr = [d for d in data if d["sym"] != s]
        te = [d for d in data if d["sym"] == s]
        if len(te) >= 30 and len(tr) >= 100:
            out.append((tr, te))
    return out


def evaluate(data, folds, tag):
    preds = {m: [] for m in ("M0", "M_atr", "M3", "M4")}
    tests = []
    fits = []
    for tr, te in folds:
        S, info = fit_predict(tr, te)
        fits.append(info)
        tests.extend(te)
        for m in preds:
            preds[m].append(S[m])
    res = {}
    for m in preds:
        S = np.concatenate(preds[m])
        res[m] = score(tests, S)
    return res, fits


def boot(a, b, rng, n=BOOTS):
    d = a - b
    if len(d) < 20:
        return (np.nan, np.nan)
    idx = rng.integers(0, len(d), (n, len(d)))
    diffs = d[idx].mean(1)
    return tuple(np.percentile(diffs, [2.5, 97.5]))


def main():
    data = load(CSV)
    rng = np.random.default_rng(7)
    print(f"rows={len(data)}  symbols={sorted({d['sym'] for d in data})}  source={CSV}")
    wf = folds_walkforward(data)
    lo = folds_loso(data)
    print(f"walk-forward folds={len(wf)} (test rows={sum(len(t) for _, t in wf)})"
          f" | LOSO folds={len(lo)} (test rows={sum(len(t) for _, t in lo)})")

    table = {}
    for tag, folds in (("walk-forward", wf), ("LOSO", lo)):
        res, fits = evaluate(data, folds, tag)
        table[tag] = res
        print(f"\n=== {tag} ===")
        for m, r in res.items():
            print(f"  {m:6s} sigma={r['sigma']:.3f}  med|e|={r['med']:.3f}  hit={100*r['hit'].mean():5.1f}%")
        if tag == "walk-forward":
            f = fits[-1]
            print(f"  last fit: K0={f['K0']:.3f}  c(ATR)={f['c']:.3f}  lam={f['lam']}  "
                  f"w={np.round(f['w'], 4)}")

    print("\n=== paired bootstrap vs M0 (95% CI of hit-rate difference) ===")
    verdict_rows = []
    for tag in ("walk-forward", "LOSO"):
        base = table[tag]["M0"]["hit"]
        for m in ("M_atr", "M3", "M4"):
            lo_, hi_ = boot(table[tag][m]["hit"], base, rng)
            ok = (lo_ is not None) and (lo_ > 0)
            verdict_rows.append((tag, m, lo_, hi_, ok))
            print(f"  {tag:12s} {m:6s} diff={100*(table[tag][m]['hit'].mean()-base.mean()):+5.1f}pp "
                  f"CI=[{100*lo_:+.1f}, {100*hi_:+.1f}]  {'BEATS' if ok else 'no'}")

    # decision rule: simplest model with CI lower bound > 0 on BOTH validations
    print("\n=== DECISION ===")
    order = ["M_atr", "M3", "M4"]
    winner = None
    for m in order:
        if all(ok for tag, mm, _, _, ok in verdict_rows if mm == m)\
           and len([1 for tag, mm, _, _, ok in verdict_rows if mm == m and ok]) == 2:
            winner = m
            break
    if winner is None:
        print("  none beats M0 on both validations -> keep M0 (Step = CD/K0)")
    else:
        print(f"  adopt {winner} (simplest model beating M0 on BOTH validations)")
    for m in ("M0", "M_atr", "M3"):
        r = table["walk-forward"][m]
        print(f"  {m:6s} R/S  q10={np.percentile(r['ratio'],10):.2f} "
              f"med={np.median(r['ratio']):.2f} q90={np.percentile(r['ratio'],90):.2f}")

    # null test: keep the fitted steps but assign them to the WRONG pivots.
    # If the formula carries no information, the band share must not change.
    r = table["walk-forward"]["M_atr"]
    R_all = np.array([d["R"] for d in data[:len(r["ratio"])]])
    S_all = R_all / r["ratio"]
    null_hits = []
    for _ in range(200):
        sh = R_all / rng.permutation(S_all)
        null_hits.append(np.mean((sh >= 2.5) & (sh <= 3.5)))
    null_hits = np.array(null_hits)
    print(f"  null (steps shuffled across pivots): hit={100*null_hits.mean():.1f}% "
          f"[95% {100*np.percentile(null_hits,2.5):.1f}-{100*np.percentile(null_hits,97.5):.1f}]"
          f"  vs real {100*r['hit'].mean():.1f}%")

    sigma = table["walk-forward"]["M3"]["sigma"]
    print(f"\n  sigma(best)={sigma:.3f} -> exact single line is "
          f"{'NOT attainable' if sigma > 0.30 else 'plausible'}; "
          f"uncertainty band = x{np.exp(-sigma):.2f} .. x{np.exp(+sigma):.2f} around S")


if __name__ == "__main__":
    main()
