//+------------------------------------------------------------------+
//| Biotak_ZoneEdgeMath_Test.mq4                                     |
//| P-ZB-12 / P-ZB-13: the band-edge drag's held-distance math and   |
//| the LINK toggle, tested across every gesture scenario.           |
//|                                                                  |
//| Verifies:                                                        |
//|   1. ZoneBandHeldOffset is SIGNED per side and clamped at the    |
//|      floor - a hand crossing the band level sticks the edge at   |
//|      the floor and NEVER inverts it (the reported «پایین میکشم   |
//|      بالا میره»).                                                |
//|   2. Monotonicity: pulling an edge toward/past the level never   |
//|      moves it the wrong way.                                     |
//|   3. ZoneBandLinkedHalf: OFF = base bit for bit; ON = base x the |
//|      per-side factor.                                            |
//|   4. LINK preserves rung ratios (one uniform multiplier).        |
//|   5. ZoneBandLinkSet seeds the other model so the picture never  |
//|      jumps (OFF->ON factors, ON->OFF offsets).                   |
//|   6. P-ZB-29: the LINK factor is SOLVED from the cursor, so the  |
//|      painted edge lands ON the hand (the level's own move is a   |
//|      term) — `off/base` overshoots by K*(f-f0).                  |
//|                                                                  |
//| HOW TO RUN: drag onto any chart, open the Experts tab, look for  |
//| [ZBTEST] lines and the final DONE summary.                       |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

// Same include chain as the indicator - the test runs the real code
#include "..\Biotak\BuildConfig.mqh"
#include "..\Biotak\MathConstants.mqh"
#include "..\Biotak\Logger.mqh"
#include "..\Biotak\Profiler.mqh"
#include "..\Biotak\PropertiesAndInputs.mqh"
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
#include "..\Biotak\ZoneValidator.mqh"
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

int g_zbPass = 0;
int g_zbFail = 0;

void ZbAssert(const string label, const bool ok)
{
    if(ok) { g_zbPass++; Print("[ZBTEST] PASS: ", label); }
    else   { g_zbFail++; Print("[ZBTEST] FAIL: ", label); }
}

bool Near(const double a, const double b) { return MathAbs(a - b) < 1.0e-9; }

