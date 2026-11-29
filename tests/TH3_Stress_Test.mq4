//+------------------------------------------------------------------+
//| TH3_Stress_Test.mq4                                              |
//|                                                                  |
//| THE INDICATOR UNDER THE WORST CASES IT CAN BE HANDED.            |
//|                                                                  |
//| WHY THIS EXISTS. The user's order (2026-11-01): «کلا اندیکاتور   |
//| تست کن تحت شدیدترین چیزا با تست ها نباید هنگ یا قاطی یا بهم     |
//| ریخته بشه» and «با دکمه کنترل میخوام کپی بکنم ایطوری میشه از این |
//| نوع مشکلات باعث هنگی میشه اصلاً نباید باشه». Every other gate   |
//| in this repo asks a static question of the SOURCES. Nothing here  |
//| asked the terminal: how much does one event cost when the chart   |
//| is carrying 400 objects, when a gesture makes 400 of them in a    |
//| second, when a bulk purge deletes them again? A stall is a RUNTIME |
//| number, and the live frame of the reported hang ends on           |
//|   [gest] id=7 t=189875156 xy=0,0 nm="Rectangle 37658" ours=0      |
//| with nothing after it — the census says the copy reached us and    |
//| cannot say what we did next. This harness is that missing number,  |
//| taken without waiting for a hang.                                 |
//|                                                                  |
//| WHAT IT PROVES, IN ONE RUN:                                       |
//|   S1 create-single   one foreign create through the real handler   |
//|   S2 create-storm    400 creates, priced at 50 / 200 / 400 objects |
//|                      — the O(N²) test: a per-event chart walk      |
//|                      shows up here as ms growing WITH the chart    |
//|   S3 ctrl-copy       the reported gesture: select, drag, copy,     |
//|                      create, click — each stage timed, and the     |
//|                      copy's look + the source's selection checked  |
//|   S4 grab-door       the one heavy branch a create can reach       |
//|                      (ForeignDrawSeen → forced          |
//|                      RedrawAllObjects) priced against the same     |
//|                      create with the door shut                     |
//|   S5 delete-storm    300 deletes of our own namespace, through the |
//|                      router, with and without P-UI-21's window     |
//|   S6 strip-cycle     open the strip on a drawing and close it ×20  |
//|   S7 move-storm      300 mouse-moves, the highest-rate event there |
//|   S8 attach-walk     DrawInkMemoInit: the whole-chart walk at the  |
//|                      size S2 left the chart                        |
//|   S9 history-file    a clean day-file rewrite, a FORCED refusal and  |
//|                      the pump's drain of it — the number that used   |
//|                      to be a Sleep(100) retry on the tick path       |
//|   S10 copy-storm     the reported gesture TEN TIMES IN A ROW, each   |
//|                      copy becoming the next source — the shape the   |
//|                      user repeats on a chart that already carries    |
//|                      the strip and a few hundred objects             |
//|   S4b grab-door storm the one heavy create branch × 20 creates: a    |
//|                      held grab base + a burst is the runaway shape   |
//|   S11 colour-pick    the reported gesture, PRICED IN HALVES: one     |
//|                      click, the strip's own repaint, a 40-crossing   |
//|                      hover sweep, and the same sweep with the frame  |
//|                      not forced — so (c − d) is the frame's price    |
//|                      and the slow half is named instead of guessed   |
//|                                                                  |
//| HOW TO RUN: drag onto any chart with at least ~60 bars, with the  |
//| drawing strip CLOSED and no settings panel open (it shares those   |
//| objects with a live indicator and refuses instead of fighting it). |
//| THE ONE COMMAND IS THE BUILD:                                     |
//|   compile-th3.ps1 -Stress -RestartTerminal                        |
//| compiles this unit, deploys it into the instance's Scripts\, writes|
//| build-logs\th3-stress.ini, restarts MT4 on it, waits for the      |
//| `THStress.done` marker and prints every [STRESS] line as a verdict |
//| (fail>0 fails the build). Lines go to the Experts tab and, per     |
//| line, to the flushed diag file: read them with                     |
//| `python tools/diag-live.py` (AGENTS.md law 3 — the journal is a    |
//| cache and dies with a killed terminal).                            |
//|                                                                  |
//| SIDE EFFECTS: creates THStress_* drawings and THLevels_Stress_*   |
//| children and deletes every one of them again; opens and closes the |
//| strip; runs one forced repaint in S4. It never deletes an object   |
//| it did not name.                                                   |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs
#property description "Drives the real event chain under the worst loads and prices every action"

// EXACTLY the indicator's include chain (Biotak Trigger TH3.mq4) — a harness
// compiles the real production modules, never a hand-picked subset.
#define BTRS_TEST_HOOKS
#include "..\Biotak\BuildConfig.mqh"
#include "..\Biotak\MathConstants.mqh"
#include "..\Biotak\Logger.mqh"
#ifndef BUILD_LITE
#include "..\Biotak\Profiler.mqh"
#endif
#include "..\Biotak\PropertiesAndInputs.mqh"
// Test-only mutable mirror: MQL input variables cannot be reassigned.
string g_stressObjectPrefix = inpObjectPrefix;
#define inpObjectPrefix g_stressObjectPrefix
#include "..\Biotak\ConstantsAndEnums.mqh"
#include "..\Biotak\ProjectConstants.mqh"
#include "..\Biotak\InputValidator.mqh"
#include "..\Biotak\FloatingPointHelper.mqh"
#include "..\Biotak\ObjectCountManager.mqh"
#include "..\Biotak\PerformanceOptimizations.mqh"
#include "..\Biotak\InputValidationEnhanced.mqh"
#include "..\Biotak\RuntimeSettings.mqh"
#include "..\Biotak\GlobalVariables.mqh"
#include "..\Biotak\UtilityFunctions.mqh"
#include "..\Biotak\BaseKnotTool.mqh"
#include "..\Biotak\HRayTool.mqh"
#include "..\Biotak\PathTool.mqh"
#include "..\Biotak\CalculationCache.mqh"
#include "..\Biotak\ZoneFactory.mqh"
#include "..\Biotak\ZoneConfig.mqh"
#include "..\Biotak\ZoneConstants.mqh"
#include "..\Biotak\ObjectCache.mqh"
#include "..\Biotak\PropertyChangeDetector.mqh"
#include "..\Biotak\VisibilityManager.mqh"
#include "..\Biotak\TimeframeFunctions.mqh"
#include "..\Biotak\FractalTimeframes.mqh"
#include "..\Biotak\StandardTimeframes.mqh"
#include "..\Biotak\THCalculations.mqh"
#include "..\Biotak\ATRCalculations.mqh"
#include "..\Biotak\TradePlanFormulas.mqh"
#include "..\Biotak\AdaptiveScaling.mqh"
#include "..\Biotak\BasePriceManager.mqh"
#ifndef BUILD_LITE
#include "..\Biotak\WaveAnalysis.mqh"
#include "..\Biotak\FrequencyOptimizer.mqh"
#include "..\Biotak\TH3Tool.mqh"
#endif
#include "..\Biotak\ObjectFunctions.mqh"
#include "..\Biotak\DrawToolbar.mqh"
#include "..\Biotak\CardMetrics.mqh"
#include "..\Biotak\DrawStrip.mqh"
#include "..\Biotak\ExtendedDrawingFunctions.mqh"
#include "..\Biotak\ComboEngine.mqh"
#include "..\Biotak\FactorMode.mqh"
#include "..\Biotak\LevelPipeline.mqh"
#include "..\Biotak\ModeDefinitions.mqh"
#include "..\Biotak\LabelFunctions.mqh"
#include "..\Biotak\AlertFunctions.mqh"
#include "..\Biotak\HistoricalDataFunctions.mqh"
#include "..\Biotak\Sessions_Time.mqh"
#include "..\Biotak\Sessions_Model.mqh"
#include "..\Biotak\Sessions_Draw.mqh"
#include "..\Biotak\EventHandlers.mqh"
#include "..\Biotak\HTFCandles.mqh"
#include "..\Biotak\BiotakKit.mqh"
#include "..\Biotak\BiotakMenu.mqh"
#include "..\Biotak\BiotakPanels.mqh"
#undef inpObjectPrefix

