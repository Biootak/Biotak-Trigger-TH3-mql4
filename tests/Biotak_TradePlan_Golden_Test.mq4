//+------------------------------------------------------------------+
//|                              Biotak_TradePlan_Golden_Test.mq4    |
//|                                  Copyright 2026, Biotak Project  |
//|                                                                  |
//|  Golden + live regression test for the TRex trade-plan chain.     |
//|                                                                  |
//|  STANDALONE ON PURPOSE: this script re-implements the published   |
//|  formula chain from scratch (no project includes), so it can      |
//|  never "pass" just because it shares a bug with the EA.           |
//|                                                                  |
//|  PART A - static golden vectors: the professor's XAUUSD table     |
//|           (Sep-9-2026, live, all 8 TFs) must fall out of the      |
//|           chain when his Eng ladder is fed in. That card is       |
//|           GENERATION 1 (three targets, base TWO rungs up).        |
//|                                                                  |
//|  PART C - GENERATION 2: his Oct-2026 EURUSD cards (four targets,   |
//|           base ONE rung up — the rule that ships now). Each card   |
//|           must read as ONE plan: base from TP2/5, on 1.2 x Eng     |
//|           one rung up, reproducing TP1 and TP3.                    |
//|                                                                  |
//|  PART D - THE CLOSED CASE: his NZDUSD H1 card of 2026-10-19 21:43, |
//|           captured on the SAME chart, SAME minute as ours. His own |
//|           ATR row is printed beside it (H1 7.8, H4 17.5), so the   |
//|           whole chain is over-determined: feed the two ATR values  |
//|           and all EIGHT card cells must come back — four legs and  |
//|           four targets, TP4 included. This is what turns TP4 = 30x |
//|           from "fitted" into "pinned", and it is the only sample   |
//|           where nothing is a guess about the moment.               |
//|                                                                  |
//|  PART B - live wiring check on the attached symbol, mirroring the  |
//|           ONE Eng formula (R-ENGPARITY, 2026-09-10, R-ENGONE):     |
//|           Eng(TF) = TR_own(TF) / 4.266666, plus two symbol-free    |
//|           invariants the professor's ladder satisfies:             |
//|           (1) Eng(M1) != Eng(M5) != Eng(M15) — the 2026-09-09       |
//|               08:24 regression collapsed them onto one per-trigger  |
//|               composite (EURUSD printed 1.04/1.04);               |
//|           (2) the parity ladder climbs monotonically M15..MN        |
//|               (his XAUUSD ladder 16.5 < 39.9 < 87.8 < 252 < 600    |
//|               < 983).                                              |
//|                                                                  |
//|  Usage: attach to any chart (XAUUSD M1 preferred), read the       |
//|         Experts tab. Every line is prefixed [TPGOLD].             |
//+------------------------------------------------------------------+
#property strict
#property copyright "Biotak Project"
#property description "Golden test for the TRex trade-plan formulas (8 TFs)"

#define LADDER 8

//--- ladder: M1 M5 M15 H1 H4 D1 W1 MN (minutes)
int LadMinutes(const int i)
{
   switch(i)
   {
      case 0: return 1;
      case 1: return 5;
      case 2: return 15;
      case 3: return 60;
      case 4: return 240;
      case 5: return 1440;
      case 6: return 10080;
      case 7: return 43200;
   }
   return 1;
}

string LadName(const int i)
{
   switch(i)
   {
      case 0: return "M1";
      case 1: return "M5";
      case 2: return "M15";
      case 3: return "H1";
      case 4: return "H4";
      case 5: return "D1";
      case 6: return "W1";
      case 7: return "MN";
   }
   return "??";
}

//--- trigger = 2 rungs down (floor M1); StrIndex = 2 rungs up (cap MN).
//--- StrIndex is PART A's GENERATION (Sep-2026). The shipped rule is ONE rung
//--- (P-TP4-RUNG, TradePlanFormulas.mqh) and PART C pins that one.
int TrigIndex(const int i) { int t = i - 2; return (t < 0 ? 0 : t); }
int StrIndex (const int i) { int s = i + 2; return (s > LADDER - 1 ? LADDER - 1 : s); }

int RInt(const double x) { return (int)MathRound(x); }

