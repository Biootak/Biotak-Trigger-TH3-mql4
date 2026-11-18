// EventHandlers_ZoneEdge.mqh - P-ZB-01 (2026-11-16), reshaped by P-ZB-04..06.
//
// THE ZONE BAND IS THE USER'S, AND THE HAND IS THE CONTROL.
//
// Asked for: «باند زون میخوام خودم مشخص بکنم از روی چارت ... باید باند زون هم قابل
// درگ بشه همون اولی مثل لاین ها ... یک نقطه آبی بیاد ... مثل بقیه لایو باشه».
//
// The bands are OBJ_RECTANGLEs born SELECTABLE=false (ZoneFactory.mqh:536), so MT4
// never fires a click for one. The press is therefore a COORDINATE hit test against
// the seats `RenderZones` declared while painting them (ZoneBand_Seat*, Touch rule
// 7). A press within the red handles' own tolerance of a band's EDGE claims:
//
//   - the blue dot appears ON that edge, at the cursor's own column,
//   - the gesture reads the cursor's DISTANCE from the band's own level, so the held
//     edge lands exactly on the hand and never accumulates drift (the rung-1 handle's
//     math, P-UI-98f),
//   - and that number lands on ONE destination: the GRABBED EDGE's own PRICE OFFSET
//     (`ZOU<period>` / `ZOD<period>`, P-ZB-06). That edge travels; the opposite edge
//     keeps its exact price, and every level stands still - on every band.
//
// ONE DESTINATION (P-ZB-07). There is no mode any more. P-ZB-01's `DRAG STEP` wrote
// the STEP, and the step is symmetric (`ZoneBandHalfWanted`), so a drag on one edge
// moved the opposite edge of every band: «الان لبه زون پایین رو فقط من کشیدم پس چرا
// بالای تغییر کرد». A band edge can only ever write a band edge. The step still has
// its own doors (the rung-1 handle and the height % row) and this file never calls
// `StepOverrideFactorSet`.
//
// AND THE OPPOSITE EDGE IS PINNED AT AN ABSOLUTE PRICE (P-ZB-07, live by P-ZB-09).
// Leaving it as `renderTop/renderBottom` kept it on a number derived from the ATR-fed
// step, so it drifted on the next re-measure - the same report, one frame later. The
// untouched edge is fixed at the price the paint showed at the grab, and the pin is
// RE-ASSERTED every event against the band's LIVE level: while the ladder re-bases
// under the gesture the opposite offset is re-derived from that absolute price, so
// the edge nobody touched never moves. At rest the pin costs zero writes.
//
// WHY THE FREE NUMBER IS AN OFFSET (P-ZB-06). It used to be a multiplier of the band's
// ATR-derived base, so the edge the hand did NOT take drifted whenever the ladder
// re-measured the step. Reported: «لبه مثلا بالا سرجایش و در همون قیمت باشه و تغییر
// نکنه چون اون که جابجا نکردم که». An offset is a price distance: it survives a
// re-base, a timeframe switch and a re-attach at the same price.
//
// WHICH BAND ANSWERS A PRESS: ONLY the one nearest the base line (P-ZB-08,
// 2026-11-16). Asked for: «فقط زون نزدیک خط مبنا شروع قابلیت درگ داشته باشه مثل
// خط کاستوم پرایس و لاین ها». The door is the CENTRE band (dir == 0) - the band
// that hangs on the anchor's own rung; every farther band's edge is paint, not a
// control. The EFFECT stays ladder-wide (P-ZB-05): the shape is one pair of
// offsets read by every band against its own level, so one grab on the centre
// band still moves every band's same edge («همه زون باید لبه پایین بزرگتر بشه»).
// Door restricted, effect global - the two sentences are one design.
//
// THE MODE IS GONE, AND SO IS ITS CLICK. It used to flip on a click that landed on
// the dot, which is what "the band resized itself when I clicked near it" reads as,
// and then it moved to a `DRAG STEP` row that wrote the step from a one-sided
// gesture. Both doors are retired: nothing in this file can change the ladder, so
// there is no mode to show, no art to swap and no state to persist.
//
// THE PRESS IS ALSO BORROWED. A band edge in free mode sits inside the custom price
// line's own ~10 px tolerance, and the line is answered FIRST by the router. So the
// press now goes to whichever ink is STRICTLY nearer the cursor
// (`ZoneBandEdgeNearerThan`, the rule P-UI-98e already uses for the step handle); a
// tie keeps the line, because it is the older claim.
#ifndef EVENT_HANDLERS_ZONE_EDGE_MQH
#define EVENT_HANDLERS_ZONE_EDGE_MQH

