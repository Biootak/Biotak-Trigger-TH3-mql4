  //+------------------------------------------------------------------+
//|                                           Biotak Trigger TH3.mq4 |
//+------------------------------------------------------------------+
#property copyright "Formula by Professor Saeed Khakestar, Indicator by Biotak."
#property link      "@biotak"
#property version   "3.12"
#property strict
#property indicator_chart_window
#property description "Biotak Trigger TH3 v3.12 - Freeware, not for sale."
#property description "Trigger/TH/TH3 levels, HTF candles, hand drawings. By Biotak."

//                                                                    
// BUILD CONFIG - Must be first include!
//                      BuildConfig.mqh               
//                                                                    
#include "Biotak\BuildConfig.mqh"

#include "Biotak\MathConstants.mqh"
#include "Biotak\Logger.mqh"

#ifndef BUILD_LITE
#include "Biotak\Profiler.mqh"
#endif

#include "Biotak\PropertiesAndInputs.mqh"
#include "Biotak\ConstantsAndEnums.mqh"
#include "Biotak\ProjectConstants.mqh"
#include "Biotak\InputValidator.mqh"

//                                                                    
// Security & Performance Foundations (must precede GlobalVariables)
//                                                                    
#include "Biotak\FloatingPointHelper.mqh"
#include "Biotak\ObjectCountManager.mqh"
#include "Biotak\PerformanceOptimizations.mqh"

//                                                                    
// RUNTIME SETTINGS - single owner of panel-editable setting mirrors.
// MUST follow PropertiesAndInputs.mqh (input declarations) and precede
// GlobalVariables.mqh + all consumers (redirection #defines start here).
//                                                                    
#include "Biotak\RuntimeSettings.mqh"

#include "Biotak\GlobalVariables.mqh"

#include "Biotak\UtilityFunctions.mqh"
// P-TH3-BAND-09: the OHLC magnet's ONE owner (the B box's edge, the base mark
// and the ABCD anchors all ask it). Shared, so it sits above every consumer.
#include "Biotak\MagnetSnap.mqh"

// Base / Knot Measurement Tool (two-click base box + Entry/SL/TP).
// Included here (before EventHandlers/menu) so both Full and Lite compile:
// Lite has no ring menu but keeps drag/delete/badge handling alive.
#include "Biotak\BaseKnotTool.mqh"
// P-HR-01: Horizontal Ray (Tools cell → 1 click places; same layer, same rule).
#include "Biotak\HRayTool.mqh"
#include "Biotak\PathTool.mqh"

//                                                                    
// Cache & Object Management Systems
//                                                                    
#include "Biotak\CalculationCache.mqh"
#include "Biotak\ZoneFactory.mqh"
#include "Biotak\ZoneConfig.mqh"       // single owner of zone settings
#include "Biotak\ZoneConstants.mqh"

#include "Biotak\ObjectCache.mqh"
#include "Biotak\VisibilityManager.mqh"

//                                                                    
// Timeframe & Calculation Modules
//                                                                    
#include "Biotak\TimeframeFunctions.mqh"
#include "Biotak\FractalTimeframes.mqh"
#include "Biotak\StandardTimeframes.mqh"

#include "Biotak\THCalculations.mqh"
#include "Biotak\ATRCalculations.mqh"
#include "Biotak\TradePlanFormulas.mqh"   // single source of trade-plan math (R-TRADEPLAN)
#include "Biotak\AdaptiveScaling.mqh"
#include "Biotak\BasePriceManager.mqh"

#ifndef BUILD_LITE
#include "Biotak\WaveAnalysis.mqh"
#include "Biotak\FrequencyOptimizer.mqh"
// TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF — the TH3 tool is LIVE again.
#include "Biotak\TH3Tool.mqh"
#endif

//                                                                    
// Drawing & Rendering Pipeline
//                                                                    
#include "Biotak\ObjectFunctions.mqh"
// P-DRAW-01: the user's OWN drawings (fib, trend, hline, channel, box, …) and
// the style memory behind their toolbar. Above EventHandlers/BiotakPanels so
// both halves can ask it (the strip lives in the panels, the create hook in the
// event handlers).
#include "Biotak\DrawToolbar.mqh"
// P-DRAW-116: the CARD SURFACE'S OWN NUMBER TABLE, as a standalone header. BiotakPanels
// owns these names and re-includes this itself, so the cards are byte-identical — the
// only change is that it now sits ABOVE the strip. DrawStrip is include 99 and
// BiotakPanels is 118, so the strip's settings panel could never reach a `PNL_*` name
// and could only retype the value (DSTRIP_GEAR_W 312 = PNL_WEL 312, and five more).
// One table, two readers: from here the panel and the cards CANNOT drift.
#include "Biotak\CardMetrics.mqh"
// P-DRAW-08: the floating strip the drawings' hold opens. Full only — it is a
// screen surface, and Lite owns none (P-BUILD-01).
#include "Biotak\DrawStrip.mqh"
#include "Biotak\ExtendedDrawingFunctions.mqh"
#include "Biotak\ComboEngine.mqh"
#include "Biotak\FactorMode.mqh"
#include "Biotak\LevelPipeline.mqh"
#include "Biotak\ModeDefinitions.mqh"

