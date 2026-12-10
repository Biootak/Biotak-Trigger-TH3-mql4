# contract.md — the live rules (the only contract)

One page. A rule here is not advice: a surface that fails a line is a bug.
Every claim carries a number (file:line) or it is not a claim.
A note that no longer matches the code is DELETED, not kept — a stale `OPEN`
sends the next reader after a bug that no longer exists. There is no second archive:
this page IS the whole contract.

## 1. Ownership (one owner, never a second copy)

| value | owner |
|---|---|
| palette | `BioPickColor` / `BioPickAt` / `BIOPAL_N` (`ConstantsAndEnums.mqh`) |
| z ladder | `Z_*` (`ConstantsAndEnums.mqh`) — paint order IS click priority |
| ink | `BIO_CLR_*`; `PNL_CLR_*` / `DSTRIP_CLR_*` are aliases, never a second literal |
| text metrics | `PnlPt` / `PnlTextW` / `PnlLineH` / `PnlFit` (`UtilityFunctions.mqh`) |
| geometry | card `312 / 624 / 42 / 56 / 48`; plate law `48 + 42k` |
| swatch floor | `BioSwatchBorder` + `BIO_SWATCH_MIN_CONTRAST` |
| the UI claim | `UIPointerOverSurface` (where) + `UIPeekClickClaim` (whose) |
| view lock | `ChartLockIntended()` — a gesture that locks the view names itself the day it is born |

A *face* (alias, wrapper, reader) is expected. A second *owner* is the defect.
Include order is ownership: `ConstantsAndEnums` → `UtilityFunctions` → `DrawStrip`
→ `BiotakMenu` → `BiotakPanels`. Move a rule down, never copy it up.

## 2. What MT4 cannot do (and the answer we ship)

- no bitmap scaling — it crops: bake the size and 9-slice; crop, never stretch.
- no rounded corner, shadow or gradient on a native rect: bake the skin, and fill the
  object beneath with exactly the footer ink so no square peeks through a radius.
- no real translucency: bake the glass into the BMP; a solid underlayer under it.
- **`OBJPROP_TIMEFRAMES` is a LABEL-only property** — a rect/bitmap keeps showing. Hide a
  plate by EXISTENCE (delete it), never by a period mask.
- no mouse-wheel event, no double-click event, no right click without the native menu:
  ship explicit +/− or a drag, measure the click interval, use left gestures only.
- one target per pixel: only the highest ZORDER receives `CHARTEVENT_CLICK`; a face drawn
  above a control is non-selectable (skin above, button below).
- `ZORDER` cannot lift a panel over the candles: use `CHART_FOREGROUND`.
- object text truncates at **63 chars**: wrap one logical line into a family of objects.
- the object list is user-facing: chrome wears `OBJPROP_HIDDEN`; every created name is
  deleted by the same surface's destroy.
- **a restyle RE-APPLIES the object, and a re-applied object is not the selected one.**
  Writing a property that already holds that value still drops `OBJPROP_SELECTED`'s edit
  markers, so any look write on a repeating path (pump, timer, sweep) is guarded on the
  property's own answer — same values, same heal, zero writes at rest (P-BK-147).

## 3. Appearance (the dirt list, hunted proactively — not only when reported)

A swatch that reads as a hole · a caption running into its control (use `PnlFit`) ·
hierarchy collapsing at other DPI (compute the points) · a hairline crossing ink ·
an off-grid plate edge · a shadow eaten by a neighbour · an empty bar over a readout ·
a ghost surface on the wrong timeframe · a stale surface after a TF switch · a hover face
left painted · a control that draws but cannot be hit (and the reverse) · a control
clipped by the card edge · flicker on a tick · the chart jumping under the hand · the
wrong object getting the click · a surface opening on the cursor over the work · two
surfaces overlapping · a colour that "does not work" because the face ignored the value ·
one act spelled two ways · a dead `Z_*` rung · a comment that cites a function nobody calls.

## 4. Lifecycle

Reattach · TF switch · terminal restart · template re-apply: every surface survives all
four. Panel-editable settings live in `RuntimeSettings.mqh` and nowhere else;
indicator-wide state in `GlobalVariables.mqh`; what must ride an object lives in its
`DESCRIPTION`. A placed surface's home key carries its SYMBOL but never a chart id (an id
is per session — a chart-scoped key would lose the place on every restart, P-UI-131e); the
value that paints (clamped) is never the value stored; a remove SAVES like any teardown.
P-UI-165: the pre-165 chart-free home keys are read-only migration sources — no writer
writes or deletes them.
Never advertise a state that did not happen — delete the mark, do not dim it.

## 5. Performance

Realtime is the same event: a follower writes in the event that moved its owner; a
deferred frame IS the lag. At rest: zero writes, zero polling. A still frame is reads only.
Nothing whose cost scales with the chart enters the mouse stream or the tick path, and
every walk is bounded by a stated count. The target is the weakest supported machine;
when two solutions behave the same, the cheaper one ships and its cost is a number
(`CPU_WARNING_MS 50` / `CPU_CRITICAL_MS 200`, `COOP_WARN_MS 40`).

