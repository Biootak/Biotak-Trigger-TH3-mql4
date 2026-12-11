// EventHandlers_ZoneEdge.mqh - P-ZB-01 (2026-11-16), reshaped by P-ZB-04..06.
//
// P-UI-230-W (2026-11-19): a witness that NO build switch can compile away.
// `DrawStripDiagEmit` is a NOP in a shipped build (P-PERF-181), so a hunt that
// needs the DEBUG_BUILD flip can never observe a production click. This writer
// owns its own file, opened with FILE_SHARE_READ and flushed per line (P-LOG-3),
// exactly like the flushed diag channel — but always live. One handle, one line
// per press edge, bounded by the press itself (never per tick or per frame).
void ZBWitness(const string line)
{
   static int h = INVALID_HANDLE;
   if(h == INVALID_HANDLE)
      h = FileOpen("biotak_zb_" + Symbol() + "_" + IntegerToString(ChartID()) + ".txt",
                   FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ);
   if(h == INVALID_HANDLE) return;
   FileWrite(h, line);
   FileFlush(h);
}
// P-UI-230-W: how many MT4 objects are SELECTED right now? A native drag marks
// its object SELECTED on the press, BEFORE the OBJECT_DRAG event arrives — the
// only signal that exists at this moment. One bounded walk of the chart on the
// press edge only (never per tick/frame); answers the "what is the hand on"
// question without a second guess.
string ZBSelectedProbe()
{
   // P-COLD-20 (both trees): sampled at most once per 2 s - the full-chart
   // walk cost 8.12% of all profiler samples on MT5 for a witness string.
   static uint s_zbProbeMs = 0;
   static string s_zbProbeCache = "";
   const uint zbNow = GetTickCount();
   if(s_zbProbeCache != "" && zbNow >= s_zbProbeMs && zbNow - s_zbProbeMs < 2000)
      return s_zbProbeCache;
   int n = 0, first = -1;
   string name = "";
   for(int i = ObjectsTotal(0, 0, -1) - 1; i >= 0; i--)
   {
      name = ObjectName(0, i, 0, 0);
      if(name == "") continue;
      if((bool)ObjectGetInteger(0, name, OBJPROP_SELECTED))
      {
         n++;
         if(first < 0) first = i;
      }
   }
   string fn = (first >= 0 ? ObjectName(0, first, 0, 0) : "");
   s_zbProbeCache = " seln=" + IntegerToString(n) + " selfirst=\"" + fn + "\"";
   s_zbProbeMs = zbNow;
   return s_zbProbeCache;
}

// P-UI-230 (2026-11-19) — ONE ANSWER: DOES ANOTHER TOOL OWN THIS PRESS?
// Reported: «موقع که کلیک میکنم و میخوام اندازه بزنم اون میدزده». A press that
// STARTS or SIZES another drawing (leg / ray / path / TH3 / box / native tool) was
// taken by the custom price line or the band edge underneath the cursor, because
// both claim on pixels alone and neither knew a tool held the hand. The shared
// arbiter `GestureGrabBlocked` only sees a terminal OBJECT_DRAG — the armed tool
// has not created anything at the press yet — so it cannot answer this. This is
// the ONE question, beside the arbiter, that every hand-set claim asks before it
// takes a press. It lives here (included before Router_Gesture) so both surfaces
// read the SAME answer; no second copy of the session list anywhere. Cost: a few
// bool reads on the press edge only, never per tick or per frame.
bool GestureToolOwnsMouse()
{
    // The terminal's own drag heartbeat and a native tool mid-stroke.
    if(GestureGrabBlocked()) return true;
    if(GestureNativeToolOwns()) return true;
    // Every one of OUR armed/sizing sessions. A press that starts a new drawing
    // (armed) or drags an existing one (live) belongs to that tool, not to the
    // line or the band under the cursor.
    if(BaseKnotGestureOwnsMouse()) return true;
    // P-UI-230b (2026-11-19): AN ARMED SESSION IS NOT THE WHOLE STORY. Sizing a
    // COMMITTED drawing (a leg's handle, a ray's dot, a path's vertex, a TH3
    // band's anchor) sets the tool's `ViewOwned` latch while its `SessionActive`
    // is already false — exactly «دارم اندازه میزنم و لبه هم حرکت میکند». Ask
    // the same owner the view-lock reconcile asks (BiotakPanels_Build:1222),
    // never a second guess. `ViewOwned` ⊇ `SessionActive`, so this covers both.
    if(HRayViewOwned() || PathViewOwned()) return true;
    // P-UI-230c: THE FINISHING PRESS. `PathGestureLive` also covers the commit
    // stamp (s_pathCommitMs) — the click that ENDS an armed path closes its
    // session in the router BEFORE the band asks, so SessionActive/ViewOwned
    // are already false while that press still belongs to the path. Without
    // this term the band claims the very release the user spent on the tool.
    if(PathGestureLive()) return true;
#ifndef BUILD_LITE
    if(TH3SessionActive() || TH3BaseMarkArmed()) return true;
    if(TH3BaseMarkViewOwned() || TH3BaseBandDragViewOwned()) return true;
    if(LegMeasureViewOwned()) return true;
#endif
    return false;
}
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

