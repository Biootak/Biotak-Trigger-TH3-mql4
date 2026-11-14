// RepaintPace.mqh — the ONE owner of "ask the terminal to paint" (P-PERF-174,
// 2026-11-06). Split out of Util_A.mqh by owner (contract §7: the file's size
// ceiling is 1500 lines, and this rule is a pacing law, not a utility).
#ifndef BIOTAK_REPAINT_PACE_MQH
#define BIOTAK_REPAINT_PACE_MQH

//+------------------------------------------------------------------+
//| Throttled ChartRedraw() to prevent excessive CPU usage           |
//| GOLD FIX: Prevents rapid ChartRedraw calls in OnChartEvent      |
//+------------------------------------------------------------------+
//--- P-PERF-174 — THE REPAINT IS PACED BY THE FRAME IT MEASURED, AND A *FORCED*
//--- PAINT IS NOT EXEMPT.
//---
//--- MEASURED, live journal `MQL4\Logs\20261105.log` (EURUSD,H1, 1,458 objects):
//---   [drawstrip] DELPAINT obj="THStress_Box_B" ms=1047      one ChartRedraw()
//---   [W][PERF] chart event CHART_CHANGE(id=9) [indicator=2047 ...] took 2047ms
//---   [P-KEY] T settled on=1 ms=4438                         one press
//--- The old shape was a 100 ms TICK throttle plus a `forceRedraw` branch that
//--- painted unconditionally. On a chart whose paint costs 1,015 ms that is ten
//--- SECONDS of paint owed per second of events: the queue never drains, Windows
//--- paints the title bar white and the user reports «هنگ کرد». The 2047 ms event
//--- is exactly two forced paints, and the 4438 ms press is four.
//---
//--- The rule is the one this project already wrote for the chase frame (P-PERF-173,
//--- Util_A.mqh): pace by what the frame COST, never by a constant. The floor stays
//--- CHART_REDRAW_THROTTLE_MS, so a cheap chart (a frame of a few ms) behaves exactly
//--- as it did — 10 frames a second, invisible to a hand. An expensive one backs off
//--- to a pace its own frame proved it can afford (1,015 ms frame -> one paint every
//--- 2,030 ms) and stays at about half load instead of permanently behind.
//---
//--- A forced paint that lands inside that window is NOT dropped: it is OWED
//--- (`s_repaintOwedMs`) and spent by the 250 ms timer (`RepaintOwedSpend`, called
//--- from OnTimer), so the feedback of a discrete action still lands — at most one
//--- timer beat later — instead of being lost, which is the defect P-PERF-24 fixed.
static uint s_repaintCostMs = 0;    // what the last ChartRedraw() cost
static uint s_repaintOwedMs = 0;    // a paint that was deferred (0 = none owed)

uint RepaintPaceMs()
{
    uint pace = s_repaintCostMs * CHASE_FRAME_DUTY;
    if(pace < CHART_REDRAW_THROTTLE_MS) pace = CHART_REDRAW_THROTTLE_MS;
    return pace;
}

void ThrottledChartRedraw(bool forceRedraw = false) {
    uint nowMs = GetTickCount();
    if(!forceRedraw && IsIndicatorHidden()) return;
    //--- a wrap (`nowMs < g_lastChartRedrawTime`) must never silence a paint
    bool due = (g_lastChartRedrawTime == 0 ||
                nowMs < g_lastChartRedrawTime ||
                nowMs - g_lastChartRedrawTime >= RepaintPaceMs());
    if(!due) { s_repaintOwedMs = nowMs; return; }
    s_repaintOwedMs = 0;
    uint t0 = GetTickCount();
    ChartRedraw();
    s_repaintCostMs = GetTickCount() - t0;
    g_lastChartRedrawTime = GetTickCount();
}

//--- P-PERF-175 — AN OWNER THAT PAYS ITS OWN FRAME STILL OWES THE PACER AN ASK.
//--- MEASURED, `MQL4\Logs\20261105.log` (EURUSD,H1, 1,458 objects):
//---   22:15:59 .. 22:16:11  six OBJ_DELETE events, `ui=1016..1047 ms` EACH
//---   [drawstrip] DELPAINT obj="THStress_Box_B" ms=1047
//--- and the last flushed witness before the freeze (`biotak_diag_XAUUSD_*.txt`):
//---   [drawstrip] PALAPPLY live=1 obj="Rectangle 20709" ...
//---   [gest] id=10 t=3655500 ...          <- nothing ever follows this line
//--- Those two owners (the delete burst and the drag/change flush) MEASURE the
//--- paint they pay, so they cannot be rewritten into ThrottledChartRedraw without
//--- losing their witness; the palette bridge was a third bare `ChartRedraw()`
//--- INSIDE OnChartEvent. All three sat outside P-PERF-174's owner: a 1 s frame
//--- per delete and a 1 s frame inside a mouse event are the hang the user still
//--- saw. They now ASK the one pacer before paying and REPORT the price after it,
//--- so every later ask (including ThrottledChartRedraw's) inherits the same pace.
//--- A refused ask is not lost: it is OWED, and the 250 ms pump spends it.
bool RepaintPaceAllow()
{
    uint now = GetTickCount();
    bool due = (g_lastChartRedrawTime == 0 ||
                now < g_lastChartRedrawTime ||
                now - g_lastChartRedrawTime >= RepaintPaceMs());
    if(!due) s_repaintOwedMs = now;
    return due;
}