// P-ZB-20 (2026-11-18): a band edge is a HIGH-SENSITIVITY control (a few pips of
// price), so a click that wanders a few px while the hand is steady must NOT resize
// it. The old 4 px turned any 5 px of hand tremor into a drag («دست میخوره جابجا
// میشه»). 12 px of travel is now required before the press becomes a drag, while
// the grab itself stays generous (ZoneBandTolPx) so taking hold is easy.
#define ZB_CLICK_SLOP 12         // px of travel before a press becomes a drag

static bool   s_zbMoved   = false;   // the hand TRAVELLED (so the release settles, never flips)
static double s_zbGrabMid = 0.0;     // the LEVEL the grabbed band hangs from (not the mid of its edges)
static double s_zbGrabEdge= 0.0;     // the edge the hand took hold of
static int    s_zbSide    = 0;       // +1 = that edge is the TOP one, -1 = the BOTTOM one
static int    s_zbGrabDir = 0;       // the grabbed band's ladder direction (0 mid / +1 / -1)
static int    s_zbGrabLStep = 0;     // ...and its rung - the pair names the band in the witness
static double s_zbGrabBase= 0.0;     // the base half the paint measured that band from
static int    s_zbDownX   = 0;
static int    s_zbDownY   = 0;
// P-ZB-23 (2026-11-18): INDEPENDENT WHILE DRAGGING, LINKED ON RELEASE.
// `s_zbDragOff` is the price half the hand actually placed (the edge lands on it
// EXACTLY, independent of any factor). `s_zbDragBase` is the FROZEN base at grab,
// the ruler used to derive the LINK factor at settle. Nothing in the drag writes
// a factor — writing a factor mid-drag moves the centre level (shiftedCenter =
// center + stepSizes[0]*0.5) and the edge runs away from the hand.
static double s_zbDragOff  = 0.0;
static double s_zbDragBase = 0.0;

bool ZoneBandDragLive() { return g_zoneBandDragLive; }

// A missed release: end the gesture, hand the view back - a press whose release never
// arrived must not keep the chart's pan locked.
void ZoneBandDrop()
{
    if(!g_zoneBandDragLive) return;
    g_zoneBandDragLive = false;
    s_zbMoved = false;
    s_zbSnapPrice = 0.0;   // P-ZB-21/22: the wick grip ends with the gesture
    s_zbSnapBar   = -1;
    CustomPriceDragLockOff();
    ZoneBandDotPark();
}

// Every gate that decides whether a band edge may answer a press at all.
//
// NOTHING here is the step-1 handle's state. The first draft asked
// `g_s1LinesArmed` and `g_linesVisible`, i.e. two flags that belong to the two
// SURFACES beside the band - and `g_s1LinesArmed` goes false the moment a rung-1
// drag SETS the ladder, so the band would have been draggable until the first step
// edit and inert after it: «sometimes works», the exact report this project refuses.
// The band's own state is the seats: `RenderZones` declares one per band it actually
// PAINTS and shows, so a hidden band, a culled band and a band the overlay switch
// turned off all have none, and the hit test needs no second visibility opinion.
bool ZoneBandArmed()
{
    if(g_zoneBandDragLive) return false;                          // a gesture is already ours
    if(g_s1DragLive || g_customPriceLineDragging) return false;   // a higher claim owns the hand
    if(IsIndicatorHidden()) return false;
    if(ZoneBandSeatCount() <= 0) return false;
    return true;
}

// The pixel tolerance the red handles use: the icon's half plus the line's own
// weight plus a little air, floored at 10 px so a coarse chart still answers.
int ZoneBandTolPx()
{
    // P-ZB-20 (2026-11-18): widen the grab seat so taking hold is easy
    // («درگ کردنش سخته»). The old 10 px (icon half 7 + width 1 + 3) asked the
    // hand to land almost exactly on a thin price line. The green handle raster
    // is 19 px wide (CP_HANDLE_HALF), so a 14 px half-width matches what the eye
    // aims at. This is ONLY the grab tolerance; the drag's own travel threshold
    // (ZB_CLICK_SLOP) stays separate, so a wider seat cannot make a stray click
    // resize the band.
    int tolPx = CP_HANDLE_HALF + (int)inpCustomPriceLevelWidth + 3;
    if(tolPx < 14) tolPx = 14;
    return tolPx;
}

double ZoneBandPxToPrice(const int px)
{
    int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
    double span = WindowPriceMax() - WindowPriceMin();
    if(h <= 0 || !(span > 0.0)) return 0.0;
    return span * ((double)px / (double)h);
}

