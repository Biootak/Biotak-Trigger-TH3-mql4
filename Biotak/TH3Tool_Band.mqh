// TH3Tool_Band.mqh - the base mark (B key) and the base editor band, by owner
// (P-SIZE-1500 split, 2026-11-15: exact lines 722-1133 of TH3Tool_C.mqh,
// byte-identical, zero renames). Included BEFORE TH3Tool_C, which drives both
// from OnABCDMouseEvent; TH3Tool_B leaves every name alone.
#ifndef TH3_TOOL_BAND_MQH
#define TH3_TOOL_BAND_MQH

//+------------------------------------------------------------------+
//| P-TH3-PB-UI (2026-09-21) — MARK THE BASE IN TWO CLICKS (key B).  |
//| Typing the number is exact but slow, and the retired press-drag   |
//| fought the terminal's own pan (P-TH3-PB-DRAG). Two clicks hold NO |
//| button, so scroll/pan stays free between them: B arms, click 1    |
//| pins one edge, scroll back as far as needed, click 2 pins the     |
//| other edge — the height lands in BASE PIPS (saved) and the ladder |
//| re-steps. Right-click or B cancels. A commit draws ONE persistent |
//| editor band (below): dragging its anchors IS the resize — native  |
//| MT4, nothing to chase. The panel row stays as the exact-typing    |
//| fallback; both write the same ONE number. One gesture at a time:  |
//| arming refuses while a draw or a leg session owns the clicks.     |
//+------------------------------------------------------------------+
#define TH3_BASE_EDITOR   "TH3_BaseEditor"
#define TH3_BASE_MARK_1   "TH3_BaseMark_1"

bool     s_th3BaseMarkArmed = false;
bool     s_th3BaseMarkHas1  = false;
datetime s_th3BaseMarkT1    = 0;
double   s_th3BaseMarkP1    = 0.0;
// P-TH3-PB-DRAG (2026-09-22): press-drag-release, MT4-native. The click-click
// fallback stays on the CLICK channel (a motionless press emits no move).
bool     s_bmDragDown  = false;   // press held inside an armed mark
bool     s_bmDragMoved = false;   // a held move was seen (else it is a click)
bool     s_bmEditorWas = false;   // a committed band stood before arming
datetime s_bmPrevT     = 0;       // preview dust gate: move only on change
double   s_bmPrevP     = 0.0;
bool     s_bmViewLockHeld = false;   // P-TH3-PB-LOCK: the press-drag owns scroll+ctx
// P-TH3-PB-DRAG-LOCK (2026-09-22): the BAND's own anchor drag owns the view
// too. MT4 fires CHARTEVENT_OBJECT_DRAG continuously while the user resizes
// the committed band, and the chart was panning under the hand because no
// owner held the lock — the press-drag path's `s_bmViewLockHeld` only covers
// the initial two-click / press-drag DRAW, not the resize. The lock is
// acquired on the FIRST drag event for the band and released on the next
// mouse-move that carries no button-down (a motionless release never emits
// MOUSE_MOVE, the P-BK-03 / P-LM-13 fact, so the release ride lives on the
// CHARTEVENT_CLICK that always arrives — see TH3BandDragViewRelease path).
bool     s_bandDragLive    = false;   // a band-anchor drag owns the view lock
string   s_bandDragName    = "";      // the band's own name (TH3_BaseEditor)
uint     s_bandDragMs      = 0;       // last OBJECT_DRAG seen (heartbeat)
bool     s_bandDragLockHeld = false;  // raw lock held by THIS gesture
// P-TH3-BAND-PRESS (2026-09-22): the press EDGE on the move stream, so the
// band's gesture owns the view from the press, not from the first
// OBJECT_DRAG — between the two the terminal had already begun the pan
// («چرا پشت قفل نیست اسکرولش»: aiming at the band's anchors at working zoom,
// a press that misses by a hair starts the chart scrolling under the hand).
bool     s_bandPressDown   = false;   // left button seen down on the move stream

bool TH3BaseMarkArmed() { return s_th3BaseMarkArmed; }

