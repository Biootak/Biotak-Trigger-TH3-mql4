// TH3Pivots_B.mqh - TH3Pivots.mqh split 2026-09-29: exact lines 1423-2044, byte-identical, zero renames.
#ifndef TH3_PIVOTS_B_MQH
#define TH3_PIVOTS_B_MQH

//+------------------------------------------------------------------+
//| THE LIVE RUNG - one owner for the chart own step (P-TH3-STEP-08). |
//| P-TH3-STEP-05 REPLACED per user («از th باید استفاده بشه نه از    |
//| atr»): the rung is the professor's fractal-ladder TH              |
//| (THAbilityPrice, P-BK-92) — (anchor-bar close x rung %) / 100 —   |
//| off the last COMPLETED bar, never the forming one. 0 = absent.    |
//|                                                                  |
//| HONESTY NOTE (kept, AGENTS.md): this is a DIFFERENT ruler than    |
//| ATR (H1: 72.9 pips TH vs 185.3 ATR), so step 3 = 3 x TH draws     |
//| ~60% tighter than the surveyed step3/ATR ~ 1.0 (step3_survey.py). |
//| The market-vote path (TH3HitPivotMeasure, k = 3 fixed) and the    |
//| 2.40-rung floor stay armed, so a real reaction still WIDENS the   |
//| grid past this seed; without a vote the ladder rides TH.          |
//|                                                                  |
//| Harness-safe: Biotak_TH3_Test.mq4 does NOT include THCalculations |
//| (P-BUILD-02), so where TH_CALCULATIONS_MQH is absent this falls   |
//| back to the old ATR read instead of breaking the compile.         |
//+------------------------------------------------------------------+
double TH3PatternStepRungTF(const int tfMin)
{
#ifdef TH_CALCULATIONS_MQH
    datetime a = iTime(NULL, tfMin, 1);
    double th = 0.0;
    if(a > 0) th = THAbilityPrice(tfMin, a);
    else th = THAbilityPrice(tfMin, 0);
    if(th > 0.0) return th;
    return 0.0;
#else
    double a = iATR(NULL, tfMin, 14, 1);
    if(a == EMPTY_VALUE || a <= 0) return 0.0;
    return a;
#endif
}

double TH3PatternStepRung()
{
    return TH3PatternStepRungTF(Period());
}

// P-TH3-LEG-01f (2026-11-15): THE SAME RUNG, READ AT A NAMED BAR. The live owner
// above always reads bar 1; the LAST OBJECT contract needs the rung of the bar
// the readout is anchored to (the leg's own time), because «کشف فرمول گام» means
// comparing the step with the ruler AS IT WAS at that leg — not with today's.
// 0 = no history at that bar: not a reading (same honesty as the live one).
double TH3PatternStepRungTFAt(const int tfMin, const datetime atTime)
{
#ifdef TH_CALCULATIONS_MQH
    double th = THAbilityPrice(tfMin, atTime);
    if(th > 0.0) return th;
    return 0.0;
#else
    int sh = iBarShift(NULL, tfMin, atTime, false);
    if(sh < 0) return 0.0;
    double a = iATR(NULL, tfMin, 14, sh);
    if(a == EMPTY_VALUE || a <= 0) return 0.0;
    return a;
#endif
}

//+------------------------------------------------------------------+
//| P-TH3-THB (2026-09-19) — THE FRACTAL TH BRACKETS (user task #3). |
//| The law: time x4 -> volatility x2 (TH_n = TH_0 x 2^n — the       |
//| footer table M1..D45 already doubles per rung: 9.0, 18.1, 36.2,  |
//| 72.4 ...). Each tier reads through THREE brackets: lower 1.50 x  |
//| TH, the STANDARD LONG STEP 1.75 x TH, transition 2.00 x TH. The  |
//| brackets are the law's own numbers, not a new fit.               |
//+------------------------------------------------------------------+
#define TH3_THB_LOWER   1.50
#define TH3_THB_LS      1.75
#define TH3_THB_UPPER   2.00

double TH3THBracketTF(const int tfMin, const double bracket)
{
    if(bracket <= 0) return 0.0;
    double th = TH3PatternStepRungTF(tfMin);
    if(th <= 0) return 0.0;
    return th * bracket;
}

//+------------------------------------------------------------------+
//| P-TH3-PERF-08 (2026-09-20) — THE REBASE MEMO.                    |
//|                                                                  |
//| The ladder is REBASED from the same pattern far more often than   |
//| its inputs move. `TH3HitPivotForward` re-measures the ACTIVE      |
//| pattern's proof on EVERY tick (OnCalculate calls it directly),    |
//| and `DrawABCDPattern` re-runs the whole rebase on every drag      |
//| event and on every settings redraw. Both rebases re-walked the    |
//| bars from scratch, and neither walk can answer differently until  |
//| a NEW BAR closes: `TH3RealDAt` reads completed bars only (its     |
//| threshold is the seed or the bar's own ATR at shift 1), and       |
//| `TH3HitPivotMeasure` reads completed bars plus the pivot scan,    |
//| which is itself cached per new bar of its own TF (`TH3PivotsRead`).|
//|                                                                  |
//| So each walk is memoised into ONE slot: THE SAME INPUTS ON THE    |
//| SAME BAR RETURN THE VERY STRUCT THE WALK WOULD HAVE REBUILT. A    |
//| FAILURE is memoised too — "no reaction reached the floor yet" and |
//| "price never left C" are ANSWERS, and they are the answers a      |
//| young pattern is asked for on every one of those ticks. To make   |
//| that hold by construction, arming is the ONE exit of each walk    |
//| past its key guard: a key that was checked is a key that was      |
//| written, so the version of the walk that ran is the only one the  |
//| memo can hand back.                                               |
//|                                                                  |
//| THE CLOCK IS `iBars(NULL, 0)`, the chart's own bar count, and the |
// key also carries `Period()`. The structure TF the pivot scan rides |
// (one chain step up) can only close a bar on a chart bar's edge, so |
// every change that scan can see also moves this clock — one clock,  |
// and a TF switch can never be answered from the old TF's memo.      |
//| Every OTHER input is in the key as well, so a drag (a new C), a    |
//| new rung or a new seed is a MISS and recomputes: nothing is ever   |
//| answered from a key that does not match it. This is the same      |
//| bar-count clock the repo's other bar caches ride (TH3PivotsRead,   |
//| TH3AvgCandleSize, GetCachedDailyATR), with the same stated limit:  |
//| it trusts that a past bar's OHLC is not rewritten without the      |
//| count moving.                                                      |
//|                                                                  |
//| ONE SLOT, TWO CALLERS, and the seam is stated rather than hidden:  |
//| the draw path measures at the REAL D with the ladder's own step,   |
//| the forward pass at the drawn C with the rung — different keys, so |
//| the first call after a switch recomputes and re-arms. That is one  |
//| walk per switch, not one per tick, which is the whole point: the   |
//| per-tick caller repeats ITS OWN key and hits, forever, until the   |
//| bar it was measured on is gone.                                    |
//|                                                                    |
//| Hits and misses are counted so the claim stays checkable:          |
//| `Biotak_TH3_Test.mq4` §12 pins that a repeated rebase is a HIT and |
//| that a changed price is a MISS (a perf claim with no number on it  |
//| is a claim).                                                       |
//+------------------------------------------------------------------+
static int s_th3RebaseHits = 0;
static int s_th3RebaseMiss = 0;

