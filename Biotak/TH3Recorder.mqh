// TH3Recorder.mqh - split from TH3Tool_C.mqh 2026-10-05 (P-SIZE-1500):
// the interactive audit recorder, by owner.
#ifndef TH3_RECORDER_MQH
#define TH3_RECORDER_MQH

//--- the dataset tree is one owner's (TH3DatasetPaths.mqh): the recorder
//--- writes through it and the harness pins the SAME names, so a reader and
//--- the writer can never disagree about where a sample lands.
#include "TH3/TH3DatasetPaths.mqh"

//+------------------------------------------------------------------+
//| P-TH3-REC (2026-10-05) — INTERACTIVE AUDIT RECORDER (key M, 77).  |
//| Human visual discretion is mandatory for telling a valid market   |
//| structure from an invented one, so the trader anchors the pattern |
//| and the base range BY HAND and this captures the sample for     |
//| off-terminal formula validation: a PNG plus a full diagnostic TXT |
//| INSIDE ITS OWN FOLDER under                                       |
//| MQL4\Files\TH3_Dataset\Samples\<date>-<clock>_<SYM>_<TF>_S<NNN>,   |
//| one row in that folder sample.csv, and one row in the global    |
//| TH3_Dataset\Dataset.csv beside them (P-TH3-DB).        |
//|                                                                  |
//| THE TREE (spec §4.B.1) is owned by TH3/TH3DatasetPaths.mqh,     |
//| which the harness includes too — one home for the folder names,  |
//| so the writer and a reader of the dataset cannot disagree.       |
//|                                                                  |
//| THE COUNTER lives in a chart-scoped GlobalVariable, 1..100, and   |
//| advances only when all three artifacts land — a partial export    |
//| keeps its number so a retry cannot overwrite a good sample with a |
//| half-written one. The banner is Comment(), overwritten by the    |
//| next capture. The observed turn reuses the proof diagnostic       |
//| (TH3HitPivotMeasure); an unreacted chart records none.            |
//| User-paced: one ~0.5 s settle Sleep per press so the centered    |
//| view is what the PNG holds.                                      |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| P-TH3-REC-06 (2026-10-05) — THE MIRROR: SAMPLES REACH THE REPO.  |
//|                                                                   |
//| The samples were only ever in `MQL4\Files\TH3_Dataset`, which is   |
//| inside the TERMINAL's data folder. Nothing outside the machine    |
//| could see them, and deleting that folder (a reinstall, a "clean   |
//| up my MT4 data" step) destroys the whole labelled set — the one   |
//| asset the formula is being tuned AGAINST. So every artifact is    |
//| ALSO written into the PROJECT, where it is reviewable, diffable   |
//| and survives the terminal.                                        |
//|                                                                   |
//| MT4 CANNOT DO THIS ITSELF: `FileOpen` is sandboxed to the data    |
//| folder, so the project path is not writable from inside the       |
//| terminal. The copy is therefore the USER'S side: a one-line      |
//| `node tools/th3-dataset-sync.js` (or the tray) moves the same     |
//| files across. This function only REPORTS where to find them and   |
//| writes the pointer the sync reads — it never pretends to have     |
//| copied anything it could not.                                    |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| P-TH3-REC-07 (2026-11-15) — THE LABEL IS MEASURED FROM PRICE,     |
//| NEVER FROM THE LADDER.                                            |
//| The old label was TH3HitPivotMeasure(..., baseUnit, ...), so the  |
//| "actual turn" depended on the step the formula had just produced: |
//| two samples of the SAME D, recorded after the step moved, wrote   |
//| 3889.54 and 3893.45 (measured 2026-11-15, S003/S004). A label that|
//| moves with the model cannot judge the model.                      |
//|                                                                   |
//| Definition (identical to tools/th3-abcd-export.py's label_R, so   |
//| the offline dataset and the recorder's rows are the same thing):  |
//|   walk forward from D; the post-D move reaches its extreme at     |
//|   bar X; R = |D - extreme|, and the sample closes at the FIRST bar|
//|   that retraces >= 38.2% of R from that extreme. No step, no      |
//|   ladder, no threshold of ours — 0.382 is the definition.         |
//+------------------------------------------------------------------+
bool TH3RecorderPostMove(const datetime tD, const double pD, const bool postDown,
                         double &ampOut, int &barsOut, double &retOut)
{
   ampOut  = 0.0;
   barsOut = 0;
   retOut  = 0.0;
   if(tD <= 0 || pD <= 0.0) return false;
   int dShift = iBarShift(NULL, 0, tD, false);
   if(dShift < 3) return false;               // no future bars yet: unlabelled, not zero
   //--- P-TH3-REC-09 (2026-11-15) — THE MOVE ENDS WHERE THE STRUCTURE ENDS.
   //--- The 38.2% rule closed the post-D move on the first small pullback.
   //--- MEASURED on Sample_001 (EURUSD M15, D 1.12505): it closed at 23.8 pips
   //--- after ONE bar, while the swing the chart shows went 38 pips — a label
   //--- that closes on noise trains every coefficient on noise.
   //--- So the label now uses the SAME six-condition pivot machine that found D:
   //--- R = |pD - the next opposite confirmed pivot|. No percentage to choose,
   //--- and "the turn" means exactly what the drawn structure means.
   //--- P-TH3-REC-10: THE OUTPUT ARRAY MUST BE SIZED. TH3SixPivotsScanTF writes
   //--- out[count] and only CHECKS `count < maxOut`; an empty dynamic array makes
   //--- that write a runtime error (4002), which kills the press before the label
   //--- is written — the reason a correct label still came out empty.
   TH3PivotSix piv[];
   ArrayResize(piv, 4096);
   int n = TH3SixPivotsScanTF(Period(), piv, 4096, dShift + 400, 0);
   if(n <= 0) return false;
   //--- D is located by TIME first (pat.D.time is the bar's END time and a D can
   //--- be placed by hand, so its price is only a tie-break) within 20 bars.
   int di = -1;
   double bestT = 1e18, bestP = 1e18;
   for(int i = 0; i < n; i++)
   {
      if(!piv[i].valid || piv[i].isHigh != postDown) continue;
      double dt = MathAbs((double)(piv[i].time - tD));
      if(dt > 20.0 * Period() * 60) continue;
      double dp = MathAbs(piv[i].price - pD);
      if(dt < bestT - 0.5 || (dt < bestT + 0.5 && dp < bestP))
      { bestT = dt; bestP = dp; di = i; }
   }
   if(di < 0) return false;
   //--- the next pivot of the OPPOSITE kind is the reversal this leg ran into.
   for(int i = di + 1; i < n; i++)
   {
      if(piv[i].isHigh == piv[di].isHigh) continue;
      double amp = MathAbs(pD - piv[i].price);
      if(amp <= 0.0) continue;
      ampOut  = amp;
      barsOut = TH3ClosedBars(tD, piv[i].time);
      //--- P-TH3-REC-14: Ret = the pullback AFTER the reversal, i.e. the next
      //--- opposite pivot (tools/th3-abcd-export.py:721-725). It is the other
      //--- half of the exporter's label S = min(R/3, Ret) — R puts the third
      //--- rung on the extreme, Ret caps it so the turn gives one full step
      //--- back ("3 up, 1 back"). Without this column a Dataset.csv sample can
      //--- only be scored on R/3, which is a different label from the one the
      //--- offline fit trains on. 0 = that pivot is not confirmed yet.
      for(int k = i + 1; k < n; k++)
      {
         if(piv[k].isHigh == piv[i].isHigh) continue;
         retOut = MathAbs(piv[i].price - piv[k].price);
         break;
      }
      return true;
   }
   return false;                              // the reversal is not confirmed yet
}