// P-TH3-PB-LOCK (2026-09-22) — the press-drag's view ownership, named for
// ChartLockIntended (the P-LM-11/P-BK-62 rule): without this term the 250 ms
// reconcile reads our lock as a LEAK and hands scroll back under the hand
// mid-drag — exactly the pan the lock exists to stop («اسکرول پشتش قفل
// باشه که راحت بتونم بکشم مثل بقیه»). ARMED-but-idle stays FREE on purpose:
// the two-click mode scrolls between its clicks (P-TH3-PB-UI).
bool TH3BaseMarkViewOwned() { return s_bmViewLockHeld; }

// ONE release per acquire: every end of the gesture funnels here — the move
// stream's release edge, a cancel (right-click/B/leg-meter/draw steal), and
// the CLICK that carries a release no move ever reported (P-LM-13).
void TH3BaseMarkViewRelease()
{
    if(!s_bmViewLockHeld) return;
    s_bmViewLockHeld = false;
    ChartViewLockRelease();
}

void TH3BaseMarkToggle()
{
    if(s_th3BaseMarkArmed) { TH3BaseMarkCancel("toggle"); return; }
    if(IsIndicatorHidden()) return;   // P-UI-160b: the F mute owns the chart — no base mark under it
    if(TH3SessionActive() || LegMeasureSessionActive()) return;   // clicks are owned; B waits its turn
    s_th3BaseMarkArmed = true;
    s_th3BaseMarkHas1  = false;
    s_bmDragDown = false; s_bmDragMoved = false;
    s_bmEditorWas = (ObjectFind(0, TH3_BASE_EDITOR) >= 0);
    s_bmPrevT = 0; s_bmPrevP = 0.0;
    Print("TH3: base mark armed - press-drag-release (or two clicks: edge 1, scroll, edge 2). Right-click cancels.");
}

void TH3BaseMarkCancel(const string why)
{
    s_th3BaseMarkArmed = false;
    s_th3BaseMarkHas1  = false;
    s_bmDragDown = false; s_bmDragMoved = false;
    TH3BaseMarkViewRelease();    // P-TH3-PB-LOCK: a cancel ends the drag's lock too
    ObjectDelete(0, TH3_BASE_MARK_1);
    // P-TH3-PB-DRAG: a cancelled drag leaves no ghost band -- a committed one
    // is re-projected around the panel value, a preview one is dropped.
    TH3BaseEditorSync();
    Print("TH3: base mark cancelled (", why, ")");
    ThrottledChartRedraw();
}

// The commit: two edges -> BASE PIPS (saved) -> editor band -> re-step.
void TH3BaseMarkCommit(const datetime t1, const double p1,
                       const datetime t2, const double p2)
{
    double pip = GetCachedPipSize();
    if(pip <= 0) pip = Point;
    double bpips = TH3BasePipsFromPrices(p1, p2, pip);
    if(bpips < 1.0) {
        Print("TH3: base mark ignored - edges less than 1 pip apart, click again.");
        return;   // stay armed on the SAME first edge
    }
    g_th3BaseRangePips = bpips;
    s_th3BaseMarkArmed = false;
    s_th3BaseMarkHas1  = false;
    s_bmDragDown = false; s_bmDragMoved = false;
    s_bmPrevT = 0; s_bmPrevP = 0.0;
    ObjectDelete(0, TH3_BASE_MARK_1);
    RuntimeSettingsSaveOverridesThrottled();   // OV_PBP now
    TH3BaseEditorShow(t1, p1, t2, p2);
    UpdateAllTH3Objects();   // re-steps every pattern (ends in a repaint)
    Print("TH3: base marked - ", DoubleToString(bpips, 1), " pips (BASE PIPS saved).");
}

