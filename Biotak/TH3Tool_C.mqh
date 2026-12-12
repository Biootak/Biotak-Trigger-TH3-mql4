// TH3Tool_C.mqh - TH3Tool.mqh split 2026-09-29: exact lines 2799-4226, byte-identical, zero renames.
#ifndef TH3_TOOL_C_MQH
#define TH3_TOOL_C_MQH
// (The virtual selection and its Delete-key route retired with P-LM-17: the
// line is MT4-selectable again, so the terminal's own Delete answers it and
// the OBJECT_DELETE cascade sweeps the family.)
// P-LM-13 — the MOTIONLESS click's release. A press/release without movement
// emits NO MOUSE_MOVE at all (an MT4 fact the gesture layer already works
// around with its poll shadow — the same fact bit the draw session's edge
// detector). But the click STILL fires CHARTEVENT_CLICK on button-up, so THIS
// is where a still press ends. Without it the drag state stuck live forever:
// the view lock stayed held (the chart stopped scrolling), the plate hung, and
// the Delete key found no selection — the user's «چرا نمیشه حذفش کرد».
void LegMeasureClickFinalize()
{
    if(s_legDragMode == 0) return;
    if(s_legDragMoved) return;      // a real drag ends on its MOUSE_MOVE release
    LegMeasureDragEnd();            // a still press WAS a click: end it as one
}

// P-LM-20 (2026-09-21): the terminal's OWN selection event.
// A still click on a selectable line fires CHARTEVENT_OBJECT_CLICK — NOT a mouse
// move — so the selection CHANGES between two of our ride passes and the face
// assembled from pieces disagreed with itself: the line widened on the next pass
// while the discs still wore the resting rasters. The user saw the discs
// «به هم بریزن». This is the event that answers it: the terminal tells us WHICH
// object it selected, and the family is repainted atomically from the flag the
// terminal itself just wrote. A click on ANYTHING else deselects our line the
// same way, and this is the only path that sees THAT too (a click on empty chart
// fires the event with a name we do not own, and the line's flag clears).
// Returns true when the click was one of ours, so the router knows it is served.
bool LegMeasureOnObjectClick(const string objName)
{
    if(StringFind(objName, TH3_LEG_PREFIX) != 0) return false;
    int len = StringLen(objName);
    if(len < 6 || StringSubstr(objName, len - 5) != "_Line") return false;
    string base = StringSubstr(objName, 0, len - 5);
    LegMeasureSelectionRepaint(base);   // ONE pass: line + the three discs
    return true;
}

// THE EDIT OWNER — every MOUSE_MOVE the chart reports passes here (Full only).
// The button's edge detector is updated FIRST on EVERY event (a motionless
// click emits no MOUSE_MOVE on release, so a detector updated only on some
// paths misses the rise of the next press — P-LM-13). COST (P-PERF-02): with
// no drag live and the tool disarmed this is two bool tests; the hit-test runs
// on the PRESS EDGE only; and while a drag IS live the per-move pass rewrites
// the family it owns — that write IS the feature, and it is change-guarded, so
// a mouse event that moved nothing costs reads only.
bool LegMeasureEditMouse(const int mx, const int my, const string buttons)
{
    // P-LM-16b: the dots ride the chart in the pan's own event — BEFORE any
    // gate, because a drag-pan fires MOUSE_MOVE while no gesture of ours is
    // live (guarded writes: a still chart costs reads only)
    uint rideT0 = GetTickCount();
    LegMeasureRideChart();
    uint rideMs = GetTickCount() - rideT0;
    // P-TH3-LEG-01f: the ride's own cost per mouse event — O(legs) projections;
    // witnessed only when it hurts.
    if(rideMs >= 10)
        DrawStripDiagEmit(StringFormat("[LM] ride ms=%u legs=%d", rideMs, g_legCount));

    bool leftDown  = (StringFind(buttons, "1") >= 0);
    bool rightDown = (StringFind(buttons, "2") >= 0);
    bool pressed   = (leftDown && !s_legEditLeft);   // the rising edge, ONE detector
    s_legEditLeft  = leftDown;                       // ... updated on EVERY event

    // P-LM-13: a press while a gesture is still "live" means its release never
    // arrived (a motionless click emits no MOUSE_MOVE). Close it FIRST — the
    // new press must never be spent continuing a stale drag.
    if(s_legDragMode != 0 && pressed) LegMeasureDragEnd();

    // ── a drag is live: this event is ours, whatever else the chart is doing ──
    if(s_legDragMode != 0)
    {
        if(rightDown) { LegMeasureDragAbort(); return true; }
        if(!leftDown) { LegMeasureDragEnd();   return true; }   // release = final
        ChartViewLockAssert();         // P-BK-14: re-assert every step (P-UI-90)
        // P-TH3-LEG-01g: and the foreign leg's OWN hold rides the same event —
        // MOUSE_SCROLL/AUTOSCROLL re-forced on drift, so a third writer that
        // dropped the shared counter cannot leave the chart pannable mid-drag.
        if(LegMeasureForeign(s_legDragBase)) TH3LegViewHold();
        // P-LM-21: from the FIRST held move on, MT4's native drag has no claim on
        // this line. The terminal armed it at the press (the line is SELECTABLE,
        // P-LM-17) and moves the trendline on its own paint schedule, while the
        // three discs are separate bitmaps it knows nothing about — the line
        // slides out from under them and the family comes apart mid-drag
        // («دایره ها از خط جدا میشه»). Turning the flag off ONCE the gesture is a
        // drag cancels the armed drag, and the ink pass below is then the ONLY
        // writer of the line's anchors, so line and discs land together every
        // event. A STILL press never reaches here, so a click never borrows the
        // flag — the terminal's own selection (P-LM-20) answers it untouched.
        // P-COLD-18: the flag-off moved to the first-move block below (once
        // per carry) - per step it was one sync read for a parked flag.
        int subWin; datetime curT; double curP;
        if(ChartXYToTimePrice(0, mx, my, subWin, curT, curP))
        {
            if(!s_legDragMoved &&
               (MathAbs(mx - s_legPressX) > 2 || MathAbs(my - s_legPressY) > 2))
            {
                s_legDragMoved = true;   // pixels, not ticks: a still hand is a click
                LegMeasureDragSelectable(s_legDragBase, false);   // P-COLD-18: once per carry (was per step)
                // P-TH3-LEG-01f: the hold owns nothing but the ink — the
                // pattern's dependents leave HERE, on the first real move, in
                // ONE sweep; the release's one full pass brings them back at
                // the committed anchors. A press that never moved past the
                // threshold swept nothing and finishes nothing.
                if(LegMeasureForeign(s_legDragBase) && !TH3LegSweepOwns(s_legDragBase))
                    TH3LegDragBegin(s_legDragBase);
            }
            if(s_legDragMoved) LegMeasureDragApply(curT, curP);
        }
        return true;
    }

    // not ours while the draw session is armed (its press starts a NEW leg) or
    // while any other modal gesture holds the chart (P-UI-90)
    if(g_legSess.active)    return false;
    if(ChartViewLockHeld()) return false;
    // P-TH3-LEG-01c: the TH3 tool's own gestures own the press too — a TH3 leg
    // sits in this registry now, and without this gate a click meant to place
    // pivot A/B/C/D would be spent taking the leg instead (one hand, one owner).
    if(TH3SessionActive() || TH3BaseMarkArmed()) return false;

if(pressed)
     {
         string base; int mode;
         if(!LegMeasureHitTest(mx, my, base, mode))
             return false;                    // the press belongs to the chart
         //--- P-UI-144 (2026-10-02): THE HAND IS OURS TO GIVE — the same question the
         //--- path, the ray and the box ask (the arbiter owns it, GlobalVariables.mqh):
         //--- a drawing that is not already TAKEN cannot be taken. The leg carries its
         //--- endpoints AND its three handles, and taking it on the first touch is what
         //--- let a stroke of the terminal's own tool walk away with it. The first press
         //--- TAKES the leg (its plate and handles light up, no anchor moves); the second
         //--- carries it. DECIDED, not detected — three measurements closed that road.
         // P-TH3-LEG-01f (2026-11-15): a FOREIGN leg carries on the FIRST
         // press. P-UI-144's take exists so a measurement's plate can light
         // before the hand moves; a TH3 leg has no plate — its dependents are
         // swept by the drag itself — and the take press left the chart
         // UNLOCKED with the selectable line natively draggable under the
         // hand: the exact «چارت پشتش قفل نمیشه» report, plus a moved line
         // whose store/caption/ladder never followed. LM_ keeps two-press.
         if(!LegMeasureForeign(base) && !GestureTakeAllowed(base))
         {
            GestureTakeNote(base);
            LegMeasurePlateShow(base);
            // P-TH3-LEG-01c: a foreign leg has no plate to light — its own TH3
            // caption visit is the same «it heard the press» answer.
            if(LegMeasureForeign(base)) TH3InfoVisitArm();
            return true;
         }
         // the press is ours: snapshot what the press found, take the view, and
         // bring the readout along for the ride
         string ln = base + "_Line";
        s_legDragBase  = base;
        s_legDragMode  = mode;
        s_legDragMoved = false;
        Print("[LM] carry base=", base, " mode=", IntegerToString(mode), " why=", GestureTakeWhy());   // P-UI-144: the carry's own half of the proof
        s_legSnapT1 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 0);
        s_legSnapP1 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 0);
        s_legSnapT2 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 1);
        s_legSnapP2 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 1);
        int subWin;
        if(!ChartXYToTimePrice(0, mx, my, subWin, s_legPressT, s_legPressP))
        {
            s_legDragMode = 0; s_legDragBase = "";       // the cursor is off-chart
            return false;
        }
        s_legPressX = mx; s_legPressY = my;
        ChartViewLockAcquire();          // P-UI-90: the drag owns scroll + ctx
        // P-TH3-LEG-01g: the foreign leg holds the VIEW for the whole gesture,
        // not just the shared counter — auto-scroll is recorded and forced down
        // and both props are re-asserted on every held move (the box measure's
        // own recipe), so neither a tick nor another owner's release can slide
        // the chart under the hand.
        if(LegMeasureForeign(base)) TH3LegViewLock();
        // P-TH3-LEG-01f: the dependents' sweep moved OFF this press — it now
        // runs on the FIRST REAL MOVE (the drag branch below), so a still
        // click on a TH3 leg selects it for free instead of paying a
        // delete+rebuild of the whole pattern.
        DrawStripDiagEmit("[TH3-LEG] carry base=" + base + " lock=1");
        LegMeasurePlateShow(base);       // the readout rides the drag (and re-arms)
        return true;
    }
    return false;
}
// The preview's own teardown, in ONE place: the dashes leave here on every exit
// from the draw gesture (release, cancel, ESC). `_prev_Arrow` is a retired name
// (P-LM-12 swept the head) kept in the sweep so a preview mid-gesture from an
// older build cannot outlive this one.
void LegPreviewClear()
{
    ObjectDelete(0, "LM_prev_Line");
    ObjectDelete(0, "LM_prev_Arrow");   // retired name (P-LM-12)
}