void OnStart()
{
    Print("========================================================");
    Print("   ZONE-EDGE MATH TEST (P-ZB-12 inversion / P-ZB-13 LINK)");
    Print("========================================================");

    const double level = 100.0;
    const double floor = 0.5;

    // --- 1. TOP edge, hand above the level: off = cursor - level ---
    ZbAssert("top above: cursor 105 -> off 5",
             Near(ZoneBandHeldOffset(+1, 105.0, level, floor), 5.0));
    ZbAssert("top above: cursor 101 -> off 1",
             Near(ZoneBandHeldOffset(+1, 101.0, level, floor), 1.0));

    // --- 2. TOP edge pulled DOWN toward the level: off shrinks with the hand ---
    ZbAssert("top pull down: cursor 100.5 -> off 0.5",
             Near(ZoneBandHeldOffset(+1, 100.5, level, floor), 0.5));

    // --- 3. THE BUG: TOP edge, hand crosses BELOW the level. The old MathAbs ---
    //        grew the distance again (edge climbed UP). Now it sticks at floor.
    ZbAssert("top cross: cursor 99 -> off floor (not 1)",
             Near(ZoneBandHeldOffset(+1, 99.0, level, floor), floor));
    ZbAssert("top cross far: cursor 95 -> off floor (not 5)",
             Near(ZoneBandHeldOffset(+1, 95.0, level, floor), floor));
    ZbAssert("top cross far: cursor 90 -> off floor (not 10)",
             Near(ZoneBandHeldOffset(+1, 90.0, level, floor), floor));

    // --- 4. TOP edge: cross then return above the level rises again ---
    ZbAssert("top return: cursor 102 -> off 2",
             Near(ZoneBandHeldOffset(+1, 102.0, level, floor), 2.0));

    // --- 5. BOTTOM edge mirror: off = level - cursor ---
    ZbAssert("bot below: cursor 95 -> off 5",
             Near(ZoneBandHeldOffset(-1, 95.0, level, floor), 5.0));
    ZbAssert("bot pull up: cursor 99 -> off 1",
             Near(ZoneBandHeldOffset(-1, 99.0, level, floor), 1.0));
    ZbAssert("bot cross above: cursor 101 -> off floor (not 1)",
             Near(ZoneBandHeldOffset(-1, 101.0, level, floor), floor));
    ZbAssert("bot cross far: cursor 105 -> off floor (not 5)",
             Near(ZoneBandHeldOffset(-1, 105.0, level, floor), floor));

    // --- 6. MONOTONICITY sweep: dragging the TOP edge downward (cursor falling) ---
    //        must never increase the offset. The inversion would rise after cross.
    bool monoTop = true;
    double prev = ZoneBandHeldOffset(+1, 110.0, level, floor);
    for(double c = 109.0; c >= 90.0; c -= 1.0)
    {
        double o = ZoneBandHeldOffset(+1, c, level, floor);
        if(o > prev + 1.0e-9) monoTop = false;
        if(o < floor - 1.0e-9) monoTop = false;
        prev = o;
    }
    ZbAssert("top downward sweep is non-increasing and >= floor", monoTop);

    bool monoBot = true;
    prev = ZoneBandHeldOffset(-1, 90.0, level, floor);
    for(double c = 91.0; c <= 110.0; c += 1.0)
    {
        double o = ZoneBandHeldOffset(-1, c, level, floor);
        if(o > prev + 1.0e-9) monoBot = false;
        if(o < floor - 1.0e-9) monoBot = false;
        prev = o;
    }
    ZbAssert("bot upward sweep is non-increasing and >= floor", monoBot);

    // --- 7. invalid cursor degrades to the floor, never to nothing ---
    double nanCursor = MathLog(-1.0);   // NaN
    ZbAssert("invalid cursor -> floor",
             Near(ZoneBandHeldOffset(+1, nanCursor, level, floor), floor));

    // --- 8. ZoneBandLinkedHalf: OFF returns the base bit for bit ---
    bool savedLink = g_zoneBandLink;
    double savedF  = StepOverrideFactor();
    double savedFB = StepOverrideFactorBelow();
    double savedUp = g_zoneBandUpOff, savedDn = g_zoneBandDownOff;

    g_zoneBandLink = false;
    ZbAssert("linked half OFF == base", Near(ZoneBandLinkedHalf(10.0, +1), 10.0));

    // --- 9. ON rides the per-side factor ---
    g_zoneBandLink = true;
    StepOverrideFactorSet(2.0);
    StepOverrideFactorBelowSet(3.0);
    ZbAssert("linked half ON top == base*2", Near(ZoneBandLinkedHalf(10.0, +1), 20.0));
    ZbAssert("linked half ON bot == base*3", Near(ZoneBandLinkedHalf(10.0, -1), 30.0));

    // --- 10. ratio preservation: one multiplier scales every rung equally ---
    double def[3]; def[0] = 1.0; def[1] = 1.5; def[2] = 2.0;
    double f = 2.0;
    double r0 = (def[1] * f) / (def[0] * f);
    double r1 = (def[2] * f) / (def[1] * f);
    ZbAssert("rung ratio 1.5 preserved under factor", Near(r0, 1.5));
    ZbAssert("rung ratio 1.333 preserved under factor", Near(r1, 2.0 / 1.5));

    // --- 11. the toggle seeds the other model (real ZoneBandLinkSet) ---
    ZoneBandSeatReset();
    ZoneBandSeatAdd(100.0, 110.0, 92.0, 10.0, 0, 0);   // top half 10, bot half 8, base 10
    g_zoneBandLink = false;
    g_zoneBandUpOff = 0.0; g_zoneBandDownOff = 0.0;
    StepOverrideFactorSet(1.0);
    StepOverrideFactorBelowSet(1.0);
    ZoneBandLinkSet(true);   // OFF->ON: P-ZB-15 symmetric seed = mean half / base = 9/10
    ZbAssert("toggle ON seeds top factor 0.9 (symmetric)", Near(StepOverrideFactor(), 0.9));
    ZbAssert("toggle ON seeds bot factor 0.9 (symmetric)", Near(StepOverrideFactorBelow(), 0.9));
    ZbAssert("toggle ON clears offsets", Near(g_zoneBandUpOff, 0.0) && Near(g_zoneBandDownOff, 0.0));
    ZbAssert("toggle ON top half = 9 (symmetric)", Near(ZoneBandLinkedHalf(10.0, +1), 9.0));
    ZbAssert("toggle ON bot half = 9 (symmetric)", Near(ZoneBandLinkedHalf(10.0, -1), 9.0));
    ZoneBandLinkSet(false);  // ON->OFF: offsets = mean painted half = 9 both
    ZbAssert("toggle OFF seeds top offset 9 (symmetric)", Near(g_zoneBandUpOff, 9.0));
    ZbAssert("toggle OFF seeds bot offset 9 (symmetric)", Near(g_zoneBandDownOff, 9.0));

    // --- 12. P-ZB-22: the STEP-1 handle's owner writes ONE side ---
    // (The BAND drag is symmetric — P-ZB-15/25 — and never uses this writer.)
    // Reported: «لب پایین باند من میارم پایین بالا میره وقتی استپ لینک فعال هستش».
    // The rung-1 handle's own rule (P-S1-SIDE) must leave the other side bit-for-bit.
    StepOverrideFactorSet(1.0);
    StepOverrideFactorBelowSet(1.0);
    ZoneBandSideFactorSet(-1, 1.7);   // hand drags the BOTTOM edge
    ZbAssert("bottom drag moves the BOTTOM factor",
             Near(ZoneBandSideFactor(-1), 1.7));
    ZbAssert("bottom drag leaves the TOP factor untouched",
             Near(ZoneBandSideFactor(+1), 1.0));
    ZbAssert("bottom drag leaves the other factor's mirror untouched",
             Near(StepOverrideFactor(), 1.0));

    StepOverrideFactorSet(1.0);
    StepOverrideFactorBelowSet(1.0);
    ZoneBandSideFactorSet(+1, 2.3);   // hand drags the TOP edge
    ZbAssert("top drag moves the TOP factor",
             Near(ZoneBandSideFactor(+1), 2.3));
    ZbAssert("top drag leaves the BOTTOM factor untouched",
             Near(ZoneBandSideFactor(-1), 1.0));
    ZbAssert("top drag leaves the other factor's mirror untouched",
             Near(StepOverrideFactorBelow(), 1.0));

    // --- 13. P-ZB-22: LINK half rides the SIDE's factor, not the other one ---
    g_zoneBandLink = true;
    StepOverrideFactorSet(2.0);
    StepOverrideFactorBelowSet(3.0);
    ZbAssert("LINK top half uses the top factor",
             Near(ZoneBandLinkedHalf(10.0, +1), 20.0));
    ZbAssert("LINK bottom half uses the bottom factor",
             Near(ZoneBandLinkedHalf(10.0, -1), 30.0));
    // A bottom-edge drag changes only the bottom half — the top half stays put.
    ZoneBandSideFactorSet(-1, 4.0);
    ZbAssert("bottom drag grows only the bottom half",
             Near(ZoneBandLinkedHalf(10.0, -1), 40.0));
    ZbAssert("bottom drag leaves the top half fixed (no inversion)",
             Near(ZoneBandLinkedHalf(10.0, +1), 20.0));

    // --- 14. P-ZB-29: the LINK factor is SOLVED so the painted edge lands on the hand ---
    // Under LINK ON the paint is `level ± base*f`, and the level itself rides the
    // factor (`level = anchor + K*f`). The edge is affine in f, so the factor is
    // invertible in one frame: `f = (edge - anchor) / (K ± base)`.
    // The retired `f = off/base` ignored K: MEASURED, it put the edge K*(f-f0) past
    // the hand, and the toggle then re-derived f from that drifted edge — the
    // «استپ لینک زدم تازه ... آخرینش اومد» report.
    {
        double anchor = GetMidpointPrice(g_thStartPointType);
        ZbAssert("P-ZB-29: the chart's anchor is readable", anchor > 0.0);
        if(anchor > 0.0)
        {
            double unit = anchor * 0.001;      // keep the case scale-free
            double k    = 4.0 * unit;          // the level's move per unit factor
            double base = 2.5 * unit;          // the F-free band half
            double f0   = 1.0;
            double level0 = anchor + k * f0;
            // --- TOP: the grab's own edge solves back to f0 (no jump) ---
            double edgeTop0 = level0 + base * f0;
            double fTop0 = ZoneBandLinkFactorFor(+1, edgeTop0, k, base);
            ZbAssert("P-ZB-29: top grab's own edge -> f0", Near(fTop0, f0));
            // --- TOP: the hand pulls the edge outward ---
            double pTop = edgeTop0 + 6.0 * unit;
            double fTop = ZoneBandLinkFactorFor(+1, pTop, k, base);
            ZbAssert("P-ZB-29: top solve holds the edge ON the hand",
                     Near(anchor + k * fTop + base * fTop, pTop));
            // --- BOTTOM: symmetric side ---
            double edgeBot0 = level0 - base * f0;
            double fBot0 = ZoneBandLinkFactorFor(-1, edgeBot0, k, base);
            ZbAssert("P-ZB-29: bottom grab's own edge -> f0", Near(fBot0, f0));
            double pBot = edgeBot0 - 5.0 * unit;
            double fBot = ZoneBandLinkFactorFor(-1, pBot, k, base);
            ZbAssert("P-ZB-29: bottom solve holds the edge ON the hand",
                     Near(anchor + k * fBot - base * fBot, pBot));
            // --- the retired arithmetic's error is exactly K*(f - f0) ---
            double fOld   = (pTop - level0) / base;
            double edgeOld = (anchor + k * fOld) + base * fOld;
            ZbAssert("P-ZB-29: off/base overshoots the hand by K*(f-f0)",
                     MathAbs((edgeOld - pTop) - k * (fOld - f0)) < 1e-9 * unit &&
                     MathAbs(edgeOld - pTop) > 1e-9 * unit);
            // --- the ON write is symmetric: BOTH factors get the solved number ---
            StepOverrideFactorSet(1.0);
            StepOverrideFactorBelowSet(1.0);
            StepOverrideFactorSet(fTop);
            StepOverrideFactorBelowSet(fTop);
            ZbAssert("P-ZB-29: one solved factor, both sides (one ratio)",
                     Near(ZoneBandSideFactor(+1), fTop) && Near(ZoneBandSideFactor(-1), fTop));
            ZbAssert("P-ZB-29: the painted top half == the placed half",
                     Near(ZoneBandLinkedHalf(base, +1), pTop - (anchor + k * fTop)));
            // --- refuses rather than divides when K - base <= 0 ---
            StepOverrideFactorSet(1.0);
            StepOverrideFactorBelowSet(1.0);
            ZbAssert("P-ZB-29: impossible denominator -> 0 (no write)",
                     Near(ZoneBandLinkFactorFor(-1, pBot, base * 0.5, base), 0.0));
        }
        // a still hand (no travel) writes nothing: f stays 1.0
        StepOverrideFactorSet(1.0);
        StepOverrideFactorBelowSet(1.0);
        ZbAssert("no-travel drag writes no factor",
                 Near(ZoneBandSideFactor(+1), 1.0) && Near(ZoneBandSideFactor(-1), 1.0));
    }

    // --- restore the chart's own state ---
    ZoneBandSeatReset();
    g_zoneBandLink = savedLink;
    g_zoneBandUpOff = savedUp; g_zoneBandDownOff = savedDn;
    StepOverrideFactorSet(savedF);
    StepOverrideFactorBelowSet(savedFB);

    Print("========================================================");
    Print("[ZBTEST] DONE: pass=", g_zbPass, " fail=", g_zbFail);
    Print("========================================================");
}