// Edge 1, shared by the click fallback and the drag press: snap like a
// placed pivot (P-TH3-P6), pin, show the "1" tag.
void TH3BaseMarkPinEdge1(datetime ct, double cp)
{
    if(inpTH3AutoPivots) TH3PivotSnap(ct, cp);
    s_th3BaseMarkT1 = ct; s_th3BaseMarkP1 = cp;
    s_th3BaseMarkHas1 = true;
    if(!ObjectMove(0, TH3_BASE_MARK_1, 0, ct, cp)) {
        if(ObjectCreate(0, TH3_BASE_MARK_1, OBJ_TEXT, 0, ct, cp)) {
            ObjectSetString(0, TH3_BASE_MARK_1, OBJPROP_TEXT, "1");
            ObjectSetInteger(0, TH3_BASE_MARK_1, OBJPROP_COLOR, TH3SessionPointInk());
            ObjectSetInteger(0, TH3_BASE_MARK_1, OBJPROP_FONTSIZE, 10);
            ObjectSetInteger(0, TH3_BASE_MARK_1, OBJPROP_SELECTABLE, false);
        }
    }
    ThrottledChartRedraw();
}

//+------------------------------------------------------------------+
//| P-TH3-PB-DRAG (2026-09-22) -- PRESS-DRAG-RELEASE, MT4-NATIVE.    |
//| B arms; press pins edge 1, held moves stretch a live preview     |
//| band (the committed editor itself), release commits edge 2.      |
//| A motionless press/release emits no move (P-LM-13), so pure      |
//| clicks never reach this path and stay on TH3BaseMarkClick.       |
//+------------------------------------------------------------------+
void TH3BaseMarkDragPress(const int mx, const int my)
{
    int subWin; datetime ct; double cp;
    if(!ChartXYToTimePrice(0, mx, my, subWin, ct, cp)) return;
    if(subWin != 0) return;   // the panel is not a base edge
    TH3BaseMarkPinEdge1(ct, cp);
    s_bmDragDown = true; s_bmDragMoved = false;
    s_bmPrevT = ct; s_bmPrevP = cp;
    s_bmViewLockHeld = true; ChartViewLockAcquire();   // P-TH3-PB-LOCK: the drag owns scroll+ctx
}

void TH3BaseMarkDragMove(const int mx, const int my)
{
    int subWin; datetime ct; double cp;
    if(!ChartXYToTimePrice(0, mx, my, subWin, ct, cp)) return;
    if(subWin != 0) return;
    ChartViewLockAssert();   // P-BK-14: a third writer can flip the props mid-gesture
    s_bmDragMoved = true;
    if(ct == s_bmPrevT && cp == s_bmPrevP) return;   // dust gate: move only on change
    s_bmPrevT = ct; s_bmPrevP = cp;
    TH3BaseEditorShow(s_th3BaseMarkT1, s_th3BaseMarkP1, ct, cp);
    TH3BaseLadderRender();   // P-TH3-BAND-04: the ladder grows under the hand, not after the release
    ThrottledChartRedraw();
}

void TH3BaseMarkDragRelease(const int mx, const int my)
{
    s_bmDragDown = false;
    TH3BaseMarkViewRelease();    // P-TH3-PB-LOCK: button up, lock back — held or not
    if(!s_bmDragMoved) return;   // a click, not a drag: the CLICK channel owns it
    s_bmDragMoved = false;
    int subWin; datetime ct; double cp;
    if(!ChartXYToTimePrice(0, mx, my, subWin, ct, cp) || subWin != 0) return;
    if(inpTH3AutoPivots) TH3PivotSnap(ct, cp);
    TH3BaseMarkCommit(s_th3BaseMarkT1, s_th3BaseMarkP1, ct, cp);
}

void TH3BaseMarkClick(const int mx, const int my)
{
    int subWin; datetime ct; double cp;
    if(!ChartXYToTimePrice(0, mx, my, subWin, ct, cp)) return;
    // P-TH3-P6: an edge snaps exactly like a placed pivot, so the marked base
    // measures the same candles the detector read.
    if(!s_th3BaseMarkHas1) {
        TH3BaseMarkPinEdge1(ct, cp);
        return;
    }
    if(inpTH3AutoPivots) TH3PivotSnap(ct, cp);
    TH3BaseMarkCommit(s_th3BaseMarkT1, s_th3BaseMarkP1, ct, cp);
}