// ── P-LM-04 / P-LM-06 / P-LM-12 — NORMALISE THE LEG-MEASURE NAMESPACE ──
// Every measurement on this chart is brought up to today's tool, once per attach,
// from what the chart itself carries: no stamp is kept anywhere, because the test
// IS the drawing.
//
// Two things happen, in this order, and neither of them moves a drawing:
//   1. INK (P-LM-06/11/12). The line is re-inked and re-owned SELECTABLE
//      (P-LM-17: the re-own lives in the refresh branch of LegMeasureInk, so a
//      line the non-selectable era drew reaches MT4's own gestures again) and
//      the handle rings are built at the anchors the line already holds; the
//      retired `_Dot` glyph and `_Arrow` head are swept. A family drawn before
//      any of these rules existed wears today's shape, and only this pass can tell.
//   2. THE BOX (P-LM-04). A family without a plate gets the readout recomputed and
//      the plate + its three lines built at the leg's own tip.
// It runs from OnInitHandler, beside the pattern restore and AFTER the ATR warmup:
// a TF whose history is not loaded yet yields no ATR, and a box built on a guessed
// one would carry that guess for the rest of its life (P-LM-07).
#define LEG_MIGRATE_MAX 64
// P-COLD-15: returns the DEFERRED count. A cold attach whose owner-TF
// history is unbuilt defers the untrusted families; the retry below (from
// RefreshKitOnBar, 2 s gated) re-runs the pass once ATR reads trusted -
// the pass is idempotent on already-normalised families.
static bool s_legUpgradePending = false;
static uint s_legUpgradeRetryMs = 0;
int LegMeasureUpgradeLegacy()
{
    // pass 1 — COLLECT FIRST, WRITE SECOND: the walk must not run while the family
    // it is walking is being created and deleted underneath it.
    string bases[LEG_MIGRATE_MAX];
    int n = 0;
    for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0 && n < LEG_MIGRATE_MAX; i--)
    {
        string nm = ObjectName(0, i, -1, -1);
        if(StringFind(nm, TH3_LEG_PREFIX) != 0) continue;
        int len = StringLen(nm);
        if(len < 6 || StringSubstr(nm, len - 5) != "_Line") continue;
        bases[n] = StringSubstr(nm, 0, len - 5);
        n++;
    }

    int boxed = 0, reinked = 0, deferred = 0;
    for(int i = 0; i < n; i++)
    {
        string ln = bases[i] + "_Line";
        datetime t1 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 0);
        double   p1 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 0);
        datetime t2 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 1);
        double   p2 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 1);
        if(t1 == 0 || t2 == 0) continue;   // not a two-anchor line: not ours to guess

        string txt[];
        color  accent;
        int    ownerTF = 0;
        bool   trusted = true;
        LegMeasureReadout(t1, p1, t2, p2, txt, accent, ownerTF, trusted);
        if(!trusted)
        {
            // the TF history is not loaded yet: a box printed now would carry a
            // guessed ATR for the rest of its life. Leave the family alone - the
            // next attach (history by then) normalises it.
            deferred++;
            continue;
        }
        if((color)ObjectGetInteger(0, ln, OBJPROP_COLOR) != accent) reinked++;

        // P-LM-11/12/14: the dot, the head and YESTERDAY'S ELLIPSE handles are
        // retired hardware — MT4 cannot re-type an object, so each goes before
        // today's baked-icon handle can be created at the same name.
        ObjectDelete(0, bases[i] + "_Dot");
        ObjectDelete(0, bases[i] + "_Arrow");
        if(ObjectFind(0, bases[i] + "_H1") >= 0 &&
           ObjectType(bases[i] + "_H1") != OBJ_BITMAP_LABEL)
            ObjectDelete(0, bases[i] + "_H1");
        if(ObjectFind(0, bases[i] + "_H2") >= 0 &&
           ObjectType(bases[i] + "_H2") != OBJ_BITMAP_LABEL)
            ObjectDelete(0, bases[i] + "_H2");
        if(ObjectFind(0, bases[i] + "_Mid") >= 0 &&
           ObjectType(bases[i] + "_Mid") != OBJ_BITMAP_LABEL)
            ObjectDelete(0, bases[i] + "_Mid");
        LegMeasureInk(bases[i], t1, p1, t2, p2, accent, true);
        LegMeasureTrack(bases[i], txt, accent);

        if(ObjectFind(0, bases[i] + "_Box") >= 0) continue;   // its box is already today's

        // MT4 ties equal ZORDER by CREATION ORDER, and a legacy label is older
        // than the plate this pass is about to create — left in place, the plate
        // would be painted OVER its own ink. So the readout's three lines are
        // dropped and rebuilt with the plate: they are our own text, and every
        // character of it is being recomputed here anyway.
        ObjectDelete(0, bases[i] + "_Info");
        ObjectDelete(0, bases[i] + "_Info2");
        ObjectDelete(0, bases[i] + "_Info3");

        // P-LM-09: the plate is placed (and its 4 s started) by the SAME owner the click
        // uses, from the two anchors this pass already read — the tip alone is no longer
        // enough to place it, because the plate continues the LINE.
        if(LegMeasureBoxFromAnchors(bases[i], t1, p1, t2, p2, true))
            boxed++;
    }

    // ONE summary line per attach instead of one per measurement: the previous
    // spelling logged every family every attach, which is noise on a chart that is
    // already normalised (and the reason a stale count is easy to misread).
    if(boxed > 0 || reinked > 0)
        Print("TH3: leg measures normalised (P-LM-04/06): boxed=", boxed,
              " re-inked=", reinked);
    if(deferred > 0)
    {
        s_legUpgradePending = true;   // P-COLD-15: retry from the kit pump
        Print("TH3: leg measure normalise deferred, no ATR yet (P-LM-07): ", deferred);
    }
    return deferred;
}

// P-COLD-15: the deferred pass's retry. One bool test while nothing is
// owed; otherwise at most one re-walk per 2 s until every family reads
// trusted (or forever on a dead series - the walk is the attach pass).
void LegMeasureUpgradeRetry()
{
    if(!s_legUpgradePending) return;
    uint now = GetTickCount();
    if(s_legUpgradeRetryMs != 0 && now - s_legUpgradeRetryMs < 2000) return;
    s_legUpgradeRetryMs = now;
    if(LegMeasureUpgradeLegacy() <= 0) s_legUpgradePending = false;
}

bool LegMeasureSessionActive() { return g_legSess.active; }

// P-LM-11: the view-lock WATCHDOG must see this tool's two gestures — the armed
// draw session and a live edit drag — as OWNERSHIP, or `ChartScrollReconcile`
// (OnTimer, every 250 ms) reads their lock as a leak, hard-releases it MID-DRAG,
// and the chart pans under the hand (the user's «موقع کشیدن صفحه اسکرول میشه
// نمیزاره درست کشیده بشه»). The exact blind spot P-BK-62 was for BaseKnot: the
// lock exists, the intent list simply did not name its owner.
bool LegMeasureViewOwned() { return g_legSess.active || (s_legDragMode != 0); }

// P-TH3-PB-OFF (2026-09-21): TH3BaseViewOwned retired with the stage-5 base
// drag — the base is hand-typed, so no gesture of it can hold the view.
// Its BiotakPanels.mqh term in ChartLockIntended is retired with it.

void LegMeasureToggle()
{
    if(g_legSess.active) {
        g_legSess.active = false;
        g_legSess.step   = 0;
        s_legLastLeft    = false;
        LegPreviewClear();        // P-LM-10: the dashes and the preview head together
        ChartViewLockRelease();   // P-UI-90: release the shared scroll/ctx lock
} else {
         // P-UI-160b (2026-10-16): the F mute owns the chart — no NEW draw under
         // it. (An ACTIVE session never reaches here: the hide pass cancels it
         // in the same event that sets the state.)
         if(IsIndicatorHidden()) return;
         GestureTakeRelease();   // P-UI-144: a NEW leg is never gated by the last one
         g_legSess.active = true;
        g_legSess.step   = 0;
        s_legLastLeft    = false;
        // P-TH3-PB-UI: one gesture at a time — the leg takes the clicks.
        if(s_th3BaseMarkArmed) TH3BaseMarkCancel("leg meter");
        ChartViewLockAcquire();   // P-UI-90: take the shared scroll/ctx lock
    }
}