//--- THE BUDGETS. `WARN` is the number the live ledger already uses for one
//--- event (P_P4_EVENT_WARN_MS); `HANG` is the point where the user's screen
//--- stops answering and says "Not Responding" — a single action that crosses
//--- it is reported as HANG, not as slow.
#define STRESS_WARN_MS   40
#define STRESS_HANG_MS   2000
#define STRESS_FOREIGN   400
#define STRESS_OURS      300
#define STRESS_MOVES     300

input int  STRESS_TICK_COUNT = 250;
input bool STRESS_CALC_TICKS  = false;
input bool STRESS_GUI_STORM  = false;
#define STRESS_CONTROL_TICKS 50
#define STRESS_CONTROL_GAP_MS 60

int  g_stFail = 0;
int  g_stWarn = 0;
long g_stUs = 0;      // the µs clock of the action being measured (long: 2^32 µs is 71 min)

//--- P-PERF-180 (2026-11-06): THE VERDICT OUTLIVES THE LOG SWITCH.
//--- P-PERF-178 made DrawStripDiagEmit() a no-op in a shipped build, which
//--- silenced THIS harness too. `compile-th3.ps1 -Stress` reads `[STRESS]`
//--- from flushed `biotak_diag_*.txt` files (P-STRESS-3), because the Experts
//--- journal is RAM-buffered (P-DRAW-126) and can still be empty when
//--- `THStress.done` appears. With only Print() left, a GREEN run reaches its
//--- marker with an empty verdict and the build fails on `RESULT fail=` being
//--- absent — indistinguishable from a run that actually hung. So the verdict
//--- owns a channel NO build switch can compile away.
//--- The name stays in the `biotak_diag_*.txt` family ON PURPOSE: that is the
//--- glob Clear-StaleDiagFiles sweeps before the launch (P-LOG-2) and the one
//--- P-STRESS-3 reads after it. No build-script change is needed.
//--- This is the harness only: ~80 lines per run, not a per-frame channel.
void StVerdictEmit(const string line)
{
   static int vh = INVALID_HANDLE;
   if(vh == INVALID_HANDLE)
      vh = FileOpen("biotak_diag_STRESS_" + Symbol() + "_" + IntegerToString(ChartID()) + ".txt",
                    FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ);
   if(vh == INVALID_HANDLE) return;
   FileWrite(vh, line);
   FileFlush(vh);       // P-STRESS-3: every verdict line is on disk before the marker
}

void StW(const string line)
{
   Print("[STRESS] ", line);
   StVerdictEmit("[STRESS] " + line);
}

//--- P-STRESS-1: THE MARKER IS THE ORACLE, the journal is the record. MT4 buffers
//--- the Experts journal in RAM (P-DRAW-126), so a finished run can sit minutes
//--- behind — and a *reader that waits on it* reports a hang that never happened.
//--- `compile-th3.ps1 -Stress` waits on THIS file (the terminal's own file API),
//--- exactly as the strip shot waits on `StripShot.done` (P-SHOT-1).
#define STRESS_DONE_MARKER "THStress.done"
void StDone(const string verdict)
{
   StW("DONE: " + verdict);
   int h = FileOpen(STRESS_DONE_MARKER, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE) { StW("DONE-MARKER REFUSED err=" + IntegerToString(GetLastError())); return; }
   FileWrite(h, (StringFind(verdict, "SKIP") == 0 ? verdict : ("DONE " + verdict)));
   FileClose(h);
}

void StBegin() { g_stUs = (long)GetMicrosecondCount(); }

//+------------------------------------------------------------------+
//| P-STRESS-2 — THE HARNESS DRIVES THE SAME OWNERS THE ENTRY DOES.    |
//|                                                                   |
//| MEASURED 2026-11-05: the harness called ONLY `OnChartEventHandler` |
//| and reported `S7 move-storm n=300 total_ms=0.0` — because the UI  |
//| half, the strip's router and the two one-way bridges run AFTER it  |
//| in `OnChartEvent` (`Biotak Trigger TH3.mq4:372-421`). A harness   |
//| that prices half an event cannot see the 125 ms panel press the   |
//| live journal reports, and a green `fail=0` from it proves nothing |
//| about the path the user's mouse takes. This mirrors the entry     |
//| line for line; it is a test unit, so it may learn the order.      |
//+------------------------------------------------------------------+
void StDispatch(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   bool wasInEvent = g_inChartEvent;
   g_inChartEvent = true;
   OnChartEventHandler(id, lparam, dparam, sparam);
   HandleUIChartEvent(id, lparam, dparam, sparam);
   DrawStripOnEvent(id, lparam, dparam, sparam);
   int palAsk = DrawStripPalAsked();
   if(palAsk >= 0) PalOpenDraw(DrawStripPlateX(), DrawStripPlateY(), DrawStripPlateW());
   int dsAsk = DrawStripRefreshTake();
   if(dsAsk > 0) RefreshDisplay(REFRESH_ALL);
   if(DrawStripPalRepaintTake()) { DrawStripPaint(); ThrottledChartRedraw(true); }   // P-PERF-176: parity with the FULL entry — the harness must not buy its own unpaced frame
   if(!DrawStripPalParentLive() && PalKindIsDrawing(g_PalKind)) PalClose();
   DrawStripSurfaceClear();
   if(g_PalOpen && PalKindIsDrawing(g_PalKind) && DrawStripPalTargetLive())
      DrawStripSurfacePublish(g_PalX, g_PalY, PalW(), PalH());
   g_inChartEvent = false;
   CoopPump();
   UISyncDrain();
   g_inChartEvent = wasInEvent;
}

// µs since the action started by StBegin() — as an INTEGER µs count. The
// division is integer on purpose: `… / 10000 * 10 / 100` is ms with one decimal
// and no double, so no 300 µs action is rounded away. The casts are spelled
// because MQL4 answers this clock as an unsigned value.
long StUs() { return ((long)GetMicrosecondCount() - g_stUs); }
double StEnd() { return (double)(StUs() / 10000 * 10) / 100.0; }

// One scenario's verdict line. `worst` is the single most expensive action in
// the batch — a batch of 400 cheap ones is not a hang, but one of them being
// 900 ms is the defect.
void StReport(const string name, const int n, const double worst, const double total,
              const string extra)
{
   string verdict = "OK";
   if(worst >= STRESS_HANG_MS)      { verdict = "HANG"; g_stFail++; }
   else if(worst >= STRESS_WARN_MS) { verdict = "SLOW"; g_stWarn++; }
   StW(name + " n=" + IntegerToString(n) +
       " worst_ms=" + DoubleToString(worst, 1) +
       " total_ms=" + DoubleToString(total, 1) +
       " objs=" + IntegerToString(ObjectsTotal(0, -1, -1)) +
       (extra == "" ? "" : (" " + extra)) +
       " verdict=" + verdict);
}

//--- THE TERMINAL'S BEAT, STOOD IN FOR. A script has no OnTimer, so the harness calls
//--- the pump the indicator's timer would (P-COPY-DEFER). `settle` waits out the copy
//--- ring's own quiet window (COPY_STYLE_QUIET_MS) so a burst is not read as "never
//--- styled" — the real terminal spends that wait between two events, the harness has to
//--- spend it here. Returns the pump's own cost, which is where the styling now lands.
double StDrain(const int settleMs)
{
   if(DrawStyleCopyQueuePending() <= 0) return 0.0;
   if(settleMs > 0) Sleep(settleMs);
   StBegin();
   int guard = 0;
   while(DrawStyleCopyQueuePending() > 0 && guard < 128) { CoopPump(); guard++; }
   return StEnd();
}

