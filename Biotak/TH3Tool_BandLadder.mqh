// TH3Tool_BandLadder.mqh — P-TH3-BAND-04 (2026-11-19): THE B BOX IS A LADDER ON
// ITS OWN — no ABCD pattern required.
//
// The report: «باکس نیازی به رسم پترن نداشته باشه دیگه» + «رابط گام در همونجا هم
// بیاد که دقیقا مثل همون سطوح رسم بشه». The ABCD ladder is a consequence of a
// PLACED pattern (TH3Renderer_B projects every rung from D), and
// UpdateAllTH3Objects returns on `patCount <= 0` — so a chart carrying only a B
// box drew NOTHING. This module is the box's own family: it renders from the
// editor band's two anchors alone, so the box is a complete surface.
//
// THE LAW — one ratio, the level family's own (docs/contract.md:1039, P-ZB-23):
//   P = the box's height                  (the band, exactly what the box draws)
//   S = 2 * P                             (the step: the box doubled — P-TH3-BAND-03)
//   levels at centre +/- k*S, both sides   (a box has no direction)
//   |k| odd -> a Step: its own hue + a band of height P, |k| in 1/3/5/7/9 (P-TH3-BAND-05/06)
//   |k| even -> the mid rung: grey, dotted, no band (its band is swept)
//   the rung's caption = Step+n, its distance and the band, in pips
//   the box's own caption = P=.. S=..      (the two numbers the ladder is built from)
//
// The ABCD ladder is NOT replaced — both families coexist (the user's answer).
// This one answers the BOX's writers only: the B commit, the two live drags, the
// typed row, the band's delete, plus ONE probe at the top of UpdateAllTH3Objects
// so a settings row that repaints TH3 re-renders this too.
//
// COST: a still frame costs ZERO writes. The memo keys on (centre, height, span,
// ink) and returns before touching an object; the band's own style/colour rows
// are part of the key, so a row change re-inks instead of being skipped.
//
// P-TH3-BAND-07 (2026-11-20) — THE LADDER FOLLOWS THE HAND, NOT THE RELEASE.
// The report: «این step ها … همون لحظه که باکس ریسایز میکنم اونها بره و جابجا
// بشه … الان وقتی که موس رو بر میدارم جابجا میشه». MEASURED MT4 fact: while the
// terminal drags an object it does NOT report CHARTEVENT_OBJECT_DRAG — that event
// is the mouse-UP. Every live follow built on it is therefore a RELEASE follow,
// which is exactly the picture the user described. The terminal DOES write the
// dragged object's own anchors on every step (that is how it draws it) and the
// MOUSE_MOVE stream IS delivered while the button is down, so the follow reads the
// band on THAT stream: `TH3BaseLadderGeometryMoved` (four reads, four compares)
// answers "did the hand move the box" before the render is asked at all.
#ifndef TH3_TOOL_BANDLADDER_MQH
#define TH3_TOOL_BANDLADDER_MQH

#define TH3_BXL_PREFIX "TH3_BASE_Ladder_"   // under TH3_BASE_ on purpose: the deinit sweep already owns that prefix
// P-TH3-BAND-06 (2026-11-19): NINE STEPS PER SIDE («استپ7 نداره چرا تا 9 تا باشه
// اوکی»). The side was 6, so the highest odd rung was 5 — Step7 could not exist,
// by arithmetic and not by a missing hue. Nine makes the odd rungs 1/3/5/7/9 on
// each side of the box (18 rungs, 10 of them Steps).
#define TH3_BXL_SIDE   9                    // rungs each side: 19 levels, level 0 = the box itself

// P-TH3-BAND-08 (2026-11-20) — THE BOX'S OWN CAPTION IS A GLANCE, AT THE RIGHT
// OF THE BOX. The report (his frame): `P=2.4p S=4.8p` straddled the dashed top
// border at the left edge — «این اطلاعات جای بهتری باشه», then «سمت راست باکس
// بیاد» — and «بعد دو ثانیه مثل بقیه بره», i.e. every other readout leaves after
// a couple of seconds (the leg plate's 2 s, P-LM-09; the base note's
// BK_INFO_GRACE_MS = 2000). So the caption rides the box's own RIGHT anchor above
// the top line, it is armed on every frame that CHANGED the ladder (a resize, a
// re-ink — the render's own memo already gates that), and it is taken down by
// `TH3BaseLadderCaptionSweep` on the 250 ms clock of the Full entry
// (Lite compiles `TH3Tool.mqh` out — TH3TOOL-ON — so that tree has no caption).
// A still box therefore costs one compare per beat, and the caption
// comes back on the next change of the box it describes.
#define TH3_BXL_CAPTION_MS 2000   // ms the P=/S= caption stays up