// P-ZB-26 (2026-11-18): FINE, PRECISE edge dragging. The magnet is gone (it fought
// the hand), so the edge now follows the cursor exactly — a small travel must make
// a small change. 4 px of travel starts the drag (was 12, which made fine adjustment
// feel dead), and the grab seat is tightened to 10 px so taking hold is deliberate.
// The old «دست میخوره جابجا میشه» was the magnet + factor feedback, not this slop.
#define ZB_CLICK_SLOP 4          // px of travel before a press becomes a drag

// P-UI-232 (2026-11-19): THE PRESS ONLY NAMES, THE MOVE DECIDES. A native MT4
// tool (Text/Label, fib, trend line) creates on the press — after our old
// immediate claim — so the edge moved before the create could roll it back.
// Now the press only records the candidate seat; the FIRST MOVE past the slop
// claims, and a create in between cancels the candidate (the tool owns it).
// «موقع ابزار که انتخاب میکنم این لبه زون قفل موقت بشه وقتی رها شد آزاد بشه».
static bool   s_zbPressArmed = false;   // a press named a band edge, not yet claimed
static int    s_zbPressX = 0;
static int    s_zbPressY = 0;
static bool   s_zbMoved   = false;   // the hand TRAVELLED (so the release settles, never flips)
static double s_zbGrabMid = 0.0;     // the LEVEL the grabbed band hangs from (not the mid of its edges)
static double s_zbGrabEdge= 0.0;     // the edge the hand took hold of
static int    s_zbSide    = 0;       // +1 = that edge is the TOP one, -1 = the BOTTOM one
static int    s_zbGrabDir = 0;       // the grabbed band's ladder direction (0 mid / +1 / -1)
static int    s_zbGrabLStep = 0;     // ...and its rung - the pair names the band in the witness
static double s_zbGrabBase= 0.0;     // the base half the paint measured that band from
static int    s_zbDownX   = 0;
static int    s_zbDownY   = 0;
// P-UI-231 (2026-11-19): the pre-grab snapshot for a native-tool rollback.
static bool   s_zbRollbackLive = false;
static double s_zbRollbackUp   = 0.0;
static double s_zbRollbackDn   = 0.0;
static double s_zbRollbackFA   = 0.0;
static double s_zbRollbackFB   = 0.0;
// P-ZB-23 (2026-11-18): INDEPENDENT WHILE DRAGGING, LINKED ON RELEASE.
// `s_zbDragOff` is the price half the hand actually placed. `s_zbDragBase` is the
// FROZEN base at grab.
// P-ZB-29 (2026-11-19): under LINK ON the ONLY writer is the FACTOR, solved from
// the cursor's own price (`ZoneBandLinkFactorFor`) — the offset is OFF's model and
// is not written here. `s_zbGrabK` is the level's F-free move per unit factor
// (`(seatLevel - anchor)/factor at grab`), constant for the whole gesture.
static double s_zbDragOff  = 0.0;
static double s_zbDragBase = 0.0;
static double s_zbGrabK    = 0.0;
static double s_zbDragTarget = 0.0;   // P-ZB-29: the price the hand last placed (settle read-back)

bool ZoneBandDragLive() { return g_zoneBandDragLive; }

// A missed release: end the gesture, hand the view back - a press whose release never
// arrived must not keep the chart's pan locked.
void ZoneBandDrop()
{
    s_zbPressArmed = false;     // P-UI-232: a release ends a named-but-unclaimed press
    if(!g_zoneBandDragLive) return;
    g_zoneBandDragLive = false;
    s_zbMoved = false;
    s_zbRollbackLive = false;   // a normal drop commits — no rollback owed
    CustomPriceDragLockOff();
    ZoneBandDotPark();
}