// ── P-LM-08 — DELETING ONE MEASUREMENT (and its box with it) ──────────
// P-LM-17 made the LINE selectable again, so the terminal's OWN gestures are
// back: right-click → Delete, select + keyboard Delete, and the object list
// (Ctrl+B). Every one of them deletes the LINE and fires
// CHARTEVENT_OBJECT_DELETE, and the rest of the family (the two direction
// icons, the mid handle, the plate and its three lines) is removed with it
// here — which is what stops the box from being left behind as a ghost.
void LegMeasureDelete(const string base)
{
    ObjectDelete(0, base + "_Line");
    ObjectDelete(0, base + "_H1");       // P-LM-11: the ring at the start
    ObjectDelete(0, base + "_H2");       // ... and at the tip
    ObjectDelete(0, base + "_Mid");      // ... and the mid handle
    ObjectDelete(0, base + "_Dot");      // retired names, swept for a deferred
    ObjectDelete(0, base + "_Arrow");    // migration (P-LM-11/12)
    LegInfoBoxDelete(base);           // P-LM-09: the plate's four objects have ONE owner
    for(int i = 0; i < g_legCount; i++)
    {
        if(g_legBase[i] != base) continue;
        LegMeasureForget(i);          // the follower must stop looking for it
        break;
    }
    LegMeasureSelShadowForget(base);  // P-LM-20: its painted state goes with it
    if(s_legDragBase == base) { s_legDragBase = ""; s_legDragMode = 0; }   // no ghost drag
    CalcAnchorForget(base);           // P-ANCHOR-LAST: deleting the owner returns the chart to live
    Print("TH3: leg measure deleted (P-LM-08): ", base);
    ThrottledChartRedraw();
}

// The terminal reports the deletion of a leg's line (the object list is the one
// native path left). Returns true when it was ours.
bool LegMeasureOnObjectDelete(const string objName)
{
    // P-UI-21's own window, asked through the same two questions the main delete
    // handler asks: our bulk wipes (a removal, a rebuild) fire these events too, and
    // a cascade there would print one line per measurement into a teardown log.
    if(g_suppressDeleteEvents || TickDeadlinePending(g_suppressDeleteEventsUntilMs)) return false;
    if(StringFind(objName, TH3_LEG_PREFIX) != 0) return false;
    int len = StringLen(objName);
    if(len >= 5 && StringSubstr(objName, len - 4) == "_Box")   // P-TH3-DEL4: the box deletes too
    {
        int idx = LegMeasureIndex(StringSubstr(objName, 0, len - 4));
        if(idx < 0 || !g_legPlateUp[idx]) return true;   // our own teardown / expiry echo
        LegMeasurePlateHide(idx); ThrottledChartRedraw(); return true;
    }
    // ONLY the line cascades: the terminal reports every object WE remove as one of
    // these events too, so a `_Box`/`_Info` member must never re-enter the delete.
    if(len < 6 || StringSubstr(objName, len - 5) != "_Line") return false;
    LegMeasureDelete(StringSubstr(objName, 0, len - 5));
    return true;
}

// ── P-LM-07 — THE ATR MEMO (no re-reading a number that did not move) ───
// The readout wants FOUR ATRs: H1, H4, D1 and the owner TF. ATR(14) on a
// COMPLETED bar changes only when that timeframe's own bar count changes, so the
// answer is memoised per TF for the life of its bar: the first measurement pays
// for the reads and every later one — including the whole attach-time migration —
// is a struct read of a value already computed. A chart carrying twenty
// measurements therefore never pays twenty times for three numbers that did not
// move. A TF with no history yet is NOT memoised: it answers 0, the caller treats
// that as "not a reading" (see `trusted` below), and the next pass tries again.
// ── P-LM-19 — THE ATR IS THE LABELS' OWN COMPOSITE, not a second opinion ──
// The user: «برای ATR محاسبه لگ‌ها از همون ATRهای ترکیبی که استفاده کردیم و در
// لیبل‌ها هست استفاده بشه و از چیز جدیدی استفاده نشه». The readout's four ATRs
// were a plain Wilder iATR(14) — a DIFFERENT volatility ruler from the one the
// strip, the knots and the trade-plan labels all read (`CalculateWeightedATR`, the
// Trex SMA composite: weights 1/1/2/3/5/8 over periods 5/10/21/66/132/264, P-ATR-02).
// Two rulers in one tool is how a leg reads 268% of "ATR" in the box while the
// label on the same chart reports a different ATR for the same TF.
//
// ── P-LM-25 (2026-10-16) — THE LEG'S OWN TIME, NOT THE CHART'S NOW ────
// The user: «این لگ ها که اندازه میزنم باید محاسبات atr همون زمان باشه یعنی لایو
// گذشته» — the box for a HISTORICAL leg printed TODAY's ATR (MEASURED: H1 143 /
// H4 327 / D1 999 equalled the live strip row while the leg sat at 12:00–12:53,
// and the reference box at 00:51 printed 137/309/962). Every read below now names
// the bar it is read at: the anchor is the LATER of the leg's two times (the bar
// its story ended on — BaseKnot's own storyT rule, P-BK-79), so a finished leg
// freezes the numbers it was measured with and a live drag reads the bar its tip
// is on. `LegReadAnchor` is the ONE owner of that rule — the readout and its
// witness both ask it, so box and witness can never disagree about the anchor.
//
// COST — the LEAST the question allows. The read goes through the AS-OF sibling
// `CalculateWeightedATRAt` (P-BK-79, ATR_A.mqh): one full composite per (TF, bar)
// ever asked, and every repeat is an `iBarShift` plus a 48-row cache scan — the
// live path is untouched (its 10-row TTL cache is deliberately NOT fed anchors).
// A drag pays a composite only when the hand crosses a bar — one per TF the
// readout asks (the three reference TFs plus each owner-walk step); a still frame
// pays the scan alone. A TF whose history does not reach the anchor answers 0,
// which `LegMeasureReadout` treats as "not a reading" (`trusted`), and the next
// pass tries again.
datetime LegReadAnchor(const datetime t1, const datetime t2)
{
    return (t1 > t2) ? t1 : t2;    // the bar the leg's story ended on
}
double LegAtr14(const int tf, const datetime anchor)
{
    double a = CalculateWeightedATRAt(CompatTF(tf), anchor);
    if(a <= 0.0 || a == EMPTY_VALUE) return 0.0;   // no history at this TF/bar: not a reading
    return a;
}

// ── P-LM-22 (2026-09-21) — THE LEG'S OWN TIMEFRAME: the 240-360% band ─
// The course's own ruler for "which TF does this leg belong to" (PDF pp. 74,
// 106): a leg IS three ATRs of its own TF — the readout's line 1 already
// prints the leg as a share of H1/H4/D1, and the owner is the TF that reads
// 240%..360%. `trusted` is in/out and only ever CLEARS: a TF with no history
// yet cannot be judged, so the walk stops on the last judged TF and the
// readout's contract is unchanged (a readout built on a guessed 1.0 is still
// a lie the migration refuses to write).
#define TH3_LEG_TF_LO   2.40
#define TH3_LEG_TF_HI   3.60
#define TH3_LEG_TF_MID  3.00
int TH3LegOwnerTF(const double legSize, const datetime anchor, bool &trusted)
{
    int start = Period();
    if(start <= 0) start = 60;
    if(legSize <= 0) return start;   // degenerate leg: no band to judge
    int tf = start;
    int visited[8]; ArrayInitialize(visited, 0); int nVis = 0;   // 0 never
    // equals a chain step: only slots below nVis are ever read
    int bestTF = start; double bestErr = -1.0;
    for(int w = 0; w < 8; w++)
    {
        double a = LegAtr14(tf, anchor);  // P-LM-25: the labels' composite, at the leg's bar
        if(a <= 0) { trusted = false; break; }
        double r = legSize / a;
        double err = MathAbs(r - TH3_LEG_TF_MID);
        if(bestErr < 0 || err < bestErr) { bestErr = err; bestTF = tf; }
        if(r >= TH3_LEG_TF_LO && r <= TH3_LEG_TF_HI) return tf;
        // outside the band the reading names the direction itself: above it
        // the leg belongs higher, below it lower — one chain step at a time
        int nxt = (r > TH3_LEG_TF_HI) ? TH3FractalStepTF(tf, 1)
                                      : TH3FractalStepTF(tf, -1);
        if(nxt == tf) break;              // chain end: keep the bracket
        bool seen = false;
        for(int v = 0; v < nVis; v++) if(visited[v] == nxt) { seen = true; break; }
        if(seen) break;                   // straddle oscillates: keep the best
        if(nVis < 8) { visited[nVis] = tf; nVis++; }
        tf = nxt;
    }
    return bestTF;
}