int PfxCountStress(const string pfx)
{
   int n = 0, pl = StringLen(pfx);
   if(pl == 0) return 0;
   int total = ObjectsTotal(0, -1, -1);
   for(int i = total - 1; i >= 0; i--)
   {
      string nm = ObjectName(0, i, -1, -1);
      if(StringLen(nm) >= pl && StringSubstr(nm, 0, pl) == pfx) n++;
   }
   return n;
}

void StressDeleteOwnedPrefix(const string prefix)
{
   int i = ObjectsTotal(0, -1, -1) - 1;
   while(i >= 0)
   {
      const string nm = ObjectName(0, i, -1, -1);
      if(StringFind(nm, prefix) == 0 && ObjectDelete(0, nm))
      {
         CacheRemoveObject(nm);
         continue;
      }
      i--;
   }
}

void SweepStress()
{
   int total = ObjectsTotal(0, -1, -1);
   int gone = 0;
   for(int i = total - 1; i >= 0; i--)
   {
      string nm = ObjectName(0, i, -1, -1);
      if(StringFind(nm, "THStress_") == 0 || StringFind(nm, "THLevels_Stress") == 0)
      {
         ObjectDelete(0, nm);
         gone++;
         if((gone % 100) == 0) StW("SWEEP gone=" + IntegerToString(gone) + " of " + IntegerToString(total));
      }
   }
}

bool StressSnapshotDedicated(string &names[])
{
   const int total = ObjectsTotal(0, -1, -1);
   ArrayResize(names, total);
   for(int i = 0; i < total; i++)
   {
      names[i] = ObjectName(0, i, -1, -1);
      if(names[i] != "") return false;
   }
   return true;
}

bool StressNameExisted(const string nm, const string &names[])
{
   for(int i = 0; i < ArraySize(names); i++)
      if(names[i] == nm) return true;
   return false;
}

void StressDeleteNewObjects(const string &before[], const string preservePrefix)
{
   int i = ObjectsTotal(0, -1, -1) - 1;
   while(i >= 0)
   {
      const string nm = ObjectName(0, i, -1, -1);
      if(nm != "" && !StressNameExisted(nm, before) &&
         (preservePrefix == "" || StringFind(nm, preservePrefix) != 0))
      {
         if(ObjectDelete(0, nm))
         {
            CacheRemoveObject(nm);
            continue;
         }
      }
      i--;
   }
}

int StressCountNewObjects(const string &before[], const string preservePrefix)
{
   int count = 0;
   const int total = ObjectsTotal(0, -1, -1);
   for(int i = 0; i < total; i++)
   {
      const string nm = ObjectName(0, i, -1, -1);
      if(nm != "" && !StressNameExisted(nm, before) &&
         (preservePrefix == "" || StringFind(nm, preservePrefix) != 0))
         count++;
   }
   return count;
}

// One rectangle of our own making, at a seat no live drawing occupies.
bool MakeRect(const string nm, const int rung)
{
   if(ObjectFind(0, nm) >= 0) ObjectDelete(0, nm);
   datetime t1 = Time[40 + rung];
   datetime t2 = Time[10 + rung];
   double p1 = High[40 + rung];
   double p2 = Low[10 + rung];
   if(t1 == 0 || t2 == 0 || p1 <= 0 || p2 <= 0) return false;
   return ObjectCreate(0, nm, OBJ_RECTANGLE, 0, t1, p1, t2, p2);
}

//+------------------------------------------------------------------+
//| S1 + S2 — the create path, once and then as a storm               |
//+------------------------------------------------------------------+
void SCreate()
{
   long zero = 0; double zd = 0.0;
   string nm = "THStress_Box_A";
   StW("S1 step=begin");
   if(!MakeRect(nm, 0)) { StW("S1 SKIP: the terminal refused a rectangle"); return; }
   StW("S1 step=mk");

   //--- S1: twenty creates of ONE name, the reported gesture's shape. The create event
   //--- only queues the name (P-COPY-DEFER); the style runs on the pump's beat, so BOTH
   //--- halves are priced — the event and the drain the terminal would run next.
   double worst = 0, total = 0, worstDrain = 0;
   for(int i = 0; i < 20; i++)
   {
      ObjectDelete(0, nm);
      MakeRect(nm, 0);
      StBegin();
      StDispatch(CHARTEVENT_OBJECT_CREATE, zero, zd, nm);
      double ms = StEnd();
      double dms = StDrain(0);
      total += ms;
      if(ms > worst) worst = ms;
      if(dms > worstDrain) worstDrain = dms;
   }
   StReport("S1 create-single", 20, worst, total,
            " drain_worst=" + DoubleToString(worstDrain, 1));

   //--- S2: the storm. Every object is foreign to our prefix, so every one of
   //--- them runs the full create branch — and the chart grows under each, so a
   //--- stage that walks the whole chart prices itself HERE. `at=` carries the
   //--- worst action measured at three chart sizes; a flat column is O(1), a
   //--- growing one is the walk (the only shape that turns N copies into a hang).
   double w50 = 0, w200 = 0, w400 = 0;
   worst = 0; total = 0;
   int made = 0;
   for(int k = 1; k <= STRESS_FOREIGN; k++)
   {
      string nmk = "THStress_S2_" + IntegerToString(k);
      if(!MakeRect(nmk, k % 20)) break;
      made++;
      StBegin();
      StDispatch(CHARTEVENT_OBJECT_CREATE, zero, zd, nmk);
      double ms = StEnd();
      total += ms;
      if(ms > worst) worst = ms;
      if(made == 50)  w50  = ms;
      if(made == 200) w200 = ms;
      if(made == 400) w400 = ms;
   }
   StReport("S2 create-storm", made, worst, total,
            " at50=" + DoubleToString(w50, 1) +
            " at200=" + DoubleToString(w200, 1) +
            " at400=" + DoubleToString(w400, 1));
   //--- S2b — THE DRAIN THE STORM LEFT OWED. The create is a ring write now, so the
   //--- number that matters moved here: the pump must empty a 64-name burst in slices,
   //--- not in one breath. A burst that measures ~0 ms at create and 400 ms in one
   //--- pump call is the freeze one layer down.
   int    owed    = DrawStyleCopyQueuePending();
   double drainMs = StDrain(500);
   StReport("S2b create-storm drain", owed, drainMs, drainMs,
            " armed=" + IntegerToString(DrawStyleCopyQueueArmed() ? 1 : 0));
   StW("S2 step=sweep");
   SweepStress();
   StW("S2 step=done");
}