//+------------------------------------------------------------------+
//| P-TH3-REC-07 — THE BASE, WITHOUT A PARAMETER TO CHOOSE.           |
//| "Base" is the range of the same number of bars the leg took,      |
//| measured immediately BEFORE the leg started (before C). It scales |
//| with the leg by construction, so no window length is invented and |
//| no per-symbol table is needed.                                    |
//+------------------------------------------------------------------+
double TH3RecorderBaseZone(const datetime tC, const int nbars)
{
   if(tC <= 0 || nbars <= 0) return 0.0;
   int cBar = iBarShift(NULL, 0, tC, false);
   if(cBar < 1) return 0.0;
   int total = iBars(NULL, 0);
   double hi = 0.0, lo = 0.0;
   for(int k = 1; k <= nbars; k++)
   {
      int i = cBar + k;
      if(i >= total) break;
      double h = iHigh(NULL, 0, i), l = iLow(NULL, 0, i);
      if(h <= 0.0 || l <= 0.0) continue;
      if(h > hi) hi = h;
      if(lo <= 0.0 || l < lo) lo = l;
   }
   if(hi <= 0.0 || lo <= 0.0 || hi <= lo) return 0.0;
   return hi - lo;
}

//+------------------------------------------------------------------+
//| P-TH3-REC-07 — THE LEG'S OWN PATH. ER = |CD| / sum|dClose|; 1 at |
//| a straight line. Closed bars only, so the row is reproducible.    |
//+------------------------------------------------------------------+
double TH3RecorderEfficiency(const double legCD, const datetime tC, const datetime tD)
{
   if(legCD <= 0.0 || tC <= 0 || tD <= 0) return 0.0;
   int cBar = iBarShift(NULL, 0, tC, false);
   int dBar = iBarShift(NULL, 0, tD, false);
   if(cBar <= dBar || dBar < 1) return 0.0;
   double path = 0.0;
   for(int i = cBar - 1; i >= dBar; i--)
   {
      double a = iClose(NULL, 0, i), b = iClose(NULL, 0, i + 1);
      if(a > 0.0 && b > 0.0) path += MathAbs(a - b);
   }
   return (path > 0.0 ? legCD / path : 0.0);
}

//+------------------------------------------------------------------+
//| P-TH3-REC-07 — A RULER AT ANOTHER TIMEFRAME, AS OF D.             |
//| ATR(14) of the LAST CLOSED bar before D, on tfMin.                |
//+------------------------------------------------------------------+
double TH3RecorderAtrTF(const int tfMin, const datetime at)
{
   if(tfMin <= 0 || at <= 0) return 0.0;
   int sh = iBarShift(NULL, tfMin, at, false);
   if(sh < 0) return 0.0;
   double a = iATR(NULL, tfMin, 14, sh + 1);
   if(a == EMPTY_VALUE || a <= 0.0) a = iATR(NULL, tfMin, 14, sh);
   if(a == EMPTY_VALUE || a <= 0.0) return 0.0;
   return a;
}

//+------------------------------------------------------------------+
//| P-TH3-REC-07 — ONE D IS ONE SAMPLE.                              |
//| A second press on the same structure used to append a row that   |
//| differed only by rounding (S003/S004), and a duplicate in a fit  |
//| is a weight, not a sample. The key is D's TIME + PRICE + the     |
//| BASE that was typed: same D with a different base is a different |
//| measurement, so it still writes.                                 |
//+------------------------------------------------------------------+
bool TH3RecorderDuplicate(const string csvPath, const string tDKey, const double pD,
                          const double basePipsIn)
{
   if(!FileIsExist(csvPath)) return false;
   int h = FileOpen(csvPath, FILE_READ | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE) return false;
   bool dup = false, first = true;
   double tol = Point * 0.5;
   while(!FileIsEnding(h))
   {
      string line = FileReadString(h);
      if(first) { first = false; continue; }             // header
      if(StringLen(line) < 8) continue;
      string cells[];
      int n = StringSplit(line, ',', cells);
      if(n < 34) continue;
      if(cells[9] != tDKey) continue;
      if(MathAbs(StringToDouble(cells[10]) - pD) > tol) continue;
      if(MathAbs(StringToDouble(cells[13]) - basePipsIn) > 0.15) continue;
      dup = true;
      break;
   }
   FileClose(h);
   return dup;
}