// ── THE READOUT ITSELF — ONE owner (P-LM-03) ────────────────────────
// The box's three lines and the leg's own ink, from nothing but the leg's two
// anchors. A fresh measurement (LegMeasureDraw) and one drawn by an OLDER build
// (LegMeasureUpgradeLegacy) both come through here, so the two can never print
// two different readings of the same leg.
//   Line 1: H1: 589% | H4: 268% | D1: 95%     the leg as a share of that TF's ATR
//   Line 2: H1: 208  | H4: 388  | D1: 1899    ... and that ATR itself, in pips
//   Line 3: TF H4 | ATR 387.7 | Leg 268%       the owner TF and its own pair
// Line 3's Leg is the course's own verdict: in the normal case it reads
// 240%..360% (P-LM-22), checkable against line 1's columns — the TF whose
// column sits in that band is the TF line 3 names.
// P-LM-19/P-LM-25: every ATR here is the SAME composite the trade-plan labels
// read, now read AT THE LEG'S OWN BAR (`CalculateWeightedATRAt` via `LegAtr14`):
// one ruler AND one anchor for the box and the labels' own leg read.
// `trusted` says whether EVERY ATR it used was real: a readout built on a guessed
// 1.0 is a lie, and the migration (which runs at attach, when history may not be
// loaded yet) refuses to write one.
void LegMeasureReadout(const datetime t1, const double p1,
                       const datetime t2, const double p2,
                       string &txt[], color &accent, int &ownerTF, bool &trusted,
                       const datetime atTime = 0)
{
    double pip = GetCachedPipSize();
    if(pip <= 0) pip = Point;
    double legSize = MathAbs(p2 - p1);
    trusted = true;
    // P-LM-25: the bar the leg's story ended on — every ATR below is read THERE.
    // P-TH3-LEG-01f: a caller may name that bar instead (the chart's LAST OBJECT
    // anchor), which is how the TH3 caption reads its numbers at the time the
    // ATR card is anchored to.
    datetime anchor = (atTime > 0) ? atTime : LegReadAnchor(t1, t2);

    // the three reference TFs (H1=60, H4=240, D1=1440) whatever the CHART's TF
    // is: these three columns ARE the box's layout
    int    refTFs[3];  refTFs[0]=60; refTFs[1]=240; refTFs[2]=1440;
    double atrRef[3];  atrRef[0]=1;  atrRef[1]=1;   atrRef[2]=1;
    double pctRef[3];  pctRef[0]=0;  pctRef[1]=0;   pctRef[2]=0;
    double pipRef[3];  pipRef[0]=0;  pipRef[1]=0;   pipRef[2]=0;
    for(int i = 0; i < 3; i++) {
        double a = LegAtr14(refTFs[i], anchor);  // P-LM-25: as-of (anchor cache)
        if(a > 0) atrRef[i] = a;
        else      trusted  = false;          // no history for this TF: not a reading
        pctRef[i] = legSize / atrRef[i] * 100.0;
        pipRef[i] = atrRef[i] / pip;
    }

    // P-LM-22: the owner TF is WALKED by size, not counted by bars. The old
    // rule (TH3ClosedOwnerTF's bar count — the closed step's grid gate,
    // P-TH3-STEP-08/10) could badge a slow small leg D1 while line 1 read it
    // at 140% of H4; the box contradicted itself in its own three lines.
    ownerTF = TH3LegOwnerTF(legSize, anchor, trusted);
    double atrOwner = LegAtr14(ownerTF, anchor);   // P-LM-25: same bar as line 1
    if(atrOwner <= 0) { atrOwner = 1; trusted = false; }

    // P-LM-17: the ink is the leg's OWN DIRECTION, automatically — the price at
    // the later bar above the earlier bar's is an up leg (green), below is a
    // down leg (red). ONE owner (P-LM-03): the line, the icons and the readout
    // all wear this answer, and the migration asks the same function.
    accent = LegInkFor(t1, p1, t2, p2);   // P-TH3-LEG-02: the shared time-ordered rule

    ArrayResize(txt, LEG_INFO_LINES);
    txt[0] = StringFormat("H1: %d%% | H4: %d%% | D1: %d%%",
                          (int)MathRound(pctRef[0]),
                          (int)MathRound(pctRef[1]),
                          (int)MathRound(pctRef[2]));
    txt[1] = StringFormat("H1: %d | H4: %d | D1: %d",
                          (int)MathRound(pipRef[0]),
                          (int)MathRound(pipRef[1]),
                          (int)MathRound(pipRef[2]));
    txt[2] = StringFormat("TF %s | ATR %.1f | Leg %d%%",
                          TH3TfName(ownerTF),
                          atrOwner / pip,
                          (int)MathRound(legSize / atrOwner * 100.0));
}

// ── P-LM-25 — THE WITNESS OF THE AS-OF READ (commit paths only) ─────────
// The number a user reports as wrong must be readable from the FLUSHED diag file
// beside the bar it was read at: the box can show the numbers, only this line
// shows the ANCHOR they came from. Called on the two COMMIT paths (a fresh draw,
// a drag's release) and nowhere else — the drag's per-move pass calls the readout
// on every held move, and a flushed line per move would put a file write in the
// mouse stream (contract §5). The channel is `DrawStripDiagEmit` (DrawStrip_Base,
// flushed + share-read, P-LOG-3); every unit that carries TH3Tool also carries
// DrawStrip later in the same file, which MQL4 resolves by name (P-WARN-46).
void LegReadWitness(const string src, const datetime t1, const datetime t2,
                    string &txt[], const int ownerTF, const bool trusted)
{
    DrawStripDiagEmit(StringFormat("[P-LM-25] %s anchor=%s owner=%s trusted=%d | %s | %s | %s",
                                   src,
                                   TimeToString(LegReadAnchor(t1, t2), TIME_DATE | TIME_MINUTES),
                                   TH3TfName(ownerTF), (trusted ? 1 : 0),
                                   txt[0], txt[1], txt[2]));
}

// Draw the finished trendline + info box for one leg measurement.
// ts   = unique timestamp string for object names
// Returns the object base name ("LM_<ts>")
string LegMeasureDraw(datetime t1, double p1, datetime t2, double p2)
{
    // P-LM-01b: the base carries a tick stamp as well as the second, so two
    // measurements drawn inside one second are two measurements, not one box
    // that silently jumps from the older leg to the newer one.
    string base = TH3_LEG_PREFIX + IntegerToString((int)TimeCurrent()) +
                  "_" + IntegerToString((int)(GetTickCount() % 100000));

    // P-LM-03: the readout has ONE owner — the line, the arrow and the box all
    // wear the answer it gives (and the retired-style migration asks the same
    // function, so two generations of the tool can never print two readings of
    // one leg).
    string legTxt[];
    color  lnCol;
    int    ownerTF = 0;
    bool   trusted = true;      // a live chart has the history: the box is printed as read
    LegMeasureReadout(t1, p1, t2, p2, legTxt, lnCol, ownerTF, trusted);
    LegReadWitness("draw", t1, t2, legTxt, ownerTF, trusted);   // P-LM-25: the anchor, flushed
    // ── the leg's ink: line + start dot + the head that points ALONG it (P-LM-05) ──
    LegMeasureInk(base, t1, p1, t2, p2, lnCol, true);

    // ── The box — the reference's 3-line readout (P-LM-01); the text itself has
    //    its ONE owner in LegMeasureReadout above.
    LegMeasureTrack(base, legTxt, lnCol);   // the follower's cache holds the TEXT...
    LegMeasurePlateShow(base);              // ...and the plate owner places it (P-LM-09)
    // P-TH3-PB-OFF (2026-09-21): the finished leg is a measurement only — the
    // old coupling that stored it on the active pattern as pivotBaseTop/Bottom
    // and re-drew the ladder is retired with the drawn base.
    CalcAnchorRemember(LegReadAnchor(t1, t2), base);   // P-ANCHOR-LAST: newest committed leg owns the read
    return base;
}
// Handle MOUSE_MOVE during LegMeasure session.
// sparam carries button flags: "1"=left held, "2"=right held (same encoding TH3Session uses).
// Returns true when a completed draw happened (release after drag).
bool LegMeasureMouseMove(int mx, int my, const string buttons)
{
    if(!g_legSess.active) return false;

    bool leftDown  = (StringFind(buttons, "1") >= 0);
    bool rightDown = (StringFind(buttons, "2") >= 0);

    // Right button → cancel
    if(rightDown) {
        LegMeasureToggle();
        return false;
    }

    int    subWin;
    datetime curT; double curP;
    if(!ChartXYToTimePrice(0, mx, my, subWin, curT, curP)) return false;

    // ── press edge: start drag ──
    if(leftDown && !s_legLastLeft) {
        s_legLastLeft    = true;
        g_legSess.t1     = curT;
        g_legSess.p1     = curP;
        g_legSess.step   = 1;
        return false;
    }

    // ── hold: update preview trendline ──
    // P-BK-14: re-assert the chart lock every step — a panel close or modal
    // card during the drag can flip CHART_MOUSE_SCROLL back on.
    if(leftDown && s_legLastLeft && g_legSess.step == 1) {
        ChartViewLockAssert();   // keep scroll+ctx off while button is down
        // P-UI-97's rule, one tool over: the preview wears the ink the committed
        // measurement will keep (P-LM-06). P-LM-19 (2026-09-21): that ink is the
        // DIRECTION the drag is heading right now — the preview answers «سبز یا
        // قرمز؟» before the release, from the same two prices the committed leg
        // will hold, so what the hand is drawing is what the eye is reading.
        color preCol = LegInkFor(g_legSess.t1, g_legSess.p1, curT, curP);   // P-TH3-LEG-02: preview wears the commit's own rule
        // P-EXT-03 (2026-12-10): THE PREVIEW'S NAME IS FIXED AND OUTSIDE EVERY
        // PREFIX, so `ObjectFind` answers for the WHOLE CHART. A second indicator
        // that happens to own a `LM_prev_Line` (the name is generic enough that a
        // leg-measure tool of someone else's can) was found here, and the branch
        // below then MOVED their line on every mouse-move of our drag - we edited a
        // foreign object and never created one. The type is the ownership proof we
        // have: ours is always OBJ_TREND. Anything else is not ours to touch.
        bool preForeign = (ObjectFind(0, "LM_prev_Line") >= 0 &&
                           (ENUM_OBJECT)ObjectGetInteger(0, "LM_prev_Line", OBJPROP_TYPE) != OBJ_TREND);
        if(ObjectFind(0, "LM_prev_Line") < 0 || preForeign) {
            if(ObjectCreate(0, "LM_prev_Line", OBJ_TREND, 0,
                            g_legSess.t1, g_legSess.p1, curT, curP)) {
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_COLOR,     preCol);
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_STYLE,     STYLE_DASH);
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_WIDTH,     1);
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_RAY_LEFT,  false);
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_RAY_RIGHT, false);
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_SELECTABLE,false);
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_BACK,      false);
            }
        } else {
            ObjectMove(0, "LM_prev_Line", 0, g_legSess.t1, g_legSess.p1);
            ObjectMove(0, "LM_prev_Line", 1, curT, curP);
            if((color)ObjectGetInteger(0,"LM_prev_Line",OBJPROP_COLOR) != preCol)
                ObjectSetInteger(0, "LM_prev_Line", OBJPROP_COLOR, preCol);
        }
        // P-LM-12: the preview is the dashed line and NOTHING else — the head
        // it used to wear was retired with the committed drawing's own head.
        return false;
    }

    // ── release edge: finalise ──
    if(!leftDown && s_legLastLeft && g_legSess.step == 1) {
        s_legLastLeft  = false;
        LegPreviewClear();        // P-LM-10: the dashes and the preview head together

        // Only draw if the user actually dragged (min 3 bars or 1 pip distance)
        double pip = GetCachedPipSize();
        if(pip <= 0) pip = Point;
        if(MathAbs(curP - g_legSess.p1) < pip && curT == g_legSess.t1) {
            // Too small — stay armed, let user try again
            g_legSess.step = 0;
            return false;
        }

        LegMeasureDraw(g_legSess.t1, g_legSess.p1, curT, curP);
        g_legSess.active = false;
        g_legSess.step   = 0;
        ChartViewLockRelease();   // P-UI-90: give scroll back on completion
        return true;
    }

    s_legLastLeft = leftDown;
    return false;
}