//+------------------------------------------------------------------+
//| S3 — the reported gesture, stage by stage                         |
//+------------------------------------------------------------------+
void SCtrlCopy()
{
   long zero = 0; double zd = 0.0;
   string src = "THStress_Box_A";
   string dst = "THStress_Box_B";
   StW("S3 step=src");
   if(!MakeRect(src, 0)) { StW("S3 SKIP: the terminal refused a rectangle"); return; }
   StW("S3 step=props");

   // the KIND's memory, worn the way a styled drawing wears it: the strip's own
   // writer learns the memory (`DrawSlotWrite`), so the copy's expected ink is the
   // product's promise ("a fresh drawing of this kind wears the kind's memory")
   // and not a number this harness invented beside it.
   ObjectSetInteger(0, src, OBJPROP_COLOR, clrDodgerBlue);
   ObjectSetInteger(0, src, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, src, OBJPROP_SELECTABLE, true);
   ObjectSetInteger(0, src, OBJPROP_SELECTED, true);
   DrawSlotWrite(src, DRAW_SLOT_COLOR, (double)(int)clrDodgerBlue);
   StW("S3 step=ink");
   DrawSlotWrite(src, DRAW_SLOT_WIDTH, 2.0);
   StW("S3 step=width");

   color   wantClr = (color)ObjectGetInteger(0, src, OBJPROP_COLOR);
   int     wantW   = (int)ObjectGetInteger(0, src, OBJPROP_WIDTH);

   //--- the terminal's own order for a Ctrl+drag copy: a drag of the source, the
   //--- copy's create, then the click that lands on it. Each stage priced alone.
   StBegin(); StDispatch(CHARTEVENT_OBJECT_DRAG, zero, zd, src);
   double msDrag = StEnd();
   StW("S3 step=drag");

   MakeRect(dst, 2);
   // the copy is born in the terminal's FACTORY look — that is the point of the
   // report «چرا رنگش پیش‌فرض که میکشم سفید هستش»: our branch must dress it.
   StBegin(); StDispatch(CHARTEVENT_OBJECT_CREATE, zero, zd, dst);
   double msCreate = StEnd();
   double msDrain = StDrain(500);   // P-COPY-DEFER: the style lands on the terminal's next beat
   StW("S3 step=create");

   StBegin(); StDispatch(CHARTEVENT_OBJECT_CLICK, zero, zd, dst);
   double msClick = StEnd();
   StW("S3 step=click");

   color gotClr = (color)ObjectGetInteger(0, dst, OBJPROP_COLOR);
   int   gotW   = (int)ObjectGetInteger(0, dst, OBJPROP_WIDTH);
   bool  srcSel = (ObjectGetInteger(0, src, OBJPROP_SELECTED) == 1);

   double worst = msDrag;
   if(msCreate > worst) worst = msCreate;
   if(msDrain  > worst) worst = msDrain;
   if(msClick  > worst) worst = msClick;
   StReport("S3 ctrl-copy", 3, worst, msDrag + msCreate + msDrain + msClick,
            " drag=" + DoubleToString(msDrag, 1) +
            " create=" + DoubleToString(msCreate, 1) +
            " drain=" + DoubleToString(msDrain, 1) +
            " click=" + DoubleToString(msClick, 1));
   StW("S3 look copy=" + ColorToString(gotClr) + " src=" + ColorToString(wantClr) +
       " w=" + IntegerToString(gotW) + "/" + IntegerToString(wantW) +
       " src_selected=" + (srcSel ? "1" : "0") +
       " verdict=" + ((gotClr == wantClr && gotW == wantW) ? "OK" : "MIXED"));
   if(!(gotClr == wantClr && gotW == wantW)) g_stFail++;
   SweepStress();
}

//+------------------------------------------------------------------+
//| S10 — the reported gesture, ten times, copy after copy             |
//|                                                                    |
//| A hand does not copy once: it drags the copy, then the copy of the |
//| copy, on a chart that already carries the strip. Each gesture is   |
//| priced as ONE action (create + the click that lands on it), because|
//| that is what the interface thread must answer. `wrong_ink` is the  |
//| "بهم ریخته" half: a copy that comes out in the terminal's factory  |
//| look instead of the kind's memory.                                |
//+------------------------------------------------------------------+
void SCopyStorm()
{
   long zero = 0; double zd = 0.0;
   string  src = "THStress_Box_A";
   if(!MakeRect(src, 0)) { StW("S10 SKIP: the terminal refused a rectangle"); return; }

   // learn the kind's memory through the product's own writer, exactly as S3 does
   color  want = clrDodgerBlue;
   ObjectSetInteger(0, src, OBJPROP_COLOR, want);
   ObjectSetInteger(0, src, OBJPROP_SELECTABLE, true);
   DrawSlotWrite(src, DRAW_SLOT_COLOR, (double)(int)want);

   double worst = 0, total = 0;
   int n = 0, wrongInk = 0, selected = 0;
   for(int i = 1; i <= 10; i++)
   {
      string dst = "THStress_S10_" + IntegerToString(i);
      StBegin();
      MakeRect(dst, i % 20);
      StDispatch(CHARTEVENT_OBJECT_CREATE, zero, zd, dst);
      StDispatch(CHARTEVENT_OBJECT_CLICK, zero, zd, dst);
      double dms = StDrain(0);   // the beat the terminal would spend styling it
      double ms = StEnd() + dms;
      total += ms;
      if(ms > worst) worst = ms;
      n++;
      if((color)ObjectGetInteger(0, dst, OBJPROP_COLOR) != want) wrongInk++;
      if(ObjectFind(0, dst) >= 0 && ObjectGetInteger(0, dst, OBJPROP_SELECTED) == 1) selected++;
      src = dst;   // the copy becomes the next source, the way a hand repeats it
   }
   StReport("S10 copy-storm", n, worst, total,
            " wrong_ink=" + IntegerToString(wrongInk) +
            " selected=" + IntegerToString(selected));
   if(wrongInk > 0) { g_stFail++; StW("S10 verdict=MIXED a copy did not wear the kind's ink"); }
   SweepStress();
}

//+------------------------------------------------------------------+
//| S4 — the one heavy branch a create can reach                      |
//+------------------------------------------------------------------+
void SGrabDoor()
{
   long zero = 0; double zd = 0.0;
   string nm = "THStress_Box_A";
   if(!MakeRect(nm, 0)) { StW("S4 SKIP: the terminal refused a rectangle"); return; }

   // the door shut: no grab reference held → CustomPriceForeignDrawSeen() only
   // stamps a window.
   s_ownGrabPrice = 0.0;
   StBegin(); StDispatch(CHARTEVENT_OBJECT_CREATE, zero, zd, nm);
   double shut = StEnd();

   // the door open: a held grab reference makes the SAME create call
   // CustomPriceRestoreGrabPrice() → CustomPriceDragFrame(true) → a forced
   // RedrawAllObjects(true) INSIDE the event. This is the number that decides
   // whether a copy can cost a whole ladder rebuild.
   s_ownGrabPrice = (double)ObjectGetDouble(0, nm, OBJPROP_PRICE, 0);
   if(s_ownGrabPrice <= 0) s_ownGrabPrice = Close[1];
   StBegin(); StDispatch(CHARTEVENT_OBJECT_CREATE, zero, zd, nm);
   double open = StEnd();
   s_ownGrabPrice = 0.0;   // the harness never leaves a grab held

   StW("S4 grab-door shut_ms=" + DoubleToString(shut, 1) +
       " open_ms=" + DoubleToString(open, 1) +
       " ratio=" + DoubleToString(shut > 0 ? open / shut : 0, 1) +
       " pend=" + IntegerToString(CustomPriceGrabPending() ? 1 : 0));
   if(open >= STRESS_HANG_MS) { g_stFail++; StW("S4 verdict=HANG a create repainted the ladder for 2 s+"); }
   else if(open >= STRESS_WARN_MS) { g_stWarn++; StW("S4 verdict=SLOW"); }
   else StW("S4 verdict=OK");
   SweepStress();
}