#include "Biotak\LabelFunctions.mqh"
#include "Biotak\AlertFunctions.mqh"
#include "Biotak\HistoricalDataFunctions.mqh"
// P-SESS: the sessions engine + model + renderer. Ahead of EventHandlers — the
// coop pump (EventHandlers_Tail) calls SessionsTick, and MQL4 needs the
// definition before its use. Shared module rules: no UI reads (P-BUILD-01).
#include "Biotak\Sessions_Time.mqh"
#include "Biotak\Sessions_Model.mqh"
#include "Biotak\Sessions_Draw.mqh"
#include "Biotak\EventHandlers.mqh"

//                                                                    
// UI MODULES — Circular Menu, Settings Panels & HTF Candles          
// (BiotakKit must precede BiotakMenu; HTFCandles precede the kit)  
//                                                                    
#include "Biotak\HTFCandles.mqh"
#include "Biotak\BiotakKit.mqh"
#include "Biotak\BiotakMenu.mqh"
#include "Biotak\BiotakPanels.mqh"

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
{
    // P-PERF-04: attach / timeframe switch budget (both halves are measured:
    // OnInitHandler is the indicator, the UI kit restores menu + panels).
    // P-PERF-10: this entry measures BOTH halves of the init budget (the
    // indicator handler and the UI kit) so the report can name which one owns
    // the attach/timeframe-switch stall instead of reporting one opaque total.
    // P-DRAW-120 (2026-10-01) — AN ATTACH OWNS A CHART THAT CARRIES NO PANEL.
    // P-DRAW-85 wrote `DrawStripSweepStale()` for exactly this ("no orphan survives a
    // reattach") and documented its ONE call as "from the entry's OnInit beside the
    // teardown's own `DrawStripClose()`" — but `git grep SweepStale HEAD` finds the
    // definition and NO call site: the sweep was never wired, so the promise the rule
    // makes has never been delivered. What that costs was measured on 2026-10-01
    // (EURUSD,M5, report «روی stroke که کلیک می‌کنم متن‌ها این‌طوری ناقص هست»): the
    // terminal holds every object of the open Stroke tab at its own seat with its own
    // ink (`TABCENSUS GR2T "50 % line":14865611 z=1442`, `GS0T "STROKE"` in
    // `MQL4\Logs\20261001.log`), while the screen paints 31 of those 104 objects — and
    // the last gear paint in that log is 14:37:08, before the 15:10:39 reload whose
    // statics (`s_dsOpen=false`, `s_dsGear=0`) answer nothing. A family the previous
    // instance left is REUSED (`DrawStripSkinBmp`/`DrawStripFaceZ`/`DrawStripLblAt`
    // decide "create or rewrite?" from `ObjectFind(0,nm) < 0` alone), so one half keeps
    // the older build's own layer and the other half never gets a second writer at all.
    // This is the destroy an attach can prove: at OnInit this instance has painted
    // nothing, so every `PnlDrawS_*` object on the chart is someone else's. One prefix
    // scan per ATTACH, never per frame.
    uint p4i = GetTickCount();
#ifdef DSTRIP_DIAG
    //--- P-SESS-42: the attach side of the teardown census. On a timeframe switch
    //--- this is what the PREVIOUS instance left behind, measured before this one
    //--- writes anything.
    DrawStripDiagEmit("[P-SESS] attach pre=" + IntegerToString(SessFamilyCount()));
#endif
    int result = OnInitHandler();
    uint p4ind = GetTickCount() - p4i;
    p4i = GetTickCount();
#ifdef DSTRIP_DIAG
    //--- P-SESS-42: the attach bisect. `attach pre=` above is what the switch kept;
    //--- each line below names the step that took it away, so «حذف و رسم» stops
    //--- being a guess. One walk per step, on the attach only.
    DrawStripDiagEmit("[P-SESS] init handler n=" + IntegerToString(SessFamilyCount()));
#endif
    if(result == INIT_SUCCEEDED)
    {
        // P-DRAW-120: the sweep is a chart WRITE — after the seed, after the refusal.
#ifndef BUILD_LITE
        DrawStripSweepStale();
#endif
#ifdef DSTRIP_DIAG
        DrawStripDiagEmit("[P-SESS] init sweep n=" + IntegerToString(SessFamilyCount()));
#endif
        // --- Circular menu / settings panels / HTF candles ---
        InitializeUIStates();      // menu + UI globals
#ifdef DSTRIP_DIAG
        DrawStripDiagEmit("[P-SESS] init uistates n=" + IntegerToString(SessFamilyCount()));
#endif
        InitializeBiotakKit();   // panel state, colors, boxes, custom lines
#ifdef DSTRIP_DIAG
        DrawStripDiagEmit("[P-SESS] init kit n=" + IntegerToString(SessFamilyCount()));
#endif
        InitializeHTFCandles();    // HTF candle engine
        CreateMenu();              // orb + ring + tools
#ifdef DSTRIP_DIAG
        DrawStripDiagEmit("[P-SESS] init menu n=" + IntegerToString(SessFamilyCount()));
#endif
        // P-UI-114: right-click era deleted — terminal menu untouched, strip on
        // LEFT hold (DrawStrip.mqh).
        // P-PERF-176: the 22:24:45 freeze's last journal lines are THIS init
        // (M1 -> M15 -> H1, three full inits in 1.8 s) and it dies inside
        // CreateMenu's P-UI-200 census, one statement before this one. A bare
        // paint here buys a ~1 s frame PER ATTACH on a 620-object chart, and a
        // timeframe-switch storm buys it again on every switch. The pacer's
        // clock is empty on the FIRST attach, so that first frame is still paid;
        // only the frames the storm used to buy unpaced are now OWED to OnTimer.
        ThrottledChartRedraw();
    }
    uint p4ui = GetTickCount() - p4i;
    P4ReportSlow("OnInit (" + (result == INIT_SUCCEEDED ? "ok" : "fail") + ")" +
                 P4InitLedgerTag(p4ind, p4ui),
                 p4ind + p4ui, P_P4_INIT_WARN_MS);
    return result;
}

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
    uint p4d = GetTickCount();   // P-PERF-04: teardown budget (timeframe switch)
    // P-SESS-36 (2026-10-31) — THE SWITCH THAT IS STILL OWED DIES WITH THIS ATTACH.
    // A timeframe change IS a deinit + init on MT4, so a save that a switch asked
    // for inside the throttle's 500 ms window must reach the store HERE, before the
    // next attach reads it back. MEASURED: the ring's sessions key saved through the
    // throttle, the store kept the old value, and the next attach wiped the family
    // because it loaded "sessions off". Free when nothing is owed.
    RuntimeSettingsSaveDrain();
    // P-PERF-44: the ledger is read by the breakdown line below, so it is cleared
    // HERE - at the start of the transaction it describes, never inside a saver
    // (a saver that returns early would leave the previous teardown's numbers).
    GVLedgerResetAll();
    // --- UI teardown (before the base handler clears chart objects) ---
    // P-UI-21: close panels/palette/strip/dropdowns FIRST (flushes the
    // card-12 text edit + releases the modal chart lock) — otherwise
    // REASON_REMOVE leaves Pnl*/Pal_* ghosts behind, swept only at next attach.
    // P-PERF-15: the teardown budget line says the switch costs ~300 ms and
    // cannot say which of the six owners spent it, so each one is timed here.
    // Reported only when the total blows the budget, like every other ledger.
    uint p15t = p4d;
    uint p15Pnl = 0, p15Menu = 0, p15Htf = 0, p15Save = 0, p15Cleanup = 0, p15Handler = 0;
