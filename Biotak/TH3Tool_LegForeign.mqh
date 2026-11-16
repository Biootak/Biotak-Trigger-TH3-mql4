// TH3Tool_LegForeign.mqh — P-TH3-LEG-01c (2026-11-15): the TH3 leg rides the
// leg measure's registry as a FOREIGN entry, so the measure's tested gesture
// (hit-test, two-press take P-UI-144, drag, abort, ride, selection face)
// owns it instead of a second hand-written one. Split out of TH3Tool_B by
// P-SIZE-1500: the registry arrays stay the measure's own (g_leg*, declared
// in TH3Tool_B, included above this file); what lives here is only the
// foreign side — register, ask, and the write-back into the TH3 store.
#ifndef TH3_TOOL_LEGFOREIGN_MQH
#define TH3_TOOL_LEGFOREIGN_MQH

// A TH3 leg is registered HERE (not through LegMeasureTrack, which owns the
// plate text) so LegMeasureHitTest / LegMeasureEditMouse / the ride / the
// selection face answer it with the SAME tested code a measurement gets.
// FOREIGN means: empty readout text, plate permanently down, no CalcAnchor —
// its caption, ladder and store stay TH3's own (TH3LegSyncFromLine below).
// Idempotent: TH3RegisterPattern calls this on every pattern write, so a leg
// evicted by the LEG_INFO_MAX cap re-enters on its next redraw.
void LegMeasureRegisterForeign(const string base)
{
    if(base == "" || LegMeasureIndex(base) >= 0) return;
    if(g_legCount >= LEG_INFO_MAX)
    {
        for(int j = 1; j < LEG_INFO_MAX; j++) {
            g_legBase[j - 1] = g_legBase[j];
            for(int k = 0; k < LEG_INFO_LINES; k++) g_legTxt[j - 1][k] = g_legTxt[j][k];
            g_legAccent[j - 1]  = g_legAccent[j];
            g_legPlateUp[j - 1] = g_legPlateUp[j];
            g_legShownUntil[j - 1] = g_legShownUntil[j];
            g_legPaused[j - 1] = g_legPaused[j];
            g_legRemainMs[j - 1] = g_legRemainMs[j];
            g_legForeign[j - 1] = g_legForeign[j];
        }
        g_legCount = LEG_INFO_MAX - 1;
    }
    g_legBase[g_legCount]     = base;
    for(int k = 0; k < LEG_INFO_LINES; k++) g_legTxt[g_legCount][k] = "";
    g_legAccent[g_legCount]   = clrNONE;
    g_legPlateUp[g_legCount]  = false;   // NEVER a plate: the caption is TH3's own
    g_legShownUntil[g_legCount] = 0;
    g_legPaused[g_legCount]   = false;
    g_legRemainMs[g_legCount] = 0;
    g_legForeign[g_legCount]  = true;
    g_legCount++;
}

// The one question every foreign-aware branch asks.
bool LegMeasureForeign(const string base)
{
    int i = LegMeasureIndex(base);
    return (i >= 0 && g_legForeign[i]);
}

// ── THE WRITE-BACK: ink is not the pattern ──────────────────────────
// A TH3 leg dragged by the measure's gesture must move its STORE anchors,
// caption and ladder too — the same two calls the retired ring gesture made.
// Self-guarding: a base that is not a registered leg pattern costs one store
// lookup and returns, so LM_ measurements pass through untouched.
void TH3LegSyncFromLineEx(const string base, const bool lite)
{
    string ln = base + "_Line";
    if(ObjectFind(0, ln) < 0) return;
    TH3Pattern p;
    if(!TH3PatternStoreGet(base, p)) return;
    if(!TH3CoordsAreLeg(p.A.time, p.A.price, p.B.time, p.B.price,
                        p.C.time, p.C.price)) return;
    datetime t1 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 0);
    double   p1 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 0);
    datetime t2 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 1);
    double   p2 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 1);
    // P-TH3-LEG-TIP: after a drag either end can be earlier in time. The tip
    // (later end) is the ladder's D; the ink keeps the click order unchanged.
    {
        datetime te, tt; double pe, pt;
        TH3LegOrderedAnchors(t1, p1, t2, p2, te, pe, tt, pt);
        t1 = te; p1 = pe; t2 = tt; p2 = pt;
    }
    uint t0 = GetTickCount();
    DrawABCDPattern(base, t1, p1, t1, p1, t1, p1, t2, p2, lite);
    uint tDraw = GetTickCount() - t0;
    t0 = GetTickCount();
    TH3RegisterPattern(base, t1, p1, t1, p1, t1, p1, t2, p2);
    uint tReg = GetTickCount() - t0;
    // P-TH3-LEG-01f: the release pass's own cost, witnessed on the flushed
    // channel — «کند» needs a number, and this is the number.
    if(tDraw + tReg >= 20)
        DrawStripDiagEmit(StringFormat("[TH3-LEG] sync base=%s draw=%ums reg=%ums lite=%d",
                                       base, tDraw, tReg, (lite ? 1 : 0)));
}