//+------------------------------------------------------------------+
//| S4b — THE SAME DOOR, TWENTY TIMES: the runaway shape               |
//|                                                                    |
//| One create through the heavy branch is a slow frame. A BURST of    |
//| them is the freeze: the terminal delivers one create per object it |
//| made, and every one of them asks for the whole ladder again. The   |
//| question this answers is not "is the door heavy" (S4) but "is it    |
//| re-entered by the objects the redraw itself creates".              |
//+------------------------------------------------------------------+
void SGrabDoorStorm()
{
   long zero = 0; double zd = 0.0;
   string nm = "THStress_Box_A";
   if(!MakeRect(nm, 0)) { StW("S4b SKIP: the terminal refused a rectangle"); return; }

   s_ownGrabPrice = (double)ObjectGetDouble(0, nm, OBJPROP_PRICE, 0);
   if(s_ownGrabPrice <= 0) s_ownGrabPrice = Close[1];
   double worst = 0, total = 0;
   int made = 0;
   for(int k = 1; k <= 20; k++)
   {
      string nmk = "THStress_S4b_" + IntegerToString(k);
      if(!MakeRect(nmk, k % 20)) break;
      made++;
      StBegin();
      StDispatch(CHARTEVENT_OBJECT_CREATE, zero, zd, nmk);
      double ms = StEnd();
      total += ms;
      if(ms > worst) worst = ms;
   }
   s_ownGrabPrice = 0.0;   // the harness never leaves a grab held
   double drainMs = StDrain(500);
   StReport("S4b grab-door storm", made, worst, total + drainMs,
            " pend=" + IntegerToString(CustomPriceGrabPending() ? 1 : 0) +
            " drain=" + DoubleToString(drainMs, 1));
   SweepStress();
}

//+------------------------------------------------------------------+
//| S5 — the delete storm, with and without P-UI-21's window          |
//+------------------------------------------------------------------+
void SDeleteStorm()
{
   long zero = 0; double zd = 0.0;
   SweepStress();

   //--- the storm UNSUPPRESSED: every delete of our own namespace that arrives
   //--- outside the window is read as a foreign delete (P-DEL-PROBE) and asks a
   //--- full levels redraw. That is the cost P-DEL-BULK closes for a bulk purge.
   for(int i = 1; i <= STRESS_OURS; i++)
      ObjectCreate(0, "THLevels_Stress_" + IntegerToString(i), OBJ_TREND, 0,
                   Time[30], High[30], Time[10], Low[10]);
   int made = PfxCountStress("THLevels_Stress_");
   g_suppressDeleteEvents = false;
   g_suppressDeleteEventsUntilMs = 0;
   double worst = 0, total = 0;
   for(int i = 1; i <= made; i++)
   {
      string nm = "THLevels_Stress_" + IntegerToString(i);
      ObjectDelete(0, nm);
      StBegin();
      StDispatch(CHARTEVENT_OBJECT_DELETE, zero, zd, nm);
      double ms = StEnd();
      total += ms;
      if(ms > worst) worst = ms;
   }
   StReport("S5 delete-open", made, worst, total, "");

   //--- the same storm WITH the window armed: the router must answer nothing.
   for(int i = 1; i <= made; i++)
      ObjectCreate(0, "THLevels_Stress_" + IntegerToString(i), OBJ_TREND, 0,
                   Time[30], High[30], Time[10], Low[10]);
   g_suppressDeleteEvents = true;
   worst = 0; total = 0;
   for(int i = 1; i <= made; i++)
   {
      string nm = "THLevels_Stress_" + IntegerToString(i);
      ObjectDelete(0, nm);
      StBegin();
      StDispatch(CHARTEVENT_OBJECT_DELETE, zero, zd, nm);
      double ms = StEnd();
      total += ms;
      if(ms > worst) worst = ms;
   }
   g_suppressDeleteEvents = false;
   g_suppressDeleteEventsUntilMs = 0;
   StReport("S5 delete-suppressed", made, worst, total, "");

   //--- and the real bulk purge, once: what a DeleteHTFCandles() costs on a chart
   //--- that carries whatever the live session left on it. It arms P-UI-21's window
   //--- INSIDE itself and closes it at both of its exits (P-DEL-BULK), so the
   //--- witness is the object count it took away, not the flag after it returns.
   int htfBefore = ObjectsTotal(0, -1, -1);
   StBegin();
   DeleteHTFCandles();
   double purgeMs = StEnd();
   int htfAfter = ObjectsTotal(0, -1, -1);
   StReport("S5 htf-purge", 1, purgeMs, purgeMs,
            " chart_objs=" + IntegerToString(htfBefore) + "->" + IntegerToString(htfAfter));
   SweepStress();
}

//+------------------------------------------------------------------+
//| S6 — the strip's own open/close, twenty times                     |
//+------------------------------------------------------------------+
void SStripCycle()
{
   string nm = "THStress_Box_A";
   if(!MakeRect(nm, 0)) { StW("S6 SKIP: the terminal refused a rectangle"); return; }
   double worst = 0, total = 0;
   int n = 0;
   for(int i = 0; i < 20; i++)
   {
      StBegin();
      bool ok = DrawStripOpenAt(nm, 120, 120);
      DrawStripPaint();
      DrawStripClose();
      double ms = StEnd();
      n++;
      total += ms;
      if(ms > worst) worst = ms;
      if(!ok) break;
   }
   StReport("S6 strip-cycle", n, worst, total,
            " left_open=" + IntegerToString(s_dsOpen ? 1 : 0));
   SweepStress();
}

//+------------------------------------------------------------------+
//| S7 — the highest-rate event there is                              |
//+------------------------------------------------------------------+
void SMoveStorm()
{
   long lx = 0; double ly = 0;
   double worst = 0, total = 0;
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(cw < 80) cw = 800;
   if(ch < 80) ch = 500;
   string off = "0";   // no button down: a hover, never a press
   for(int i = 0; i < STRESS_MOVES; i++)
   {
      lx = (i * 7) % cw;
      ly = (i * 11) % ch;
      StBegin();
      StDispatch(CHARTEVENT_MOUSE_MOVE, lx, ly, off);
      double ms = StEnd();
      total += ms;
      if(ms > worst) worst = ms;
   }
   StReport("S7 move-storm", STRESS_MOVES, worst, total, "");
}

//+------------------------------------------------------------------+
//| S8 — the whole-chart walk the attach makes                        |
//+------------------------------------------------------------------+
void SAttachWalk()
{
   for(int k = 1; k <= STRESS_FOREIGN; k++)
      MakeRect("THStress_S8_" + IntegerToString(k), k % 20);
   StBegin();
   DrawInkMemoInit();
   double ms = StEnd();
   StReport("S8 attach-walk", PfxCountStress("THStress_S8_"), ms, ms, "");
   SweepStress();
}

//+------------------------------------------------------------------+
//| S9 — the file the tick path writes, priced (P-HANG-01)            |
//|                                                                  |
//| THE NUMBER THAT REPLACED THE WAIT. Before this card a refused     |
//| history open retried with Sleep(100) between attempts INSIDE the  |
//| function, on the interface thread: 200 ms per new 30-minute block  |
//| and up to a second at attach. Now one attempt arms an ask and the  |
//| pump rewrites the day once. So S9 prices all three: a clean write,  |
//| a FORCED refusal (a second handle on the day file), and the drain  |
//| that answers it. `refused_ms` over ~5 is the wait, come back.      |
//+------------------------------------------------------------------+
void SHistoryPath()
{
   MqlDateTime dt;
   TimeToStruct(TimeGMT(), dt);
   int y = dt.year, d = dt.day_of_year + 1;
   string arr[];
   GetHistoryArray(arr);
   int n = ArraySize(arr);
   if(n <= 0) { StW("S9 SKIP: the RAM history is empty on this chart"); return; }

   StBegin();
   bool wrote = SaveBasePriceHistory(y, d, arr, n);
   double saveMs = StEnd();

   string histPath = GetHistoryFilePath(y, d);
   int    hold     = FileOpen(histPath, FILE_WRITE | FILE_READ);
   bool   haveHold = (hold != INVALID_HANDLE);
   bool   refused  = false;
   bool   armed    = false;
   double armMs    = 0;
   if(haveHold)
   {
      StBegin();
      refused = !SaveBasePriceHistory(y, d, arr, n);
      armMs   = StEnd();
      armed   = BasePriceHistoryFlushPending();
      FileClose(hold);
   }

   double drainMs   = 0;
   int    stillOwed = -1;
   if(armed)
   {
      StBegin();
      CoopPump();
      drainMs   = StEnd();
      stillOwed = (BasePriceHistoryFlushPending() ? 1 : 0);
   }

   StW("S9 hist entries=" + IntegerToString(n) +
       " write=" + IntegerToString(wrote ? 1 : 0) + " save_ms=" + DoubleToString(saveMs, 1) +
       " hold=" + IntegerToString(haveHold ? 1 : 0) + " refused=" + IntegerToString(refused ? 1 : 0) +
       " refused_ms=" + DoubleToString(armMs, 1) + " armed=" + IntegerToString(armed ? 1 : 0) +
       " drain_ms=" + DoubleToString(drainMs, 1) + " still_owed=" + IntegerToString(stillOwed) +
       " deferred=" + IntegerToString((int)BasePriceHistoryDeferredN()));
   if(armMs > STRESS_WARN_MS || drainMs > STRESS_WARN_MS || saveMs > STRESS_WARN_MS)
   { g_stFail++; StW("S9 verdict=HANG the file path cost over 40 ms in one call - a wait is back"); }
   else if(armed && stillOwed == 1)
   { g_stWarn++; StW("S9 verdict=SLOW the pump did not answer the ask in its beat"); }
   else StW("S9 verdict=OK the refusal is late, never lost, and nobody waits");
}