//+------------------------------------------------------------------+
//| P-TH3-PB-UI — THE EDITOR BAND: ONE OBJECT, NATIVE RESIZE.        |
//| The band visualises the ONE number (BASE PIPS) on the chart. Its |
//| anchors are native MT4: selecting it shows the terminal's own     |
//| squares, dragging one resizes, and OBJECT_DRAG recomputes the     |
//| number from the live anchors (writing everything EXCEPT the band  |
//| itself — writing a natively-dragged object cancels its drag, the  |
//| measured MT4 fact). Deleting the band = back to OFF (0). The      |
//| panel row re-projects the band around its own centre, so typing   |
//| never moves it somewhere else. Times are display only: only the   |
//| two PRICES feed the number.                                       |
//+------------------------------------------------------------------+
void TH3BaseEditorShow(const datetime t1, const double p1,
                       const datetime t2, const double p2)
{
    double top = MathMax(p1, p2), bot = MathMin(p1, p2);
    if(top - bot <= 0) return;
    // P-TH3-PERF-06: move-first — the write IS the existence test.
    if(!ObjectMove(0, TH3_BASE_EDITOR, 0, t1, top)) {
        if(!ObjectCreate(0, TH3_BASE_EDITOR, OBJ_RECTANGLE, 0, t1, top, t2, bot)) return;
        ObjectSetInteger(0, TH3_BASE_EDITOR, OBJPROP_COLOR, TH3InkForChart(inpTH3Color));
        ObjectSetInteger(0, TH3_BASE_EDITOR, OBJPROP_STYLE, STYLE_DOT);
        ObjectSetInteger(0, TH3_BASE_EDITOR, OBJPROP_WIDTH, 1);
        ObjectSetInteger(0, TH3_BASE_EDITOR, OBJPROP_FILL, false);
        ObjectSetInteger(0, TH3_BASE_EDITOR, OBJPROP_BACK, false);
        ObjectSetInteger(0, TH3_BASE_EDITOR, OBJPROP_SELECTABLE, true);
        ObjectSetString(0, TH3_BASE_EDITOR, OBJPROP_TOOLTIP, "TH3 base - drag an anchor to resize (BASE PIPS follows)");
        ObjectMove(0, TH3_BASE_EDITOR, 1, t2, bot);
    } else {
        ObjectMove(0, TH3_BASE_EDITOR, 1, t2, bot);
    }
}

// A typed (or restored) number -> band. Keeps the band's own times and
// centre, applies the new height around them; builds the band when missing.
void TH3BaseEditorSync()
{
    if(g_th3BaseRangePips <= 0) { ObjectDelete(0, TH3_BASE_EDITOR); TH3BaseLadderSweep(); return; }
    double pip = GetCachedPipSize();
    if(pip <= 0) pip = Point;
    double h = g_th3BaseRangePips * pip;
    if(h <= 0) return;
    datetime t1 = 0, t2 = 0;
    double center = 0;
    if(ObjectFind(0, TH3_BASE_EDITOR) >= 0) {
        t1 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 0);
        double a = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
        t2 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 1);
        double b = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
        if(t1 <= 0 || t2 <= 0 || a <= 0 || b <= 0) return;
        center = 0.5 * (a + b);
    } else {
        // No band yet: park it on the active pattern's D, else the last bars.
        TH3Pattern pat;
        if(g_activeABCDPattern != "" && TH3PatternStoreGet(g_activeABCDPattern, pat)
           && pat.C.time > 0 && pat.D.time > 0 && pat.D.price > 0) {
            t1 = pat.C.time; t2 = pat.D.time; center = pat.D.price;
        } else {
            int lastBar = MathMax(0, Bars(NULL, 0) - 1);
            t2 = iTime(NULL, 0, 0);
            t1 = iTime(NULL, 0, MathMin(10, lastBar));
            center = iClose(NULL, 0, 0);
            if(center <= 0) center = Bid;
        }
        if(t1 <= 0 || t2 <= 0 || center <= 0) return;
    }
    TH3BaseEditorShow(t1, center + 0.5 * h, t2, center - 0.5 * h);
    TH3BaseLadderRender();   // P-TH3-BAND-04: the typed/restored number re-steps the ladder too
}