//+------------------------------------------------------------------+
//| P-TH3-REC-07 — A NEW COLUMN COUNT IS A MIGRATION, NOT A RESET.   |
//| The index is the only file that spans samples. When the header   |
//| gains columns, every row already on disk must be KEPT: it is     |
//| padded with empty cells, which a fit reads as absent (not zero), |
//| so yesterday's samples stay valid in today's schema. The one     |
//| exception is the pre-CSVLINE bug (one field per line, no commas  |
//| on the first line): those lines were never rows, and the folders |
//| still hold each sample, so that file is restarted.               |
//+------------------------------------------------------------------+
bool TH3RecorderEnsureHeader(const string csvPath)
{
   string hdr[];
   TH3DatasetHeader(hdr);
   string headerLine = TH3CsvLine(hdr);
   if(!FileIsExist(csvPath)) return true;
   int h = FileOpen(csvPath, FILE_READ | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE) return false;
   string lines[];
   int n = 0;
   while(!FileIsEnding(h))
   {
      string ln = FileReadString(h);
      if(StringLen(ln) < 2) continue;
      ArrayResize(lines, n + 1);
      lines[n] = ln;
      n++;
   }
   FileClose(h);
   if(n == 0) return true;
   if(lines[0] == headerLine) return true;             // already current
   int firstCommas = 0;
   for(int c = 0; c < StringLen(lines[0]); c++)
      if(StringGetCharacter(lines[0], c) == ',') firstCommas++;
   int want = TH3_DATASET_COLS - 1;
   int w = FileOpen(csvPath, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(w == INVALID_HANDLE) return false;
   FileWrite(w, headerLine);
   int kept = 0;
   if(firstCommas > 0)                                 // real rows: pad and keep
   {
      for(int i = 1; i < n; i++)
      {
         string ln = lines[i];
         int cm = 0;
         for(int c2 = 0; c2 < StringLen(ln); c2++)
            if(StringGetCharacter(ln, c2) == ',') cm++;
         while(cm < want) { ln += ","; cm++; }
         FileWrite(w, ln);
         kept++;
      }
   }
   FileClose(w);
   Print("[TH3 RECORDER] ", TH3_DATASET_DB_NAME, " migrated to ", TH3_DATASET_COLS,
         " columns: ", kept, " old row(s) kept" +
         (firstCommas > 0 ? " (padded with empty cells)." : " (old file was the one-field-per-line bug; folders kept)."));
   return true;
}

//+------------------------------------------------------------------+
//| P-TH3-REC-07 — A CLEARED DATASET RESTARTS THE COUNT.             |
//| The counter lives in a terminal global variable, not in the      |
//| folder, so wiping TH3_Dataset left the next sample numbered #009 |
//| instead of #001 — and a dataset that starts at 9 looks like one  |
//| with samples missing. An absent or empty index is the only       |
//| signal that the set is new, and it is unambiguous.               |
//+------------------------------------------------------------------+
bool TH3RecorderIndexFresh(const string csvPath)
{
   if(!FileIsExist(csvPath)) return true;
   int h = FileOpen(csvPath, FILE_READ | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE) return true;
   int size = (int)FileSize(h);
   FileClose(h);
   return (size <= 0);
}

#define TH3_PROJECT_SAMPLES  "Samples/TH3_Dataset"

// Where the project copy must land, stated in the log and in every TXT so
// the sync and any reviewer read the SAME string. One home for the path.
string TH3RecorderProjectDir()
{
   return TH3_PROJECT_SAMPLES;
}

//+------------------------------------------------------------------+
//| P-TH3-REC-03 — THE ONE-SECOND PROOF, IN THE MIDDLE.              |
//| A capture with no visible answer reads as a capture that did     |
//| nothing, so the press paints one centred label and clears it.    |
//| `Comment()` was the wrong instrument twice over: it writes in the |
//| corner (where the eye is not) and it PERSISTS, so the next       |
//| capture would overwrite a message that had already done its job. |
//|                                                                   |
//| ONE OBJECT, one second, then it is deleted. OBJ_LABEL with       |
//| CORNER=0 (centre) and an absolute XY seat is how a label is       |
//| centred in MT4 — ANCHOR alone moves the text, not the box, and a |
//| centred box is what «وسط صفحه» means. The delete is UNCONDITIONAL |
//| (the same call on success and on failure), so a failed export    |
//| still leaves nothing behind and a second press cannot stack two. |
//|                                                                   |
//| It is created AFTER the screenshot, so the PNG holds the chart   |
//| and not the receipt.                                              |
//|                                                                   |
//| P-TH3-REC-04 (2026-10-05) — NO SLEEP. The first version slept a   |
//| second after painting the label, and it showed NOTHING: MT4 paints |
//| when the event handler RETURNS, so a Sleep inside OnChartEvent    |
//| froze the whole terminal with the label still unpainted, and the   |
//| delete on the far side of the Sleep removed it before it ever      |
//| reached the screen. The trader saw a one-second freeze — which is  |
//| exactly the «چیزی نمیاد، فقط فریز» report. The label is created,   |
//| the handler returns (so it paints), and the DELETE is owed to      |
//| OnTimer, which the project already runs every 250 ms (P-PERF-16).  |
//| Nothing blocks; the label lives exactly one second of wall clock.  |
//+------------------------------------------------------------------+
#define TH3_REC_FLASH_MS  1000
#define TH3_REC_FLASH_XML  "Biotak_TH3_RecorderFlash"

//--- the deadline is the terminal's own clock, not a frame count: a
//--- tick-less chart still ages the label out through OnTimer.
static datetime g_th3FlashDue = 0;

void TH3RecorderFlashClear()
{
   g_th3FlashDue = 0;
   if(ObjectFind(0, TH3_REC_FLASH_XML) >= 0) ObjectDelete(0, TH3_REC_FLASH_XML);
   ChartRedraw();
}

//+------------------------------------------------------------------+
//| The 250 ms OnTimer beat that ages the label out. One comparison   |
//| per tick of wall clock; the object exists for exactly the second  |
//| the trader asked for and not a millisecond of the next press.     |
//+------------------------------------------------------------------+
void TH3RecorderFlashTick()
{
   if(g_th3FlashDue == 0) return;          // nothing owed: the common case, one compare
   if(TimeCurrent() < g_th3FlashDue) return;
   TH3RecorderFlashClear();
}

void TH3RecorderFlash(const string msg)
{
   int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(w <= 0 || h <= 0) { w = 1024; h = 768; }   // never divide by nothing

   //--- P-TH3-REC-05 (2026-10-05) — THE SEAT IS MEASURED, NOT GUESSED. A
   //--- fixed 420px box for a message whose length is now a few characters put
   //--- the text off-centre («از هر طرف»): the LABEL centres the TEXT on its
   //--- anchor, so a too-wide box moves the text off the chart's middle by
   //--- half the slack. So the box is sized FROM the string (7 px per char at
   //--- the 13px face, plus the padding OBJ_LABEL's border adds) and the anchor
   //--- is then placed at the exact middle of what is left.
   //--- P-TH3-REC-05: a mono face, because the box width is DERIVED from the
   //--- string length. A proportional face makes that arithmetic a guess, and
   //--- a guess is exactly what put the text off the middle before. The face is
   //--- the product's own (BioChromeFont) so the receipt matches every other
   //--- caption on the chart.
   int fontSize = 13;
   int tw = (StringLen(msg) * 7) + 30;      // 7 px/char + padding + the 3px border
   if(tw < 110) tw = 110;                    // never a sliver
   if(tw > w - 20) tw = w - 20;               // never wider than the chart
   int th = fontSize + 18;

   //--- re-press: clear the previous one FIRST, so a fast second press never
   //--- stacks two labels and the old text never survives into the new second.
   if(ObjectFind(0, TH3_REC_FLASH_XML) >= 0) ObjectDelete(0, TH3_REC_FLASH_XML);

   if(ObjectCreate(0, TH3_REC_FLASH_XML, OBJ_LABEL, 0, 0, 0))
   {
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_CORNER, 0);          // absolute
      //--- the middle of the CHART, on both axes, from the box's own size
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_XDISTANCE, (w - tw) / 2);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_YDISTANCE, (h - th) / 2);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_ANCHOR, ANCHOR_CENTER);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_FONTSIZE, fontSize);
      ObjectSetString(0, TH3_REC_FLASH_XML, OBJPROP_FONT, BioChromeFont(false));
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_COLOR, clrWhite);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_BGCOLOR, clrBlack);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_WIDTH, 3);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_BACK, false);       // on the graph
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, TH3_REC_FLASH_XML, OBJPROP_HIDDEN, true);
      ObjectSetString(0, TH3_REC_FLASH_XML, OBJPROP_TEXT, msg);
   }
   ChartRedraw();

   //--- the one second is OWED to OnTimer, not slept here. Returning now is
   //--- what lets MT4 paint the label at all (see the header).
   g_th3FlashDue = TimeCurrent() + 1;
}