// The nearest band edge to the cursor, within tolerance. One walk of the seats the
// paint declared - never a second grid, never an ObjectFind. Answers WHICH edge (+1
// top / -1 bottom), the level it hangs from and the base the paint measured, because
// the drag needs all three to write the ratio of the edge the hand took hold of.
bool ZoneBandEdgeUnderCursor(const int x, const int y,
                             double &edgePrice, double &levelPrice,
                             int &side, double &baseHalf,
                             int &bandDir, int &bandLStep,
                             double &oppositePrice)
{
    edgePrice  = 0.0;
    levelPrice = 0.0;
    side       = 0;
    baseHalf   = 0.0;
    bandDir    = 0;
    bandLStep  = 0;
    oppositePrice = 0.0;
    if(!ZoneBandArmed()) return false;
    double tol = ZoneBandPxToPrice(ZoneBandTolPx());
    if(!(tol > 0.0)) return false;
    int subW = 0; datetime cursorT = 0; double at = 0.0;
    if(!ChartXYToTimePrice(0, x, y, subW, cursorT, at)) return false;
    if(!(at > 0.0) || !MathIsValidNumber(at)) return false;
    // P-ZB-08 (2026-11-16): the DOOR is the centre band only - the band nearest
    // the base line, like the custom price line and the rung-1 handles. Farther
    // bands still FOLLOW the shape (one offset pair, P-ZB-05), they just do not
    // answer a press: a far edge stealing the hand was half of «هرچی درگش میکنم
    // جابجا نمیشه» (the press landed on a band whose edge the dot never showed).
    double best = tol;
    SZoneBandSeat seat;
    for(int i = 0; i < ZoneBandSeatCount(); i++)
    {
        if(!ZoneBandSeatAt(i, seat)) continue;
        if(seat.dir != 0) continue;   // P-ZB-08: only the band on the anchor's rung
        double dTop = MathAbs(seat.top - at);
        if(dTop <= best)
        {
            best = dTop; edgePrice = seat.top; levelPrice = seat.level;
            side = 1; baseHalf = seat.base;
            bandDir = seat.dir; bandLStep = seat.lstep;
            oppositePrice = seat.bottom;     // P-ZB-07: the side the hand did NOT take
        }
        double dBot = MathAbs(seat.bottom - at);
        if(dBot <= best)
        {
            best = dBot; edgePrice = seat.bottom; levelPrice = seat.level;
            side = -1; baseHalf = seat.base;
            bandDir = seat.dir; bandLStep = seat.lstep;
            oppositePrice = seat.top;
        }
    }
    return (edgePrice > 0.0 && levelPrice > 0.0 && side != 0);
}

// P-ZB-04: NEAREST WINS against the custom price line.
//
// The line is claimed first by the router (it is the older surface and its gesture
// stream is above this one), and its tolerance covers the centre band's own edges -
// so without this test the line stole every press near the band and the band read as
// «قابل درگ نیست». The comparison is in PRICE units at the same pixel, which is the
// same tolerance space `ZoneBandEdgeUnderCursor` already measured in. Strictly
// nearer: a tie keeps the line.
bool ZoneBandEdgeNearerThan(const int x, const int y, const double thanPrice)
{
    if(!(thanPrice > 0.0) || !MathIsValidNumber(thanPrice)) return false;
    double edge = 0.0, level = 0.0, baseHalf = 0.0, opposite = 0.0;
    int    side = 0, bandDir = 0, bandLStep = 0;
    if(!ZoneBandEdgeUnderCursor(x, y, edge, level, side, baseHalf, bandDir, bandLStep, opposite)) return false;
    int subW = 0; datetime t = 0; double at = 0.0;
    if(!ChartXYToTimePrice(0, x, y, subW, t, at)) return false;
    if(!(at > 0.0) || !MathIsValidNumber(at)) return false;
    return (MathAbs(edge - at) < MathAbs(thanPrice - at));
}

// The press edge: remember WHICH edge the hand took hold of, the level it hangs from,
// the base the paint measured AND the price of the edge it did NOT take (P-ZB-07's
// pin), then lock the view - the distance is measured from the level, so a chart that
// pans mid-gesture would move the reference under the cursor (P-UI-53, the rung-1
// handle's own reason).
bool ZoneBandClaim(const int x, const int y)
{
    double edge = 0.0, level = 0.0, baseHalf = 0.0, opposite = 0.0;
    int    side = 0, bandDir = 0, bandLStep = 0;
    if(!ZoneBandEdgeUnderCursor(x, y, edge, level, side, baseHalf, bandDir, bandLStep, opposite)) return false;
    if(MathAbs(edge - level) <= 0.0) return false;
    if(!(opposite > 0.0)) return false;
    s_zbGrabEdge  = edge;
    s_zbGrabMid   = level;          // the LEVEL, not the mid of the two edges
    s_zbGrabBase  = baseHalf;
    s_zbSnapPrice = 0.0;            // P-ZB-21/22: a fresh grab starts unstuck
    s_zbSnapBar   = -1;
    s_zbSide      = side;
    s_zbGrabDir   = bandDir;
    s_zbGrabLStep = bandLStep;
    g_zoneBandDragLive = true;
    s_zbMoved = false;
    s_zbDownX = x;
    s_zbDownY = y;
    CustomPriceDragLockOn();
    ZoneBandDotAtX(edge, x);
    #ifndef BUILD_LITE
    DrawStripDiagEmit("[zb] grab edge=" + DoubleToString(edge, GetCachedDigits()) +
                      " level=" + DoubleToString(level, GetCachedDigits()) +
                      " side=" + (side > 0 ? "top" : "bot") +
                      " opp=" + DoubleToString(opposite, GetCachedDigits()) +
                      " base=" + DoubleToString(baseHalf, GetCachedDigits()) +
                      " band=" + IntegerToString(bandDir) + "/" + IntegerToString(bandLStep));
    #endif
    return true;
}