- **An update changes ONE surface; the register is what keeps the others still.**
  The change may move the behaviour of the surface that asked for it, and of nothing
  else: a shared name, mask, flag, walk or layout constant keeps every other reader's
  behaviour identical, or the change names those readers in its report (Touch rule 1)
  and the register gains their assertion. A fixed defect's shape is asserted in
  `tools/check-regressions.js` so the next edit cannot put it back — *e.g.* the trigger
  overlay, whose press paints through its own owner (`SetTriggerLevelsVisible`: state +
  key + its own mask walk + the discrete repaint, never the render's pixels), whose
  render branch is a priced mask (never a delete) and whose F show re-asserts the family
  through that same walk. Editing any of it is allowed; changing what a DIFFERENT surface
  sees is not — and the gate is a guard, not a freeze (see §9).

- **A bulk delete is OURS, so it declares itself (P-DEL-BULK).** MT4 answers a
  `CHARTEVENT_OBJECT_DELETE` per object, and every listener pays its read for each one:
  MEASURED 2026-11-01, one HTF toggle delivered **3,175** delete events over **1.831 s**
  (~0.58 ms each) and that one witness is **42,808** of the day's 134,417 journal lines.
  So a path that removes more than a name arms the suppress window on BOTH of its exits
  (P-UI-21: `g_suppressDeleteEvents` + `GetTickCount() + 250`, the level wipe's own
  idiom), and a listener does the work a hand delete needs only for a delete the window
  does not cover — its own close and its child heals stay answered for every delete, and
  the repaint comes from the caller that asked for the purge, never from the event.
  Gate: `P-DEL-BULK`, mutations `-a..-d`.

- **A create is priced before the work and after it (P-COPY).** A native copy is a BURST of
  individually-cheap events, and the whole-event ledger sees neither: it prints only past
  40 ms and once per 2 s, and its `Print` lands in the journal — a RAM cache (P-DRAW-126)
  that dies with a killed terminal. MEASURED 2026-11-01, the frame the reported copy-hang
  left behind ends on the terminal's own announcement of the copy
  (`[gest] id=7 … nm="Rectangle 37658" ours=0`) with nothing after it, and the journal held
  no trace of the 22:47→22:58 gap. So: the create branch witnesses `in` (before the work —
  a file ending on `in` names the stage never left), `out` (each stage's own ms) and `done`
  (the burst total, `objs=` included), all on the flushed channel, bounded to the first
  three creates of a burst; `P4ReportSlow` twin-writes its line there too; and the birth
  write is guarded (`DrawStyleWriteIf`), because P-BK-147 measured that a restyle
  RE-APPLIES the object — a copy that re-wears what it already wore costs writes and a
  selection for nothing.
  **A stage line goes BEFORE its work, never after (P-COPY-STAGE).** MEASURED 2026-11-02
  07:0x, the live flushed file of the reported Ctrl+drag copy-hang ends on
  `[P-COPY] in nm="Rectangle 1959" objs=831 style=11 grab=0` / `[P-COPY] st=style t=3217875`
  — `style=11` is `DK_RECT`, and `terminal.exe` was gone with that line as the last byte. So
  the event never returned from `DrawStyleApplyOnCreate`, and `st=style` names only the
  BRANCH, not the stage inside it: a stage that announces itself after finishing answers
  nothing when it is the stage that never finishes. `DrawStyleApplyOnCreate` is therefore
  walked line by line — `in`, the three early exits, `pre-color / pre-width / pre-style /
  pre-pensync / pre-pair / pre-stack / pre-fill / pre-ray / done` — each emitted BEFORE the
  statement it fronts, and `pre-pensync` / `pre-pair` / `pre-stack` sit ahead of the three
  child-manufacturing calls (`FibPenSync`, `DrawStylePairCoerce`, `PenStackSync`), because a
  sync that fans out into children is a stage a create cannot be blamed for until its own
  line is on disk. EVERY stage line carries `objs=` (`ObjectsTotal(0,-1,-1)`) and `w=` —
  the writes that had already landed, counted by `DrawStyleWriteIf` itself and reset at the
  branch's `in` — because the control case measured 2026-11-02 on the same file says the
  branch is not slow by itself: `Rectangle 1956`, objs 777, ran `in → st=style → st=seen →
  st=memo → out style=0 seen=0 memo=0 all=0 objs=777` while the very next copy,
  `Rectangle 1959` at objs=831, printed `st=style` and nothing more. Same kind, same door
  states, one answered in 0 ms and one never answered — so the fact that separates a stall
  from a restyle-storm is the write count, not the stage name alone. The flag is ONE
  declaration (`g_diagCreateTrace`, `Biotak/Toolbar_B.mqh`) armed by whoever runs the work —
  today the queue's drain — and read by the branch; an untraced create pays one bool test.
  A trace flag that is declared in one owner and armed in another, with no reader, is dead
  code that hides the stage it was meant to name — that is the state this card replaced.
  Gate: `P-COPY`, mutations `-a..-k` (the DEFER half is `-h..-k`).

- **An act of unknown bound never runs inside `OnChartEvent` (P-COPY-DEFER, 2026-11-02,
  MT4).** MEASURED on the flushed files: of nine witnessed foreign creates, eight ran the
  whole style branch with `all=0` and `objs` UNCHANGED, and the ninth — `Rectangle 1959`,
  objs=831, the user's Ctrl+drag copy — printed `st=style` and never printed another byte;
  `terminal.exe` had to be killed. The branch is therefore not "slow"; it is UNBOUNDED, and
  no MQL4 code can preempt a call once it is made. MT4 is the tree that freezes because MT4
  is the one that hands the burst to that thread: it re-announces `CHARTEVENT_OBJECT_CREATE`
  for every object the styling itself manufactures (MEASURED: one copied fibo built twelve
  children, `in objs=764` … `out objs=776`; one burst window carried 421 creates), and
  «فقط متاتریدر ۴ این مشکل رو داره» is that asymmetry, not a difference in our logic. So the
  event keeps a NAME and the pump keeps the WORK: the create branch pushes into a bounded,
  name-deduped ring (`COPY_STYLE_MAX 64`, a drop is witnessed `[P-COPY] q FULL`), returns in
  one write, and `CoopPump` drains it against `COOP_BUDGET_MS` — the pump's own slice, not a
  second clock — so between two chunks of styling the terminal always gets its paint, its
  mouse and its title bar back. THE ORDER THAT COMES WITH IT: `DrawInkMemoPrime` re-runs
  AFTER the deferred write, because P-DRAW-128's law is that the memo is primed after the
  birth styling; primed at the event instead, our own restyle would be learned as the hand's
  pick and the kind would start following MT4's factory colour. THE COST, IN PLAIN WORDS: a
  drawing the TERMINAL made wears our memory up to one beat (≈250 ms) later instead of inside
  its own create event — invisible for a copy (the duplicate already wears the original, so
  the measured pass writes zero bytes), and a one-beat factory look for a hand-drawn MT4
  object. `max[style=…]` in the burst ledger now prices the QUEUE push; the styling's own
  price is the drain's `ms=/worst=` line.
  **And ONE name that costs more than `COPY_STYLE_BREAKER_MS` (100) disarms the whole path
  for the attach** — the queue empties, `[P-COPY] q BREAKER nm=… ms=…` is flushed, and no
  further foreign create is styled. A healthy create measures `all=0`, so 100 ms for ONE
  name is not a slow machine, it is the act that does not come back; MQL4 cannot preempt a
  call once it is made, so the honest guarantee is to pay for it exactly once and refuse it
  after. Nothing in MQL4 can make a blocking terminal call interruptible — this card makes
  it non-repeatable, which is the strongest statement the platform allows.
  **The pump is the same thread, so deferring is not enough — the work waits for the mouse
  to leave (P-COPY-HOLD, 2026-11-02, MT4).** The deferred build froze again, and the frozen
  file said exactly where: `[P-COPY] sb=pre-fill objs=644 w=0` is the LAST byte it ever
  wrote, `terminal.exe` was gone, and the call after that line is `FillChildEnsure` →
  `ObjectCreate` (Toolbar_A.mqh:1269) — our interior child, built from the pump. MT4 makes a
  copied object **at the press** and keeps dragging it until the release, so every timer beat
  inside that gesture runs while the terminal still holds the object under its own pointer and
  is walking its own object list; a create there re-enters it. So the ring is drained only
  while the left button is up: `DrawStrip_Router.mqh` notes its bit on every `MOUSE_MOVE`
  (the same note that stores `s_dsLeftPrev`), `DrawStyleCopyMouseHeld()` is the only reader,
  a held queue refuses the slice once per hold with `[P-COPY] q hold left=… held=…ms`, and a
  drag re-news its own clock. **The hold expires (`COPY_STYLE_HOLD_MAX_MS` 2000) because MT4
  emits `MOUSE_MOVE` only on movement** — a release with no move after it would otherwise
  strand every copy un-styled for the attach, which is the fence-that-returns-early bug, not a
  fix. THE COST, IN PLAIN WORDS: a copy wears MT4's own look for the length of the drag — the
  look a native MT4 copy has anyway — and gets our interior, pen rows and tags on the first
  beat after the hand is off the button.
  **The button was the WRONG clock — the terminal's own create traffic is the window
  (P-COPY-QUIET, 2026-11-02, MT4).** The hold shipped and the freeze came back identical:
  `Rectangle 8117` printed `sb=in objs=644` — reachable only when the button reads UP — and
  died at `sb=pre-fill`, the same stage and the same 644 as the 08:31 death. What the two
  files share is the SHAPE of the gesture: objs goes 590 → 644 between the first and the
  second traced name, i.e. ONE group copy manufactured ~54 drawings and MT4 is still
  announcing them while our pump drains. So the ring now waits out the ANNOUNCEMENTS: every
  push stamps `s_csqPushMs`, and the drain refuses while the ring holds more than one name
  and the last stamp is younger than `COPY_STYLE_QUIET_MS` (400), once per wait with
  `[P-COPY] q quiet left=… since=…ms`. A single lonely copy is never waited on (the `> 1`
  half), so a burst tail can never strand behind an empty stamp — the hold's stuck-safe rule
  repeated here. THE HONEST STATE: neither gate is proven to be the cause; both are windows
  MT4 demonstrably occupies. And because both deaths sit inside ONE block whose two writes
  were a single un-witnessed step, that block is now split: `sb=f-fillclr` and `sb=f-fill`
  precede their own `DrawSlotWrite`, and both carry `ch=` (the interior child's own
  `ObjectFind`) — so the next truncated file says whether the call that never returned was an
  `ObjectCreate` (ch<0: the child did not exist yet) or a property write on a name the chart
  already carries (ch>=0). Until that line is read, no further "fix" is shipped for this
  stage — a second guess on the same symptom is what the user is paying for.
  Gate: `P-COPY`, mutations `-h` (put the call back inline in the event) `-i` (un-bound the
  drain) `-j` (drop the memo re-prime) `-k` (trip the breaker without disarming) `-l` (drain
  regardless of the held button) `-m` (a hold with no expiry) `-n` (a hold nobody writes)
  `-o` (work the burst mid-announcement) `-p` (never stamp the burst) `-q` (un-witness the
  interior write).

- **A wait in the interface thread IS the hang (P-HANG-01, 2026-11-02, both trees).** MQL
  rules on it outright: «The Sleep() function can't be called for custom indicators, since
  indicators are executed in the interface thread and should not slow it down» — and the
  interface thread is the chart: its paint, its mouse, its `OnChartEvent` queue. The audit
  found four retry loops that slept 100 ms between attempts, all of them tick-reachable:
  `OnCalculate` → `UpdateBasePrice` (EventHandlers_Calc.mqh:622) → `AddBasePriceHistoryEntry`
  → `AppendBasePriceHistoryEntry` = **200 ms per new 30-minute block**, and
  `OnInit` / the 3 s `!g_systemInitialized` retry (EventHandlers_Calc.mqh:607) →
  `InitializeBasePriceSystem` → Load 2×100 + Save 4×2×100 + Cleanup 2×100 **per old file**
  = **1.0 s and up, re-armed every 3 s** while the flag stayed false. So an indicator asks
  ONCE: a refused open records the ask (`BasePriceHistoryAskFlush`) and returns, and the
  250 ms pump drains it (`CoopPump`, EventHandlers_Tail.mqh) as ONE whole-day rewrite from
  the live RAM state — the pair every caller already uses (BasePrice_B.mqh:539/552) — under
  `HIST_FLUSH_MAX_TRIES` (40 beats ≈ 10 s), after which the ask is dropped and the
  `[P-HANG] hist DROPPED` line says so on the flushed channel. The RAM state is the source
  of truth, so a late write is never a lost one. No shipping path may wait: the former
  `BasePrice_A.mqh` global-variable lock retry was removed because its state array is
  program-local, so a terminal-global mutex neither protected it nor prevented two
  instances from contending. MT5 carries the same no-lock rule in `BasePriceManager.mqh`.
  The deferred history write is shared through `Biotak/BasePriceHistoryManager.mqh` + `CoopPump`.
  Gate: `P-HANG`, mutations `-a..-d`.

- **A cut whose head is empty is not "everything" (P-HANG-02, 2026-11-06, MT4).** MEASURED,
  this terminal (MT4 build 1492): `StringSubstr(s, 0, 0)` answers the WHOLE string. The tag
  LEADS every description (`DrawDescTag` returns `want + " " + out`), so the SECOND colour
  pick is exactly the `at == 0` case: the heal asked `StringSubstr(out, 0, 0)`, got its own
  input back and re-read it for ever — `S11x i=1 enter=s0d-tag` and then nothing,
  `probe=loop iters=40 out_len=10 [[CL887700]]`, CPU pinned at one core, RAM flat at 412 MB
  for 90 s. One owner for the cut (`DrawTagCut`, `Biotak/Toolbar_TagText.mqh`) fences both
  ends; both heal loops (`DrawDescTag`, `DrawTagExtract`) refuse a cut that did not shrink,
  and FibPen's two droppers ask the same cut. The witness is a COUNT on the real owner:
  `S11x done=write dlen=10 ctags=1` three picks in a row.
  Gate: `P-HANG-02`, mutations `-a..-c`.

## 6. Gate (definition of done)

1. `compile-th3.ps1 -Project all` → `Result: 0 errors` (Full), then the same for
   `Biotak Trigger TH3 Lite.mq4` and every harness (`-SourceFile`, one run each).
2. `node tools/submenu_geometry_check.js` passes.
3. No new literal for a colour, pixel, z-order or font; no second table.
4. Every swatch through `BioSwatchBorder`; every caption measured with `PnlFit`.
5. Every new raster has a `#resource` line AND a `tools/icon-manifest.txt` entry, and
   every file on disk has a manifest entry.
6. A change to generated assets hashes the set before and after: untouched files
   byte-identical.
7. The report names the file, the number and the measurement.
8. `node tools/object_lifecycle_check.js` passes — a name a surface PAINTS must be a
   name it can DELETE: every object name in `Biotak/**/*.mqh` needs an
   `ObjectDelete`/`ObjectFind` site, an entry in its own prune list, or a
   family-specific prefix. A name a panel forgets to take down compiles clean and
   paints nothing wrong — it simply stays there, over the next tab's plate, and that
   is the class the gate names by file and line (P-DRAW-84/92).
9. `node tools/check-level-continuity.js` passes — a switch is a handoff, and that
   gate is what keeps it one (§8, P-VIEW-06).
10. `node tools/check-regressions.js` passes — the register of already-fixed defects
   (§9) is a gate, not a memory: a name that was wrong, a second writer, a dropped
   frame and a row→flag map are each asserted against the sources, so the next edit
   that breaks one fails HERE, at the name, before the terminal sees it.
11. `node tools/check-shot-freshness.js` says CURRENT — the real pixels. A mirror
   (`tools/sim-*.py`, `tools/before-after.html`'s middle column) rebuilds the panel
   from the same literals and is right about the arithmetic and blind about what the
   blit does; only the PNGs `tests/Biotak_StripShot_Test.mq4` writes by the REAL paint
   path are evidence of what a user sees. Exit 0 = every state the harness asks for
   has a PNG at least as new as the newest source it shows (`fresh`); 2 = NOT CURRENT
   (`stale` = a previous build's pixels, or `missing`), which the build prints as
   `[WARN]` and never caches — a green `[PASS]` there is how a mirror gets read as
   reality; `--strict`, run automatically after `-Shot -RestartTerminal`, exits 1, so
   a capture that left a stale or partial set FAILS the build (P-DRAW-119).
   MEASURED 2026-10-18: MT4 reads that ini as a BARE argument (`terminal.exe <ini>`);
   a colon-suffixed `/config` switch is MT5 spelling and is silently ignored — profile
   opens, no extra chart, no script, 120 s of silence. Gated, with a mutation (P-DRAW-119).
12. No owner without a caller, and no painted layer without a re-assertion
   (P-DRAW-120). P-DRAW-85's `DrawStripSweepStale()` was written for «no orphan
   survives a reattach» and documented its ONE call as "from the entry's OnInit beside
   the teardown's own `DrawStripClose()`" — and the tree held the definition and no
   call: `DrawStrip_Paint.mqh` reached its `DrawStripOrphanSweep()` only BELOW the
   `!s_dsOpen` gate, so the reattach that needs it (a reload with nothing open, every
   static reset while `PnlDrawS_*` stays) painted nothing and swept nothing. A rule
   whose only call never existed is prose; `tools/check-regressions.js` §37 asserts the
   entry's call, the sweep's position above the gate, the layer every painted face and
   caption re-asserts each paint (P-DRAW-48's law, which only the buttons had) and the
   census fields (`back=/fnt=/tf=/bmp=`) that name why an object reading correct in the
   census does not paint.
   P-DRAW-122 (2026-10-01) turns that into a LAW instead of a list of sites. The heal
   had gone to the painters a shot convicted, and five more wrote `OBJPROP_ZORDER`/
   `OBJPROP_BACK` inside their birth block and never again: the panel's rect, the gear's
   edit field, the board's hex field, the skin's underlayer and the strip's flat plate —
   plus a sixth OUTSIDE the strip, the TH3 renderer's ABCD point, which is MOVED on every
   pass and had its rung written once. Equal z is settled by creation order, so such an
   object reads correct in the census and paints UNDER the plate: the same «متن‌ها ناقص
   است» report, as a paint ORDER rather than a missing object. The set is now DERIVED by
   `tools/object_lifecycle_check.js` from every painter in `Biotak/**` — one regex pass in
   the walk it already makes, so the next painter is covered the day it is written — and
   it fails on a birth-only layer write (`layers: 12 re-assert …, 0 write the layer only
   at birth`). §39 of `tools/check-regressions.js` keeps both halves alive: the five healed
   sites and the rule in the gate.
13. **One symptom, one narrowing run (P-DRAW-121).** A hunt that starts before the
   faulty STAGE is named is a hunt that ends on a screenshot: on 2026-10-01 a band's
   `.cnt` pill read `4` for a two-setting group, the screenshot proved it, and the
   number was measured by NO gate — `tools/sim-gear-panel.py` rendered the pill and
   `check-gear-panel.py` never asserted the digit, so the defect could only be SEEN.
   `python tools/debug-doctor.py` is the loop's own instrument: it reads one symptom
   (`--symptom count|missing|stroke`, or a tab name), runs ONE probe per stage of the
   panel's pipeline — S1 the literals (with their `PNL_*`/expression aliases RESOLVED,
   because an int-only reader compares 5 of 13 and calls the other eight checked),
   S2 the accordion's layout, S3 the count RULE evaluated over the mirror's own rows,
   S4 the paint's ops per block, S5 every painter's birth-only layer write, S6 the
   terminal's own PNGs — and DELETES every stage that agrees, so the first diverging
   stage is the core gap and it is named as `file:line`. Two rules ride it: **a stage
   that cannot see the symptom is a FINDING, not a pass** (S6 is `BLIND` whenever no
   PNG exists — a mirror is never evidence, §6.11), and **a rule no artefact asserts
   is reported as such** (the doctor prints the gate coverage of the rule by name).
   A fix is not finished until the stage that DIVERGED for its symptom has a probe
   that would fail on the old tree — the probe is the proof, and the screenshot is
   only the report.
   P-DRAW-121 is the worked example. The fix is ONE filter — the pill's row loop skips
   `DSTRIP_GRK_GROUP` (`DrawStripGearSectionCount`, `Biotak/DrawStrip_GearB.mqh`) — and
   it ships with three owners, because a rule with one owner is a rule one edit can
   drop: `tools/sim-gear-panel.py` owns the count and parses the rule's flag out of
   that function's own body (`count_rule_excludes_nav` / `band_counts`),
   `tools/check-gear-panel.py` asserts the flag AND that the as-written number equals
   the members-only one (remove the filter and the two split: `LAYER reads 4 but owns
   2`), and `tools/check-regressions.js` §38 keeps the other two from being quietly
   deleted. MEASURED on the reverted tree before restoring it: `[FAIL] gear panel gate:
   6 problem(s)`, each one naming the band, the number and the nav rows that leaked.

14. **A rule is gated only if its INVERSE fails a gate.** A green check proves nothing
   on its own: on 2026-10-01 the band's `.cnt` read 4 for a two-member group while every
   gate was green, because none of them measured the number — the check existed, the
   assertion did not. The inverse of that asymmetry is mutation testing, and
   `python tools/mutation_gate.py` is the project's own: it puts a fixed defect BACK by
   literal string (one rule per mutation, the defect's exact spelling), runs the gate
   that owns the rule, and requires that gate to fail WITH ITS OWN MESSAGE naming the
   rule — `KILLED`. A gate that passes with the defect back is `SURVIVED` (the rule is
   not gated), an anchor that no longer matches is `STALE` (the check stopped running),
   and either one fails the run; the evidence printed is the gate's own failing line.
   Safety is part of the contract here because the tool MUTATES the tree: every file is
   restored in a `finally` and every touched file's sha256 is verified against its
   pre-run hash before the tool reports anything (`(tree restored, N file(s)
   byte-identical)`), it never uses git, and it is a HAND command, never inside the
   build. Its coverage line is the honest number to quote in a report: `register
   entries: 33, covered by a mutation: 4` — an entry without a kill witness is a rule
   nobody has proven is enforced, and the list is printed by name.

15. **A diagnostic may never move a pixel the product would not (P-DRAW-125).**
   The 2026-10-01 hunt for «متن‌ها ناقص است» ended where it should: in the terminal's
   OWN Experts journal, read as a fact instead of a screenshot. The instrument built
   for it (`[dsdiag] EXPECT` at every writer + `[drawstrip] TABCENSUS` after the paint,
   diffed by `python tools/diag-diff.py`) immediately found a frame in which twenty
   declared objects — `GHTB..GHXI` and `GF0..GF2T`, the panel's head and foot — stood
   with NOTHING between them, while the census after it held no grid, no section and no
   row of the panel: `DrawStripGearDiagDump()` was called from the GEAR button's tap,
   and that path runs on the CLOSE too. With `s_dsGear == 0` the unguarded
   `DrawStripGearPaint()` ran against `s_dsGRN = s_dsGGN = s_dsGearSecN = 0`: it deleted
   the whole body and — because the head and the foot paint unconditionally — left the
   head and the foot of a SHUT panel standing on the chart at the stale origin. The
   diagnostic itself was the last reporter of incomplete text.
   Two rules follow, and both are gated. (a) The dump repaints ONLY an open, laid-out
   panel (`if(s_dsGear != 0 && s_dsGearH > 0)`); a shut dump is the census alone.
   (b) Every writer asks the object's own TYPE, not its name: `ObjectFind(0, nm) >= 0`
   alone reuses whatever type an older build left there, which is exactly
   `DrawStripSweepStale`'s recorded hazard — "an object that exists, answers
   ObjectFind, and paints NOTHING". `DrawStripForeign(nm, type)` (`DrawStrip_Base.mqh`)
   is that reader; a foreign name is deleted and the writer's OWN `ObjectCreate` — kept
   in the writer, so `tools/object_lifecycle_check.js` still reads birth and layer from
   one block — rebuilds it. §41 of `tools/check-regressions.js` asserts both, and
   `python tools/mutation_gate.py P-DRAW-125` proves the assertion bites: 2/2 KILLED.
   The same read also corrected the diff tool: the census's `tf=` column is NOT a
   verdict (this panel never writes `OBJPROP_TIMEFRAMES`, so every object reads `tf=0`),
   a face's `txt` is its RESOURCE and is compared by basename against the terminal's
   resolved `bmp=`, and a label's measured ink top carries a 1px tolerance. The census
   printed `ink` for `OBJ_LABEL` only, which left BUTTON captions unverifiable — the
   swatch row's `1px`..`5px` / `Solid`..`D-Dot` are button text, so a lost caption and
   a healthy face both read `ink=-` (P-LOG-5, fixed: `DrawStripCensusInk` in
   `DrawStrip_Base.mqh` answers a button the way it answers a label, and `TEXT` now
   covers both roles). `--sample` self-tests all six verdicts.

16. **The terminal's own journal is a CACHE, not a channel (P-DRAW-126).**
   MEASURED 2026-10-01 20:15:20: the running terminal (`AMarkets - MetaTrader 4`, data
   folder `A1660DA4...`, one process up since 15:10:36) showed a full `20:03:44` frame
   in its Experts window, while `MQL4\Logs\20261001.log` still ended at `20:01:38.319`
   and had not grown in fourteen minutes — a probe for `20:03:44` counted ZERO. MT4
   buffers its journal in RAM and flushes on its own schedule, so **a reader that opens
   only that file is always behind the tab it is meant to witness.**
   Three rules follow.
   (a) The diag channel owns its bytes. `[dsdiag] EXPECT` and `[drawstrip] TABCENSUS`
   go through `DrawStripDiagEmit` (`DrawStrip_Base.mqh`), which mirrors every line into
   `<data folder>\MQL4\Files\biotak_diag_<SYMBOL>.txt` and calls `FileFlush` after it.
   A flushed file is current the moment the line exists; the Experts log is a fallback,
   never the oracle. `python tools/diag-live.py` reads the flushed file first.
   **And the handle must SHARE (P-LOG-3).** MEASURED 2026-10-01 21:52:50: the file was
   written and flushed (`62,965` bytes) while every reader failed on it — Python `open()`
   raised `PermissionError 13`, `cp`/`head` said "Device or resource busy", `Get-Content`
   said "being used by another process". A `FileOpen` grants no share by default, so the
   flushed bytes were current and unreachable at once: the channel could not be read by
   the very tool built to read it. `FILE_SHARE_READ` is the flag that lets another
   process open the handle the terminal holds (the stock `MQL4\Scripts\PeriodConverter.mq4`
   uses it); `FileFlush` still makes it current. §P-LOG-3 of `tools/check-regressions.js`
   asserts both halves of `DrawStripDiagEmit`.
   (b) The diag writer lives in `DrawStrip_Base.mqh`, not `DrawStrip_GearB.mqh`: the
   latter ran at 1497 of the old 1500-line ceiling (`P-SIZE-1700`).
   (c) The build's runtime snapshot no longer picks its terminal by the mtime of an
   `MQL4` FOLDER — a folder stamp moves when a file is added beside it, not when a log
   is appended, and it returned `0727F3F8...`, whose newest log was `20260920.log`,
   eleven days stale. `Get-LiveTerminalDirs` (`compile-th3.ps1`) scans every terminal
   and takes the one whose newest `.log` — Experts or Journal — is newest;
   `Append-RuntimeLogs` and `Watch-RuntimeLogs` both consult it FIRST.

17. **A diag frame belongs to ONE attach, so the old frames are deleted (P-LOG-2).**
   The flushed frame is truncated only when a NEW attach emits its FIRST line, so
   between a restart and the first panel open the PREVIOUS session's
   `biotak_diag_<SYMBOL>.txt` is still on disk and, by mtime, still outranks every
   other source a reader looks at — a stale frame that reads exactly like a live one.
   Both halves therefore say the same thing: newest wins, the rest go.
   (a) The BUILD deletes every `biotak_diag_*.txt` while `terminal.exe` is STOPPED.
   `Clear-StaleDiagFiles` (`compile-th3.ps1`) runs inside `Restart-TradingTerminal`
   after `Stop-TerminalProcesses`, and inside `Invoke-StripShot` the same way, so no
   handle can hold the file open and the only frame that can appear afterwards is
   THIS session's. Deleting while a terminal holds the handle would fail silently on
   Windows, so the ORDER is the point.
   (b) The READER ranks every source by mtime (`tools/diag-live.py`), reads the top
   one, calls a frame `STALE` when it is older than `--stale-after` (default 900s) or
   when a newer journal proves no panel has opened since the restart, and with
   `--prune` deletes every frame except the one it reads (or all of them when the
   newest source is a journal, i.e. no frame is current). A file a terminal still
   holds open is reported as `locked`, never silently skipped.
   §42 of `tools/check-regressions.js` asserts both halves.

18. **A diag FILE carries many FRAMES — and it belongs to one CHART, not one symbol
   (P-LOG-3).** Two facts MEASURED 2026-10-01 21:52..21:58 on `biotak_diag_EURUSD.txt`
   with the panel open on EURUSD,M1 AND EURUSD,H1:
   (a) **A flush is not a read.** The frame WAS written and flushed (62,965 bytes,
   mtime 21:52:50) and every reader failed on it anyway: `open(path,'rb')` →
   `PermissionError 13`, `cp`/`head` → "Device or resource busy", `Get-Content` →
   "being used by another process". A plain `FileOpen` in the terminal grants no
   share, so the bytes were current and unreachable at once. `FILE_SHARE_READ` is the
   flag that lets another process open the handle the terminal holds (the constant
   MT4's own `MQL4\Scripts\PeriodConverter.mq4` uses); `DrawStripDiagEmit`
   (`DrawStrip_Base.mqh`) opens with it.
   (b) **The name is per CHART.** `Symbol()` names both charts the same, so each
   instance opened its OWN handle to ONE path and wrote it from its own position: the
   file stopped growing (62,965 bytes at 21:52:50 and again at 21:58:51) while two
   charts emitted whole frames, and the two frames the bytes actually held were both
   the M1 chart's (221 and 230 lines, matching the journal's `EURUSD,M1` at
   21:52:49/21:52:50) — the H1 frames the screen was showing were nowhere in it. The
   name carries `ChartID()` now: `biotak_diag_<SYMBOL>_<CHARTID>.txt`.
   (c) **The unit a reader may diff is a FRAME, never the file.** The writer appends a
   whole frame per panel open and never truncates, so a file holding two opens carries
   two declarations and two censuses. Diffing them as one document pairs the first
   open's intent with the last open's reality: MEASURED — the mixed read reported
   `DIVERGED: 53 of 187 (SEAT 38, TEXT 15)`, and the LAST frame alone reported
   `declared 91 / held 139, PASS, 0 divergences`. Same bytes, one boundary.
   `split_frames()` + the default "last frame" now live in BOTH readers
   (`tools/diag-live.py`, `tools/diag-diff.py`), and `--frames` / `--frame N` make the
   choice explicit. §42 of `tools/check-regressions.js` asserts (a) and (b), and its
   P-LOG-4 block asserts (c) — the writer half and the   reader half are gated
   separately so neither can be dropped for the other.

19. **A panel open flushes its own frame (P-DRAW-127).** MEASURED on the 22:10/22:13
   frames of `biotak_diag_EURUSD_134342075006101685.txt`: the WIDE (624px) accordion
   open declared all 91 objects correct, at their declared seats, with no intruder in
   the panel's rect and no object outranking them that covered them — and the SCREEN
   showed that same panel's left column empty. **The object LIST was right and the
   PIXELS were one frame behind.** The asymmetry is in the code: `DrawStripPaint`
   flushes with `if(dirty) ChartRedraw()`, and `DrawStripGearDiagDump` — which repaints
   the body LAST, after that line (P-DRAW-125a) — **discards its return value**. So an
   open whose geometry moved without any write reporting `dirty` kept the previous
   frame, and a second click "fixed" it because that one did write. `DrawStripActTap`'s
   GEAR branch (the ONE path that opens the panel) now ends with an unconditional
   `ChartRedraw()`: a user action gets one flush, a paint pass never does. §44 of
   `tools/check-regressions.js` asserts the flush comes AFTER the dump.

20. **Debug mode stays ON until development ends, and the unit is the LAST frame.**
   Two standing rules, not session choices. (a) `DSTRIP_DIAG` is **1**
   (`Biotak/DrawStrip_Head.mqh`): every open declares what it painted and the census
   answers beside it. Commented out = silent, and a silent build cannot be diagnosed.
   (b) The diag file carries one WHOLE frame per open and never truncates, so a reader
   compares the **last FRAME**, never the file — `tools/diag-live.py --diff` is the one
   command (newest file, last frame, its own verdict). §44's P-LOG-4 block asserts the
   frame half; the plate's own admission to the census is P-LOG-6 (the walk now tests
   the object's OWN box: a bitmap label's box came from `DrawStripResW/H` of its
   resource, which reads 0 for a name that table does not carry, so the plate's box
   collapsed to a point at `gx-14, gy-14` — 14px outside the panel rect — and every
   tile was skipped. The largest object the panel owns was the one object the census
   could never print).

21. **The census walks the WHOLE chart inside the panel rect, not a prefix (P-LOG-7).**
   MEASURED on the wide gear frame the report's screenshot belongs to: 40 declared
   left-column objects hold correct `xywh/z/back` AND `win=0 corner=0` while the screen
   shows a bare plate under them — the model is right and the pixels disagree, so the
   only question left is "who is on top", and every net the census had worn could not
   answer it. P-DRAW-124 widened `PnlDrawS_G*` to `PnlDrawS_`, which still threw away
   every object that is NOT this family — and a cover that hides this panel's ink is,
   by definition, not this panel's. The name filter is GONE; the type gate is gone too
   (a foreign rectangle/track object is walked through `DrawStripCensusSize`, which
   answers 0 for what it does not know and still logs the line); the walk is bounded by
   the panel rect as before. Two columns join every line: `win=` (the subwindow the
   name really lives in — `ObjectsTotal(0,-1)` already enumerated them) and `corner=`
   (an `x_distance` measured from the right edge draws at `chart_width-x-w`, a
   different pixel with every other column correct), plus a one-line
   `[drawstrip] CENSUS rect=... chart=WxH` so a reader can do that arithmetic.
   `tools/diag-diff.py` grows the **CORNER** verdict (non-zero corner = the defect
   itself) and its SEAT rule for faces is two-way: a raster may be SMALLER than its
   cell (the paint insets the art) or LARGER (`pnl_sw_off.bmp` is 52x34 around a 40x22
   seat — the pill lives inside the sprite's own padding), so *contained OR centred*
   proves the seat; containment alone called all four switches defects on the 22:51
   frame. §44's P-LOG-7 block asserts the writer half and the reader half separately.

22. **The census is a snapshot; the AFTER-frame is the delta (P-LOG-8).** MEASURED on
   the wide gear frame the 23:09 report's screenshot belongs to: `91/91 PASS` (seat,
   layer, text, `back`, `win`, `corner`), the whole-chart walk named **no cover** inside
   the panel rect — the one foreign object it found was
   `BiotakMenuV2_<chart>_CircTipArt` at `1580,10` on rung **1302**, UNDER the plate and
   on the far side of the panel — and the screen STILL showed the left column bare
   after a click. When the model is right, the net is wide and the pixels still
   disagree, the only question left is **whether the state the census saw is still the
   state on the chart when the user screenshots it** — and no snapshot can answer that
   about itself. So `DrawStripGearDiagDump` stores what the census saw (name, x, y, w,
   h, z, back, and the panel rect), and the NEXT `DrawStripPaint` pass re-walks that
   same name list and prints only the delta through the flushed channel:
   `AFTER GONE obj=` (a later purge ate it), `AFTER MOVED obj= was=… now=…` (a later
   writer moved or re-rung it), `AFTER NEW obj=` (a later cover arrived inside the
   panel rect) and `AFTER done snap=… gone=… moved=… new=… chartObjs=…`. `gone=0
   moved=0 new=0` is the positive witness that the object list is STILL the screen's
   state — which is the moment the hunt stops reading the object list and starts
   reading MT4's own draw rules (and the census now carries `font=`/`anch=`/`xof=`/
   `yof=`/`bord=` beside `win=`/`corner=`, the properties a draw needs that no earlier
   column read). §44's P-LOG-8 block asserts the writer half and the hook half.

23. **Paint order is creation order; `OBJPROP_ZORDER` rules clicks alone (P-LOG-10).**
   P-LOG-9's probe build settled the bare-left-column case the census never could: the
   user's screenshot showed P1 (the content rung) and P2 (rung 1600) at the LEFT seat
   and P3 at the right — every seat paints — while the left column stayed bare, and the
   touch test's same-pixel write raised nothing. Two user facts had already fenced the
   field: clicks on the bare seats still fired, and the wide × existed in the census at
   its moved seat (`1490,183`) yet never showed after the narrow→wide write. So the
   raise MT4 honours is CREATE: the wide plate's tiles were born after the narrow-phase
   content, and every object born before them painted under the card while every click
   still landed (P-DRAW-83's own wording, now a general law). The law lives where the
   plate is born (`DrawStripGearPlate`): when the plate is about to (re)appear while
   family content predates it — entering the composed branch, a body whose `pairN`
   changed, or returning to the bake after a wide phase — `DrawStripGearObjectsPurge()`
   runs once, the tiles land first, and the `DrawStripGearPaint()` that follows
   recreates every control above them. MEASURED 00:07 frame + the user's screenshot:
   both columns draw, the head and × are back, `AFTER done gone=0 moved=0 new=0`.

24. **A press names, a release toggles, a drawing in motion never toggles
    (P-UI-130).** Two user reports, one mechanism — and the 500 ms hold they
    replaced (click-toggle 2026-10-07: «هولد بردار، کلیک که کرد و سلکت شد نوار
    فعال بشه», «سلکت و دیسلکت با یک کلیک، نه دابل‌کلیک»).
    *«هولد بعضی وقتها درست کار نمیکنه و باز نمیشه»* — MEASURED (EURUSD,M1
    00:12:57.036→00:13:01.481, one box): one latch (`hold latch at 697,226
    hit="Rectangle 49028"`) armed the press cycle, the box walked out from under the
    finger 513 ms later (the hand was DRAGGING it, `hold dropped: hit changed …
    now=""`), the drag's release never arrived on the click channel — and the cycle
    went on refusing FIVE real presses in a row (`press refused: cycle live obj=…` at
    :57.931, :58.451, :58.939, 00:13:00.370, 00:13:01.481), with the next latch only at
    00:14:41. The cycle's life was `DSTRIP_OPEN_PRESS_MAX_MS` — the OPENER WINDOW's own
    ten seconds — while its one job needs milliseconds: the flaps it was measured
    against are 179/252/488 ms apart. So the cycle lives on its own constant
    (`DSTRIP_PRESS_CYCLE_MS`, 2 s), every release ends its press (no pending fire
    exists to protect), and a single click on a drawing toggles the strip —
    decided by strip state, never by selection state (MT4 mutates selection
    around the click event). The opener window spends the release's twin;
    `DSTRIP_HOLD_MS`, the step, the poll and the fire are gone and must not
    come back with them.
    *«موقعی که باکس جابجا میکنم یا ری‌ساز میکنم نوار استریپ بالا میاد و مزاحم میشه»* —
    the press that STARTS a drag is a press on the drawing, and a drag-release
    must never toggle: the travel veto (`DSTRIP_CLICK_SLOP`) and the terminal's own
    voice decide — `CHARTEVENT_OBJECT_DRAG` is fired for the user's gesture only
    (P-BK-19a, TH3Tool_C's band lock: «MT4 fires CHARTEVENT_OBJECT_DRAG continuously
    while the user resizes»). `DrawStripDragWitness` stamps a heartbeat and clears
    the press naming; `DrawStripDragLive()` vetoes the toggle for the 400 ms its own
    events renew. Gate: P-UI-130 (constant, veto in latch + toggle, wiring,
    and the absence of the timer).
25. **The raster the CHART paints is not the raster the COMPILER embedded (P-UI-131).**
   *«این دوتا ایکون چرا اینطوریه» / «کوچیکه نسبت به بقیه»* — the strip's own row, two
   glyphs a third smaller than their neighbours. MEASURED on both hosting terminals:
   22 of 280 canvases disagreed with the source tree — `gl_pin/gl_layers/gl_textsize`
   served **15x15** where the source holds **26x26** (the two glyphs in the report),
   and `bk_w*/bk_style*/bk_ray*` served **16x16** where the source holds **24x24**, so
   P-DRAW-106's retirement of the 16 and P-UI-132's re-bake of the three `gl_*`
   families were correct in the repo and INVISIBLE on the chart.
   The cause is a channel split, and P-DRAFT-01 had measured only half of it:
   `#resource "\Files\Icons\x.bmp"` is resolved by MetaEditor against the COMPILING
   UNIT's own tree (P-BUILD-03), which is exactly why retiring `Sync-IconsToTerminal`
   measured INERT — but every painter writes `OBJPROP_BMPFILE = "::Files\Icons\x.bmp"`,
   and `::Files\` is the TERMINAL's `MQL4\Files`, read at PAINT time, per chart. The
   build embedded the repo's art; the chart drew the terminal's; and the only gate that
   could have named it (`check-resources.js`, P-DRAW-106) walks the SOURCE tree — the
   same tree as the compiler. So: the delivery is BACK, bounded by the generator's own
   `tools/icon-manifest.txt` (P-DRAFT-01 was right that a directory copy is write
   amplification), `tools/check-icon-deploy.js` compares the two trees on canvas AND
   bytes for every manifest name in every hosting terminal, and it runs in the build.
   **A measurement taken on one channel is not a measurement of the other** — the same
   shape as clause 22's census/after-frame. The same case then cleared the SECOND
   report, *«این آیکون رنگ fill باکس رو خاموش و روشن میکنه»*, with the flushed witness:
   `[drawstrip] SLOT slot=9 name=Behind candles obj="Rectangle 16147" -> 1 read=1
   fill=1 child=1` / `-> 0 read=0 fill=1 child=1` — the seat writes exactly the right
   slot, and `fill=1` never moves. So the write was never the defect; the SEAT was:
   BACK wore `gl_layers_m` (grey chevrons, 26 px) when off and `bk_back_on` (amber
   rects, 24 px) when on — the one control in the row whose two states were two
   different glyphs on two canvases, while every other toggle wears ONE shape in two
   inks (P-DRAW-47's amber twins). A press that moved a filled box behind the candles —
   interior and all — read as a colour switch on a different button. It is now
   `bk_back_off`/`bk_back_on`, same drawing, same 24 canvas, baked by the generator and
   drawn by the mock. Gate: P-UI-131 (delivery called, bounded by the manifest, the
   comparison wired in, both taps flushed, the BACK seat's two inks one shape).
26. **The edge a mode took is the edge it gives back (P-UI-132).** *«وقتی اکستند کلیک
   میکنم 50 درصد باکس خاموش و روشن نمیشه چرا تداخل داره و اینکه اکستند خاموش میکنم بر
   نمیگرده به حالت اول»* — one sentence, ONE missing restore. `DrawSlotWrite`'s EXTEND
   arm writes `[BXE2]` and nothing else, while the tap's own first step (P-DRAW-64c)
   moves the box's LATER anchor onto the forming bar: arming the mode changes the drawing
   permanently, disarming it only stops the travel. The 50 % is a LEVEL at the mid PRICE,
   so it never fought the edge over a price — it RIDES the edge to the far end of the
   chart, and two cells that move together read as one cell interfering with the other.
   So: the edge the hand drew is remembered BEFORE the first step moves it (two numbers
   and the side that was later), and the disarm puts it back with `ObjectMove` — MQL4 has
   no indexed `OBJPROP_PRICE` setter (error 230) — then re-syncs the mid line and the
   interior in the same frame. The memo is file scope, a ring of eight names, spent by
   the disarm, by the «…» cycle's way back to OFF, and by deletion; **nothing runs on the
   paint or the pump path, so a still chart pays zero.** It is deliberately NOT a
   descriptor tag: `BoxMarkWrite` re-emits the whole marks block and would drop it, and
   P-DRAW-64a's third cut already removed a remembered payload once. Gate: P-UI-132
   (the four helpers, the ORDER, the mid+interior re-sync, the delete spends it).
   **Addendum — the rule has THREE doors and the first pass opened one.** EXTEND is
   reachable three ways: the quick cell (`DrawStripTap`), the gear panel's switch
   (`DrawStripGearRowTap`, kind 1), and the picker's «…» cycle (`BoxExtCycle`). The
   first pass wrote the memo in the quick cell only. MEASURED by walking the call graph:
   the gear row armed the mode and took the first travel step with nothing to restore
   from, and the cycle ARMED without a memo while its way back to OFF already restored —
   so on two of three doors a box could still be stretched for good. The rule is
   therefore stated over the ACTION, not over one call site: **whichever door moves the
   edge remembers it first, and whichever door disarms gives it back.** `BoxExtCycle`'s
   remember is guarded on the **OFF→ON transition** — `if(prev == BOXEXT_OFF && ext !=
   BOXEXT_OFF)` — because a box already armed and walking its modes must keep the edge
   the hand drew; re-memoing per tap would hand back the position the mode had already
   travelled to. Both doors now flush their own frame (P-UI-131's law). Gate: P-UI-132
   (all three doors named, plus the transition guard).
27. **A marks block is cut at its FIRST tag, never at a space (P-UI-133).** The live
   witness said it in one line, twelve taps in a row:
   `[drawstrip] SLOT slot=11 name=50 % line obj="Rectangle 17077" -> 0 read=1` — the tap
   asks for 0, the object answers 1, and it never changes («۵۰ درصد باکس خاموش و روشن
   نمیشه چرا تداخل داره»). `BoxMarkWrite` cut the block with `StringFind(d, " [BX")`, and
   that space only exists BETWEEN marks: on a box wearing both (`[BX50] [BXE3:8]` — the
   state any single use of EXTEND leaves behind) the first match is the space in front of
   the SECOND tag, so `pre` came back holding `[BX50]`, the mid was re-emitted from the
   prefix whatever the flag said, and `if(want == d) return;` made the write a no-op. One
   use of EXTEND killed the 50 % cell permanently, and because both marks live in one
   block, the two controls read as one interfering control — the second half of the
   P-UI-132 report, which is why that fix alone did not close it. The rule is one line:
   the block begins at the first `[BX`, whatever precedes it, and the single leading space
    belongs to the cut. Gate: P-UI-133 (no `" [BX"` cut, both shapes kept), proved by
    mutation — the old line fails it.
28. **A save that arms a name field is focused when it opens, and it commits when the
    field goes (P-DRAW-131).** *«این نحوه ذخیره تمپلت‌ها به نظر مشکل داره»* — walked from
    the user's place, the two Save doors (the more popover's «Save current look», the
    Look tab's Save row) armed a name field that (a) was born UNFOCUSED — no writer of
    `OBJPROP_STATE` for `PnlDrawS_GE3` existed anywhere, while the level-note field has
    shipped that write since P-LVL-TEXT (`DrawStripGearLevelDescTap`) — and (b) had
    exactly ONE commit door, ENDEDIT (Enter): `DrawTplSaveAs`'s only strip
    caller stood inside `DrawStripEditEnd`'s e==3 branch. MT4 drops an OBJ_EDIT's focus
    without firing ENDEDIT when the user clicks away (the cards' own measured law,
    `BkFlushTextEdit`: flush before any other panel/strip action and on close), so the
    ordinary flow — tap Save, type a name, tap the panel or the chart, read the click as
    «done» — wrote NOTHING, and the house's most ordinary gesture was the one that threw
    the save away. The rule is one sentence: **the field is focused the moment either
    door arms it, and the file write is the command — the typed name is a detail.**
    Both doors end in `DrawStripTplNameFocus` (STATE written, then read back for the
    TPLARM line); every exit routes through ONE commit, `DrawStripTplCommit(why)` —
    "enter" (`DrawStripEditEnd`), "close" (`DrawStripGearClose`, called BEFORE the purge
    that eats the field: every close funnels there — the strip's, the head's X, the
    gear/more toggles, Esc, the object switch, the DEL cell) and "group"
    (`DrawStripGearGroupTap`, whose fold or switch kills the body the field rides). The
    welded `s_dsTplNameArmed = false;` left `DrawStripGearClose` in the same change —
    the commit is its one clearer (contract §9), and the fresh-open reset in
    `DrawStripOpenAt` stays where it was. A close whose drawing is already gone (the DEL
    cell cascaded first, or a native delete) answers `ok=0` and still spends the flag: a
    witness, never a zombie. Both witnesses are flushed — `TPLARM` (the STATE the write
    left) and `TPLSAVE` (`why=`, the typed name, the file write's answer) — so the next
    «ذخیره شد یا نه» is a log line, not a reproduction round.
    **P-DRAW-131b, the same day's second report — «مینویسم ولی چیزی برا سیو نداره که»:**
    the focus half worked and the armed row still offered NOTHING TO PRESS — Enter
    committed invisibly and the exits looked like exits. The armed name row now carries
    its own **Save** button (the foot's anatomy — button, ghost face, check glyph, word —
    at the row's control seat, `PnlDrawS_GE3S` beside `PnlDrawS_GE3`, the field giving it
    the tail), seated inside the row by the PAINT and hit by the SAME arithmetic
    (`DrawStripTplSaveW`, in GearA beside the commit — one seat owner, never a second
    grid). Its press is the fourth door into the same `DrawStripTplCommit("save")`
    (coordinate walk in Base via `DrawStripTplSaveHit`, native `OBJECT_CLICK` in Router),
    and its family is swept at the arm's ONE end — `DrawStripTplSaveSweep` runs in the
    commit and the gear purge — so a control never outlives its arm. Gate: P-DRAW-131
    (register §59, 14 mutations, `python tools/mutation_gate.py P-DRAW-131` → 14/14
    KILLED).
29. **Named templates, one rack per tool, one file (P-DRAW-132).** *«می‌خوام تمپلت‌های
    مختلف رو سیو کنم و به راحتی هر کدوم خواستم فعال کنم بشه … مثل تریدینگ ویو»* — the
    P-DRAW-02 rack was three fixed slots a kind, unnamed (a GV holds a double, so every
    user row came back «My 1»), one packed look per slot. Rebuilt as the named rack:
    **12 rows a kind, six a page, replace-by-name case-insensitively, a full rack REFUSES
    (0) instead of eating the oldest, a delete COMPACTS.** One store,
    `Biotak\DrawTemplates.csv` (`kind;row;name;packA;packB`), with rows 255 (the kind's
    last look) and 254 (the one shared ink) reserved INSIDE it and answered BEFORE any
    band guard — a guard read first eats the very rows these features write (P-UI-133's
    lesson, one file over). **The file is authoritative the moment it exists**: boot seeds
    only on a first run, migrates P-DRAW-02's `DrawPresets.csv` whole (its 255 row packs
    across two columns — B in `name`, A in `packed`; user slots 3..5 only, the old
    built-ins not migrated), writes, THEN retires the old file, so a crash in between
    loses nothing. An apply is `s_dkTplHold++` … FILLCLR before FILL (P-DRAW-64) …
    `s_dkTplHold--`, ONE `DrawTplSave()` for the whole apply. The rack's owner is the new
    `Biotak\Toolbar_Tpl.mqh` (the §7 split, same names at the seam); the strip reaches it
    through the Tap kind-2/kind-9 branches, the GearA TPL tab (six-row window + a «n/m …»
    nav row, at most one page tall) and GearB's captions/digest. Gate: P-DRAW-132
    (register §60, 7 mutations); the file half is exercised live by
    `tests/Biotak_LookPersist_Test.mq4` (migration fixture + boot authority included).
30. **Every row a tab paints reaches a live rung (P-DRAW-133).** The gear body's row
    dispatcher carried a stray `return true;` between the level-set shape (kind 4) and
    the slot-visibility shape (kind 5), so the slot-visibility, learn-current, favourite
    and glyph rows — painted, hit-boxed, green-compiled — answered NOTHING when tapped.
    A control that is painted is not a control that works, one dispatcher over: the fix
    is the stray return's removal, and the rule is that a row's KIND must reach code,
    never a silent `return`. Gate: P-DRAW-133 (register §61, 2 mutations — reinserting
    the return, or bending one kind's number, fails it).
31. **Delete is a button on its row, never a modifier (P-DRAW-134).** User order, after
    the diag proved four `TPLDEL` lines only ever fired from Shift+click: *«شیبف کلکی
    بردار بجاش یک دکمه حذف برای هر کدوم بزار»*. Every template row in the MORE popover
    now carries its own **✕** — a named `OBJ_BUTTON` (`DrawStripPickDelName`, gear-face
    pair `…F`, both owned in GearA beside the more-popover's other controls) seated at
    the row's far end from the ONE width owner (`DSTRIP_PICK_DEL_W`, the label's
    `PnlFit` reserving the same seat), wearing the gold `gl_x_gold` glyph on the row's
    own z rung. It answers on its OWN router branch, asked BEFORE the row loop (the
    foot-glyph lesson, P-DRAW-83), and deletes through the ONE body
    `DrawStripTplRowDelete` (the `TPLDEL` witness, unchanged and flushed). The delete
    re-lays-out the open popover in the same frame (rows compact under the hand); the
    SHIFT read is gone from the apply path and the row tooltip names the ✕. The family
    is swept at all three pick purge sites. Gate: P-DRAW-134 (register §62, 7 mutations
    — the modifier's return, an unpainted ✕, a moved seat, an inert branch or call, a
    forgotten sweep, and a stale tooltip each fail it).
32. **The template carries the levels — for the level family the LEVELS ARE the drawing
    (P-DRAW-135).** User order: *«وقتی تمپلت ذخیره میشه باید با همه چیزش ذخیره بشه
    دیگه ... با سایر ارزها ... باید درست باشه»*. `DrawLook`'s nine values never carried
    the fibo level set, so a saved fibo stamped a default fibo anywhere; additionally
    the slot colour/width/style land on ALL levels, so per-level rows were lost even
    when remembered. Every template now stores its level set on its OWN reserved file
    row — index `DRAW_TPL_LVL_ROW + slot` (100..111, clear of the template band 0..11
    and the 255/254 rows; old files read unchanged) — the encoded string in that row's
    `name` column, `value:colour:width:style:text` records joined by `|`, the note's
    `;` traded to `,` and `|` to `/` so a typed caption can never split the CSV or eat
    the walk. `DrawTplSaveAs` captures through the ONE encoder (`DrawTplLevelsOf`,
    `FibPenLogicalWidth` per P-DRAW-74b), the ONE applier restores LAST — after the
    slot writes whose colour lands on all levels — through the ONE decoder
    (`DrawTplLevelsTo`, `OBJPROP_LEVELS` n + per-level rows + the pen pair
    `FibPenTagDrop`/`FibPenSync`), so EVERY door (ApplyGroup, the gear row, Reset)
    inherits it with no caller change; the delete compacts the set with its row, the
    boot wipes it, and the loader answers the reserved rows BEFORE the band guard
    (P-UI-133's lesson). A template saved before this build carries no set and applies
    exactly as it did (re-save to capture). And the toggle that IS the user's «کم و
    زیاد» gesture now witnesses: `[drawstrip] LVLTOG obj= v= act=del|add n= ok=` on the
    flushed channel (P-LOG-3). Gate: P-DRAW-135 (register §63, 7 mutations — the file
    write, the load read, the capture, the restore, the compaction, the separator
    trades and the witness each fail it).

## 7. Size (one file, one owner)

One file = one owner, `<= 1700` lines (`[System.IO.File]::ReadAllLines`).
The ceiling is a guard against a file that has lost its owner, not a line budget:
1700 leaves a working file room to carry a real change without a split that
would only move the same lines into a second file. A file over the ceiling never
grows: touch it = split it by owner (state / names / layout / paint / router),
same names, same output, orphan sweep included. A new file over the ceiling fails
the gate. One function over the ceiling stays whole and never grows.

## 8. The window, the level family, the switch

- **The window owns nothing.** `inViewport` is a FLAG on a built level, never a mask
  and never a `continue`. Every level the build produced is an object carrying the
  owner's mask (F / L / `IsIndicatorHidden`) and is painted; MT4 clips the rest. A
  fence that returns early is a level that can stay missing (P-VIEW-01/03).
- **A pan is not a rebuild.** The cull window is not an input of the frame signature
  (`frameCore`) and cannot drop a band. Scrolling costs zero indicator work
  (P-VIEW-02), which is why the pre-warm is a consequence and not a feature: the band
  just outside the view is already an object when the user scrolls to it.
- **The historical bound is a view margin.** `g_highestHigh/Low` stops the ladder
  `P_LEVEL_BOUND_OVERDRAW` (3) rungs PAST the extreme, never before it; the count stays
  the mode's own `maxLevelsAbove/Below`, so the margin can only spend rungs the count
  had left (P-LEVEL-BOUND-03).
- **Cache layers, in order, and what may invalidate each:** geometry
  (`PipelineGeometryKey`) → build → render (`applyRefreshFlags`). A user edit rides
  `g_renderAllNeeded`; a mask flip rides the vis-only path; a still frame compares
  strings and writes nothing.
- **A level's NAME is its identity, and one path may delete:** the sweep that compares
  the family against the list just built (P-LEVEL-FOREIGN-01/02). A timeframe switch is
  a HANDOFF through that path, never a wipe-and-rebuild.
- **One unit per chart.** Lite and Full paint the same object names, so two of them on
  one chart means two writers per name (missing bands, a countdown re-created every
  second, two owners on the card's inks). The second unit refuses to load and says so
  (P-ARCH-03).
- **A switch is a HANDOFF, and nothing outside this family may un-make it.** On a
  reinit (TF switch, template re-apply, attach) the family already on the chart is
  ADOPTED and re-priced IN PLACE: no `ClearAllLevels`, no staged rebuild, `stage=0` in
  the census of the switch frame. The verdict has TWO witnesses and both stay: the
  teardown's stamp (`SaveTopologyAdoptionStamp`) and the CHART itself
  (`LevelFamilyObjectsOnChart` — a GlobalVariable that is missing is not a licence to
  wipe; that missing case was the third report of this defect, P-VIEW-05). The pair
  `probe=handoff preexist=` / `probe=adopt preexist= adopted=1` is the proof, a plain
  `Print`, never gated, renamed or removed.
- **No other surface may delete the family.** `ClearAllLevels` has exactly two callers
  (the `shouldClearLevels` wipe and the levels-off branch); the reinit wipe stays fenced
  behind `!g_adoptPreviousTopology`; `g_adoptPreviousTopology` has ONE writer. A panel,
  label, manager, cache or new feature that adds a delete, an unfenced
  `g_forceClearOnNextDraw` or a second writer changes this behaviour without editing
  this file — which is why `node tools/check-level-continuity.js` runs in EVERY build
  and fails on all six sites (P-VIEW-06). Changed anything anywhere? That gate is the
  answer, and the runtime pair above is the number.
- **A wipe is the whole family, or none of it (P-LEVEL-WIPE-01).** `ClearAllLevels` takes
  no family flag: the `shouldClearLevels` wipe clears the zone families too, because the
  rebuild asserts only the CURRENT mode's names and both surplus sweeps are scoped to
  `config.modeName` (`CleanupSurplusPipeline`, `SweepForeignLadderObjects`). A gesture flag
  may never decide which families a wipe takes — the custom-price drag flag can still be up
  at a key press (a motionless release emits no event; the heal waits 1500 ms), and a
  partial wipe leaves the previous mode's bands with no owner until a timeframe switch.
  `node tools/check-regressions.js` asserts the signature, the unconditional zone loop and
  both call sites.
- **Measure before you simplify here.** The one-line census
  (`[P-VIEW] stage=census lines=… absent=… mask=min..max …`) is the arbiter: `absent=0`
  with a uniform mask means every built level is on the chart, so a hole is a DELETION
  or a second writer — never the paint.
- **A candle wider than the window is pitched to the window.** The HTF overlay
  (`HTFRefreshSlotMetrics`, `Biotak/HTFCandles_Geom.mqh`) draws a rung whose candle
  cannot fit the viewport `HTF_SLOT_MIN_CANDLES` (4) times on a slot pitch of
  `CHART_VISIBLE_BARS / 4` chart bars anchored at bar 0 — the OHLC stays the real HTF
  series, only the x pitch is schematic. A rung that already fits returns before any
  read, so its geometry is untouched. Witness: `[P-HTF] slot htf= chart= vis= ratio=
  slot=` (P-HTF-SLOT).
- **A label lever may not re-step the family.** The strip's `Last object` cell selects WHICH
  bar the ATR LABELS print (`GetATRForTimeframe` is the anchored read's only home, and the
  knot witness asks it too). It is not an input of the level build: the geometry funnel
  `CalculateWeightedATR` is the live read unconditionally, and the plan's source guard reads
  no anchor at all — so a press can move a number on screen and never a step, a level or a
  plan. An as-of read is a CALLER's own bar (`CalculateWeightedATRAt`, P-BK-79). This is
  DELIBERATE, and it was the behaviour until 2026-10-21; putting `CalcAnchorAt()` back at
  that funnel is the defect (`P-ANCHOR-LAST`, mutations `-d`/`-e`/`-f`). A LABEL's number is
  still a label, and the corner card IS a label: its four legs, its TP row and its spread row
  read the SAME bar the ATR printed above them reads. The card HANDS that bar in as an
  argument (`TradePlanComputeLive(Period(), plan, CalcAnchorAt())` at both of its doors,
  `Biotak/Labels_A.mqh`), so the fence above is untouched and every drawn level keeps its own
  anchor (a knot's row reads `anchors[i]`). MEASURED 2026-10-28, his XAUUSD M15 with the
  switch ON at 2026.10.22 17:00: the card printed `82.0` above `TRex 12.8 | Trigger 34.3 |
  Pricicle 64 | Classic 154`, and `82.0 / 4.266666 = 19.2` while `12.8 x 4.266666 = 54.6` -
  ONE card, TWO moments, which is the user's report ("these do not update"). The spread row
  was the same split twice: `111.9 (136.5%)` was a LIVE structure bar over an AS-OF ATR, so
  the range now comes from `TradePlanStructureRange` at the anchor's bar. One card, one bar.
  The X dump stays live on purpose (it is the compare-with-the-professor tool) and now names
  its anchor. Gate: `P-ANCHOR-CARD`, mutations `-a..-f`.
- **A knot's own minutes is not a rung.** The plan's ladder (`TradePlanLadderIndex`) is
  `{1,5,15,60,240,1440,10080,43200}` and it snaps an off-ladder ask to the rung below;
  that snap is a LABEL's job (`p.chartMin`, `strMin`, `trigMin`) and never the ATR's. Every
  price the plan hands out reads `TradePlanATROfOwnTime(chartMinutes)` — the box' own
  minutes when `CompatTF` names a series for them, and the rung below **scaled by the
  project's √-law** when it does not (8 / 45 / 700 minutes) or that row is still cold, so
  the price is ONE continuous monotone function of the time asked for. MEASURED 2026-10-27
  on his 6h FTR box: `ATR 6h: 324.9` and the header's `H4: 324.9` were ONE number under two
  names, and all four legs are that number times their own constant (TRex 15/64 = 76.2,
  Trigger 5/8 = 203.1, Pricle 75/64 = 381, Classic 45/16 = 914), so the entry, the stop and
  every target of a 6h knot were H4's. On his own H4 row the ladder then reads
  `H4 324.9 -> 700m 554.9 -> D1 999.3`: a knot may never jump to the chart's TF, never keep
  a neighbour's number, and never be scaled by a ratio under 1. The ladder's ATR is one number per
  (TF, anchor) — never the box' height — or the plan drifts while the box sits still
  (P-BK-79/128). Gate: `P-BK-130` / `P-BK-131`, mutations `-a..-e` / `-a..-c`.
- **A box taller than its rung is priced as the box it is.** The ladder picks a rung; it may
  not price a box that has outgrown that rung. ONE factor, `boxLeg / rungLeg` clamped at 1
  (`BaseKnotLegGrade`), lifts BOTH legs, so the entry and the stop keep their ratio (P-BK-127)
  and every R multiple on a tick stays put; the targets (`BaseKnotPlanTPPips`) and the card's
  four cells (`BaseKnotLegsTag`) ride the same factor, and the hover says why it grew. This is
  the log interpolation's own identity - a leg graded by the height across two rungs IS
  `h / 4.266666`, because every leg is `a / 4.266666` and the parameter cancels - so there is
  no second model and no table. The fence: a box AT or UNDER its rung is byte-identical (the
  pushed leg is never shrunk, BKCAP-OFF's rule), and the graded pair fills `30/64` of the box
  (`195/512` when the entry is the Hunt) - always inside the ladder's own `55/64` fit. Gate:
  `P-BK-132`, mutations `-a..-g`.
- **A time the ladder does not carry is its OWN rung.** The type names the MEASURE (EngSL for
  FTR, HuntSL for ETR/CTR/OTR); the ladder names the RUNG. Stepping an off-ladder knot onto the
  next standard rung and then grading it by the box' power counted the growth twice: his 2h20m
  ETR box (h 343.3, own ATR 228.0) read `Trigger 214.6` on H4 while its own time says 142.5 (the
  ~138 he expected), and the entry line sat 72 pips too deep. `BaseKnotIsLadderRung` asks the
  ladder's own table; a rung keeps P-BK-132 byte-identically, an off-ladder time keeps its own
  Hunt as the entry while the box' power still grades the stop and the targets, and the note's
  Trigger cell is handed the drawn entry (`BaseKnotLegsTag(..., offPips, ...)`). An FTR grades
  both legs either way (its two legs are one EngSL). The `[P-BK-133]` flushed line names the
  box, the chosen time, `fence=own`, `off` and `risk`. Gate: `P-BK-133`, mutations `-a..-e`.
- **The factor belongs to the pair, never to one leg.** MEASURED on his 2h20m ETR box: the
  geometry wrote the box' factor onto the STOP only (`53.4 x 1.506 = 80.5`) and left the ENTRY
  at the knot's own Hunt (`142.5`), so the pair read `1.77` beside the plan's `8/3 = 2.67` and
  the three targets were still `5x` / `12x` the graded stop. ONE answer, `BaseKnotPairGrade`:
  on a rung (and on every FTR, whose two legs are one EngSL) both legs ride the box' power;
  off the ladder with a HuntSL neither does, because there is no rung to grade against. Every
  leg is then `a x g x constant`, so `entry / stop = 8/3` (Hunt) or `1` (FTR) on EVERY knot,
  and the note's risk, the targets and the card's four cells derive their factor from the DRAWN
  stop — no reader spells a second ratio. The `[P-BK-135]` flushed line prints `off`, `risk` and
  `r=` per box, so the ratio is read off a frame instead of argued from code; the formula stamp
  is `v10` (a `v9` row of an off-ladder Hunt box read its stop in two regimes and is not scored
  beside it). Gate: `P-BK-135`, mutations `-a..-c`.
- **The box' note is a two-second glance, and it stops while it is read (P-BK-145, 2026-11-01).**
  The user: «این باکس اطلاعات از 4 ثانیه به 2 ثانیه … موس که روش رفته تایمرش متوقف بشه … جای
  دیگه هم کلیک شده سریع بره نیاز نباشه تایمرش تموم بشه … برای همه باکس اطلاعات یک پارچه باشه».
  ONE number for every box (`BK_INFO_GRACE_MS` = 2000, one `#define`), the countdown STANDS
  STILL while the pointer is on the note's PLATE (the seat `BaseKnotWriteInfo` already wrote —
  the screen's own rect, never a second grid, P-DRAW-84), and a click that lands on ANOTHER box
  is "elsewhere" exactly like a click on the candles (P-BK-110 only ended the note off EVERY
  box), wiped in that same gesture by one Sync rather than at the next pump. Which note is up is
  asked of the chart (`BaseKnotInfoShownId`), never of a flag that could disagree with it.
  **And the seat is one corner in one coordinate system:** the slot pushed `CORNER_RIGHT_LOWER`
  with a LEFT-TOP number pair, so the note measured its x from the right edge and its y from the
  bottom and landed on the candles (`inpLabelsMarginLeft` in from the right) instead of in its
  column — «روی کندله نیافته … جای درست خودش [را] پیدا بکنه». It now speaks the family's own
  corner (`CORNER_LEFT_UPPER`, left margin, top Y), and the box-side seat (when that home is
  restored) picks the first FREE column — right of the box, else left, else above — from the
  box' two projected corners, so a three-bar knot's readout can never cover the band it
  describes. One projection per write, never per frame, and a still chart writes nothing.
  Gate: `P-BK-145`, mutations `-a..-e`.
- **The Leg Measure readout never sits on the leg it measures, and wears the SAME clock
  (P-LM-26, 2026-11-01).** MEASURED on his own frame (16:03): a leg running down into the
  newest bars has its tip at the window's edge, so "past the tip" clamps onto the head and
  P-LM-24's MIRROR put the plate back ALONG the leg, on the candles it was drawn to measure
  ("این هنوز روی همون میافته"). The tip test could not see it — clear of the tip's 8 px and
  squarely on the line. So the walk asks the **SEGMENT**: `LegInfoCoversSeg` samples the leg's
  own two anchors and `LegInfoSeatClear` answers both tests at once, for EVERY candidate but
  the documented floor; the order is past-the-tip → above → below → **mirror last** (the mirror
  is the one seat that lands on the leg, so it may never be second). COST: at most `len/8`
  point tests, only where a placement is already being made, never per frame. And "برای همه
  باکس اطلاعات یک پارچه باشه" reaches this box too: `LEG_INFO_SHOW_MS` = **2000** (the BK
  note's own number), the countdown STANDS STILL while the pointer is on the PLATE's painted
  rect, and a click that is not on it ends the visit in that gesture (`LegInfoHoverAt` /
  `LegInfoClickAway`, armed by the shared router under `#ifndef BUILD_LITE` — `TH3Tool` is
  Full-only). **And the pause is a STATE, not a renewal (P-LM-26b):** MEASURED — MT4 sends a
  `MOUSE_MOVE` only while the HAND moves, so renewing the deadline on every move pauses
  nothing the moment the cursor rests on the card, and the 2 s ran out under his eyes
  ("موس روش هستش تایمرش متوقف نمی‌شه"). The enter edge remembers the REMAINING time, the 250 ms
  sweep skips a paused plate, and the leave edge resumes from that remainder — never a fresh
  2 s ("بعد که برداشتیم باید تایمرش از همون جا شروع بشه"). Both edges flush a `[P-LM-26]` line.
  **And MT4's own tooltip is taken off the card while it is read:** the rows carry no
  description, so the terminal falls back to the object NAME and paints it where the cursor is
  — over the third row (his 16:36 frame). `CHART_SHOW_OBJECT_DESCR` is chart-scoped and the only
  switch that suppresses it, so it is turned off for the duration of a read and given back on
  every door out: the pointer leaving, the click-away, and `LegMeasureHideAll`
  (`LegInfoDescrRestore`) — a removed indicator never leaves a user chart property switched off.
  Gate: `P-LM-26`, mutations `-a..-f`.

## 9. An edit predicts its own consequences, and the register is a gate

- **A change is not finished until its dependents are named.** Every name, mask,
  prefix, `#define`, writer and layout constant you touch has a caller set, and it is
  reported as `file:line` in the same report. "It compiles" proves only that the names
  resolve: MT4 answers NOTHING to a write aimed at a name the chart does not carry, so
  a whole release can mask `<prefix>TH_*` while every TH object is born
  `<prefix>LBL_TH_*` (P-TH-02), or address a flag a shifted row never writes.
- **A second writer is the bug.** When a symptom has two live writers, name the second
  one; the fix removes it or makes ONE owner. The TH mask has one owner
  (`SetTHLabelsVisibility`), and the relayout writes the same value for the family its
  own caller is gated on — never a second arithmetic.
- **A change anywhere must not silently change a fixed behaviour.** The REGISTER:
  `tools/check-regressions.js` runs in every build and asserts the sites the fixed
  defects are made of — the TH mask name and its `[P-LBL] TH mask mode= applied=`
  witness, the label sweep (never a bulk wipe), the T toggle's ONE owner
  (`SetTriggerLevelsVisible` — state, persisted key, mask walk, discrete repaint), its
  press-time `[P-KEY] T press` → `T applied ms=` pair, the family walk it paints
  through, the F-show re-assert, the render's trigger branch being a MASK (never a
  delete) and its reconciliation `T settled ms=` line, the coalescer that still owes a
  frame, the HTF family's single writer with its `[P-HTF]` look/cull probes, and the
  HTF card's row→flag map and captions. A new defect that was real is added to the
  register WITH its probe line, so the next regression has a number to fail on. The
  gate is a guard, not a freeze: a change that legitimately reshapes one of these sites
  updates the register in the same commit and says so in its report — what it may never
  do is move a site's behaviour while leaving the register asserting the old one.
- **Predict, then verify.** Before an edit lands, write down which surfaces read what
  changed and re-check the fixed defects that share it. A symptom with no measurable
  number is a question for the user, not a guess committed to the tree (Touch rule 5).
- **2026-11-16 additions (gated in `check-regressions.js`).** P-S1-SIDE: the ladder's
  two sides are two factors (`Biotak_StepFactor_` / `Biotak_StepFactorB_`), the below
  ladder hangs from the anchor, the reset takes both; witness `[s1] drag f= side=
  read=`. P-ZB-08: only the centre band answers a band-edge press (effect stays
  ladder-wide). P-ZB-09: the band drag measures from the LIVE seat level; witness
  `[zb] drag … lvl=` (its absolute opposite-edge pin is retired by P-ZB-15). P-ZB-10→19: the band
  ruler is ONE resolver (`ZoneBandRuler`): each band hands in the interval IT hangs on and
  takes the PATTERN half of it, F-free (`(interval/factor)*0.5`); HEIGHT row = % of it, the
  neighbour clamp retired, cold fallback `ZoneBandTriggerStep` = natural half. P-ZB-14b (2026-11-18): the shipped default is
  100 % of the pattern step P = interval/2 — the bands TILE the ladder (2=structure, 3=leg
  SS=3P, 4=next structure). The 33 % default («زون ها خیلی باریکاند») left 67 % gaps and
  broke the TH/gait tiling, so it is retired; a saved 33 migrates ONCE to 100 and its ZH
  key is rewritten (P-ZB-10's ZH2 stamp still swept). The RULER (P-ZB-19) is untouched. A
  band edge never writes the step with LINK OFF (P-ZB-07). P-ZB-12 (2026-11-17): the
  held distance is SIGNED per side (`ZoneBandHeldOffset`), clamped at the paintable
  floor — `MathAbs(cursor-level)` folded at the level and drove the edge the wrong way
  on a cross («پایین میکشم بالا میره»); a cross now sticks the edge at the floor.
  P-ZB-13 (2026-11-17): LINK STEP (card 1 row 20, key `ZL`, input `inpZoneBandLink`,
  default ON since P-ZB-23c) routes the gesture into the per-side STEP factor,
  ratios preserved), the band half rides the same factor (`ZoneBandLinkedHalf`), and
  the toggle seeds the other model from the painted edge so the picture never jumps
  (`ZoneBandLinkSet`); OFF is the P-ZB-06 offset model bit for bit. P-ZB-15 (2026-11-17):
  the band is SYMMETRIC — one held number goes to BOTH edges (OFF: both offsets; ON:
  both step factors), so a small drag resizes the whole band instead of leaving the
  untouched edge at its old size («اگر پایین کشیدیم بالا هم همون باشه»; the independent
  pin read as «زون بزرگ موند» / a dot far from the hand). The P-ZB-07/09 absolute pin is
  retired, the toggle seeds ONE mean half to both destinations, and a legacy per-side
  save loads mirrored to one half (Runtime_A). P-ZB-11 (2026-11-17): the offset pair is a term of
  `frameCore` (EventHandlers_Calc) quantised to chart digits — the offsets are paint
  geometry, and without the terms a band drag read as the same picture, `mustRender`
  stayed false and the resize only appeared when another gesture broke the key
  («همون لحظه بزرگ و کوچیک دیده نمیشه», the P-UI-52 trap with a new seat). Inverses
  killed (§6.14): `mutation_gate.py P-S1-SIDE-a P-S1-SIDE-b P-S1-SIDE-c P-ZB-08
  P-ZB-09 P-ZB-10 P-ZB-11 P-ZB-12 P-ZB-13 P-ZB-13b P-ZB-14b P-ZB-14b-mig P-ZB-15 P-ZB-15b P-ZB-16 P-ZB-16b
  P-ZB-19 P-ZB-19b P-ZB-23c P-ZB-24a P-ZB-25b P-ZB-26a P-ZB-26b P-ZB-27` — 25/25 KILLED, tree
  byte-identical (2026-11-17). P-ZB-16 (2026-11-17): under LINK ON the drag's RULER
  freezes at grab. The centre band's level is `centerPrice + stepSizes[0]*0.5`
  (LevelPipe_A:242-244,260) and `stepSizes` ride the factor the drag writes, so the
  live level is a function of the number being written — a closed loop. MEASURED
  03:55 flushed `[zb]`: grab lvl=5111.48, next event lvl=5120.89 with d=1.99 but
  off=0.65 (the floor) → f=0.1757, then lvl=5100.86 off=18.69 → f=5.03, settle
  f=20.0 / f=0.0878: one pip of hand became a collapse or an explosion
  («فقط در حد یک پیپ جابجا کردم اینقدر کوچیک شده»). The grab level/base predate every
  factor write of the gesture, so they are the one stable ruler; OFF keeps the live
  re-read (offsets never move the level). The dot still rides the LIVE painted level
  (`levelLive`), never the frozen ruler, so it stays glued to the edge the screen shows.
  P-ZB-17 (2026-11-17, superseded same day by P-ZB-18): briefly the current TF's own
  step («به اندازه همون تایم که درش هستشم»). P-ZB-18 (superseded same day by P-ZB-19):
  one rung below the current TF on the TradePlan √-ladder — a GLOBAL lookup, one height
  for every band, blind to the mode's own steps. P-ZB-19 (2026-11-17): the scalable
  ruler — «گام مبنای رسم 11.1 هستش پس یک تایم پایین تر ش میشه 5.6» and «در مود کوتاه و
  بلند یا مود کامبو همه باید نسبتها درست باشه». The core law (THCalculations.mqh:24-25,
  347-355): P = S/2 (the pattern, the professor's movement step), SS = 2S−P = 3P (one
  leg = three movement steps), LS = 3S−2P = 2S (the next rung's structure), T = S/4.
  In pattern-step units the 2/3 spiral tiles: 2 bands = structure, 3 = leg, 4 = next
  structure; the trigger is half a band and equals the structure two rungs down, so
  trigger levels are the trigger TF's own levels. The footer's three rows are this law
  (M16: 11.1 / (16.7-19.5-22.2) / 33-55-166 = S / {1.5,1.75,2}S / {3,5,15}S,
  Labels_B.mqh:415); minutes 4^k, ability 2^k (ConstantsAndEnums.mqh:346-383). So the
  band's 100 % ruler is P = interval/2 of the band's OWN interval (11.1 → 5.55 ≈ 5.6),
  de-factored so LINK applies the factor once; per-band interval makes every mode's
  ratios correct by construction, no per-mode branch. P-ZB-20 (2026-11-18): the band
  edge is a HIGH-SENSITIVITY control, so the grab is generous (ZoneBandTolPx from
  CP_HANDLE_HALF, floor 14 px — «درگ کردنش سخته») while the press becomes a drag only
  after 12 px of travel (ZB_CLICK_SLOP, was 4 — «دست میخوره جابجا میشه»). The two
  numbers are separate: a wide seat never turns a stray click into a resize. P-ZB-27
  (2026-11-18): the band edge refuses while a BOX gesture owns the mouse
  (`BaseKnotGestureOwnsMouse` = draw session OR body/resize lock OR the terminal's own
  native box drag `s_bkDragId`) — without it the same travel that moved a box also
  resized a band edge under it («باکس میخوام جابجا کنم این لبه زون هم نااگاه درگ
  میشه»). P-ZB-26
  (2026-11-18): the band-edge MAGNET IS REMOVED ENTIRELY («این مگنت خیلی مشکل داره برش
  دار کلا») — the snap/sticky/frozen-bar machinery (`ZoneBandSnapPrice`,
  `ZoneBandStickyHolds`, `s_zbSnapPrice`, `s_zbSnapBar`) fought the hand and blocked a
  clean drag. The edge now follows the cursor EXACTLY. Dragging is FINE: travel
  threshold 4 px (was 12) so a small hand move makes a small change, and the grab seat
  is tight (HANDSET_HANDLE_HALF, floor 10 px) so one edge is picked precisely instead
  of a neighbour. The earlier P-ZB-21/22 magnet rules are retired with their code.
  Scenario harness `tests/Biotak_ZoneEdgeMath_Test.mq4` proves the live LINK factor goes
  to both sides and each half paints the placed size. P-ZB-23 (2026-11-18): INDEPENDENT WHILE
  DRAGGING, LINKED ON RELEASE — the edge is placed as a PRICE half directly (`s_zbDragOff`)
  and NO factor is written mid-gesture (a factor mid-drag moves `shiftedCenter =
  center + stepSizes[0]*0.5`, so the edge runs off the hand: «بیشتر میشه یا کمتر»). On
  release `ZoneBandSettle` derives only the hand's own factor from `dragOff/dragBase`,
  so the ladder and the opposite side catch up in one settled frame. This is the
  architecture the user asked for: independent where needed, dependency applied when
  the edit is done. P-ZB-24 (2026-11-18): the user then required the levels to move
  IN REAL TIME during the drag («باید سطوح ریل تایم تغییر بکنه ... همون لحظه درگ»),
  not after release. The LINK factor is written LIVE inside ZoneBandDragApply and
  ZoneBandSettle only clears scratch state. P-ZB-25 (2026-11-18): the SAME live factor
  is written to BOTH sides, so the bands and the steps stay symmetric and scale by one
  ratio («همه باید یک دست باشه ... استپ هاهم با همان نسبت»). P-ZB-24 wrote only the
  grabbed side, leaving the other factor at its old value — that made the upper band
  bigger than the lower (fA=2, fB=1 → 2:1), the reported defect.
  P-ZB-29 (2026-11-19): the LIVE write had TWO writers of one edge — the price offsets
  (P-ZB-15/24) and the factor (P-ZB-24/25) — and RenderZones gave the OFFSET precedence.
  The factor's only pixels were the ladder, and the ladder moves the very level the
  offset is measured from, so the painted edge landed at `hand + K*(f-f0)` (K = the
  level's move per unit factor) — half the step change past the hand, growing with the
  drag; the toggle then re-derived f from that drifted offset and re-pitched the ladder
  («استپ لینک زدم تازه چیزهای جدید و آخرینش اومد»). ONE writer per mode now: OFF both
  offsets (ladder fixed), ON both factors — solved from the cursor's own price,
  `f = (edge - anchor)/(K ± base)` (`ZoneBandLinkFactorFor`), so the painted edge is ON
  the hand in one frame with no iteration, and the paint gives the offsets no say under
  ON (`zbOffModel = !ZoneBandLinkOn()`). Witness: the flushed `[zb] drag … f0= f= k=
  base= cur=` and `[zb] settle … tgt= seat= err=` (`biotak_zb_<SYMBOL>_<CHARTID>.txt`).
  Inverses: `P-ZB-29a/b/c`.
  LINK STEP ships ON by default (ZL=0 from an older build migrates ON once under ZLM).
- **2026-11-20 addition (gated in `check-regressions.js`).** P-TH3-BAND-07: THE BOX
  LADDER FOLLOWS THE HAND, NOT THE RELEASE. The report: «این step ها … همون لحظه که
  باکس ریسایز میکنم اونها بره و جابجا بشه … الان وقتی که موس رو بر میدارم جابجا
  میشه». MEASURED MT4 fact: while the terminal drags an object it does NOT report
  `CHARTEVENT_OBJECT_DRAG` — that event is the mouse-UP — so the follow that hung off
  it could only land on the release; the terminal DOES write the dragged object's own
  anchors on every step (that is how it draws it) and `CHARTEVENT_MOUSE_MOVE` IS
  delivered while the button is down. The ladder therefore reads the band on the MOVE
  stream (`TH3BaseLadderGeometryMoved`: four reads + four compares, asked only while
  the left button is down), and the release channel stays as the net for a terminal
  that sends no move at all. COST, and it is the user's own requirement
  («با کمترین هزینه و بار اضافی»): a still frame is still zero writes; a held move
  that changed no anchor stops at the probe; a changed move is the ONE pass the
  release would have paid, and its six per-rung ink writes are SKIPPED when the ink
  key is unchanged (`s_th3BxlInk`) — ~110 terminal calls the drag no longer pays, and
  the output is byte-identical because those objects already wear that ink. A rebuilt
  family is always re-inked (`familyAlive`), so a healed ladder can never come back
  bare. Inverse: `P-TH3-BAND-07` (removing the call fails the gate).
- **2026-11-20 addition (gated in `check-regressions.js`).** P-TH3-BAND-08: THE B
  BOX'S `P=.. S=..` CAPTION IS A 2 s VISITOR AT THE BOX'S RIGHT. The report (his
  frame): «این اطلاعات جای بهتری باشه» — the text straddled the dashed top border
  at the box's left edge — then «سمت راست باکس بیاد», and «بعد دو ثانیه مثل بقیه
  بره», i.e. the same visit every other readout has (the leg plate's 2 s,
  `BK_INFO_GRACE_MS`). So the caption is anchored `ANCHOR_RIGHT_LOWER` on the box's
  own right anchor (`tBR` = `t1 > t2 ? t1 : t2`, price `top`: it ends at the frame's
  right corner, ABOVE the line and outside the frame, and the anchor is written on
  the existing path too so a chart restored after a killed terminal heals instead of
  staying on the line), and it is armed only by a
  frame that CHANGED the ladder — the render's memo already gates that — for
  `TH3_BXL_CAPTION_MS = 2000`. `TH3BaseLadderCaptionSweep` asks the wrap-safe
  deadline owner (`TickDeadlinePending`, [tick-wrap]) and deletes the caption when
  the visit ends; it is called from the Full entry's `OnTimer` — the ONLY tree with
  a ladder: Lite compiles `TH3Tool.mqh` out behind `#ifndef BUILD_LITE` (TH3TOOL-ON,
  measured: a call there fails Lite with *function not defined*) — and
  `TH3BaseLadderSweep` clears the clock with the family. A still box costs one
  compare per beat; the caption returns with the next change of the box it
  describes. Inverse: `P-TH3-BAND-08` (dropping that call fails the gate).
- **2026-11-20 addition (gated in `check-regressions.js`).** P-TH3-BAND-09: THE B
  BOX'S EDGE LANDS ON THE CANDLE IT WAS AIMED AT. The report: «مگنت برای باکس b
  توی پنلش باشه که فعال بشه یا غیر فعال و پیش‌فرض فعال باشه و مگنت درست پیاده‌سازی
  کن برای های و لو کلوز و اپن های کندل». The rule is the shipped magnet rule, one
  owner: an edge the hand lets go of snaps to the NEAREST of the aimed bar's four
  PRINTED prices — High, Low, Open, Close — inside a PIXEL reach
  (`MagnetSnap.mqh`, the P-BK-64 law: a pip gate narrower than the eye reads as a
  dead magnet; the reach is the user's `MAGNET SENS` through the chart's own
  price→Y projection, clamped to [8,26] px). The release is the only write window
  (`CHARTEVENT_OBJECT_DRAG` IS the mouse-UP, P-TH3-BAND-07), and it names the
  moved edge from the PRESS snapshot (`TH3BaseBandPressSnapshot`), so a
  whole-body move — both anchors travelling the same delta — is refused and the
  height the hand never touched is never bent. The two-click base mark and its
  press-drag ask the SAME `TH3BaseMagnetPrice`, so a new surface gets the magnet
  by calling it, never by copying the loop. The switch is the box's own panel row
  (TH3 Tool card, row 9, ON by default) and it is the SAME `inpEnableMagnet` the
  knot's Shift-drag reads — one magnet, one switch, one reach. A snap that would
  collapse the box degrades to the hand's prices (Touch rule 4), never to a
  refused mark. Witness (flushed, never `Print`): `[P-TH3-BAND-09] magnet which=
  px= from= to=` per real snap and `[P-TH3-BAND-09] settle side= which= px= to=
  box= read=…/…` with the OBJECT's own read-back (the DIAG-131 shape).
  Inverses: `P-TH3-BAND-09a/b/c/d`.
