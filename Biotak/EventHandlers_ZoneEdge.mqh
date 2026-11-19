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
   return " seln=" + IntegerToString(n) + " selfirst=\"" + fn + "\"";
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
static uint   s_zbPressMs = 0;          // P-UI-233-W: the press's own clock (dt= in the trace)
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
// `s_zbDragOff` is the price half the hand actually placed (the edge lands on it
// EXACTLY, independent of any factor). `s_zbDragBase` is the FROZEN base at grab,
// the ruler used to derive the LINK factor at settle. Nothing in the drag writes
// a factor — writing a factor mid-drag moves the centre level (shiftedCenter =
// center + stepSizes[0]*0.5) and the edge runs away from the hand.
static double s_zbDragOff  = 0.0;
static double s_zbDragBase = 0.0;
// P-UI-237 (2026-11-19): THE HELD ANSWER. The hand's offset and the LINK factor
// it implies are kept HERE and written nowhere until the release. A native tool's
// stroke over the edge therefore cannot move the band for even one frame — there
// is no write to undo — and the rollback has nothing to put back.
static double s_zbPendingOff  = 0.0;
static bool   s_zbPendingLive = false;

bool ZoneBandDragLive() { return g_zoneBandDragLive; }

// A missed release: end the gesture, hand the view back - a press whose release never
// arrived must not keep the chart's pan locked.
void ZoneBandDrop()
{
    s_zbPressArmed = false;     // P-UI-232: a release ends a named-but-unclaimed press
    // P-UI-237: a missed release discards the held number — nothing was written,
    // so nothing is owed.
    s_zbPendingLive = false;
    s_zbPendingOff  = 0.0;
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
    // P-UI-237 (2026-11-19): THE ROLLBACK HAS NOTHING TO PUT BACK.
    //
    // The gesture no longer writes the band (P-UI-237): the hand's answer sits in
    // s_zbPendingOff and only the blue dot moved. So a native tool's create only
    // has to DISCARD that number — the offsets and factors on the chart are still
    // the ones the grab found, untouched. The restore below stays as the net for
    // a build that wrote before this rule existed (a stale ex4, a saved profile).
    s_zbPendingLive = false;
    s_zbPendingOff  = 0.0;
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
        // ══════════════════════════════════════════════════════════════════
        // P-UI-237 (2026-11-19) — THE BAND WRITES NOTHING DURING THE GESTURE.
        //
        // The custom price line was fixed this way in P-UI-236 and the ZONE EDGE
        // kept moving, because THIS surface still wrote its two offsets and both
        // step factors on every held event (the two blocks that used to sit
        // here). MT4 gives no press-time signal that a native tool owns the hand
        // (P-UI-142/144/145 closed that road), so a Text/Label or fib stroke that
        // began on the edge wrote the band frame by frame — and the rollback could
        // only arrive after the user had already watched it move.
        //
        // The hand's answer is now HELD in s_zbPendingOff and written nowhere.
        // The blue dot follows the hand (that is the feedback, exactly as the
        // green circle is for the line), and ZoneBandSettle commits the number
        // ONCE at the release. A foreign create in between discards it through
        // ZoneBandRollbackGrab — and because nothing was written, there is
        // nothing to put back. Lock at the press, commit at the release.
        s_zbPendingOff  = off;
        s_zbPendingLive = true;
        #ifndef BUILD_LITE
        // The witness reports the HELD number, so a hunt can see the hand's answer
        // even though the band has not moved yet.
        static uint s_zbWitMs2 = 0;
        uint zbNow2 = GetTickCount();
        if(zbNow2 - s_zbWitMs2 >= 25)
        {
            s_zbWitMs2 = zbNow2;
            DrawStripDiagEmit("[zb] hold side=" + (s_zbSide > 0 ? "top" : "bot") +
                              " link=" + IntegerToString(ZoneBandLinkOn() ? 1 : 0) +
                              " pend=" + DoubleToString(s_zbPendingOff, GetCachedDigits()) +
                              " up=" + DoubleToString(ZoneBandUpOffset(), GetCachedDigits()) +
                              " dn=" + DoubleToString(ZoneBandDownOffset(), GetCachedDigits()) +
                              " base=" + DoubleToString(s_zbDragBase, GetCachedDigits()) +
                              " lvl=" + DoubleToString(levelNow, GetCachedDigits()) +
                              " d=" + DoubleToString(dist, GetCachedDigits()));
        }
        #endif
        // The dot is the only thing that moves; the frame is still owed so the
        // dot's own seat is repainted.
        CustomPriceDragFrame(false);
    }

    // P-ZB-07: THE DOT SITS ON THE EDGE THE PAINT DRAWS - the LIVE level plus the
    // offset that was just written, never the cursor. A dot on the hand while the
    // edge is somewhere else is what «نقطه را نگاه کن کجاست، لبه زون کجاست» was;
    // the green custom-price circle is ON its line for the same reason (it is
    // drawn from the line's own price, not from the pointer). P-ZB-09: the level
    // here is the same live one the distance was measured from, so dot and edge
    // can never disagree by a re-base.
    // P-UI-237 (2026-11-19): the dot shows the HELD number while the gesture is
    // live — it is the only thing that moves, because the band itself is not
    // written until the release.
    double halfNow = s_zbPendingLive ? s_zbPendingOff
                                     : (ZoneBandLinkOn() ? ZoneBandLinkedHalf(baseNow, s_zbSide)
                                                         : ((s_zbSide > 0) ? ZoneBandUpOffset() : ZoneBandDownOffset()));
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

    // P-UI-237 (2026-11-19): THE RELEASE IS THE ONLY WRITER.
    //
    // The gesture wrote nothing (the hand's answer was held in s_zbPendingOff and
    // only the blue dot moved). Here — and only here — that number becomes the
    // band: both offsets and, under LINK, both step factors, in ONE pass, so the
    // ladder and the opposite side catch up in the settled frame. A native tool's
    // stroke never reaches this branch with a pending number, because the create
    // discards it through ZoneBandRollbackGrab.
    if(s_zbPendingLive && s_zbPendingOff > 0.0 && MathIsValidNumber(s_zbPendingOff))
    {
        double off = s_zbPendingOff;
        ZoneBandOffsetSet(+1, off);
        ZoneBandOffsetSet(-1, off);
        if(ZoneBandLinkOn() && s_zbDragBase > 0.0 && MathIsValidNumber(s_zbDragBase))
        {
            double fLive = off / s_zbDragBase;
            if(MathIsValidNumber(fLive) && fLive > 0.0)
            {
                StepOverrideFactorSet(fLive);
                StepOverrideFactorBelowSet(fLive);
            }
        }
        // The offsets are a SETTING (`ZOU<period>` / `ZOD<period>`), so they
        // outlive the chart — the same throttled saver the gear panel spends.
        RuntimeSettingsSaveOverridesThrottled();
    }
    s_zbPendingLive = false;
    s_zbPendingOff  = 0.0;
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
// P-ZB-28 (2026-11-19): the band IS gated on the custom-price mode now, at its ONE
// owner (ZoneBandArmed). The user's order: «این لبه زون وقتی فعال باشه که خط کاستوم
// پرایس فعال باشه اوکی». Outside that mode the dot would be a handle with no ladder
// to move, so the claim, the hover and this gesture all stand down together.