//+------------------------------------------------------------------+
//| P-TH3-REC-14 (2026-11-15) — THE SWING THE LEG CAME FROM.          |
//|                                                                   |
//| The trader's model is ONE leg A->B plus a typed BASE, so the leg  |
//| itself and the base are the only inputs typed by hand. The        |
//| formula's other argument is the recovery ratio                  |
//|     rho = L / L_prior                                             |
//| and L_prior is NOT a second drawing: it is the last completed    |
//| pivot of the OPPOSITE kind BEFORE the leg's start — the same     |
//| number the offline exporter calls basePrevLeg                  |
//| (tools/th3-abcd-export.py:734: abs(pC - piv[k-1].price)).        |
//| Reading it from closed history is zero-lookahead (it is older    |
//| than the leg) and needs no click and no drawing.                  |
//|                                                                   |
//| The six-condition machine is the one that found D (P-TH3-REC-10), |
//| so the prior swing and the reversal are measured by ONE definition|
//| of "pivot". 0/false = the window holds no such pivot: the column  |
//| is written EMPTY, never 0, so a fit can tell absent from zero.    |
//+------------------------------------------------------------------+
bool TH3RecorderPriorSwing(const datetime tStart, const double pStart, const bool startIsHigh,
                           double &ampOut)
{
   ampOut = 0.0;
   if(tStart <= 0 || pStart <= 0.0) return false;
   int sShift = iBarShift(NULL, 0, tStart, false);
   if(sShift < 1) return false;
   //--- 1200 bars before the leg's start: a swing longer than that is not the
   //--- "swing into A" the formula means, and a bounded window keeps one press
   //--- cheap. The scan is anchored at tStart, so it never reads a bar of the leg.
   const int lookback = 1200;
   TH3PivotSix piv[];
   ArrayResize(piv, 2048);                 // P-TH3-REC-10: the scan writes out[count]
   int n = TH3SixPivotsScanTF(Period(), piv, 2048, lookback, tStart);
   if(n <= 0) return false;
   int bi = -1;
   datetime best = 0;
   for(int i = 0; i < n; i++)
   {
      if(!piv[i].valid) continue;
      if(piv[i].isHigh == startIsHigh) continue;   // the extreme the leg came FROM
      if(piv[i].time >= tStart) continue;          // strictly before the leg's start
      if(piv[i].time > best) { best = piv[i].time; bi = i; }
   }
   if(bi < 0) return false;
   double amp = MathAbs(pStart - piv[bi].price);
   if(amp <= 0.0) return false;
   ampOut = amp;
   return true;
}

