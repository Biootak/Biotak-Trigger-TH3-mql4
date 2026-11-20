// ZoneBand_Owner.mqh - P-ZB-01 (2026-11-16), reshaped by P-ZB-04 and P-ZB-05.
//
// THE ZONE BAND'S OWN NUMBER, ITS ONE RESOLVER, AND THE SEATS ITS DRAG READS.
//
// The band's half-height is `step * heightPercent * 0.5`, and that expression was
// written THREE times (LevelPipe_A). This file owns it, so the family has ONE place
// to grow: a per-band override becomes a field read here, never a fourth copy of the
// arithmetic (Touch rule 6 - one number, one writer).
//
// Two edges, two PRICE OFFSETS, EVERY BAND (P-ZB-06):
//
//     top    = level + (offUp > 0 ? offUp : clamp(base))     // a hand-set side
//     bottom = level - (offDn > 0 ? offDn : clamp(base))     //   carries no clamp
//     base   = step * heightPercent * 0.5                    (the panel's one number)
//
// P-ZB-06 (2026-11-16) - WHY AN OFFSET AND NOT A RATIO. `base` is ATR-derived, so
// `base * ratio` moves on every rebuild that re-measures the step: the edge the user
// did NOT touch drifted with it. Reported: «لبه مثلا بالا سرجایش و در همون قیمت
// باشه و تغییر نکنه چون اون که جابجا نکردم که». An offset is a PRICE DISTANCE from
// the band's own level, so the drawn edge keeps its price while the ladder re-bases,
// the timeframe switches or the chart re-attaches. `0.0` = unshaped; that side then
// keeps the panel's own arithmetic bit for bit, which is why a chart nobody shaped
// is byte-identical.
//
// WHY EVERY BAND (P-ZB-05, 2026-11-16). Asked for: «لبه پایین بزرگتر میکنم همه زون
// باید لبه پایین بزرگتر بشه». One pair of offsets, read by every band against its
// own level: every band's bottom edge drops by the same price, every top edge rises
// by the same price, and no level moves - the ladder's step stays the ONE writer of
// the spacing. Structure, trigger and the mid line are all bands, so all three follow.
//
// WHY A HAND-SET SIDE IS NOT RE-CLAMPED (P-ZB-05, the fix for «نقطه ببین کجاست ولی
// لبه زون کجاست»). The old default look carried a 40 % neighbour ceiling
// (`ClampZoneHalfHeight`, retired by P-ZB-10 when the trigger-step height became
// the style). A free-hand drag writes a distance with no ceiling, so any drag
// past the old 40 % changed the number and moved no pixel: the dot rode the hand
// across an edge that had stopped. The side the user shaped is the truth - and
// since P-ZB-10 the default look answers the same no-clamp rule.
//
// AN EDGE DRAG WRITES ONE EDGE (P-ZB-07, 2026-11-16).
//
// Asked for: «الان لبه زون پایین رو فقط من کشیدم پس چرا بالای تغییر کرد» and «لبه
// مثلا بالا سرجایش و در همون قیمت باشه و تغییر نکنه چون اون که جابجا نکردم که».
// A band edge has exactly ONE destination: the offset of the side the hand took.
//
// P-ZB-01's `DRAG STEP` mode is RETIRED, and it is retired for a reason that cannot
// be patched: its destination was the STEP, and the step is symmetric by definition
// (`ZoneBandHalfWanted` hangs the band on both sides of its level), so a drag on ONE
// edge moved the OPPOSITE edge of every band. That is precisely the report above -
// the mode could only ever do the thing the user says is wrong. The step keeps its
// own door (the rung-1 handle, and the height % row), and the band never writes it:
// `StepOverrideFactorSet` stays the ONE writer of the spacing.
//
// AND THE SIDE THE HAND DID NOT TAKE IS PINNED AT ITS LAST PAINTED PRICE on the
// first write of a gesture (`EventHandlers_ZoneEdge.mqh`). Without the pin the
// unshaped side is `renderTop/renderBottom`, recomputed from a step that is
// ATR-derived - so the untouched edge would still drift on the next re-measure and
// the user's sentence would still be false one frame later. After the pin both edges
// are price distances from the band's own level, so the step can never move either
// of them again, and moving the zone (the anchor / the ladder) translates BOTH by the
// same amount - the shape the hand drew is preserved. `ZoneBandShapeReset` is the way
// back to the panel's own arithmetic; the panel's RESET ALL spends it (P-UI-RESET-ALL).
//
// WHERE THE RATIOS ARE APPLIED (P-ZB-03, the fix for «لایو دیده نمیشه»): at PAINT
// time in `RenderZones`, never inside `BuildZonesAndLines`. That build is memoised
// under `PipelineGeometryKey`, and the ratios are not - and must not be - in the key
// (a full ladder rebuild per held mouse event is the step drag's measured 172..203
// ms). Applied at build time, every frame of a drag took the memo path, copied the
// old zones and repainted the old heights: the number changed and no pixel did.
//
// THE SEATS. The bands are OBJ_RECTANGLEs born `OBJPROP_SELECTABLE = false`
// (ZoneFactory.mqh:536), so MT4 never fires a click for them. The press hit-tests
// COORDINATES against the rectangles the PAINT wrote - `RenderZones` declares each
// band right where it is created and made visible, so a hidden or culled band has
// no seat and cannot be grabbed (Touch rule 7: one seat, never a second grid).
#ifndef ZONE_BAND_OWNER_MQH
#define ZONE_BAND_OWNER_MQH