// ── P-TH3-LEG-01i (2026-11-15) — ONE LEG IS FIVE OBJECTS, ONE DRAWING ────
// «توی th3 tools این نوار استریپ گاه اوقات هر چی کلیک میکنم هم باز نمیشه»: the
// strip SERVES A DRAWING, and a foreign leg's click can name any member — the
// rings are selectable since P-TH3-LEG-01h (the press catcher that stops MT4's
// drag-pan), while `DrawKindOf` answers DK_NONE for a bitmap, so a click that
// landed on a dot instead of the line was refused and nothing opened. One
// resolver, used by the strip's click owner: a FOREIGN leg's member reduces to
// its `<base>_Line`; every other name passes through untouched (LM_ rulers and
// the terminal's own drawings are not members of this family).
string TH3LegLineOf(const string nm)
{
    int len = StringLen(nm);
    if(len <= 5 || StringFind(nm, TH3_PATTERN_PREFIX) != 0) return nm;
    if(StringSubstr(nm, len - 5) == "_Line") return nm;   // already the body
    int cut = -1;
    if(StringSubstr(nm, len - 3) == "_H1" ||
       StringSubstr(nm, len - 3) == "_H2") cut = len - 3;
    else if(StringSubstr(nm, len - 4) == "_Mid") cut = len - 4;
    if(cut <= 0) return nm;
    string base = StringSubstr(nm, 0, cut);
    if(!LegMeasureForeign(base)) return nm;
    string ln = base + "_Line";
    return (ObjectFind(0, ln) >= 0 ? ln : nm);
}

// P-TH3-LEG-01l (2026-11-15) — THE HAND'S PIXEL NAMES THE LEG, BITMAP OR NOT.
// MEASURED on the user's screenshot: a click on a leg's dot (`…_H2`) was answered
// by MT4's own «Bitmap Label» dialog and nothing else. `DrawObjectAt` refuses every
// DK_NONE name (a bitmap) and `CHARTEVENT_OBJECT_CLICK` did not name it either, so
// the strip had NO name on either channel and could not open at all. The measure
// already owns the exact test — `LegMeasureHitTest` reads the line's two ends in
// screen pixels and answers the handles and the body within its slop — so the strip
// asks THAT and serves the line. Foreign legs only: an LM_ ruler's own clicks keep
// their existing route.
string TH3LegUnderPixel(const int mx, const int my)
{
    string base = ""; int mode = 0;
    if(!LegMeasureHitTest(mx, my, base, mode)) return "";
    if(base == "" || !LegMeasureForeign(base)) return "";
    string ln = base + "_Line";
    return (ObjectFind(0, ln) >= 0 ? ln : "");
}

// The FULL pass — proof, verdict, TH3LOG row: release, abort, restore.
void TH3LegSyncFromLine(const string base) { TH3LegSyncFromLineEx(base, false); }