// P-UI-231 (2026-11-19): a native MT4 tool (Text/Label, fib, trend line) creates
// its object on the PRESS, AFTER our band claim. The arbiter cannot know at press
// time — the project's own P-UI-144/145 closed the detection road. So when the
// create proves the hand belonged to the terminal, put EVERY writable number back
// to the grab snapshot: the two offsets and the two step factors, then repaint.
// Called from ForeignDrawSeen — the same owner that rolls the custom price line
// back. One guarded call, zero cost when no band gesture is live.
void ZoneBandRollbackGrab()
{
    s_zbPressArmed = false;     // P-UI-232: the create owns this press — cancel the candidate
    if(!g_zoneBandDragLive || !s_zbRollbackLive) return;
    g_zoneBandDragLive = false;
    s_zbMoved = false;
    s_zbRollbackLive = false;
    ZoneBandOffsetSet(+1, s_zbRollbackUp);
    ZoneBandOffsetSet(-1, s_zbRollbackDn);
    StepOverrideFactorSet(s_zbRollbackFA);
    StepOverrideFactorBelowSet(s_zbRollbackFB);
    CustomPriceDragLockOff();
    ZoneBandDotPark();
    g_redrawTHLevelsNeeded = true;
    CustomPriceDragFrame(true);
    ZBWitness("[zb] ROLLBACK native-tool create");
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
    // P-UI-226: the placement lock freezes the band edge AND its blue dot. Both
    // the claim (ZoneBandEdgeUnderCursor) and the hover (ZoneBandHoverSync) already
    // ask this one gate, so a single refusal here keeps the two surfaces in step.
    if(g_customPriceLocked) return false;
    // P-ZB-28 (2026-11-19): THE BAND EDGE IS A CUSTOM-PRICE-ONLY SURFACE. The user's
    // order: «این لبه زون وقتی فعال باشه که خط کاستوم پرایس فعال باشه اوکی». The band
    // family is drawn from the custom price anchor, so outside that mode the dot is a
    // handle with no ladder to move — a control the user can grab that does nothing.
    // One gate here answers all three readers (claim, hover, gesture); no second test.
    if(g_thStartPointType != TH_START_POINT_CUSTOM_PRICE) return false;
    if(g_zoneBandDragLive) return false;                          // a gesture is already ours
    if(g_s1DragLive || g_customPriceLineDragging) return false;   // a higher claim owns the hand
    // P-ZB-27 (2026-11-18): a BOX gesture (draw session, body/resize lock, or the
    // terminal's own native box drag) owns the mouse — the band must not answer,
    // or moving a box also resizes a band edge under it («باکس میخوام جابجا کنم
    // این لبه زون هم نااگاه درگ میشه»).
    if(BaseKnotGestureOwnsMouse()) return false;
    // P-UI-230: any OTHER tool's draw/size press owns the mouse, not this edge.
    if(GestureToolOwnsMouse()) return false;
    if(IsIndicatorHidden()) return false;
    if(ZoneBandSeatCount() <= 0) return false;
    return true;
}