// P-ZB-01: the handle the user asked for («یک نقطه آبی بیاد»). Declared HERE, not
// in GlobalVariables: P-BUILD-03/#resource is per COMPILING UNIT, so the raster
// must be declared in a file both entries include - and this is the unit that
// paints it. One state, one disc: solid blue = the band's own edges (P-ZB-07).
#resource "\\Files\\Icons\\zb_handle.bmp"
#define ZB_DOT_NAME      "BiotakZoneBandDot"
#define ZB_DOT_RES       "::Files\\Icons\\zb_handle.bmp"

// A seat is one PAINTED band: the level it hangs from, the two edges as drawn, and
// the BASE the paint measured them from. The drag divides by that base, so the
// gesture reads the same number the paint wrote instead of re-deriving the height
// with its own copy of the arithmetic. 96 covers every band a 1:1 ladder can draw
// inside the cull window; the array is static and never allocates.
#define ZB_SEAT_MAX 96
struct SZoneBandSeat
{
    double level;   // the level price the band is drawn around (never the mid of the edges)
    double top;
    double bottom;
    double base;    // the pre-ratio, pre-clamp half this band was measured from
    // The band's IDENTITY in the ladder - `dir` (0 mid, +1 above, -1 below) and its
    // logical rung. P-ZB-08: `dir == 0` is the DRAG DOOR (only the band nearest the
    // base line answers a press); P-ZB-09: the pair is the key the live drag re-reads
    // its level under. The shape itself is still one offset pair for every band.
    int    dir;
    int    lstep;
};
static SZoneBandSeat s_zbSeat[ZB_SEAT_MAX];
static int           s_zbSeatCount = 0;

// P-ZB-01: "a band-edge gesture is in flight", read by the pipeline's own foreign-
// sweep fence (LevelPipe_B.mqh). It lives HERE, in the file included ABOVE
// `LevelPipe_A/B`, because MQL4 resolves a call top-down (this project's own note,
// EventHandlers_Router_Gesture:16) - a pipeline fence cannot call the gesture's
// accessor, so it reads the flag itself. The gesture owns every WRITE; the fence
// only reads. One gesture, one flag, two readers - never a second state.
bool g_zoneBandDragLive = false;

void ZoneBandSeatReset()
{
    s_zbSeatCount = 0;
}

void ZoneBandSeatAdd(const double level, const double top, const double bottom,
                     const double base, const int dir=0, const int lstep=0)
{
    if(s_zbSeatCount >= ZB_SEAT_MAX) return;
    if(!(top > bottom) || !MathIsValidNumber(top) || !MathIsValidNumber(bottom)) return;
    if(!(level > 0.0) || !MathIsValidNumber(level)) return;
    s_zbSeat[s_zbSeatCount].level  = level;
    s_zbSeat[s_zbSeatCount].top    = top;
    s_zbSeat[s_zbSeatCount].bottom = bottom;
    s_zbSeat[s_zbSeatCount].base   = (MathIsValidNumber(base) && base > 0.0) ? base : 0.0;
    s_zbSeat[s_zbSeatCount].dir    = dir;
    s_zbSeat[s_zbSeatCount].lstep  = lstep;
    s_zbSeatCount++;
}

int ZoneBandSeatCount() { return s_zbSeatCount; }

bool ZoneBandSeatAt(const int i, SZoneBandSeat &out)
{
    if(i < 0 || i >= s_zbSeatCount) return false;
    out = s_zbSeat[i];
    return true;
}