// P-ZB-21 (2026-11-18) — SNAP THE EDGE TO THE CANDLE HIGH/LOW, AUTOMATIC AND STICKY.
//
// Asked for: «لبه ها رو بچسبنم به های و لو ها که دقت بالا بره ... سریع بچسبه ولی
// دیگه اذیت کن هم نباشه». The box magnet (BaseKnotGripSnapPrice) already proves the
// rule — nearest OHLC of the bar under the cursor, a PIXEL gate from the user's own
// `inpMagnetSensitivityPips`, clamped so a snap stays local. Three differences here,
// all from the report:
//   * AUTOMATIC — no SHIFT. A band edge is a precision control; asking for a modifier
//     every time is the «اذیت کن» the user is rejecting.
//   * HIGH/LOW only (not open/close) — «های و لو ها». The side being dragged picks the
//     eligible extreme: a top edge snaps to the bar's HIGH, a bottom edge to its LOW.
//   * STICKY — once snapped, the edge HOLDS that wick while the hand jitters inside
//     the gate (`s_zbSnapPrice`). It releases only when the hand clearly leaves the
//     wick (beyond the gate), so a trembling hand cannot unstick it («دیگه اذیت نکن»)
//     and it still follows a deliberate move to the next candle.
// The snap is OFF when `inpEnableMagnet` is off, so the existing input is the switch.
#define ZB_MAGNET_MIN_PX 6    // a hand cannot aim finer than this at any zoom
#define ZB_MAGNET_MAX_PX 24   // ...and a snap must stay local (never across the candle)
static double s_zbSnapPrice = 0.0;   // the wick PRICE the edge is STUCK to (0 = free)
static int    s_zbSnapBar   = -1;    // P-ZB-22: the BAR (shift) that price came from

// P-ZB-22 (2026-11-18) — MAGNET THAT SURVIVES LINK AND A RE-BASE.
//
// Two bugs in the first draft (P-ZB-21), both reported: «مگنت درست عمل نمیکنه».
//  1. It re-ran `iBarShift(cursorTime)` every event. Under LINK the centre level
//     moves with the factor the drag itself writes, so the price under the cursor
//     maps to a DIFFERENT bar next event — the wick jumped and the snap flickered.
//  2. It measured the gate from the LIVE level, which is a function of the number
//     being written — the same closed loop P-ZB-16 froze for the ruler.
// The fix: once snapped, the grip is a PRICE and a BAR, both frozen at the grab of
// that wick. `stuck` mode asks only "is the hand still near THIS price on THIS bar"
// — no iBarShift of a moving cursor, no level in the gate. A deliberate move to a
// different bar releases it and re-snaps there. The gate is pure PIXELS from the
// hand to the frozen wick, so a re-base of the level cannot move it at all.
double ZoneBandWickAtBar(const int shift, const int side)
{
   if(shift < 0) return 0.0;
   double wick = (side > 0) ? iHigh(_Symbol, 0, shift) : iLow(_Symbol, 0, shift);
   if(!(wick > 0.0) || !MathIsValidNumber(wick)) return 0.0;
   return wick;
}

// The nearest eligible wick of the bar under the cursor, in pixels. Returns the
// snapped price and writes `outPx` (the distance that fed the gate) and `outBar`.
// 0.0 = no snap. `refPrice` is the hand's own price, NEVER the band level.
double ZoneBandSnapPrice(const datetime t, const double refPrice, const int side,
                         double &outPx, int &outBar)
{
   outPx = -1.0;
   outBar = -1;
   if(!inpEnableMagnet || t <= 0 || refPrice <= 0.0) return 0.0;
   int shift = iBarShift(_Symbol, 0, t, false);
   if(shift < 0) return 0.0;
   double wick = ZoneBandWickAtBar(shift, side);
   if(wick <= 0.0) return 0.0;
   int hx = 0, hy = 0, cx = 0, cy = 0;
   if(!ChartTimePriceToXY(0, 0, t, refPrice, hx, hy)) return 0.0;   // the hand's y
   if(!ChartTimePriceToXY(0, 0, t, wick, cx, cy)) return 0.0;      // the wick's y
   double pipPx = 0.0;
   int px = 0, py = 0;
   if(ChartTimePriceToXY(0, 0, t, refPrice + BaseKnotPipSize(), px, py))
      pipPx = MathAbs((double)(py - hy));
   double gatePx = pipPx * (double)inpMagnetSensitivityPips;
   if(gatePx < ZB_MAGNET_MIN_PX) gatePx = ZB_MAGNET_MIN_PX;
   if(gatePx > ZB_MAGNET_MAX_PX) gatePx = ZB_MAGNET_MAX_PX;
   double d = MathAbs((double)(cy - hy));
   if(d > gatePx) return 0.0;   // the hand is clearly off the wick
   outPx = d;
   outBar = shift;
   return wick;
}