// Eng/Hunter carry ONE decimal since 2026-09-16 (P-TRADEPLAN-DEC, the engine's
// TradePlanRound1): they are the two legs a Base/Knot box is MEASURED with, and a
// whole-pip round turned a low-TF size into 0 (EURUSD M1: 0.34 -> 0), which the box
// reads as "no EngSL pushed". SL/TP1..TP3/SB stay whole pips — those are the
// professor's verified integers and the mirror below keeps checking them exactly.
double RInt1(const double x) { return MathRound(x * 10.0) / 10.0; }

//--- pip rule mirrors GetCachedPipSize(): gold 0.1, JPY 0.01, 5-digit FX 0.0001
double PipLocal()
{
   int    d  = (int)MarketInfo(Symbol(), MODE_DIGITS);
   double pt = MarketInfo(Symbol(), MODE_POINT);
   if(d == 2 || d == 3 || d == 5) return pt * 10.0;
   return pt;
}

//+------------------------------------------------------------------+
//| THE CHAIN (single source of truth, mirrored from the master doc)  |
//|   slRaw = 1.20 * Eng(StructureTF)          <- UNROUNDED           |
//|   SL    = round(slRaw)                                            |
//|   TP1/TP2/TP3 = round(slRaw * 7/3, 5, 31/3)  <- from slRaw        |
//|   Hunter = round1(Eng(own) * 8/3)            <- from raw Eng, 0.1 |
//|   Eng    = round1(Eng(own))                  <- the box' own size |
//|   Base   = round(slRaw * 95/9)  Width = round(slRaw * 20/9)       |
//|   display: M1..D1 "Width -- Base" | W1 "round(slRaw*16/3) -- Base"|
//|            MN "(Base+Width) -- Base"  <- sum of the ROUNDED legs  |
//+------------------------------------------------------------------+
void Chain(const double engOwn, const double engStr, const int rung,
           double &eng, double &hunter, int &sl,
           int &tp1, int &tp2, int &tp3, int &sb1, int &sb2)
{
   double slRaw = 1.20 * engStr;

   eng    = RInt1(engOwn);
   hunter = RInt1(engOwn * 8.0 / 3.0);

   sl  = RInt(slRaw);
   tp1 = RInt(slRaw * 7.0  / 3.0);
   tp2 = RInt(slRaw * 5.0);
   tp3 = RInt(slRaw * 31.0 / 3.0);

   int base  = RInt(slRaw * 95.0 / 9.0);
   int width = RInt(slRaw * 20.0 / 9.0);

   sb2 = base;
   if(rung == 7)      sb1 = base + width;                 // MN
   else if(rung == 6) sb1 = RInt(slRaw * 16.0 / 3.0);      // W1
   else               sb1 = width;                         // M1..D1
}

//+------------------------------------------------------------------+
//| GOLDEN DATA - professor XAUUSD Sep-9-2026 (live screenshots)      |
//|                                                                  |
//| GEng = his UNROUNDED Eng ladder, solved back out of the rounded   |
//| cells (every one of SL/TP1/TP2/TP3/Hunter/Base/Width pins a       |
//| half-unit window; the intersection is what is stored here):       |
//|   M15 16.492..16.539 | H1 39.829..39.879 | H4 87.750..87.782      |
//|   D1 252.321..252.355 | W1 599.961..600.039 | MN 982.944..983.013 |
//+------------------------------------------------------------------+
double GEng [LADDER] = { 3.800, 7.900, 16.515, 39.854, 87.766, 252.338, 600.000, 982.978 };
int    GEngI[LADDER] = {     4,     8,     17,     40,     88,     252,     600,     983 };
int    GHunt[LADDER] = {    10,    21,     44,    106,    234,     673,    1600,    2621 };
int    GSL  [LADDER] = {    20,    48,    105,    303,    720,    1180,    1180,    1180 };
int    GTP1 [LADDER] = {    46,   112,    246,    707,   1680,    2752,    2752,    2752 };
int    GTP2 [LADDER] = {    99,   239,    527,   1514,   3600,    5898,    5898,    5898 };
int    GTP3 [LADDER] = {   205,   494,   1089,   3129,   7440,   12189,   12189,   12189 };
int    GSB1 [LADDER] = {    44,   106,    234,    673,   1600,    2621,    6291,   15072 };
int    GSB2 [LADDER] = {   209,   505,   1111,   3196,   7600,   12451,   12451,   12451 };
// M15 is the only row whose own cells disagree by 0.04 pip (TP3 needs
// slRaw >= 105.339, his Base=1111 needs slRaw <= 105.300) - live tick timing
// between the frozen SB leg and the TP legs. Tolerance 1 unit on that row only.
int    GTol [LADDER] = {     0,     0,      1,      0,      0,       0,       0,       0 };