// P-ZB-09 (2026-11-16): the LIVE level of one named band. A gesture measures from
// the level the paint is drawing NOW, not the one the grab froze - a re-base
// mid-drag (the step is ATR-fed) moves every level, and a stale reference is the
// dot that sits off its edge and the drag that «جابجا نمیشه». Identity is the
// ladder's own (dir, lstep), the same pair the seat was declared under.
bool ZoneBandSeatFind(const int dir, const int lstep, SZoneBandSeat &out)
{
    for(int i = 0; i < s_zbSeatCount; i++)
    {
        if(s_zbSeat[i].dir == dir && s_zbSeat[i].lstep == lstep)
        {
            out = s_zbSeat[i];
            return true;
        }
    }
    return false;
}

// THE ONE EXPRESSION. `heightPercent` is the caller's decimal (GetUnifiedZoneConfig
// already clamped it), so this is byte-identical to the three lines it replaces:
// same operand, same order, same rounding.
double ZoneBandHalfWanted(const double stepNow, const double heightPercent)
{
    if(!(stepNow > 0.0) || !MathIsValidNumber(stepNow)) return 0.0;
    if(!(heightPercent > 0.0) || !MathIsValidNumber(heightPercent)) return 0.0;
    return stepNow * heightPercent * 0.5;
}

// P-ZB-10 (2026-11-16), RETUNED by P-ZB-17/18 then REPLACED by P-ZB-19 (2026-11-17).
//
// History, each step answering a report: P-ZB-10 hung the band on the trigger TF (two
// rungs down, √-law); P-ZB-17 on the current TF; P-ZB-18 on the TradePlan ladder one
// rung down. All three were GLOBAL lookups - one height for every band - and none of
// them followed the mode's own steps. P-ZB-19 is the scalable answer: the band reads
// the interval IT hangs on (per band, per mode) and takes ONE rung below it by the
// drawn ladder's /2 law. See ZoneBandRuler below - the ONE resolver.
//
// The base stays F-free (the resolver de-factors the LINK factor; ZoneBandLinkedHalf
// re-applies it once), so a step-override drag scales the LADDER and the band together
// with ratios preserved, and 0.0 = cold falls back to ZoneBandTriggerStep (the chart's
// own base interval, one rung down), never to nothing.
// P-ZB-19 (2026-11-17) - THE SCALABLE RULER: ONE RUNG BELOW THE BAND'S OWN INTERVAL.
//
// Asked for: «گام مبنای رسم 11.1 هستش پس یک تایم پایین تر ش میشه 5.6» and «در مود
// کوتاه و بلند یا مود کامبو همه باید نسبتها درست باشه» and «بهترین معماری
// مقیاس‌پذیر باشه». So the ruler is NOT a global TF lookup any more (P-ZB-10/17/18
// retired): each band hands in the interval IT hangs on, and this ONE resolver
// answers the rung one below it, F-free:
//
//     ruler = (interval / factor(side)) * 0.5
//
// - `* 0.5` is the drawn ladder's own one-rung-down law (CalculateFractalValues:
//   pattern = structure / 2, THCalculations.mqh:352) - 11.1 -> 5.55, the footer's 5.6.
// - `/ factor(side)` de-factors the interval so the base stays F-free: the paint's
//   interval rides the LINK factor, and `ZoneBandLinkedHalf` re-applies it ONCE.
//   Without the division the factor would apply twice.
// - per-band interval means every mode scales by construction: uniform bands equal,
//   SS/LS long rungs double, combo alternates - the band/step ratio is one number
//   (the HEIGHT percent) everywhere, never a per-mode branch.
// The HEIGHT row is a percent of THIS ruler (ZoneBandHalfWanted), so at 100 % the
// band's FULL height is exactly the one-below step.
double ZoneBandRuler(const double intervalNow, const int side)
{
    if(!(intervalNow > 0.0) || !MathIsValidNumber(intervalNow)) return 0.0;
    double f = (side > 0) ? StepOverrideFactor() : StepOverrideFactorBelow();
    double free = (MathIsValidNumber(f) && f > 0.0) ? (intervalNow / f) : intervalNow;
    return free * 0.5;
}

// COLD fallback only (no interval measured yet): the chart's own base interval, one
// rung down. The live ruler is ZoneBandRuler(the band's own interval).
double ZoneBandTriggerStep()
{
    double natural = NaturalFirstStep();
    if(!(natural > 0.0) || !MathIsValidNumber(natural)) return 0.0;
    return natural * 0.5;
}