//+------------------------------------------------------------------+
//| Complete a drawing session: auto-select frequency, draw the      |
//| pattern, register the model, clean up preview objects.           |
//+------------------------------------------------------------------+
void TH3CompletePattern()
{
    datetime tA, tB, tC, tD;
    double pA, pB, pC, pD;
    // P-TH3-STEP-22: LEG = one impulse, two clicks — A=B=C collapse on start, D=end.
    if(inpTH3DrawingMode == TH3_MODE_LEG) {
        if(!TH3SessionGetPoint(0, tA, pA) || !TH3SessionGetPoint(1, tD, pD)) { ChartViewLockRelease(); return; }   // P-TH3-VLOCK
        // P-TH3-LEG-TIP: the ladder starts at the tip (the later-in-time click),
        // never at whichever end was clicked second. A=B=C is the move's start.
        {
            datetime te, tt; double pe, pt;
            TH3LegOrderedAnchors(tA, pA, tD, pD, te, pe, tt, pt);
            tA = te; pA = pe; tD = tt; pD = pt;
        }
        tB = tA; pB = pA; tC = tA; pC = pA;
    } else if(!TH3SessionGetPoint(0, tA, pA) || !TH3SessionGetPoint(1, tB, pB) ||
              !TH3SessionGetPoint(2, tC, pC) || !TH3SessionGetPoint(3, tD, pD)) { ChartViewLockRelease(); return; }   // P-TH3-VLOCK

    // P-TH3-FREQ-OFF (2026-11-14): the 3-wave auto-search is DORMANT. The
    // Quantum Gear engine (TH3Pivots_B) owns the step now; a searched
    // percentage used to overwrite g_th3FreqOverride AND every stored
    // pattern's GV on each completion. Kept for dataset history — re-enable
    // by uncommenting.
    // FrequencySearchResult searchResults[];
    // WaveAnalysis waves;
    // double consolidationFactor;
    // int resultCount = FindOptimalFrequencyForABCD_WithLearningData(
    //     tA, pA, tB, pB, tC, pC, tD, pD,
    //     searchResults, waves, consolidationFactor, 5.0);
    // if(resultCount > 0) {
    //     g_th3FreqOverride = searchResults[0].frequency;
    //     g_th3FreqIndex = searchResults[0].frequencyIndex;
    //     string chartIdStr = GetCachedChartIdStr();
    //     GlobalVariableSet("Biotak_TH3Freq_" + chartIdStr, g_th3FreqOverride);
    //     GlobalVariableSet("Biotak_TH3FreqIdx_" + chartIdStr, g_th3FreqIndex);
    // }

    // P-TH3-STEP-22: legs keep ABCD_Pattern_ — the sweeps match that prefix.
    string patternName = TH3_PATTERN_PREFIX + IntegerToString((long)GetTickCount());
    // P-TH3-D4: active FIRST, draw second. DrawABCDPattern gates the base
    // overlay on mpActive, so drawing before SetActive minted every new
    // pattern with BASE:idle on its first (and often only) paint.
    SetActiveABCDPattern(patternName);
    DrawABCDPattern(patternName, tA, pA, tB, pB, tC, pC, tD, pD);

    // Register the full model (A, B, C, D) in the store
    TH3Pattern model;
    if(TH3PatternBuild(patternName, tA, pA, tB, pB, tC, pC, tD, pD, model)) {
        model.frequency = g_th3FreqOverride;
        TH3PatternStoreAdd(model);
        // P-TH3-LEG-01c: this path builds the model by hand (the skeleton log
        // needs it), so the foreign registry seat TH3RegisterPattern would
        // take is taken here — a fresh LEG is draggable from its first frame.
        if(TH3CoordsAreLeg(tA, pA, tB, pB, tC, pC))
        {
            LegMeasureRegisterForeign(patternName);
            // P-TH3-LEG-01f (2026-11-15): the same LAST OBJECT contract the leg
            // ruler has — a committed leg is the newest drawing, so the ATR
            // read and the readout's anchor move to ITS bar (CalcAnchorRemember
            // only takes the chart's anchor while the switch is armed; the Last
            // pair is recorded either way, so arming later adopts this leg).
            CalcAnchorRemember(LegReadAnchor(tA, tD), patternName);
        }
        // Log the arrangement, not just the geometry. Without this the drawn
        // pattern's coordinate is computed and then never seen, which is how the
        // axes stayed unmeasurable in the first place.
        Print("TH3: AB=CD pattern created: ", patternName, " | ",
              TH3SkeletonDescribe(model.skeleton));
    } else {
        Print("TH3: AB=CD pattern created: ", patternName, " | skeleton unavailable");
    }

    TH3PreviewClear();
    UpdateTH3FrequencyLabel(g_th3FreqOverride);
    // P-TH3-PB-OFF (2026-09-21): the session ENDS here — the 5th stage (drag
    // the pivot base) is retired; the base is hand-typed in the TH3 TOOL card
    // (`inpTH3BaseRangePips` -> TH3ManualBaseStep -> TH3LockedStep Path 1).
    g_th3Session.state = TH3_SESSION_IDLE; ChartViewLockRelease();   // P-TH3-VLOCK: the session's own acquire ends with the pattern
    TH3HoverGuardReset();   // P-TH3-PERF-03
    ThrottledChartRedraw();
}

// P-TH3-PB-OFF (2026-09-21) — THE STAGE-5 BASE DRAG (UI half) RETIRED.
// TH3BaseDraftDraw / TH3BaseStageSkip / TH3BaseStageCommit / TH3BaseStageMouse
// lived here: press = one node edge, drag = rubber band, release = commit as
// Path 1 of TH3LockedStep (behind the SHIFT modifier, P-TH3-PB-DRAG). The base
// is hand-typed now (`inpTH3BaseRangePips`), so there is no gesture, no draft
// and no skip. History in git log.