//+------------------------------------------------------------------+
//| P-TH3-REC — the capture. One press, one sample.                  |
//| `patternName` is the ACTIVE pattern's name (the spec's call site  |
//| passes g_activeABCDPattern); an empty argument means "whatever is |
//| active", so a caller that has no name is answered, not refused.    |
//+------------------------------------------------------------------+
void TH3_ExportCurrentSample(const string patternName = "")
{
   string patName = (patternName != "") ? patternName : g_activeABCDPattern;
   if(patName == "")
   {
      Print("[TH3 RECORDER] no active pattern — place an ABCD first.");
      return;
   }
   TH3Pattern pat;
   if(!TH3PatternStoreGet(patName, pat) || pat.D.time <= 0 || pat.D.price <= 0)
   {
      Print("[TH3 RECORDER] active pattern has no D — nothing to export.");
      return;
   }
   double pip = GetCachedPipSize();
   if(!(pip > 0)) pip = Point;

   //--- the formula's own inputs, read exactly as the renderer reads them
   double legAB = MathAbs(pat.B.price - pat.A.price);
   double legBC = MathAbs(pat.C.price - pat.B.price);
   double legCD = MathAbs(pat.D.price - pat.C.price);
   double ratioBC_AB = (legAB > 0) ? legBC / legAB : 0.0;
   double ratioCD_BC = (legBC > 0) ? legCD / legBC : 0.0;
   // P-TH3-STEP-21: the dataset's K column carries the CONTINUOUS harmonic
   // order of the same wave-energy engine the chart draws with.
   double kFactor = TH3WaveHarmonicK(ratioCD_BC);
   double baseIn = TH3ManualBaseStep(inpTH3BaseRangePips, pip);   // 1:1, pips -> price
   int cdBars = TH3ClosedBars(pat.C.time, pat.D.time);
   // P-TH3-STEP-20: SAME owner rule as the chart — wave-energy octave,
   // floored at the bar-count owner. Under STEP-21 the owner is the
   // octave LABEL only; the step itself is rung-free.
   int ownerTF = TH3WaveOwnerTF(legAB, legCD);
   int barOwnerTF = TH3ClosedOwnerTF(cdBars);
   if(ownerTF <= 0 || ownerTF < barOwnerTF) ownerTF = barOwnerTF;
   double rung = TH3PatternStepRungTF(ownerTF);
   if(rung <= 0) rung = TH3PatternStepRung();
   //--- P-TH3-STEP-21: ONE arithmetic with the chart — the invariant
   //--- wave-energy master step (kinetic energy / phase-space
   //--- denominator / multi-wave dissipation / nested-base anchor).
   double waveEnergy = 0.0, waveScale = 1.0;
   double kinStep = TH3WaveKineticStep(legAB, legBC, legCD);
   //--- P-TH3-STEP-24: the SAME law the chart draws with — Step = 1.61 x ATR14
   //--- at the collision (the fitted law, n=4,184, judge 2026-11-15). The
   //--- octave is the no-ATR fallback, as on the chart. A sample recorded while
   //--- the chart used one formula and the dataset another is a sample nobody
   //--- can reproduce.
   //--- P-TH3-STEP-25: the SAME ruler as the chart — ATR14 on the OWNER TF, not
   //--- on the chart TF (M15 ATR under an H1 structure gave 8.4p where the
   //--- structure was trading 19.6p).
   int stepTF = (ownerTF > Period() ? ownerTF : Period());
   double baseUnit = TH3StepFromAtr(stepTF, pat.D.time);
   if(baseUnit <= 0.0)
      baseUnit = (legCD > 0.0 ? legCD / 8.0 : 0.0);
   if(baseUnit <= 0.0)
      baseUnit = TH3WaveMasterStep(legAB, legBC, legCD, cdBars, baseIn,
                                   waveEnergy, waveScale);
   //--- the exported components mirror the formula's own stages:
   //--- Step_Pattern = kinetic/dissipation, Step_Mother = normalised base.
   double stepPattern = (waveScale > 0.0 ? kinStep / waveScale : 0.0);
   double stepBase = (baseIn > 0.0)
                     ? TH3NormalizeNestedBase(baseIn, stepPattern)
                     : 0.0;
   if(baseUnit <= 0)
      baseUnit = (rung > 0) ? rung
                 : ((legCD > 0 ? legCD : legAB) * (GetCurrentTH3Frequency() / 100.0));
   //--- P-TH3-STEP-24: the leg/3 cap is gone (measured: it binds on 50.4% of
   //--- 4,184 legs and costs 4.1pp) — the recorded step is the drawn step.
   double stepProvisional = TH3StepFromAtr(0, pat.D.time);
   //--- the ladder, projected from D along the movement direction
    bool dirDown = TH3ImpulseUp(pat.C.time, pat.C.price, pat.D.time, pat.D.price);   // P-TH3-LEG-03: same rule as the draw
    double lv[7]; ArrayInitialize(lv, 0.0);   // the loop below fills all 7; the init only stills warning 60
   for(int li = 0; li < 7; li++)
      lv[li] = dirDown ? pat.D.price - ((li + 1) * baseUnit)
                       : pat.D.price + ((li + 1) * baseUnit);
   //--- the observed turn: DIAGNOSTIC ONLY. TH3HitPivotMeasure reads the
   //--- closed bars; P-TH3-STEP-16 forbids it from touching baseUnit, and
   //--- here it only fills MARKET_REACTION so the error margin is measured.
   double closedStep = 0, closedK = 0, closedRatio = 0;
   TH3ClosedStepFromLegs(pat.B.price, pat.C.price, pat.D.price, closedStep, closedK, closedRatio);
   TH3HitProof hp;
   bool hitOK = TH3HitPivotMeasure(pat.D.time, pat.D.price, dirDown, baseUnit, hp, closedStep);
   bool hasTurn = (hitOK && hp.deepestRungs > 0);
   double turnPx = hasTurn ? hp.tipPrice : 0.0;
   double errPips = hasTurn ? MathAbs(turnPx - lv[2]) / pip : 0.0;

   //--- the index. P-UI-142: per-SYMBOL, not per-chart — chart ids are
   //--- per-session, so a per-chart counter restarted at 1 after every restart
   //--- (and two charts of one symbol shared numbers). The chart key is adopted
   //--- once, then deleted; the symbol owns the count from here on.
   string gvName = "Biotak_TH3Sample_" + GetCachedSymbol();
   int idx = 0;
   if(GlobalVariableCheck(gvName)) idx = (int)GlobalVariableGet(gvName);
   string gvLegacy = "Biotak_TH3Sample_" + GetCachedChartIdStr();
   if(GlobalVariableCheck(gvLegacy))
   {
      int oldIdx = (int)GlobalVariableGet(gvLegacy);
      if(oldIdx > idx) idx = oldIdx;
      GlobalVariableDel(gvLegacy);
   }
   //--- P-TH3-REC-07: an empty index means the dataset was cleared; the count
   //--- restarts with it instead of continuing from a number nobody can see.
   if(TH3RecorderIndexFresh(TH3RecorderPath(TH3_DATASET_DIR, TH3_DATASET_DB_NAME, true)))
      idx = 0;
   idx++;
   if(idx > TH3_RECORDER_MAX)
   {
      Print("[TH3 RECORDER] dataset full (", TH3_RECORDER_MAX, ") — nothing written.");
      return;
   }

   bool dirsOk = false;
   TH3RecorderEnsureDirs(dirsOk);
   //--- P-TH3-REC-07: ONE D IS ONE SAMPLE (key: D time + price + typed base).
   //--- Checked BEFORE the folder, the shot and the counter, so a second press
   //--- costs nothing and cannot leave a half-written sample behind.
   string tDKey = TimeToString(pat.D.time);
   string dbPath = TH3RecorderPath(TH3_DATASET_DIR, TH3_DATASET_DB_NAME, dirsOk);
   if(TH3RecorderDuplicate(dbPath, tDKey, pat.D.price, baseIn / pip))
   {
      Print("[TH3 RECORDER] ", Symbol(), " ", tDKey, " pD=", DoubleToString(pat.D.price, Digits),
            " base=", DoubleToString(baseIn / pip, 1), "p is already in ", TH3_DATASET_DB_NAME,
            " — nothing written. (Same D with a different Base is a new sample.)");
      TH3RecorderFlash("ALREADY RECORDED");
      ThrottledChartRedraw();
      return;
   }
   datetime capAt = TimeCurrent();               // the press, not the D bar
   string sampleId = StringFormat("Sample_%03d", idx);
   string tfName   = TH3TfName(Period());
   string shotName = StringFormat("Sample_%03d_%s_%s.png", idx, Symbol(), tfName);
   string logName  = sampleId + ".txt";

   //--- P-TH3-DB (2026-10-05) - ONE FOLDER PER SAMPLE. The flat pair forced
   //--- a reader to join Sample_015.txt with Sample_015_EURUSD_M5.png by NAME
   //--- and then read its numbers out of prose; a sample nobody can take in
   //--- one glance is a sample nobody reviews. The folder is named from facts
   //--- the sample already carries - capture stamp, symbol, timeframe, counter
   //--- and pattern - so the tree sorts by time with no database at all, and
   //--- the name itself is the key a tool parses.
   string folderName = TH3SampleFolderName(capAt, Symbol(), tfName, idx, patName);
   string sampleDir  = TH3_DATASET_SAMPLES + "/" + folderName;
    bool sampleOk     = dirsOk && FolderCreate(sampleDir);   // bool answer: no dead `>= 0` test (warning 65)
   string shotPath, logPath, rowPath;
   if(sampleOk)
   {
      shotPath = sampleDir + "/" + shotName;
      logPath  = sampleDir + "/" + logName;
      rowPath  = sampleDir + "/sample.csv";
   }
   else
   {
      //--- a refused folder is NOT a lost sample: the flat pair still holds
      //--- the same three files, and the TXT says which mode wrote it.
      shotPath = TH3RecorderPath(TH3_DATASET_SHOTS, shotName, dirsOk);
      logPath  = TH3RecorderPath(TH3_DATASET_LOGS,  logName,  dirsOk);
      rowPath  = TH3RecorderPath(TH3_DATASET_LOGS,  sampleId + ".csv", dirsOk);
   }
   string csvPath = TH3RecorderPath(TH3_DATASET_DIR, TH3_DATASET_DB_NAME, dirsOk);

   //--- P-TH3-DB - THE ROW, BUILT ONCE AND WRITTEN TWICE. The sample's own
   //--- CSV travels with its folder; the global Dataset.csv is the one file a
   //--- reader can sort, filter and pivot without opening twenty folders. Both
   //--- come from THIS array and from the header TH3DatasetHeader() owns, so
   //--- the two copies cannot drift the way two hand-written headers do.
   //--- P-TH3-REC-07: the INPUTS and the INDEPENDENT LABEL, measured now (the
   //--- same definitions as the offline exporter, so a fit on Dataset.csv and a
   //--- fit on leg_dataset.csv are measuring the same quantity).
   double baseZonePx = TH3RecorderBaseZone(pat.C.time, cdBars);
   double atrChart   = TH3RecorderAtrTF(Period(), pat.D.time);
   double atrH1      = TH3RecorderAtrTF(60,   pat.D.time);
   double atrH4      = TH3RecorderAtrTF(240,  pat.D.time);
   double atrD1      = TH3RecorderAtrTF(1440, pat.D.time);
   double erLeg      = TH3RecorderEfficiency(legCD, pat.C.time, pat.D.time);
   double rTurn      = 0.0;
   int    barsTurn   = 0;
   double retTurn    = 0.0;
   bool   hasRTurn   = TH3RecorderPostMove(pat.D.time, pat.D.price, dirDown, rTurn, barsTurn, retTurn);
   //--- P-TH3-REC-14: the leg's START is C (the trader's A), so the extreme the
   //--- leg came from is the OPPOSITE of the collision's own type.
   bool   legStartIsHigh = (pat.D.price < pat.C.price);
   double priorAmp   = 0.0;
   bool   hasPrior   = TH3RecorderPriorSwing(pat.C.time, pat.C.price, legStartIsHigh, priorAmp);
   //--- ONE value stands in Base_PrevLeg_Pips: the ABCD swing (|C-B|) when the
   //--- pattern carries one, else the MEASURED swing into the leg's start. The
   //--- column NAME is a stored-data contract; the quantity is the same in both
   //--- models (the swing that led into the leg), which is what rho divides by.
   double prevLegPx  = (legBC > 0.0) ? legBC : (hasPrior ? priorAmp : 0.0);

   string row[];
   ArrayResize(row, TH3_DATASET_COLS);
   row[0]  = sampleId;
   row[1]  = TH3SampleDate(capAt);
   row[2]  = TH3SampleClock(capAt);
   row[3]  = TH3SampleStamp(capAt);
   row[4]  = Symbol();
   row[5]  = tfName;
   row[6]  = TH3TfName(ownerTF);
   row[7]  = TH3CsvField(patName);
   row[8]  = dirDown ? "down" : "up";
   row[9]  = TimeToString(pat.D.time);
   row[10] = DoubleToString(pat.D.price, Digits);
   row[11] = IntegerToString(Digits);
   row[12] = DoubleToString(pip, Digits);
   row[13] = DoubleToString(baseIn / pip, 1);
   //--- P-TH3-REC-11: THE LEG IS A->B. The struct still holds four points; in the
   //--- one-leg read the trader's two clicks ARE the leg (stored in C and D), so
   //--- the leg goes to Leg_AB and the ABCD-only columns are left EMPTY instead
   //--- of zero. Before this, the leg sat in Leg_CD and Leg_AB read 0 — a dataset
   //--- that looked like a pattern with a missing leg.
   bool singleLeg = (legAB <= 0.0 && legBC <= 0.0);
   row[14] = DoubleToString((singleLeg ? legCD : legAB) / pip, 1);
   row[15] = singleLeg ? "" : DoubleToString(legBC / pip, 1);
   row[16] = singleLeg ? "" : DoubleToString(legCD / pip, 1);
   row[17] = DoubleToString(ratioBC_AB, 3);
   row[18] = DoubleToString(ratioCD_BC, 3);
   row[19] = DoubleToString(kFactor, 3);
   row[20] = DoubleToString(stepBase / pip, 1);
   row[21] = DoubleToString(stepPattern / pip, 1);
   row[22] = DoubleToString(baseUnit / pip, 1);
   row[23] = DoubleToString(lv[0], Digits);
   row[24] = DoubleToString(lv[2], Digits);
   row[25] = DoubleToString(lv[4], Digits);
   row[26] = DoubleToString(lv[6], Digits);
   row[27] = hasTurn ? DoubleToString(turnPx, Digits) : "";
   row[28] = hasTurn ? DoubleToString(errPips, 1) : "";
    row[29] = hasTurn ? IntegerToString((int)hp.deepestRungs) : "0";   // explicit truncation, as before (warning 43)
   row[30] = sampleOk ? folderName : "";
   row[31] = logName;
   row[32] = shotName;
   //--- the rung is an INPUT (it gates the macro-span rule), so it belongs in the
   //--- row: a formula tuned without it is tuned on a guess.
   row[33] = DoubleToString(rung / pip, 1);
   //--- P-TH3-REC-07: the tuning columns. Empty (not 0) where the data does not
   //--- exist, so a fit can tell "absent" from "zero" — and 0 IS a real ER/ATR
   //--- only when the market never moved, which is not a sample.
   row[34] = (baseZonePx > 0.0) ? DoubleToString(baseZonePx / pip, 1) : "";
   //--- P-TH3-REC-14: in the one-leg model this column is no longer empty — it
   //--- carries the measured swing into the leg's start (the exporter's
   //--- basePrevLeg), which is the only way rho = L / L_prior can be fitted from
   //--- samples the trader actually typed. Empty when no pivot exists.
   row[35] = (prevLegPx > 0.0)  ? DoubleToString(prevLegPx / pip, 1)  : "";
   row[36] = (atrChart > 0.0)   ? DoubleToString(atrChart / pip, 2)   : "";
   row[37] = (atrH1 > 0.0)      ? DoubleToString(atrH1 / pip, 2)      : "";
   row[38] = (atrH4 > 0.0)      ? DoubleToString(atrH4 / pip, 2)      : "";
   row[39] = (atrD1 > 0.0)      ? DoubleToString(atrD1 / pip, 2)      : "";
   row[40] = (cdBars > 0)       ? IntegerToString(cdBars)             : "";
   row[41] = (erLeg > 0.0)      ? DoubleToString(erLeg, 3)            : "";
   row[42] = hasRTurn           ? DoubleToString(rTurn / pip, 1)      : "";
   row[43] = hasRTurn           ? IntegerToString(barsTurn)           : "";
   //--- P-TH3-REC-14: the label's second half, measured from price alone.
   row[44] = (hasRTurn && retTurn > 0.0) ? DoubleToString(retTurn / pip, 1) : "";

   //--- P-TH3-REC-02 (2026-10-05) — THE VIEW IS NOT OURS TO MOVE. The spec
   //--- said «center the chart on D», and this did: a ChartNavigate to 30 bars
   //--- before D plus a 0.5 s settle, so the capture showed a view the trader
   //--- never asked for — and on a chart whose D sits far back in history it
   //--- scrolled the whole screen to the left («دکمه m میزنم میره اول چارت»).
   //--- The trader has already framed the structure by hand; the capture's job
   //--- is to RECORD that frame, not to re-frame it. So the view is left alone
   //--- and the shot is one redraw away, with no Sleep either — a still chart
   //--- needs no settle, and the settle was the whole cost of the old path.
   ChartRedraw();

   //--- P-TH3-REC-04 (2026-10-05) — THE SHOT IS 1:1 WITH THE CHART, NOT A
   //--- STRETCH. The call passed a FIXED 1920x1080 while the chart is a
   //--- different size, and `WindowScreenShot` scales whatever it is given
   //--- into those numbers: the capture came out upscaled and soft, the caption
   //--- unreadable, and the exact price of a rung not legible off the picture —
   //--- which defeats the whole point of a dataset whose numbers have to be
   //--- checked against the pixels.
   //---
   //--- MEASURED on the user's own chart (2026-10-05, Samples 001/002): the
   //--- 1920x1080 PNGs held a plot area with the border at y=2 and y=1056 and
   //--- the caption plate 1018px tall — text rows of 9-12px, i.e. stretched
   //--- pixels, not rendered ones.
   //---
   //--- A HONEST LIMIT (the docs, docs.mql4.com/chart_operations/
   //--- windowscreenshot): the signature is
   //---   WindowScreenShot(filename, size_x, size_y, start_bar, scale, mode)
   //--- and it captures the CHART AREA ONLY — the toolbar, the Market Watch
   //--- and the desktop are outside what MQL4 can hand back. A true full-desktop
   //--- grab is not available from inside an indicator. What this now gives is
   //--- the widest TRUE capture: every bar, every rung and the caption at one
   //--- screen pixel per image pixel, sharp. `start_bar=0` pins the shot to the
   //--- bars currently on screen instead of the end-of-chart default, so the
   //--- frame the trader framed is the frame that is written.
   int shotW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int shotH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(shotW <= 0) shotW = 1920;   // never hand the API a zero width
   if(shotH <= 0) shotH = 1080;
   bool okShot = WindowScreenShot(shotPath, shotW, shotH, 0);

   int fh = FileOpen(logPath, FILE_WRITE | FILE_TXT | FILE_ANSI);
   bool okTxt = (fh != INVALID_HANDLE);
   if(okTxt)
   {
      FileWrite(fh, "SAMPLE_ID: " + sampleId);
      FileWrite(fh, "SYMBOL: " + Symbol());
      FileWrite(fh, "TIMEFRAME: " + TH3TfName(Period()));
      FileWrite(fh, "CAPTURE_TIME: " + TimeToString(capAt));
      FileWrite(fh, "CAPTURE_STAMP: " + TH3SampleStamp(capAt));
      FileWrite(fh, "DATETIME_D: " + TimeToString(pat.D.time));
      FileWrite(fh, "PATTERN: " + patName);
      FileWrite(fh, "SAMPLE_FOLDER: " + (sampleOk ? folderName : "(none - flat fallback)"));
      FileWrite(fh, "DATASET_PATH_MODE: " + (sampleOk ? "TH3_Dataset/Samples/<folder>/"
                                                     : "flat (FolderCreate refused)"));
      FileWrite(fh, "OWNER_TF: " + TH3TfName(ownerTF));
      FileWrite(fh, "COORDINATES:");
      FileWrite(fh, "  Point_A: {Price: " + DoubleToString(pat.A.price, Digits) + ", Time: " + TimeToString(pat.A.time) + "}");
      FileWrite(fh, "  Point_B: {Price: " + DoubleToString(pat.B.price, Digits) + ", Time: " + TimeToString(pat.B.time) + "}");
      FileWrite(fh, "  Point_C: {Price: " + DoubleToString(pat.C.price, Digits) + ", Time: " + TimeToString(pat.C.time) + "}");
      FileWrite(fh, "  Point_D: {Price: " + DoubleToString(pat.D.price, Digits) + ", Time: " + TimeToString(pat.D.time) + "}");
      //--- P-TH3-REC-11: the model's own names, so the folder reads A->B without
      //--- the reader translating the struct's four-point vocabulary.
      FileWrite(fh, "LEG_AB:");
      FileWrite(fh, "  A_Price: " + DoubleToString(singleLeg ? pat.C.price : pat.A.price, Digits) +
                     "   A_Time: " + TimeToString(singleLeg ? pat.C.time : pat.A.time));
      FileWrite(fh, "  B_Price: " + DoubleToString(pat.D.price, Digits) +
                     "   B_Time: " + TimeToString(pat.D.time));
      FileWrite(fh, "  Leg_AB_Pips: " + DoubleToString((singleLeg ? legCD : legAB) / pip, 1));
      FileWrite(fh, "  Source: " + (singleLeg ? "one leg (A and B only; the ABCD columns are empty)"
                                              : "four points (A,B,C,D)"));
      FileWrite(fh, "LEGS:");
      FileWrite(fh, "  Leg_AB_Pips: " + DoubleToString(legAB / pip, 1));
      FileWrite(fh, "  Leg_BC_Pips: " + DoubleToString(legBC / pip, 1));
      FileWrite(fh, "  Leg_CD_Pips: " + DoubleToString(legCD / pip, 1));
      FileWrite(fh, "  Ratio_BC_AB: " + DoubleToString(ratioBC_AB, 3));
      FileWrite(fh, "  Ratio_CD_BC: " + DoubleToString(ratioCD_BC, 3));
      FileWrite(fh, "  K_Factor: " + DoubleToString(kFactor, 3));
      FileWrite(fh, "MOTHER_PIVOT:");
      FileWrite(fh, "  Size_Pips: " + DoubleToString(baseIn / pip, 1));
      FileWrite(fh, "  Type: \"External_Historical_Shelf\"");
      FileWrite(fh, "FORMULA_OUTPUT:");
      FileWrite(fh, "  Step_Mother: " + DoubleToString(stepBase / pip, 1));
      FileWrite(fh, "  Step_Pattern: " + DoubleToString(stepPattern / pip, 1));
      FileWrite(fh, "  Wave_Energy: " + DoubleToString(waveEnergy / pip, 1));
      FileWrite(fh, "  Wave_ScaleFactor: " + DoubleToString(waveScale, 3));
      FileWrite(fh, "  Final_Step_BaseUnit: " + DoubleToString(baseUnit / pip, 1));
      //--- P-TH3-STEP-24: which law produced this ladder — the fitted ATR law
      //--- first, the octave only when there is no ATR to read.
      FileWrite(fh, "  Step_ATR_Law: " + DoubleToString(stepProvisional / pip, 1) +
                     "  (x" + DoubleToString(TH3_STEP_ATR_MULT, 2) +
                     " ATR14 at B; the fitted law, n=4184, 2026-11-15)");
      FileWrite(fh, "  Step_Octave_LegDiv8: " + DoubleToString(legCD / pip / 8.0, 1) +
                     "  (T3 = 3/8 of the leg; FALLBACK only, no ATR)");
      FileWrite(fh, "  Step_Used: " + DoubleToString(baseUnit / pip, 1) +
                     (MathAbs(baseUnit - stepProvisional) > Point * 0.5
                      ? "  (no ATR at B: octave/wave fallback)"
                      : "  (fitted ATR law at B; nothing read from the future)"));
      FileWrite(fh, "MODE: ATR LAW PRIMARY (P-TH3-STEP-24) — octave and wave are fallbacks");
      FileWrite(fh, "WALK_TF: " + TH3TfName(ownerTF) +
                     " (octave label; step is rung-free)");
      //--- P-TH3-REC-07: the fit inputs and the step-free label, in the TXT too,
      //--- so a sample can be argued about from its own folder without the CSV.
      FileWrite(fh, "FIT_INPUTS:");
      FileWrite(fh, "  Base_Zone_Pips: " + ((baseZonePx > 0.0) ? DoubleToString(baseZonePx / pip, 1) : "none"));
      FileWrite(fh, "  Base_PrevLeg_Pips: " + ((prevLegPx > 0.0) ? DoubleToString(prevLegPx / pip, 1) : "none"));
      FileWrite(fh, "  Base_PrevLeg_Source: " +
                     ((legBC > 0.0) ? "ABCD swing |C-B|" :
                      (hasPrior ? "measured swing into the leg's start (P-TH3-REC-14)" : "none")));
      FileWrite(fh, "  ATR14_Pips: " + ((atrChart > 0.0) ? DoubleToString(atrChart / pip, 2) : "none"));
      FileWrite(fh, "  ATR_H1_Pips: " + ((atrH1 > 0.0) ? DoubleToString(atrH1 / pip, 2) : "none"));
      FileWrite(fh, "  ATR_H4_Pips: " + ((atrH4 > 0.0) ? DoubleToString(atrH4 / pip, 2) : "none"));
      FileWrite(fh, "  ATR_D1_Pips: " + ((atrD1 > 0.0) ? DoubleToString(atrD1 / pip, 2) : "none"));
      FileWrite(fh, "  Bars_CD: " + IntegerToString(cdBars));
      FileWrite(fh, "  ER: " + ((erLeg > 0.0) ? DoubleToString(erLeg, 3) : "none"));
      FileWrite(fh, "LABEL_INDEPENDENT:");
      FileWrite(fh, "  R_Turn_Pips: " + (hasRTurn ? DoubleToString(rTurn / pip, 1) : "open (move not finished)"));
      FileWrite(fh, "  Bars_To_Turn: " + (hasRTurn ? IntegerToString(barsTurn) : ""));
      FileWrite(fh, "  Ret_Pips: " + ((hasRTurn && retTurn > 0.0) ? DoubleToString(retTurn / pip, 1) : "open"));
      FileWrite(fh, "  Definition: R = |B - next opposite confirmed pivot|; Ret = the next opposite");
      FileWrite(fh, "              pivot after it (S = min(R/3, Ret)). No step, no ladder.");
      if(pat.skeleton.valid)
         FileWrite(fh, "SKELETON: momentum=" + IntegerToString((int)pat.skeleton.momentum) +
                        " coverDepth=" + IntegerToString((int)pat.skeleton.coverDepth) +
                        " abSpeed=" + DoubleToString(pat.skeleton.abSpeed, 3));
      FileWrite(fh, "LADDER_TARGETS:");
      FileWrite(fh, "  Step_1: " + DoubleToString(lv[0], Digits));
      FileWrite(fh, "  Step_2_Mid: " + DoubleToString(lv[1], Digits));
      FileWrite(fh, "  Step_3_Target: " + DoubleToString(lv[2], Digits));
      FileWrite(fh, "  Step_4_Mid: " + DoubleToString(lv[3], Digits));
      FileWrite(fh, "  Step_5_Target: " + DoubleToString(lv[4], Digits));
      FileWrite(fh, "  Step_6_Mid: " + DoubleToString(lv[5], Digits));
      FileWrite(fh, "  Step_7_Target: " + DoubleToString(lv[6], Digits));
      FileWrite(fh, "MARKET_REACTION:");
      FileWrite(fh, "  Actual_Reversal_Low: " + (hasTurn ? DoubleToString(turnPx, Digits) : "none"));
      FileWrite(fh, "  Actual_Reversal_High: " + (hasTurn ? DoubleToString(turnPx, Digits) : "none"));
      FileWrite(fh, "  Error_Margin_Pips: " + DoubleToString(errPips, 1));
      FileWrite(fh, "  Against: " + sampleId + " Step_3_Target");
      FileWrite(fh, "SCREENSHOT: " + shotPath);
      //--- P-TH3-REC-04: the capture's own size, so a reader never has to guess
      //--- whether the PNG is 1:1 with the screen or a rescale of it.
      FileWrite(fh, "SCREENSHOT_SIZE: " + IntegerToString(shotW) + "x" + IntegerToString(shotH));
      FileWrite(fh, "SCREENSHOT_AREA: chart_only (MQL4 WindowScreenShot cannot reach the toolbar or desktop)");
      //--- P-TH3-REC-06: the project copy's name, so the file is findable from
      //--- the repo without knowing the sync tool. The terminal CANNOT write
      //--- there itself (FileOpen is sandboxed) — this is the pointer, not a
      //--- claim that it landed.
      FileWrite(fh, "PROJECT_COPY: " + TH3RecorderProjectDir() + "/Samples/" + folderName + "/" + shotName);
      FileWrite(fh, "PROJECT_COPY_LOG: " + TH3RecorderProjectDir() + "/Samples/" + folderName + "/" + logName);
      FileWrite(fh, "PROJECT_COPY_ROW: " + TH3RecorderProjectDir() + "/Samples/" + folderName + "/sample.csv");
      FileWrite(fh, "PROJECT_COPY_DB: " + TH3RecorderProjectDir() + "/" + TH3_DATASET_DB_NAME);
      FileClose(fh);
      fh = INVALID_HANDLE;
   }

   //--- the sample's own CSV: the header plus exactly one row, inside its folder.
   //--- P-TH3-CSVLINE: FileWriteArray wrote one FIELD PER LINE (measured: 68
   //--- lines for 34 columns), which the sync reads as a 1-column row. One row
   //--- is one comma-joined LINE, for the header and the row alike.
   bool okRow = false;
   int rh = FileOpen(rowPath, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(rh != INVALID_HANDLE)
   {
      string hdr[];
      TH3DatasetHeader(hdr);
      FileWrite(rh, TH3CsvLine(hdr));
      FileWrite(rh, TH3CsvLine(row));
      FileClose(rh);
      rh = INVALID_HANDLE;
      okRow = true;
   }

   //--- the global DB: the header on the empty file, then ONE appended row.
   //--- P-TH3-CSVLINE: the same one-line rule as the sample's own CSV.
   bool okCsv = false;
   int ch = FileOpen(csvPath, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(ch != INVALID_HANDLE)
   {
      string hdr[];
      TH3DatasetHeader(hdr);
      string headerLine = TH3CsvLine(hdr);
      if(FileSize(ch) == 0)
         FileWrite(ch, headerLine);
      else
      {
         //--- P-TH3-REC-07: a changed header is a MIGRATION, not a reset. The old
         //--- path truncated the whole index whenever the header changed, which
         //--- would have deleted every sample taken before today on the very
         //--- first 44-column press. TH3RecorderEnsureHeader pads instead.
         FileClose(ch);
         ch = INVALID_HANDLE;
         TH3RecorderEnsureHeader(csvPath);
         ch = FileOpen(csvPath, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI);
      }
      if(ch != INVALID_HANDLE)
      {
         FileSeek(ch, 0, SEEK_END);
         FileWrite(ch, TH3CsvLine(row));
         FileClose(ch);
         ch = INVALID_HANDLE;
         okCsv = true;
      }
   }
   if(okShot && okTxt && okRow && okCsv)
   {
      //--- the counter advances only on a COMPLETE export, so a retry cannot
      //--- reuse a number whose PNG or row is already on disk
      GlobalVariableSet(gvName, idx);
      //--- P-TH3-REC-05: the ON-SCREEN receipt is short and LATIN, and the long
      //--- form stays in the journal and the TXT. Two reasons for the alphabet:
      //--- MT4 does not render Persian reliably on OBJ_LABEL (no on-chart label
      //--- in this whole product carries Persian — every one is Latin), and a
      //--- receipt a trader cannot read is no receipt. A receipt is read in a
      //--- glance, not parsed, and every character here is one the box has to
      //--- be sized around (see TH3RecorderFlash).
      string msg = StringFormat("SAVED  #%03d", idx);
      //--- P-TH3-REC-03: the proof is ON the screen, for ONE second, in the
      //--- MIDDLE. `Comment()` writes into the corner, where the eye is not and
      //--- where the next capture overwrites it — a press with no visible answer
      //--- reads as a press that did nothing. A centred label that clears itself
      //--- says «گرفته شد» without becoming furniture. Created after the shot,
      //--- so it never lands in the PNG.
      TH3RecorderFlash(msg);
      Print(msg);
   }
   else
   {
      if(fh != INVALID_HANDLE) FileClose(fh);
      string bad = StringFormat("FAILED #%03d  png:%s txt:%s row:%s db:%s",
                                idx, (okShot ? "ok" : "X"), (okTxt ? "ok" : "X"),
                                (okRow ? "ok" : "X"), (okCsv ? "ok" : "X"));
      Print("[TH3 RECORDER] Sample #", idx, " FAILED (shot=", okShot, " txt=", okTxt,
            " row=", okRow, " db=", okCsv, ") — nothing advanced.");
      //--- P-TH3-REC-03: the FAILURE gets the same one second. A silent miss is
      //--- the exact case the user cannot diagnose — the press looked identical
      //--- to the working one. The counter is deliberately NOT advanced.
      TH3RecorderFlash(bad);
      Print(bad);
   }
   //--- P-TH3-REC-03: the flash is gone either way, and this redraw is what
   //--- removes the last frame of it, so no label survives the press.
   ThrottledChartRedraw();
}

#endif // TH3_RECORDER_MQH