string s_th3BxlKey = "";   // the render's memo: geometry + span + ink, "" = nothing on the chart
uint   s_th3BxlCapUntil = 0;   // P-TH3-BAND-08: 0 = no caption to expire (wrap-safe deadline)
string s_th3BxlInk = "";   // P-TH3-BAND-07: the ink half alone — unchanged ink skips six writes per rung
// P-TH3-BAND-07: the band's own anchors as the last pass READ them. The move
// stream asks this pair of the memo, never the memo itself: a held move must cost
// four property reads and four compares, not two DoubleToString/TimeToString
// conversions and an eight-field StringFormat (that is the still-frame cost of the
// render, and a hand drags at ~100 events a second).
datetime s_th3BxlT1 = 0, s_th3BxlT2 = 0;
double   s_th3BxlP1 = 0.0, s_th3BxlP2 = 0.0;

// P-TH3-BAND-07 — THE WITNESS NO BUILD SWITCH CAN COMPILE AWAY (P-UI-230-W's shape,
// `ZBWitness`). `DrawStripDiagEmit` is a NOP in a shipped build (P-PERF-181), so the
// ONE fact this fix stands on — "does the terminal publish the dragged box's anchors
// WHILE the button is down?" — could not be answered by the diag channel, and a
// follow built on a stale read would be a silent no-op with a green compile.
// This writer owns its own file, opens it with FILE_SHARE_READ and flushes per line
// (P-LOG-3), and it is RATE-BOUNDED: at most one line per 500 ms of HELD move and
// ZERO lines while still. A resize costs two lines a second; the sequence of p1/p2
// changing with the button down IS the proof that the follow is live.
uint s_th3BxlWitMs = 0;
void TH3BaseLadderWitness(const string line)
{
   static int h = INVALID_HANDLE;
   if(h == INVALID_HANDLE)
      h = FileOpen("biotak_bxl_" + Symbol() + "_" + IntegerToString(ChartID()) + ".txt",
                   FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ);
   if(h == INVALID_HANDLE) return;
   FileWrite(h, line);
   FileFlush(h);
}

// Did the hand move the box since the ladder was last rendered? The band's LIVE
// anchors are the truth (never the saved number: while a drag runs the number is
// still the old one until the release). A missing band answers false — the
// render's own ObjectFind guard owns the sweep, not this probe.
bool TH3BaseLadderGeometryMoved()
{
   datetime t1 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 0);
   datetime t2 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 1);
   double   p1 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
   double   p2 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
   if(t1 <= 0 || t2 <= 0 || p1 <= 0.0 || p2 <= 0.0) return false;
   bool moved = (t1 != s_th3BxlT1 || t2 != s_th3BxlT2 || p1 != s_th3BxlP1 || p2 != s_th3BxlP2);
   if(moved)
   {
      uint now = GetTickCount();
      if(s_th3BxlWitMs == 0 || now < s_th3BxlWitMs || now - s_th3BxlWitMs >= 500)
      {
         s_th3BxlWitMs = now;
         TH3BaseLadderWitness("[P-TH3-BAND-07] live t1=" + TimeToString(t1) +
                              " p1=" + DoubleToString(p1, GetCachedDigits()) +
                              " t2=" + TimeToString(t2) +
                              " p2=" + DoubleToString(p2, GetCachedDigits()));
      }
   }
   return moved;
}

string TH3BaseLadderName(const string tag, const int k)
{
   return TH3_BXL_PREFIX + tag + (k < 0 ? "D" : "U") + IntegerToString(k < 0 ? -k : k);
}