//+------------------------------------------------------------------+
//| CHARTEVENT_OBJECT_CLICK — WHICH PATTERN A CLICK NAMES (TH3 owner).|
//| Moved here from EventHandlers_Router (P-SIZE-1500): the router is |
//| a dispatcher, this is the TH3 tool's own rule.                   |
//+------------------------------------------------------------------+
void TH3OnChartClick(const string sparam)
{
    if(StringFind(sparam, "ABCD_Pattern_") == 0)
    {
        string patternName = "";
        int suffixPos = -1;
        if(StringFind(sparam, "_Point_") > 0) suffixPos = StringFind(sparam, "_Point_");
        else if(StringFind(sparam, "_Label_") > 0) suffixPos = StringFind(sparam, "_Label_");
        else if(StringFind(sparam, "_Line_") > 0) suffixPos = StringFind(sparam, "_Line_");
        else if(StringFind(sparam, "_Target_") > 0) suffixPos = StringFind(sparam, "_Target_");
        else if(StringFind(sparam, "_Zone") > 0) suffixPos = StringFind(sparam, "_Zone");
        else
        {
            // P-TH3-LEG-CLICK (2026-11-15): a LEG's only selectable ink is
            // `<base>_Line` (LegMeasureInk, P-TH3-LEG-01) and `_Line_` above does
            // NOT match it — no trailing underscore. The click fell through with
            // the FULL object name as the "pattern", so SetActiveABCDPattern armed
            // a base that does not exist: every real family's ladder was masked
            // and its caption plate dropped («روی لگ کلیک میکنم ... بد فرم میشه»).
            int nl = StringLen(sparam);
            if(nl > 5 && StringSubstr(sparam, nl - 5) == "_Line") suffixPos = nl - 5;
            // P-TH3-LEG-01h: the leg's three rings are SELECTABLE now (they are
            // the press catcher that stops MT4's drag-pan), so a click can name
            // `_H1`/`_H2`/`_Mid` — they reduce to the family like any other
            // member. Without this the full object name armed a base that does
            // not exist (the same defect P-TH3-LEG-CLICK closed for `_Line`).
            else if(nl > 3 && (StringSubstr(sparam, nl - 3) == "_H1" ||
                               StringSubstr(sparam, nl - 3) == "_H2")) suffixPos = nl - 3;
            else if(nl > 4 && StringSubstr(sparam, nl - 4) == "_Mid") suffixPos = nl - 4;
        }
        if(suffixPos > 0) patternName = StringSubstr(sparam, 0, suffixPos);
        else              patternName = sparam;
        if(suffixPos > 0 && StringSubstr(sparam, StringLen(sparam) - 5) == "_Line")
        {
            DrawStripDiagEmit("[TH3-LEG] click obj=" + sparam + " base=" + patternName);
            LegMeasureRideChart();   // P-TH3-LEG-01c: the selection face lands in THIS event (the registry owns the leg now)
        }
        // P-TH3-INFO-13b (2026-11-15): A CLICK ON THE ACTIVE LEG IS THE ASK FOR ITS
        // READOUT. The caption is a timed visitor (inpModeLabelDuration, P-TH3-INFO-13)
        // and `SetActiveABCDPattern` returns early for the name that is ALREADY active,
        // so the second click could never bring it back — the report was exactly that:
        // «لیبل اطلاعات فقط یکبار همون اول نشون میده». The family's one owner re-lights
        // rows + plate and re-arms the visit; the P-TH3-DEL4 dismiss latch still outranks
        // it inside (a readout a hand deleted never comes back).
        if(patternName != "" && patternName == g_activeABCDPattern)
        {
            TH3InfoFamilySetVisible(patternName, true);
            ThrottledChartRedraw();
            return;
        }
        if(patternName != "") SetActiveABCDPattern(patternName);
        return;
    }
    // P-TH3-BANDSEL (2026-09-22): the TH3 tool's OWN objects are not a
    // deselection. Clicking the base editor band — and the click echo that
    // follows EVERY band drag's button-up — fell in here, blanked the active
    // pattern, masked its ladder and dropped its caption plate, and the next
    // band re-step redraw kept them dark: the whole ABCD read as deleted
    // («بیس مبنا که میکشم ... باعث حذف abcd میشه»). The band, its "1" tag, the
    // P6 pivot triangles and the TH3_BASE_ base overlay are the pattern's own
    // tooling — a click on any of them is a no-op here.
    if(StringFind(sparam, "TH3_") != 0) SetActiveABCDPattern("");
}


void TH3FamilyDeleteAll(const string base)
{
   if(base == "") return;
   TH3PatternStoreRemove(base);
   TH3InfoFamilyDelete(base);
   if(g_th3DragPoint != "" && TH3FamilyBaseOf(g_th3DragPoint) == base)
   { g_th3DragPoint = ""; g_th3DragMs = 0; }
   int lmi = LegMeasureIndex(base);
   if(lmi >= 0) { LegMeasureForget(lmi); LegMeasureSelShadowForget(base); }
   CalcAnchorForget(base);
   uint delT0 = GetTickCount();
   string delBase = "TH3_BASE_" + base + "_";
   string delMP   = "TH3_MP_" + base + "_";
   int delN = 0;
   for(int k = ObjectsTotal(0, -1, -1) - 1; k >= 0; k--)
   {
      string onm = ObjectName(0, k, -1, -1);
      if(onm == base || StringFind(onm, base + "_") == 0
         || StringFind(onm, delBase) == 0 || StringFind(onm, delMP) == 0)
      { ObjectDelete(0, onm); delN++; }
   }
   DrawStripDiagEmit("[P-TH3-DEL] sweep base=" + base + " n=" + IntegerToString(delN) +
                     " ms=" + IntegerToString(GetTickCount() - delT0));
   if(g_activeABCDPattern == base) SetActiveABCDPattern("");
   ThrottledChartRedraw();
}

