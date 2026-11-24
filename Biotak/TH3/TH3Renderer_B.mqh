// TH3Renderer_B.mqh - TH3Renderer.mqh split 2026-09-29: exact lines 969-2355, byte-identical, zero renames.
#ifndef TH3_RENDERER_B_MQH
#define TH3_RENDERER_B_MQH

//+------------------------------------------------------------------+
//| P-TH3-DRAG-01 — WHERE THE DRAGGABLE MARKER IS PAINTED.           |
//| The arrow sits just outside its candle, while the ANCHOR is the  |
//| pivot's price. The drag therefore cannot read the marker's price  |
//| as the new pivot (that is the paint offset, and every drag added  |
//| it again -- the leg walked away instead of following the hand).   |
//| ONE owner: the paint loop below seats the arrow with this, and    |
//| the drag turns «where the terminal put the marker» back into a    |
//| travel by asking the same function where it WAS.                 |
//| A LEG is the measure tool's picture: its two handles sit ON the   |
//| pivots (onAnchor), so the dot the hand grabs IS the anchor.       |
//+------------------------------------------------------------------+
double TH3PointSeatPrice(const datetime t, const double p, const double pipSize,
                         const bool onAnchor = false)
{
    if(onAnchor) return p;
    int barIndex = iBarShift(NULL, 0, t);
    if(barIndex < 0) return p;
    double high = iHigh(NULL, 0, barIndex);
    double low  = iLow(NULL, 0, barIndex);
    double mid  = (high + low) / 2.0;
    double offset = (high - low) * 0.15;        // 15% of the candle's range
    double minOffset = pipSize * 10;
    if(offset < minOffset) offset = minOffset;
    return (p >= mid) ? (high + offset) : (low - offset);
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-32 (2026-11-16) — THE BASE AS THE CONFIRMER.          |
//|                                                                  |
//| The base does NOT scale the step (measured: S*/L is 0.400 at      |
//| B=0.71L and 0.385 at B=0.39L — no relation). But a base is BUILT  |
//| of whole steps: it is a box the market crossed in N strides. So   |
//| it cannot size the step, but it can CHOOSE among the harmonic      |
//| candidates around 3L/8:                                          |
//|     S = {0.75, 1.00, 1.25, 1.50} x (3L/8)                         |
//|     n = round(B / S)      fit = |B - n*S| / B                      |
//|     pick the smallest fit; a harmonic nearer 1.00 wins a tie.      |
//|                                                                  |
//| MEASURED on the three charts:                                     |
//|   sample 6  B=210.7  L=295  ->  3L/8 x1.00, B = 2 steps (5% fit)  |
//|   sample 7  B=166.8  L=430  ->  3L/8 x1.00, B = 1 step  (3%-3.3%)   |
//|   sample 5  B=20.6   L=70   ->  3L/8 x0.75, B = 1 step (4.4%)     |
//| i.e. on the two unconstrained samples the base CONFIRMS the law,  |
//| and on the Ret-bound one it only asks for a slightly smaller step  |
//| (19.7 <= S* = 40, still admissible).                              |
//| When the base is smaller than half a step it carries no           |
//| information and the law is left alone.                            |
//+------------------------------------------------------------------+
double TH3BaseConfirmedStep(const double s0, const double basePips,
                            double &harmOut, double &fitOut, int &boxesOut)
{
   harmOut = 0.0; fitOut = 0.0; boxesOut = 0;
   if(s0 <= 0.0) return 0.0;
   double pipSize = GetCachedPipSize();
   if(pipSize <= 0.0) pipSize = Point;
   double s0Pips = s0 / pipSize;
   if(basePips <= 0.0 || s0Pips <= 0.0) return s0;

   // P-TH3-STEP-34 (2026-11-16) — THE FULL QUARTER GRID.
   // The trader's rule is not a short list: «هر ۰.۲۵ صدم تغییر می‌کند» — the
   // move out of a base lives on EVERY quarter multiple of that base. So the
   // grid is enumerated end to end, q = 0.25, 0.50, ... 12.00 (48 scenarios),
   // and the base supplies a TICK SIZE of B/12 while the leg supplies the
   // magnitude:
   //     S = B * q / 3 ,   q on the quarter grid
   // The law 3L/8 is the estimate; the grid snaps it DOWN to the largest value
   // that does not exceed it, so rule (I) 3S <= R can never be broken.
   double best = 0.0, bestMul = 0.0, bestQ = 0.0, bestD = DBL_MAX;
   double smallest = DBL_MAX, smallestMul = 0.0, smallestQ = 0.0;
   for(double q = 0.25; q <= 12.0001; q += 0.25)
   {
      double cand = basePips * q / 3.0;              // step in pips
      if(cand <= 0.0) continue;
      // P-TH3-STEP-36 (2026-11-16) — SNAP DOWN, ALWAYS.
      // The quarter that q0 lands on is a coin flip, and the two directions
      // are NOT symmetric:
      //   rounding UP   -> T3 sits one click past the turn -> NEVER FILLS
      //   rounding DOWN -> T3 fills a quarter-base early -> a smaller profit
      // MEASURED on the D1 sample of 2026.04.16: q0 ~ 2.9, true q = 2.75.
      // Nearest rounded to 3.00 -> T3 1.14075 while the low was 1.1430: the
      // third rung was never touched. Down gives q = 2.75 -> S 122.6 ->
      // T3 1.14284, 1.6 pips from that low. Sample 7 keeps its hit (2.75 ->
      // 1.13766 vs 1.1350) and samples 5/6 keep filling. A quarter given away
      // is cheaper than a rung that never prints.
      if(cand <= s0Pips + 1e-9 && cand > best)
      {
         best = cand;
         bestMul = cand / basePips;                  // S / B
         bestQ = q;
      }
      if(cand < smallest)
      {
         smallest = cand;
         smallestMul = cand / basePips;
         smallestQ = q;
      }
   }
   if(best <= 0.0)                                   // every grid value is above the law
   {
      best = smallest;
      bestMul = smallestMul;
      bestQ = smallestQ;
   }
   if(best <= 0.0) return s0;                        // no usable grid
   harmOut  = bestMul;
   fitOut   = bestQ;
   boxesOut = 1;
   return best * pipSize;
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-31 (2026-11-16) — THE T3 REACTION, MEASURED ON CHART. |
//|                                                                  |
//| The trader's rule is "at the third rung the market gives back at   |
//| least one whole step". That is a fact about the bars, so the box  |
//| now states it instead of leaving the eye to guess:                 |
//|   - find the first closed bar that touches T3 = D -/+ 3*step,     |
//|   - take the extreme there,                                    |
//|   - walk forward until price travels ONE MORE STEP beyond that      |
//|     extreme (that is where the reaction is over — the step is its  |
//|     own scale, so no bar count has to be chosen),                 |
//|   - return the retrace in price.                                  |
//| 0 means T3 was never touched (the step is too big for this move). |
//|                                                                  |
//| P-TH3-STEP-38 (2026-11-16) — FIRST TURN ONLY.                     |
//| The old loop scanned up to 400 bars forward until ANY bar touched |
//| T3, so a reaction from a LATER swing was credited to T3. On the   |
//| EURUSD D1 chart of 2025.12.19 the first swing turned at the blue  |
//| base (~1.1488) before T3 (1.14232), yet the panel printed         |
//| "T3 react 192.3p" from a touch three swings later. That is not a  |
//| T3 reaction: the trade was already over. Stop the scan at the     |
//| first full-step retracement of the FIRST swing. If T3 was not     |
//| touched by then, return 0 — the step was too big for this move.   |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| P-TH3-STEP-41 (2026-11-16) — THE PARENT UNIT AT B.                |
//| The trader's nested law needs TWO units, both known at B:         |
//|   L = the leg A->B,  P = the swing that produced A.               |
//| P is measured exactly the way the recorder stores Base_PrevLeg:  |
//| the nearest confirmed opposite pivot strictly before A's time,   |
//| scanned on the chart TF with the SAME six-condition scanner.      |
//| No future bar is read (endTime = tStart).                         |
//+------------------------------------------------------------------+
double TH3ParentUnitAtB(const datetime tStart, const double pStart,
                        const bool legStartIsHigh, const double pipSize)
{
   if(tStart <= 0 || pStart <= 0.0 || pipSize <= 0.0) return 0.0;
   int sShift = iBarShift(NULL, 0, tStart, false);
   if(sShift < 1) return 0.0;
   TH3PivotSix piv[];
   ArrayResize(piv, TH3_P6_MAX_PIVOTS);
   int n = TH3SixPivotsScanTF(Period(), piv, TH3_P6_MAX_PIVOTS, 1200, tStart);
   if(n <= 0) return 0.0;
   datetime best = 0;
   int bi = -1;
   for(int i = 0; i < n; i++)
   {
      if(!piv[i].valid) continue;
      if(piv[i].isHigh == legStartIsHigh) continue;   // the extreme A came FROM
      if(piv[i].time >= tStart) continue;             // strictly before A
      if(piv[i].time > best) { best = piv[i].time; bi = i; }
   }
   if(bi < 0) return 0.0;
   return MathAbs(pStart - piv[bi].price) / pipSize;
}

double TH3ReactionAtRung(const datetime tFrom, const double pFrom,
                         const bool dirDown, const double step, const int rungs)
{
   if(step <= 0.0 || tFrom <= 0 || pFrom <= 0.0) return 0.0;
   double lvl = (dirDown ? pFrom - rungs * step : pFrom + rungs * step);
   int startShift = iBarShift(NULL, 0, tFrom, false);
   if(startShift <= 1) return 0.0;

   bool hit = false;
   double ext = 0.0;
   double firstDeep = 0.0;
   int walked = 0;
   for(int s = startShift - 1; s >= 1 && walked < 400; s--, walked++)
   {
      double h = iHigh(NULL, 0, s), l = iLow(NULL, 0, s);
      if(h <= 0.0 || l <= 0.0) continue;
      if(!hit)
      {
         if(dirDown ? (l <= lvl) : (h >= lvl))
         {
            hit = true;
            ext = (dirDown ? l : h);
            continue;
         }
         // the first swing's own extreme, before T3 is reached
         double deep = (dirDown ? l : h);
         if(firstDeep == 0.0 || (dirDown ? (deep < firstDeep) : (deep > firstDeep)))
            firstDeep = deep;
         // one whole step back from that extreme IS the first turn
         double backSoFar = (dirDown ? (h - firstDeep) : (firstDeep - l));
         if(backSoFar >= step) return 0.0;   // T3 missed the first turn
         continue;
      }
      // the swing is over once price has gone one more step past the extreme
      if(dirDown ? (l < ext - step) : (h > ext + step)) break;
      double cur = (dirDown ? h : l);
      if(dirDown ? (cur > ext) : (cur < ext)) ext = cur;
   }
   if(!hit) return 0.0;
   double react = (dirDown ? ext - lvl : lvl - ext);
   return (react > 0.0 ? react : 0.0);
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-26 (2026-11-15) — THE MASTER STEP FOR 1-LEG + BASE.   |
//|                                                                  |
//| law ATR answered with the CHART's ATR (M15) while the box itself |
//| said the pattern owns H1: 8.4p against a 58.8-pip drop whose     |
//| reversal sat on 19.6 (58.8/3), so T3 blew through by 34 pips.     |
//| This answers on the scale the structure actually lives on:       |
//|   1. TH* = the OWNING TF's own rung (H1 15.8p), never the chart.  |
//|   2. leg half = legPips/2, a two-step retracement cycle.          |
//|   3. the hand-typed Base is normalised into boxes — n=round(B/s)  |
//|      and geometric-meaned with the leg: S=sqrt((B/n)*s) — so a   |
//|      Base spanning three gears cannot inflate the answer.        |
//|   4. snap to the owner TF's liquidity gears 0.75..2.00 x TH*.    |
//| EURUSD H1: 1.25 x 15.8 = 19.75p => T3 = 1.11811, while the       |
//| chart's reversal low is 1.11812 (0.1 pip).                       |
//+------------------------------------------------------------------+
// one named choice, one place: the leg's extension divisor. The five samples
// used /4, /5, /8, /2, /2 — a per-sample branch chosen after seeing the result,
// which is exactly the lookahead this project forbids. Until the divisor is
// fitted from data, it is ONE number here and nothing else.
#define TH3_MASTER_LEG_DIV   2.0
#define TH3_MASTER_CEIL_DIV  1.5

double CalculateMasterStepOneLeg(const double legPips, const double basePips,
                                 const int ownerTF, double &gearRatioOut)
{
   gearRatioOut = 1.0;
   double pipSize = GetCachedPipSize();
   if(pipSize <= 0.0) pipSize = Point;

   //--- 1. the owning TF's rung — what the gears are snapped on
   double thOwner = TH3PatternStepRungTF(ownerTF) / pipSize;
   if(thOwner <= 0.0)
   {
      double a = iATR(NULL, ownerTF, 14, 1);
      if(a != EMPTY_VALUE && a > 0.0) thOwner = a / pipSize;
   }
   if(thOwner <= 0.0 && legPips > 0.0) thOwner = legPips / 3.0;
   if(thOwner <= 0.0) return 0.0;

   //--- 2. the leg's kinetic step
   double sLeg = legPips / TH3_MASTER_LEG_DIV;
   if(sLeg <= 0.0) sLeg = thOwner;

   //--- 3. the mother base, normalised into ITS OWN boxes by the CHART's rung,
   //---    so a base that spans three gears is not read as "one step"
   double sBase = sLeg;
   if(basePips > 0.0)
   {
      double thChart = TH3PatternStepRungTF(Period()) / pipSize;
      if(thChart <= 0.0)
      {
         double ac = iATR(NULL, Period(), 14, 1);
         if(ac != EMPTY_VALUE && ac > 0.0) thChart = ac / pipSize;
      }
      if(thChart > 0.0)
      {
         int n = (int)MathRound(basePips / thChart);
         if(n < 1) n = 1;
         sBase = basePips / (double)n;
      }
      else sBase = basePips;
   }

   //--- 4. impedance coupling: the balance between the historical wall and
   //---    the kinetic projectile
   double sAnchor = MathSqrt(sBase * sLeg);

   //--- 5. physical ceiling: the step may never balloon past the leg's own
   //---    scale (the 89-pip-on-a-70-pip-leg failure)
   double cap = (legPips > 0.0 ? legPips / TH3_MASTER_CEIL_DIV : 0.0);
   if(cap > 0.0 && sAnchor > cap) sAnchor = cap;

   //--- 6. quantum snap on the OWNER rung's gears, never crossing the ceiling
   double gears[4] = {0.75, 1.00, 1.25, 1.50};
   double best = 0.0, bestRatio = 0.0, minDiff = DBL_MAX;
   for(int i = 0; i < 4; i++)
   {
      double cand = gears[i] * thOwner;
      if(cap > 0.0 && cand > cap) continue;      // the ceiling is absolute
      double diff = MathAbs(sAnchor - cand);
      if(diff < minDiff)
      {
         minDiff = diff;
         best = cand;
         bestRatio = gears[i];
      }
   }
   if(best <= 0.0)                              // no gear fits under the cap
   {
      best = sAnchor;
      bestRatio = 0.0;                          // "coupled": no gear was applied
   }
   gearRatioOut = bestRatio;
   return best * pipSize;          // price units, as baseUnit expects
}

bool TH3LabelsVisible()
{
    return g_showTH3Labels && inpTH3LabelPosition != TH3_LABEL_HIDDEN;
}

void DrawABCDPattern(string mainObjName, datetime tA, double pA, datetime tB, double pB,
                     datetime tC, double pC, datetime tD = 0, double pD = 0,
                     const bool dragLite = false)
{
    // P-UI-160b (2026-10-16): the F mute is the ONE master. A draw while hidden
    // would create objects with the default OBJ_ALL_PERIODS mask and repaint the
    // family the mute swept. The store is untouched (it is the source of truth),
    // so the show path re-renders from it.
    if(IsIndicatorHidden()) return;
    #ifdef ENABLE_DEBUG_LOGS
    Print("==================== DrawABCDPattern called | Name: ", mainObjName);
    Print("   A: ", TimeToString(tA), " @ ", DoubleToString(pA, Digits));
    Print("   B: ", TimeToString(tB), " @ ", DoubleToString(pB, Digits));
    Print("   C: ", TimeToString(tC), " @ ", DoubleToString(pC, Digits));
    Print("   D: ", TimeToString(tD), " @ ", DoubleToString(pD, Digits));
    #endif
    
    if(tD <= 0 || pD <= 0) {
        if(!CalculateABCDPointD(tA, pA, tB, pB, tC, pC, tD, pD)) {
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== CalculateABCDPointD failed - cleaning up temp objects");
            #endif
            
            // Cleanup partial objects
            string pointNames[5] = {"X", "A", "B", "C", "D"};
            for(int i = 0; i < 5; i++) {
                ObjectDelete(0, mainObjName + "_Point_" + pointNames[i]);
                ObjectDelete(0, mainObjName + "_Label_" + pointNames[i]);
            }
            ObjectDelete(0, mainObjName + "_Line_XA");
            ObjectDelete(0, mainObjName + "_Line_AB");
            ObjectDelete(0, mainObjName + "_Line_BC");
            ObjectDelete(0, mainObjName + "_Line_CD");
            ObjectDelete(0, mainObjName + "_Ray_D");
            ObjectDelete(0, mainObjName + "_Ray_C");
            ObjectDelete(0, mainObjName + "_CDLabel");
            ObjectDelete(0, mainObjName + "_MPTick");
            ObjectDelete(0, mainObjName + "_MPTickB");
            for(int _i = 0; _i < TH3_PIVOT_BASE_LEVELS; _i++) {
                ObjectDelete(0, mainObjName + "_PBLine_"  + IntegerToString(_i));
                ObjectDelete(0, mainObjName + "_PBLabel_" + IntegerToString(_i));
            }
            TH3InfoFamilyDelete(mainObjName);   // P-TH3-INFO-01: the whole caption family
            return;
        }
    }
    
    #ifdef ENABLE_DEBUG_LOGS
    Print("==================== Point D: ", TimeToString(tD), " @ ", DoubleToString(pD, Digits));
    #endif
    
    double AB_Distance = MathAbs(pB - pA);
    double BC_Distance = MathAbs(pC - pB);
    double CD_Distance = MathAbs(pD - pC);
    // P-TH3-LEG-03: direction over TIME, not click order — a raw pD>pC read
    // projected the step ladder WITH the move (not the fade) the moment the
    // second point sat earlier in time than the first.
    bool dirDown = TH3ImpulseUp(tC, pC, tD, pD);   // impulse up -> D is a high, reversal runs down; impulse down -> reversal runs up
    bool isBullish = !dirDown;
    double frequency = GetCurrentTH3Frequency();

    // The ABCD pattern completes at Point D (tD, pD).
    // Closed legs: impulse leg CD and prior retracement leg BC.
    double closedStep = 0, closedK = 0, closedRatio = 0;
    bool closedOK = TH3ClosedStepFromLegs(pB, pC, pD, closedStep, closedK, closedRatio);
    int cdBars = TH3ClosedBars(tC, tD);
    // P-TH3-STEP-20: the wave's kinetic energy names the owning octave —
    // a 1200-pip spike in 6 bars can no longer claim the chart TF's small
    // rung. The bar-count law stays as the floor: energy may UPGRADE the
    // owner, never downgrade it (a slow many-bar drift keeps its scale).
    int ownerTF = TH3WaveOwnerTF(AB_Distance, CD_Distance);
    int barOwnerTF = TH3ClosedOwnerTF(cdBars);   // bar-count law (P-TH3-STEP-18)
    if(ownerTF <= 0 || ownerTF < barOwnerTF) ownerTF = barOwnerTF;
    double seedRung = TH3PatternStepRungTF(ownerTF);
    if(seedRung <= 0) seedRung = TH3PatternStepRung();
    double pip0 = GetCachedPipSize();   // local: the seed/lock blocks sit above pipSize's decl
    if(pip0 <= 0) pip0 = Point;

    // P-TH3-STEP-17 (2026-11-14) — THE QUANTUM GEAR, ON EVERY CHART.
    // The trader's Base measurement enters the formula exactly as typed
    // (CalculateUnifiedMasterStep, TH3Pivots_B.mqh): no division by 3, no
    // `2.5 x rung` gate. The pattern/base are the ANCHOR; the answer is
    // snapped to the owning TF's gear (0.50/0.75/1.00/1.50/1.75/2.00 x TH*).
    // TH3ClosedK above stays as the lock's diagnostic reference only — the
    // decider ladder is TH3UnifiedK inside the function.
    double baseSize = TH3ManualBaseStep(inpTH3BaseRangePips, pip0);   // pips -> price, 1:1
    double uniRatio = (closedOK ? closedRatio : 0.0);
    if(!closedOK && BC_Distance > 0 && CD_Distance > 0)
        uniRatio = CD_Distance / BC_Distance;
    // P-TH3-STEP-21: the continuous harmonic order rides the caption/log;
    // the step itself is the invariant wave-energy closed form below.
    double uniK = TH3WaveHarmonicK(uniRatio);
    double baseUnit = 0;
    double waveEnergy = 0.0, waveScale = 1.0;
    string seedHow = "";
    // P-TH3-STEP-21: INVARIANT WAVE-ENERGY engine — E=sqrt(AB^2+CD^2),
    // kin=E/(3*sqrt(1+(BC/CD)^2)), /max(1,sqrt(N/7)); no rung, no gear
    // table, no regime. ownerTF above stays for the octave label and
    // the lock diagnostic only — it no longer scales the step.
    // P-TH3-STEP-24 (2026-11-15): THE OCTAVE IS DEMOTED TO THE FALLBACK.
    // Step = 1.61 x ATR14 at the collision is the only law that beats the old
    // CD/K family in BOTH validations (judge, data/leg_v5.csv, n=4,184):
    //   walk-forward hit 14.1% vs 10.3%   (+3.8pp, 95% CI [+2.3,+5.3])
    //   leave-one-symbol-out 14.8% vs 10.6%
    // and the fit's own exponent on ATR is 0.997 — the proportionality IS 1:1
    // (A_atr: ln Step = 0.4764 + 0.9970 ln ATR).
    // The octave (leg/8) held the chair since STEP-23 on a metric that rewards a
    // SMALLER step ("T3 touched before the turn": 86% for leg/8). On the metric
    // that asks what the trader asks — does T3 sit ON the turn — leg/8 is the
    // WORST of the three: 5.5% (leg/8) vs 11.1% (ATR) vs 11.5% (leg/rho^1.3),
    // on the 2,801 collision rows.
    // MEASURED on the trader's own chart (EURUSD M15, leg 43p, ATR 12.0,
    // 2026-10-22): leg/8 = 5.4p, ATR = 19.3p, and the move after the collision
    // turned near 18.5p — the octave was 3.4x short.
    // The octave stays as the no-ATR fallback (a chart with no closed bars), and
    // the wave engine behind it, so no chart loses its ladder.
    // P-TH3-STEP-25 (2026-11-15): READ THE STEP ON THE STRUCTURE'S OWN RULER.
    // The ATR law was being evaluated on Period() — the CHART — while the box
    // itself said the pattern owns H1. On EURUSD M15 that gave Step 8.4p against
    // a 58.8-pip drop whose reversal sat on 19.6 (58.8/3): T3 was blown through
    // by 34 pips and the turn landed on T7. The owner TF is the scale the
    // structure is built on (wave energy, floored by the bar-count law), so the
    // law reads ATR14 THERE. Same single constant, no per-TF table.
    // P-TH3-STEP-26: law ATR IS GONE from this decision. The step comes from the
    // owner TF's rung, the leg and the hand-typed Base (see
    // CalculateMasterStepOneLeg above). Only a chart with no leg and no rung at
    // all falls through to the wave engine.
    double impulseLen = MathAbs(pD - pC);
    double legPips = (impulseLen > 0.0 ? impulseLen / pip0 : 0.0);
    double basePips = (baseSize > 0.0 ? baseSize / pip0 : 0.0);
    double stepGear = 0.0;
    // P-TH3-STEP-30 (2026-11-15) — THE DISCOVERED LAW:  S = 3L/8.
    // Derived from the trader's two rules, not fitted:
    //     (I)  3S <= R     the third rung must reach the turn
    //     (II) S  <= Ret   the turn must pay at least one whole step back
    //     =>   S <= S* = min(R/3, Ret)
    // MEASURED on three charts where S* is known (EURUSD H4 2026.09.09,
    // D1 2026.06.24, D1 2026.04.17): S*/L = 0.571 / 0.400 / 0.385, and the
    // population median over 4,184 legs is S*/leg = 0.39. Three sources, one
    // number -> the nearest harmonic fraction below it is 3/8.
    //     S = 0.375 L      =>  T3 = 1.125 L , T5 = 1.875 L , T7 = 2.625 L
    // "the move repeats its own leg, plus one eighth".
    // It passes BOTH rules on all three charts, and T3 lands within 1.4% of
    // the actual reversal on the two samples where R/3 binds (1.16573 vs
    // 1.1680 and 1.13631 vs 1.1350). The base does NOT enter: sample 6 has
    // B = 0.71 L and S*/L = 0.400, no larger than sample 7's 0.385 at 0.39 L.
    // P-TH3-STEP-39 (2026-11-16) — THE BASE IS NOT A QUANTIZER EITHER.
    // The quarter-base grid (STEP-34/36) was tested on all 4,184 legs:
    //   distance of R/baseSize to the nearest quarter = 0.253 in quarter
    //   units, against 0.25 for a uniform null (10.0% <0.05 vs 10.6%
    //   observed). There is NO quarter-grid clustering — the five curated
    //   charts that matched were selection, not a law. And on the new
    //   EURUSD D1 chart (L 347, B 103.3) it snapped q0=3.78 down to 3.75,
    //   putting T3 below the first turn — exactly the failure the trader
    //   reported. So the grid is REMOVED from the decision path: one law,
    //   one number. The base stays as a reported diagnostic only.
    // P-TH3-STEP-40 (2026-11-16) — THE 3/8 IS T3, NOT THE STEP.
    // The project's OWN tested law (docs/th3-master-formula.md P-TH3-STEP-23)
    // says: step = L/8, therefore T3 = 3L/8 and T5 = 5L/8. The last 15 turns
    // installed step = 3L/8, which puts T3 at 9L/8 — THREE TIMES too far.
    // Measured on all 4,184 legs (collision_test.py), with the trader's own
    // two rules (3S <= R and Ret >= S):
    //     step = L/8   -> T3 filled 84.1%, both rules 81.3%, med T3/R 0.28
    //     step = 3L/8  -> T3 filled 55.4%, both rules 50.7%, med T3/R 0.85
    // The new EURUSD D1 chart (L=347, B=103.3) is exactly the failure case:
    // 3L/8 = 130p put T3 at 1.14232 while the first swing turned at ~1.1488;
    // L/8 = 43.4p puts T3 at 1.1680, inside that first swing.
    // P-TH3-STEP-41 (2026-11-16) — THE NESTED HALF-UNIT LAW.
    // The trader's rule: one whole unit + one half unit, a binary division
    // nested into the three-step ladder. Written in log space with the
    // halving exponent 1/2, on the TWO units that exist at B:
    //     L = leg A->B,  P = the parent swing that delivered A.
    //     S       = (1/2) * sqrt(L * P)
    //     T3 = 3S = (3/2) * sqrt(L * P)      <-- "one and one half units"
    // P-TH3-STEP-45 (2026-11-16) — THE NESTED BASE ROOT.
    // The typed Base is the OUTER unit; the half-unit sqrt(L*P) is halved
    // INTO it. One power law, no regime branch, three known inputs at B:
    //     S = (1/3) * sqrt( B * sqrt(L * P) )
    //     exponents: B = 1/2 , L = 1/4 , P = 1/4
    // The trader's 1/3, 1/2, 2/3 ... are a CONTINUOUS multiplier curve
    // q = S/B = (1/3)*sqrt(sqrt(L*P)/B), not a discrete table. Snapping S/B
    // to {1/3,1/2,2/3} is NOT supported (5.9%/4.7%/3.8% vs chance).
    // MEASURED on 4,162 legs, fit first 70% / score last 30%
    // (scripts/law_compare.py, scripts/base_fractal_fit.py):
    //   fitted exponents b(L)=+0.226 c(P)=+0.181 d(B)=+0.404 — base dominates.
    //   exponent grid minimum: (1/4,1/4,1/2); held-out judge sd 1.202
    //   (old 0.5sqrt(LP) was 1.304), hit 13.0% (old 11.4%),
    //   T3 fill 52.8%, both rules 45.8%. Fitted c=0.2748; 1/3 is the clean
    //   member of the trader's own ladder (R/3 fit gave 0.3198, within 4%).
    // NO REGIME BRANCH (P-TH3-STEP-42): L/B and L/P only change the numbers,
    // never the exponents. Correction and trend are the two ends of one law.
    double stepHarm = 1.0, baseFit = 0.0;
    int baseBoxes = 0;
    double uniStep = 0.0;
    double priorPips = 0.0;
    if(tC > 0.0 && pC > 0.0)
        priorPips = TH3ParentUnitAtB(tC, pC, (pD < pC), pip0);
    if(impulseLen > 0.0 && basePips > 0.0 && priorPips > 0.0)
        // P-TH3-STEP-45: all three operands are PIPS, uniStep is PRICE —
        // the ladder divides by pipSize. Missing *pip0 once made step 1,710,301.
        uniStep = (1.0 / 3.0) * MathSqrt(basePips
                  * MathSqrt(legPips * priorPips)) * pip0;
    else if(impulseLen > 0.0 && priorPips > 0.0)
        uniStep = 0.5 * MathSqrt(legPips * priorPips) * pip0;  // no typed base
    else if(impulseLen > 0.0)
        uniStep = impulseLen * 0.125;      // last fallback: octave
    if(uniStep <= 0.0)
        uniStep = CalculateMasterStepOneLeg(legPips, basePips, ownerTF, stepGear);
    if(uniStep <= 0.0)
    {
        uniStep = TH3LearnedStep(600, 6.0);
        if(uniStep > 0.0) stepGear = -1.0;     // -1 = learned, not a gear
    }
    if(uniStep <= 0.0)
        uniStep = TH3WaveMasterStep(AB_Distance, BC_Distance, CD_Distance,
                                    cdBars, baseSize,
                                    waveEnergy, waveScale);
    double wavePat = (waveScale > 0.0
                      ? TH3WaveKineticStep(AB_Distance, BC_Distance, CD_Distance) / waveScale
                      : 0.0);
    if(uniStep > 0) {
        baseUnit = uniStep;
        seedHow = StringFormat("wave E=%.1f K=%.2f sf=%.2f base=%.1f pat=%.1f",
                               waveEnergy / pip0, uniK, waveScale,
                               baseSize / pip0, wavePat / pip0);
    } else if(seedRung > 0) {
        baseUnit = seedRung;
        seedHow = (ownerTF != Period()
                   ? StringFormat("TH rung up %s", TH3TfName(ownerTF))
                   : "TH rung");
    }
    // P-TH3-BAND-01 (2026-11-19) — THE BOX IS THE BAND; THE STEP IS 2 BANDS = S.
    // The level ladder's own law (contract.md:1039-1042, ZoneBand_Owner:206-212,
    // LevelPipe_A:629-631, EventHandlers_Calc:210, Util_A:606): the status label's
    // "S:" is stepSizes[0] = structureValue = TH, and a 100% band is P = S/2.
    // The B box draws exactly that band (TH3Tool_Band:109,114), so its height IS
    // P and the TH3 step the user wants is S = 2P = 2 x the box: baseUnit = 2P.
    // MEASURED 2026-11-19 GBPUSD,M5: level step S=5.5p, TH3 step was 3.6p;
    // with the box = band P, baseUnit = 2 x box gives the 5.5p level step.
    // 0 = OFF keeps the wave/rung law above.
    if(baseSize > 0.0) {
        baseUnit = 2.0 * baseSize;
        seedHow = StringFormat("B box = band P %.1fp -> step S=2P %.1fp",
                               baseSize / pip0, baseUnit / pip0);
    }
    bool atrBasis = (baseUnit > 0);
    if(!atrBasis) baseUnit = (CD_Distance > 0 ? CD_Distance : AB_Distance) * (frequency / 100.0);
    // P-TH3-STEP-31: what the MARKET did at the third rung, in pips and in
    // steps. 0 = T3 was never touched (the step is too big for this move).
    double t3React = TH3ReactionAtRung(tD, pD, dirDown, baseUnit, 3);
    // P-TH3-STEP-22 (2026-11-15): THE STEP IS DECIDED AT B, BEFORE THE MOVE.
    // STEP-14 re-anchored the unit to the first swing AFTER B; that is future
    // information, so the ladder could only be redrawn after the first leg had
    // already printed — useless for taking T3. Removed.
    // P-TH3-STEP-24 (2026-11-15): THE leg/3 CAP IS GONE. It was a hand constant,
    // and the data rejects it: on the SAME 4,184 legs the cap binds on 50.4% of
    // rows and costs 4.1pp of "T3 on the turn" (1.61xATR raw 15.0% -> capped
    // 10.9%), because the median answer is Step = 0.49 x leg — ABOVE leg/3.
    // Shipping a cap the judge never applied would also mean shipping a law
    // different from the one that was validated. (Probe: tools/research/
    // th3-step-model/scripts/rho_test.py, 2026-11-15.)

    // P-TH3-PB-MAN (2026-09-21) — PATH 1 IS HAND-TYPED, NOT DRAWN.
    // The user types the base's height in the TH3 TOOL card, in pips
    // (`inpTH3BaseRangePips`); TH3ManualBaseStep turns it into a price and it
    // enters TH3LockedStep as pbStep. 0 = OFF: no Path 1 at all, and the seed
    // below (the pattern TF's own TH rung) is the whole answer — which is the
    // "default from the same timeframe's own ruler" the user asked for.
    // P-TH3-BASE-01 (2026-10-24) — THE TYPED NUMBER IS THE BASE, 1:1.
    // The 8-state retrace reading (P-TH3-PB-RET8) used to REWRITE this number
    // into a candidate step before the lock saw it. That is the same guess
    // the /3 was, one layer over, so it no longer touches the value: the base
    // the hand typed is the base the formula uses, and the retrace state is
    // still measured and reported (`ret 4/3` in the log) as a READING.
    // The ref is CLOSED step, never the synthesis: anchoring Path 1 to the
    // synth and then locking Path 1 against it is a circle.
    double pbRaw = baseSize;   // same hand thickness the synthesis above consumes
    double pbStep = pbRaw;     // 1:1 — no candidate rewrite on the base input
    string retHow = "";
    if(pbRaw > 0)
    {
        double retRef = (closedOK && closedStep > 0 ? closedStep : 0.0);
        double bS = 0, bQ = 0; int bI = -1;
        if(TH3RetraceBestStep(pbRaw, retRef, seedRung, bS, bQ, bI) && bS > 0)
            retHow = StringFormat("ret %s", TH3RetraceQName(bI));   // shown, never applied
    }

    // P-TH3-STEP-16: the lock is now a SECOND OPINION, never the decider.
    // The unified step above stands; this verdict (does the hand base agree
    // with it?) is logged in TH3LOG and captioned, never applied.
    bool stepLocked = false;   // the verdict is carried by `lockHow`'s own word
    string lockHow = "";
    double lockedUnit = 0.0;
    TH3LockedStep(lockedUnit, lockHow, stepLocked,
                  baseUnit, pbStep, 0.0,
                  ownerTF, Period(), pip0);
    if(lockHow != "") seedHow += " | " + lockHow;
    if(retHow != "") seedHow += " | " + retHow;

    // Reaction proof from Point D — DIAGNOSTIC ONLY (P-TH3-STEP-16). The
    // reaction no longer moves the ladder; the unified step stands. The vote
    // is still measured, printed and logged (TH3LOG proof/deep) so the chart
    // says whether the market confirmed the equation's answer.
    TH3HitProof hitProof;
    // P-TH3-LEG-01d: the measure itself stays UNCONDITIONAL (the out-param is
    // what keeps hitProof defined for the reads below); `dragLite` only tells
    // it to answer from the memo or refuse — the bar walk waits for release.
    bool hitOK = TH3HitPivotMeasure(tD, pD, dirDown, baseUnit,
                                    hitProof, (closedOK ? closedStep : 0.0),
                                    dragLite);
    // P-TH3-STEP-04e: when no reaction has voted, the label says how far the
    // reaction DID reach, against the floor — the difference between "nothing
    // reacted" and "the walk never ran" was invisible before this number.
    string stepHow = StringFormat("%s; reaction %.2f/%.2f rungs",
                                   seedHow, hitProof.deepestRungs, TH3_STEP_MIN_LEG_RUNGS);
    string hitOwnerTF = "";
    // P-TH3-STEP-09 (BUG B): the vote refines the seed only inside ±25% —
    // the measure already enforces this gate; this second lock stands for
    // any future caller that skips the refStep. A refused vote keeps seed.
    if(hitOK && closedOK && closedStep > 0
       && MathAbs(hitProof.step - closedStep) / closedStep > TH3_HIT_MAX_STEP_ERR)
        hitOK = false;
    if(hitOK) {
        // P-TH3-STEP-16: NO overwrite — the unified step stands; the vote below
        // is corroboration (diagnostic), never the decider.
        hitOwnerTF = (hitProof.hasPivot ? TH3TfName(hitProof.pivTF) : "");
        stepHow = hitProof.hasPivot
                ? StringFormat("T3@%s err %.1f%% x%d", hitOwnerTF,
                               hitProof.rungErr * 100.0, hitProof.touches)
                : StringFormat("T3 reaction x%.2f", hitProof.step / hitProof.rung);
        // which grid does the proved step belong to? Walk the fractal chain
        // up and keep the TF whose own rung sits nearest the step — the
        // user's "شاید مال تایم بزرگ‌تر باشه", answered with numbers. When no
        // six-condition pivot sat on the tip, a bigger TF that still CLAIMS it
        // names the grid in the verdict too (the arithmetic stays the tip's).
        string owner = "";
        double bestR = 1e9;
        int tfWalk = Period();
        for(int w = 0; w < 6; w++) {
            // P-TH3-STEP-08: rungs are TH of their own TFs — same ruler as
            // the ladder (last completed bar of each).
            double r = TH3PatternStepRungTF(tfWalk);
            if(tfWalk != Period() && hitOwnerTF == "" && r > 0) {
                double claimed = 0;
                if(TH3SixPivotsHasPivotAt(tfWalk, hitProof.tipTime, hitProof.tipPrice,
                                          0.5 * r, claimed)) {
                    hitOwnerTF = TH3TfName(tfWalk);
                    stepHow = StringFormat("T3 reaction x%.2f <- %s grid",
                                           hitProof.step / hitProof.rung, hitOwnerTF);
                }
            }
            if(r > 0) {
                double ratio = hitProof.step / r;
                if(MathAbs(ratio - 1.0) < bestR) {
                    bestR = MathAbs(ratio - 1.0);
                    owner = StringFormat("%s x%.2f", THRungNameForTFMin(tfWalk), ratio);
                }
            }
            int up = TH3FractalStepTF(tfWalk, 1);
            if(up == tfWalk) break;
            tfWalk = up;
        }
        Print("TH3: step proof - tip ", DoubleToString(hitProof.tipPrice, Digits),
              " (", (hitProof.pivIsHigh ? "HIGH" : "LOW"), "), step=",
              DoubleToString(hitProof.step / GetCachedPipSize(), 1),
              " pips vs rung ", DoubleToString(hitProof.rung / GetCachedPipSize(), 1),
              " pips (x", DoubleToString(hitProof.step / hitProof.rung, 2), ") ",
              (hitProof.hasPivot ? "on a six-condition pivot" : "- no pivot at the tip"),
              (hitProof.hasPivot ? StringFormat(", err %.1f%%, %d touch(es)",
                                                hitProof.rungErr * 100.0, hitProof.touches) : ""),
              ", grid: ", owner);
    }
    else if(!dragLite) {
        // P-TH3-STEP-04e: the rejection is logged with its own number, so the
        // chart's own log says whether the ladder is on its seed because the
        // market has not reacted or because the walk was never reached.
        Print("TH3: step not proved - deepest reaction ",
              DoubleToString(hitProof.deepestRungs, 2), " rungs of the ",
              DoubleToString(TH3_STEP_MIN_LEG_RUNGS, 2), " the vote needs; seed ",
              seedHow, " ",
              DoubleToString(baseUnit / GetCachedPipSize(), 1),
              " pips stays the step (thin market / young reaction).");
    }

    // P-TH3-LOG1 (2026-09-22) — THE FEEDBACK LOOP, ONE LINE PER VERDICT.
    // The user marks the chart (ABCD + BASE PIPS) and sends screenshots; the
    // formula updates off DATA, so every input and every verdict lands in the
    // Experts log in one parseable shape (tools/th3_log_collect.py reads it
    // back into CSV: q distribution, lock rate, step-vs-closed bias). Ring of
    // 8 verdict keys: drags and ticks re-derive the same answer for free.
    // P-TH3-LEG-01d: a drag-lite pass writes NO verdict — an intermediate
    // anchor under the hand is not a market answer; the release pass logs
    // the committed one.
    if(!dragLite)
    {
        string logQ = (retHow == "" ? "off" : StringSubstr(retHow, 4));
        string logKey = StringFormat("%s|%.1f|%.1f|%.1f|%s|%d|%.1f|%d|%.2f",
                                     mainObjName, pbRaw / pip0,
                                     (closedOK ? closedStep / pip0 : 0.0),
                                     seedRung / pip0, logQ,
                                     (stepLocked ? 1 : 0), baseUnit / pip0,
                                     (hitOK ? 1 : 0), waveScale);
        bool logSeen = false;
        int logSlot = -1;
        for(int lq = 0; lq < 8; lq++)
        {
            if(s_th3LogPat[lq] == mainObjName)
            {
                logSlot = lq;
                if(s_th3LogKey[lq] == logKey) logSeen = true;
                break;
            }
        }
        if(!logSeen)
        {
            if(logSlot < 0) { logSlot = s_th3LogPos % 8; s_th3LogPos++; }
            s_th3LogPat[logSlot] = mainObjName;
            s_th3LogKey[logSlot] = logKey;
            string logLine = StringFormat(
                "TH3LOG pat=%s chart=%d st=%d R=%.1f closed=%.1f K=%.2f rung=%.1f owner=%s q=%s pb=%.1f synth=%.1f macro=%d lock=%d step=%.1f proof=%d deep=%.2f gear=%.2f wtf=%s lgear=%.2f",
                mainObjName, Period(), (long)TimeCurrent(), pbRaw / pip0,
                (closedOK ? closedStep / pip0 : 0.0),
                (closedOK ? closedK : 0.0), seedRung / pip0,
                TH3TfName(ownerTF), logQ, pbStep / pip0,
                (baseUnit / pip0),
                0, (stepLocked ? 1 : 0),
                baseUnit / pip0, (hitOK ? 1 : 0), hitProof.deepestRungs, uniK,
                TH3TfName(ownerTF), waveScale);
            Print(logLine);
            TH3LogFileAppend(logLine);
        }
    }
    
    double pipSize = GetCachedPipSize();
    
    // DYNAMIC OFFSET: Calculate based on candle size for better positioning
    // Offset                          
    double labelOffset;
    
    if(inpABCDLabelOffsetPercent > 0) {
        // User-defined offset percentage (P-TH3-PERF-01: cached per bar)
        double avgCandleSize = TH3AvgCandleSize();
        
        // Use user-defined percentage of average candle size
        labelOffset = avgCandleSize * (inpABCDLabelOffsetPercent / 100.0);
        
        // Minimum offset: 3 pips (prevent labels too close)
        double minOffset = 3.0 * pipSize;
        if(labelOffset < minOffset) labelOffset = minOffset;
        
        // Maximum offset: 100 pips (prevent labels too far)
        double maxOffset = 100.0 * pipSize;
        if(labelOffset > maxOffset) labelOffset = maxOffset;
    } else {
        // Auto mode: Use fixed 15 pips (legacy behavior)
        labelOffset = 15.0 * pipSize;
    }
    
    // Cleanup any lingering legacy X objects
    ObjectDelete(0, mainObjName + "_Point_X");
    ObjectDelete(0, mainObjName + "_Label_X");
    ObjectDelete(0, mainObjName + "_Line_XA");

    // Draw points A, B, C, D with smart label positioning
    string pointNames[4];
    pointNames[0] = "A";
    pointNames[1] = "B";
    pointNames[2] = "C";
    pointNames[3] = "D";
    
    datetime pointTimes[4];
    pointTimes[0] = tA;
    pointTimes[1] = tB;
    pointTimes[2] = tC;
    pointTimes[3] = tD;
    
    double pointPrices[4];
    pointPrices[0] = pA;
    pointPrices[1] = pB;
    pointPrices[2] = pC;
    pointPrices[3] = pD;
    
    // P-TH3-STEP-23: a LEG draws TWO ends — the collapse means B and C ARE
    // the start point, so their arrows/labels would stack triple on one pixel.
    // P-TH3-LEG-01 (2026-11-15): and since the leg now wears the measure
    // tool's RING handles, NO arrow is born at all — the rings below are the
    // only ends the eye sees, and any arrow an older build left is swept here.
    const bool legPts = TH3CoordsAreLeg(tA, pA, tB, pB, tC, pC);
    // P-TH3-LEG-02: the measure's own time-ordered rule — a raw pD-vs-pA read
    // painted a dragged leg the wrong colour the moment the second point crossed
    // the first one's time («من نزول میکشم ابی نشون میده»).
    color legInk = LegInkFor(tA, pA, tD, pD);   // P-TH3-STEP-23: the leg measure's own directional inks
    // P-TH3-DIR-WIT (2026-11-16) — FLUSHED witness for «رنگ درست، جهت سطوح غلط».
    // The ink (LegInkFor over A->D) and the ladder (dirDown over C->D) are two
    // calls of the SAME time-ordered law; when a dragged point crosses its
    // partner in time the two must still print the SAME side. One line per
    // distinct geometry, never Print (P-DRAW-126), never a pixel change.
    {
        static string s_lastDirSig = "";
        string dirSig = StringFormat("%s|%I64d|%.5f|%I64d|%.5f|%I64d|%.5f",
                                     mainObjName, (long)tA, pA, (long)tC, pC, (long)tD, pD);
        if(dirSig != s_lastDirSig)
        {
            s_lastDirSig = dirSig;
            DrawStripDiagEmit(StringFormat(
                "[P-TH3-DIR] pat=%s leg=%d inkSide=%+d dirDown=%d ladSide=%+d"
                " tA=%I64d tC=%I64d tD=%I64d pA=%.5f pC=%.5f pD=%.5f rawLT=%d",
                mainObjName, (legPts ? 1 : 0),
                (legInk == LEG_BULL_INK ? 1 : -1), (dirDown ? 1 : 0), (isBullish ? 1 : -1),
                (long)tA, (long)tC, (long)tD, pA, pC, pD, (pD < pC ? 1 : 0)));
        }
    }
    // Draw visible drag points for A, B, C, D (small circles with smart positioning)
    for(int i = 0; i < 4; i++) {
        string pointName = mainObjName + "_Point_" + pointNames[i];
        if(legPts) {
            ObjectDelete(0, pointName);
            ObjectDelete(0, mainObjName + "_Label_" + pointNames[i]);
            continue;
        }
        
        // SMART POSITIONING: Place point above/below candle based on price level
        // P-TH3-DRAG-01: ONE seating owner (TH3PointSeatPrice) — the drag
        // inverts this exact rule instead of guessing an offset.
        double pointPrice = TH3PointSeatPrice(pointTimes[i], pointPrices[i], pipSize, legPts);
        bool held = (pointName == g_th3DragPoint);   // the hand owns this one until release
        
        // OPTIMIZED: Use small circle (ARROWCODE 159) - visible and draggable
        // P-TH3-DRAG-01: the marker the hand is holding is NOT touched — a
        // write to a natively dragged object cancels its drag (the measured
        // MT4 fact), so the redraw that follows every drag event writes the
        // lines, the labels and the ladder and leaves the moving marker to
        // the terminal. The release pass seats it from the committed anchor.
        if(!held)
        {
        if(ObjectFind(0, pointName) < 0) {
            if(!ObjectCreate(0, pointName, OBJ_ARROW, 0, pointTimes[i], pointPrice)) {
                #ifdef ENABLE_DEBUG_LOGS
                Print("==================== Failed to create point ", pointNames[i], " | Error: ", GetLastError());
                #endif
            } else {
                #ifdef ENABLE_DEBUG_LOGS
                Print("==================== Created point ", pointNames[i], " at ", TimeToString(pointTimes[i]), " @ ", DoubleToString(pointPrices[i], Digits));
                #endif
            }
            
            // CRITICAL: Visible circle with smart positioning
            // P-UI-97: every ink in this file goes through TH3InkForChart, so a light
            // chart gets the same hues at a readable lightness (and a dark chart is
            // untouched). A raw input written straight into OBJPROP_COLOR is how a
            // gold/lime pattern ended up unreadable on white paper.
            ObjectSetInteger(0, pointName, OBJPROP_COLOR,
                             (legPts ? legInk : TH3InkForChart(inpABCDPointColor)));   // P-TH3-STEP-23: a leg's ends wear the measure inks
            ObjectSetInteger(0, pointName, OBJPROP_ARROWCODE, 159); // Small filled circle
            ObjectSetInteger(0, pointName, OBJPROP_WIDTH, 3); // Medium size for easy clicking
            ObjectSetInteger(0, pointName, OBJPROP_SELECTABLE, true);
            ObjectSetInteger(0, pointName, OBJPROP_SELECTED, false);
            ObjectSetInteger(0, pointName, OBJPROP_BACK, false); // Draw on top
            ObjectSetInteger(0, pointName, OBJPROP_ZORDER, Z_CHART_TOOL); // P-UI-31: over the level lines, under every label
            ObjectSetString(0, pointName, OBJPROP_TOOLTIP, "==================== Point " + pointNames[i] + " | Drag to adjust");
        } else {
            // Update existing point position — only when the seat actually moved
            // (a write to an unchanged object still repaints, P-TH3-PERF-02).
            if((datetime)ObjectGetInteger(0, pointName, OBJPROP_TIME, 0) != pointTimes[i] ||
               ObjectGetDouble(0, pointName, OBJPROP_PRICE, 0) != pointPrice)
                ObjectMove(0, pointName, 0, pointTimes[i], pointPrice);
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== Updated existing point ", pointNames[i]);
            #endif
        }
        // P-DRAW-122 (2026-10-01) — A PAINTED LAYER IS RE-ASSERTED EVERY PASS. This
        // point's rung was written inside its birth block only, while the branch above
        // MOVES an object that already exists: an arrow that survived a reattach (or a
        // pattern redrawn onto objects the terminal still held) kept the rung of the
        // instance that born it, and `Z_CHART_TOOL` is exactly "over the level lines,
        // under every label" — lose it and the point paints under the lines it marks.
        // Same law as the strip's own painters (DrawStrip_GearB/Paint/Skin); compare-
        // guarded, so a still frame writes nothing.
        if((long)ObjectGetInteger(0, pointName, OBJPROP_ZORDER) != Z_CHART_TOOL ||
           (long)ObjectGetInteger(0, pointName, OBJPROP_BACK) != 0)
        {
            ObjectSetInteger(0, pointName, OBJPROP_BACK, false);
            ObjectSetInteger(0, pointName, OBJPROP_ZORDER, Z_CHART_TOOL);
        }
        }
        
        // Smart label positioning relative to candle High/Low
        //                   High/Low    
        // TH3TOOL-ON (2026-09-19): the card's SHOW LABELS row is honored here too
        // (two owners, one gate): the tool's own switch AND the AB=CD input.
        if(inpABCDShowLabels && TH3LabelsVisible()) {
            string labelName = mainObjName + "_Label_" + pointNames[i];
            double labelPrice = pointPrices[i];
            ENUM_ANCHOR_POINT anchor = ANCHOR_CENTER;
            
            // Get candle High/Low for this point
            int labelBarIndex = iBarShift(NULL, 0, pointTimes[i]);
            double candleHigh = (labelBarIndex >= 0) ? iHigh(NULL, 0, labelBarIndex) : pointPrices[i];
            double candleLow = (labelBarIndex >= 0) ? iLow(NULL, 0, labelBarIndex) : pointPrices[i];
            
            // Position label relative to candle High/Low (not point price)
            //              High/Low     (         
            if(i == 0 || i == 2) { // A or C (swing lows in bullish, swing highs in bearish)
                if(isBullish) {
                    // A/C are lows - place label below candle low
                    labelPrice = candleLow - labelOffset;
                    anchor = ANCHOR_UPPER;
                } else {
                    // A/C are highs - place label above candle high
                    labelPrice = candleHigh + labelOffset;
                    anchor = ANCHOR_LOWER;
                }
            } else { // B or D (swing highs in bullish, swing lows in bearish)
                if(isBullish) {
                    // B/D are highs - place label above candle high
                    labelPrice = candleHigh + labelOffset;
                    anchor = ANCHOR_LOWER;
                } else {
                    // B/D are lows - place label below candle low
                    labelPrice = candleLow - labelOffset;
                    anchor = ANCHOR_UPPER;
                }
            }
            
            if(ObjectFind(0, labelName) < 0) {
                if(!ObjectCreate(0, labelName, OBJ_TEXT, 0, pointTimes[i], labelPrice)) {
                    #ifdef ENABLE_DEBUG_LOGS
                    Print("==================== Failed to create label ", pointNames[i], " | Error: ", GetLastError());
                    #endif
                } else {
                    #ifdef ENABLE_DEBUG_LOGS
                    Print("==================== Created label ", pointNames[i]);
                    #endif
                }
                ObjectSetString(0, labelName, OBJPROP_TEXT, pointNames[i]);
                ObjectSetInteger(0, labelName, OBJPROP_COLOR, TH3SessionPointInk());
                ObjectSetInteger(0, labelName, OBJPROP_FONTSIZE, 10);
                ObjectSetString(0, labelName, OBJPROP_FONT, BioChromeFont());
                ObjectSetInteger(0, labelName, OBJPROP_ANCHOR, anchor);
                ObjectSetInteger(0, labelName, OBJPROP_SELECTABLE, false);
            } else {
                ObjectMove(0, labelName, 0, pointTimes[i], labelPrice);
                ObjectSetInteger(0, labelName, OBJPROP_ANCHOR, anchor);
                #ifdef ENABLE_DEBUG_LOGS
                Print("==================== Updated existing label ", pointNames[i]);
                #endif
            }
        }
        else if(ObjectFind(0, mainObjName + "_Label_" + pointNames[i]) >= 0)
            ObjectDelete(0, mainObjName + "_Label_" + pointNames[i]);
    }
    
    // P-TH3-LEG-01 (2026-11-15) — THE LEG *IS* THE MEASURE'S DRAWING.
    // Not a second implementation: the SAME writer the leg meter uses
    // (LegMeasureInk, TH3Tool_B) draws the line, its three baked rings, the
    // selection width and the F-mute parking, from the same two anchors — so
    // every fix that writer already carries (P-LM-15/16b/17/20/21) arrives
    // here for free, and the two tools' legs cannot drift apart.
    if(legPts)
    {
        LegMeasureInk(mainObjName, tA, pA, tD, pD, legInk, true);
        // the ABCD-only ink is not this shape's ink
        ObjectDelete(0, mainObjName + "_Line_AB");
        ObjectDelete(0, mainObjName + "_Line_BC");
        ObjectDelete(0, mainObjName + "_Line_CD");
        ObjectDelete(0, mainObjName + "_CDLabel");
    }
    else
    {
        // a family that stopped being a leg: the measure's ink is not its own
        if(ObjectFind(0, mainObjName + "_Line") >= 0) ObjectDelete(0, mainObjName + "_Line");
        if(ObjectFind(0, mainObjName + "_H1")   >= 0) ObjectDelete(0, mainObjName + "_H1");
        if(ObjectFind(0, mainObjName + "_H2")   >= 0) ObjectDelete(0, mainObjName + "_H2");
        if(ObjectFind(0, mainObjName + "_Mid")  >= 0) ObjectDelete(0, mainObjName + "_Mid");
    }

    if(!legPts)
    {
    // Draw line AB (solid)
    string lineAB = mainObjName + "_Line_AB";
    if(ObjectFind(0, lineAB) < 0) {
        if(!ObjectCreate(0, lineAB, OBJ_TREND, 0, tA, pA, tB, pB)) {
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== Failed to create Line AB | Error: ", GetLastError());
            #endif
        } else {
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== Created Line AB");
            #endif
        }
        // TH3TOOL-ON (2026-09-19): the card's own LOOK rows are honored here —
        // COLOR / WIDTH / STYLE (and PIP COLOR on the info text) were the tool's
        // own settings. Without these readers the three rows could only move
        // their own switch (P-UI-46's shape; probe-budget's live-control caught
        // exactly that). The AB=CD inputs stay the FALLBACK when the tool's own
        // colour is clrNONE (its shipped default).
        ObjectSetInteger(0, lineAB, OBJPROP_COLOR, TH3SessionLineInk());
        ObjectSetInteger(0, lineAB, OBJPROP_WIDTH, g_th3Width);
        ObjectSetInteger(0, lineAB, OBJPROP_STYLE, g_th3Style);
        ObjectSetInteger(0, lineAB, OBJPROP_RAY_RIGHT, false);
        ObjectSetInteger(0, lineAB, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, lineAB, OBJPROP_BACK, false);
    } else {
        ObjectMove(0, lineAB, 0, tA, pA);
        ObjectMove(0, lineAB, 1, tB, pB);
        // P-TH3-PERF-02 (2026-09-19) — a panel LOOK edit lands HERE, without
        // recreating the object — and only when it actually changed. MT4
        // repaints on every ObjectSet*, so the read-then-write guard is what
        // keeps a drag/repaint loop from paying for three writes per frame
        // (the project's perf law: never write a chart property you would not
        // change). Without this the WIDTH/STYLE/COLOR rows had a reader but no
        // re-apply path, so an edit only showed up after the object was gone.
        color wantClr = TH3SessionLineInk();   // P-UI-97: the same resolved ink as the create path
        if((color)ObjectGetInteger(0, lineAB, OBJPROP_COLOR) != wantClr)
            ObjectSetInteger(0, lineAB, OBJPROP_COLOR, wantClr);
        if((int)ObjectGetInteger(0, lineAB, OBJPROP_WIDTH) != g_th3Width)
            ObjectSetInteger(0, lineAB, OBJPROP_WIDTH, g_th3Width);
        if((int)ObjectGetInteger(0, lineAB, OBJPROP_STYLE) != (int)g_th3Style)
            ObjectSetInteger(0, lineAB, OBJPROP_STYLE, g_th3Style);
    }
    
    // Draw line BC (dotted)
    string lineBC = mainObjName + "_Line_BC";
    if(ObjectFind(0, lineBC) < 0) {
        if(!ObjectCreate(0, lineBC, OBJ_TREND, 0, tB, pB, tC, pC)) {
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== Failed to create Line BC | Error: ", GetLastError());
            #endif
        } else {
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== Created Line BC");
            #endif
        }
        ObjectSetInteger(0, lineBC, OBJPROP_COLOR, TH3InkForChart(clrGray));   // P-UI-97: gray 128 is left as it is on either paper
        ObjectSetInteger(0, lineBC, OBJPROP_WIDTH, 1);
        ObjectSetInteger(0, lineBC, OBJPROP_STYLE, STYLE_DOT);
        ObjectSetInteger(0, lineBC, OBJPROP_RAY_RIGHT, false);
        ObjectSetInteger(0, lineBC, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, lineBC, OBJPROP_BACK, true);
    } else {
        ObjectMove(0, lineBC, 0, tB, pB);
        ObjectMove(0, lineBC, 1, tC, pC);
    }

    // P-TH3-D4 (2026-09-20) — THE CD LEG DRAWS. Clicks are A/B/C/D, so the
    // C->D leg is user-placed ink like AB (same width/style/ink), not a
    // computed projection. Without it D floated with no leg into it.
    string lineCD = mainObjName + "_Line_CD";
    // P-TH3-DRAG-01: a LEG's body is a handle too — the measure tool's whole-
    // leg drag. Its line is the only selectable object of the pair (the ends
    // are arrows), so MT4 hands the gesture to us through OBJECT_DRAG. Nothing
    // is written to it while the hand holds it (a write cancels that drag).
    bool cdHeld = (lineCD == g_th3DragPoint);
    if(ObjectFind(0, lineCD) < 0) {
        if(!ObjectCreate(0, lineCD, OBJ_TREND, 0, tC, pC, tD, pD)) {
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== Failed to create Line CD | Error: ", GetLastError());
            #endif
        } else {
            #ifdef ENABLE_DEBUG_LOGS
            Print("==================== Created Line CD");
            #endif
        }
        ObjectSetInteger(0, lineCD, OBJPROP_COLOR, (legPts ? legInk : TH3SessionLineInk()));   // P-TH3-STEP-23: the leg line wears the measure ink
        ObjectSetInteger(0, lineCD, OBJPROP_WIDTH, (legPts ? LEG_LINE_W : g_th3Width));   // P-TH3-LEG-01: the measure's own weight
        ObjectSetInteger(0, lineCD, OBJPROP_STYLE, (legPts ? STYLE_SOLID : g_th3Style));   // P-TH3-LEG-01: the measure's line is solid
        ObjectSetInteger(0, lineCD, OBJPROP_RAY_RIGHT, false);
        ObjectSetInteger(0, lineCD, OBJPROP_SELECTABLE, legPts);
        ObjectSetInteger(0, lineCD, OBJPROP_BACK, false);
    } else if(!cdHeld) {
        ObjectMove(0, lineCD, 0, tC, pC);
        ObjectMove(0, lineCD, 1, tD, pD);
        // P-TH3-STEP-23 + DRAG-01: the leg keeps the measure's DIRECTION ink on
        // every pass, not only at birth (the move branch used to repaint it in
        // the tool ink, so a blue leg turned violet on the next redraw).
        color wantCD = (legPts ? legInk : TH3SessionLineInk());
        int wantStyle = (legPts ? STYLE_SOLID : (int)g_th3Style);   // P-TH3-LEG-01
        int wantW     = (legPts ? LEG_LINE_W : g_th3Width);         // P-TH3-LEG-01
        if((color)ObjectGetInteger(0, lineCD, OBJPROP_COLOR) != wantCD)
            ObjectSetInteger(0, lineCD, OBJPROP_COLOR, wantCD);
        if((int)ObjectGetInteger(0, lineCD, OBJPROP_WIDTH) != wantW)
            ObjectSetInteger(0, lineCD, OBJPROP_WIDTH, wantW);
        if((int)ObjectGetInteger(0, lineCD, OBJPROP_STYLE) != wantStyle)
            ObjectSetInteger(0, lineCD, OBJPROP_STYLE, wantStyle);
        if((bool)ObjectGetInteger(0, lineCD, OBJPROP_SELECTABLE) != legPts)
            ObjectSetInteger(0, lineCD, OBJPROP_SELECTABLE, legPts);
    }

    // P-TH3-D4h (2026-09-21, user: «خط های بنفش که از سر نقاط به عقب کشیده شده
    // رو حذف کن»): the two magenta level lines are RETIRED — _Ray_D (D's price
    // rayed LEFT into the past) and _Ray_C (C's price, B->C). The names survive
    // only as a retired sweep: a pattern drawn by an older build carries them,
    // and its next redraw deletes them. Never create them again.
    ObjectDelete(0, mainObjName + "_Ray_D");
    ObjectDelete(0, mainObjName + "_Ray_C");

    // P-TH3-D4f — CD LEG LABEL. A small text at the midpoint of CD showing
    // only the ownerTF name (e.g. "H1") so the trader reads which timeframe
    // owns the leg without needing the full caption.
    {
        string cdLbl = mainObjName + "_CDLabel";
        if(TH3LabelsVisible())
        {
            datetime tCD_mid = tC + (tD - tC) / 2;
            double   pCD_mid = (pC + pD) / 2.0;
            string   cdLblText = TH3TfName(ownerTF);
            if(ObjectFind(0, cdLbl) < 0) {
                if(ObjectCreate(0, cdLbl, OBJ_TEXT, 0, tCD_mid, pCD_mid)) {
                    ObjectSetString( 0, cdLbl, OBJPROP_TEXT,      cdLblText);
                    ObjectSetString( 0, cdLbl, OBJPROP_FONT,      BioChromeFont());
                    ObjectSetInteger(0, cdLbl, OBJPROP_FONTSIZE,  9);
                    ObjectSetInteger(0, cdLbl, OBJPROP_COLOR,     clrMagenta);
                    ObjectSetInteger(0, cdLbl, OBJPROP_ANCHOR,    ANCHOR_CENTER);
                    ObjectSetInteger(0, cdLbl, OBJPROP_SELECTABLE,false);
                    ObjectSetInteger(0, cdLbl, OBJPROP_BACK,      false);
                }
            } else {
                ObjectMove(0, cdLbl, 0, tCD_mid, pCD_mid);
                if(ObjectGetString(0, cdLbl, OBJPROP_TEXT) != cdLblText)
                    ObjectSetString(0, cdLbl, OBJPROP_TEXT, cdLblText);
            }
        }
        else if(ObjectFind(0, cdLbl) >= 0)
            ObjectDelete(0, cdLbl);
    }
    }   // P-TH3-LEG-01: end of the ABCD-only ink

    // P-TH3-D4f — BASE LEG MARKER (v12).
    // Two-pass approach (no running-opposite ambiguity):
    //
    // Pass 1 — find the END bar of the base leg:
    //   The base leg ends at the local extreme NEAREST to pA in the CD
    //   direction, BEFORE barA, with |extreme - pA| <= 1 ATR.
    //   We take the CLOSEST (smallest distance) such bar.
    //
    // Pass 2 — find the START bar of the base leg:
    //   From the END bar, walk further back and find the HIGHEST high
    //   (bearish) or LOWEST low (bullish) — that is the base leg's start.
    //   No distance gate; just the global max/min before the end bar.
    //
        // Size check: the base leg must be >= CD * 0.80. mlBaseLeg feeds the
        // caption's `baseleg` ratio, so the measure stays even though its ticks
        // are gone (P-TH3-D4h).
    double mlBaseLeg = 0;
    double mlRatio      = 0;
    {
        int    barA      = iBarShift(NULL, 0, tA);
        int    lookback  = MathMin(500, iBars(NULL, 0) - 1);
        double atrWindow = TH3PatternStepRung();
        if(atrWindow <= 0) atrWindow = CD_Distance;

        // --- Pass 1: END bar = bar with extreme closest to pA before barA ---
        int    bestEndBar  = -1;
        double bestEndDist = 1e9;
        for(int k = barA + 1; k <= lookback; k++)
        {
            double ext  = dirDown ? iLow(NULL, 0, k) : iHigh(NULL, 0, k);
            double dist = MathAbs(ext - pA);
            if(dist <= atrWindow && dist < bestEndDist)
            {
                bestEndDist = dist;
                bestEndBar  = k;
            }
        }

        // --- Pass 2: START bar = global opposite extreme before END bar ---
        int    bestStartBar = -1;
        double bestStartVal = dirDown ? -1e9 : 1e9;
        if(bestEndBar >= 0)
        {
            for(int k = bestEndBar + 1; k <= lookback; k++)
            {
                double ext = dirDown ? iHigh(NULL, 0, k) : iLow(NULL, 0, k);
                if(dirDown ? (ext > bestStartVal) : (ext < bestStartVal))
                {
                    bestStartVal = ext;
                    bestStartBar = k;
                }
            }
        }

        // Size check
        if(bestEndBar >= 0 && bestStartBar >= 0)
        {
            double endExt   = dirDown ? iLow (NULL,0,bestEndBar)
                                      : iHigh(NULL,0,bestEndBar);
            mlBaseLeg = MathAbs(bestStartVal - endExt);
        }

        // P-TH3-D4h (2026-09-21, user: «تیک های مادر»): the base-leg ticks are
        // RETIRED — _MPTick (start) and _MPTickB (end), lime/red width-3. The
        // measurement above STAYS (mlBaseLeg feeds the caption); only the two
        // objects go, swept here so an older build's ticks die on redraw. Never
        // create them again.
        ObjectDelete(0, mainObjName + "_MPTick");
        ObjectDelete(0, mainObjName + "_MPTickB");
    }

    // Draw TH3-style targets (Step1, Step3, Step5, Step7) from D (P-TH3-D4)
    string targetNames[4] = {"Step1", "Step3", "Step5", "Step7"};
    // P-TH3-STEP-16 (§3): the ODD rungs carry the spec's own inks — Step 1 plain
    // (dodger blue), Step 3 the primary target in ORANGE, Step 5 the macro
    // milestone in GREEN, Step 7 the exhaustion level in BROWN. Brown replaces
    // the old gold: gold and lime green are both near-invisible on white paper
    // (P-UI-97's reason for TH3InkForChart), so an exhaustion level nobody can
    // see is not a level. Every hue still goes through TH3InkForChart below.
    color targetColors[4] = {clrDodgerBlue, clrOrangeRed, clrLimeGreen, clrBrown};
    double targetLevels[4];
    
    // P-TH3-D4 (2026-09-20) — THE LADDER PROJECTS FROM THE PLACED D.
    // The 4th click IS D (tD,pD): Step1 sits exactly one step past D
    // (pD +/- 1.0*step), Step3/5/7 at 3/5/7 steps. No RealD walk shifts
    // the origin: the 83.1-vs-39.7 gap was that walk moving the base 68
    // bars into the future while the caption still read the seed step.
    if(isBullish) {
        targetLevels[0] = pD + (1.0 * baseUnit);
        targetLevels[1] = pD + (3.0 * baseUnit);
        targetLevels[2] = pD + (5.0 * baseUnit);
        targetLevels[3] = pD + (7.0 * baseUnit);
    } else {
        targetLevels[0] = pD - (1.0 * baseUnit);
        targetLevels[1] = pD - (3.0 * baseUnit);
        targetLevels[2] = pD - (5.0 * baseUnit);
        targetLevels[3] = pD - (7.0 * baseUnit);
    }
    
    double targetPips[4];
    for(int i = 0; i < 4; i++) {
        targetPips[i] = MathAbs(baseUnit * (i*2 + 1)) / pipSize;
    }

    // P-TH3-DISC: the EVEN rungs (2/4/6) ride WITH the ladder, another ink.
    double midLevels[3];
    double midPips[3];
    ArrayInitialize(midLevels, 0.0);
    ArrayInitialize(midPips, 0.0);
    for(int mi = 0; mi < 3; mi++) {
        int mStep = 2 * (mi + 1);
        midLevels[mi] = isBullish ? pD + (mStep * baseUnit) : pD - (mStep * baseUnit);
        midPips[mi] = MathAbs(baseUnit * mStep) / pipSize;
    }
    
    datetime startTime = tD;   // P-TH3-D4: the ladder starts at the placed D
    // P-TH3-ZONE-03 (2026-10-05) — THE BANDS TRADE FORWARD. The boxes ended
    // 100 bars BEHIND D (history side) while the lines ray right into the
    // trade: every zone stood 4/4 in the census yet none painted beside its
    // line. Rectangles cannot ray, so the end anchors 100 bars past the
    // CURRENT bar — the bands now ride under the lines where price goes.
    // (The fibo lines share these times; their RAY_RIGHT makes the end
    // anchor irrelevant to them, so their look does not move.)
    // P-TH3-ZONE-05: the anchor is a CONSTANT, not «now + 100 bars». Sliding
    // it on every tick made each pass rewrite both anchors of every zone for a
    // picture that is visually identical — the band only appears to move when
    // a new bar closes, and 100 bars ahead of D already covers the trade. It
    // is derived from D (which only changes when the user drags a point) so a
    // still chart costs nothing here.
    datetime endTime = tD + (100 * PeriodSeconds());
    // P-TH3-ZONE-04: the style family the zones on the chart were BORN in. A
    // -1 first pass means «nothing on the chart yet», so the first frame builds
    // without a sweep; after that the sweep runs only when the user changes the
    // style, which is the ONLY event that must re-order paint (P-LOG-10: MT4
    // paints in creation order, so a style flip needs a re-birth, a step change
    // does not).
    static int s_zoneStyleFamily = -1;
    
    // GOLD VERSION: Use configurable zone height from input parameter
    // Convert from percentage (1-100) to decimal (0.01-1.0)
    double zoneHeightPercent = inpTH3ZoneHeightPercent / 100.0;
    
    // Validate and clamp
    if(zoneHeightPercent < 0.01) zoneHeightPercent = 0.01;
    if(zoneHeightPercent > 1.0) zoneHeightPercent = 1.0;
    
    // P-TH3-ZONE-01 (2026-09-19) — THE PERCENT IS THE WHOLE BAND, NOT ITS HALF.
    // The line read `baseUnit * zoneHeightPercent`, so a 33% input drew a band of
    // 2 x 33% = 66% of the step while every other zone family in this project
    // reads the SAME input as the FULL height: `UnifiedZoneSystem`/`LevelPipeline`
    // build `zoneHeight = stepSize * heightPercent * 0.5` (their comment: "0.5
    // because height"), i.e. `heightPercent == 1.0` is the boundary case of one
    // whole step. The label below printed the full height in pips, so label and
    // band disagreed by exactly 2x — the user's «بازه رو اشتباه میندازه»: he set
    // 33% and the chart threw a band twice that. Now the drawn band IS the
    // percentage of the step, both halves come from one number, and the label
    // states the height it draws.
    // P-TH3-BAND-03 (2026-11-19) — THE TH3 BAND IS THE B BOX, NOT 33% OF THE STEP.
    // MEASURED 2026-11-19 GBPUSD,M5 (screenshot 09:20): the B box was 2.8p (P) while
    // every TH3 zone band drew 5.5 x 33% = 1.8p — two different bands on one chart,
    // which is the report «اندازه باکس های th3 tools چرا اندازه زون باکس B نیست».
    // The level family's own law is the answer: a 100% band IS P (contract.md:1039,
    // ZoneBand_Owner:170), and the box draws exactly that band. So when the box is
    // set its height IS the band — the percent row cannot shrink it below the box.
    // 0 = OFF keeps the percent law unchanged (the shipped 33% look).
    double zoneHalfWidth = (baseSize > 0.0)
                           ? (baseSize * 0.5)
                           : (baseUnit * zoneHeightPercent * 0.5);
    // P-TH3-ZONE-04: how many zone objects this pass BUILT. The census below
    // prints it, so a report can tell «drawn once» from «rebuilt every tick».
    int zoneBornThisPass = 0;
    
    for(int i = 0; i < 4; i++) {
        string lineName = mainObjName + "_Target_" + IntegerToString(i+1);
        double centerPrice = targetLevels[i];
        // targetLevels feeds OBJ_FIBO/OBJ_TREND and OBJ_RECTANGLE directly; a
        // non-finite member used to reach MT4's writer as-is. An anchor the engine
        // cannot trust is skipped as a family, never painted as 0.00000.
        if(!MathIsValidNumber(centerPrice) || centerPrice <= 0.0) continue;
        double upperZone = centerPrice + zoneHalfWidth;
        double lowerZone = centerPrice - zoneHalfWidth;
        // P-UI-97: the ladder's four hues (dodger blue / orange red / lime green / gold)
        // are a palette, not a promise — gold and lime green are invisible on white, so
        // the ink is resolved BEFORE the transparency blend that mixes it with the paper.
        color zoneColor = TH3InkForChart((inpTH3ZoneColor == clrNONE) ? targetColors[i] : inpTH3ZoneColor);
        color targetInk = TH3InkForChart(targetColors[i]);
        // Apply the zone transparency to the box/border color (blend with background)
        zoneColor = GetZoneRenderColor(zoneColor, inpTH3ZoneTransparency);
        
        if(ObjectFind(0, lineName) < 0) {
            if(!ObjectCreate(0, lineName, OBJ_FIBO, 0, startTime, centerPrice, endTime, centerPrice))
                continue;   // incompatible type/name for this fibo — the zone for this target is retried next pass, not hijacked
            ObjectSetInteger(0, lineName, OBJPROP_COLOR, targetInk);
            ObjectSetInteger(0, lineName, OBJPROP_LEVELCOLOR, targetInk);
            ObjectSetInteger(0, lineName, OBJPROP_WIDTH, 2);
            ObjectSetInteger(0, lineName, OBJPROP_LEVELWIDTH, 2);
            ObjectSetInteger(0, lineName, OBJPROP_RAY_RIGHT, inpABCDExtendCD);
            ObjectSetInteger(0, lineName, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, lineName, OBJPROP_LEVELS, 1);
            ObjectSetDouble(0, lineName, OBJPROP_LEVELVALUE, 0, 0.0);
            
            if(TH3LabelsVisible()) {
                // P-TH3-ZONE-01: the number is the band's FULL height in pips (what
                // is drawn), and the separator is short enough that it stays INSIDE
                // the plot — 20 dashes ran the text past the right edge and cut the
                // height off the chart entirely.
                double zonePips = (zoneHalfWidth * 2.0) / pipSize;
                string labelText = StringFormat("%s (%.1f) ========%.1f", targetNames[i], targetPips[i], zonePips);
                ObjectSetString(0, lineName, OBJPROP_LEVELTEXT, 0, labelText);
            }
        } else {
            // CRITICAL FIX: Update position AND label text when frequency changes
            ObjectMove(0, lineName, 0, startTime, centerPrice);
            ObjectMove(0, lineName, 1, endTime, centerPrice);
            
            // Update label text with new pip values (P-TH3-ZONE-01: full height)
            if(TH3LabelsVisible()) {
                double zonePips = (zoneHalfWidth * 2.0) / pipSize;
                string labelText = StringFormat("%s (%.1f) ========%.1f", targetNames[i], targetPips[i], zonePips);
                ObjectSetString(0, lineName, OBJPROP_LEVELTEXT, 0, labelText);
            }
            else if(ObjectGetString(0, lineName, OBJPROP_LEVELTEXT, 0) != "")
                ObjectSetString(0, lineName, OBJPROP_LEVELTEXT, 0, "");
        }
        
        // Zone objects: BOX styles -> rectangle; HIDDEN -> nothing
        string zoneUpperName = mainObjName + "_ZoneUpper_" + IntegerToString(i+1);
        string zoneLowerName = mainObjName + "_ZoneLower_" + IntegerToString(i+1);
        string zoneBoxName = mainObjName + "_Zone_" + IntegerToString(i+1);

        // P-UI-62: the "hidden" style is retired - visibility is the zone master
        // switch's question, and slot 2 of ENUM_ZONE_STYLE is now OUTLINED. (This
        // module is not included by any build - see ARCHITECTURE.md's retired-modules
        // note - so the edit is here only to keep the names honest for a revival.)
        if(inpTH3ZoneStyle == TH3_ZONE_BOX_EMPTY) {
            // EMPTY BOX: hollow outline drawn as border segments. Works on
            // every MT4 build - OBJ_RECTANGLE with FILL=false is unreliable.
            // P-TH3-ZONE-04 (2026-10-05) — CREATE ONCE, THEN ONLY MOVE. The old
            // branch deleted all three borders and rebuilt them on EVERY pass:
            // three deletes + three creates per rung per frame, for a picture
            // that only ever changes when the step moves. That cost is why the
            // zone «رسم میشه ولی بعد حذف میشه» — MT4 paints in CREATION order
            // (P-LOG-10), so a border re-born every frame lands UNDER the line
            // family and the frame that survives is the last one's. The sweep
            // below now runs only on a STYLE CHANGE, which is the one event
            // that must re-order paint.
            string topBorder = zoneBoxName + "_B_Top";
            string bottomBorder = zoneBoxName + "_B_Bottom";
            string leftBorder = zoneBoxName + "_B_Left";
            if(s_zoneStyleFamily != (int)inpTH3ZoneStyle) {
                if(ObjectFind(0, zoneUpperName) >= 0) ObjectDelete(0, zoneUpperName);
                if(ObjectFind(0, zoneLowerName) >= 0) ObjectDelete(0, zoneLowerName);
                if(ObjectFind(0, zoneBoxName) >= 0) ObjectDelete(0, zoneBoxName);
                if(ObjectFind(0, topBorder) >= 0) ObjectDelete(0, topBorder);
                if(ObjectFind(0, bottomBorder) >= 0) ObjectDelete(0, bottomBorder);
                if(ObjectFind(0, leftBorder) >= 0) ObjectDelete(0, leftBorder);
            }

            // Top border (extends right, matching the filled box)
            if(ObjectFind(0, topBorder) < 0) {
                ObjectCreate(0, topBorder, OBJ_TREND, 0, startTime, upperZone, endTime, upperZone);
                zoneBornThisPass++;
                ObjectSetInteger(0, topBorder, OBJPROP_COLOR, zoneColor);
                ObjectSetInteger(0, topBorder, OBJPROP_STYLE, inpTH3ZoneBorderStyle);
                ObjectSetInteger(0, topBorder, OBJPROP_WIDTH, inpTH3ZoneBorderWidth);
                ObjectSetInteger(0, topBorder, OBJPROP_RAY_RIGHT, inpABCDExtendCD);
                ObjectSetInteger(0, topBorder, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, topBorder, OBJPROP_BACK, true);
            } else {
                ObjectMove(0, topBorder, 0, startTime, upperZone);
                ObjectMove(0, topBorder, 1, endTime, upperZone);
                ObjectSetInteger(0, topBorder, OBJPROP_COLOR, zoneColor);
                ObjectSetInteger(0, topBorder, OBJPROP_STYLE, inpTH3ZoneBorderStyle);
                ObjectSetInteger(0, topBorder, OBJPROP_WIDTH, inpTH3ZoneBorderWidth);
            }

            // Bottom border (extends right, matching the filled box)
            if(ObjectFind(0, bottomBorder) < 0) {
                ObjectCreate(0, bottomBorder, OBJ_TREND, 0, startTime, lowerZone, endTime, lowerZone);
                zoneBornThisPass++;
                ObjectSetInteger(0, bottomBorder, OBJPROP_COLOR, zoneColor);
                ObjectSetInteger(0, bottomBorder, OBJPROP_STYLE, inpTH3ZoneBorderStyle);
                ObjectSetInteger(0, bottomBorder, OBJPROP_WIDTH, inpTH3ZoneBorderWidth);
                ObjectSetInteger(0, bottomBorder, OBJPROP_RAY_RIGHT, inpABCDExtendCD);
                ObjectSetInteger(0, bottomBorder, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, bottomBorder, OBJPROP_BACK, true);
            } else {
                ObjectMove(0, bottomBorder, 0, startTime, lowerZone);
                ObjectMove(0, bottomBorder, 1, endTime, lowerZone);
                ObjectSetInteger(0, bottomBorder, OBJPROP_COLOR, zoneColor);
                ObjectSetInteger(0, bottomBorder, OBJPROP_STYLE, inpTH3ZoneBorderStyle);
                ObjectSetInteger(0, bottomBorder, OBJPROP_WIDTH, inpTH3ZoneBorderWidth);
            }

            // Left border (vertical - closes the outline)
            if(ObjectFind(0, leftBorder) < 0) {
                ObjectCreate(0, leftBorder, OBJ_TREND, 0, startTime, lowerZone, startTime, upperZone);
                zoneBornThisPass++;
                ObjectSetInteger(0, leftBorder, OBJPROP_COLOR, zoneColor);
                ObjectSetInteger(0, leftBorder, OBJPROP_STYLE, inpTH3ZoneBorderStyle);
                ObjectSetInteger(0, leftBorder, OBJPROP_WIDTH, inpTH3ZoneBorderWidth);
                ObjectSetInteger(0, leftBorder, OBJPROP_RAY_RIGHT, false);
                ObjectSetInteger(0, leftBorder, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, leftBorder, OBJPROP_BACK, true);
            } else {
                ObjectMove(0, leftBorder, 0, startTime, lowerZone);
                ObjectMove(0, leftBorder, 1, startTime, upperZone);
                ObjectSetInteger(0, leftBorder, OBJPROP_COLOR, zoneColor);
                ObjectSetInteger(0, leftBorder, OBJPROP_STYLE, inpTH3ZoneBorderStyle);
                ObjectSetInteger(0, leftBorder, OBJPROP_WIDTH, inpTH3ZoneBorderWidth);
            }
        }
        else {
            // BOX_FILLED: single filled rectangle zone
            // P-TH3-ZONE-04: same law as the branch above — the deletes run on a
            // STYLE change only, never per frame.
            string topBorder = zoneBoxName + "_B_Top";
            string bottomBorder = zoneBoxName + "_B_Bottom";
            string leftBorder = zoneBoxName + "_B_Left";
            if(s_zoneStyleFamily != (int)inpTH3ZoneStyle) {
                if(ObjectFind(0, zoneUpperName) >= 0) ObjectDelete(0, zoneUpperName);
                if(ObjectFind(0, zoneLowerName) >= 0) ObjectDelete(0, zoneLowerName);
                if(ObjectFind(0, topBorder) >= 0) ObjectDelete(0, topBorder);
                if(ObjectFind(0, bottomBorder) >= 0) ObjectDelete(0, bottomBorder);
                if(ObjectFind(0, leftBorder) >= 0) ObjectDelete(0, leftBorder);
                // P-TH3-ZONE-06: the band is re-born with the fix so a chart that
                // already carries a BACK=true rectangle picks up the new layer
                // on the very next draw. One delete, once, not a per-frame loop.
                if(ObjectFind(0, zoneBoxName) >= 0) ObjectDelete(0, zoneBoxName);
            }

            if(ObjectFind(0, zoneBoxName) < 0) {
                zoneBornThisPass++;
                if(ObjectCreate(0, zoneBoxName, OBJ_RECTANGLE, 0, startTime, lowerZone, endTime, upperZone)) {
                    ObjectSetInteger(0, zoneBoxName, OBJPROP_COLOR, zoneColor);
                    ObjectSetInteger(0, zoneBoxName, OBJPROP_FILL, true);
                    ObjectSetInteger(0, zoneBoxName, OBJPROP_STYLE, inpTH3ZoneBorderStyle);
                    ObjectSetInteger(0, zoneBoxName, OBJPROP_WIDTH, inpTH3ZoneBorderWidth);
                    ObjectSetInteger(0, zoneBoxName, OBJPROP_RAY_RIGHT, inpABCDExtendCD);
                    ObjectSetInteger(0, zoneBoxName, OBJPROP_SELECTABLE, false);
                    // P-TH3-ZONE-06 (2026-10-05) — THE FILLED BAND MUST BE ON THE
                    // GRAPH. This wrote OBJPROP_BACK=true on a FILLED rectangle,
                    // which in MT4 paints it BEHIND the candles: the object stood
                    // 4/4 in every census and the user saw nothing — the
                    // «انگار رسم نمیشه». A filled band is the one surface here
                    // that must sit IN FRONT of price (the EMPTY family keeps
                    // BACK=true: it is a hairline outline and must not cover
                    // candles). This is a create-time property, so an existing
                    // band is re-born once by the sweep below to pick it up.
                    ObjectSetInteger(0, zoneBoxName, OBJPROP_BACK, false);
                }
            } else {
                ObjectMove(0, zoneBoxName, 0, startTime, lowerZone);
                ObjectMove(0, zoneBoxName, 1, endTime, upperZone);
                ObjectSetInteger(0, zoneBoxName, OBJPROP_COLOR, zoneColor);
                ObjectSetInteger(0, zoneBoxName, OBJPROP_FILL, true);
                ObjectSetInteger(0, zoneBoxName, OBJPROP_BACK, false);
            }
        }
    }
    // P-TH3-ZONE-04: the family is now BORN, so the next pass skips the sweep
    // and pays only the moves. One write per pass, not six.
    s_zoneStyleFamily = (int)inpTH3ZoneStyle;
    
    // P-TH3-DISC: the even rungs' ink — dotted gray, no zones. Same family
    // discipline as the targets (create once, move after; masked with the
    // ladder in TH3LadderSetVisible, matched in TH3IsLadderName).
    for(int mi = 0; mi < 3; mi++) {
        int mStep = 2 * (mi + 1);
        string midName = mainObjName + "_Mid_" + IntegerToString(mStep);
        string midText = StringFormat("Step%d (%.1f)", mStep, midPips[mi]);
        if(ObjectFind(0, midName) < 0) {
            if(ObjectCreate(0, midName, OBJ_FIBO, 0, startTime, midLevels[mi], endTime, midLevels[mi])) {
                ObjectSetInteger(0, midName, OBJPROP_COLOR, TH3InkForChart(clrGray));
                ObjectSetInteger(0, midName, OBJPROP_LEVELCOLOR, TH3InkForChart(clrGray));
                ObjectSetInteger(0, midName, OBJPROP_WIDTH, 1);
                ObjectSetInteger(0, midName, OBJPROP_LEVELWIDTH, 1);
                ObjectSetInteger(0, midName, OBJPROP_STYLE, STYLE_DOT);
                ObjectSetInteger(0, midName, OBJPROP_LEVELSTYLE, STYLE_DOT);
                ObjectSetInteger(0, midName, OBJPROP_RAY_RIGHT, inpABCDExtendCD);
                ObjectSetInteger(0, midName, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, midName, OBJPROP_LEVELS, 1);
                ObjectSetDouble(0, midName, OBJPROP_LEVELVALUE, 0, 0.0);
            }
        } else {
            ObjectMove(0, midName, 0, startTime, midLevels[mi]);
            ObjectMove(0, midName, 1, endTime, midLevels[mi]);
        }
        if(TH3LabelsVisible()) {
            if(ObjectGetString(0, midName, OBJPROP_LEVELTEXT, 0) != midText)
                ObjectSetString(0, midName, OBJPROP_LEVELTEXT, 0, midText);
        } else if(ObjectGetString(0, midName, OBJPROP_LEVELTEXT, 0) != "") {
            ObjectSetString(0, midName, OBJPROP_LEVELTEXT, 0, "");
        }
    }

    // P-TH3-ZONE-02 (2026-10-05) — ZONE CENSUS, ONE LINE PER DRAW. The lines
    // paint while the bands read missing, and both come from one loop — so the
    // next occurrence must name setting-vs-code itself: how many of the four
    // zone boxes stand, and the three inputs that render them. Draw-paced
    // (never per tick), so the cost is one line per user gesture.
    // P-TH3-ZONE-04: `born` is the new column, and it is the one that settles
    // «drawn then deleted» — a pass that BUILDS reports born=4, a pass that only
    // re-seats them reports born=0 with bornTotal=4. The two are the same
    // picture; only the cost differs, and now the log says which one ran.
    {
        int zoneStand = 0, zoneBorn = 0;
        string zoneSeen = "";
        for(int zi = 1; zi <= 4; zi++)
        {
            string znm = mainObjName + "_Zone_" + IntegerToString(zi);
            if(ObjectFind(0, znm) < 0) continue;
            zoneStand++;
            // existence is not paint: mask, box and ink decide the pixels.
            // P-TH3-ZONE-06: `bk=` carries the LAYER, because «exists but unseen»
            // was exactly the class of bug here — a BACK=true filled rectangle
            // reads 4/4 in every field above and paints behind the candles.
            zoneSeen += StringFormat(" [%d t0=%s t1=%s p0=%s p1=%s tf=%d cl=%d bk=%d]",
                zi, TimeToString((datetime)ObjectGetInteger(0, znm, OBJPROP_TIME, 0)),
                TimeToString((datetime)ObjectGetInteger(0, znm, OBJPROP_TIME, 1)),
                DoubleToString(ObjectGetDouble(0, znm, OBJPROP_PRICE, 0), Digits),
                DoubleToString(ObjectGetDouble(0, znm, OBJPROP_PRICE, 1), Digits),
                (int)ObjectGetInteger(0, znm, OBJPROP_TIMEFRAMES),
                (int)ObjectGetInteger(0, znm, OBJPROP_COLOR),
                (int)ObjectGetInteger(0, znm, OBJPROP_BACK));
        }
        // the borders of the EMPTY family are the same family, counted the same way
        for(int zi = 1; zi <= 4; zi++)
        {
            string znm = mainObjName + "_Zone_" + IntegerToString(zi) + "_B_Top";
            if(ObjectFind(0, znm) < 0) continue;
            zoneStand++;
            zoneBorn++;
        }
        Print("TH3: zones stand=", zoneStand, "/4 borders=", zoneBorn,
              " bornThisPass=", zoneBornThisPass,
              " style=", (int)inpTH3ZoneStyle,
              " sweep=", (s_zoneStyleFamily == (int)inpTH3ZoneStyle ? "no" : "YES"),
              " tr=", inpTH3ZoneTransparency, " h%=", DoubleToString(inpTH3ZoneHeightPercent, 1),
              zoneSeen);
    }

    // P-TH3-STEP-03: the proof objects (retired by P-TH3-DISC below — the
    // step lines already say where L3 sits; the measure, logs and TH3LOG stay).
    // P-TH3-D4: the interval starts at the placed D (tD,pD), not C.
    // P-TH3-STEP-06/07 (2026-09-19) — THE VERDICT ONLY SPEAKS WHEN IT HAS ONE.
    // The interval and the verdict describe the step the ladder now wears, so
    // they draw exactly when the market voted (hitOK — P-TH3-STEP-07 made that
    // the only condition, pivot or not). Without it there is no proof to show
    // and the two objects are DELETED, so a stale interval from a previous
    // render cannot stay parked on the chart, and a verdict can never carry the
    // empty timeframe name an unclaimed tip used to print ("T3 <-  grid").
    // P-TH3-DISC: the proof interval and verdict are OFF the chart — the step
    // lines already say where L3 sits. The measure, the log lines and TH3LOG
    // stay (the formula still wears the proved step); only the two objects
    // go. Old charts drop them on next redraw.
    ObjectDelete(0, mainObjName + "_HitLine");
    ObjectDelete(0, mainObjName + "_HitLabel");

    // P-TH3-P6e + P-TH3-D4 — THE NESTED BASE AT D, ON THE CHART.
    // The matcher (TH3Pivots_A.mqh) answers which six-condition pivot the
    // placed D hit (tD,pD); this is its ink — ACTIVE pattern only, one badge
    // per chart (the clean-chart rule). Two dotted bounds (extreme +
    // key line, pivot bar -> D, BACK=true so candles stay on top) plus
    // Head/Tail markers at the pivot bar (extreme + keyPrice) plus one
    // compact badge at D: "[ H1 Base | 8.7p | FRESH ]".
    // D is the collision point, so wantHigh = dirDown: a bearish D is a
    // high, a bullish D a low. tol = half the live step, the same ruler
    // the tip corroboration uses. Everything wears the TH3_BASE_ prefix:
    // pattern delete (TH3Tool.mqh) and the full teardown (EventHandlers.mqh)
    // sweep it bulk, and a render with no match DELETES the five objects,
    // so no stale zone survives a drag.
    // P-TH3-BASE-01 (2026-10-24): the prefix WAS `TH3_MP_`. A rename without
    // the sweep leaves a previous build's zone painting beside this one, so
    // the old spelling is deleted once per attach (TH3LegacyMpPrefixSweep).
    // mpState feeds the corner info label (diagnostics): the chart always
    // says WHY no base zone is drawn — off / none / TF+state — so a
    // missing badge is a readable verdict, never a silent mystery.
    TH3LegacyMpPrefixSweep();
    string mpState = "BASE:none";
    bool mpActive = (g_activeABCDPattern == mainObjName);
    string mpHi = "TH3_BASE_" + mainObjName + "_Hi";
    string mpLo = "TH3_BASE_" + mainObjName + "_Lo";
    string mpHead = "TH3_BASE_" + mainObjName + "_Head";
    string mpTail = "TH3_BASE_" + mainObjName + "_Tail";
    string mpBadge = "TH3_BASE_" + mainObjName + "_Badge";
    TH3PivotSix mp;
    // Pillars 1+4 (P-TH3-MP2): the base must predate the pattern origin
    // A (P-TH3-D4: X retired), and distance is scored in closed-step units.
    // The anchor PRICE (A) is wired for the launch test — the leg whose
    // start sits in the node is the leg the node launched. tol is the
    // tier-1 entry only; the matcher's ladder widens it to reach a far base.
    datetime mpAnchor = tA;
    double   mpAnchorPrice = pA;
    bool mpShow = (inpShowNestedBaseZone && mpActive && atrBasis
                   && TH3NestedBasePivotAt(tD, pD, dirDown, 0.5 * baseUnit, mp,
                                       mpAnchor, (closedOK ? closedStep : 0.0), true,
                                       mpAnchorPrice));
    if(mpShow) {
        double mpTop = MathMax(mp.price, mp.keyPrice);
        double mpBot = MathMin(mp.price, mp.keyPrice);
        // bounds: create once, move after (same pattern as _HitLine).
        // P-UI-97: the resolver sits AT the write (no local ink var) —
        // panel-wiring-audit [th3ink] rejects an unresolved ink variable.
        if(ObjectFind(0, mpHi) < 0) {
            if(ObjectCreate(0, mpHi, OBJ_TREND, 0, mp.time, mpTop, tD, mpTop)) {
                ObjectSetInteger(0, mpHi, OBJPROP_COLOR, TH3InkForChart(inpTH3Color));
                ObjectSetInteger(0, mpHi, OBJPROP_STYLE, STYLE_DOT);
                ObjectSetInteger(0, mpHi, OBJPROP_WIDTH, 1);
                ObjectSetInteger(0, mpHi, OBJPROP_RAY_RIGHT, false);
                ObjectSetInteger(0, mpHi, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, mpHi, OBJPROP_BACK, true);
            }
        } else {
            ObjectMove(0, mpHi, 0, mp.time, mpTop);
            ObjectMove(0, mpHi, 1, tD, mpTop);
        }
        if(ObjectFind(0, mpLo) < 0) {
            if(ObjectCreate(0, mpLo, OBJ_TREND, 0, mp.time, mpBot, tD, mpBot)) {
                ObjectSetInteger(0, mpLo, OBJPROP_COLOR, TH3InkForChart(inpTH3Color));
                ObjectSetInteger(0, mpLo, OBJPROP_STYLE, STYLE_DOT);
                ObjectSetInteger(0, mpLo, OBJPROP_WIDTH, 1);
                ObjectSetInteger(0, mpLo, OBJPROP_RAY_RIGHT, false);
                ObjectSetInteger(0, mpLo, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, mpLo, OBJPROP_BACK, true);
            }
        } else {
            ObjectMove(0, mpLo, 0, mp.time, mpBot);
            ObjectMove(0, mpLo, 1, tD, mpBot);
        }
        // P-TH3-D4 — HEAD/TAIL MARKERS. Head = the pivot extreme (mp.price),
        // Tail = the key line (mp.keyPrice): two small circles ON the pivot
        // bar so سر و ته پیوت مادر reads at a glance. Same prefix, same
        // delete discipline as Hi/Lo.
        if(ObjectFind(0, mpHead) < 0) {
            if(ObjectCreate(0, mpHead, OBJ_ARROW, 0, mp.time, mp.price)) {
                ObjectSetInteger(0, mpHead, OBJPROP_ARROWCODE, 159);
                ObjectSetInteger(0, mpHead, OBJPROP_WIDTH, 3);
                ObjectSetInteger(0, mpHead, OBJPROP_COLOR, TH3InkForChart(inpTH3Color));
                ObjectSetInteger(0, mpHead, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, mpHead, OBJPROP_BACK, false);
            }
        } else {
            ObjectMove(0, mpHead, 0, mp.time, mp.price);
        }
        if(ObjectFind(0, mpTail) < 0) {
            if(ObjectCreate(0, mpTail, OBJ_ARROW, 0, mp.time, mp.keyPrice)) {
                ObjectSetInteger(0, mpTail, OBJPROP_ARROWCODE, 159);
                ObjectSetInteger(0, mpTail, OBJPROP_WIDTH, 2);
                ObjectSetInteger(0, mpTail, OBJPROP_COLOR, TH3InkForChart(inpTH3Color));
                ObjectSetInteger(0, mpTail, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, mpTail, OBJPROP_BACK, false);
            }
        } else {
            ObjectMove(0, mpTail, 0, mp.time, mp.keyPrice);
        }
        double mpThickPips = (mpTop - mpBot) / pipSize;
        string mpFlip = ((mp.isHigh != dirDown) ? " | FLIP" : "");
        string mpText = StringFormat("[ %s Base | %.1fp | %s%s ]",
                                     TH3TfName(mp.tf), mpThickPips,
                                     (mp.mitigated ? "MITIGATED" : "FRESH"), mpFlip);
        mpState = StringFormat("BASE:%s %s%s", TH3TfName(mp.tf),
                               (mp.mitigated ? "MIT" : "FRESH"), mpFlip);
        double mpMid = (mpTop + mpBot) / 2.0;
        // P-UI-97: the badge's ink is resolved where it is computed and then worn,
        // so `inpABCDInfoColor` still paints the one caption-side surface that is
        // drawn ON the paper — the readout plate's rows are its own palette now
        // (TH3ReadoutInk), because a theme-flipped row on a fixed dark plate is
        // unreadable (P-TH3-INFO-04).
        color wantInk = TH3InkForChart(inpABCDInfoColor);
        if(TH3LabelsVisible())
        {
            if(ObjectFind(0, mpBadge) < 0) {
                if(ObjectCreate(0, mpBadge, OBJ_TEXT, 0, tD, mpMid)) {
                    ObjectSetString(0, mpBadge, OBJPROP_TEXT, mpText);
                    ObjectSetInteger(0, mpBadge, OBJPROP_COLOR, wantInk);
                    ObjectSetInteger(0, mpBadge, OBJPROP_FONTSIZE, 8);
                    ObjectSetString(0, mpBadge, OBJPROP_FONT, BIO_FONT_BADGE);
                    ObjectSetInteger(0, mpBadge, OBJPROP_ANCHOR, ANCHOR_LEFT);
                    ObjectSetInteger(0, mpBadge, OBJPROP_SELECTABLE, false);
                }
            } else {
                ObjectMove(0, mpBadge, 0, tD, mpMid);
                if(ObjectGetString(0, mpBadge, OBJPROP_TEXT) != mpText)
                    ObjectSetString(0, mpBadge, OBJPROP_TEXT, mpText);
            }
        }
        else if(ObjectFind(0, mpBadge) >= 0)
            ObjectDelete(0, mpBadge);
    } else {
        if(!inpShowNestedBaseZone) mpState = "BASE:off";
        else if(!mpActive) mpState = "BASE:idle";
        // P-TH3-D4b: a miss on the ACTIVE pattern is logged with its own
        // inputs, so the log says whether D found no pivot or was never
        // allowed to look (off/idle/no-step). Rare path (one draw), not per tick.
        if(inpShowNestedBaseZone && mpActive && atrBasis)
        {
            Print("TH3: no nested base at D ", TimeToString(tD), " @ ",
                  DoubleToString(pD, Digits), " dirDown=", (dirDown ? "1" : "0"),
                  " tol=", DoubleToString(0.5 * baseUnit / pipSize, 1), "p",
                  " anchor=", TimeToString(mpAnchor));
            // P-TH3-D4e: scan each TF DIRECTLY (bypassing the read memos) and
            // print (bars, anchor-shift, depth, count) — the memo-vs-scan
            // split pinpoints an empty cache to either "no bars" or a memo bug.
            // Rare path (one miss-draw), never per tick.
            int nTF0 = Period();
            int nTF1 = TH3FractalStepTF(Period(), 1);
            int nTF2 = TH3FractalStepTF(Period(), 2);
            TH3PivotSix nChart[], nStruct[], nMacro[];
            ArrayResize(nChart, TH3_P6_MAX_PIVOTS);
            ArrayResize(nStruct, TH3_P6_MAX_PIVOTS);
            ArrayResize(nMacro, TH3_P6_MAX_PIVOTS);
            int nStf = nTF1, nMtf = nTF2;
            int nNc = TH3SixPivotsScanTF(nTF0, nChart, TH3_P6_MAX_PIVOTS, 400, tD);
            Print("TH3: pivscan tf=", TH3TfName(nTF0), " bars=", iBars(NULL, nTF0),
                  " last=", iBarShift(NULL, nTF0, tD), " found=", nNc);
            int nNs = TH3SixPivotsScanTF(nTF1, nStruct, TH3_P6_MAX_PIVOTS, 400, tD);
            Print("TH3: pivscan tf=", TH3TfName(nTF1), " bars=", iBars(NULL, nTF1),
                  " last=", iBarShift(NULL, nTF1, tD), " found=", nNs);
            int nNm = TH3SixPivotsScanTF(nTF2, nMacro, TH3_P6_MAX_PIVOTS, 400, tD);
            Print("TH3: pivscan tf=", TH3TfName(nTF2), " bars=", iBars(NULL, nTF2),
                  " last=", iBarShift(NULL, nTF2, tD), " found=", nNm);
            bool nFound = false;
            TH3PivotSix nBest;   // initialised below; the compiler cannot see that
            nBest.valid = false; // `nFound` and the assignment are one condition, so
                                 // it warns — an invalid struct is the honest default.
            double nBestD = 1e9;
            for(int nL = 0; nL < 3; nL++)
            {
                int nN = (nL == 0 ? nNc : (nL == 1 ? nNs : nNm));
                for(int nI = 0; nI < nN; nI++)
                {
                    TH3PivotSix nC = (nL == 0 ? nChart[nI] : (nL == 1 ? nStruct[nI] : nMacro[nI]));
                    if(!nC.valid || nC.time > tD) continue;
                    double nD = MathAbs(nC.price - pD);
                    if(nD < nBestD) { nBestD = nD; nBest = nC; nFound = true; }
                }
            }
            if(nFound)
                Print("TH3: nearest pivot to D ",
                      TH3TfName(nBest.tf), (nBest.isHigh ? " H" : " L"),
                      " ", TimeToString(nBest.time), " @ ",
                      DoubleToString(nBest.price, Digits), " (",
                      DoubleToString(nBestD / pipSize, 1), "p away",
                      (nBest.time >= mpAnchor ? ", AFTER anchor" : ", before anchor"),
                      ((nBest.isHigh != dirDown) ? ", FLIP-kind" : ""), ")");
            else
                Print("TH3: nearest pivot to D none (cache nc=", nNc,
                      " ns=", nNs, " nm=", nNm, ")");
        }
        if(ObjectFind(0, mpHi) >= 0) ObjectDelete(0, mpHi);
        if(ObjectFind(0, mpLo) >= 0) ObjectDelete(0, mpLo);
        if(ObjectFind(0, mpHead) >= 0) ObjectDelete(0, mpHead);
        if(ObjectFind(0, mpTail) >= 0) ObjectDelete(0, mpTail);
        if(ObjectFind(0, mpBadge) >= 0) ObjectDelete(0, mpBadge);
    }

    // P-TH3-P6e Tier-2 — ORIGIN, ON THE CHART. Tier-1 answers "which level
    // is D sitting on" (P-TH3-D4) and correctly says nothing when the true
    // base is 300 pips behind: a fixed half-step tol can never reach it.
    // The origin answers "where did the move start": macro layer only,
    // ruler = the pattern's own span |D-A| (a base farther than the pattern
    // is long is another pattern's base). ONE dotted BACK line, origin bar
    // -> D at the origin price, plus an ORG token in the info state —
    // no second badge (the clean-chart rule). Same TH3_BASE_ prefix, same
    // delete discipline as the Tier-1 set above.
    string mpOrg = "TH3_BASE_" + mainObjName + "_Org";
    TH3PivotSix org;
    double orgSpan = MathAbs(pD - pA);   // P-TH3-D4: span measured to the placed D
    bool orgShow = (inpShowNestedBaseZone && mpActive && atrBasis && orgSpan > 0
                    && TH3OriginPivotAt(tD, pD, dirDown, orgSpan, mpAnchor, org));
    if(orgShow) {
        if(ObjectFind(0, mpOrg) < 0) {
            if(ObjectCreate(0, mpOrg, OBJ_TREND, 0, org.time, org.price, tD, org.price)) {
                ObjectSetInteger(0, mpOrg, OBJPROP_COLOR, TH3InkForChart(inpTH3Color));
                ObjectSetInteger(0, mpOrg, OBJPROP_STYLE, STYLE_DOT);
                ObjectSetInteger(0, mpOrg, OBJPROP_WIDTH, 1);
                ObjectSetInteger(0, mpOrg, OBJPROP_RAY_RIGHT, false);
                ObjectSetInteger(0, mpOrg, OBJPROP_SELECTABLE, false);
                ObjectSetInteger(0, mpOrg, OBJPROP_BACK, true);
            }
        } else {
            ObjectMove(0, mpOrg, 0, org.time, org.price);
            ObjectMove(0, mpOrg, 1, tD, org.price);
        }
        mpState += (" ORG:" + TH3TfName(org.tf));
    } else {
        if(ObjectFind(0, mpOrg) >= 0) ObjectDelete(0, mpOrg);
    }

    // P-TH3-DISC: the CD-leg pivot marker is retired with the auto markers —
    // display-only, never in the formula. Old charts drop it on next redraw.
    ObjectDelete(0, mainObjName + "_LegPiv");

    // P-TH3-LOCK — THE STATE MACHINE, ON THE LABEL (the user formula's §4).
    // The gate is measured FROM THE LINES, not from the tip: L3 touched ->
    // >= 1.0-step pullback from the L3 line -> Level5 armed (M1). L5 touched
    // -> >= 2.0-step pullback from the L5 line (M2). Until the gate passes,
    // the chart says WHY the ladder is not yet at Level5 — the red-line rule
    // ("قیمت حق ندارد به صورت شارپ از گام ۳ به گام ۵ برود") made readable.
    string mileState = "";
    {
        double retraceSteps = 0;
        bool ladderUp = !dirDown;   // dirDown: D is a high, the ladder runs DOWN (P-TH3-D4)
        int mile = TH3LadderMilestone(tD, pD, ladderUp, baseUnit, retraceSteps);
        if(mile == 2)      mileState = StringFormat("M2(%.1f)", retraceSteps);
        else if(mile == 1) mileState = StringFormat("M1(%.1f)", retraceSteps);
        else               mileState = StringFormat("M0(%.1f/1.0)", retraceSteps);
    }

    // Info label (corner-based positioning - configurable)
    //     (        -      
    // VISIBILITY: Only shown for active pattern
    //         :                 
    double pips_AB = AB_Distance / pipSize;
    double pips_BC = MathAbs(pC - pB) / pipSize;
    
    // "Step", not "Freq": this number is the movement step — the LIVE one,
    // with its own provenance: which step, from what. The hunter's question
    // ("where do T3 and T5 sit ahead of me?") then answers itself off the
    // ladder lines, because the number that built them is printed here.
    // P-TH3-STEP-04e (2026-09-19) — THE SEED SHOWS BESIDE THE LIVE STEP. The
    // user's demand is that the LADDER ride the movement step, and the movement
    // step is the market's: once a reaction has voted, `Step` is the proved
    // number, not the pattern TF's ATR. Printing the seed too (`rung`) is what
    // makes the two readable against each other on the chart — the earlier twin
    // label did exactly that, and it is how a reader can tell a recalibrated
    // ladder from one still standing on its seed (step == rung, stepHow says
    // so). On XAUUSD H1 2026-09-19 this reads "Step:163.3 pips [T3 reaction
    // x0.90 | rung 175.6] | T3=489.9 T5=816.5" — the ladder the market voted.
    // P-TH3-INFO-04 (2026-09-20) — THE CAPTION IS A READOUT, NOT A LINE.
    // The user's ask: the AB=CD caption must read like the leg meter's box, because
    // it is the same tool — so it is THREE ROWS inside the same dark plate, in the
    // same order and the same ink (the family owner draws it, P-TH3-INFO-01):
    //
    //   AB=CD | H1 | CD 18 bars          <- what this pattern IS
    //   AB 504p | BC 765p | CD 1200p     <- what its legs MEASURE
    //   Step 255.0p | K 3.0 | M0(0.4)    <- the LIVE number, on the accent row
    //   (+ P-TH3-DISC discovery rows: prices, harmonic, base, rung, lock,
    //   ladder prices — nine rows until the formula locks)
    //
    // The rows are joined with "\n": the family owner wraps WITHIN a row (MT4's
    // 63-character cliff is per object) but never across two of them, so the shape
    // survives a long pattern name. Every number here is one the ladder above has
    // already computed, or division-only off it — the caption adds no reader.
    string cdTfName = TH3TfName(ownerTF);
    double stepPips = baseUnit / pipSize;
    // P-TH3-DISC (2026-10-05) — DISCOVERY ROWS, TEMPORARY. While the master
    // step formula is being found the caption carries every number the
    // synthesis consumes: prices, ratios, base, rung, calc stages, ladder
    // prices, mid steps, proof state. Ten short rows (each under the 63-char cliff, so
    // no row ever wraps); the plate measures off the rows as-is. Words are
    // spelled out (no cryptic codes) so an outside reader with no project
    // access can still parse the box. When the formula locks this shrinks
    // back and this tag dies with it. Division-only off numbers computed
    // above — no new reader, no new writer.
    string rowIdentity = StringFormat("AB=CD %s CD %d bars %s",
                                      cdTfName, cdBars, (dirDown ? "down" : "up"));
    string rowLegs     = StringFormat("legs AB %.0fp | BC %.0fp | CD %.0fp",
                                      pips_AB, pips_BC, CD_Distance / pipSize);
    string rowPrices    = StringFormat("A %s B %s C %s D %s",
                                      DoubleToString(pA, Digits),
                                      DoubleToString(pB, Digits),
                                      DoubleToString(pC, Digits),
                                      DoubleToString(pD, Digits));
    double bcabRatio = (AB_Distance > 0) ? BC_Distance / AB_Distance : 0.0;
    string rowHarmonic = StringFormat("BC/AB %.2f | CD/BC %.2f | K %.1f | fibdev %.2f",
                                      bcabRatio,
                                      uniRatio,
                                      uniK,
                                      (uniRatio > 0 ? CalculateFibonacciDeviation(uniRatio) : 0.0));
    // P-TH3-STEP-21: the caption names the wave's own witnesses — vector
    // energy, harmonic order and the multi-wave dissipation factor — never
    // a rung multiplier (the step no longer snaps to a TF ladder).
    string gearTxt = StringFormat("E %.0f sf %.2f",
                                  waveEnergy / pipSize, waveScale);
    string rowBase;
    if(baseSize > 0)
        rowBase = StringFormat("Base %.1fp | Pattern %.1fp | Wave %s -> %.1fp",
                               baseSize / pipSize,
                               wavePat / pipSize,
                               gearTxt, stepPips);
    else
        rowBase = StringFormat("Base auto | Pattern %.1fp | Wave %s -> %.1fp",
                               wavePat / pipSize,
                               gearTxt, stepPips);
    string rowCalc  = StringFormat("rung %.1fp | closed %.1fp",
                                   seedRung / pipSize,
                                   (closedOK ? closedStep / pipSize : 0.0));
    string rowLock  = StringFormat("lock %s | %s",
                                   (stepLocked ? "LOCKED" : "UNLOCKED"),
                                   (hitOK ? "proved" : "seed"));
    // P-TH3-STEP-37 (2026-11-16) — ONE LADDER, ONE ORIGIN.
    // MEASURED (EURUSD D1 2025.12.19): the DRAWN Step3 sat at 1.14142 while the
    // caption's T3 printed 1.14342 — a 20-pip disagreement, so the panel and the
    // chart were describing two different ladders and the reversal looked wrong
    // in one of them. The four targets are re-derived here from the SAME pD and
    // baseUnit the rungs are drawn with, immediately before the caption reads
    // them, so nothing downstream can move one array member alone.
    if(baseUnit > 0.0 && pD > 0.0)
    {
        for(int ti = 0; ti < 4; ti++)
            targetLevels[ti] = (isBullish ? pD + (double)(2 * ti + 1) * baseUnit
                                          : pD - (double)(2 * ti + 1) * baseUnit);
    }
    string rowLadder = StringFormat("Targets T1 %s T3 %s T5 %s T7 %s",
                                    DoubleToString(targetLevels[0], Digits),
                                    DoubleToString(targetLevels[1], Digits),
                                    DoubleToString(targetLevels[2], Digits),
                                    DoubleToString(targetLevels[3], Digits));
    string rowMid = StringFormat("Mid T2 %s T4 %s T6 %s",
                                 DoubleToString(midLevels[0], Digits),
                                 DoubleToString(midLevels[1], Digits),
                                 DoubleToString(midLevels[2], Digits));
    string rowLive;
    if(atrBasis) {
        // P-TH3-STEP-24: name the law that produced the number — the caption is
        // the only place the trader can tell the fitted ATR step from the
        // octave fallback without opening the log.
        // P-TH3-STEP-39: one law in the selector, one law in the caption.
        // The base is reported as a ratio for the eye, never as the source
        // of the number (a 1.25 x base label made a 3L/8 step look like a
        // base law and hid which rule actually failed on the chart).
        // P-TH3-STEP-42 (2026-11-16) — NO REGIME LABEL. The trader's rule:
        // "فرق نکنه — وقتی ریاضی باشه فقط ضریب و توان عوض میشه." One power law
        // covers every sample; L and P change, the exponents never do. TREND/
        // CORRECTION are outcomes of the SAME formula, not branches in it.
        // P-TH3-STEP-45: the caption reads the SAME three inputs the selector
        // read, so a typed Base with no parent cannot claim the nested law.
        rowLive = (basePips > 0.0 && priorPips > 0.0
                   ? StringFormat("Step %.1fp | (1/3)sqrt(B*sqrt(L*P)) B%.0f L%.0f P%.0f",
                                  stepPips, basePips, MathAbs(pD - pC) / pip0, priorPips)
                   : (priorPips > 0.0
                      ? StringFormat("Step %.1fp | 0.5sqrt(L*P) L%.0f P%.0f",
                                     stepPips, MathAbs(pD - pC) / pip0, priorPips)
                         : (impulseLen > 0.0
                            ? StringFormat("Step %.1fp | L/8 (no parent) L%.1f",
                                           stepPips, MathAbs(pD - pC) / pip0)
                            : StringFormat("Step %.1fp | learned", stepPips))));
        if(t3React > 0.0 && baseUnit > 0.0)
            rowLive += StringFormat(" | T3 react %.1fp (%.2fx)",
                                    t3React / pip0, t3React / baseUnit);
        if(mlBaseLeg > 0) {
            mlRatio = baseUnit / mlBaseLeg;
            rowLive += StringFormat(" | baseleg %.2f", mlRatio);
        }
    } else {
        rowLive = StringFormat("Step %.1f%% | freq", frequency);
    }
    if(StringLen(mileState) > 0) rowLive += " | gate " + mileState;
    rowLive += (hitOK ? " | proved" : " | seed");
    // P-TH3-STEP-19: the skeleton's own axes ride along as supporting
    // signals (abSpeed / coverDepth) instead of stepPips sitting unmeasured.
    TH3Pattern skelPat;
    if(TH3PatternStoreGet(mainObjName, skelPat) && skelPat.skeleton.valid)
        rowLive += StringFormat(" | skel m%d c%d s%.2f",
                                (int)skelPat.skeleton.momentum,
                                (int)skelPat.skeleton.coverDepth,
                                skelPat.skeleton.abSpeed);

    // P-TH3-LEG-READOUT (2026-11-14, user: «مود leg مثل leg mesure باشه ...
    // مخصوصا ATR لایو گذشته»): a LEG wears the LEG METER's own readout, read
    // at the leg's own bar (P-LM-25) — not the AB=CD rows, whose AB and BC
    // are the deliberate A=B=C collapse (always 0 on a leg):
    //   LEG <tf> | <bars> bars | up/down
    //   H1: x% | H4: y% | D1: z%          the leg as a share of that TF's ATR
    //   H1: a | H4: b | D1: c             ... and that ATR itself, in pips
    //   TF <owner> | ATR <pips> | Leg <pct>%
    // One owner: LegMeasureReadout (TH3Tool_C) is the SAME function the P
    // ruler's box uses, so the two readouts cannot print two different
    // readings of one leg. Its ATRs are the as-of composite at the anchor
    // (the LATER end), i.e. the historical read the user calls «لایو گذشته».
    string infoText;
    if(legPts)
    {
        string legTxt[];
        color  legAccent  = clrNONE;
        int    legOwnerTF = 0;
        bool   legTrusted = false;
        // P-TH3-LEG-01f (2026-11-15): THE LAST OBJECT CONTRACT, the ruler's own.
        // With the chart's LAST OBJECT switch armed, the read moves to the
        // ANCHOR's bar — the newest committed drawing's time — and the caption
        // says WHICH time it read; with the switch off it stays the leg's tip.
        // This is the pair the step formula is discovered from: the leg, the
        // base, and the ruler AS IT WAS at that bar, in one info bar.
        datetime calcAt = CalcAnchorAt();
        LegMeasureReadout(tA, pA, tD, pD, legTxt, legAccent, legOwnerTF, legTrusted, calcAt);
        datetime readAt = (calcAt > 0 ? calcAt : LegReadAnchor(tA, tD));
        string rowLegId = StringFormat("LEG %s | %d bars | %s | %s %s",
                                       TH3TfName(Period()), cdBars,
                                       (dirDown ? "down" : "up"),
                                       (calcAt > 0 ? "LAST" : "read"),
                                       TimeToString(readAt, TIME_DATE | TIME_MINUTES));
        int rungTF = (legOwnerTF > 0) ? legOwnerTF : Period();
        double rungAt = TH3PatternStepRungTFAt(rungTF, readAt);
        string rowLegSize = StringFormat("leg %.0fp | Base %s | rung@%s %s",
                                         CD_Distance / pipSize,
                                         (baseSize > 0.0
                                          ? DoubleToString(baseSize / pipSize, 1) + "p"
                                          : "auto"),
                                         TH3TfName(rungTF),
                                         (rungAt > 0.0
                                          ? DoubleToString(rungAt / pipSize, 1) + "p"
                                          : "--"));
        infoText = rowLegId;
        for(int li = 0; li < ArraySize(legTxt); li++) infoText += "\n" + legTxt[li];
        infoText += "\n" + rowLegSize + "\n" + rowLadder + "\n" + rowLive;
    }
    else
    {
        infoText = rowIdentity + "\n" + rowLegs + "\n" + rowPrices + "\n" +
                   rowHarmonic + "\n" + rowBase + "\n" + rowCalc + "\n" +
                   rowLock + "\n" + rowLadder + "\n" + rowMid + "\n" + rowLive;
    }

    // P-TH3-INFO-14: ONE visible caption, ONE Y — the slot pitch is retired (its
    // note lives in the geometry block above with the arithmetic). Only the active
    // family carries a plate (INFO-10), so `patIdx` buys nothing and costs the
    // user a 64 px empty slot above the caption plus a jump whenever the active
    // pattern changes. The caption sits at the base of the safe area.
    bool isActive = (g_activeABCDPattern == mainObjName);
    int rowY    = inpABCDInfoYDistance;
    int infoLines = TH3InfoFamilyDraw(mainObjName, infoText, isActive, rowY);
    // P-TH3-INFO-13: a redraw that TOUCHED the active family re-arms its
    // visit — a re-step, a point drag or a settings press restarts the few
    // seconds the caption lives, exactly like re-showing the leg plate.
    if(isActive) TH3InfoVisitArm();

    // P-TH3-P6f (2026-09-22): the ladder follows the caption — drawn for every
    // pattern, worn by the active one only.
    TH3LadderSetVisible(mainObjName, isActive);

    // P-TH3-PB-OFF (2026-09-21) — the pivot-base LEVEL LINES are retired with
    // the drag that placed them (the base is a hand-typed HEIGHT now, with no
    // chart anchor to hang lines on). This block only sweeps the legacy
    // objects, so a chart drawn by the old build cleans itself on the next
    // redraw instead of wearing four dotted lines to a deleted gesture.
    {
        for(int _pb = 0; _pb < TH3_PIVOT_BASE_LEVELS; _pb++) {
            ObjectDelete(0, mainObjName + "_PBLine_"  + IntegerToString(_pb));
            ObjectDelete(0, mainObjName + "_PBLabel_" + IntegerToString(_pb));
        }
    }

    #ifdef ENABLE_DEBUG_LOGS
    Print("==================== DrawABCDPattern completed | Pattern: ", mainObjName);
    Print("   Caption lines: ", infoLines, " x <= ", TH3_INFO_TEXT_MAX, " chars");
    Print("   Objects: Points(3:A,B,C) + Labels(3) + Lines(2) + Targets(4) + Zones(8) + Info(", infoLines, ")");
    Print("   Note: Point D not shown - target levels indicate D zone");
    #endif

    // P-TH3-DEL6: this draw's own drops needed no clock — the delete cascade
    // tells a handed-over ANCHOR (wipe the family) from our own overlay drop
    // (leave it to the next pass) by the name, never by how fresh it is.
    ThrottledChartRedraw();
}

//+------------------------------------------------------------------+
//| P-TH3-P6 (2026-09-19) — THE SIX-CONDITION PIVOTS, ON THE CHART.  |
//|                                                                  |
//| The detector (TH3Pivots.mqh, from the course PDF pp. 6-7) finds  |
//| the pivots; this is their ink. Two layers, one per fractal TF:   |
//|                                                                  |
//|   * the CHART TF's pivots wear a triangle — Wingdings 218 hangs  |
//|     above an H pivot, 217 sits below an L pivot — ~one candle    |
//|     clear of the wick, so the side reads at a glance (P-TH3-P6b);|
//|   * the STRUCTURE TF's (one chain step up, p. 3) wear the same   |
//|     triangles in the structure's own ink, a fatter width — the   |
//|     bigger structure the small one lives in, big-to-small and    |
//|     small-to-big in one picture;                                 |
//|   * a chart pivot that a structure pivot claims (p. 50, the      |
//|     shared rule: the higher TF owns it) wears the structure ink  |
//|     too, so the eye can see which pivots are the structure's.    |
//|                                                                  |
//| PERF: the scan is cached per new bar of its own TF (inside the   |
//| detector); this painter redraws on a new chart bar or every 5 s  |
//| at most, bulk-clears its own namespace first (teardown/show-hide |
//| are bulk operations), and never writes a property it would not   |
//| change. Inks go through TH3InkForChart (P-UI-97).                |
//+------------------------------------------------------------------+
#define TH3_P6_PREFIX      "TH3_P6_"
void TH3PivotMarkersClear()
{
    for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
    {
        string nm = ObjectName(0, i, -1, -1);
        if(StringFind(nm, TH3_P6_PREFIX) == 0) ObjectDelete(0, nm);
    }
}

#endif // TH3_RENDERER_B_MQH