#ifdef DSTRIP_DIAG
    //--- P-SESS-42 (2026-10-31) — WHO TAKES THE SESSION FAMILY, MEASURED STEP BY STEP.
    //--- «هنوز فیلکر داره و حذف و رسم میشه»: a switch is deinit + init, and five
    //--- different owners run inside this teardown. A number after each one names the
    //--- owner that emptied the chart instead of leaving the next report to guess
    //--- (law: never fix a symptom you have not measured). One walk per step, only on
    //--- a teardown, behind the standing diag define.
    DrawStripDiagEmit("[P-SESS] td start n=" + IntegerToString(SessFamilyCount()));
#endif
    // P-ARCH-03b (2026-10-31) — A UNIT REFUSED AT INIT OWNS NOTHING, SO ITS TEARDOWN
    // DELETES NOTHING.
    //
    // OnInitHandler refuses a SECOND unit on one chart (P-ARCH-03) and states the rule
    // in its own words: "a unit that will not load must not delete a live unit's
    // objects". That rule was enforced on the INIT half — the refusal sits before the
    // first piece of chart work — and forgotten on the EXIT half. MT4 answers a
    // non-INIT_SUCCEEDED OnInit with OnDeinit(REASON_INITFAILED), and the block below
    // then ran as if this instance had drawn the chart.
    //
    // It had drawn nothing. What it deleted belonged to the LIVE unit:
    //   · DrawStripClose()  -> `PnlDrawS_*`, a chart-wide family (no chart id in it)
    //   · DeleteAllIndicatorObjects -> `inpObjectPrefix + "_"`, the level family
    //     (that one lives in OnDeinitHandler and is guarded there)
    //   · SnapshotOpenSurfaces() -> six keys under an EMPTY prefix: junk in the
    //     terminal's GV table for the lifetime of the terminal
    // The menu, the HTF block and the settings block survive only by accident — their
    // names carry a prefix this instance never set, so an empty prefix matches
    // nothing. Accident is not a policy; the whole UI block is skipped instead.
    //
    // The symptom this prevents: «دوباره اندیکاتور رو اضافه کردم و کل سطوح و استریپ
    // رفت» — the survivor's object cache still believes the family exists, so nothing
    // recreates it until a timeframe switch or a restart.
    if(reason != REASON_INITFAILED)
    {
    SnapshotOpenSurfaces();   // P-UI-142: record open panel/tools BEFORE the closes below clear them
    PnlCloseAll();
    p15Pnl = GetTickCount() - p15t; p15t = GetTickCount();
#ifdef DSTRIP_DIAG
    DrawStripDiagEmit("[P-SESS] td panels n=" + IntegerToString(SessFamilyCount()));
#endif
    // P-DRAW-08: the drawing strip's own objects die with the instance — the
    // removal path owns them, so no PnlDrawS_* button survives a REASON_REMOVE
    // (the name was `Biotak_DS_*` in the note that first said this; the objects
    // have been `PnlDrawS_*` since birth — P-DRAW-73, catalogue 24).
    DrawStripClose();
    DeleteMenu();
    p15Menu = GetTickCount() - p15t; p15t = GetTickCount();
#ifdef DSTRIP_DIAG
    DrawStripDiagEmit("[P-SESS] td strip+menu n=" + IntegerToString(SessFamilyCount()));
#endif
    DeleteHTFCandles();
    p15Htf = GetTickCount() - p15t; p15t = GetTickCount();
    SaveBiotakKit();
    p15Save = GetTickCount() - p15t; p15t = GetTickCount();
    CleanupUIStates(reason);
    p15Cleanup = GetTickCount() - p15t; p15t = GetTickCount();
#ifdef DSTRIP_DIAG
    DrawStripDiagEmit("[P-SESS] td ui+htf n=" + IntegerToString(SessFamilyCount()));
#endif
    }
    OnDeinitHandler(reason);
    p15Handler = GetTickCount() - p15t;