// The ink half of the memo: every input the painter READS. A row that changes
// one of them must re-ink even when the geometry did not move.
string TH3BaseLadderInkKey()
{
   return StringFormat("%d|%d|%d|%d|%d|%d|%d|%d",
                       (int)inpTH3Color, (int)inpTH3ZoneColor,
                       inpTH3ZoneTransparency, (int)inpTH3ZoneStyle,
                       (int)inpTH3ZoneBorderStyle, inpTH3ZoneBorderWidth,
                       (int)inpTH3LabelPosition, (int)inpABCDExtendCD);
}

// P-TH3-BAND-05 (2026-11-19) — THE OLD TH3 TOOLS' STEP LAW, AS THE SHIPPED LOOK.
//
// The report: «رنگ سطوح مثل قدیم th3 tools بزار» then «رنگها اینطوری باشه استایل
// ها و غیره», carrying the old tool's own EURUSD Monthly frame: Step1 blue,
// Step3 orange, Step5 green, Step7 brown, every EVEN step a grey DOTTED line
// with NO band, and a caption that names the step, its distance and the band:
// `Step1 (553.4) ==========182.6`.
//
// That is not a new palette — it is the law this project already recorded when
// it rebuilt the ladder (`TH3Renderer_B.mqh:1204-1211` and `:1236`): odd rungs
// wear `{DodgerBlue, OrangeRed, LimeGreen, Brown}`, even rungs ride with "another
// ink". The box ladder shipped one ink for all 13 rungs; this restores the old
// identity on it.
//
//   |k| odd  -> a Step: 1 blue, 3 orange, 5 green, 7 brown, 9 blue again (the
//               old spec's FOUR target inks cycle; P-TH3-BAND-06 set the side to
//               9, so 9 is the one Step that repeats a hue)
//   |k| even -> the mid rung: grey, dotted, and its band is SWEPT (old chart
//               shows a fill only on a colored step)
//
// THE TWO COLOUR ROWS STILL WIN. `inpTH3Color` / `inpTH3ZoneColor` are the
// user's own decision: the moment either leaves its shipped seat the ladder
// returns to the row's single ink and every rung is banded again (today's look
// verbatim) — a control that stops answering is worse than a default nobody
// likes.
bool TH3BaseLadderPalette()
{
   return (inpTH3Color == clrDarkBlue && inpTH3ZoneColor == clrNONE);
}

bool TH3BaseLadderIsStep(const int k)
{
   int n = (k < 0 ? -k : k);
   return ((n % 2) == 1);
}

color TH3BaseLadderStepHue(const int k)
{
   int n = (k < 0 ? -k : k);
   switch(((n - 1) / 2) % 4)
   {
      case 0:  return clrDodgerBlue;   // Step 1
      case 1:  return clrOrangeRed;    // Step 3 — the primary target
      case 2:  return clrLimeGreen;    // Step 5 — the macro milestone
      default: return clrBrown;        // Step 7 — the exhaustion level
   }
}

// One family, one sweep: the rung lines, the bands AND the bands' border
// segments (`_B_Top/_B_Bottom/_B_Left`, born by ZoneFactory under the same
// prefix) and the box caption. Called at OFF, at the band's delete and at attach.
void TH3BaseLadderSweep()
{
   ObjectsDeleteAll(0, TH3_BXL_PREFIX);
   s_th3BxlKey = "";
   s_th3BxlInk = "";                       // P-TH3-BAND-07: a rebuilt family is re-inked
   s_th3BxlT1 = 0; s_th3BxlT2 = 0;         // ...and the probe has no anchors to compare
   s_th3BxlP1 = 0.0; s_th3BxlP2 = 0.0;
   s_th3BxlCapUntil = 0;                   // P-TH3-BAND-08: the caption died with the family
}

// P-TH3-BAND-08 — THE CAPTION'S VISIT, ON THE CLOCK BOTH ENTRIES ALREADY RUN.
// One question while the deadline is armed or nothing is on the chart, one
// delete + one frame when the 2 s run out (asked through the wrap-safe owner,
// TickDeadlinePending — [tick-wrap]). It runs BEFORE any heal of this family, so
// nothing can put the caption back after its visit ended: the next frame that
// CHANGES the ladder re-arms the clock in the render below.
void TH3BaseLadderCaptionSweep()
{
   if(s_th3BxlCapUntil == 0) return;                       // nothing to expire
   if(TickDeadlinePending(s_th3BxlCapUntil)) return;       // still visiting
   s_th3BxlCapUntil = 0;
   if(ObjectDelete(0, TH3_BXL_PREFIX + "Label"))
      ThrottledChartRedraw();                              // the visit's end paints like its start
}

