// TH3Tool_Band.mqh - the base mark (B key) and the base editor band, by owner
// (P-SIZE-1500 split, 2026-11-15: exact lines 722-1133 of TH3Tool_C.mqh,
// byte-identical, zero renames). Included BEFORE TH3Tool_C, which drives both
// from OnABCDMouseEvent; TH3Tool_B leaves every name alone.
#ifndef TH3_TOOL_BAND_MQH
#define TH3_TOOL_BAND_MQH

// P-TH3-BAND-09 (2026-11-20): the OHLC magnet is this unit's own dependency —
// the include lives HERE so a harness that pulls TH3Tool_Band in through
// TH3Tool.mqh still compiles without knowing about the magnet (guarded, so the
// entry's own include above it costs nothing).
#include "MagnetSnap.mqh"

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

//+------------------------------------------------------------------+
//| P-TH3-BAND-09 (2026-11-20) — THE B BOX'S OHLC MAGNET.            |
//|                                                                  |
//| The report: an edge the hand lets go of must land on the candle   |
//| it was aimed at — that bar's own High, Low, Open or Close — and   |
//| the switch for it lives in the BOX'S OWN panel (TH3 Tool card,    |
//| row 10), OFF by default (2026-12-13; was ON). It is the SAME       |
//| magnet switch the knot's Shift-drag already reads (inpEnableMagnet)|
//| — one magnet, one reach, one switch, so no two surfaces disagree. |
//|                                                                  |
//| THREE FACTS SHAPE THIS CODE, and each one was a way to get it      |
//| wrong:                                                            |
//|                                                                  |
//| 1. WHICH EDGE MOVED IS A SNAPSHOT QUESTION. A native band drag    |
//|    publishes nothing until it is over, so the press edge (the     |
//|    MOUSE_MOVE stream, left button down) remembers the band's two  |
//|    prices BEFORE the terminal touches them; the release compares. |
//|    A whole-body move shifts BOTH anchors by the SAME delta and is |
//|    a MOVE, not a resize — snapping it would bend the height the   |
//|    hand never touched.                                            |
//| 2. THE RELEASE IS THE ONLY WRITE WINDOW. `CHARTEVENT_OBJECT_DRAG` |
//|    is the mouse-UP (P-TH3-BAND-07, measured), so writing the band |
//|    there cannot cancel a drag that is already finished. A write   |
//|    DURING the drag (the custom press-drag path) is safe for the   |
//|    opposite reason: that path owns the write itself.              |
//| 3. THE REACH IS PIXELS, NOT PIPS (MagnetSnap.mqh, P-BK-64). The   |
//|    hand aims at a wick it can SEE; a pip gate narrower than the   |
//|    eye never fires and a wider one jumps candles.                 |
//|                                                                  |
//| The card's switch says WHETHER; the shared MAGNET SENS (card 8)   |
//| says HOW FAR, converted by the one owner — two surfaces, one      |
//| number, so they can never disagree.                              |
//+------------------------------------------------------------------+

// A press remembered the band's anchors, so the release can name the edge the
// hand actually moved. Cleared by the settle itself (one press, one settle).
bool     s_bandPressSnap = false;
double   s_bandPressP1   = 0.0;   // anchor 0's price at that press
double   s_bandPressP2   = 0.0;   // anchor 1's price at that press

// Take the snapshot at the press EDGE (left button down, before the terminal
// has moved anything). A missing band answers "no snapshot" rather than zeros,
// so a press that never had a box cannot magnet anything later.
void TH3BaseBandPressSnapshot()
{
   if(ObjectFind(0, TH3_BASE_EDITOR) < 0) { s_bandPressSnap = false; return; }
   double p1 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
   double p2 = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
   s_bandPressSnap = (p1 > 0.0 && p2 > 0.0);
   s_bandPressP1 = p1;
   s_bandPressP2 = p2;
}

// THE REUSABLE EDGE SNAP — every door that places or moves a TH3 edge asks this
// one function (the base mark's two clicks, its press-drag, and the band's
// resize). Idempotent: a price already on an OHLC inside the reach comes back
// unchanged, so a caller may ask it as often as it likes.
double TH3BaseMagnetPrice(const datetime t, const double price)
{
   if(!inpEnableMagnet || t <= 0 || price <= 0.0) return price;
   double distPx = -1.0;
   int which = -1;
   double out = MagnetSnapPriceAt(t, price, g_magnetSensitivityPips,
                                  MAGNET_SNAP_OHLC, distPx, which);
   if(which < 0) return price;   // nothing in reach: the hand's own price stands
   // A price already ON an OHLC inside the reach is the answer, not a write:
   // the live drag asks this on every move, and a witness per event would be a
   // file line per mouse step (P-DRAW-126's cost, one layer down).
   if(out == price) return price;
   // ...and a witness is rate-bounded the way the ladder's own live line is
   // (P-TH3-BAND-07): a hand at ~100 events/s must not write 100 flushed lines.
   static uint s_magWitMs = 0;
   uint now = GetTickCount();
   if(s_magWitMs != 0 && now >= s_magWitMs && now - s_magWitMs < 500) return out;
   s_magWitMs = now;
   TH3BaseLadderWitness("[P-TH3-BAND-09] magnet which=" + IntegerToString(which) +
                        " px=" + DoubleToString(distPx, 1) +
                        " from=" + DoubleToString(price, GetCachedDigits()) +
                        " to=" + DoubleToString(out, GetCachedDigits()));
   return out;
}