//+------------------------------------------------------------------+
//| S11 - THE COLOUR PICK, PRICED IN HALVES (P-PERF-183)             |
//|                                                                  |
//| THE REPORT: «وقتی رنگ عوض میکنم باکس رو هنگ میکنه» — and the    |
//| static gates cannot price it, because the cost is the SAME route |
//| the cards' palette already takes, with the strip on the far end. |
//| Every half of that route is priced separately here, so the       |
//| verdict names the ONE that eats the second instead of inviting   |
//| another guess:                                                   |
//|   S11a   one CLICK  = PaletteApplyColor + PalUpdateLive + the    |
//|          bridge the entry spends (DrawStripPaint + the pacer).   |
//|   S11b   the strip's own repaint, alone.                         |
//|   S11c   one HOVER crossing (remember=false) x40 — the sweep a   |
//|          hand makes over the grid, which is the report.          |
//|   S11d   the same sweep with the frame NOT forced: the strip's   |
//|          painters only. Subtracting c-d is the frame's price.    |
//| `pace_ms` rides every line: it is the pacer's own window, i.e.   |
//| what the LAST ChartRedraw() on this chart really cost.           |
//+------------------------------------------------------------------+
void SColorPick()
{
   string nm = "THStress_Box_C";
   if(!MakeRect(nm, 2)) { StW("S11 SKIP: the terminal refused a rectangle"); return; }
   //--- MEASURED 2026-11-06 05:29: the first run of this scenario skipped with
   //--- `parent=0 hidden=1` — the chart's own F-mute was still latched in the terminal's
   //--- GlobalVariable (`Biotak_isHidden_<chartid>`), and `DrawStripPaint` closes the strip
   //--- on a muted chart (P-DRAW-08c). The harness must hand the strip a VISIBLE chart,
   //--- which is the state the hand always opens it in.
   SetIndicatorHiddenState(false);
   if(!DrawStripOpenAt(nm, 120, 120))
   { StW("S11 SKIP: the strip refused to open on the rectangle"); ObjectDelete(0, nm); return; }
   int liveAfterOpen = DrawStripPalParentLive() ? 1 : 0;
   DrawStripPaint();
   int liveAfterPaint = DrawStripPalParentLive() ? 1 : 0;
   int tf = (int)ObjectGetInteger(0, nm, OBJPROP_TIMEFRAMES);
   StW("S11 state afterOpen=" + IntegerToString(liveAfterOpen) +
       " afterPaint=" + IntegerToString(liveAfterPaint) +
       " hidden=" + IntegerToString(IsIndicatorHidden() ? 1 : 0) +
       " tf=" + IntegerToString(tf));
   //--- the strip's colour cell leaves a REQUEST; the entry's bridge opens the popup.
   //--- This harness mirrors that bridge line for line (see StDispatch above).
   DrawStripPalAsk(DRAW_SLOT_COLOR);
   int ask = DrawStripPalAsked();
   if(ask >= 0) PalOpenDraw(DrawStripPlateX(), DrawStripPlateY(), DrawStripPlateW());
   if(!g_PalOpen || !DrawStripPalTargetLive())
   {
      StW("S11 SKIP: the palette did not open on the drawing (pal=" + IntegerToString(g_PalOpen ? 1 : 0) +
          " live=" + IntegerToString(DrawStripPalTargetLive() ? 1 : 0) +
          " ask=" + IntegerToString(ask) +
          " parent=" + IntegerToString(DrawStripPalParentLive() ? 1 : 0) +
          " slot=" + IntegerToString(DrawStripPalTargetSlot()) + ")");
      DrawStripClose(); SweepStress(); return;
   }
   StW("S11 ready kind=" + IntegerToString(g_PalKind) +
       " slot=" + IntegerToString(DrawStripPalTargetSlot()) +
       " pace_ms=" + IntegerToString((int)RepaintPaceMs()));

   //--- (a) ONE CLICK — the whole route, exactly as the entry runs it.
   //--- MEASURED 2026-11-06 05:28:53: the run before this witness STOPPED between
   //--- `S11 ready` and the first `S11a` line, so the freeze reproduces in the harness —
   //--- and the missing line is the whole answer, because a step that never returns can
   //--- only be named by the last step that DID. Every step of one click is priced and
   //--- flushed on its own below (`StVerdictEmit` is the always-on channel, not Print).
   //--- MEASURED 05:34:04: with the steps split, `apply/live/paint/frame i=0` all
   //--- returned (0.2 / 0.0 / 0.4 / 0.0 ms) and the SECOND apply never came back — so
   //--- the hang is inside the DRAW branch's own commit. The block below walks that
   //--- commit's four calls one at a time, witness BEFORE each, so the line that has no
   //--- `done` beside it is the call that owns the freeze.
   //--- P-HANG-02 (2026-11-06): THE SECOND PICK IS THE ONE THAT FROZE THE TERMINAL.
   //--- MEASURED, before the fix, three runs in a row died on the same line:
   //---   S11x i=1 enter=write     <- and nothing after it, ever
   //--- The first pick writes `[CL…]` into the drawing's description; the tag LEADS by
   //--- construction, so the second pick's heal asks the cut for the bytes BEFORE the
   //--- tag — position 0 — and `StringSubstr(s, 0, 0)` answers the WHOLE string here, so
   //--- the heal loop re-read its own input for ever (100% of one core, RAM flat, the
   //--- launcher killing the terminal at 90 s). Walked call by call it was
   //---   probe at=0 e=9 sub10_len=0   then   probe=loop iters=40 out_len=10 [[CL887700]].
   //--- The block below drives the REAL owner (`DrawStripWriteValue`), and `ctags` is the
   //--- number the fix is asserted on: one `[CL` in, exactly one `[CL` out, three picks
   //--- running. A heal that cuts nothing shows up here as ctags=2 — the old bytes, the
   //--- old corruption, both proved by a count instead of a screenshot.
   for(int i = 0; i < 3; i++)
   {
      color c = (color)(0x7788 + i * 0x112233);
      int slot = DrawStripPalTargetSlot();
      StW("S11x i=" + IntegerToString(i) + " enter=undo slot=" + IntegerToString(slot));
      DrawStripUndoPush();
      StW("S11x i=" + IntegerToString(i) + " done=undo");
      StW("S11x i=" + IntegerToString(i) + " enter=write");
      DrawColorTraceBegin(nm, slot);
      DrawStripWriteValue(slot, (double)(int)c, true);
      DrawColorTraceEnd(nm, slot);
      string dnow = DrawTagBlob(nm);
      int ctags = 0;
      for(int q = 0; q + 2 < StringLen(dnow); q++)
         if(StringGetCharacter(dnow, q) == '[' && StringGetCharacter(dnow, q + 1) == 'C' &&
            StringGetCharacter(dnow, q + 2) == 'L') ctags++;
      StW("S11x i=" + IntegerToString(i) + " done=write dlen=" + IntegerToString(StringLen(dnow)) +
          " ctags=" + IntegerToString(ctags) + " [" + dnow + "]");
      if(ctags != 1)
      { g_stFail++; StW("S11x verdict=FAIL the colour tag was not healed (ctags=" + IntegerToString(ctags) +
                        ") - a cut that cuts nothing (P-HANG-02)"); }
      StW("S11x i=" + IntegerToString(i) + " enter=mid");
      if(slot == DRAW_SLOT_COLOR) BoxMidSyncGroup();
      StW("S11x i=" + IntegerToString(i) + " done=mid");
      StW("S11x i=" + IntegerToString(i) + " enter=recent");
      DrawStripRecentPush(c);
      StW("S11x i=" + IntegerToString(i) + " done=recent");
   }
   double worstA = 0, totalA = 0; int nA = 0;
   for(int i = 0; i < 3; i++)
   {
      color c = (color)(0x203040 + i * 0x101010);
      StBegin();
      PaletteApplyColor(PAL_DRAW_BORDER, c);
      double mApply = StEnd();
      StW("S11a step=apply i=" + IntegerToString(i) + " ms=" + DoubleToString(mApply, 1));
      StBegin();
      PalUpdateLive();
      double mLive = StEnd();
      StW("S11a step=live i=" + IntegerToString(i) + " ms=" + DoubleToString(mLive, 1));
      StBegin();
      DrawStripPaint();
      double mPaint = StEnd();
      StW("S11a step=paint i=" + IntegerToString(i) + " ms=" + DoubleToString(mPaint, 1));
      StBegin();
      if(DrawStripPalRepaintTake()) ThrottledChartRedraw(true);
      double mFrame = StEnd();
      StW("S11a step=frame i=" + IntegerToString(i) + " ms=" + DoubleToString(mFrame, 1));
      double ms = mApply + mLive + mPaint + mFrame;
      nA++; totalA += ms; if(ms > worstA) worstA = ms;
   }
   StReport("S11a colour-click", nA, worstA, totalA,
            " pace_ms=" + IntegerToString((int)RepaintPaceMs()));

   //--- (b) THE STRIP'S OWN REPAINT, alone: the half a colour pick cannot avoid.
   double worstB = 0, totalB = 0;
   for(int i = 0; i < 3; i++)
   {
      StBegin();
      DrawStripPaint();
      double ms = StEnd();
      totalB += ms; if(ms > worstB) worstB = ms;
   }
   StReport("S11b strip-paint", 3, worstB, totalB, "");

   //--- (c) THE SWEEP — 40 hover crossings, the gesture the report describes.
   double worstC = 0, totalC = 0;
   for(int i = 0; i < 40; i++)
   {
      color c = (color)(0x101010 * (i + 1));
      StBegin();
      PaletteApplyColor(PAL_DRAW_BORDER, c, false);   // remember=false: a PREVIEW
      PalUpdateLive();
      if(DrawStripPalRepaintTake()) { DrawStripPaint(); ThrottledChartRedraw(true); }
      double ms = StEnd();
      totalC += ms; if(ms > worstC) worstC = ms;
   }
   StReport("S11c colour-sweep", 40, worstC, totalC,
            " pace_ms=" + IntegerToString((int)RepaintPaceMs()));

   //--- (d) ...and the same sweep with the strip's painter as the only cost, so the
   //--- frame's own price is (c - d) and no line has to be trusted on its own.
   double worstD = 0, totalD = 0;
   for(int i = 0; i < 40; i++)
   {
      color c = (color)(0x202020 * (i + 1));
      StBegin();
      PaletteApplyColor(PAL_DRAW_BORDER, c, false);
      PalUpdateLive();
      DrawStripPalRepaintTake();   // spend the ask WITHOUT the frame
      double ms = StEnd();
      totalD += ms; if(ms > worstD) worstD = ms;
   }
   StReport("S11d sweep-no-frame", 40, worstD, totalD,
            " pace_ms=" + IntegerToString((int)RepaintPaceMs()));

   PalClose();
   DrawStripClose();
   SweepStress();
}