void TH3BaseLadderRender()
{
   // The F mute owns the chart (P-UI-160b): its walk masks this family, and a
   // render underneath it would re-create what the mute swept.
   if(IsIndicatorHidden()) return;
   // The BAND is the seat, never the saved number: while a B drag draws one the
   // number is still 0 until the release, and its LIVE geometry is the truth.
   // A box that is gone takes its ladder with it (Touch rule 2).
   if(ObjectFind(0, TH3_BASE_EDITOR) < 0) { TH3BaseLadderSweep(); return; }

   datetime t1 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 0);
   datetime t2 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 1);
   double   p1 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
   double   p2 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
   if(t1 <= 0 || t2 <= 0 || p1 <= 0.0 || p2 <= 0.0) { TH3BaseLadderSweep(); return; }

   double top    = MathMax(p1, p2);
   double bot    = MathMin(p1, p2);
   double box    = top - bot;                 // P: the box IS the band
   double centre = 0.5 * (top + bot);         // level 0 = the box's own centre
   if(!(box > 0.0) || !MathIsValidNumber(box) || !MathIsValidNumber(centre))
   { TH3BaseLadderSweep(); return; }

   double pip = GetCachedPipSize();
   if(!(pip > 0.0)) pip = Point;
   if(!(pip > 0.0)) return;

   double   step = 2.0 * box;                 // S: the step is the box doubled (P-TH3-BAND-03)
   datetime tL   = (t1 < t2 ? t1 : t2);
   datetime tBR  = (t1 > t2 ? t1 : t2);              // P-TH3-BAND-08b: the box's own RIGHT edge
   datetime tR   = tL + (datetime)(100 * PeriodSeconds());   // P-TH3-ZONE-03/05: the band trades forward
   if(tR <= tL) return;

   // P-TH3-BAND-07: the anchors this pass is about to render FROM are the ones the
   // move-stream probe will compare against. Stored before the memo returns, so a
   // still frame leaves them correct too.
   s_th3BxlT1 = t1; s_th3BxlT2 = t2; s_th3BxlP1 = p1; s_th3BxlP2 = p2;

   string ink = TH3BaseLadderInkKey();
   string key = DoubleToString(centre, 8) + "|" + DoubleToString(box, 8) + "|" +
                TimeToString(tL) + "|" + TimeToString(tR) + "|" + ink;
   // A still frame costs zero writes; the rung probe is what heals a family the
   // deinit (or an older build) swept under a memo that survived it.
   bool familyAlive = (ObjectFind(0, TH3BaseLadderName("L_", 1)) >= 0);
   if(key == s_th3BxlKey && familyAlive) return;
   // P-TH3-BAND-07: a family that had to be REBUILT wears none of our ink yet, so
   // the ink is written with it. A pass whose ink key is unchanged — the live drag,
   // the typed row, a resize — skips the six per-rung colour/style writes: those
   // objects already carry them, so the OUTPUT is byte-identical and the pass is
   // ~110 terminal calls cheaper, which is what lets a drag pay a frame per step.
   bool inkSame = (familyAlive && ink == s_th3BxlInk);

   int   digits  = GetCachedDigits();
   color lineInk = TH3InkForChart(inpTH3Color);
   bool  bandFill = (inpTH3ZoneStyle != TH3_ZONE_BOX_EMPTY);
   bool  bandEdge = (inpTH3ZoneStyle != TH3_ZONE_BOX_FILLED);
   // P-TH3-BAND-05: the shipped palette, or the two colour rows' one ink.
   bool  pal      = TH3BaseLadderPalette();
   color rowInk   = TH3InkForChart((inpTH3ZoneColor == clrNONE) ? inpTH3Color : inpTH3ZoneColor);
   int   rungN = 0, bandN = 0;   // the witness' own count: what this pass really put on the chart

   for(int k = -TH3_BXL_SIDE; k <= TH3_BXL_SIDE; k++)
   {
      if(k == 0) continue;                    // level 0 IS the box — it already wears the band
      double lvl = centre + (double)k * step;
      if(lvl <= 0.0) continue;
      double zTop = NormalizeDouble(lvl + 0.5 * box, digits);
      double zBot = NormalizeDouble(lvl - 0.5 * box, digits);
      if(zBot <= 0.0) continue;

      // P-TH3-BAND-05: THIS rung's identity. Odd = a Step, it owns a band in
      // its own hue; even = the mid rung, grey + dotted, and no band at all.
      bool  isStep    = TH3BaseLadderIsStep(k);
      bool  born      = false;                // P-TH3-BAND-07: did THIS pass create the rung?
      color rungInk   = pal ? TH3InkForChart(isStep ? TH3BaseLadderStepHue(k) : clrGray)
                            : lineInk;
      int   rungStyle = (pal && !isStep) ? (int)STYLE_DOT : (int)STYLE_SOLID;

      // The band first: a surface is born under the ink it hosts (P-LOG-10 law 2).
      if(!pal || isStep)
      {
         SZoneCreationRequest req = ZoneRequestNew();
         req.name                = TH3BaseLadderName("Z_", k);
         req.topPrice            = zTop;
         req.bottomPrice         = zBot;
         req.zoneColor           = (pal ? rungInk : rowInk);
         req.transparency        = inpTH3ZoneTransparency;
         req.borderTransparency  = inpTH3ZoneTransparency;   // the edge follows its own band unless a row says otherwise
         req.filled              = bandFill;
         req.outline             = bandEdge;
         req.borderStyle         = inpTH3ZoneBorderStyle;
         req.borderWidth         = inpTH3ZoneBorderWidth;
         req.startTime           = tL;
         req.endTime             = tR;
         CreateZone(req);                        // the level family's own band (one ratio, one painter)
         bandN++;
      }
      else
      {
         // An older build banded every rung: the mid rung sweeps its own
         // family, so the chart matches the law and not the previous frame.
         string midBand = TH3BaseLadderName("Z_", k);
         if(ObjectFind(0, midBand) >= 0) DeleteZone(midBand);
      }

      // Then the rung. The caption names the step, its distance and the band —
      // the old tool's own reading order (`TH3Renderer_B.mqh:1339`).
      string ln  = TH3BaseLadderName("L_", k);
      string txt = StringFormat("Step%s%d (%.1f) ========%.1f",
                                (k > 0 ? "+" : "-"), (k < 0 ? -k : k),
                                MathAbs((double)k) * step / pip, box / pip);
      if(ObjectFind(0, ln) < 0)
      {
         if(ObjectCreate(0, ln, OBJ_FIBO, 0, tL, lvl, tR, lvl))
         {
            ObjectSetInteger(0, ln, OBJPROP_WIDTH, 1);
            ObjectSetInteger(0, ln, OBJPROP_LEVELWIDTH, 1);
            ObjectSetInteger(0, ln, OBJPROP_RAY_RIGHT, inpABCDExtendCD);
            ObjectSetInteger(0, ln, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, ln, OBJPROP_LEVELS, 1);
            ObjectSetDouble(0, ln, OBJPROP_LEVELVALUE, 0, 0.0);
            born = true;      // P-TH3-BAND-07: a NEW rung wears no ink yet — see below
         }
      }
      else
      {
         ObjectMove(0, ln, 0, tL, lvl);
         ObjectMove(0, ln, 1, tR, lvl);
      }
      // The ink and the stroke sit on the object, not on its birth: a colour
      // row (or a palette flip) re-inks without a re-birth, and the memo above
      // has already returned on a still frame, so this is free when still.
      // P-TH3-BAND-07: and a pass whose INK did not change skips all six writes —
      // the object already wears them, so the pixels cannot differ. A rung this
      // pass CREATED is the one exception: it wears nothing yet, so skipping its
      // ink would leave a bare line (Touch rule 4: degrade to the old look, never
      // to nothing).
      if(!inkSame || born)
      {
         ObjectSetInteger(0, ln, OBJPROP_COLOR, rungInk);
         ObjectSetInteger(0, ln, OBJPROP_LEVELCOLOR, rungInk);
         ObjectSetInteger(0, ln, OBJPROP_STYLE, rungStyle);
         ObjectSetInteger(0, ln, OBJPROP_LEVELSTYLE, rungStyle);
      }
      if(inpTH3LabelPosition != TH3_LABEL_HIDDEN)
         ObjectSetString(0, ln, OBJPROP_LEVELTEXT, 0, txt);
      rungN++;
   }

   // The box's own caption: the two numbers the whole ladder is built from, on
   // the object the user drags (so a resize reads its own consequence).
   // P-TH3-BAND-08b: it sits at the RIGHT of the box, above the top edge
   // (ANCHOR_RIGHT_LOWER on the box's own right anchor, so the text ends at the
   // frame's right corner and still clears the dashed border his frame showed it
   // straddling) and it is a 2 s VISITOR: every frame that reaches here changed
   // the ladder, so this arm IS the re-arm, and TH3BaseLadderCaptionSweep takes
   // it down on the 250 ms clock. The anchor is written on the EXISTING path too
   // — a chart restored after a killed terminal carries an older build's anchor,
   // and Touch rule 4 says heal, never leave it on the line.
   string lab = TH3_BXL_PREFIX + "Label";
   if(inpTH3LabelPosition == TH3_LABEL_HIDDEN)
   {
      ObjectDelete(0, lab);
      s_th3BxlCapUntil = 0;
   }
   else
   {
      bool labHere = (ObjectFind(0, lab) >= 0);
      if(!labHere)
      {
         labHere = ObjectCreate(0, lab, OBJ_TEXT, 0, tBR, top);
         if(labHere)
         {
            ObjectSetInteger(0, lab, OBJPROP_COLOR, lineInk);
            ObjectSetInteger(0, lab, OBJPROP_FONTSIZE, 8);
            ObjectSetInteger(0, lab, OBJPROP_SELECTABLE, false);
         }
      }
      else
         ObjectMove(0, lab, 0, tBR, top);
      if(labHere)
      {
         ObjectSetInteger(0, lab, OBJPROP_ANCHOR, ANCHOR_RIGHT_LOWER);
         ObjectSetString(0, lab, OBJPROP_TEXT,
                         StringFormat("P=%.1fp  S=%.1fp", box / pip, step / pip));
         s_th3BxlCapUntil = GetTickCount() + TH3_BXL_CAPTION_MS;
      }
      else
         s_th3BxlCapUntil = 0;
   }

   s_th3BxlKey = key;
   s_th3BxlInk = ink;      // P-TH3-BAND-07: the ink this family now wears