#ifdef DSTRIP_DIAG
    DrawStripDiagEmit("[P-SESS] td handler n=" + IntegerToString(SessFamilyCount()));
#endif
    uint p15total = GetTickCount() - p4d;
    P4ReportSlow("OnDeinit reason=" + IntegerToString(reason),
                 p15total, P_P4_INIT_WARN_MS);
    // P-PERF-37: save= was the biggest single item of an ordinary timeframe
    // switch and nothing said WHY. The write shadow's whole promise is that an
    // untouched session costs zero terminal calls and no disk flush, so the pass
    // now reports what it actually did - how many keys it wrote, how many it
    // proved were already on disk, whether the terminal-wide `GlobalVariablesFlush`
    // ran, and the NAMES of the first writers. A number without a cause is what
    // this project refuses to act on; this line is the cause.
    // P-PERF-44: EVERY saver reports now, not only the override pass. The line
    // that carried `save writes=0/106 flushed=0` next to a 125 ms phase was a
    // number without an owner: the palette and UI-state blocks wrote 13 + 6 keys
    // plus a terminal-wide flush that no field of this line could see, and the HTF
    // block wrote 15 more with no guard at all. `flush=` counts the disk copies
    // this teardown actually performed (ONE owner, GVFlushCommit, so 1 is the
    // ceiling however many saver blocks ran).
    if(p15total > P_P4_INIT_WARN_MS)
        _LOG_GATE_W Print("[W][PERF] OnDeinit breakdown: pnl=", (int)p15Pnl, "ms menu=", (int)p15Menu,
              "ms htf=", (int)p15Htf, "ms save=", (int)p15Save, "ms cleanup=", (int)p15Cleanup,
              "ms handler=", (int)p15Handler, "ms | ovr w=", RSSaveWrites(), "/",
              (RSSaveWrites() + RSSaveSkipped()),
              " pal w=", GVLedgerWrites(GV_BLOCK_PALETTE), "/",
              (GVLedgerWrites(GV_BLOCK_PALETTE) + GVLedgerSkipped(GV_BLOCK_PALETTE)),
              " ui w=", GVLedgerWrites(GV_BLOCK_UI), "/",
              (GVLedgerWrites(GV_BLOCK_UI) + GVLedgerSkipped(GV_BLOCK_UI)),
              " htf w=", GVLedgerWrites(GV_BLOCK_HTF), "/",
              (GVLedgerWrites(GV_BLOCK_HTF) + GVLedgerSkipped(GV_BLOCK_HTF)),
              " flush=", GVFlushRuns(),
              " first=", RSSaveNamed(0), ",", RSSaveNamed(1), ",", RSSaveNamed(2),
              // P-PERF-45 evidence: frames that actually ran, over the ticks that
              // ended with the frame still owed (the starvation count). `starved`
              // must read ~0 - a number tracking the frame count means the pump is
              // starving the progress-maker again.
              " | coop frame=", CoopFrameRuns(), "/", (CoopFrameRuns() + CoopFrameStarved()));
}