// P-ZB-06 (2026-11-16) - THE SHAPE IS A PRICE DISTANCE, READ BY EVERY BAND.
//
// History, kept because each step answered a report: P-ZB-04 bound the shape to the
// band at the custom price line through a persisted rung key (`ZBL`) that could
// follow "its" band across a rebuild; P-ZB-05 removed both the key and the scope
// (every band scales its own base); P-ZB-06 replaced the multiplier with an offset
// because a multiplier of an ATR-derived base cannot hold a price still.
//
// READER: the paint (RenderZones) and the drag's own dot (P-ZB-07: the dot is a
// projection of the painted edge). WRITER: the band-edge drag, and only the side the
// hand took. 0.0 = unshaped.
double ZoneBandUpOffset()   { return g_zoneBandUpOff; }
double ZoneBandDownOffset() { return g_zoneBandDownOff; }

// side +1 = the TOP edge, -1 = the BOTTOM edge. The floor keeps a shaped side away
// from 0.0, which is the "unshaped" sentinel - a band dragged flat to its own level
// would otherwise snap back to the panel's half on the next frame. ONE expression:
// the drag's dead-band test reads this too, so a write and its read-back agree.
double ZoneBandOffsetFloor()
{
    double f = _Point * 2.0;
    return (f > 0.0) ? f : 0.0000001;
}

// P-ZB-07: THE SMALLEST SHAPE THIS BUILD CAN STILL PAINT.
//
// `RenderZones` hides a band thinner than P_P4_MIN_ZONE_PX (P-PERF-04), and a hidden
// band has NO SEAT (`ZoneBandSeatAdd` is reached only by the paint) - so a band
// dragged flat would vanish together with the only control that could bring it back:
// «لبه‌ام گم شد» with no door. The floor is expressed in the chart's OWN pixels to
// price scale, so half + half clears the guard at every zoom:
//   total = offUp + offDn >= 2 x (guard/2 + 1 px) > guard.
// One expression, read by the drag (the write) and echoed by `ZoneBandOffsetSet`, so
// the number the hand writes and the number the paint draws cannot disagree.
double ZoneBandOffsetMinVisible()
{
    double f = ZoneBandOffsetFloor();
    int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
    double pmax = ChartGetDouble(0, CHART_PRICE_MAX);
    double pmin = ChartGetDouble(0, CHART_PRICE_MIN);
    if(h > 0 && pmax > pmin)
    {
        double perPx    = (pmax - pmin) / (double)h;
        double visible  = perPx * (P_P4_MIN_ZONE_PX * 0.5 + 1.0);
        if(visible > f) f = visible;
    }
    return f;
}

// P-ZB-12 (2026-11-17) - THE HELD DISTANCE IS SIGNED PER SIDE, CLAMPED AT THE FLOOR.
//
// Reported: «این لبه زون ها رو بعضی وقتا که پایین میکشم بالا میره». The old drag
// measured `MathAbs(cursor - level)`: an ABSOLUTE distance folds at the band's own
// level - pull the TOP edge down past the level and the distance grows again, so
// the edge climbs back UP while the hand keeps going down. The hand's side of the
// level is the only truth: top reads cursor-level, bottom reads level-cursor, and
// a cross clamps at the paintable floor instead of inverting. The edge sticks at
// the floor while the hand is on the wrong side; it never moves against the hand.
// Pure (no chart reads): the scenario harness tests it without a terminal.
double ZoneBandHeldOffset(const int side, const double cursor, const double level, const double floor)
{
    double signed = (side > 0) ? (cursor - level) : (level - cursor);
    if(!MathIsValidNumber(signed)) return floor;
    return MathMax(signed, floor);
}

void ZoneBandOffsetSet(const int side, const double off)
{
    if(!MathIsValidNumber(off) || off <= 0.0) return;
    double clamped = MathMax(ZoneBandOffsetMinVisible(), MathMin(1.0e6, off));
    if(side > 0) g_zoneBandUpOff = clamped;
    else         g_zoneBandDownOff = clamped;
}

// Both edges back to the panel's one number (the factory picture).
void ZoneBandShapeReset()
{
    g_zoneBandUpOff = 0.0;
    g_zoneBandDownOff = 0.0;
}