// Native resize: read the LIVE anchors (never write the band here) and let
// the number follow once it moved half a pip — a drag then re-steps without
// stuttering on dust.
// P-TH3-PB-DRAG-LOCK (2026-09-22): the BAND's own anchor drag owns the
// view-lock too. MT4 fires CHARTEVENT_OBJECT_DRAG continuously while the
// user resizes the committed band, and the chart was panning under the
// hand because no owner held the lock — the press-drag path's
// `s_bmViewLockHeld` only covers the initial two-click / press-drag DRAW,
// not the resize. The lock is acquired on the FIRST drag event for the band
// and released on the next mouse-move with no button-down (a motionless
// release never emits MOUSE_MOVE — the P-BK-03 / P-LM-13 fact — so the
// release ride lives on CHARTEVENT_CLICK and the timer net too).
void TH3BaseEditorOnDrag()
{
    if(ObjectFind(0, TH3_BASE_EDITOR) < 0) return;
    if(!s_bandDragLockHeld)
    {
        s_bandDragLive = true;
        s_bandDragName = TH3_BASE_EDITOR;
        s_bandDragMs = GetTickCount();
        s_bandDragLockHeld = true;
        ChartViewLockAcquire();
    }
    else
    {
        ChartViewLockAssert();   // P-BK-14: a third writer can flip the props mid-drag
        s_bandDragMs = GetTickCount();
    }
    double a = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
    double b = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
    // P-TH3-BAND-04: the ladder follows the LIVE anchors, before the dust gate
    // below — a half-pip resize is still a resize, and the render reads the band
    // itself (its own memo keeps a still frame at zero writes).
    TH3BaseLadderRender();
    double pip = GetCachedPipSize();
    if(pip <= 0) pip = Point;
    double bpips = TH3BasePipsFromPrices(a, b, pip);
    if(bpips <= 0) return;
    if(MathAbs(bpips - g_th3BaseRangePips) < 0.5) return;   // dust
    g_th3BaseRangePips = bpips;
    RuntimeSettingsSaveOverridesThrottled();   // OV_PBP now
    UpdateAllTH3Objects();
}

// THE release path for the band-anchor drag's own view-lock. One funnel for
// every end of the gesture: the OBJECT_DRAG idle heartbeat (the 250 ms
// watchdog tick path), a CHARTEVENT_CLICK on the band (button-up with no
// trailing MOUSE_MOVE — P-BK-03), the band's own delete
// (TH3BaseEditorOnDelete clears the drag latch too), and the button-up
// channel inside CHARTEVENT_MOUSE_MOVE.
void TH3BaseBandDragViewRelease()
{
    if(!s_bandDragLockHeld) return;
    s_bandDragLockHeld = false;
    s_bandDragLive = false;
    s_bandDragName = "";
    ChartViewLockRelease();
}

// Lock-ownership accessor for ChartLockIntended (BiotakPanels.mqh). Named
// so the 250 ms reconcile sees the band's gesture the same way the
// press-drag's own view lock, the custom-price drag, the leg meter, and
// BaseKnot each name their own (P-TH3-PB-DRAG-LOCK, the P-LM-11 / P-BK-62
// rule).
bool TH3BaseBandDragViewOwned() { return s_bandDragLockHeld; }

// P-TH3-BAND-PRESS (2026-09-22) — DID THIS PRESS LAND ON THE BAND?
// Screen-pixel hit test off the band's LIVE anchors, in the same shape
// BaseKnotTool's box hit test uses (one read-only ChartTimePriceToXY pair per
// corner). The band is OBJ_RECTANGLE with FILL=false, so MT4 itself only grabs
// its OUTLINE — the corridor below mirrors that: a press inside the hollow
// middle belongs to the chart (it must keep panning), a press on the outline
// or within TH3_BAND_HIT px of it belongs to the band, and the view lock is
// taken at that edge — before MT4 has decided what the gesture is.
#define TH3_BAND_HIT 6   // px of corridor around the band's outline

