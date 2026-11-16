# TH3 Step — research pipeline

Purpose: decide, from data, what the step's formula is — and keep every decision
comparable and re-testable. Nothing here is a threshold someone chose; the only
numbers that enter a formula are fitted coefficients, and every one of them is
stamped in `PROGRESS.md` with the date, the row count and the data hash.

## Layout

| file | job |
|---|---|
| `th3step/data.py` | the dataset contract: which columns exist, which may be read as a feature (label columns are excluded by construction) |
| `th3step/models.py` | the formula registry + `fit`/`predict` |
| `th3step/validate.py` | walk-forward folds, leave-one-symbol-out folds, paired bootstrap, shuffled-label null |
| `th3step/judge.py` | runs every model through both validations, ranks them, writes the run + the progress log |
| `data/leg_v2.csv` | exported dataset (`../../th3-abcd-export.py`), 44-column schema |
| `PROGRESS.md` | append-only log, written by the judge — never by hand |
| `runs/*.json` | one machine-readable record per run |

## Adding a formula

One line in `models.py`:

```python
register("A_atr_base", "1.0.0", "loglinear", ["ln_atr", "ln_base"], "does the base add anything?")
```

`loglinear` fits `ln Step = a + Σ bᵢ ln fᵢ` by ridge (lambda chosen on contiguous
inner blocks). `fixed_k` fits `Step = legCD / K0`, the product's current shape.
No other file changes, and the new model is compared the same way as every
other one — that is the whole point.

## Running

```
python -m th3step.judge data/leg_v2.csv --boots 600
python -m th3step.judge data/leg_v2.csv --accept      # crown today's winner
```

Each run does three things without being asked: appends a block to `PROGRESS.md`,
writes `runs/<stamp>.json`, and rewrites the `<!-- AUTO:START -->` block of
`docs/TH3-FORMULA-STATE-2026-11-15.md` (the numbers in the state doc are
regenerated, so they cannot go stale; the human prose around them is untouched).

## The verdict rule

Simplest model (fewest features) whose paired bootstrap CI against M0 is above
zero in **both** validations — walk-forward (train on the past only) and
leave-one-symbol-out (train on the other symbols). If none clears both, M0 stays.
Near the null (shuffled labels) means noise, whatever the leaderboard says.

## Reading a run

* `σ` — std of `ln(R / (3·Step))`. One number, in log space, so it behaves the
  same on gold and on EURUSD.
* `hit` — share of rows where `R / Step ∈ [2.5, 3.5]`, i.e. the turn landed on
  the rung the formula predicted. This is the product's own claim, scored.
* `Δ vs M0` — hit-rate difference with CI on the rows both models answered.

## What is NOT here

The MQL4 side is not generated from this yet. A fitting result does not touch
`TH3Pivots_B.mqh` until it wins both validations; when it does, the port has to
carry the coefficients from `runs/*.json` verbatim, and the golden samples in
`Samples/TH3_Dataset/` have to reproduce before the change ships.