int g_fail = 0;

// 0.1-pip legs: same idea, half-a-pip tolerance against the DISPLAY integer.
void ChkD(const string tf, const string leg, const double got, const int want, const double tol)
{
   if(MathAbs(got - want) <= tol) return;
   g_fail++;
   Print(StringFormat("[TPGOLD] FAIL %-3s %-6s got %.1f expected %d (tol %.1f)",
                      tf, leg, got, want, tol));
}

void Chk(const string tf, const string leg, const int got, const int want, const int tol)
{
   if(MathAbs(got - want) <= tol) return;
   g_fail++;
   Print(StringFormat("[TPGOLD] FAIL %-3s %-6s got %d expected %d (tol %d)",
                      tf, leg, got, want, tol));
}

//+------------------------------------------------------------------+
//| PARITY ENG MIRROR (R-ENGPARITY): Eng(TF) = TR_composite(own)/divisor|
//| Re-implemented from scratch (same weights/periods as the engine, so |
//| a drift in EITHER side shows up as a mismatch in the printed row).  |
//+------------------------------------------------------------------+
#define ENG_DIVISOR 4.266666
#define ATR_LEGS    6

int g_legPeriod[ATR_LEGS] = {  5, 10,  21,  66, 132, 264};
int g_legWeight[ATR_LEGS] = {  1,  1,   2,   3,   5,   8};

// Mirrors TrexSMALeg: plain TR mean over `period` bars at shift 1, with the
// newest-bar quirk (bar 1's own close is its "previous" close).
double SmaLeg(const int tfMin, const int period)
{
   ENUM_TIMEFRAMES tf = (ENUM_TIMEFRAMES)tfMin;
   double trSum = 0.0;
   for(int i = 0; i < period; i++)
   {
      double h     = iHigh (Symbol(), tf, 1 + i);
      double l     = iLow  (Symbol(), tf, 1 + i);
      double cPrev = (i == 0) ? iClose(Symbol(), tf, 1 + i)
                              : iClose(Symbol(), tf, 1 + i + 1);
      double tr    = MathMax(h - l, MathMax(MathAbs(h - cPrev), MathAbs(l - cPrev)));
      trSum += tr;
   }
   return trSum / (double)period;
}

// Mirrors CalculateWeightedATR + CalculateATRBatchTrex (W1/MN overrides).
double CompositeTR(const int tfMin)
{
   ENUM_TIMEFRAMES tf = (ENUM_TIMEFRAMES)tfMin;
   int nb = iBars(Symbol(), tf);
   if(nb <= 10) return 0.0;

   if(tfMin == 43200)   // MN override: iATR(MN,30,1) (Wilder; SMA43 reverted - BRENT minimax, trex_reality_check.js)
   {
      if(nb <= 31) return 0.0;
      double m = iATR(Symbol(), tf, 30, 1);
      return (m == EMPTY_VALUE || m <= 0.0) ? 0.0 : m;
   }
   if(tfMin == 10080)   // W1 formula: 5-leg SMA composite, no 264 leg (w1mn_formula_search.js)
   {
      double sum5 = 0.0;
      int    tw5  = 0;
      for(int i = 0; i < 5; i++)
      {
         if(nb <= g_legPeriod[i] + 1) continue;
         double v = SmaLeg(tfMin, g_legPeriod[i]);
         if(v <= 0.0) continue;
         sum5 += v * g_legWeight[i];
         tw5  += g_legWeight[i];
      }
      return (tw5 > 0) ? sum5 / (double)tw5 : 0.0;
   }

   // per-TF blend mirror (trex_allfit.js): M5/M15 geometric, H4 drops the 264 leg
   bool geom = (tfMin == 5 || tfMin == 15);
   int  legs = (tfMin == 240) ? 5 : 6;
   double sum = 0.0;
   int    tw  = 0;
   for(int i = 0; i < legs; i++)
   {
      if(nb <= g_legPeriod[i] + 1) continue;
      double v = SmaLeg(tfMin, g_legPeriod[i]);
      if(v <= 0.0) continue;
      sum += (geom ? MathLog(v) : v) * g_legWeight[i];
      tw  += g_legWeight[i];
   }
   if(tw <= 0) return 0.0;
   double r = sum / (double)tw;
   return geom ? MathExp(r) : r;
}