//+------------------------------------------------------------------+
//| Custom indicator iteration function                              |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &real_volume[],
                const int &spread[])
{
    int result = OnCalculateHandler(rates_total, prev_calculated, time, open, high, low, close, tick_volume, real_volume, spread);
    // --- UI kit: HTF forming-candle live update + new-bar redraw ---
    RefreshKitOnBar();
    return result;
}

//+------------------------------------------------------------------+
//| ChartEvent function                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
  // P-PERF-04: name the phase behind an interaction hitch (indicator half vs
  // menu/panel half). Logs only when the pair blows the 40 ms budget.
  // P-PERF-34: scope the frame deferral to this window. A forced frame inside
  // an event is SCHEDULED, never executed - see the EventHandlers note. Setting
  // the flag here (not in the handlers) is what makes the guarantee hold for
  // every path they call, including ones added later.
  g_inChartEvent = true;
  uint p4t = GetTickCount();
  OnChartEventHandler(id,lparam,dparam,sparam);
  uint p4a = GetTickCount() - p4t;
  p4t = GetTickCount();
  // P-UI-114: the strip opens on a LEFT hold inside DrawStripOnEvent below.
  // P-COLD-18 (both trees): while the LEG owns the move stream, the other
  // two move owners stand down (measured on MT5: strip avg 5.3ms/max 264 and
  // ui spikes 190ms inside leg drags whose own handler averages 4.3ms).
  // Evaluated AFTER OnChartEventHandler so a release settles first.
  const bool legOwnsMove = (id == CHARTEVENT_MOUSE_MOVE && LegMeasureViewOwned());
  // --- Circular menu / settings panels / palette ---
  if(!legOwnsMove) HandleUIChartEvent(id,lparam,dparam,sparam);
  // P-DRAW-08: the drawing strip's own buttons and its dismiss clicks. Its own
  // owner, its own objects — it shares no state with the panels.
  if(!legOwnsMove) DrawStripOnEvent(id,lparam,dparam,sparam);
  // P-PAL-19 (2026-10-02) — THE ONE BRIDGE. DrawStrip is include 99 and the panels
  // are 124, and MQL4 needs a definition before its use, so the strip cannot call
  // `PalOpenDraw` itself: it leaves a REQUEST (DrawStripPalAsk) and this line — the
  // first place in the program that sees BOTH sides — performs the open. One
  // direction, one place, no forward declaration, and the strip has no knowledge of
  // the palette's existence beyond this handshake.
  int palAsk = DrawStripPalAsked();
  if(palAsk >= 0) PalOpenDraw(DrawStripPlateX(), DrawStripPlateY(), DrawStripPlateW());
  // P-ANCHOR-LAST-MOVE (2026-10-22) — the strip's SECOND one-way bridge, same shape
  // as the line above. The anchor seat changes an ATR the label/level/plan pass
  // reads, and `RefreshDisplay` (BiotakKit, include 128) is the ONE dispatcher every
  // card press uses — unreachable from the strip (include 99). The press leaves a
  // request; this is the first place that sees both sides, so it performs it. One
  // press → one full pass in the SAME event; a still frame leaves the request empty
  // and pays nothing.
  int dsAsk = DrawStripRefreshTake();
  if(dsAsk > 0) RefreshDisplay(REFRESH_ALL);
  // P-PAL-20 (2026-10-02) — THE LEDGER, REWRITTEN WHOLE, EVERY EVENT, AND WRITTEN
  // LAST. This is the same bridge's second direction and it exists for one reason: a
  // colour pick is a release on TWO channels, `HandleUIChartEvent` serves the palette
  // first (above), and then the strip asks `DrawStripPointInside` about the release
  // PIXEL — a pixel on the popup, not on the plate — read false and closed the whole
  // strip (DrawStrip_Router:1113). The strip owns that popup, so its pixels are its
  // pixels. The strip cannot see `g_PalX/PalW()`; these lines are the only place that
  // can, and LAST is the whole discipline: the ledger answers for the chart as the
  // event LEFT it, so a popup closed above is already out of it.
  //
  // P-PAL-19f — AND THE REPAINT IS SPENT HERE, ONCE, AFTER the popup's route. The
  // apply owns a flag and nobody repaints from inside a gesture it does not own
  // (P-PERF-34's law, the same sentence the owed-frame comment below is built on).
  // P-PERF-175: the last flushed witness before the freeze was PALAPPLY -> one
  // MOUSE_MOVE -> nothing. This bare repaint sat INSIDE OnChartEvent and outside
  // the pacer, so one colour pick bought a ~1 s frame on the interface thread.
  if(DrawStripPalRepaintTake()) { DrawStripPaint(); ThrottledChartRedraw(true); }
  // P-PAL-19e — AND THE PALETTE CLOSES WITH ITS PARENT. A colour popup opened by
  // the STRIP belongs to the strip: when the strip goes (close, kind switch, deinit)
  // the popup must go with it, or it stays on the chart as a floater nobody owns
  // («همراه والدش بسته بشه»). One direction, same bridge.
  if(!DrawStripPalParentLive() && PalKindIsDrawing(g_PalKind)) PalClose();
  DrawStripSurfaceClear();
  if(g_PalOpen && PalKindIsDrawing(g_PalKind) && DrawStripPalTargetLive())
     DrawStripSurfacePublish(g_PalX, g_PalY, PalW(), PalH());
  uint p4b = GetTickCount() - p4t;
  g_inChartEvent = false;  // P-PERF-40: A USER ACTION SETTLES THE FRAME IT OWED — IN THE SAME EVENT.
  //
  // P-PERF-34 made a forced frame inside an event SCHEDULED instead of executed,
  // because the body it measured was 531 ms of rebuild and it froze the press
  // that asked for it. The edit was then left owed to the 250 ms timer, and the
  // live log measured what that costs:
  //
  //   [W][PERF] owed frame (chart-event) waited=46..266ms body=0ms stage=0 clear=0
  //
  // `waited` is the whole story — a press was answered between 0 and 266 ms
  // later, uniformly up to the timer's cadence — and `body=0ms` is worse than it
  // looks: by the time the timer ran the frame there was nothing left to draw,
  // because the discrete path had already repainted the OLD picture. So the
  // switch was acknowledged by a repaint that changed nothing and the real frame
  // arrived up to a quarter second afterwards. That is the "فسفس".
  //
  // The pump is the single owner of "run owed work": cheap sweeps first, the
  // frame on the leftover slice, budget-bounded (COOP_BUDGET_MS) so this cannot
  // become an unbounded in-event stall, and single-flight so three fast presses
  // are one frame. It runs the frame with force_redraw = FALSE, which is exactly
  // what keeps RedrawAllObjects' event guard meaningful — the guard still
  // protects every event-path caller that does NOT pump, and this is the one
  // place that has explicitly earned the pass.
  //
  // Cost when nothing is owed: four flag reads and a couple of GetTickCount.
  // It is therefore correct to call it on EVERY event, not just the discrete
  // ones — and that is deliberate, because the entry point is the only place that
  // covers the paths inside both handlers (and the ones added later).
  p4t = GetTickCount();
  CoopPump();
  uint p4c = GetTickCount() - p4t;
  // P-UI-40: AND THE PANEL FOLLOWS WHAT IT DOES NOT OWN.
  //
  // A hotkey changes state that an OPEN card displays, but the hotkeys live in
  // EventHandlers and the panel in a later file, so they cannot repaint it — the
  // rows read the live value, the switch IMAGE is a bitmap only a paint pass
  // replaces. Draining the request HERE (same event) means a key press and the
  // panel switch it drives land together; RefreshKitOnBar drains it too, as the
  // net for any path that does not pass through this tail.
  //
  // `panels=` is in the budget check for the same reason `settle=` is: a sync
  // that hides its cost would be the defect this cycle is fixing, one level up.
  p4t = GetTickCount();
  UISyncDrain();
  uint p4e = GetTickCount() - p4t;
  // P-PERF-26: the NAME next to the id - a ledger nobody can read without
  // recalling which number means what is how id=1 (OBJECT_CLICK) got filed as a
  // cursor-move for two cycles.
  // P-PERF-40: `settle=` is the frame this event drained, and it is IN the budget
  // check on purpose — a drain that hides its own cost from the ledger would be
  // the same defect this cycle is fixing, one level up.
   // P-PERF-50: the ledger message is ~15 string ops (P4EventName + six
   // IntegerToString + concatenations) and P4ReportSlow no-ops under budget —
   // so building it on EVERY event (a MOUSE_MOVE storm is hundreds/sec) was
   // pure garbage for the same silence. The total is hoisted first and the
   // message is built only when it will actually print: identical log lines,
   // zero steady-state strings. Same gate in the Lite entry.
   uint p4tot = p4a + p4b + p4c + p4e;
   if(p4tot >= P_P4_EVENT_WARN_MS)
      P4ReportSlow("chart event " + P4EventName(id) + "(id=" + IntegerToString(id) + ") [indicator=" +
               P4MsTag(p4a) + " ui=" + P4MsTag(p4b) + " settle=" + P4MsTag(p4c) +
               " panels=" + P4MsTag(p4e) + "]",
               p4tot, P_P4_EVENT_WARN_MS);
}