//
// COST: one int parse and two bool comparisons per mouse move; the seat walk happens
// only on a press edge or while the hand is held / hovering a band. A still mouse
// emits no move event at all, so a resting chart pays nothing.
// ══════════════════════════════════════════════════════════════════════════
// P-UI-233-W (2026-11-19) — THE WHOLE STROKE, BECAUSE EVERY FLAG READ 0 AND
// THE HAND STILL MOVED THE EDGE.
//
// Reported: «الان موس کلیک کردم دارم اندازه میزنم اون لبه زون هم داره حرکت
// میکنه». The previous rounds asked "which tool flag fired" and all of them
// were 0 — because MT4's own CROSSHAIR RULER (click, HOLD, drag, release)
// creates no object, selects nothing and raises none of the flags `[zb] press`
// prints. MT4 answers nothing about an armed tool (P-UI-142), so the one
// measurable difference is the EVENT STREAM itself: P-UI-143 measured that a
// stroke the TERMINAL owns reports `state=0` on its moves while the physical
// button is down. This trace prints that pair (event `st=` beside `phys=`)
// together with every create/click/drag/selection, for a bounded 4 s after a
// press that lands on the band edge or the custom price line. One
// reproduction then says whether the terminal owned the stroke or the hand
// was ours — no second guess.
//
// DIAGNOSTIC ONLY: it claims nothing, writes nothing and changes no
// behaviour. It is bounded by the press itself (the window opens on a press
// near one of the two surfaces), coalesces moves inside one state to 30 ms,
// and never runs on a tick or a frame.
static uint s_zbTrUntil  = 0;
static uint s_zbTrLast   = 0;
static int  s_zbTrLastSt = -1;