// The BAND's own resize: name the moved edge from the press snapshot, snap THAT
// price, write the band back with its own times. Returns true when the magnet
// moved an anchor, so the caller can let the number follow even through its own
// half-pip dust gate.
bool TH3BaseBandMagnetSettle()
{
   if(!s_bandPressSnap) return false;   // no press was seen: the old behaviour stands
   s_bandPressSnap = false;
   if(!inpEnableMagnet) return false;       // the card's switch is the switch
   if(ObjectFind(0, TH3_BASE_EDITOR) < 0) return false;
   datetime t1 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 0);
   datetime t2 = (datetime)ObjectGetInteger(0, TH3_BASE_EDITOR, OBJPROP_TIME, 1);
   double a = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
   double b = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
   if(t1 <= 0 || t2 <= 0 || a <= 0.0 || b <= 0.0) return false;
   double pip = GetCachedPipSize();
   if(pip <= 0.0) pip = Point;
   double tol = 0.5 * pip;              // the same half-pip dust the number uses
   bool aMoved = (MathAbs(a - s_bandPressP1) > tol);
   bool bMoved = (MathAbs(b - s_bandPressP2) > tol);
   if(!aMoved && !bMoved) return false;                 // a click, or a drag that came home
   if(aMoved && bMoved)
   {
      double dA = a - s_bandPressP1;
      double dB = b - s_bandPressP2;
      if(MathAbs(dA - dB) <= tol) return false;         // the whole box moved: not a resize
      // an outline grab that bent the frame: the LARGER travel is the hand's edge
      if(MathAbs(dA) >= MathAbs(dB)) bMoved = false;
      else                           aMoved = false;
   }
   double distPx = -1.0;
   int which = -1;
   double snapped = 0.0;
   if(aMoved)
   {
      // anchor 0 always wears the TOP after TH3BaseEditorShow, and a corner drag
      // moves that corner's OWN time — so the bar asked is the corner's bar.
      snapped = MagnetSnapPriceAt(t1, a, g_magnetSensitivityPips,
                                  MAGNET_SNAP_OHLC, distPx, which);
      if(which < 0) return false;
      a = snapped;
   }
   else
   {
      snapped = MagnetSnapPriceAt(t2, b, g_magnetSensitivityPips,
                                  MAGNET_SNAP_OHLC, distPx, which);
      if(which < 0) return false;
      b = snapped;
   }
   double top = MathMax(a, b), bot = MathMin(a, b);
   // A snap may never collapse the box: two edges on one price is not a base.
   if(TH3BasePipsFromPrices(top, bot, pip) < 1.0) return false;
   TH3BaseEditorShow(t1, top, t2, bot);
   // READ-BACK, the DIAG-131 shape: the write is the claim, the OBJECT is the
   // proof — a snap that reports a price the box does not wear is the defect.
   double ra = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
   double rb = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
   int dg = GetCachedDigits();
   TH3BaseLadderWitness("[P-TH3-BAND-09] settle side=" + (aMoved ? "top" : "bot") +
                        " which=" + IntegerToString(which) +
                        " px=" + DoubleToString(distPx, 1) +
                        " to=" + DoubleToString(snapped, dg) +
                        " box=" + DoubleToString(TH3BasePipsFromPrices(ra, rb, pip), 1) + "p" +
                        " read=" + DoubleToString(ra, dg) + "/" + DoubleToString(rb, dg));
   return true;
}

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
    // P-TH3-BAND-09: BOTH edges are snapped by the one owner, and only here —
    // every door into a commit (the two clicks, the press-drag release) lands on
    // this line, so no door can behave differently from its twin.
    double m1 = TH3BaseMagnetPrice(t1, p1);
    double m2 = TH3BaseMagnetPrice(t2, p2);
    double bpips = TH3BasePipsFromPrices(m1, m2, pip);
    // A magnet may not destroy a base the hand DID draw: two edges on one candle
    // can both land on its Close, and refusing the commit would lose the mark
    // (Touch rule 4: degrade to the previous look, never to nothing).
    if(bpips < 1.0) { m1 = p1; m2 = p2; bpips = TH3BasePipsFromPrices(m1, m2, pip); }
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
    TH3BaseEditorShow(t1, m1, t2, m2);
    UpdateAllTH3Objects();   // re-steps every pattern (ends in a repaint)
    Print("TH3: base marked - ", DoubleToString(bpips, 1), " pips (BASE PIPS saved).");
}