void RepaintPacePaid(const uint costMs)
{
    s_repaintCostMs = costMs;
    g_lastChartRedrawTime = GetTickCount();
    s_repaintOwedMs = 0;    // this frame flushed every pending object change
}

//--- the pump's half of the pair above: spend a paint that was deferred, as soon as
//--- the frame the chart just paid for allows it. One compare when nothing is owed.
void RepaintOwedSpend()
{
    if(s_repaintOwedMs == 0) return;
    if(IsIndicatorHidden()) { s_repaintOwedMs = 0; return; }
    uint nowMs = GetTickCount();
    if(g_lastChartRedrawTime != 0 && nowMs >= g_lastChartRedrawTime &&
       nowMs - g_lastChartRedrawTime < RepaintPaceMs()) return;
    s_repaintOwedMs = 0;
    uint t0 = GetTickCount();
    ChartRedraw();
    s_repaintCostMs = GetTickCount() - t0;
    g_lastChartRedrawTime = GetTickCount();
}

//--- P-PERF-177 (2026-11-06) — THE PACER OWNS *EVERY* FRAME, NOT JUST THE ONES
//--- IT WAS ASKED TO OWN.
//---
//--- MEASURED, live `MQL4\Logs\20261106.log` (XAUUSD,M15, 1,280..1,458 objects):
//---   the journal stops at 02:02:27.770 (its RAM buffer is never flushed once
//---   the interface thread stops draining), while the per-line FileFlush'ed
//---   `biotak_diag_XAUUSD_*.txt` keeps writing until 02:07:20.541 and ends on
//---     [drawstrip] PALAPPLY live=1 obj="Rectangle 31909" ...
//---   process 12600: Responding=False on 0/10 samples over 20 s, one thread
//---   Running at 100% CPU. That is the SAME hang the user reported again after
//---   P-PERF-174 / 175 / 176 — three targeted fixes, three new paths.
//---
//--- WHY THE TARGETED FIXES COULD NEVER FINISH: a census of the working tree
//--- found **138 bare `ChartRedraw()` calls** in menu/ring/tap/panel/strip/tool
//--- files. P-PERF-175 paced three measured owners and P-PERF-176 paced two
//--- more, but `DrawStripPaint()` itself still ends in `if(dirty) ChartRedraw()`
//--- — the exact function the PALAPPLY bridge calls — and `CircHealRingStep()`
//--- paints one bare frame per healed seat on the PER-TICK path. Each of the
//--- remaining ~133 calls is another ~1 s unpaced frame waiting for a gesture.
//--- Fixing them one hang at a time is not a fix.
//---
//--- THE RULE: from this line on, a bare `ChartRedraw()` is TEXTUALLY the pacer.
//--- Every later include (all of DrawStrip, BiotakMenu, BiotakPanels, the
//--- EventHandlers and the stress harness — see the entries' include order:
//--- UtilityFunctions is include 46/50, everything UI-facing comes after) asks
//--- `ThrottledChartRedraw(true)` instead of buying its own frame. A refused ask
//--- is OWED and spent by the 250 ms pump (`RepaintOwedSpend`), so the user's
//--- action still lands at most one timer beat later. Nothing is dropped.
//---
//--- This define MUST stay BELOW the two real `ChartRedraw()` bodies above
//--- (`ThrottledChartRedraw` and `RepaintOwedSpend`); preprocessor expansion is
//--- sequential, so those two are still the built-in and cannot recurse. The
//--- P-PERF-177 regression gate asserts that order, and asserts no OTHER header
//--- defines this macro. `ChartRedraw(0)` (Biotak_CanvasProbe.mq4, a standalone
//--- probe with no includes) does not match a zero-argument macro and is left
//--- to the built-in, which is correct for that harness.
//---
//--- The measured owners in DrawStrip_Router.mqh (DELPAINT / EVTPAINT) keep
//--- their own cost witness: they already ask `RepaintPaceAllow()`, and their
//--- `RepaintPacePaid(evpMs/delMs)` re-stamps the shared clock after this call.
#define ChartRedraw() ThrottledChartRedraw(true)

#endif // BIOTAK_REPAINT_PACE_MQH