int TH3RebaseMemoHits()
{
    return s_th3RebaseHits;
}

int TH3RebaseMemoMisses()
{
    return s_th3RebaseMiss;
}

//+------------------------------------------------------------------+
//| P-TH3-REMARK (2026-09-19) — THE REAL D. The drawn C is where the |
//| user dropped the point; the MARKET may run the final leg farther |
//| before it reacts (EURUSD H4: C at 1.1510, the leg ran to 1.1320).|
//| The real D is the furthest extreme in the leg's direction after  |
//| C, ending at the first pullback of one seed step (or 0.8 ATR     |
//| when no seed) — the same 'reacted, leg is over' reading the six- |
//| condition cover uses. A leg still running returns its running    |
//| extreme (D is alive, the ladder rides it). Returns false when    |
//| price never left C — the drawn C IS the collision point. Pure.   |
//+------------------------------------------------------------------+
struct TH3RealD { bool valid; datetime time; double price; int bars; };

// The real-D slot of the rebase memo (P-TH3-PERF-08). File scope so the
// harness can read the counters; the key never leaves this file.
static datetime s_rdT    = 0;
static double   s_rdP    = 0.0;
static double   s_rdSeed = 0.0;
static int      s_rdBars = -1;
static int      s_rdTF   = -1;
static int      s_rdMax  = -1;
static bool     s_rdDown = false;
static bool     s_rdHave = false;
static TH3RealD s_rdOut;

// Arm the slot with this walk's own answer (valid or not) and hand that answer
// back, so every exit past the key guard is arm-and-return in one call.
bool TH3RealDMemoArm(const datetime tC, const double pC, const bool legDown,
                     const double seedStep, const int maxBars,
                     const TH3RealD &result)
{
    s_rdT = tC; s_rdP = pC; s_rdDown = legDown; s_rdSeed = seedStep;
    s_rdMax = maxBars; s_rdBars = iBars(NULL, 0); s_rdTF = Period();
    s_rdOut = result; s_rdHave = true;
    return result.valid;
}

bool TH3RealDAt(const datetime tC, const double pC, const bool legDown,
                const double seedStep, TH3RealD &out, const int maxBars = 500)
{
    out.valid = false; out.time = 0; out.price = 0; out.bars = 0;

    // P-TH3-PERF-08: the real-D slot. `tC > 0 && pC > 0` is part of the HIT
    // test, not an afterthought: it is what keeps the zero-initialised key
    // below from ever matching a stale slot on an unusable input.
    if(s_rdHave && tC > 0 && pC > 0 && tC == s_rdT && pC == s_rdP &&
       legDown == s_rdDown && seedStep == s_rdSeed && maxBars == s_rdMax &&
       iBars(NULL, 0) == s_rdBars && Period() == s_rdTF)
    {
        s_th3RebaseHits++;
        out = s_rdOut;
        return out.valid;
    }
    s_th3RebaseMiss++;

    if(tC <= 0 || pC <= 0) return false;   // no key to hold: nothing to arm
    int cBar = iBarShift(NULL, 0, tC);
    if(cBar < 0) return TH3RealDMemoArm(tC, pC, legDown, seedStep, maxBars, out);
    double a0 = iATR(NULL, 0, 14, 1);
    double thr = (seedStep > 0 ? seedStep
                 : (a0 > 0 && a0 != EMPTY_VALUE ? 0.8 * a0 : 0));
    if(thr <= 0) return TH3RealDMemoArm(tC, pC, legDown, seedStep, maxBars, out);
    double ext = pC;
    int extBar = cBar;
    int last = cBar - maxBars; if(last < 1) last = 1;
    for(int i = cBar - 1; i >= last; i--)
    {
        double h = iHigh(NULL, 0, i), l = iLow(NULL, 0, i);
        if(h <= 0 || l <= 0) continue;
        if(legDown)
        {
            if(l < ext) { ext = l; extBar = i; }
            if(h - ext >= thr) break;   // the leg's reaction: leg over
        }
        else
        {
            if(h > ext) { ext = h; extBar = i; }
            if(ext - l >= thr) break;
        }
    }
    // never left C: drawn C is D — an ANSWER (armed like any other), not only
    // a refusal: a fresh pattern asks it again on every tick until a new bar.
    if(extBar == cBar) return TH3RealDMemoArm(tC, pC, legDown, seedStep, maxBars, out);
    out.valid = true;
    out.time = iTime(NULL, 0, extBar);
    out.price = ext;
    out.bars = cBar - extBar;
    return TH3RealDMemoArm(tC, pC, legDown, seedStep, maxBars, out);
}

//+------------------------------------------------------------------+
//| P-TH3-BASE-02 (2026-10-24) — TWO DEAD /3 READERS DELETED.        |
//|                                                                  |
//| `TH3NodeStepAt` (the node's own thickness as a step) and         |
//| `TH3MacroSpanStep` (|D - wick| / 3) were both left behind by      |
//| P-TH3-STEP-16 when it retired the fragmented synthesis: a grep of |
//| the whole tree found the definitions and the harness pins, and no |
//| caller in the product. They were the last place a step could be   |
//| built by dividing, so they go with the division they carried.     |
//| Their pins went with them (`macrospan:` in Biotak_TH3_Test.mq4).  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| P-TH3-PB-MAN (2026-09-21) — THE HAND-TYPED BASE, AS A PRICE.    |
//| The base is no longer DRAWN (P-TH3-PB's stage 5 is retired): the  |
//| user types its height in the TH3 TOOL card, in pips, and this is  |
//| the ONE owner that turns that number into a price. 0 (or a dead   |
//| pip size) answers 0 — absence, never a guess — and the caller     |
//| keeps its own seed (the pattern TF's own TH rung). Pure domain:   |
//| numbers in, one number out, no objects touched.                   |
//|                                                                   |
//| P-TH3-BASE-01 (2026-10-24) — THE CONVERSION IS THE WHOLE STORY.   |
//| `pips x pip size`, nothing else: the number the trader enters is  |
//| the base metric the formula consumes (CalculateUnifiedMasterStep, |
//| step 1). The 8-state retrace reading in TH3RetraceBestStep below  |
//| is still measured, and is never applied to this value.            |
//+------------------------------------------------------------------+
double TH3ManualBaseStep(const double basePips, const double pipSize)
{
    if(basePips <= 0 || pipSize <= 0) return 0.0;
    return basePips * pipSize;
}