//+------------------------------------------------------------------+
//| Timer function - periodic housekeeping                           |
//+------------------------------------------------------------------+
void OnTimer()
{
    // P-COLD-17 (both trees): while a gesture owns the move stream, the
    // deferrable timer nets (caption heal, HTF card cull) stand down - their
    // 250 ms bodies queue the hand's moves behind them (measured on MT5:
    // [TMRP] tot=129ms mid-drag while the leg handler itself averages 5-8ms).
    // CoopPump stays (budget-sliced by design). First timer after the
    // release pays everything owed.
    const bool gestureLive = (LegMeasureViewOwned() || g_DragOwner != DRAG_NONE ||
                              g_PnlDragItem >= 0 || g_OrbDragging);
    // P-UI-113-OFF (2026-09-23): no fast window — every tick is housekeeping.

    // P-TH3-REC-04 (2026-10-05): age out the recorder's one-second receipt. The
    // label is painted inside the M press and the DELETE is owed here, because
    // MT4 paints when the event handler returns — a Sleep in the press froze the
    // terminal for a second and showed nothing. One comparison per 250 ms, and
    // the first line of the function so a still chart settles the label.
    TH3RecorderFlashTick();

    // P-BK-124b (2026-10-27): and the knot capture's receipt. `K` writes a folder and paints
    // a label; the pump that ages the label out rides the TICKS, so a market that stops
    // ticking (a weekend, a dead symbol) kept the receipt on the chart for ever. The delete is
    // owed HERE for the same reason the line above exists (P-TH3-REC-04): the timer is the one
    // clock already running when nothing else is. One int compare while no receipt is armed.
    BaseKnotShotFlashTick();

    // P-PERF-16: the 250 ms safety refresh behind the cached UI metrics. Resizing
    // the chart also fires a chart-change event (which invalidates immediately);
    // this line covers a missed notification and costs two terminal reads per
    // quarter second instead of two per hit-test item.
    CircUIMetricsInvalidate();

    // P-UI-140: and the orb's and the chip's PLACES are re-derived from their
    // fractions on the same pass, so a window that comes back a different size
    // (a terminal restart is the report) puts both surfaces in the same relative
    // spot instead of clamping them somewhere else. Two compares when nothing
    // changed; the work runs only when the box really is a different box. The
    // CHART_CHANGE branch calls the same function first, so this line is the
    // safety net behind a missed notification — the exact shape of the line above.
    CircHomesRefresh();
    // P-COLD-12 (both trees): the panel/palette reclamps ride the same
    // safety net - their only call sites were the CHART_CHANGE branch, so a
    // panel restored against the 1920 fallback at a cold attach (box still
    // 0) stayed off-chart if the window mapped without a further event.
    // Both answer false without a write when nothing is open or unmoved.
    if(PnlClampOpenPanel()) ChartRedraw();
    if(PalReclampOpen()) ChartRedraw();

    // FIX: If indicator is not yet fully initialized (e.g. waiting for history),
    // retry drawing periodically even without new ticks.
    // P-PERF-06: a staged post-wipe rebuild (attach / TF switch / topology
    // toggle) also advances here, so a tick-less chart still settles in ~1 s.
    // P-PERF-35: the coop pump owns the timer's heavy work. The sweep jobs are
    // OWED here - once per timer, exactly the cadence they had - and drained by
    // the pump under a millisecond slice, cheap jobs first and the owed frame
    // last. A job can therefore be delayed by the slice, but no job can hold the
    // terminal for its whole run, and the frame still advances on a tick-less
    // chart (the pump treats "rebuild in flight" as owed by definition).
    CoopOwe(COOP_JOB_OBJ_CLEANUP);
    CoopOwe(COOP_JOB_LABEL_EXPIRY);
    CoopOwe(COOP_JOB_STATUS_TEXT);
    CoopPump();

    // P-PERF-174: a repaint that a heavy chart deferred (Util_A's pace) is OWED to
    // this beat. One compare when nothing is owed; the paint lands here, never in the
    // event handler that asked for it, so the pointer queue can drain.
    RepaintOwedSpend();

    // --- UI kit: HTF forming candle + new-bar redraw + chart-lock watchdog ---
    // (P-UI-40's UISyncDrain rides inside RefreshKitOnBar — one drain owner.)
    RefreshKitOnBar();
    ChartScrollReconcile();

    // P-LM-09: the leg meter's readout is a 4-second VISITOR, and this is its clock.
    // It belongs here and not in OnCalculate: a plate must expire on a chart that has
    // not ticked (a weekend, a dead symbol) exactly as on a busy one, and the timer is
    // the only thing already running when the market is asleep. The sweep is one
    // comparison while the tool has no measurement on the chart, and one bool per
    // measurement while it has; the four deletes of an expiry happen exactly once.
    // (P-LM-10's drag channel retired here with the native drag itself: P-LM-11's
    // edit owner moves the family in the mouse event, so there is nothing left
    // for a timer to chase.)
    LegMeasureExpireSweep();

    // P-LM-16b: the handles' third riding channel — the net under MOUSE_MOVE
    // (drag-pans) and CHART_CHANGE (wheel, keys, auto-scroll). Guarded writes:
    // a chart that has not moved costs one loop of reads and no ObjectSet*.
    LegMeasureRideChart();

    // P-UI-100 (2026-09-22): the selection net of the two hand-set lines — the
    // one owner that does not depend on any event reaching us. A selection that
    // outlived the gesture that made it is what lets MT4 drag the custom price
    // line (and the whole ladder derived from its price) along with somebody
    // else's fib or box («وقتی فیو یا باکس از همون محل میکشم کاستوم پرایس
    // جابجا میشه»). The 250 ms clock is the net under the layers whose events
    // are consumed whole (the box tool's draw session); the gesture starts
    // themselves clear it in their own event, so this is a floor, not the path.
    // Cost: one probe while the button is down, then three guarded reads.
    HandLinesSelectionNet();

    // P-TH3-INFO-11 (2026-09-22): the caption heal net - the active family's
    // one question every 250 ms (reads-only while healthy; one TH3CAP line
    // per action). Full entry only: Lite owns no caption UI (P-BUILD-01).
    if(!gestureLive) TH3InfoCaptionHeal();   // P-COLD-17: deferred during a gesture
    // P-TH3-LEG-01c: no TH3LegRide — the leg's rings ride LegMeasureRideChart
    // above through the registry (foreign entries included).

    // P-UI-98r: the net under the card-cull's event hooks (open/close/drag/
    // draw) - zoom, resize and forming-candle drift converge here within one
    // tick of the 250 ms clock. Closed / HTF-off / nothing drawn: three bool
    // reads and out.
    if(!gestureLive) HTFCardCullRefresh();   // P-COLD-17: deferred during a gesture

    // P-TH3-PB-DRAG-LOCK (2026-09-22): the band's drag heartbeat - a stuck
    // terminal or an off-chart release leaves OBJECT_DRAG silent, and the
    // button-up MOUSE_MOVE never arrives; the 1.5 s idle here is the only
    // heal that does not need the terminal to cooperate.
    TH3BaseBandDragHeartbeat();
    TH3PointDragHeartbeat();   // P-TH3-DRAG-01: a marker drag whose release never arrived

    // NOTE (2026-09-23, P-DRAW-18): `WindowPriceMax()/Min()` answer 0/0 during
    // OnInit - the chart window is not mapped yet (`run hi=0.00000 lo=0.00000` in
    // the terminal's log) - while a timer tick ~1 s later reads the real range
    // (`window hi=4410.70000 lo=4230.80000` on XAUUSD,H1). Anything needing the
    // visible window belongs HERE, never in OnInitHandler.
}