// ── P-TH3-LEG-01e (2026-11-15) — THE HOLD OWNS NOTHING BUT THE INK ──────
// The user's verdict on the paced write-back: «حذف و اپدیت حین درگ لگ هزینه
// زیادی داره معماریش درستش نیستش» and «باقی مونده‌ها حین درگ ... خیلی دیر پاک
// میشه». Both halves are ONE fact: the drag was re-deriving the pattern into
// the same objects the previous pass had just written, so every held move paid
// a delete+update of the whole family AND the objects the pace skipped stood on
// the chart at their pre-drag anchors until the release.
// The measure's own model is the answer, and it is the model the user asked to
// copy: while the hand is down NOTHING is derived. On the carry press the
// family's dependents LEAVE (one sweep, this event), every held move writes
// the line and its three rings (LegMeasureInk, four guarded writes), and the
// release/abort pays the ONE full pass that brings the ladder, the zones, the
// base overlay and the caption back at the committed anchors. Cost: one sweep
// + one pass per GESTURE instead of ~13 full passes per second, and nothing
// stale is ever left standing to be cleaned "a few seconds later".
static string s_th3LegSwept = "";   // the base whose dependents this gesture took

// ── P-TH3-LEG-01g (2026-11-15) — THE VIEW IS HELD FOR THE WHOLE HOLD ────
// The user, again: «هنوز چارت پشتش قفل نمیشه ببین leg mesure چیکار میکنه».
// The shared lock alone is NOT the whole answer, because two writers can undo it
// mid-gesture: another owner's `ChartViewLockRelease` (the ring menu closing, a
// card, a template reset) drops the refcount to zero and restores MOUSE_SCROLL,
// and a live chart keeps AUTOSCROLL on so every tick slides the view under the
// hand. The box measure's own recipe (BaseKnot_Measure: BaseKnotLockChart /
// BaseKnotReassertLock) is exactly this pair held for the gesture; the leg path
// never had it. So a foreign leg's carry press RECORDS the user's auto-scroll,
// forces both props down, RE-ASSERTS them on every held move, and puts the
// recorded value back on the one exit pass (release / abort / still click).
static bool s_th3LegAutoWas  = true;
static bool s_th3LegViewHeld = false;

void TH3LegViewHold()
{
    if(!s_th3LegViewHeld) return;
    if((bool)ChartGetInteger(0, CHART_MOUSE_SCROLL))
        ChartSetInteger(0, CHART_MOUSE_SCROLL, false);
    if(s_th3LegAutoWas && ChartGetInteger(0, CHART_AUTOSCROLL) != 0)
        ChartSetInteger(0, CHART_AUTOSCROLL, false);
    ChartViewLockAssert();   // the shared owner's counter stays consistent
}

void TH3LegViewLock()
{
    if(!s_th3LegViewHeld)
    {
        s_th3LegAutoWas = (ChartGetInteger(0, CHART_AUTOSCROLL) != 0);
        s_th3LegViewHeld = true;
    }
    TH3LegViewHold();
}

void TH3LegViewUnlock()
{
    if(!s_th3LegViewHeld) return;
    s_th3LegViewHeld = false;
    if(s_th3LegAutoWas && ChartGetInteger(0, CHART_AUTOSCROLL) == 0)
        ChartSetInteger(0, CHART_AUTOSCROLL, true);
}

// P-TH3-LEG-01f (2026-11-15): the sweep's own seat. The gesture layer asks
// before it pays the release pass for a hold that never moved — a still
// click sweeps nothing, so there is nothing to finish and the pattern must
// not pay a delete+rebuild for a selection.
bool TH3LegSweepOwns(const string base) { return (s_th3LegSwept == base); }

// Is a FOREIGN leg being dragged right now? Every background repaint asks this
// and stands down: the timer's caption heal would otherwise re-grow the very
// plate the sweep just took, and the forward probe would redraw the family at
// the STORE's pre-drag anchors (the leftovers the user reported).
bool TH3LegDragActive()
{
    return (s_legDragMode != 0 && s_legDragBase != "" && LegMeasureForeign(s_legDragBase));
}