// P-ZB-13 (2026-11-17) - THE LINK SWITCH: ONE GESTURE, TWO DESTINATIONS.
//
// Asked for: «یک گزینه داشته باشه که اگر روشن بود این لبه زون ها رو که تغییر دادیم
// روی گام ها و غیر اثر بزاره و نسبتها حفطه بشه و اگر خاموش بود اثر نذاره همین کاری
// که الان میکنه». OFF is the P-ZB-06 model untouched: the drag writes a PRICE offset
// and the ladder never moves. ON routes the SAME held distance into the per-side
// STEP factor (`StepOverrideFactorSet` / `...BelowSet`), so every rung on that side
// scales by ONE multiplier and the rung-to-rung ratios are preserved bit for bit
// (the sizes array is `def.stepSizes[i] * factor`, EventHandlers_Calc). The band's
// own half then rides that factor too (`ZoneBandLinkedHalf`), so the edge the hand
// drew and the ladder it scales stay one picture.
//
// The mirror lives in Runtime_A beside the offsets (one settings owner); this file
// is the ONE reader/writer of the gesture's destination, included ABOVE the pipeline
// and the panel so both resolve it top-down.
bool ZoneBandLinkOn() { return g_zoneBandLink; }

// P-ZB-22 (2026-11-18) — ONE SIDE'S FACTOR, READ AND WRITE. The band-edge drag
// used to write the SAME factor to both sides, so dragging the bottom edge scaled
// the top too, moved the centre level and brought the bottom edge back up
// («پایین میکشم بالا میره»). The rung-1 handle already owns this exact rule
// (EventHandlers_Objects P-S1-SIDE): the hand's side is the only destination.
// These two are the ONE owner, shared by the drag and the scenario harness, so a
// test of "only the hand's side moves" tests the very call the drag runs.
double ZoneBandSideFactor(const int side)
{
   return (side > 0) ? StepOverrideFactor() : StepOverrideFactorBelow();
}

void ZoneBandSideFactorSet(const int side, const double f)
{
   if(!MathIsValidNumber(f) || f <= 0.0) return;
   if(side > 0) StepOverrideFactorSet(f);
   else         StepOverrideFactorBelowSet(f);
}

// P-ZB-13: the band half when LINK is ON rides the per-side factor; OFF returns the
// base bit for bit (the P-ZB-10 F-free default). `side` +1 = top, -1 = bottom. The
// guard degrades to the base, never to nothing (Touch rule 4).
double ZoneBandLinkedHalf(const double base, const int side)
{
    if(!g_zoneBandLink) return base;
    if(!(base > 0.0) || !MathIsValidNumber(base)) return base;
    double f = (side > 0) ? StepOverrideFactor() : StepOverrideFactorBelow();
    double h = base * f;
    return (MathIsValidNumber(h) && h > 0.0) ? h : base;
}

// P-ZB-29 (2026-11-19) — THE FACTOR THAT PUTS THE PAINTED EDGE ON THE HAND.
//
// LINK ON paints the band from the factor, and the band's LEVEL rides the SAME
// factor: `level = anchor + K*f` (CalculateLevels: `offset = stepSizes[0]*0.5`,
// `shiftedCenter = centerPrice + offset`, and `stepSizes[0]` is `def * f`). So the
// painted edge is affine in f:
//
//     edge(f) = anchor + (K ± base) * f        +top / -bottom
//
// and it inverts in ONE frame, no iteration and no closed loop:
//
//     f = (edge - anchor) / (K ± base)
//
// `levelPerFactor` (K) is F-FREE and constant for a gesture: the claim passes
// `(seatLevel - anchor) / StepOverrideFactor()`, and the seat was painted under
// that very factor. `base` is F-free too (ZoneBandRuler de-factors), so the
// denominator is a constant and the same cursor always gives the same f.
//
// Why this exists (MEASURED defect, 2026-11-19): the old live write used
// `f = off / base` — the held distance over a FROZEN level. The paint then drew
// `level(f) + off`, i.e. the hand plus K*(f - f0): half the step change beyond
// the hand, growing with the drag. The band and the ladder were two writers of
// one edge, and the toggle re-derived f from that drifted offset — which is the
// reported «استپ لینک زدم تازه ... آخرینش اومد».
//
// `pct <= 100 %` (ZoneValidator/ZoneConfig clamp) keeps `K - base > 0`; the guard
// still refuses rather than divides, and the caller keeps the frame it has.
double ZoneBandLinkFactorFor(const int side, const double edgePrice,
                             const double levelPerFactor, const double baseNow)
{
    if(!MathIsValidNumber(edgePrice) || edgePrice <= 0.0) return 0.0;
    if(!MathIsValidNumber(levelPerFactor) || !(levelPerFactor > 0.0)) return 0.0;
    if(!MathIsValidNumber(baseNow) || !(baseNow > 0.0)) return 0.0;
    double anchor = GetMidpointPrice(g_thStartPointType);
    if(!MathIsValidNumber(anchor) || !(anchor > 0.0)) return 0.0;
    double den = (side > 0) ? (levelPerFactor + baseNow) : (levelPerFactor - baseNow);
    if(!MathIsValidNumber(den) || !(den > 0.0)) return 0.0;
    double f = (edgePrice - anchor) / den;
    return (MathIsValidNumber(f) && f > 0.0) ? f : 0.0;
}