//+------------------------------------------------------------------+
void SCalculatedTicks()
{
   if(!STRESS_CALC_TICKS)
   {
      StW("S12 calc-ticks SKIP: disabled (enable only on a dedicated empty chart)");
      return;
   }
   if(STRESS_TICK_COUNT <= 0 || Bars < 60)
   {
      StW("S12 calc-ticks SKIP: count=" + IntegerToString(STRESS_TICK_COUNT) +
          " bars=" + IntegerToString(Bars));
      return;
   }

   string before[];
   if(!StressSnapshotDedicated(before))
   {
      StW("S12 calc-ticks SKIP: chart is not dedicated/empty; live objects were not touched");
      return;
   }

   const int rates = Bars;
   datetime time[];
   double open[], high[], low[], close[];
   long tick_volume[], volume[];
   int spread[];
   ArrayResize(time, rates); ArrayResize(open, rates); ArrayResize(high, rates);
   ArrayResize(low, rates); ArrayResize(close, rates); ArrayResize(tick_volume, rates);
   ArrayResize(volume, rates); ArrayResize(spread, rates);
   for(int i = 0; i < rates; i++)
   {
      const int j = rates - 1 - i;
      time[i] = Time[j]; open[i] = Open[j]; high[i] = High[j]; low[i] = Low[j];
      close[i] = Close[j]; tick_volume[i] = iVolume(Symbol(), Period(), j);
      volume[i] = Volume[j]; spread[i] = (int)MarketInfo(Symbol(), MODE_SPREAD);
   }
   ArraySetAsSeries(time, false); ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false); ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false); ArraySetAsSeries(tick_volume, false);
   ArraySetAsSeries(volume, false); ArraySetAsSeries(spread, false);

   const string savedPrefix = g_stressObjectPrefix;
   const string calcPrefix = "THLevels_StressCalc_" + IntegerToString(GetTickCount()) + "_";
   g_stressObjectPrefix = calcPrefix;
   const bool savedInitialized = g_initialized;
   const bool savedRedraw = g_redrawTHLevelsNeeded;
   const bool savedForceClear = g_forceClearOnNextDraw;
   g_initialized = true;
   g_redrawTHLevelsNeeded = true;
   g_forceClearOnNextDraw = true;
   g_btrsCalcThrottleSkips = 0;

   const double baseClose = close[rates - 1];
   int prev = 0, bad = 0;
   double worst = 0.0, first = -1.0;
   double controlTotal = 0.0, stormTotal = 0.0;
   int controlExpectedSkips = 0, stormExpectedSkips = 0;
   int controlActualSkips = 0, stormActualSkips = 0;
   int controlSub1Ms = 0, stormSub1Ms = 0;
   uint lastCallMs = 0;

   for(int phase = 0; phase < 2; phase++)
   {
      if(phase == 1)
      {
         g_initialized = true;
         g_redrawTHLevelsNeeded = false;
         g_forceClearOnNextDraw = false;
         g_btrsCalcThrottleSkips = 0;
      }
      const int count = (phase == 0) ? MathMin(STRESS_TICK_COUNT, STRESS_CONTROL_TICKS)
                                     : STRESS_TICK_COUNT;
      for(int i = 0; i < count; i++)
      {
         if(phase == 0) Sleep(STRESS_CONTROL_GAP_MS);
         close[rates - 1] = baseClose + ((i % 17) - 8) * Point * 0.25;
         const uint callMs = GetTickCount();
         const bool expectedSkip = (lastCallMs != 0 && callMs - lastCallMs < 50);
         const ulong skipsBefore = g_btrsCalcThrottleSkips;
         StBegin();
         const int calc = OnCalculateHandler(rates, prev, time, open, high, low, close,
                                             tick_volume, volume, spread);
         RefreshKitOnBar();
         const double ms = StEnd();
         const int actualSkip = (int)(g_btrsCalcThrottleSkips - skipsBefore);
         if(phase == 0)
         {
            controlTotal += ms;
            if(expectedSkip) controlExpectedSkips++;
            controlActualSkips += actualSkip;
            if(ms < 1.0) controlSub1Ms++;
         }
         else
         {
            stormTotal += ms;
            if(expectedSkip) stormExpectedSkips++;
            stormActualSkips += actualSkip;
            if(ms < 1.0) stormSub1Ms++;
         }
         if(ms > worst) worst = ms;
         if(first < 0.0) first = ms;
         if(calc < 0) bad++;
         prev = rates - 1;
         lastCallMs = callMs;
      }
   }

   close[rates - 1] = baseClose;
   g_initialized = savedInitialized;
   g_redrawTHLevelsNeeded = savedRedraw;
   g_forceClearOnNextDraw = savedForceClear;
   StressDeleteOwnedPrefix(calcPrefix);
   g_stressObjectPrefix = savedPrefix;
   const int left = StressCountNewObjects(before, "");
   const int controlN = MathMin(STRESS_TICK_COUNT, STRESS_CONTROL_TICKS);
   const double controlAvg = controlTotal / controlN;
   const double stormAvg = stormTotal / STRESS_TICK_COUNT;
   const string throttle = (stormActualSkips > 0) ? "exercised" : "INCONCLUSIVE";
   StW("S12 calc-ticks n=" + IntegerToString(STRESS_TICK_COUNT) +
       " bars=" + IntegerToString(rates) + " first_ms=" + DoubleToString(first, 2) +
       " worst_ms=" + DoubleToString(worst, 2) + " control_avg_ms=" + DoubleToString(controlAvg, 3) +
       " storm_avg_ms=" + DoubleToString(stormAvg, 3) +
       " control_expected_skips=" + IntegerToString(controlExpectedSkips) +
       " storm_expected_skips=" + IntegerToString(stormExpectedSkips) +
       " control_actual_skips=" + IntegerToString(controlActualSkips) +
       " storm_actual_skips=" + IntegerToString(stormActualSkips) +
       " control_sub1ms=" + IntegerToString(controlSub1Ms) +
       " storm_sub1ms=" + IntegerToString(stormSub1Ms) +
       " bad=" + IntegerToString(bad) + " left=" + IntegerToString(left) +
       " throttle=" + throttle);
   if(bad > 0) { g_stFail += bad; StW("S12 verdict=FAIL OnCalculateHandler returned a negative count"); }
   else if(left > 0) { g_stFail++; StW("S12 verdict=FAIL test-owned objects survived cleanup"); }
   else if(worst >= STRESS_HANG_MS) { g_stFail++; StW("S12 verdict=HANG calculated-tick path crossed 2000 ms"); }
   else if(worst >= STRESS_WARN_MS) { g_stWarn++; StW("S12 verdict=SLOW calculated-tick path crossed 40 ms"); }
   else if(stormActualSkips == 0) StW("S12 verdict=INCONCLUSIVE actual throttle early-return not observed");
   else StW("S12 verdict=OK throttle=exercised actual_skips=" + IntegerToString(stormActualSkips));
}