// Is the hand still on the FROZEN wick (same bar, same price)? No level, no
// iBarShift of a moving cursor — the grip cannot be shaken loose by a re-base.
bool ZoneBandStickyHolds(const int x, const int y)
{
   if(s_zbSnapPrice <= 0.0 || s_zbSnapBar < 0) return false;
   int hy = 0, cy = 0, hx = 0, cx = 0;
   datetime barT = iTime(_Symbol, 0, s_zbSnapBar);
   if(barT <= 0) return false;
   if(!ChartTimePriceToXY(0, 0, barT, s_zbSnapPrice, cx, cy)) return false;
   double d = MathAbs((double)(cy - y));   // pure pixel distance to the frozen wick
   double gatePx = ZB_MAGNET_MAX_PX;       // generous: a stuck edge stays stuck
   return (d <= gatePx);
}

// The held stream. ABSOLUTE from the cursor against the band's own level: the edge
// lands exactly on the hand, so the error never accumulates.
void ZoneBandDragApply(const int x, const int y)
{
    if(!g_zoneBandDragLive) return;
    if(!s_zbMoved && (MathAbs(x - s_zbDownX) + MathAbs(y - s_zbDownY) > ZB_CLICK_SLOP))
        s_zbMoved = true;
    if(!s_zbMoved) return;
    int subW = 0; datetime curT = 0; double cursor = 0.0;
    if(!ChartXYToTimePrice(0, x, y, subW, curT, cursor)) return;
    if(!(cursor > 0.0) || !MathIsValidNumber(cursor)) return;
    // P-ZB-21/22: snap the held price to the candle HIGH/LOW (automatic, sticky).
    // STICKY first: the frozen wick (price + bar) holds while the hand stays near
    // it — no iBarShift of a moving cursor, no level in the gate, so a re-base
    // under LINK cannot shake the grip loose. A deliberate move off the wick frees
    // it and re-snaps on the bar under the hand.
    if(s_zbSnapPrice > 0.0)
    {
       if(ZoneBandStickyHolds(x, y))
          cursor = s_zbSnapPrice;   // still on the frozen wick — hold, ignore jitter
       else
       {
          s_zbSnapPrice = 0.0;      // hand left the wick — release, re-snap below
          s_zbSnapBar   = -1;
       }
    }
    if(s_zbSnapPrice <= 0.0)
    {
       double snapPx = -1.0; int snapBar = -1;
       double snap = ZoneBandSnapPrice(curT, cursor, s_zbSide, snapPx, snapBar);
       if(snap > 0.0)
       {
          cursor = snap;
          s_zbSnapPrice = snap;
          s_zbSnapBar   = snapBar;
       }
    }
    // P-ZB-09 (2026-11-16): THE LEVEL IS READ LIVE, every event. The grab froze
    // `s_zbGrabMid`, but the paint draws the band around its CURRENT level - and
    // the level is ATR-fed, so a re-measure mid-gesture moves it under the hand.
    // Measuring from the frozen number put the edge (and the dot) one re-base away
    // from the cursor: the dot off its edge, and a drag that reads as stuck. The
    // seat the paint declared is the ONE answer; the grab value is only the
    // fallback for a band the cull hid mid-gesture.
    double levelNow = s_zbGrabMid;
    double baseNow = s_zbGrabBase;
    SZoneBandSeat seatNow;
    if(ZoneBandSeatFind(s_zbGrabDir, s_zbGrabLStep, seatNow) && seatNow.level > 0.0)
    {
        levelNow = seatNow.level;
        if(seatNow.base > 0.0 && MathIsValidNumber(seatNow.base)) baseNow = seatNow.base;
    }
    // P-ZB-16 (2026-11-17): UNDER LINK ON THE RULER IS FROZEN AT GRAB. The centre
    // band's level is `centerPrice + stepSizes[0]*0.5` (LevelPipe_A:242-244,260) and
    // stepSizes ride the factor THIS drag writes - so the live level is a function
    // of the number being written: a closed loop. MEASURED 03:55: grab lvl=5111.48,
    // next event lvl=5120.89 with d=1.99 but off=0.65 (the floor) -> f=0.1757, then
    // lvl=5100.86 off=18.69 -> f=5.03, settle f=20.0 / f=0.0878: one pip of hand
    // became a collapse or an explosion. The grab level predates every factor write
    // of this gesture, so it is the one stable ruler; base is F-free (bandBase) and
    // stable too. OFF keeps the live re-read (offsets never move the level).
    double levelLive = levelNow;
    if(ZoneBandLinkOn())
    {
        levelNow = s_zbGrabMid;
        baseNow  = s_zbGrabBase;
    }
    double dist = MathAbs(cursor - levelNow);

    // P-ZB-15 (2026-11-17) - SYMMETRIC: ONE HELD NUMBER, BOTH EDGES.
    //
    // Reported: independence left the untouched edge at its old size, so a small
    // drag read as "the zone stayed huge". Now the held distance goes to BOTH
    // offsets (OFF) or BOTH step factors (ON): the band and the ladder resize as
    // one symmetric picture about the level («اگر پایین کشیدیم بالا هم همون باشه»).
    // The P-ZB-07/09 absolute pin is retired - there is no untouched edge to hold.
    // P-ZB-07's door still holds: only the centre band answers a press.
    // P-ZB-12: signed per side, clamped at the paintable floor - a hand crossing
    // the level sticks the edge at the floor, never inverts it.
    double off = ZoneBandHeldOffset(s_zbSide, cursor, levelNow, ZoneBandOffsetMinVisible());
    if(!MathIsValidNumber(off) || off <= 0.0) return;
    // P-ZB-23 (2026-11-18) — INDEPENDENT EDGE WHILE DRAGGING, LINKED ON RELEASE.
    //
    // The whole defect the user reported — «طرف بالا رو هرچی میخوام ببرم ... یا
    // بیشتر میشه یا کمتر» and «هر دو طرف موقع درگ مستقل باشه، وقتی اعمال شده به
    // سطوح سمت مقابل هم بره» — is ONE closed loop: under LINK the painted edge is
    // `base * factor`, but `shiftedCenter = center + stepSizes[0]*0.5` and
    // `stepSizes[0] = natural * factor`. Writing the factor MID-DRAG moves the
    // centre level, which moves the edge off the hand, which re-writes the factor
    // — so the edge lands too far or too short, never on the wick the magnet chose.
    //
    // The architecture the user asks for is explicit: DURING the drag the grabbed
    // edge is INDEPENDENT — write the PRICE half directly (the same path LINK-OFF
    // already proved), so the edge lands exactly on the cursor/wick and the centre
    // level and the opposite side do not move. ON RELEASE (ZoneBandSettle) derive
    // the LINK factor from that placed half, so the ladder and the opposite side
    // catch up in one settled frame. Independent while editing, linked when applied.
    //
    // Both LINK modes now share ONE write path; the only difference is that LINK-ON
    // remembers the frozen base so settle can derive the factor.
    s_zbDragOff  = off;
    s_zbDragBase = (baseNow > 0.0 && MathIsValidNumber(baseNow)) ? baseNow : s_zbGrabBase;
    double nowOff = (s_zbSide > 0) ? ZoneBandUpOffset() : ZoneBandDownOffset();
    bool moved = (MathAbs(off - nowOff) > ZoneBandOffsetFloor() * 0.25);   // the rung-1 dead band
    if(moved)
    {
        ZoneBandOffsetSet(+1, off);
        ZoneBandOffsetSet(-1, off);
        // P-ZB-25 (2026-11-18) — LIVE + SYMMETRIC LINK: write the SAME factor to
        // BOTH sides IN THE SAME FRAME so the ladder and every band grow/shrink by
        // the one ratio the hand chose («با همان نسبت ... استپ هاهم بزرگ و کوچیک
        // بشه ... همه باید یک دست باشه»). P-ZB-24 wrote only the grabbed side,
        // leaving the other factor at its old value — that is exactly why the
        // upper band looked bigger than the lower one (fA=2, fB=1 → 2:1).
        // `fLive = off/base` is ABSOLUTE, so writing it to both sides makes both
        // halves equal to the placed half: a symmetric, one-ratio ladder.
        // Safe because the edge is painted from the PRICE offset (RenderZones),
        // not the factor, and the centre level is frozen at grab — so the live
        // write cannot move the grabbed edge off the hand.
        if(ZoneBandLinkOn() && s_zbDragBase > 0.0 && MathIsValidNumber(s_zbDragBase))
        {
            double fLive = off / s_zbDragBase;
            if(MathIsValidNumber(fLive) && fLive > 0.0)
            {
                double fA = StepOverrideFactor(), fB = StepOverrideFactorBelow();
                if(MathAbs(fLive - fA) > 0.0005 || MathAbs(fLive - fB) > 0.0005)
                {
                    StepOverrideFactorSet(fLive);
                    StepOverrideFactorBelowSet(fLive);
                }
            }
        }
    }
    if(moved)
    {
        // The offsets are a SETTING (`ZOU<period>` / `ZOD<period>`), so they outlive
        // the chart - the same throttled saver the gear panel's height row spends.
        RuntimeSettingsSaveOverridesThrottled();
        #ifndef BUILD_LITE
        static uint s_zbWitMs2 = 0;
        uint zbNow2 = GetTickCount();
        if(zbNow2 - s_zbWitMs2 >= 25)
        {
            s_zbWitMs2 = zbNow2;
            DrawStripDiagEmit("[zb] drag side=" + (s_zbSide > 0 ? "top" : "bot") +
                              " link=" + IntegerToString(ZoneBandLinkOn() ? 1 : 0) +
                              " off=" + DoubleToString(off, GetCachedDigits()) +
                              " up=" + DoubleToString(ZoneBandUpOffset(), GetCachedDigits()) +
                              " dn=" + DoubleToString(ZoneBandDownOffset(), GetCachedDigits()) +
                              " sym=1 live=1" +
                              " f=" + DoubleToString(StepOverrideFactor(), 5) +
                              " fb=" + DoubleToString(StepOverrideFactorBelow(), 5) +
                              " lvl=" + DoubleToString(levelNow, GetCachedDigits()) +
                              " live=" + DoubleToString(levelLive, GetCachedDigits()) +
                              " snap=" + DoubleToString(s_zbSnapPrice, GetCachedDigits()) +
                              " d=" + DoubleToString(dist, GetCachedDigits()));
        }
        #endif
        // The family is stale - the SAME flag the rung-1 drag sets (P-UI-98e).
        g_redrawTHLevelsNeeded = true;
        CustomPriceDragFrame(false);
    }
    // P-ZB-07: THE DOT SITS ON THE EDGE THE PAINT DRAWS - the LIVE level plus the
    // offset that was just written, never the cursor. A dot on the hand while the
    // edge is somewhere else is what «نقطه را نگاه کن کجاست، لبه زون کجاست» was;
    // the green custom-price circle is ON its line for the same reason (it is
    // drawn from the line's own price, not from the pointer). P-ZB-09: the level
    // here is the same live one the distance was measured from, so dot and edge
    // can never disagree by a re-base.
    double halfNow = ZoneBandLinkOn() ? ZoneBandLinkedHalf(baseNow, s_zbSide)
                                      : ((s_zbSide > 0) ? ZoneBandUpOffset() : ZoneBandDownOffset());
    // P-ZB-16: the dot rides the PAINTED edge (the LIVE level), never the frozen
    // ruler - under ON the paint's centre slides with the factor, so a dot on the
    // frozen level would sit off the edge the screen shows.
    double edgeNow = (s_zbSide > 0) ? (levelLive + halfNow) : (levelLive - halfNow);
    if(edgeNow > 0.0 && MathIsValidNumber(edgeNow))
        ZoneBandDotAtX(edgeNow, x);
}