bool TH3BaseBandPressHit(const int mx, const int my)
{
    if(ObjectFind(0, TH3_BASE_EDITOR) < 0) return false;
    datetime t1 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 0);
    datetime t2 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 1);
    double p1 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
    double p2 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
    if(t1 <= 0 || t2 <= 0 || p1 <= 0 || p2 <= 0) return false;
    int x1, y1, x2, y2;
    if(!ChartTimePriceToXY(0, 0, t1, p1, x1, y1)) return false;
    if(!ChartTimePriceToXY(0, 0, t2, p2, x2, y2)) return false;
    int left = MathMin(x1, x2), right = MathMax(x1, x2);
    int top  = MathMin(y1, y2), bot   = MathMax(y1, y2);
    bool inOuter = (mx >= left - TH3_BAND_HIT && mx <= right + TH3_BAND_HIT
                    && my >= top - TH3_BAND_HIT && my <= bot + TH3_BAND_HIT);
    if(!inOuter) return false;
    bool inInner = (mx >= left + TH3_BAND_HIT && mx <= right - TH3_BAND_HIT
                    && my >= top + TH3_BAND_HIT && my <= bot - TH3_BAND_HIT);
    return !inInner;   // the outline corridor only — the hollow middle is the chart's
}

// Deleting the band = back to OFF. Only when it is REALLY gone: the sync
// above is move-first (never delete-then-create), so a missing band here is
// the user's own Delete, not ours.
void TH3BaseEditorOnDelete()
{
    // P-TH3-PB-DRAG-LOCK: the band is gone, so any in-flight drag is too —
    // hand the view back the moment we see its absence, or the lock leaks
    // until the 250 ms reconcile runs.
    if(s_bandDragLockHeld) {
        s_bandDragLockHeld = false;
        s_bandDragLive = false;
        s_bandDragName = "";
        ChartViewLockRelease();
    }
    if(ObjectFind(0, TH3_BASE_EDITOR) >= 0) return;
    // P-TH3-BAND-04: the box is gone, so its ladder is too — one family, one
    // sweep (a ladder without its box is a surface with no seat).
    TH3BaseLadderSweep();
    if(g_th3BaseRangePips <= 0) return;
    g_th3BaseRangePips = 0.0;
    RuntimeSettingsSaveOverridesThrottled();
    UpdateAllTH3Objects();
    Print("TH3: base editor deleted - BASE PIPS back to OFF (pattern TF ATR).");
}

// Heartbeat net: a band-anchor drag that never emits a button-up MOUSE_MOVE
// (a stuck terminal, an off-chart release) keeps its lock until the next
// OBJECT_DRAG arrives — and if NONE arrives, the 250 ms tick path is the
// only thing that can heal it. Called from OnTimer (Full entry only).
void TH3BaseBandDragHeartbeat()
{
    if(!s_bandDragLockHeld) return;
    uint nowMs = GetTickCount();
    // 1.5 s of idle = dead drag. The custom-price and step-1 heals use the
    // same window (P-UI-98e / P-UI-98k precedent).
    if(nowMs - s_bandDragMs > 1500) {
        s_bandDragLockHeld = false;
        s_bandDragLive = false;
        s_bandDragName = "";
        ChartViewLockRelease();
    }
}

// P-TH3-DRAG-01: the marker drag's own heartbeat. The release edge is the
// first MOUSE_MOVE with no button, but a terminal that never sends one (an
// off-chart release) would leave the held name set and the marker unseated —
// so 1.5 s of complete silence re-seats it from the committed anchors. Every
// held move refreshes the stamp, so a slow careful drag can never trip it.
void TH3PointDragHeartbeat()
{
    if(g_th3DragPoint == "") return;
    if(GetTickCount() - g_th3DragMs <= 1500) return;
    string base = TH3FamilyBaseOf(g_th3DragPoint);
    g_th3DragPoint = "";
    g_th3DragMs = 0;
    TH3Pattern rp;
    if(base != "" && TH3PatternStoreGet(base, rp))
        DrawABCDPattern(base, rp.A.time, rp.A.price, rp.B.time, rp.B.price,
                        rp.C.time, rp.C.price, rp.D.time, rp.D.price);
}

#endif // TH3_TOOL_BAND_MQH