//+------------------------------------------------------------------+
//| Unified mouse/key event dispatcher for the TH3 drawing tool.     |
//| State lives in TH3DrawingSession (TH3Controller.mqh) - no more   |
//| scattered g_abcd* globals.                                       |
//+------------------------------------------------------------------+
void OnABCDMouseEvent(int id, long lparam, double dparam, string sparam) {
    // P-TH3-PERF-05 (2026-09-19) — IDLE MOVES COST NOTHING. The event router
    // hands this dispatcher EVERY chart mouse-move (it shares the channel with
    // the rest of the indicator), and the only thing a move can do here is
    // drive a session. With no session active the whole body is dead work, so
    // it is skipped before a single String/Integer parse. Drag/Delete still
    // reach the handlers below (a pattern can be dragged with no session).
    // P-TH3-PB-DRAG: an armed base mark rides this stream too (press/drag/
    // release); the CLICK channel below keeps the motionless clicks.
    // P-TH3-BAND-PRESS (2026-09-22): a LIVE band gesture rides the stream for
    // its button-up release (the branch below was written for exactly that
    // but this early-out returned before it ever ran — the lock then leaked
    // until the 1.5 s heartbeat), and a chart that CARRIES a band pays one
    // ObjectFind per move so the press edge can claim the view before the
    // terminal starts the pan. Idle charts with no band skip all of it.
    if(id == CHARTEVENT_MOUSE_MOVE && !TH3SessionActive() && !TH3BaseMarkArmed()
       && !s_bandDragLockHeld && ObjectFind(0, TH3_BASE_EDITOR) < 0
       && g_th3DragPoint == "") return;   // live gestures own the release edge

    // P-TH3-VLOCK (2026-11-15): the armed PLACING session re-asserts the view on
    // every held step — P-BK-14's rule (a third writer can flip the prop back
    // mid-gesture) applied to the one gesture that takes this lock at ARM and
    // then lives across many events. Read-guarded: two reads, a write only on
    // drift, and a no-op while the session holds nothing.
    if(id == CHARTEVENT_MOUSE_MOVE && TH3SessionActive()) ChartViewLockAssert();

    // ---- Mouse move: right-click cancel, left-click placement ----
    if(id == CHARTEVENT_MOUSE_MOVE) {
        int mouseState = (int)StringToInteger(sparam);
        bool rightButtonDown = (mouseState & 2) == 2;
        bool leftButtonDown = (mouseState & 1) == 1;

        // P-TH3-DRAG-01: a held move keeps the drag alive — the heartbeat only
        // answers a terminal that stopped talking altogether.
        if(g_th3DragPoint != "" && leftButtonDown) g_th3DragMs = GetTickCount();

        // P-TH3-DRAG-01 — THE RELEASE PASS. The marker was left to the terminal
        // for the whole drag; now the committed anchors seat it again (the arrow
        // sits just outside its candle, the pivot's price is the anchor).
        if(g_th3DragPoint != "" && !leftButtonDown)
        {
            string dragBase = TH3FamilyBaseOf(g_th3DragPoint);
            g_th3DragPoint = "";
            g_th3DragMs = 0;
            TH3Pattern rp;
            if(dragBase != "" && TH3PatternStoreGet(dragBase, rp))
                DrawABCDPattern(dragBase, rp.A.time, rp.A.price, rp.B.time, rp.B.price,
                                rp.C.time, rp.C.price, rp.D.time, rp.D.price);
        }

        // P-TH3-PB-OFF: no base stage — a right-click during PLACING cancels.
        // P-TH3-PB-UI: a right-click cancels an armed base mark too (scrolling
        // between its two clicks is always free — no button is ever held).
        if(rightButtonDown && TH3BaseMarkArmed()) {
            TH3BaseMarkCancel("right-click");
            return;
        }
        // P-TH3-BAND-PRESS (2026-09-22): the press edge ON the band takes the
        // view lock at the earliest moment the gesture is provably ours —
        // MT4 routes that same press into the band's native anchor/body drag,
        // and without the lock the chart panned under the hand during the
        // press-to-first-OBJECT_DRAG gap. A press inside the hollow middle is
        // not ours (the band has no fill); the chart keeps it. The release
        // edge below (the s_bandDragLockHeld branch) hands the view back on
        // the first move with no button-down.
        if(leftButtonDown && !s_bandPressDown) {
            s_bandPressDown = true;
            // P-TH3-BAND-09 (2026-11-20): the press edge is the ONLY moment the
            // band's own prices are still the hand's previous state — the terminal
            // starts writing the dragged object on the next step. UNCONDITIONAL,
            // so a press this branch does not own can never leave a stale baseline
            // for a later drag to be measured against.
            TH3BaseBandPressSnapshot();
            if(!TH3SessionActive() && !TH3BaseMarkArmed()
               && !s_bandDragLockHeld
               && TH3BaseBandPressHit((int)lparam, (int)dparam)) {
                s_bandDragLive = true;
                s_bandDragName = TH3_BASE_EDITOR;
                s_bandDragMs = GetTickCount();
                s_bandDragLockHeld = true;
                ChartViewLockAcquire();
            }
        }
        // The button mirror is UNCONDITIONAL: arming/cancelling B while the
        // button is already down must not eat the next press edge.
        if(!leftButtonDown && s_bandPressDown) s_bandPressDown = false;
        // P-TH3-BAND-07 (2026-11-20) — THE BOX'S LADDER FOLLOWS THE HAND, NOT THE
        // RELEASE. The report: «این step ها … همون لحظه که باکس ریسایز میکنم
        // اونها بره و جابجا بشه … الان وقتی که موس رو بر میدارم جابجا میشه».
        // MEASURED MT4 fact: while the terminal drags an object it does NOT report
        // CHARTEVENT_OBJECT_DRAG — that event is the mouse-UP — so the ladder's
        // follow, which hung off that event, could only ever land on the release.
        // The terminal DOES write the dragged object's own anchors on every step
        // (that is how it draws it) and the MOVE stream IS delivered while the
        // button is down (the press edge above proves the press half), so the
        // follow reads the band HERE. COST: four property reads and four compares
        // per held move, and only while the left button is down; a move that
        // changed no anchor stops at the probe, and a move that did is the ONE
        // pass the release would have paid anyway (the render's own memo keys on
        // geometry + ink, so a still box costs nothing below it).
        if(leftButtonDown && !TH3SessionActive() && !TH3BaseMarkArmed()
           && TH3BaseLadderGeometryMoved())
            TH3BaseLadderRender();
        // P-TH3-PB-DRAG (2026-09-22): press-drag-release on the move stream.
        // A motionless press/release emits no move (P-LM-13), so pure clicks
        // fall through to the CLICK channel below untouched.
        if(TH3BaseMarkArmed() && !TH3SessionActive()) {
            if(leftButtonDown && !s_bmDragDown) TH3BaseMarkDragPress((int)lparam, (int)dparam);
            else if(leftButtonDown && s_bmDragDown) TH3BaseMarkDragMove((int)lparam, (int)dparam);
            else if(!leftButtonDown && s_bmDragDown) TH3BaseMarkDragRelease((int)lparam, (int)dparam);
        }
        // P-TH3-PB-DRAG-LOCK: the band's own anchor drag rides the move stream
        // for its release edge — a button-up with the cursor away from the
        // band emits no CHARTEVENT_CLICK on the band (the terminal's hit test
        // fails off the anchor), and CHARTEVENT_OBJECT_DRAG stops firing too.
        // The first MOUSE_MOVE with no button-down ends the gesture.
        if(s_bandDragLockHeld && !leftButtonDown) {
            // P-TH3-BAND-17: settle here only when the OBJECT_DRAG stream has
            // gone quiet (>300 ms), so a stray no-button move mid-drag can
            // never settle early and cancel the resize. Heartbeat backstops.
            if(GetTickCount() - s_bandDragMs > 300) TH3BaseBandDragSettleCommit();
            s_bandDragLockHeld = false;
            s_bandDragLive = false;
            s_bandDragName = "";
            ChartViewLockRelease();
        }
        if(rightButtonDown && TH3SessionActive()) {
            TH3SessionCancel();
            return;
        }

        static bool s_lastLeftButtonState = false;
        if(g_th3Session.state == TH3_SESSION_PLACING && leftButtonDown && !s_lastLeftButtonState) {
            s_lastLeftButtonState = true;

            uint currentTime = GetTickCount();
            if(currentTime - g_th3Session.lastClickTime < ABCD_DEBOUNCE_MS) return;
            g_th3Session.lastClickTime = currentTime;

            int subWindow;
            datetime clickTime;
            double clickPrice;
            if(!ChartXYToTimePrice(0, (int)lparam, (int)dparam, subWindow, clickTime, clickPrice)) return;

            // P-TH3-P6: the click lands ON the course's six-condition pivot
            // when one is within a bar — the drawn X/A/B/C then measure the
            // same candles the detector read (fractal consistency by construction).
            if(inpTH3AutoPivots) TH3PivotSnap(clickTime, clickPrice);

            // P-TH3-VLOCK: the number the report turns on. A press taken with the
            // prop at 0 and a chart that STILL pans means MOUSE_SCROLL is not the
            // whole mechanism and the hunt moves to the terminal's draw rule.
            DrawStripDiagEmit(StringFormat("[TH3-VLOCK] press n=%d scroll=%d held=%d",
                                           g_th3Session.pointCount,
                                           (int)ChartGetInteger(0, CHART_MOUSE_SCROLL),
                                           (ChartViewLockHeld() ? 1 : 0)));
            TH3SessionAddPoint(clickTime, clickPrice);
            if(g_th3Session.state == TH3_SESSION_COMPLETE) {
                TH3CompletePattern();
            }
        }
        else if(!leftButtonDown && s_lastLeftButtonState) {
            s_lastLeftButtonState = false;
        }

        // LIVE PREVIEW: project the next point under the cursor
        if(g_th3Session.state == TH3_SESSION_PLACING) {
            int subWindow;
            datetime hoverTime;
            double hoverPrice;
            if(ChartXYToTimePrice(0, (int)lparam, (int)dparam, subWindow, hoverTime, hoverPrice)) {
                TH3SessionSetHover(hoverTime, hoverPrice);
                TH3PreviewUpdateHover(hoverTime, hoverPrice);
            }
        }
        return;
    }

    // ---- CHARTEVENT_CLICK fallback + the base mark's own channel ----
    // P-TH3-PB-UI: the mark mode clicks through here too (a motionless press
    // emits no MOUSE_MOVE — the P-LM-13 fact — so CLICK is the mode's whole
    // input, and the mode never needs the move stream at all).
    if(id == CHARTEVENT_CLICK && (TH3SessionActive() || TH3BaseMarkArmed())) {
        // The mark owns no session: when both somehow arm, the draw wins and
        // the mark waits (its toggle refuses while a session is active anyway).
        if(TH3BaseMarkArmed() && !TH3SessionActive()) {
            // P-TH3-PB-LOCK/P-LM-13: a release with no trailing move arrives
            // ONLY as this click — end the drag's lock and state here, or the
            // view stays locked (and s_bmDragDown stale) until a cancel.
            TH3BaseMarkViewRelease();
            s_bmDragDown = false; s_bmDragMoved = false;
            TH3BaseMarkClick((int)lparam, (int)dparam);
            return;
        }
        // P-TH3-PB-OFF: the BASE finalizer lived here (a motionless press emits
        // no MOUSE_MOVE) — retired with the stage; the click below places pivots.
        uint currentTime = GetTickCount();
        if(currentTime - g_th3Session.lastClickTime < ABCD_DEBOUNCE_MS) return;
        g_th3Session.lastClickTime = currentTime;

        int subWindow;
        datetime clickTime;
        double clickPrice;
        if(!ChartXYToTimePrice(0, (int)lparam, (int)dparam, subWindow, clickTime, clickPrice)) return;

        // P-TH3-P6: same snap as the move channel's press edge — one rule for
        // both channels, so a click cannot land differently depending on which
        // one carried it.
        if(inpTH3AutoPivots) TH3PivotSnap(clickTime, clickPrice);

        TH3SessionAddPoint(clickTime, clickPrice);
        if(g_th3Session.state == TH3_SESSION_COMPLETE) {
            TH3CompletePattern();
        }
        return;
    }

    // ---- Drag the family's anchors: the two ends, and a LEG's body ----
    if(id == CHARTEVENT_OBJECT_DRAG) {
        // P-UI-100 (2026-09-22): WHILE THIS TOOL DRAGS ITS OWN OBJECT, NO HAND-SET
        // LINE MAY STAY SELECTED. This drag is a chart drag like any other — MT4
        // moves every SELECTED object with it (P-UI-45/P-BK-26) — so a custom price
        // line (or a step-1 handle) left selected by an earlier gesture rides along
        // with the band or an ABCD point, and the whole ladder derived from its
        // price moves with it. The guard is the shared owner; it skips the lines a
        // live gesture of OURS is holding, so a band drag can never drop the
        // selection out of a hand-set line's own drag.
        HandLinesSelectionGuard();
        // P-TH3-PB-UI: the editor band's native resize — read the live anchors,
        // the number follows (never write the band mid-drag: writing a
        // natively-dragged object cancels its drag, the measured MT4 fact).
        if(sparam == TH3_BASE_EDITOR) { TH3BaseEditorOnDrag(); return; }

        // P-TH3-DRAG-01 (2026-11-15) — THE DRAG MOVES AN ANCHOR, NOT A PIXEL.
        //
        // MEASURED (the user's report): «جابه جا و درگش که میکنم کلا مشکل داره».
        // Two defects, both in the old body:
        //   * it read the dragged MARKER's price as the new pivot, and that marker
        //     is painted OUTSIDE its candle (TH3PointSeatPrice, >= 10 pips). So every
        //     event re-added the paint offset to the anchor and the leg walked away
        //     from the hand instead of following it;
        //   * it wrote the marker (snap write) and the whole family (Draw) in the
        //     same event, and a write to a natively dragged object CANCELS that
        //     drag — the gesture died after one move.
        // Now: the old seat is recomputed with the SAME owner the paint uses, the
        // travel (cursor - old seat) moves the ANCHOR, and the marker itself is
        // left to the terminal until the release re-seats it (g_th3DragPoint).
        // P-TH3-LEG-01: a LEG's body and ends are the ring gesture's (TH3Tool_
        // LegDrag — screen hit test, no native drag), so this native channel
        // answers the ABCD arrows alone: one owner per gesture.
        string dragBase = "";
        string dragKind = "";     // "A"/"B"/"C"/"D"
        if(StringFind(sparam, "ABCD_Pattern_") == 0)
        {
            int pointPos = StringFind(sparam, "_Point_");
            if(pointPos > 0)
            {
                dragBase = StringSubstr(sparam, 0, pointPos);
                dragKind = StringSubstr(sparam, pointPos + 7);
                if(dragKind != "A" && dragKind != "B"
                   && dragKind != "C" && dragKind != "D") return;
            }
        }
        if(dragBase == "") return;   // another tool's ink

        TH3Pattern dragPat;
        if(!TH3PatternStoreGet(dragBase, dragPat)) return;
        SetActiveABCDPattern(dragBase);
        if(g_th3DragPoint != sparam)          // a NEW grab: the seat is taken below, once
        {
            g_th3DragPoint = sparam;          // the ONE object the draw leaves alone
            g_th3DragSeatP = 0.0;
            g_th3DragAnchorP = 0.0;
        }
        g_th3DragMs = GetTickCount();
        datetime tA = dragPat.A.time, tB = dragPat.B.time;
        datetime tC = dragPat.C.time, tD = dragPat.D.time;
        double   pA = dragPat.A.price, pB = dragPat.B.price;
        double   pC = dragPat.C.price, pD = dragPat.D.price;
        const bool dragLeg = TH3CoordsAreLeg(tA, pA, tB, pB, tC, pC);

        {
            double pipSize = GetCachedPipSize();
            datetime seatT = tA;
            double seatP = pA;
            if(dragKind == "B") { seatT = tB; seatP = pB; }
            else if(dragKind == "C") { seatT = tC; seatP = pC; }
            else if(dragKind == "D") { seatT = tD; seatP = pD; }
            // P-TH3-DRAG-01: the grab's own seat, frozen once. The marker is
            // never moved by us while held, so (marker - seatAtGrab) is the
            // hand's travel for the whole gesture — even if the anchor crosses
            // its candle's mid and the paint rule would seat it on the far side.
            if(g_th3DragSeatP == 0.0)
            {
                g_th3DragAnchorP = seatP;
                g_th3DragSeatP   = TH3PointSeatPrice(seatT, seatP, pipSize, dragLeg);
            }
            datetime newT = (datetime)ObjectGetInteger(0, sparam, OBJPROP_TIME, 0);   // the marker's time IS the anchor's
            double   newP = ObjectGetDouble(0, sparam, OBJPROP_PRICE, 0);
            double aim = g_th3DragAnchorP + (newP - g_th3DragSeatP);

            // SMART MAGNET: snap the ANCHOR (never the marker) to the nearest OHLC
            // within 5 pips — the pivot is a price the market printed, and the
            // marker is re-seated from it on the release pass.
            int barIndex = iBarShift(NULL, 0, newT);
            if(barIndex >= 0) {
                double high = iHigh(NULL, 0, barIndex);
                double low = iLow(NULL, 0, barIndex);
                double open = iOpen(NULL, 0, barIndex);
                double close = iClose(NULL, 0, barIndex);
                double distToHigh = MathAbs(aim - high) / pipSize;
                double distToLow = MathAbs(aim - low) / pipSize;
                double distToOpen = MathAbs(aim - open) / pipSize;
                double distToClose = MathAbs(aim - close) / pipSize;
                double minDist = MathMin(MathMin(distToHigh, distToLow), MathMin(distToOpen, distToClose));
                if(minDist <= 5.0) {
                    if(minDist == distToHigh)       aim = high;
                    else if(minDist == distToLow)   aim = low;
                    else if(minDist == distToClose) aim = close;
                    else if(minDist == distToOpen)  aim = open;
                }
            }

            if(dragKind == "A") { tA = newT; pA = aim;
                // P-TH3-STEP-23: a leg's head IS B and C — the collapse travels.
                if(dragLeg) { tB = newT; pB = aim; tC = newT; pC = aim; } }
            else if(dragKind == "B") { tB = newT; pB = aim; }
            else if(dragKind == "C") { tC = newT; pC = aim; }
            else                     { tD = newT; pD = aim; }
        }

        // P-TH3-LEG-TIP: a native drag of either leg end can cross the other in
        // TIME. Re-seat A=B=C at the start and D at the tip on every pass, so
        // the ladder never jumps to the end that happened to be clicked second.
        if(dragLeg)
        {
            datetime te, tt; double pe, pt;
            TH3LegOrderedAnchors(tA, pA, tD, pD, te, pe, tt, pt);
            tA = te; pA = pe; tB = te; pB = pe; tC = te; pC = pe; tD = tt; pD = pt;
        }
        // P-TH3-PB-OFF: a drag re-anchors A/B/C/D and the step re-derives from
        // the legs + the hand-typed base — there is no drawn base to carry.
        DrawABCDPattern(dragBase, tA, pA, tB, pB, tC, pC, tD, pD);
        TH3RegisterPattern(dragBase, tA, pA, tB, pB, tC, pC, tD, pD);
        // P-TH3-PB-OFF: no draggable _PBTop/_PBBottom pair ever existed (the
        // base was set through stage 5 / the leg meter, both retired), so a
        // drag of one has nothing to handle. The DELETE sweep below still
        // names them so legacy charts clean up.
        return;
    }

    // ---- Pattern deletion: full object cleanup + store unregister ----
    if(id == CHARTEVENT_OBJECT_DELETE) {
        // P-TH3-PB-UI: deleting the editor band switches the base OFF (0 =
        // the pattern TF's own ATR). The band is re-created, never
        // delete-then-created, by the sync — so a missing band here is the
        // user's own Delete.
        if(sparam == TH3_BASE_EDITOR) { TH3BaseEditorOnDelete(); return; }
        // P-TH3-DEL1 (2026-09-22) — DELETE BY PREFIX, NOT BY SUFFIX LIST.
        // The old cascade stripped one of seven known suffixes off the deleted
        // name: deleting _Line_CD, _Ray_D/_Ray_C, _CDLabel, _HitLine/_HitLabel,
        // _MPTick*, _LegPiv, _Temp_*, _Point_X, or any TH3_MP_* overlay member
        // (its own prefix never matched at all) extracted NO base and the whole
        // family stayed on the chart («حذفش میکنم همه شون حذف نمیشه»). Any
        // member reduces to the same base (TH3FamilyBaseOf: prefix + digits),
        // and ONE backward sweep kills every object wearing it — caption rows
        // and plate, targets, zones and borders, proof, temps, legacy PB names
        // and the overlay — whatever the deleted member was. Rare event, so one
        // sweep is the whole extra load; stray echoes (our own deletes queuing
        // behind us) exit on the guard: unregistered base with no anchors left.
        // P-TH3-DEL2 (2026-09-22) — the cascade is decided by the NAME, never by
        // freshness: DEL6 (2026-11-15) reads the deleted member as the hand's
        // answer when it is an ANCHOR (the family's only selectable ink) and as
        // our own housekeeping otherwise. The old wall-clock window is retired —
        // it healed the user's own delete back within 5 s of a draw.
        string baseName = TH3FamilyBaseOf(sparam);
        if(baseName == "") return;
        // Residue of a never-registered base is the restore path's own job.
        if(TH3PatternStoreFind(baseName) < 0) return;
        DrawStripDiagEmit("[P-TH3-DEL] member=" + sparam + " base=" + baseName);   // P-TH3-DEL5: every registered-family delete is witnessed on the flushed channel
        // P-TH3-DEL3 (2026-09-22) — THE CAPTION IS DISPLAY, NEVER A DELETE
        // TRIGGER. P-TH3-INFO-10 made the plate's VISIBILITY its existence, so
        // SetActiveABCDPattern/Verify/Draw drop plates as ROUTINE maintenance;
        // each drop queued an OBJECT_DELETE whose base reduced to the family,
        // the anchors were (correctly) alive, and the window below — closed the
        // moment the last draw ended — sent the sweep to WIPE a healthy ABCD.
        // Repro: clicking the base band deselects -> SetActive("") -> every
        // plate on the chart goes («وقتی بیس رو انتخاب میکنم abcd حذف میشه»).
        // Rows and plate are rebuilt by their own owners (the heal net,
        // P-TH3-INFO-11), so a HEALTHY family returns here on any caption drop.
        // The anchors test is not decoration: a family that is ALREADY broken
        // (P-TH3-RESTORE's orphan sweep drops exactly those captions) must still
        // die whole, and the caption rows are the objects that carry its delete
        // events — without this term broken leftovers would linger forever.
        //
        // P-TH3-DEL4 (2026-10-24) — AND THE HAND'S OWN DELETE IS AN ANSWER: the
        // rule, the three cases and the latch live in TH3Renderer_A's DEL4 header.
        if(TH3IsInfoLabelName(sparam) && TH3FamilyAnchorsAlive(baseName)) { TH3InfoOnMemberDelete(sparam, baseName); return; }
        // P-TH3-DEL6 (2026-11-15) — NO CLOCK, ONE QUESTION: is the deleted name
        // an ANCHOR? Only the hand can take one of those (they are the family's
        // selectable ink); every other member is display OUR OWN passes drop and
        // remake, and a redraw already puts it back. The 5 s window that used to
        // answer this healed the user's own delete back onto the chart.
        if(!TH3IsFamilyAnchorName(baseName, sparam)) return;
        TH3FamilyDeleteAll(baseName);
        return;
    }
}

//+------------------------------------------------------------------+
//| Toggle TH3 Tool (V key) - start/cancel drawing session           |
//|                                                                  |
//| P-UI-96 (2026-09-19) — `fromRingItem`: the ring item and the V key |
//| are the SAME toggle (one owner, two surfaces), but the ring needs  |
//| the one thing a keyboard toggle does not: the press that armed the |
//| session must not be spent as pivot X. It arrives here through        |
//| `TH3SessionStart(fromRingItem)` so the debounce that already exists |
//| rejects it. The default keeps the keyboard path exactly as it was.  |
//+------------------------------------------------------------------+
void ToggleTH3Tool(const bool fromRingItem = false) {
    if(!inpEnableTH3Tool) return;

    if(inpTH3DrawingMode == TH3_MODE_ABCD || inpTH3DrawingMode == TH3_MODE_LEG) {
        if(!TH3SessionActive()) {
            // P-TH3-PB-UI: one gesture at a time — a draw takes the clicks.
            if(s_th3BaseMarkArmed) TH3BaseMarkCancel("draw started");
            TH3SessionStart(fromRingItem);
        } else {
            TH3SessionCancel();
        }
    }
}


#endif // TH3_TOOL_C_MQH