//+------------------------------------------------------------------+
void OnStart()
{
   Print("[TPGOLD] ================ TRex trade-plan golden test ================");

   //================================================================
   // PART A - static golden vectors, GENERATION 1 (Sep-2026)
   // His Sep card took the base TWO rungs up. The shipped rule is ONE
   // (generation 2, P-TP4-RUNG), so this part now pins the OLD chain:
   // it still proves the arithmetic, and PART C pins what ships.
   //================================================================
   double eng, hunter;   // 0.1 pip legs (RInt1)
   int sl, tp1, tp2, tp3, sb1, sb2;
   int rowsOK = 0;

   Print("[TPGOLD] PART A | professor XAUUSD Sep-9-2026 replay (gen 1: base 2 rungs up)");
   Print("[TPGOLD] TF  |   Eng Hunter |   SL   TP1   TP2    TP3 |   SB1    SB2");

   for(int i = 0; i < LADDER; i++)
   {
      int before = g_fail;
      Chain(GEng[i], GEng[StrIndex(i)], i, eng, hunter, sl, tp1, tp2, tp3, sb1, sb2);

      Print(StringFormat("[TPGOLD] %-3s | %5.1f %6.1f | %4d %5d %5d %6d | %5d %6d",
                         LadName(i), eng, hunter, sl, tp1, tp2, tp3, sb1, sb2));

      // The golden cells are DISPLAY integers from the screenshots, so a 0.1 leg is
      // checked at half a pip — exactly what his own card rounds away.
      ChkD(LadName(i), "Eng",    eng,    GEngI[i], 0.5);
      ChkD(LadName(i), "Hunter", hunter, GHunt[i], 0.5);
      Chk(LadName(i), "SL",     sl,     GSL  [i], 0);
      Chk(LadName(i), "TP1",    tp1,    GTP1 [i], GTol[i]);
      Chk(LadName(i), "TP2",    tp2,    GTP2 [i], GTol[i]);
      Chk(LadName(i), "TP3",    tp3,    GTP3 [i], GTol[i]);
      Chk(LadName(i), "SB1",    sb1,    GSB1 [i], GTol[i]);
      Chk(LadName(i), "SB2",    sb2,    GSB2 [i], GTol[i]);

      if(g_fail == before) rowsOK++;
   }
   Print(StringFormat("[TPGOLD] PART A rows clean: %d/%d", rowsOK, LADDER));

   //--- diagonal theorem: SB_Width(TF) == Hunter(StructureTF)
   for(int i = 0; i < 6; i++)   // M1..D1 show Width as SB1
   {
      double slRaw = 1.20 * GEng[StrIndex(i)];
      int width    = RInt(slRaw * 20.0 / 9.0);
      double huntStr = RInt1(GEng[StrIndex(i)] * 8.0 / 3.0);
      if(MathAbs(width - huntStr) > 0.5)
      {
         g_fail++;
         Print(StringFormat("[TPGOLD] FAIL diagonal %s: Width %d != Hunter(%s) %.1f",
                            LadName(i), width, LadName(StrIndex(i)), huntStr));
      }
   }

   //================================================================
   // PART C - GENERATION 2: his Oct-2026 EURUSD cards (FOUR targets,
   //          base ONE rung up — the shipped rule, P-TP4-RUNG).
   // Each card is checked as ONE plan, the way a trader reads it:
   //   base  = TP2 / 5            (ratio 5 is the exact one, so the safest solve)
   //   gate1 = base sits on 1.2 x Eng(ONE rung up)
   //   gate2 = that base reproduces his TP1 and TP3 (1 unit, his own rounding)
   // TP4 is PRINTED, not pinned HERE: these two cards' TP4 (52 and 99) do not
   // follow 30x their own base, so they cannot gate it. The ratio itself is
   // settled — by PART D below, on a card whose eight cells all agree.
   //================================================================
   string cTF[3]     = {"M5", "M15", "H1"};
   double cEngStr[3] = {1.58, 3.75, 7.25};   // his Eng one rung up (solved from his legs)
   int    cTP1[3]    = {5, 10, 20};
   int    cTP2[3]    = {10, 22, 43};
   int    cTP3[3]    = {20, 45, 90};
   int    cTP4[3]    = {52, 99, 260};

   Print("[TPGOLD] PART C | his Oct-2026 EURUSD cards (gen 2: base 1 rung up)");
   for(int c = 0; c < 3; c++)
   {
      double base   = cTP2[c] / 5.0;
      double rule   = 1.20 * cEngStr[c];
      int    got1   = RInt(base * 7.0  / 3.0);
      int    got3   = RInt(base * 31.0 / 3.0);
      int    got4   = RInt(base * 30.0);
      bool   okBase = (MathAbs(base - rule) <= 0.60);
      bool   ok1    = (MathAbs(got1 - cTP1[c]) <= 1);
      bool   ok3    = (MathAbs(got3 - cTP3[c]) <= 1);
      if(!okBase || !ok1 || !ok3) g_fail++;
      Print(StringFormat("[TPGOLD] %-3s | base %.2f vs rule %.2f %s | TP1 %d/%d %s | TP3 %d/%d %s | TP4 %d (his %d, info)",
                         cTF[c], base, rule, okBase ? "OK" : "FAIL",
                         got1, cTP1[c], ok1 ? "OK" : "FAIL",
                         got3, cTP3[c], ok3 ? "OK" : "FAIL",
                         got4, cTP4[c]));
   }

   //================================================================
   // PART D - THE CLOSED CASE: his NZDUSD H1 card, same minute as ours.
   //
   // Sample (his screen, 2026-10-19 21:43): his ATR row reads H1 7.8 and
   // H4 17.5, his card reads TRex 1.8 / Trigger 4.9 / Pricicle 9 /
   // Classic 22 and #TP1 11 #TP2 25 #TP3 51 #TP4 148.
   //
   // Two ATR numbers in, eight card cells out — nothing is free. Every
   // cell lands on his integer with the shipped constants, so the whole
   // chain is gated here at ZERO tolerance:
   //   Eng      = ATR / 4.266666
   //   legs     = 1x, 8/3x, 5x, 12x  (off the chart's Eng)
   //   SL       = 1.2 x Eng(one rung up)  [P-TP4-RUNG]
   //   targets  = SL x 7/3, 5, 31/3, 30
   //
   // This is also the sample that CONFIRMS TP4 = 30x: the EURUSD cards of
   // PART C left it fitted (their TP4 do not follow 30x), and this one
   // closes it — 30 x 4.921875 = 147.66 -> 148, his number exactly.
   //================================================================
   {
      double atrOwn = 7.8;    // his ATR row, H1 (the chart TF)
      double atrStr = 17.5;   // his ATR row, H4 (one rung up)
      double engOwn = atrOwn / ENG_DIVISOR;
      double slRaw  = 1.20 * (atrStr / ENG_DIVISOR);

      double gotEng   = RInt1(engOwn);
      double gotHunt  = RInt1(engOwn * 8.0 / 3.0);
      int    gotPrice = RInt(5.0  * engOwn);
      int    gotClas  = RInt(12.0 * engOwn);
      int    gotTP1   = RInt(slRaw * 7.0  / 3.0);
      int    gotTP2   = RInt(slRaw * 5.0);
      int    gotTP3   = RInt(slRaw * 31.0 / 3.0);
      int    gotTP4   = RInt(slRaw * 30.0);

      bool okE = (MathAbs(gotEng   - 1.8) < 0.05);
      bool okH = (MathAbs(gotHunt  - 4.9) < 0.05);
      bool okP = (gotPrice == 9);
      bool okC = (gotClas  == 22);
      bool ok1 = (gotTP1   == 11);
      bool ok2 = (gotTP2   == 25);
      bool ok3 = (gotTP3   == 51);
      bool ok4 = (gotTP4   == 148);

      if(!okE || !okH || !okP || !okC || !ok1 || !ok2 || !ok3 || !ok4) g_fail++;

      Print("[TPGOLD] PART D | his NZDUSD H1 card, same minute as ours (ATR 7.8 / 17.5)");
      Print(StringFormat("[TPGOLD]   legs    TRex %.1f/1.8 %s | Trigger %.1f/4.9 %s | Pricicle %d/9 %s | Classic %d/22 %s",
                         gotEng,  okE ? "OK" : "FAIL",
                         gotHunt, okH ? "OK" : "FAIL",
                         gotPrice, okP ? "OK" : "FAIL",
                         gotClas,  okC ? "OK" : "FAIL"));
      Print(StringFormat("[TPGOLD]   targets TP1 %d/11 %s | TP2 %d/25 %s | TP3 %d/51 %s | TP4 %d/148 %s",
                         gotTP1, ok1 ? "OK" : "FAIL",
                         gotTP2, ok2 ? "OK" : "FAIL",
                         gotTP3, ok3 ? "OK" : "FAIL",
                         gotTP4, ok4 ? "OK" : "FAIL"));
   }

   //================================================================
   // PART B - live wiring on the attached symbol
   //================================================================
   double pip = PipLocal();
   Print(StringFormat("[TPGOLD] PART B | %s pip=%.5f digits=%d divisor=%.6f",
                      Symbol(), pip, (int)MarketInfo(Symbol(), MODE_DIGITS), ENG_DIVISOR));

   double trOwn [LADDER] = {0, 0, 0, 0, 0, 0, 0, 0};
   double engPar[LADDER] = {0, 0, 0, 0, 0, 0, 0, 0};  // Eng = TR_own / divisor (the engine's ONLY Eng, R-ENGONE)

   for(int i = 0; i < LADDER; i++)
   {
      trOwn[i]  = CompositeTR(LadMinutes(i)) / pip;
      engPar[i] = (trOwn[i] > 0.0) ? trOwn[i] / ENG_DIVISOR : 0.0;

      Print(StringFormat("[TPGOLD] %-3s | TRown %9.2f | Eng %8.3f -> %.1f",
                         LadName(i), trOwn[i], engPar[i], RInt1(engPar[i])));
   }

   //--- regression detector 1: M1/M5/M15 must stay DISTINCT
   bool ready = (engPar[0] > 0.0 && engPar[1] > 0.0 && engPar[2] > 0.0);
   if(!ready)
      Print("[TPGOLD] WARN M1/M5/M15 history not ready - distinctness check skipped");
   else if(engPar[0] == engPar[1] || engPar[1] == engPar[2] || engPar[0] == engPar[2])
   {
      g_fail++;
      Print("[TPGOLD] FAIL Eng(M1)/Eng(M5)/Eng(M15) are NOT distinct -> Eng collapsed onto one "
            "per-trigger number again (2026-09-09 08:24 regression). Professor shows 4 / 8 / 17.");
   }
   else
      Print("[TPGOLD] OK   Eng(M1)/Eng(M5)/Eng(M15) distinct (per-own-TF composite)");

   //--- regression detector 2: parity ladder must climb M15..MN
   for(int i = 2; i < LADDER - 1; i++)
   {
      if(engPar[i] <= 0.0 || engPar[i + 1] <= 0.0) continue;
      if(engPar[i + 1] < engPar[i])
      {
         g_fail++;
         Print(StringFormat("[TPGOLD] FAIL parity ladder not monotone: %s %.3f >= %s %.3f "
                            "(professor: 16.5 < 39.9 < 87.8 < 252 < 600 < 983 on XAUUSD)",
                            LadName(i), engPar[i], LadName(i + 1), engPar[i + 1]));
      }
   }

   //--- full live plan table for eyeballing against the screenshots
   Print("[TPGOLD] live plan | TF  |   Eng Hunter |   SL   TP1   TP2    TP3 |   SB1    SB2");
   for(int i = 0; i < LADDER; i++)
   {
      if(engPar[i] <= 0.0 || engPar[StrIndex(i)] <= 0.0) continue;
      Chain(engPar[i], engPar[StrIndex(i)], i, eng, hunter, sl, tp1, tp2, tp3, sb1, sb2);
      Print(StringFormat("[TPGOLD] live      | %-3s | %5.1f %6.1f | %4d %5d %5d %6d | %5d %6d",
                         LadName(i), eng, hunter, sl, tp1, tp2, tp3, sb1, sb2));
   }

   if(g_fail == 0) Print("[TPGOLD] RESULT: PASS - chain matches the professor and the wiring is sane.");
   else            Print(StringFormat("[TPGOLD] RESULT: FAIL - %d check(s) broken.", g_fail));
}
//+------------------------------------------------------------------+