// P-ZB-13: THE TOGGLE SEEDS THE OTHER REPRESENTATION, SO THE PICTURE NEVER JUMPS.
//
// The two models draw the same edge from different numbers: OFF from a PRICE offset
// (`level +/- off`), ON from `base * factor`. Flipping the switch without seeding
// would snap the edge to the other model's stale number. So at the flip we read the
// edge the PAINT is showing NOW (the centre band's seat, the drag door's own band)
// and write it into the destination model:
//   OFF -> ON : factor = paintedHalf / base   (then clear the offsets, ON ignores them)
//   ON  -> OFF: offset = paintedHalf          (the factor stays; OFF ignores it)
// Either way the next frame draws the identical edge. No seat (band culled/hidden):
// fall back to clearing the offsets on ON, leaving the picture to the factor - the
// honest degrade, never a fabricated price.
void ZoneBandLinkSet(const bool on)
{
    if(on == g_zoneBandLink) return;
    SZoneBandSeat seat;
    ZeroMemory(seat);
    bool haveSeat = false;
    for(int i = 0; i < s_zbSeatCount; i++)
        if(s_zbSeat[i].dir == 0) { seat = s_zbSeat[i]; haveSeat = true; break; }
    // P-ZB-15: the band is SYMMETRIC, so the seed is ONE half (the mean of the two
    // painted halves) written to BOTH destinations - the flip keeps the picture
    // symmetric instead of carrying a legacy asymmetry into the other model.
    double upHalf = seat.top - seat.level;
    double dnHalf = seat.level - seat.bottom;
    double half = 0.0; int nHalf = 0;
    if(upHalf > 0.0) { half += upHalf; nHalf++; }
    if(dnHalf > 0.0) { half += dnHalf; nHalf++; }
    if(nHalf > 0) half /= (double)nHalf;
    if(on)
    {
        if(haveSeat && seat.base > 0.0 && MathIsValidNumber(seat.base) && half > 0.0)
        {
            StepOverrideFactorSet(half / seat.base);
            StepOverrideFactorBelowSet(half / seat.base);
        }
        ZoneBandShapeReset();   // ON draws from the factor; a stale offset must not double-apply
    }
    else
    {
        if(haveSeat && half > 0.0)
        {
            ZoneBandOffsetSet(+1, half);
            ZoneBandOffsetSet(-1, half);
        }
    }
    g_zoneBandLink = on;
}

// The dot: centred on the band edge, on the CURSOR's own column (P-ZB-04), so it can
// never hide under an open panel. It reads above the bands because a band is born
// OBJPROP_BACK=true (ZoneFactory.mqh:531) and this art is born BACK=false, so paint
// ORDER cannot bury it (P-LOG-10's law, answered by a property instead of a creation
// sequence).
//
// P-ZB-07: THE DOT IS A PROJECTION OF THE PAINTED EDGE, never of the cursor. The
// green custom-price circle is drawn from `OBJPROP_PRICE` of the line it belongs to,
// which is why it is always ON its line; the band's dot reads the SAME pair of numbers
// the paint reads (`level +/- the offset the drag just wrote`), so it cannot sit
// anywhere the edge is not. Asked for: «نقطه آبی رو نگاه کن کجاست … موقع درگ باید
// همیشه در لبه زون باشه و چسبیده بشه مثل نقاط خط کاستوم پرایس سبز».
void ZoneBandDotAtX(const double price, const int x)
{
    HandsetHandleAtPx(ZB_DOT_NAME, price, x, ZB_DOT_RES);
}

void ZoneBandDotPark()
{
    HandsetHandlePark(ZB_DOT_NAME, ZB_DOT_RES);
}

#endif // ZONE_BAND_OWNER_MQH