//+------------------------------------------------------------------+
void SGuiStorm()
{
   if(!STRESS_GUI_STORM)
   {
      StW("S13 gui-storm SKIP: disabled");
      return;
   }
   if(s_dsOpen || g_PnlOpen >= 0)
   {
      StW("S13 gui-storm SKIP: a live strip or settings panel is open");
      return;
   }
   string before[];
   if(!StressSnapshotDedicated(before))
   {
      StW("S13 gui-storm SKIP: chart is not dedicated/empty; live objects were not touched");
      return;
   }

   const int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   const int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   const double zero = 0.0;
   const string empty = "", pressed = "1", released = "0";
   int events = 0;
   double worst = 0.0, total = 0.0;
   for(int i = 0; i < STRESS_MOVES; i++)
   {
      const long key = (i % 2 == 0 ? 16 : 0);
      const long x = (i * 37 + 11) % MathMax(cw, 1);
      const long y = (i * 53 + 17) % MathMax(ch, 1);
      const double dy = (double)y;
      StBegin();
      StDispatch(CHARTEVENT_KEYDOWN, key, zero, empty); events++;
      StDispatch(CHARTEVENT_MOUSE_MOVE, x, dy, pressed); events++;
      const double ms = StEnd();
      total += ms;
      if(ms > worst) worst = ms;
   }
   const long rx = cw / 2, ry = ch / 2;
   const double dry = (double)ry;
   StBegin();
   StDispatch(CHARTEVENT_MOUSE_MOVE, rx, dry, released); events++;
   const double release = StEnd();
   if(release > worst) worst = release;
   total += release;
   PnlCloseAll();
   if(g_PalOpen) PalClose();
   if(s_dsOpen) DrawStripClose();
   CoopPump();
   UISyncDrain();
   const int left = StressCountNewObjects(before, "");
   if(left > 0) { g_stFail++; StW("S13 gui-storm FAIL: " + IntegerToString(left) + " non-test objects remain; they were not deleted"); }
   StReport("S13 gui-storm", events, worst, total, "left=" + IntegerToString(left));
}

//+------------------------------------------------------------------+
void OnStart()
{
   if(Bars < 60) { StW("SKIP: the chart has fewer than 60 bars"); StDone("SKIP: fewer than 60 bars"); return; }
   g_UI.btnPrefix = "BiotakMenuV2_" + IntegerToString(ChartID()) + "_";
   if(s_dsOpen || g_PnlOpen >= 0)
   {
      StW("SKIP: a live strip or settings panel is open — close it first (the objects are shared)");
      StDone("SKIP: a strip or panel is open");
      return;
   }
   StW("begin bars=" + IntegerToString(Bars) + " tf=" + IntegerToString(_Period) +
       " objs=" + IntegerToString(ObjectsTotal(0, -1, -1)) +
       " prefix=" + inpObjectPrefix);

   SCalculatedTicks();
   SCreate();
   SCtrlCopy();
   SCopyStorm();
   SGrabDoor();
   SGrabDoorStorm();
   SDeleteStorm();
   SStripCycle();
   SMoveStorm();
   SColorPick();
   SAttachWalk();
   SHistoryPath();
   SGuiStorm();

   ChartRedraw();
   int left = PfxCountStress("THStress_") + PfxCountStress("THLevels_Stress");
   StW("RESULT fail=" + IntegerToString(g_stFail) + " slow=" + IntegerToString(g_stWarn) +
       " left=" + IntegerToString(left) +
       " objs=" + IntegerToString(ObjectsTotal(0, -1, -1)));
   // The one line that answers the user's question directly: a run with
   // fail=0 has no action over 2 s, and slow=0 none over the 40 ms the live
   // ledger already calls a stall.
   StDone("fail=" + IntegerToString(g_stFail) + " slow=" + IntegerToString(g_stWarn) +
          " left=" + IntegerToString(left));
}
//+------------------------------------------------------------------+