//+------------------------------------------------------------------+
//| P-TH3-PB-UI (2026-09-21) — EDGES TO PIPS, PURE.                  |
//| Two marked (or dragged) prices and the pip size in, BASE PIPS     |
//| out. <= 0 = not a base (absence, never a guess). Pinned in        |
//| Biotak_TH3_Test.mq4 (`pb-ui:`). Pure domain, no objects touched.  |
//+------------------------------------------------------------------+
double TH3BasePipsFromPrices(const double p1, const double p2, const double pipSize)
{
    if(p1 <= 0 || p2 <= 0 || pipSize <= 0) return 0.0;
    return MathAbs(p2 - p1) / pipSize;
}

//+------------------------------------------------------------------+
//| P-TH3-PB-RET8 (2026-09-22) — ONE RETRACE, EIGHT STATES.          |
//| The hand-typed base is a CORRECTION, not a leg: it can be 1/3 of  |
//| a step, 2/3, a full step, step+1/3, step+2/3, or a run bigger     |
//| than the step (2x, 3x, 5x). q = R / S, so each state implies one  |
//| candidate step S = R / q. The winner is the candidate nearest     |
//| BOTH the ABCD step (refStep = |CD|/K, pattern momentum, 60%) AND  |
//| the owner TF's rung (thRung: fractal volatility, 40%). The rung arrives |
//| from the caller (seedRung = TH(ownerTF)), so this stays numbers-  |
//| in/number-out: Lite-safe (P-BUILD-01), harness-safe (P-BUILD-02). |
//| Pinned `ret8:` in Biotak_TH3_Test.mq4.                            |
//+------------------------------------------------------------------+
#define TH3_RETRACE_N 8

double TH3RetraceQ(const int idx)
{
    switch(idx)
    {
        case 0:  return (1.0 / 3.0);   // R = 1/3 step  -> S = 3R
        case 1:  return (2.0 / 3.0);   // R = 2/3 step  -> S = 1.5R
        case 2:  return 1.0;           // R = 1 step    -> S = R
        case 3:  return (4.0 / 3.0);   // R = step+1/3 -> S = 0.75R
        case 4:  return (5.0 / 3.0);   // R = step+2/3 -> S = 0.60R (= macro K 1.666)
        case 5:  return 2.0;           // R = 2 steps   -> S = R/2
        case 6:  return 3.0;           // R = 3 steps   -> S = R/3
        case 7:  return 5.0;           // R = 5 steps   -> S = R/5
    }
    return 0.0;
}

string TH3RetraceQName(const int idx)
{
    switch(idx)
    {
        case 0:  return "1/3";
        case 1:  return "2/3";
        case 2:  return "1";
        case 3:  return "4/3";
        case 4:  return "5/3";
        case 5:  return "2";
        case 6:  return "3";
        case 7:  return "5";
    }
    return "?";
}

double TH3RetraceCandidate(const double retracePrice, const int idx)
{
    double q = TH3RetraceQ(idx);
    if(retracePrice <= 0 || q <= 0) return 0.0;
    return retracePrice / q;
}