// Edge 1, shared by the click fallback and the drag press: snap like a
// placed pivot (P-TH3-P6), pin, show the "1" tag.
void TH3BaseMarkPinEdge1(datetime ct, double cp)
{
    if(inpTH3AutoPivots) TH3PivotSnap(ct, cp);
    // P-TH3-BAND-09: the magnet is the LAST word, and it is idempotent — a pivot
    // snap already lands on a candle's own extreme, so this only ever moves an
    // edge the pivot rule did not claim.
    cp = TH3BaseMagnetPrice(ct, cp);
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
    // P-TH3-BAND-09: the preview band snaps LIVE. This path owns its own write
    // (no native drag to cancel), so the edge can land on the candle while the
    // hand still holds it — and the release settles on the same price.
    cp = TH3BaseMagnetPrice(ct, cp);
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
    // P-TH3-BAND-17 (MT4 port, 2026-12-12): NO SETTLE HERE. Measured on MT4
    // too: OBJECT_DRAG fires DURING the resize (the lock comment above), and
    // the settle writes the band via TH3BaseEditorShow - writing the object
    // the terminal is dragging cancels that drag, so the moved edge snapped
    // back to its press OHLC. TH3BaseBandDragSettleCommit runs the settle at
    // the release funnels instead, when the band is writable again.
    // P-TH3-BAND-04: the ladder follows the LIVE anchors, before the dust gate
    // below — a half-pip resize is still a resize, and the render reads the band
    // itself (its own memo keeps a still frame at zero writes).
    TH3BaseLadderRender();
    double pip = GetCachedPipSize();
    if(pip <= 0) pip = Point;
    double bpips = TH3BasePipsFromPrices(a, b, pip);
    if(bpips <= 0) return;
    // A magnet that moved an anchor OWES the number even through the dust gate:
    // the box now wears an OHLC the saved pips do not describe.
    if(MathAbs(bpips - g_th3BaseRangePips) < 0.5) return;   // dust (magnet number commits on release, BAND-17)
    g_th3BaseRangePips = bpips;
    RuntimeSettingsSaveOverridesThrottled();   // OV_PBP now
    UpdateAllTH3Objects();
}

// P-TH3-BAND-17 (MT4 port, 2026-12-12) — THE SETTLE RIDES THE RELEASE.
// Port of MT5 9a9d72c: runs the press-snapshot magnet settle (which writes
// the band, so it is only legal once the native drag is over) and commits
// its number: the settled anchors owe BASE PIPS + a re-step. No snapshot
// armed (no press edge on this gesture) = one compare and out. MT4 differs
// from the MT5 twin in one tail call: there is no SeedAnchors step here —
// TH3BaseLadderRender reads the band itself.
void TH3BaseBandDragSettleCommit()
{
    if(!s_bandPressSnap) return;
    if(!TH3BaseBandMagnetSettle()) return;   // consumes the snapshot either way
    if(ObjectFind(0, TH3_BASE_EDITOR) < 0) return;
    double a = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 0);
    double b = ObjectGetDouble(0, TH3_BASE_EDITOR, OBJPROP_PRICE, 1);
    double pip = GetCachedPipSize();
    if(pip <= 0) pip = Point;
    double bpips = TH3BasePipsFromPrices(a, b, pip);
    if(bpips <= 0) return;
    g_th3BaseRangePips = bpips;              // the magnet owes the number, dust or not
    RuntimeSettingsSaveOverridesThrottled();
    TH3BaseLadderRender();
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
    TH3BaseBandDragSettleCommit();   // P-TH3-BAND-17: settle on the release, never mid-drag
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
    s_bandPressSnap = false;   // P-TH3-BAND-17: no band, no settle owed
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
    // P-TH3-BAND-17: the settle net outlives the lock - if the button-up
    // branch already handed the view back, a quiet OBJECT_DRAG stream for
    // 1.5 s still owes the owed settle (writing the band is safe by then).
    if(!s_bandDragLockHeld)
    {
        if(s_bandPressSnap && GetTickCount() - s_bandDragMs > 1500)
            TH3BaseBandDragSettleCommit();
        return;
    }
    uint nowMs = GetTickCount();
    // 1.5 s of idle = dead drag. The custom-price and step-1 heals use the
    // same window (P-UI-98e / P-UI-98k precedent).
    if(nowMs - s_bandDragMs > 1500) {
        TH3BaseBandDragSettleCommit();   // P-TH3-BAND-17: the idle net is a release too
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