// The button-up. A motionless release - or a click anywhere along the edge - is a
// no-op: there is no mode to flip any more (P-ZB-07). A drag has already written its
// edge, and the edge stays where the hand left it; the dot parks and the next hover
// finds the edge that is there now (a dot on a vanished edge is a ghost).
void ZoneBandSettle()
{
    if(!g_zoneBandDragLive) return;
    g_zoneBandDragLive = false;
    s_zbMoved = false;
    s_zbSnapPrice = 0.0;           // P-ZB-21/22: release the wick grip
    s_zbSnapBar   = -1;
    CustomPriceDragLockOff();      // the view is the user's again (idempotent)

    // P-ZB-24: the LINK factor is now written LIVE inside ZoneBandDragApply, so
    // the ladder and the opposite side already moved during the gesture. Release
    // only clears the gesture's scratch state — no deferred write, no second
    // repaint cause. A no-op drag wrote nothing and changes nothing.
    s_zbDragOff  = 0.0;
    s_zbDragBase = 0.0;

    g_redrawTHLevelsNeeded = true;
    CustomPriceDragFrame(false);
    ZoneBandDotPark();
    #ifndef BUILD_LITE
    DrawStripDiagEmit("[zb] settle band=" + IntegerToString(s_zbGrabDir) + "/" + IntegerToString(s_zbGrabLStep) +
                      " side=" + (s_zbSide > 0 ? "top" : "bot") +
                      " up=" + DoubleToString(ZoneBandUpOffset(), GetCachedDigits()) +
                      " dn=" + DoubleToString(ZoneBandDownOffset(), GetCachedDigits()) +
                      " f=" + DoubleToString(StepOverrideFactor(), 5) +
                      " fb=" + DoubleToString(StepOverrideFactorBelow(), 5) +
                      " live=1");
    #endif
}