// The sweep: every family member this gesture does not own LEAVES here.
// A caption ROW is masked, never deleted — a programmatic row delete arrives as
// OBJECT_DELETE with the anchors alive, which the delete handler reads as the
// hand's dismiss (P-TH3-DEL4): the caption would latch off for that pattern's
// whole life. Its PLATE is deleted (a screen plate cannot be masked), and its
// rows being dark is exactly the "ours" answer that keeps the dismiss quiet.
void TH3LegDragBegin(const string base)
{
    if(base == "") return;
    s_th3LegSwept = base;
    string pre = base + "_";
    string ovl = "TH3_BASE_" + base + "_";
    string leg = "TH3_MP_" + base + "_";
    int gone = 0, masked = 0;
    for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
    {
        string nm = ObjectName(0, i, -1, -1);
        if(StringFind(nm, pre) != 0 && StringFind(nm, ovl) != 0 &&
           StringFind(nm, leg) != 0) continue;
        // the drag's own drawing: the line and its three rings stay
        if(nm == base + "_Line" || nm == base + "_H1" ||
           nm == base + "_H2"   || nm == base + "_Mid") continue;
        if(TH3IsInfoLabelName(nm) && !TH3IsInfoPlateName(nm))
        {
            if((int)ObjectGetInteger(0, nm, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
            {
                ObjectSetInteger(0, nm, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
                masked++;
            }
            continue;
        }
        ObjectDelete(0, nm);
        gone++;
    }
    DrawStripDiagEmit("[TH3-LEG] sweep base=" + base + " gone=" + IntegerToString(gone) +
                      " masked=" + IntegerToString(masked));
}

// P-TH3-LEG-01h (2026-11-15) — THE RING IS THE PRESS CATCHER. MT4 decides
// pan-or-drag on the PRESS itself: a press on the background starts a drag-pan
// that runs for the whole gesture, whatever the lock writes afterwards (the
// property is read at the press). A non-selectable bitmap IS background, and a
// 15px ring around a 2px line is mostly background — the chart slid under the
// hand («چارت پشتش موقع کشیدن لگ تکون میخوره»). A TH3 leg's rings are
// SELECTABLE, so the terminal's press lands on an OBJECT and never starts the
// pan; our carry owns the mouse from there. LM_ measurements keep their flags.
void TH3LegRingsCatchPress(const string base)
{
    string hn = "";
    for(int hi = 0; hi < 3; hi++)
    {
        hn = (hi == 0 ? base + "_H1" : (hi == 1 ? base + "_H2" : base + "_Mid"));
        if(ObjectFind(0, hn) < 0) continue;
        if(!(bool)ObjectGetInteger(0, hn, OBJPROP_SELECTABLE))
            ObjectSetInteger(0, hn, OBJPROP_SELECTABLE, true);
    }
}

// The release/abort pass — the ONE full re-derivation of the gesture.
void TH3LegDragFinish(const string base)
{
    TH3LegViewUnlock();                  // the view is handed back in THIS pass
    uint t0 = GetTickCount();
    TH3LegSyncFromLine(base);            // store, caption, ladder, zones, overlay
    uint tSync = GetTickCount() - t0;
    if(s_th3LegSwept != base) return;
    s_th3LegSwept = "";
    string ln = base + "_Line";
    if(ObjectFind(0, ln) < 0) return;
    // P-LOG-10: the families above were re-BORN in that pass, so the rings —
    // still carrying the drag's CREATION order — would paint under them. The
    // three handles are re-created once (the measure's own writer), which is
    // what puts them back on top of the family the pass just built.
    ObjectDelete(0, base + "_H1");
    ObjectDelete(0, base + "_H2");
    ObjectDelete(0, base + "_Mid");
    datetime t1 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 0);
    double   p1 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 0);
    datetime t2 = (datetime)ObjectGetInteger(0, ln, OBJPROP_TIME, 1);
    double   p2 = ObjectGetDouble(0, ln, OBJPROP_PRICE, 1);
    LegMeasureInk(base, t1, p1, t2, p2, LegInkFor(t1, p1, t2, p2), false);   // P-TH3-LEG-02: the shared time-ordered rule
    // P-TH3-LEG-01f: a re-drag follows only if this leg already OWNS the chart's
    // anchor (the measure's DragEnd rule) — dragging an old leg must not steal
    // the LAST OBJECT seat from a newer drawing.
    CalcAnchorFollow(base, LegReadAnchor(t1, t2));
    DrawStripDiagEmit(StringFormat("[TH3-LEG] finish base=%s sync=%ums total=%ums",
                                   base, tSync, GetTickCount() - t0));
}

#endif // TH3_TOOL_LEGFOREIGN_MQH