bool TH3RetraceBestStep(const double retracePrice, const double refStep,
                        const double thRung, double &bestStep,
                        double &bestQ, int &bestIdx)
{
    bestStep = 0; bestQ = 0; bestIdx = -1;
    if(retracePrice <= 0) return false;
    bool hasRef = (refStep > 0);
    bool hasTH  = (thRung > 0);
    if(!hasRef && !hasTH)   // no anchor at all: the retrace IS the step
    {
        bestStep = retracePrice; bestQ = 1.0; bestIdx = 2;
        return true;
    }
    double bestScore = 1e9, bestCentral = 1e9;
    for(int i = 0; i < TH3_RETRACE_N; i++)
    {
        double q = TH3RetraceQ(i);
        double s = TH3RetraceCandidate(retracePrice, i);
        if(s <= 0) continue;
        double score = 0;
        if(hasRef && hasTH)
        {
            double eP = MathAbs(s - refStep) / refStep;
            double eT = MathAbs(s - thRung) / thRung;
            score = 0.6 * eP + 0.4 * eT;
        }
        else if(hasRef)
            score = MathAbs(s - refStep) / refStep;
        else
            score = MathAbs(s - thRung) / thRung;
        double central = MathAbs(q - 1.0);   // tie-break: nearer q=1 wins
        if(score < bestScore - 1e-12 ||
           (MathAbs(score - bestScore) <= 1e-12 && central < bestCentral))
        { bestScore = score; bestCentral = central; bestStep = s; bestQ = q; bestIdx = i; }
    }
    return (bestStep > 0);
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-17 (2026-11-14) — THE QUANTUM GEAR SNAPPER.           |
//|                                                                  |
//| MEASURED across the 12-chart set, the old                         |
//| `sqrt(base x pattern)` had two defects:                           |
//|   * with no hand-typed base it multiplied the pattern by the      |
//|     rung (the SMALLER number on a walk-up), so a true 192.0p      |
//|     H4 impulse on XAUUSD M5 was dragged to 159.9p and T3 missed   |
//|     the 3975.55 low by $10.30 (3985.86);                          |
//|   * it made the step CONTINUOUS, so every chart with a different  |
//|     symbol/TF needed its own K patch (4.5 -> 1.666 -> 1.0 at the  |
//|     1.80 boundary).                                               |
//|                                                                  |
//| THE LAW, measured on the same set: the movement step is a         |
//| QUANTUM gear of the OWNING TF's TH (TH3PatternStepRungTF):        |
//|                                                                  |
//|   G = {0.50, 0.75, 1.00, 1.50 (SS), 1.75 (LS), 2.00} x TH*        |
//|                                                                  |
//| The 1.50/1.75/2.00 rungs are the course's own SS/LS/transition    |
//| (THCalculations.mqh:22-25: with P = 0.5S, 2S-P = 1.5S and         |
//| 3S-2P = 2.0S). The 0.50/0.75 rungs are the two lower-chain gears  |
//| (a half and a three-quarter step) — the set a slower wave rides.  |
//|                                                                  |
//| THE ANCHOR is a READING, never the step:                          |
//|   base > 0 : sqrt(BaseInput x |CD|/K)   (two independent rulers)  |
//|   base = 0 : |CD|/K                     (NO rung dilution)        |
//| Then the anchor SNAPS to the nearest gear. The pattern and the    |
//| base say WHICH gear; they never average the gear away.            |
//|                                                                  |
//| A hand-typed base that forces a scale beyond 2.25 x TH* climbs    |
//| the x2 fractal chain (the chain itself is the law: time x4 ->     |
//| volatility x2, TH3_THB_* above), so a macro base keeps its size   |
//| and lands on the next TF's gear instead of being crushed to 2.0.  |
//| gearMultOut is always the ABSOLUTE multiple of the OWNER rung     |
//| (bestGear / TH*), so a caption can never claim "1.00x" for a      |
//| step that is really 2.00x of the rung it names.                   |
//|                                                                  |
//| Ties go to the LOWER gear (the conservative step): at 1.125 x TH* |
//| 1.00 and 1.25 are equidistant and 1.00 wins.                      |
//|                                                                  |
//| Pure domain: numbers in, one number out (plus the gear readout).  |
//| Pinned `qg:` in tests/Biotak_TH3_Test.mq4.                        |
//+------------------------------------------------------------------+
#define TH3_QG_LOW         0.50
#define TH3_QG_LOW_SYM     0.75
#define TH3_QG_TH          1.00
#define TH3_QG_MID         1.25   // P-TH3-STEP-19: harmonic midpoint (1.00+1.50)/2
#define TH3_QG_SS          1.50
#define TH3_QG_LS          1.75
#define TH3_QG_HIGH        2.00
#define TH3_QG_COUNT       7
#define TH3_QG_MACRO_CEIL  2.25
#define TH3_QG_MACRO_CLIMB 4

double TH3UnifiedK(const double ratio)
{
   if(ratio <= 0.85)      return 2.5;
   if(ratio <= 1.20)      return 3.0;
   if(ratio <= 1.80)      return 3.5;
   return 1.0;   // major extension: the leg itself is the unit
}

// The seven gears, one owner. Index 0..6 is low -> high; a caller that
// walks the ladder sees them in order, which is also the tie rule.
double TH3QuantumGearMult(const int idx)
{
   switch(idx)
   {
      case 0: return TH3_QG_LOW;
      case 1: return TH3_QG_LOW_SYM;
      case 2: return TH3_QG_TH;
      case 3: return TH3_QG_MID;
      case 4: return TH3_QG_SS;
      case 5: return TH3_QG_LS;
      case 6: return TH3_QG_HIGH;
   }
   return 0.0;
}

// The base component, exactly as the trader entered it. It is one half of
// the anchor when a base exists; with base = 0 the pattern is the anchor,
// so the rung is NOT multiplied in (the P-TH3-STEP-17 defect).
double TH3StepBaseComponent(const double baseInput, const double thRung)
{
   if(baseInput > 0.0) return baseInput;   // 1:1 — the hand's own number
   return (thRung > 0.0) ? thRung : 0.0;   // nothing entered: the fractal rung
}

// The leg quantised by its own retrace class — the anchor when no base exists.
double TH3StepPatternComponent(const double legCD, const double ratio)
{
   if(legCD <= 0.0) return 0.0;
   double k = TH3UnifiedK(ratio);
   return (k > 0.0) ? (legCD / k) : legCD;
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-19 (2026-11-14) — CONTINUOUS NESTED-BASE NORMALIZATION.|
//| A hand-drawn Base box can span 1x, 2x or 3x the real step (the    |
//| XAUUSD M15 box measured 618.7p against a 336.3p pattern = ~1.84x, |
//| which sqrt() inflated by ~sqrt(2) — the "correction" 0.72 factor  |
//| only cancelled that inflation). The divisor below is a SMOOTH     |
//| ramp, not a threshold: plateaus at r<=1.25 (1), [1.75,2.25] (2),   |
//| >=2.75 (3), with ramps CENTRED on the half-integers — [1.25,1.75] |
//| ramps 1->2 around r=1.50 and [2.25,2.75] ramps 2->3 around 2.50.  |
//| A ratio like 1.77 physically belongs to the 2x plateau, not the   |
//| 1->2 ramp tail (the off-centre bounds snapped XAUUSD M15 to       |
//| 1.50x instead of the 1.25x mid-gear). Continuous at every join — |
//| no cliff edge, no regime guess (TREND/CORR removed).              |
//| refScale = max(step_pattern, thRung): the pattern's own quantised |
//| size is the ruler a nested base is counted against.               |
//+------------------------------------------------------------------+
double TH3NormalizeNestedBase(const double baseInput, const double refScale)
{
   if(baseInput <= 0.0 || refScale <= 0.0) return baseInput;
   double r = baseInput / refScale;

   double divisor = 1.0;
   if(r <= 1.25)
      divisor = 1.0;
   else if(r < 1.75)
      divisor = 1.0 + 2.0 * (r - 1.25);   // smooth ramp 1.0 -> 2.0 centred at 1.50
   else if(r <= 2.25)
      divisor = 2.0;
   else if(r < 2.75)
      divisor = 2.0 + 2.0 * (r - 2.25);   // smooth ramp 2.0 -> 3.0 centred at 2.50
   else
      divisor = 3.0;

   return baseInput / divisor;
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-20 (2026-11-14) — WAVE-ENERGY OCTAVE OWNER.            |
//| The bar-count law (cdBars <= 7 -> stay) cannot see a 1200-pip     |
//| impulse that happened in 6 M15 bars: it claims M15 (rung ~27p)    |
//| for a wave whose physical scale is D1. The vector kinetic energy  |
//| E = sqrt(AB^2 + CD^2) measures that scale directly: the octave    |
//| index k* = round(log2(E / (3 * TH_M1))) walks the fractal ladder  |
//| {M1,M4,M16,H1,H4,D1,D1,W1,MN} — a fast spike can no longer hide   |
//| inside the chart TF's small rung.                                |
//|                                                                  |
//| TH_M1 reads through TH3PatternStepRungTF(1) — the SAME guarded    |
//| owner as every other rung (TH ability in product, ATR fallback   |
//| in the harness), so no new dependency enters this module.        |
//| 0 = absence (no energy or no M1 ruler) — the caller keeps the    |
//| bar-count owner; absence is never a guess.                       |
//+------------------------------------------------------------------+
double TH3WaveEnergy(const double legAB, const double legCD)
{
   if(legAB > 0.0 && legCD > 0.0)
      return MathSqrt((legAB * legAB) + (legCD * legCD));
   return (legCD > 0.0) ? legCD : legAB;
}

// The octave index itself, pure: energy and the M1 ruler in the same
// price units, so the ratio is unitless. -1 = cannot resolve.
int TH3WaveOctaveIndex(const double energy, const double m1th)
{
   if(energy <= 0.0 || m1th <= 0.0) return -1;
   double octVal = MathLog(energy / (3.0 * m1th)) / MathLog(2.0);
   int k = (int)MathRound(octVal);
   if(k < 0) k = 0;
   if(k > 8) k = 8;
   return k;
}

// Octave -> owning timeframe (minutes), the fractal ladder's own rungs.
int TH3WaveOwnerTF(const double legAB, const double legCD)
{
   double energy = TH3WaveEnergy(legAB, legCD);
   if(energy <= 0.0) return 0;
   double m1th = TH3PatternStepRungTF(1);
   if(m1th <= 0.0) return 0;
   int k = TH3WaveOctaveIndex(energy, m1th);
   if(k < 0) return 0;
   int octaveTFs[9] = {1, 5, 15, 60, 240, 1440, 1440, 10080, 43200};
   return octaveTFs[k];
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-21 (2026-11-14) — INVARIANT WAVE-ENERGY KINETIC STEP.  |
//| One closed form, no TF rung, no gear table, no regime, no        |
//| symbol branch:                                                   |
//|   E    = sqrt(legAB^2 + legCD^2)          (TH3WaveEnergy)        |
//|   K(r) = 1 + 2.5 / (1 + exp(-2*(r-1)))    continuous harmonic    |
//|   kin  = E / (3 * sqrt(1 + (legBC/legCD)^2))                     |
//|   SF   = max(1, sqrt(N_bars / 7))         multi-wave dissipation |
//|   step = kin / SF — then a hand-typed base enters by the same    |
//|          continuous nested-base normalisation + geometric anchor |
//|          the gear engine used (TH3NormalizeNestedBase).          |
//| Pure domain: legs in, one number out.                            |
//+------------------------------------------------------------------+
double TH3WaveHarmonicK(const double ratio)
{
   return 1.0 + 2.5 / (1.0 + MathExp(-2.0 * (ratio - 1.0)));
}

// The kinetic step BEFORE the bar-count dissipation: the wave's own
// energy over its own phase-space denominator.
double TH3WaveKineticStep(const double legAB, const double legBC, const double legCD)
{
   double energy = TH3WaveEnergy(legAB, legCD);
   if(energy <= 0.0) return 0.0;
   double bc_cd = (legCD > 0.0) ? legBC / legCD : 0.0;
   return energy / (3.0 * MathSqrt(1.0 + bc_cd * bc_cd));
}

// The full invariant step: kinetic energy, multi-wave dissipation,
// then the manual base (normalised, geometric anchor). energyOut and
// scaleOut carry the witnesses the caption/log export.
//+------------------------------------------------------------------+
//| P-TH3-STEP-ATR (2026-11-15) — THE STEP IS ONE FITTED MULTIPLE OF |
//| THE RULER.                                                        |
//|                                                                   |
//| P-TH3-STEP-13 (2026-11-15) — THE TARGET NOW CARRIES THE TRADER'S   |
//| OWN RULE: BY THE THIRD RUNG THERE HAS BEEN AT LEAST ONE STEP BACK. |
//| A step fitted to the amplitude alone can break it, so the target is|
//| the LARGEST step both conditions allow:                            |
//|   S* = min(R/3, Ret)   (R = move to the reversal, Ret = the bounce)|
//| FITTED on 4,184 legs (5 symbols, M5/M15/H1/H4):                    |
//|   ln(S*) = 0.476 + 0.997*ln(ATR14)   sigma = 1.07   c = 1.61       |
//| The ATR exponent is 1 (0.98-1.04 per timeframe), so the law is     |
//| homogeneous of degree 1: doubling the ruler doubles the step.      |
//| The collided base, the leg's length, the bar count and the ER all  |
//| fitted to ~0 inside a symbol (0.02-0.13), and the same constant    |
//| holds across all 5 symbols (R/ATR median 5.96-6.80), which is why  |
//| there is no per-symbol table here.                                |
//|                                                                   |
//| 1.61 is the least-squares value for that target; the MEDIAN is 1.89|,
//| so 1.61 keeps the ladder inside the rule more often than it breaks  |
//| it. One number, one place — a re-fit changes this line, nothing else|
//| (judge: python -m th3step.judge data/leg_v4.csv).                  |
//+------------------------------------------------------------------+
#define TH3_STEP_ATR_MULT 1.61

double TH3StepFromAtr(const int tfIn, const datetime at)
{
   int tf = (tfIn > 0 ? tfIn : Period());
   int sh = (at > 0 ? iBarShift(NULL, tf, at, false) : 1);
   if(sh < 0) return 0.0;
   double a = iATR(NULL, tf, 14, sh + 1);          // the last CLOSED bar before the point
   if(a == EMPTY_VALUE || a <= 0.0) a = iATR(NULL, tf, 14, sh);
   if(a == EMPTY_VALUE || a <= 0.0) return 0.0;
   return TH3_STEP_ATR_MULT * a;
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-27 (2026-11-15) — THE DISCOVERED LAW, EXECUTED.        |
//|                                                                   |
//| No constant, no table, no gear. The step is chosen by THIS symbol |
//| and THIS timeframe's own distribution of turn distances, read from |
//| pivots that had already CONFIRMED before now (zero lookahead).    |
//|                                                                   |
//| The law (derived, not fitted):                                   |
//|     E(S) = S * P(R >= 3S)      ->     S* = argmax                |
//| S->0 fills always and pays nothing; a huge step never fills. The  |
//| maximum is where P(x) = x*f(x) with x = 3S — so the answer is the |
//| market's own hazard at that distance, measured per chart, not a   |
//| number someone typed.                                            |
//|                                                                   |
//| A model fitted on 4,184 legs gave sigma(ln R/ruler) ~ 1.07 for    |
//| EVERY ruler; that is why a fixed constant always breaks on the    |
//| next leg and a measured distribution does not.                   |
//+------------------------------------------------------------------+
double TH3LearnedStep(const int lookbackBars, const double maxStepAtr)
{
   static datetime c_bar  = 0;
   static double   c_step = 0.0;
   datetime bar = iTime(NULL, 0, 0);
   if(c_bar == bar && c_step > 0.0) return c_step;

   double atr = iATR(NULL, 0, 14, 1);
   if(atr == EMPTY_VALUE || atr <= 0.0) return 0.0;

   int lb = (lookbackBars > 100 ? lookbackBars : 600);
   TH3PivotSix piv[];
   ArrayResize(piv, 4096);
   int n = TH3SixPivotsScanTF(Period(), piv, 4096, lb, 0);
   if(n < 8) return 0.0;

   //--- the empirical turn distances, in ATR units. Order-independent: the
   //--- "next" pivot is the one with the smallest time still AFTER this one.
   double rs[], rets[];
   ArrayResize(rs, n);
   ArrayResize(rets, n);
   int m = 0;
   for(int i = 0; i < n; i++)
   {
      if(!piv[i].valid) continue;
      int bestJ = -1;
      datetime bestT = 0;
      for(int j = 0; j < n; j++)
      {
         if(j == i || !piv[j].valid) continue;
         if(piv[j].isHigh == piv[i].isHigh) continue;     // opposite type only
         if(piv[j].time <= piv[i].time) continue;         // strictly later
         if(bestJ < 0 || piv[j].time < bestT) { bestJ = j; bestT = piv[j].time; }
      }
      if(bestJ < 0) continue;
      double r = MathAbs(piv[i].price - piv[bestJ].price);
      if(r <= 0.0) continue;

      //--- P-TH3-STEP-29 (2026-11-15) — THE TRADER'S FIRST RULE, IN THE LAW.
      //--- "At the third rung the market must give back at least ONE FULL STEP."
      //--- So a candidate S is only a hit when BOTH hold on the same swing:
      //---     R  >= 3S        (the third rung is reached)
      //---     Ret >= S        (the reversal then pays a whole step back)
      //--- MEASURED on the trader's H4 chart 2026.09.09: step 89.3p gave a
      //--- 40-pip reaction = 0.45 x step — it FAILS this rule, and it is the
      //--- rule, not "does T3 sit on a shelf", that decides. Without Ret the
      //--- objective always drifts to the biggest step that still fills.
      int bestK = -1;
      datetime bestKT = 0;
      for(int k2 = 0; k2 < n; k2++)
      {
         if(!piv[k2].valid) continue;
         if(piv[k2].isHigh != piv[i].isHigh) continue;      // same type as i
         if(piv[k2].time <= piv[bestJ].time) continue;      // after the reversal
         if(bestK < 0 || piv[k2].time < bestKT) { bestK = k2; bestKT = piv[k2].time; }
      }
      double ret = (bestK >= 0 ? MathAbs(piv[bestJ].price - piv[bestK].price) : 0.0);
      rs[m]   = r / atr;
      rets[m] = ret / atr;
      m++;
   }
   if(m < 8) return 0.0;

   double bestS = 0.0, bestE = -1.0;
   for(double s = 0.10; s <= 8.0001; s += 0.05)
   {
      int hit = 0;
      for(int k = 0; k < m; k++)
         if(rs[k] >= 3.0 * s && rets[k] >= s) hit++;   // both rules, same swing
      double p = (double)hit / (double)m;
      double e = s * p;
      if(e > bestE) { bestE = e; bestS = s; }
   }
   double step = bestS * atr;
   if(maxStepAtr > 0.0 && step > maxStepAtr * atr) step = maxStepAtr * atr;
   c_bar = bar; c_step = step;
   return step;
}

//+------------------------------------------------------------------+
//| P-TH3-STEP-22 (2026-11-15) — THE STEP IS DECIDED AT B.            |
//|                                                                   |
//| STEP-14 read the first swing AFTER B and re-anchored the ladder to |
//| it. That is future information: the grid could only be redrawn     |
//| once the first leg had already printed, which is useless for       |
//| taking T3. It is deleted, not disabled, so nothing can call it.   |
//|                                                                   |
//| P-TH3-STEP-24 (2026-11-15): the leg/3 cap that used to follow this law   |
//| is GONE. It was a hand constant and the data rejects it: on 4,184 legs it|
//| binds on 50.4% of rows and costs 4.1pp ("T3 on the turn", raw 15.0% ->   |
//| capped 10.9%), because the median answer is Step = 0.49 x leg.           |
//+------------------------------------------------------------------+


double TH3WaveMasterStep(const double legAB, const double legBC, const double legCD,
                         const int bars, const double baseInput,
                         double &energyOut, double &scaleOut)
{
   energyOut = 0.0; scaleOut = 1.0;
   double kin = TH3WaveKineticStep(legAB, legBC, legCD);
   if(kin <= 0.0) return 0.0;
   energyOut = TH3WaveEnergy(legAB, legCD);

   double n = (bars > 0) ? (double)bars : 0.0;
   double sf = MathSqrt(n / 7.0);
   if(sf < 1.0) sf = 1.0;          // max(1, sqrt(N/7)) — never amplifies
   scaleOut = sf;
   double step_pattern = kin / sf;

   double step_base = 0.0;
   if(baseInput > 0.0)
      step_base = TH3NormalizeNestedBase(baseInput, step_pattern);

   if(step_base > 0.0 && step_pattern > 0.0)
      return MathSqrt(step_base * step_pattern);
   if(step_base > 0.0) return step_base;
   return step_pattern;
}

//+------------------------------------------------------------------+
//| Snap ONE anchor onto the owning TF's gear ladder.                 |
//| allowClimb is true only for a hand-typed base (P-TH3-STEP-17):    |
//| the pattern alone must stay on the owner's own six gears, because |
//| the bar-count gate already chose that TF.                         |
//| gearMultOut is 0 when no ruler exists — absence, never a guess.   |
//|                                                                  |
//| P-TH3-STEP-18: the climb is NO LONGER a blind `activeTH *= 2.0`. |
//| M15->H1->H4->D1 is not a x2 chain (H4->D1 on gold is ~2.45x), so |
//| a huge manual base used to print "Gear 16.00x" off a rung that   |
//| was never that TF's. With ownerTFMin > 0 the climb walks the     |
//| REAL chain — TH3FractalStepTF + TH3PatternStepRungTF — max 3     |
//| steps, and an intraday owner caps at D1. ownerTFMin <= 0 keeps   |
//| the legacy doubling for harness pins that carry no chart TF.     |
//| gearMultOut stays the ABSOLUTE x of the ORIGINAL rung (every     |
//| old reader keeps its meaning); localMultOut is the x of the      |
//| EFFECTIVE (possibly walked) TF's TH — the caption's "D1 1.50x".  |
//+------------------------------------------------------------------+
#define TH3_QG_WALK_MAX 3
double TH3QuantumGearSnapTF(const double anchor, const double thRung,
                            const int ownerTFMin, const bool allowClimb,
                            double &gearMultOut, int &walkTFOut,
                            double &localMultOut)
{
   gearMultOut = 0.0; walkTFOut = ownerTFMin; localMultOut = 0.0;
   if(anchor <= 0.0) return 0.0;
   if(thRung <= 0.0) return anchor;   // no ruler: never invent a gear

   double activeTH = thRung;
   int walkTF = ownerTFMin;
   if(allowClimb)
   {
      int maxClimb = (ownerTFMin > 0 ? TH3_QG_WALK_MAX : TH3_QG_MACRO_CLIMB);
      int climb = 0;
      while(anchor > TH3_QG_MACRO_CEIL * activeTH && climb < maxClimb)
      {
         if(walkTF > 0)
         {
            int nextTF = TH3FractalStepTF(walkTF, 1);
            if(nextTF <= 0 || nextTF == walkTF) break;
            if(ownerTFMin < PERIOD_D1 && nextTF > PERIOD_D1) break;   // intraday caps at D1
            double nextRung = TH3PatternStepRungTF(nextTF);
            if(nextRung <= 0.0) nextRung = activeTH * 2.0;   // no ruler: legacy step
            walkTF = nextTF;
            activeTH = nextRung;
         }
         else
         {
            activeTH *= 2.0;
         }
         climb++;
      }
   }

   double bestGear = activeTH;
   double bestDiff = 1e18;
   for(int i = 0; i < TH3_QG_COUNT; i++)
   {
      double g = TH3QuantumGearMult(i);
      if(g <= 0.0) continue;
      double gear = g * activeTH;
      double diff = MathAbs(anchor - gear);
      if(diff < bestDiff - 1e-12)   // tie -> the lower gear already tested
      {
         bestDiff = diff;
         bestGear = gear;
      }
   }
   gearMultOut  = bestGear / thRung;    // absolute x of the OWNER rung (compat)
   localMultOut = bestGear / activeTH;  // x of the EFFECTIVE TF's TH
   walkTFOut    = walkTF;
   return bestGear;
}

double TH3QuantumGearSnap(const double anchor, const double thRung,
                          const bool allowClimb, double &gearMultOut)
{
   int ignoredTF = 0;
   double ignoredLocal = 0.0;
   return TH3QuantumGearSnapTF(anchor, thRung, 0, allowClimb,
                               gearMultOut, ignoredTF, ignoredLocal);
}

//+------------------------------------------------------------------+
//| Step 3 (P-TH3-STEP-17/19): the anchor reads, the gear decides.   |
//| The overloads below keep every old caller compiling; the product |
//| callers pass ownerTFMin and read the walk + local gear back.     |
//| P-TH3-STEP-19: NO regime argument — the step is regime-invariant.|
//| A nested manual base is normalised continuously BEFORE the       |
//| anchor, and the ladder carries the 1.25x harmonic midpoint.      |
//+------------------------------------------------------------------+
double CalculateUnifiedMasterStep(const double legCD, const double ratio,
                                  const double baseInput, const double thRung,
                                  const int ownerTFMin,
                                  double &gearMultOut, int &walkTFOut,
                                  double &localMultOut)
{
   gearMultOut = 0.0; walkTFOut = ownerTFMin; localMultOut = 0.0;
   double step_pattern = TH3StepPatternComponent(legCD, ratio);

   // Continuous nested-base normalisation (P-TH3-STEP-19): a base that
   // spans ~2x or ~3x the pattern's own step is divided back BEFORE the
   // geometric anchor, so a fat hand-drawn box cannot inflate the step.
   double step_base = 0.0;
   if(baseInput > 0.0)
      step_base = TH3NormalizeNestedBase(baseInput,
                                         MathMax(step_pattern, thRung));

   // The defect P-TH3-STEP-17 removes: with baseInput == 0 the old
   // formula read step_base = thRung and multiplied the pattern by it.
   // With no hand-typed base the pattern IS the anchor.
   double anchorStep = 0.0;
   if(step_base > 0.0 && step_pattern > 0.0)
      anchorStep = MathSqrt(step_base * step_pattern);
   else if(step_base > 0.0)
      anchorStep = step_base;
   else
      anchorStep = step_pattern;

   if(anchorStep <= 0.0)
      return (thRung > 0.0) ? thRung : 0.0;

   return TH3QuantumGearSnapTF(anchorStep, thRung, ownerTFMin,
                               (baseInput > 0.0), gearMultOut,
                               walkTFOut, localMultOut);
}

double CalculateUnifiedMasterStep(const double legCD, const double ratio,
                                  const double baseInput, const double thRung,
                                  double &gearMultOut)
{
   int ignoredTF = 0;
   double ignoredLocal = 0.0;
   return CalculateUnifiedMasterStep(legCD, ratio, baseInput, thRung, 0,
                                     gearMultOut,
                                     ignoredTF, ignoredLocal);
}

double CalculateUnifiedMasterStep(const double legCD, const double ratio,
                                  const double baseInput, const double thRung)
{
   double ignoredGear = 0.0;
   return CalculateUnifiedMasterStep(legCD, ratio, baseInput, thRung, ignoredGear);
}

//+------------------------------------------------------------------+
//| P-TH3-PB (2026-09-21) — THE LOCKED STEP, AS ONE PURE ARITHMETIC. |
//| This is the decision the ladder wears, lifted out of the draw     |
//| path so it can be pinned without a chart. The user's report —     |
//| «پیوت مبنا رو ... مشخص کردم ... step ها مثل قبل بودن که اپدیت     |
//| نشدن» — is a base that reached the store and stopped there: the   |
//| four PB lines moved and the ladder did not, because nothing read  |
//| the number.                                                        |
//|                                                                    |
//| P-TH3-PB-MAN (2026-09-21): NOTHING IS DRAWN ANY MORE. Path 1 is   |
//| the hand-typed base (`TH3ManualBaseStep` above, from               |
//| `inpTH3BaseRangePips`); the caller passes nodeStep = 0 — the      |
//| detector's own candidate no longer answers here. The function      |
//| itself is unchanged (numbers in, one number out), so the pins      |
//| below still hold whatever the source of pbStep is.                 |
//|                                                                    |
//| Inputs (all optional-by-zero, absence never a guess):              |
//|   closedStep  Path 2, |C-D| / K          (0 = the legs answer none)|
//|   pbStep      P-TH3-PB-MAN: the hand-typed base, in price.        |
//|               It is Path 1 stated by hand, so it wins over the     |
//|               detector's candidate and it survives the ±25% gate:  |
//|               a hand-typed node is an instruction, not a reading.  |
//|   nodeStep    RETIRED (P-TH3-PB-MAN): the caller always passes 0.  |
//|               Kept in the signature so the pins below still compile|
//|               and the history stays readable.                      |
//|   ownerTF/chartTF feed the walk-up shift (N>7): Step* = 2 x LS of  |
//|               the LOWER TF. A hand-typed base is exempt — that law  |
//|               compensates a closed step whose TF is bigger than the |
//|               chart, and the base already IS that geometry.         |
//|   pipSize     only formats the verdict string.                     |
//|                                                                    |
//| Returns false when NO path answers at all (the caller keeps its    |
//| own seed — the rung or the percentage fallback). Pure domain:      |
//| numbers in, one number out, no objects touched.                    |
//+------------------------------------------------------------------+
bool TH3LockedStep(double &step, string &how, bool &locked,
                   const double closedStep, const double pbStep,
                   const double nodeStep, const int ownerTF,
                   const int chartTF, const double pipSize)
{
    if(closedStep <= 0 && pbStep <= 0) return false;

    locked  = false;
    how     = "";
    step    = 0;

    // Path 1: the user's base first, then the detector.
    double p1 = (pbStep > 0 ? pbStep : nodeStep);

    if(closedStep > 0) {
        step = closedStep;
        if(p1 > 0) {
            double dev = MathAbs(p1 - closedStep) / closedStep;
            if(dev <= TH3_HIT_MAX_STEP_ERR) {
                step   = 0.5 * (p1 + closedStep);
                locked = true;
                how    = StringFormat("LOCKED %s node=%.1f pattern=%.1f",
                                      (pbStep > 0 ? "base" : "auto"),
                                      p1 / pipSize, closedStep / pipSize);
            } else {
                // P-TH3-PB-MAN: outside the band, the hand-typed base still
                // stands — the disagreement is stated in the caption, not
                // silently applied. (Verdict words kept: the pins read them.)
                if(pbStep > 0) step = pbStep;
                how = StringFormat("UNLOCKED %s node=%.1f vs %.1f",
                                   (pbStep > 0 ? "base" : "auto"),
                                   p1 / pipSize, closedStep / pipSize);
            }
        } else {
            how = "UNLOCKED-1P (no node)";
        }
        // the walk-up law — a hand-typed base is exempt (see header).
        if(ownerTF != chartTF && pbStep <= 0) {
            double lsLower = TH3THBracketTF(chartTF, TH3_THB_LS);
            if(lsLower > 0) {
                step   = 2.0 * lsLower;
                locked = false;
                how   += StringFormat(" -> SHIFT 2xLS(%s)=%.1f",
                                      TH3TfName(chartTF), step / pipSize);
            }
        }
    } else {
        // Path 1 alone: the hand-typed base and no closed step answered.
        // One path is not a lock, so the verdict says so (words kept).
        step = pbStep;
        how  = "base drawn (no closed step)";
    }
    return (step > 0);
}

//+------------------------------------------------------------------+
//| P-TH3-LOCK — THE LADDER STATE MACHINE, EXACT (user formula #4).  |
//| The gate is measured FROM THE LINES, not from the reaction tip:  |
//|   L3 touch  -> mandatory pullback >= 1.0 step from the L3 line   |
//|             -> THEN a close back through L3 arms Level5.         |
//|   L5 touch  -> mandatory pullback >= 2.0 step from the L5 line   |
//|             (or the trend reversal itself).                      |
//| Returns the milestone: 0 = L3 untouched or gate unmet, 1 = L3    |
//| gate passed (Level5 armed), 2 = L5's own 2-step retrace done.    |
//| retraceOut reports the retrace of the deepest station reached,   |
//| in steps. Pure domain: bars in, state out — no objects.          |
//|                                                                  |
//| P-TH3-STEP-14 (2026-09-22) — THE UNIFIED FORMULA, MEASURED.      |
//| tools/step3_base_collision.py, 1108 reactions (H1 314 / H4 603 /  |
//| D1 191, six-condition pivots, same detector as the product):     |
//| step = ATR(pattern TF) stands (survey step3/ATR 1.31/1.03/1.15); |
//| the C+-3*ATR line is REACHED 62.7/50.7/55.5% — a coin flip, never |
//| a guarantee, so a blind reverse limit at step 3 is forbidden and |
//| this gate (touch + reject) is the entry, not the line itself.    |
//| Past-base collision as predictor is REJECTED: tip within +-25% of |
//| a base <= 6 legs back hits 7.6/11.1/4.7% against a shuffle's     |
//| 10.2/12.6/9.2% (sign 2/9, 2/10, 1/11) — below chance on all TFs. |
//| Stated limit: bare extremes, not node zones with touches/launch  |
//| (the nested-base matcher tests that richer claim and is untouched).
//+------------------------------------------------------------------+
int TH3LadderMilestone(const datetime tC, const double pC, const bool ladderUp,
                       const double step, double &retraceOut)
{
    retraceOut = 0;
    if(tC <= 0 || pC <= 0 || step <= 0) return 0;
    int cBar = iBarShift(NULL, 0, tC);
    if(cBar < 1) return 0;
    double l3 = ladderUp ? pC + 3.0 * step : pC - 3.0 * step;
    double l5 = ladderUp ? pC + 5.0 * step : pC - 5.0 * step;

    // the FIRST completed bar that touched L3
    int l3Bar = -1;
    for(int i = cBar - 1; i >= 1; i--)
    {
        double h = iHigh(NULL, 0, i), l = iLow(NULL, 0, i);
        if(h <= 0 || l <= 0) continue;
        bool touch = ladderUp ? (h >= l3) : (l <= l3);
        if(touch) { l3Bar = i; break; }
    }
    if(l3Bar < 0) return 0;

    // deepest pullback from the L3 LINE after the touch (spec: Retrace3)
    double best3 = 0;
    int l5Bar = -1;
    for(int i = l3Bar - 1; i >= 1; i--)
    {
        double h = iHigh(NULL, 0, i), l = iLow(NULL, 0, i);
        if(h <= 0 || l <= 0) continue;
        double pull = ladderUp ? (l3 - l) : (h - l3);
        if(pull > best3) best3 = pull;
        bool l5touch = ladderUp ? (h >= l5) : (l <= l5);
        if(l5touch && l5Bar < 0) l5Bar = i;
    }
    double r3 = best3 / step;
    if(l5Bar < 0) { retraceOut = r3; return (r3 >= 1.0 ? 1 : 0); }

    // L5 was reached: its own mandatory retrace, from the L5 LINE
    double best5 = 0;
    for(int i = l5Bar - 1; i >= 1; i--)
    {
        double h = iHigh(NULL, 0, i), l = iLow(NULL, 0, i);
        if(h <= 0 || l <= 0) continue;
        double pull = ladderUp ? (l5 - l) : (h - l5);
        if(pull > best5) best5 = pull;
    }
    double r5 = best5 / step;
    retraceOut = MathMax(r3, r5);
    return (r5 >= 2.0 ? 2 : (r3 >= 1.0 ? 1 : 0));
}

#endif // TH3_PIVOTS_B_MQH