// The pixel tolerance the red handles use: the icon's half plus the line's own
// weight plus a little air, floored at 10 px so a coarse chart still answers.
int ZoneBandTolPx()
{
    // P-ZB-26 (2026-11-18): FINE grab seat. The magnet is gone, so a wide 14 px
    // seat now only makes it easy to grab the WRONG (neighbouring) edge. Tighten
    // to the icon's own half (7) + the line's weight + 1 px of air, floor 10 —
    // precise enough to pick one edge, still wide enough for a real handle.
    int tolPx = HANDSET_HANDLE_HALF + (int)inpCustomPriceLevelWidth + 1;
    if(tolPx < 10) tolPx = 10;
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
    // P-UI-231 (2026-11-19): snapshot the WRITABLE state at grab. A native MT4
    // tool (Text/Label, fib, trend line) creates its object on the PRESS — after
    // this claim — so the arbiter cannot know at press time. When the create
    // arrives, ForeignDrawSeen calls ZoneBandRollbackGrab() and these numbers put
    // the edge, both offsets and both factors back exactly where the hand found
    // them. The same shape CustomPriceRestoreGrabPrice uses for the line.
    s_zbRollbackUp   = ZoneBandUpOffset();
    s_zbRollbackDn   = ZoneBandDownOffset();
    s_zbRollbackFA   = StepOverrideFactor();
    s_zbRollbackFB   = StepOverrideFactorBelow();
    s_zbRollbackLive = true;
    s_zbGrabEdge  = edge;
    s_zbGrabMid   = level;          // the LEVEL, not the mid of the two edges
    s_zbGrabBase  = baseHalf;
    // P-ZB-29: the LEVEL rides the ABOVE factor (`offset = stepSizes[0]*0.5`), and
    // at claim no write of this gesture has happened yet — so `level - anchor` and
    // `StepOverrideFactor()` are the same frame's numbers. F-free and constant for
    // the gesture; the drag's solve divides the cursor's price by it.
    s_zbGrabK     = 0.0;
    {
        double zbAnchor = GetMidpointPrice(g_thStartPointType);
        double zbFAbove = StepOverrideFactor();
        if(MathIsValidNumber(zbAnchor) && zbAnchor > 0.0 &&
           MathIsValidNumber(zbFAbove) && zbFAbove > 0.0 && level > zbAnchor)
            s_zbGrabK = (level - zbAnchor) / zbFAbove;
    }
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
    // P-ZB-29 (2026-11-19) — ONE EDGE, ONE WRITER, PER MODE.
    //
    // Reported: «این سطح چرا اپدیتو حذف و رسم درست نمیشه من استپ لینک زدم تازه
    // چیزهای جدید و آخرینش اومد ... من لبه های زون تغییر دادم به طبع گامهام تغییر
    // میکنه». The old drag wrote BOTH the price offset (P-ZB-15/24) AND the step
    // factor (P-ZB-24/25). RenderZones gives the OFFSET precedence, so the factor's
    // only pixels were the LADDER — and the ladder moves the very level the offset
    // is measured from. With `level = anchor + K*f`, the painted edge landed at
    // `hand + K*(f - f0)` — half the step change BEYOND the hand, growing with the
    // drag. The toggle then re-derived f from that drifted offset and re-pitched the
    // whole ladder: the "new rungs at the toggle" in the report.
    //
    // So the destination is the MODE's own model, and only that one:
    //   OFF: both price offsets (the ladder never moves, P-ZB-06/15).
    //   ON : BOTH step factors (one ratio, P-ZB-25), solved from the cursor's own
    //        price so the painted edge lands ON the hand (`ZoneBandLinkFactorFor`).
    // The offset write is NOT a second destination: under ON the paint ignores it
    // (LevelPipe_A, P-ZB-29), and the toggle already seeds whichever model it enters.
    s_zbDragOff  = off;
    s_zbDragBase = (baseNow > 0.0 && MathIsValidNumber(baseNow)) ? baseNow : s_zbGrabBase;
    bool   link  = ZoneBandLinkOn();
    double fNow  = ZoneBandSideFactor(s_zbSide);
    double fNew  = 0.0;
    if(link)
        fNew = ZoneBandLinkFactorFor(s_zbSide, cursor, s_zbGrabK, s_zbDragBase);
    double nowOff = (s_zbSide > 0) ? ZoneBandUpOffset() : ZoneBandDownOffset();
    bool moved = link
                 ? (fNew > 0.0 && MathAbs(fNew - fNow) > 0.0005)
                 : (MathAbs(off - nowOff) > ZoneBandOffsetFloor() * 0.25);   // the rung-1 dead band
    if(moved)
    {
        if(link)
        {
            // P-ZB-25 (2026-11-18): the SAME factor to BOTH sides IN THE SAME FRAME
            // - one ratio, so the bands and the steps stay symmetric («همه باید یک
            // دست باشه ... استپ هاهم با همان نسبت»). A solve refusal (fNew == 0)
            // never writes: the frame keeps the picture it has.
            StepOverrideFactorSet(fNew);
            StepOverrideFactorBelowSet(fNew);
        }
        else
        {
            ZoneBandOffsetSet(+1, off);
            ZoneBandOffsetSet(-1, off);
        }
        s_zbDragTarget = cursor;
    }
    if(moved)
    {
        // The offsets are a SETTING (`ZOU<period>` / `ZOD<period>`) and the factor
        // is one too (`Biotak_StepFactor_*`), so both outlive the chart - the same
        // throttled saver the gear panel's height row spends.
        RuntimeSettingsSaveOverridesThrottled();
        // P-ZB-29: the witness is the FLUSHED file, not the journal and not the
        // diag channel (NOP in a shipped build, P-PERF-181). Read-back at settle.
        static uint s_zbWitMs2 = 0;
        uint zbNow2 = GetTickCount();
        if(zbNow2 - s_zbWitMs2 >= 25)
        {
            s_zbWitMs2 = zbNow2;
            ZBWitness("[zb] drag side=" + (s_zbSide > 0 ? "top" : "bot") +
                      " link=" + IntegerToString(link ? 1 : 0) +
                      " off=" + DoubleToString(off, GetCachedDigits()) +
                      " up=" + DoubleToString(ZoneBandUpOffset(), GetCachedDigits()) +
                      " dn=" + DoubleToString(ZoneBandDownOffset(), GetCachedDigits()) +
                      " f0=" + DoubleToString(fNow, 5) +
                      " f=" + DoubleToString(StepOverrideFactor(), 5) +
                      " fb=" + DoubleToString(StepOverrideFactorBelow(), 5) +
                      " k=" + DoubleToString(s_zbGrabK, GetCachedDigits()) +
                      " base=" + DoubleToString(s_zbDragBase, GetCachedDigits()) +
                      " lvl=" + DoubleToString(levelNow, GetCachedDigits()) +
                      " live=" + DoubleToString(levelLive, GetCachedDigits()) +
                      " cur=" + DoubleToString(cursor, GetCachedDigits()) +
                      " d=" + DoubleToString(dist, GetCachedDigits()));
        }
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
    CustomPriceDragLockOff();      // the view is the user's again (idempotent)

    // P-ZB-29: the LINK factor is written LIVE inside ZoneBandDragApply, and under
    // ON it is the ONLY writer of the band edge. Release only clears the gesture's
    // scratch state — no deferred write, no second repaint cause. A no-op drag wrote
    // nothing and changes nothing. The witness is the READ-BACK: the seat the paint
    // declared versus the price the hand last placed.
    double tgtEdge = s_zbDragTarget;
    SZoneBandSeat seatEnd;
    ZeroMemory(seatEnd);
    double seenEdge = 0.0;
    if(ZoneBandSeatFind(s_zbGrabDir, s_zbGrabLStep, seatEnd))
        seenEdge = (s_zbSide > 0) ? seatEnd.top : seatEnd.bottom;
    ZBWitness("[zb] settle band=" + IntegerToString(s_zbGrabDir) + "/" + IntegerToString(s_zbGrabLStep) +
              " side=" + (s_zbSide > 0 ? "top" : "bot") +
              " link=" + IntegerToString(ZoneBandLinkOn() ? 1 : 0) +
              " off=" + DoubleToString(s_zbDragOff, GetCachedDigits()) +
              " up=" + DoubleToString(ZoneBandUpOffset(), GetCachedDigits()) +
              " dn=" + DoubleToString(ZoneBandDownOffset(), GetCachedDigits()) +
              " f=" + DoubleToString(StepOverrideFactor(), 5) +
              " fb=" + DoubleToString(StepOverrideFactorBelow(), 5) +
              " k=" + DoubleToString(s_zbGrabK, GetCachedDigits()) +
              " base=" + DoubleToString(s_zbDragBase, GetCachedDigits()) +
              " tgt=" + DoubleToString(tgtEdge, GetCachedDigits()) +
              " seatLvl=" + DoubleToString(seatEnd.level, GetCachedDigits()) +
              " seat=" + DoubleToString(seenEdge, GetCachedDigits()) +
              " err=" + DoubleToString(MathAbs(seenEdge - tgtEdge), GetCachedDigits()));
    s_zbDragOff  = 0.0;
    s_zbDragBase = 0.0;
    s_zbDragTarget = 0.0;

    g_redrawTHLevelsNeeded = true;
    CustomPriceDragFrame(false);
    ZoneBandDotPark();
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
// P-ZB-28 (2026-11-19): the band IS gated on the custom-price mode now, at its ONE
// owner (ZoneBandArmed). The user's order: «این لبه زون وقتی فعال باشه که خط کاستوم
// پرایس فعال باشه اوکی». Outside that mode the dot would be a handle with no ladder
// to move, so the claim, the hover and this gesture all stand down together.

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
        // P-UI-232: a NAMED press becomes a claim on the first real travel —
        // checked BEFORE the `!pressEdge` return, or no held move ever reaches
        // the claim below. A native tool create in between cleared the candidate,
        // so this cannot fire for a Text/Label gesture; a real edge drag can.
        if(s_zbPressArmed && !pressEdge &&
           (MathAbs(x - s_zbPressX) + MathAbs(y - s_zbPressY) > ZB_CLICK_SLOP))
        {
            s_zbPressArmed = false;
            if(ZoneBandArmed() && ZoneBandClaim(s_zbPressX, s_zbPressY))
            {
                ZoneBandDragApply(x, y);            // apply the travel that earned the claim
                ZBWitness("[zb] CLAIM x=" + IntegerToString(s_zbPressX) + " y=" + IntegerToString(s_zbPressY));
                return;
            }
        }
        if(!pressEdge) return;
        if(ZoneBandSeatCount() <= 0) return;
        if(g_s1DragLive || g_customPriceLineDragging) return;
        if(BaseKnotGestureOwnsMouse()) return;   // P-ZB-27: a box gesture owns the mouse
        // P-UI-230-W (2026-11-19): WITNESS, not a guess. One flushed line on the
        // press edge names every owner the arbiter asked, so «اندازه میزنم و لبه
        // هم حرکت میکند» becomes a number instead of an argument. ZBWitness owns
        // its own flushed file — never Print (P-DRAW-126: RAM buffer) and never
        // DrawStripDiagEmit (NOP in a shipped build, P-PERF-181).
        if(pressEdge)
        {
            string w = "[zb] press x=" + IntegerToString(x) + " y=" + IntegerToString(y) +
                       " own=" + IntegerToString(GestureToolOwnsMouse() ? 1 : 0) +
                       " grab=" + IntegerToString(GestureGrabBlocked() ? 1 : 0) +
                       " native=" + IntegerToString(GestureNativeToolOwns() ? 1 : 0) +
                       " bk=" + IntegerToString(BaseKnotGestureOwnsMouse() ? 1 : 0) +
                       " hr=" + IntegerToString(HRaySessionActive() ? 1 : 0) +
                       " hrv=" + IntegerToString(HRayViewOwned() ? 1 : 0) +
                       " path=" + IntegerToString(PathSessionActive() ? 1 : 0) +
                       " pathv=" + IntegerToString(PathViewOwned() ? 1 : 0) +
                       " pathg=" + IntegerToString(PathGestureLive() ? 1 : 0) +
                       " cpd=" + IntegerToString(g_customPriceLineDragging ? 1 : 0) +
                       " cpn=" + IntegerToString(g_customPriceNativeDrag ? 1 : 0) +
                       " cpsel=" + IntegerToString(g_customPriceLineCreated &&
                           ObjectGetInteger(0, g_customPriceHorizontalLineName, OBJPROP_SELECTED) ? 1 : 0) +
                       " seats=" + IntegerToString(ZoneBandSeatCount());
#ifndef BUILD_LITE
            w += " th3=" + IntegerToString(TH3SessionActive() ? 1 : 0) +
                  " mark=" + IntegerToString(TH3BaseMarkArmed() ? 1 : 0) +
                  " markv=" + IntegerToString(TH3BaseMarkViewOwned() ? 1 : 0) +
                  " bandv=" + IntegerToString(TH3BaseBandDragViewOwned() ? 1 : 0) +
                  " leg=" + IntegerToString(LegMeasureSessionActive() ? 1 : 0) +
                  " legv=" + IntegerToString(LegMeasureViewOwned() ? 1 : 0);
#endif
            w += ZBSelectedProbe();
            ZBWitness(w);
        }
        if(GestureToolOwnsMouse()) return;       // P-UI-230: another tool's draw/size press
        if(UIPointerOverSurface(x, y)) return;
        // P-UI-232: THE PRESS ONLY NAMES. Do not claim here — a native MT4 tool
        // creates on this very press, after us, and the edge would move before
        // the create could cancel it. Record the candidate seat; the move below
        // claims only after real travel, and ZoneBandRollbackGrab clears it when
        // a create proves the hand belonged to the terminal.
        s_zbPressArmed = true;
        s_zbPressX = x;
        s_zbPressY = y;
        ZBWitness("[zb] ARM x=" + IntegerToString(x) + " y=" + IntegerToString(y));
        return;
    }
    if(g_zoneBandDragLive) { ZoneBandSettle(); return; }
    // P-UI-232: a release without travel cancels the named press (the claim on
    // real travel is handled inside the `down` block above, before its return).
    if(s_zbPressArmed && !down)
        s_zbPressArmed = false;
    ZoneBandHoverSync(x, y);
}

#endif // EVENT_HANDLERS_ZONE_EDGE_MQH