// The hover: ONE blue dot, on the edge the cursor is nearest, at the cursor's own
// column, parked when there is none - and parked while the pointer is over a panel,
// because a dot drawn under a card is a control the user cannot press. A still mouse
// writes nothing (`HandsetHandleAtXY` guards both distances), so a resting frame
// costs zero writes.
void ZoneBandHoverSync(const int x, const int y)
{
    if(g_zoneBandDragLive) return;
    if(!ZoneBandArmed() || UIPointerOverSurface(x, y)) { ZoneBandDotPark(); return; }
    double edge = 0.0, level = 0.0, baseHalf = 0.0, opposite = 0.0;
    int    side = 0, bandDir = 0, bandLStep = 0;
    if(ZoneBandEdgeUnderCursor(x, y, edge, level, side, baseHalf, bandDir, bandLStep, opposite))
    {
        #ifndef BUILD_LITE
        static uint s_zbHovMs = 0;
        uint hovNow = GetTickCount();
        if(hovNow - s_zbHovMs >= 100)
        {
            s_zbHovMs = hovNow;
            int hw = 0; datetime ht = 0; double at = 0.0;
            ChartXYToTimePrice(0, x, y, hw, ht, at);
            DrawStripDiagEmit("[zb] hover edge=" + DoubleToString(edge, GetCachedDigits()) +
                              " level=" + DoubleToString(level, GetCachedDigits()) +
                              " side=" + (side > 0 ? "top" : "bot") +
                              " at=" + DoubleToString(at, GetCachedDigits()) +
                              " base=" + DoubleToString(baseHalf, GetCachedDigits()));
        }
        #endif
        ZoneBandDotAtX(edge, x);
    }
    else
        ZoneBandDotPark();
}

