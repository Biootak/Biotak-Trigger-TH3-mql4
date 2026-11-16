"""The judge: fit every registered model, score it twice, rank, log.

Usage
  python -m th3step.judge data/leg_v2.csv --boots 800
  python -m th3step.judge data/leg_v2.csv --accept     # crown today's winner

Every run appends one block to PROGRESS.md and writes runs/<stamp>.json, so the
history of what was tried and what it scored is automatic, not remembered.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time

from . import data as ds
from .models import REGISTRY, fit, formula_text
from .validate import (folds_loso, folds_wf, metrics, null_hit, paired_bootstrap,
                       per_row, predict_folds)

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


DOC = os.path.join(HERE, "..", "..", "..", "docs", "TH3-FORMULA-STATE-2026-11-15.md")
AUTO_START = "<!-- AUTO:START"
AUTO_END = "<!-- AUTO:END -->"


def write_state_doc(payload, table, null_m, verdict):
    """Rewrite the marked block of the state doc. Numbers never go stale."""
    block = [AUTO_START + " — نوشتهٔ judge.py؛ دستی ویرایش نکن -->",
             f"### وضعیت لحظه‌ای (خودکار) — {payload['stamp']}", "",
             f"- دیتاست: `{payload['data']}` · {payload['rows']} ردیف · sha `{payload['data_sha']}` · git `{payload['git']}`",
             f"- تست Null (لیبل بُر‌خورده): **{null_m:.1%}** — هر عددی نزدیک این، نویز است",
             "", "| مدل | σ (wf) | hit (wf) | Δ نسبت به M0 [95% CI] | hit (LOSO) | σ (LOSO) |",
             "|---|---|---|---|---|---|"]
    for r in table:
        b = r["boot_vs_M0"]
        ci = f"{b['diff']:+.3f} [{b['lo']:+.3f},{b['hi']:+.3f}]" if b else "—"
        block.append(f"| `{r['name']}` | {r['wf']['sigma']:.3f} | {r['wf']['hit']:.1%} | {ci} | "
                     f"{r['loso']['hit']:.1%} | {r['loso']['sigma']:.3f} |")
    block += ["", f"**{verdict}**", ""]
    block.append("فرمول‌های فیت‌شده (ضریب‌ها روی همین دیتاست، نه انتخاب دستی):")
    block.append("")
    for r in table:
        block.append(f"- `{r['formula']}`")
    champ = os.path.join(HERE, "champion.json")
    if os.path.exists(champ):
        try:
            c = json.load(open(champ, encoding="utf-8"))
            block += ["", f"قهرمان تأییدشده (`champion.json`): `{c['name']}` v{c['version']}"]
        except Exception:
            pass
    block += ["", "لاگ کامل اجراها: `tools/research/th3-step-model/PROGRESS.md` · "
                  "بایگانی ماشین‌خوان: `runs/*.json`", AUTO_END]
    text = open(DOC, encoding="utf-8").read() if os.path.exists(DOC) else ""
    if AUTO_START in text and AUTO_END in text:
        head, rest = text.split(AUTO_START, 1)
        tail = rest.split(AUTO_END, 1)[1]
        text = head + "\n".join(block) + tail
    else:
        text = text.rstrip() + "\n\n" + "\n".join(block) + "\n"
    try:
        with open(DOC, "w", encoding="utf-8") as fh:
            fh.write(text)
        print(f"[doc] {os.path.normpath(DOC)}")
    except OSError as e:
        print(f"[doc] could not write {DOC}: {e}")


def git_sha():
    try:
        return subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=HERE,
                              capture_output=True, text=True).stdout.strip() or "nogit"
    except Exception:
        return "nogit"


def run(rows, boots, accept=False, csv_path=""):
    wf = folds_wf(rows)
    loso = folds_loso(rows)
    print(f"[data] rows={len(rows)}  symbols={sorted({r['symbol'] for r in rows})}")
    print(f"[data] coverage: " + ", ".join(f"{k}={v:.0%}" for k, v in ds.inventory(rows).items()))
    print(f"[folds] walk-forward={len(wf)}  LOSO={len(loso)}\n")

    base = predict_folds(next(s for s in REGISTRY if s.name == "M0_cd_k"), wf)
    base_pr = per_row(base, rows)

    table = []
    for spec in REGISTRY:
        res = {"name": spec.name, "version": spec.version, "note": spec.note,
               "feats": list(spec.feats), "kind": spec.kind}
        params = fit(spec, rows)
        res["formula"] = formula_text(spec, params)
        for tag, folds in (("wf", wf), ("loso", loso)):
            pr = per_row(predict_folds(spec, folds), rows)
            res[tag] = metrics(pr)
            if tag == "wf":
                res["boot_vs_M0"] = paired_bootstrap(pr, base_pr, boots)
                res["_pr"] = pr
        table.append(res)

    # the null: the same fits on shuffled labels
    null_m, null_s = null_hit(rows, folds_wf, n_draws=3)
    print(f"[null] shuffled labels score {null_m:.1%} (+-{null_s:.1%}) — "
          f"anything near this is noise\n")

    head = f"{'model':<14}{'wf n':>6}{'wf σ':>8}{'wf hit':>8}{'Δ vs M0':>22}{'LOSO hit':>10}{'LOSO σ':>8}"
    print(head)
    print("-" * len(head))
    for r in table:
        b = r["boot_vs_M0"]
        ci = f"{b['diff']:+.3f} [{b['lo']:+.3f},{b['hi']:+.3f}]" if b else "n/a"
        print(f"{r['name']:<14}{r['wf']['n']:>6}{r['wf']['sigma']:>8.3f}"
              f"{r['wf']['hit']:>8.1%}{ci:>22}{r['loso']['hit']:>10.1%}{r['loso']['sigma']:>8.3f}")

    print()
    for r in table:
        print("  " + r["formula"])

    # verdict: simplest model whose paired CI clears zero in BOTH validations.
    order = [r["name"] for r in table]
    winner = None
    for r in sorted(table, key=lambda x: (len(x["feats"]), order.index(x["name"]))):
        b = r.get("boot_vs_M0")
        if not b or r["name"] == "M0_cd_k":
            continue
        loso_ok = r["loso"]["hit"] > table[0]["loso"]["hit"] + 0.02
        if b["lo"] > 0 and loso_ok:
            winner = r
            break
    verdict = (f"WINNER {winner['name']} — beats M0 in both validations "
               f"({winner['wf']['hit']:.1%} wf, {winner['loso']['hit']:.1%} LOSO)") \
        if winner else "NO CANDIDATE CLEARS BOTH VALIDATIONS — M0 stays"
    print("\n[verdict] " + verdict)

    # seconds matter: two runs inside one minute used to share a filename and the
    # second silently overwrote the first's record. A log that can overwrite
    # itself is not a log.
    stamp = time.strftime("%Y-%m-%dT%H:%M:%S")
    payload = {"stamp": stamp, "git": git_sha(), "data": os.path.basename(csv_path),
               "data_sha": ds.sha(csv_path) if csv_path else "",
               "rows": len(rows), "null_hit": null_m, "verdict": verdict,
               "models": [{k: v for k, v in r.items() if not k.startswith("_")} for r in table]}
    os.makedirs(os.path.join(HERE, "runs"), exist_ok=True)
    path = os.path.join(HERE, "runs", f"{stamp.replace(':', '')}.json")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, indent=1, default=float)

    # ---- the automatic progress log
    lines = [f"\n## {stamp} — `{os.path.basename(csv_path)}` "
             f"rows={len(rows)} sha={payload['data_sha']} git={payload['git']}\n",
             "| model | wf σ | wf hit | Δ vs M0 [95% CI] | LOSO hit | LOSO σ |",
             "|---|---|---|---|---|---|"]
    for r in table:
        b = r["boot_vs_M0"]
        ci = f"{b['diff']:+.3f} [{b['lo']:+.3f},{b['hi']:+.3f}]" if b else "—"
        lines.append(f"| {r['name']} | {r['wf']['sigma']:.3f} | {r['wf']['hit']:.1%} | {ci} | "
                     f"{r['loso']['hit']:.1%} | {r['loso']['sigma']:.3f} |")
    lines += ["", f"**{verdict}**", f"null (shuffled labels): {null_m:.1%}", ""]
    with open(os.path.join(HERE, "PROGRESS.md"), "a", encoding="utf-8") as fh:
        fh.write("\n".join(lines))

    if accept and winner:
        with open(os.path.join(HERE, "champion.json"), "w", encoding="utf-8") as fh:
            json.dump({k: v for k, v in winner.items() if not k.startswith("_")},
                      fh, indent=1, default=float)
        print(f"[accept] champion.json <- {winner['name']}")

    write_state_doc(payload, table, null_m, verdict)
    print(f"[log] {path}")
    return table


def main(argv):
    # the Windows console defaults to cp1252 and dies on σ / — / persian labels;
    # the research log is UTF-8, so the console is too.
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--boots", type=int, default=800)
    ap.add_argument("--accept", action="store_true")
    a = ap.parse_args(argv)
    if not os.path.isabs(a.csv):
        cand = os.path.join(HERE, a.csv)
        a.csv = cand if os.path.exists(cand) else a.csv
    rows = ds.load(a.csv)
    if len(rows) < 100:
        print(f"[data] only {len(rows)} usable rows — nothing to judge")
        return 2
    run(rows, a.boots, a.accept, a.csv)
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