void ZBTraceArm()
{
   s_zbTrUntil  = GetTickCount() + 4000;
   s_zbTrLast   = 0;
   s_zbTrLastSt = -1;
}
bool ZBTraceLive()
{
   return (s_zbTrUntil != 0 && TickDeadlinePending(s_zbTrUntil));
}
// P-UI-73's ONE physical-button probe (Util_A), printed beside the event's own
// state bit: the PAIR is the measurement, never either half alone.
string ZBPhysTag()
{
   return " phys=" + IntegerToString(UILeftButtonDown() ? 1 : 0);
}
int ZBPxGap(const double a, const double b)
{
   if(!(a > 0.0) || !(b > 0.0) || !MathIsValidNumber(a) || !MathIsValidNumber(b)) return -1;
   int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   double span = WindowPriceMax() - WindowPriceMin();
   if(h <= 0 || !(span > 0.0)) return -1;
   return (int)MathRound(MathAbs(a - b) / span * (double)h);
}
// P-UI-233-W: THE TWO CANDIDATES IN ONE LINE. The report has two possible owners
// and no previous round could tell them apart:
//   * OURS — `g_zoneBandDragLive` / `g_customPriceLineDragging` are 1 and the
//     price/offset moved because OUR carry wrote it;
//   * MT4'S — both are 0, and the price still moved: the terminal is carrying a
//     SELECTED object (P-UI-45/P-BK-26), i.e. the line was left selected and every
//     foreign gesture — a crosshair measure, a pan, a native tool — drags it, and
//     the band that hangs from it moves with it. That case is invisible to every
//     flag the old witness printed, which is why `cpn=1` on all six presses and
//     `own=0 grab=0 native=0` could coexist with a moving edge.
// `sel=` is the line's own OBJPROP_SELECTED, `px=` its price, `up/dn/f/fb` the
// band's two offsets and two factors. A price or offset that changes while every
// live flag is 0 is the terminal's hand, not ours.
string ZBStateTag()
{
   int sel = -1;
   double px = 0.0;
   if(ObjectFind(0, g_customPriceHorizontalLineName) >= 0)
   {
      sel = (bool)ObjectGetInteger(0, g_customPriceHorizontalLineName, OBJPROP_SELECTED) ? 1 : 0;
      px  = ObjectGetDouble(0, g_customPriceHorizontalLineName, OBJPROP_PRICE, 0);
   }
   return " sel=" + IntegerToString(sel) +
          " px=" + DoubleToString(px, GetCachedDigits()) +
          " up=" + DoubleToString(ZoneBandUpOffset(), GetCachedDigits()) +
          " dn=" + DoubleToString(ZoneBandDownOffset(), GetCachedDigits()) +
          " f=" + DoubleToString(StepOverrideFactor(), 5) +
          " fb=" + DoubleToString(StepOverrideFactorBelow(), 5);
}
// Called FIRST in the router, before any surface consumes the event: a tool
// that returns early must not hide the stroke from the witness.
void ZBTraceEv(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(!ZBTraceLive()) return;
   uint now = GetTickCount();
   string extra = "";
   if(id == CHARTEVENT_MOUSE_MOVE)
   {
      int st = (int)StringToInteger(sparam);
      extra = " st=" + IntegerToString(st);
      if(st == s_zbTrLastSt && (now - s_zbTrLast) < 30) return;   // one state, one beat
      s_zbTrLastSt = st;
   }
   else
   {
      // An EDGE is never coalesced: the ORDER of a create against the press is
      // exactly the fact P-UI-231/232 could not get. `type` names the kind.
      extra = " type=" + IntegerToString((int)ObjectGetInteger(0, sparam, OBJPROP_TYPE));
      s_zbTrLastSt = -1;
   }
   s_zbTrLast = now;
   ZBWitness("[ev] id=" + IntegerToString(id) + " t=" + IntegerToString((int)now) +
             " xy=" + IntegerToString((int)lparam) + "," + IntegerToString((int)dparam) +
             extra + " nm=\"" + sparam + "\"" + ZBPhysTag() +
             " band=" + IntegerToString(g_zoneBandDragLive ? 1 : 0) +
             " arm=" + IntegerToString(s_zbPressArmed ? 1 : 0) +
             " cpd=" + IntegerToString(g_customPriceLineDragging ? 1 : 0) +
             ZBStateTag());
}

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
        // P-UI-233-W: the stroke trace opens only when the press is ON one of the
        // two surfaces the report names. A press anywhere else pays one hit test
        // and opens nothing (no 4 s of move lines for ordinary chart work).
        if(pressEdge)
        {
            s_zbPressMs = GetTickCount();
            double eT = 0.0, lT = 0.0, bT = 0.0, oT = 0.0;
            int    sT = 0, dT = 0, lsT = 0;
            bool nearBand = ZoneBandEdgeUnderCursor(x, y, eT, lT, sT, bT, dT, lsT, oT);
            bool nearLine = (g_customPriceLineCreated && CustomPriceGrabAt(x, y));
            if(nearBand || nearLine) ZBTraceArm();
        }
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
            bool armedNow = ZoneBandArmed();
            if(armedNow && ZoneBandClaim(s_zbPressX, s_zbPressY))
            {
                ZoneBandDragApply(x, y);            // apply the travel that earned the claim
                ZBWitness("[zb] CLAIM x=" + IntegerToString(s_zbPressX) + " y=" + IntegerToString(s_zbPressY) +
                          " dt=" + IntegerToString((int)(GetTickCount() - s_zbPressMs)) + ZBPhysTag());
                return;
            }
            // P-UI-233-W: a travel that earned no claim must say WHICH gate said
            // no. `armed=0` is one of the flags; a hit test that missed is another.
            ZBWitness("[zb] REFUSE x=" + IntegerToString(s_zbPressX) + " y=" + IntegerToString(s_zbPressY) +
                      " dt=" + IntegerToString((int)(GetTickCount() - s_zbPressMs)) +
                      " armed=" + IntegerToString(armedNow ? 1 : 0) +
                      " own=" + IntegerToString(GestureToolOwnsMouse() ? 1 : 0) + ZBPhysTag());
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