void ZoneBandParkAll()
{
    g_zoneBandDragLive = false;
    s_zbMoved = false;
    ZoneBandDotPark();
}

// THE ROUTER'S OWN SEAT (P-ZB-01).
//
// Called from EventHandlers_Router immediately AFTER `RoutCustomPriceGesture`, so the
// two higher claims - the rung-1 handle and the custom price line - have already
// answered this press. PRIORITY IS THE CALL ORDER, not a second test: the band never
// argues with them, it only answers when both said no. The line's own claim carries
// the nearest-wins term (`ZoneBandEdgeNearerThan`), which is how a band edge inside
// the line's tolerance still reaches this seat.
//
// And it is NOT gated on a start-point mode, unlike the custom-price stream: the band
// family (`Mid_*_Zone_*`, `Above_*`, `Below_*`) exists in every mode, so a
// `TH_START_POINT_CUSTOM_PRICE` gate would have made the user's own band a privilege of
// one mode - «در یک حالت کار می‌کند، در حالت دیگر نه» - which is the report a feature
// must never earn.
//
// COST: one int parse and two bool comparisons per mouse move; the seat walk happens
// only on a press edge or while the hand is held / hovering a band. A still mouse
// emits no move event at all, so a resting chart pays nothing.
void RoutZoneBandGesture(const int id, const long &lparam, const double &dparam, const string &sparam)
{
    if(id != CHARTEVENT_MOUSE_MOVE) return;
    int  x = (int)lparam;
    int  y = (int)dparam;
    bool down = ((int)StringToInteger(sparam) & 1) != 0;
    static bool s_zbDownSeen = false;
    bool pressEdge = (down && !s_zbDownSeen);
    s_zbDownSeen = down;

    if(down)
    {
        // A release that never reached us leaves the gesture live; a new press edge is
        // the proof it is over, so it ends here.
        if(pressEdge && g_zoneBandDragLive) ZoneBandDrop();
        if(g_zoneBandDragLive) { ZoneBandDragApply(x, y); return; }
        if(!pressEdge) return;
        if(ZoneBandSeatCount() <= 0) return;
        if(g_s1DragLive || g_customPriceLineDragging) return;
        if(UIPointerOverSurface(x, y)) return;
        if(ZoneBandClaim(x, y))
        {
            #ifndef BUILD_LITE
            DrawStripDiagEmit("[zb] claim x=" + IntegerToString(x) + " y=" + IntegerToString(y) +
                              " seats=" + IntegerToString(ZoneBandSeatCount()));
            #endif
        }
        return;
    }
    if(g_zoneBandDragLive) { ZoneBandSettle(); return; }
    ZoneBandHoverSync(x, y);
}

#endif // EVENT_HANDLERS_ZONE_EDGE_MQH