#ifndef BUILD_LITE
   // The witness is the FLUSHED channel (P-LOG-3), and it is emitted once per
   // CHANGED frame - a still frame returns above and pays nothing for it. It
   // answers the only question a report can raise about this surface: how many
   // rungs the box put on the chart, at what P/S, and where level 0 sits.
   DrawStripDiagEmit("[P-TH3-BAND-05] box=" + DoubleToString(box / pip, 1) +
                     "p P=" + DoubleToString(box / pip, 1) +
                     " S=" + DoubleToString(step / pip, 1) +
                     "p centre=" + DoubleToString(centre, digits) +
                     " rungs=" + IntegerToString(rungN) +
                     " bands=" + IntegerToString(bandN) +
                     " side=" + IntegerToString(TH3_BXL_SIDE) +
                     " style=" + IntegerToString((int)inpTH3ZoneStyle) +
                     " edge=" + IntegerToString((int)bandEdge) +
                     " fill=" + IntegerToString((int)bandFill) +
                     " step1=" + IntegerToString((int)TH3BaseLadderStepHue(1)) +
                     " palette=" + IntegerToString(TH3BaseLadderPalette()) +
                     " tL=" + TimeToString(tL) +
                     " spanH=" + IntegerToString((int)((tR - tL) / 3600)));
#endif
   // P-DRAW-127's law, on this surface: the pass that CHANGED the ladder owns
   // its frame. A still frame returns above and pays nothing.
   ThrottledChartRedraw();
}

#endif // TH3_TOOL_BANDLADDER_MQH
