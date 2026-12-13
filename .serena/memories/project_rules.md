# Project rules — Biotak Trigger TH3 (MT4)

Source of truth: `AGENTS.md` (this repo) and `docs/contract.md` (the one contract).
This memory is a digest, not a replacement. When in doubt, read those files.

## Layout and ownership

- Entries stay thin: `Biotak Trigger TH3.mq4`, `Biotak Trigger TH3 Lite.mq4` (`#define BUILD_LITE`).
- All product logic in `Biotak/*.mqh`, include-guarded, includes on top.
- Never compile a `.mqh` directly.
- Shared modules must not call UI functions Lite does not have (breaks Lite).
- Settings live in `RuntimeSettings.mqh`; seed via `RuntimeSettingsInit()` first in init.
- `FF_` addresses never renumber.
- Indicator-wide state goes in `GlobalVariables.mqh`.
- Icons come from `node tools/gen-th3-icons.js` plus an entry in `tools/icon-manifest.txt`.
- Ownership and MT4 traps: `docs/contract.md` §1–§2. Do not copy rules up into AGENTS.md.

## Build and commit

- `compile-th3.ps1` is the ONLY build. MT4: `compile-th3.ps1 -Project all`.
- Both entries build, always (Main via `-Project all`, Lite via `-SourceFile`).
- Deploy is a restart (`build-logs\.restart-pref` = on). `-NoRestart` flips it off permanently; restore to `on` after.
- Commit when the work is done — no order needed. Gates green + build at zero errors = finished.
- Commit style: `P-ID: one-line rule`, then report words, file/number proof, gate lines, build numbers.
- Never end a finished change waiting to be told to commit.
- A rule is gated only if its INVERSE fails a gate (`python tools/mutation_gate.py`, contract §6.14).

## Debug loop (always on)

- `DSTRIP_DIAG` is 1 (`Biotak/DrawStrip_Head.mqh`). Never comment it out.
- Read the LAST diag frame, always: `python tools/diag-live.py --diff`.
- A witness goes through `DrawStripDiagEmit` (flushed file), NEVER `Print`.
- Debug: name the stage before reading code (`python tools/debug-doctor.py --symptom <word>`).
- Real-pixels gate: `[PASS]` only with fresh `-Shot` PNGs; stale = `[WARN] NOT CURRENT`, never a pass.

## Touch rule (a change is a change until dependents are checked)

1. Name the dependents (`file:line`) for every write/delete/rename/retune. No named dependents = not finished.
2. Object NAME, GV key, `FF_` address, `#define` are behaviour. A rename orphans old names on chart/terminal; ships with its sweep or not at all.
3. Layout constants are read by several surfaces. Retuning one changes every reader; re-derive each total.
4. An early-return fence may be the bug: degrade to the previous look, never to nothing.
5. Never fix a symptom you have not measured. Name the number or ask for it.
6. One fix, one cause. If two writers write a symptom, the second writer is the bug.
7. Painted is not working: every painter in `DrawStrip.mqh` is `SELECTABLE=false`, so a new control needs a coordinate hit test reading the SAME seat arrays the paint writes.

## Optimize rule

- Cheaper is better (weakest machine, contract §5), only inside the section that asked.
- State the cost as a number. Do not widen the change. No neighbour refactors.
- Output byte-identical: same geometry, name, colour, pixel, object count.
- Caller set frozen: signature/return/`#define`/name changes are behaviour changes, not optimisations.
- Prove it: a still frame costs zero writes.

## Surface laws (MT4 paint order)

- MT4 paints in CREATION order. `OBJPROP_ZORDER` rules clicks alone. Only CREATE reorders paint.
- A plate is born BEFORE its content, same pass. A reborn plate purges its family at rebirth.
- Close/attach purges take plate AND content together.
- PASSing census + wrong pixels = a draw rule is wrong: probe the screen, never re-read the object list.
