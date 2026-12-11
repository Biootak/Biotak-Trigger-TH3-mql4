// BiotakPanels_Life.mqh - BiotakPanels split 2026-09-29: exact lines 9984-10399 of BiotakPanels.mqh, byte-identical, zero renames.
#ifndef BIOTAK_PANELS_LIFE_MQH
#define BIOTAK_PANELS_LIFE_MQH

void HandleUIChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   // Base/Knot session ended via ESC/right-click (handled in EventHandlers
   // BEFORE this runs): re-show the ring menu hidden at arm time.
   if(BaseKnotTakeRestoreFlag())
   {
      if(!g_UI.menuVisible)
      {
         g_UI.menuVisible = true;
         DeleteMenu();
         CreateMenu();
         SaveUIStates();
      }
      ChartRedraw();
   }
   if(id == CHARTEVENT_MOUSE_MOVE)
   {
      int mx = (int)lparam;
      int my = (int)dparam;
      g_LastUIX = mx;
      g_LastUIY = my;
      bool leftDown = (((int)sparam & 1) != 0);
      // P-UI-83: the bit's own RECENCY, stamped where the bit is read. Every
      // non-event witness (the KEYSTATE probe in the poll, the CLICK/OBJECT_CLICK
      // finalizer) must ask this before it may end a gesture: while the terminal
      // is still delivering down-readings the press is LIVE, and a click that
      // arrives in that window is the echo of that press (P-UI-49b), never its
      // release. One store per down-move; nothing else reads it on this path.
      if(leftDown) s_PnlDownAt = GetTickCount();
      bool pressStart = MousePressStart(leftDown);
      // P-PERF-15: the cursor-move path is the one the user FEELS ("the lag is
      // there when I work with the chart"), and the pair budget line can only
      // say the UI half owns it. The three owners are timed separately here and
      // reported only when the move blows its budget, so the next fix is aimed
      // by measurement like the base-price phase was.
      uint p15t = GetTickCount();
      // P-BK-02: while a Base/Knot draw session owns the mouse, the ring menu
      // is hidden — menu hover/drag/long-press must stay out of the gesture
      // (no orb drag, no armed long-press, no hover tip mid-draw). OBJECT_CLICK
      // still flows (orb-click = session exit) and open panels keep working.
      if(!BaseKnotSessionActive())
         CircHandleMouseMove(mx, my, leftDown, pressStart);
      uint p15ring = GetTickCount() - p15t; p15t = GetTickCount();
      PnlHandleMouseMove(mx, my, leftDown, pressStart);
      uint p15panel = GetTickCount() - p15t; p15t = GetTickCount();
       BkHoldOnMove(mx, my, leftDown, pressStart);
       CpHoldOnMove(mx, my, leftDown, pressStart);   // P-UI-101: the line's own hold
      uint p15hold = GetTickCount() - p15t;
      // P-UI-48: the custom price line is SELECTABLE again - that IS its drag -
      // so a press a UI owner just claimed must not leave MT4 holding the line:
      // a selection that outlives the press lets MT4 drag the line along with
      // the NEXT gesture too (the interference P-UI-45 removed by removing the
      // drag). The test is one bool read on a press edge; the clear is one
      // property write per UI press, and the line's own grab claims no owner, so
      // this can never drop the selection out of a legitimate line drag.
      // P-UI-100 (2026-09-22): and it is now the SHARED owner, so the step-1 pair
      // is released by the same press — the two hand-set lines answer one law, and
      // a UI press that keeps holding the red handles would drag the ladder's own
      // step-1 line along with the card.
      if(pressStart && g_DragOwner != DRAG_NONE) HandLinesDropAll();
      if(p15ring + p15panel + p15hold >= P_P4_MOVE_WARN_MS)
         _LOG_GATE_W Print("[W][PERF] mouse move breakdown: ring=", (int)p15ring, "ms panel=",
               (int)p15panel, "ms hold=", (int)p15hold, "ms");
      return;
   }

   if(id == CHARTEVENT_CLICK)
   {
      int cx = (int)lparam, cy = (int)dparam;
      g_LastUIX = cx;
      g_LastUIY = cy;
      // Classify the release BEFORE BkHoldOnBoxUp clears the latch: a button-up
      // far from its press-down is a drag end (read s_BkHoldX/Y while live —
      // disarmed-after-fire reads as "no press", covered by fireRel instead).
      bool dragRel = (s_BkHoldMs != 0 &&
                      (MathAbs(cx - s_BkHoldX) > BK_CLICK_SLOP ||
                       MathAbs(cy - s_BkHoldY) > BK_CLICK_SLOP));
      bool fireRel = s_BkFireReleasePending;   // the opening hold's own release
      s_BkFireReleasePending = false;          // one-shot — every CLICK consumes
      MousePressStart(false);      // button-up — resync the rising-edge detector
      s_PnlClickActed = false;     // P-UI-75a: a press echo cannot outlive its own
                                   // press — a release resyncs EVERY edge witness
      ChartPointerFinalizeOnUps(); // finalize every gesture reliably
      BkHoldOnBoxUp();             // box-hold release opens NOTHING (mid-hold already fired)
      // P-UI-40c: this release is one we already acted on, and it never reaches
      // HandleButtonClick's `if(g_LongPressFired)` guard - so the long-press
      // latch dies here (its own gesture is over) instead of eating the NEXT
      // click. See the note on UILongPressLatchClear.
      if(UIShouldSuppressClick()) { UILongPressLatchClear(); return; }   // release after a strip/drag/press action
      // Countdown tag = a chart object of its OWN layer: a plain left click on
      // it opens the ATR LABELS card, whose top rows are the countdown's own
      // settings (switch/color/size/gap). Right-click is left to the terminal.
      if(StringFind(sparam, "r") < 0 && LiveCountdownPointInside(cx, cy))
      {
         PnlOpen(2);
         UISuppressNextClick();   // the release that opened it must not double-act
         ChartRedraw();
         return;
      }
      // P-UI-74: the plain click is the card's second delivery channel too
      // (the cset cells / switch / band are coordinate controls whose objects
      // are bitmap skins — MT4 fires no OBJECT_CLICK for those at all).
      if(StringFind(sparam, "r") < 0 && PnlClickFallback(cx, cy)) return;
      // TV-like: an outside chart click dismisses the floating strip — but
      // never the gesture that opened it, never a drag-release, never a
      // right-click, and never a tap on its OWN box (the toolbar stays while
      // its object is selected — box clicks never reach here, BK owns them,
      // so re-hit-test the held box from pixels).
      bool onHeldBox = false;
      if(g_PnlOpen == 13 && g_BkMiniBox != "" && BaseKnotVisibleNow(g_BkMiniBox))
      {
         int hsw = 0; datetime hct = 0; double hcp = 0;
         if(ChartXYToTimePrice(0, cx, cy, hsw, hct, hcp) && hsw == 0 && hct > 0 && hcp > 0)
            onHeldBox = (BaseKnotBoxAt(hct, hcp) == g_BkMiniBox);
      }
      if(g_PnlOpen == 13 && !fireRel && !dragRel && !onHeldBox &&
         StringFind(sparam, "r") < 0 && !BkMiniStripPointInside(cx, cy))
         PnlCloseAll();
      return;
   }

   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      g_LastUIX = (int)lparam;
      g_LastUIY = (int)dparam;
      MousePressStart(false);
      // P-UI-227 (2026-11-05): a foreign drag in progress (user measuring with
      // cursor on a rectangle/line) must not open any panel on release. The
      // terminal reports CHARTEVENT_OBJECT_DRAG for the dragged object;
      // GestureForeignMotion marks it. If the release lands while the
      // heartbeat is live, the click that follows is the drag's own tail,
      // not a button press.
      if(GestureGrabBlocked()) return;
      s_PnlClickActed = false;     // P-UI-75a: same resync on the object-click leg
      ChartPointerFinalizeOnUps();
      BkHoldOnBoxUp();             // box-hold release opens NOTHING (mid-hold already fired)
      s_BkFireReleasePending = false;   // release over an object ends the opening gesture too
      // P-UI-40c: the long-press release lands HERE (suppressed), not in
      // HandleButtonClick - clear the latch with its gesture (see the note on
      // UILongPressLatchClear).
      if(UIShouldSuppressClick()) { UILongPressLatchClear(); return; }   // release after a drag/long-press
      // P-PERF-26: ONE PRESS, THREE OWNERS - and the event ledger could only say
      // "the UI half owns it". A ring/panel press is the interaction the user
      // repeats most (every show/hide switch is one), so each owner is timed and
      // the line appears only when the press blows the budget.
      uint p26t = GetTickCount();
      int flags = HandleButtonClick(sparam);
      uint p26btn = GetTickCount() - p26t; p26t = GetTickCount();
      flags |= PnlHandleClick(sparam, (int)lparam, (int)dparam);
      uint p26pnl = GetTickCount() - p26t; p26t = GetTickCount();
      if(flags != REFRESH_NONE) ApplyRefreshFlags(flags);
      uint p26apply = GetTickCount() - p26t;
      if(p26btn + p26pnl + p26apply >= P_P4_CLICK_WARN_MS)
         // P-PERF-26b: the three phases said WHERE the time went but not WHICH
         // control asked for it, so a 531 ms press could not be reproduced. The
         // control name turns the next log line into a target.
         _LOG_GATE_W Print("[W][PERF] click breakdown: button=", (int)p26btn, "ms panel=",
               (int)p26pnl, "ms apply=", (int)p26apply, "ms control=", sparam);
      return;
   }

   // TV "Add text" commit: ENTER in the card-12 TEXT field fires ENDEDIT.
   if(id == CHARTEVENT_OBJECT_ENDEDIT)
   {
      int ei, er; string ek;
      ParsePnlName(sparam, ei, er, ek);
      // P-UI-91: the palette's HEX field gets the same treatment card 12 gets.
      // It was invisible here - the branch below only matches `ei == 12 &&
      // ek == "ED"` - so pressing Enter in the hex field did nothing at all and the
      // colour stayed uncommitted until the user happened to click another palette
      // control. FlushPalHex() clears g_PalHexFocus itself and applies the colour,
      // so the EventHandlers hotkey guard is released on the same event.
      if(g_PalOpen && sparam == g_UI.btnPrefix + "Pal_hex")
      {
         FlushPalHex();
         ChartRedraw();
         return;
      }
      if(ei == 12 && ek == "ED")
      {
         string t = ObjectGetString(0, sparam, OBJPROP_TEXT);
         g_BkTextFocus = false;
         if(g_BkMiniBox != "" && BaseKnotFind(g_BkMiniBox) >= 0)
         {
            BaseKnotSetText(g_BkMiniBox, t);
            RefreshDisplay(REFRESH_BUFFERS);
         }
         ChartRedraw();
      }
      return;
   }

   if(id == CHARTEVENT_OBJECT_DRAG)
   {
      // P-UI-48: a native drag that is NOT the line's own belongs to another
      // selectable object of ours - a BaseKnot box, whose handle IS its
      // OBJPROP_SELECTABLE and whose drag is MT4's. MT4 moves EVERY selected
      // object, so the line must not be selected while a box is being dragged,
      // or the box drag re-anchors the TH start price behind the user's back.
      // The line's own drag is excluded by NAME (its selection is what drives
      // the live update). One string compare; the write is guarded inside the
      // owner.
      if(sparam != g_customPriceHorizontalLineName) ClearCustomPriceSelection();
      // Real-time strip follow: the held box's drag reaches here in the SAME
      // event the domain used to re-sync the children (consumed ≠ hidden —
      // the entry forwards every event to both handlers). String pre-check
      // first (free), syscalls only on a hit; 30ms throttle + 4px dead band
      // inside BkStripFollow keep drag storms cheap (throttled, explicit list).
      if(g_PnlOpen == 13 && g_BkMiniBox != "" &&
         sparam == BaseKnotBoxName(BaseKnotPrefix(g_BkMiniBox)))
      {
         static uint s_BkFollowMs = 0;
         uint nowF = GetTickCount();
         if(nowF - s_BkFollowMs >= 30) { s_BkFollowMs = nowF; BkStripFollow(); }
      }
      int flags = PnlHandleDrag(sparam, g_LastUIX);
      // P-UI-145 (2026-10-13): OUR OWN CONTROL, NATIVELY DRAGGED. The terminal
      // grabs a selectable object on the press that lands on it (P-UI-48's own
      // measurement, BaseKnot_Base.mqh:848), and every card/palette control is
      // born selectable for the name router — so a hand that travels 3–10 px
      // over a swatch, a tab or the × native-drags THAT BUTTON off its seat.
      // The seat is written back and the selection dropped in the same event
      // the terminal reports the drag, so the displacement never lands. Spared
      // by name: the mixer knobs (`mknb`) ARE the drag. A live card carry has
      // already written the absolute seat through the batch above (and taught
      // the registry the same number), so the two writers agree by
      // construction rather than by hope.
      if(StringFind(sparam, g_UI.btnPrefix) == 0 && StringFind(sparam, "mknb") < 0)
         PnlSeatRevert(sparam);
      if(flags != REFRESH_NONE) ApplyRefreshFlags(flags);
      return;
   }

   if(id == CHARTEVENT_KEYDOWN)
   {
      int key = (int)lparam;
      //--- P-KEY-BK-01 (2026-11-04) — THE BASE KNOT'S THIRD DOOR, AND IT IS THE SAME
      //--- OWNER. The tool could only be armed from the ring's base-knot seat
      //--- (`CircArmBaseKnot`, BiotakMenu_C.mqh) or the strip's cell; a hand on the
      //--- keyboard had nothing, so the user asked for a shortcut. This branch is a
      //--- DOOR, never a second arm path: the press runs `CircArmBaseKnot()` — hides the
      //--- ring, closes a stale card, yields the ray/path, locks the chart, arms — and a
      //--- second press runs `BaseKnotExitToMenu()`, the ring's own OFF (cancel + ring
      //--- back). A second copy of those steps is how the ring and the key would drift.
      //--- ITS OWN FENCE: the palette's hex field and the box's TEXT field own every
      //--- letter while focused, and EventHandlers' fence returns from ITS handler only
      //--- (this one still runs on the same event) — so the question is asked here too.
      //--- A live TH3/leg session is not pre-empted (CircArmPath's own guard): the key
      //--- answers nothing rather than arming a second modal gesture under it.
      if(!g_PalHexFocus && !g_BkTextFocus && !AnyStripTextFieldFocused() && !g_PalOpen &&
         IsHotkeyPressed(lparam, sparam, inpBaseKnotKey))
      {
         if(BaseKnotSessionActive())
         {
            BaseKnotExitToMenu();   // the ESC/right-click OFF, one owner
            DrawStripDiagEmit("[keys] baseknot key=\"" + inpBaseKnotKey + "\" press -> cancel, ring back");
            ChartRedraw();          // a user action flushes its own frame (P-DRAW-127)
            return;
         }
         if(!TH3SessionActive() && !LegMeasureSessionActive())
         {
            CircArmBaseKnot();      // the ring seat's own function — arm is one owner
            DrawStripDiagEmit("[keys] baseknot key=\"" + inpBaseKnotKey + "\" press -> armed");
            return;                 // CircArmBaseKnot redraws itself
         }
      }
      if(key == PNL_KEY_ESC)
      {
         if(g_PalOpen) { PalHandleKey(PNL_KEY_ESC); return; }
         // TV-like: Esc closes the open ▾ dropdown first, the panel second.
         if(g_PnlOpen == 13 && g_BkDd != 0) { BkDdClose(); ChartRedraw(); return; }
         if(g_PnlDdItem >= 0) { PnlDdClose(); ChartRedraw(); return; }
         if(g_PnlOpen >= 0) { PnlCloseAll(); return; }
      }
      else
      {
         PalHandleKey(key);
      }
      return;
   }

   if(id == CHARTEVENT_CHART_CHANGE)
   {
      // P-PERF-16: the chart rect can have changed (resize, DPI, window). Drop the
      // cached UI metrics here so the first reader after this event re-reads the
      // size once, instead of every hit test re-reading it.
      CircUIMetricsInvalidate();
      // P-UI-140: and the two STORED places re-derive themselves from their fractions
      // BEFORE anything paints them, so a resize / maximize / restore / DPI change
      // lands on this frame instead of waiting for the 250 ms safety pass. This is
      // the scenario the report names first; the timer line covers a missed event.
      CircHomesRefresh();
      if(g_UI.menuVisible) UpdateCircularMenuPosition();
      // P-UI-93: and the event a DPI change is most likely to arrive on (a window
      // dragged to another monitor is resized by the terminal first). The probe is
      // time-gated, so a resize/zoom storm costs one compare per event; a real
      // change rebuilds every surface from the new metrics. It sits AFTER the pair
      // above on purpose: the rebuild re-derives the ring's geometry itself, and
      // the metrics invalidation is the contract this branch already declares
      // (probe-budget-audit's `chart change stops invalidating` seed anchors on it).
      if(PnlDpiPoll() || PnlDpiRebuildOwed()) UIRebuildForMetrics();   // P-COLD-13: owed spends on the first drag-free frame
      if(PnlClampOpenPanel()) ChartRedraw();   // shrunken chart: keep header grabbable
      // P-UI-222: the palette is a POPUP of a surface, and the window that moved is
      // its window too. It was placed at open and never re-derived, so a shrink left
      // every swatch and the Done button clipped outside the chart. Same owner as the
      // open (`PalComputePos`), same rule as the ring/chip homes: re-derive, never
      // write a clamped value back.
      if(PalReclampOpen()) ChartRedraw();
      // P-PERF-02: pan/zoom changes what the HTF overlay must cover — re-check
      // its viewport cap on the event that moved the view, not on the next 1 s
      // timer probe (internally throttled, so a zoom storm stays cheap).
      if(g_UI.showHTF) HTFEnsureDrawn();
      return;
   }
}

//--- live sync: an open Step card follows mode changes made OUTSIDE the panel
// (E key / Tools ring). Change-guarded — PnlUpdateRow runs only on a flip,
// so the per-tick cost is one int compare. (Other hotkey/panel pairs have the
// same staleness by design; step is synced because its three writers are
// advertised as one setting.)
void PnlSyncOpenStepRow()
{
   static int s_LastMode = -1;
   int cur = (int)g_stepCalculationMode;
   if(cur == s_LastMode) return;
   s_LastMode = cur;
   // The mode reshapes the open Step card (each mode's own rows live below
   // the segments) — rebuild it, don't just refresh row 0.
   if(g_PnlOpen == 9) PnlOpen(9);
}

//==============================================================================
// P-UI-40 — THE PANEL FOLLOWS STATE IT DOES NOT OWN
//
// PnlSyncOpenStepRow above is the only sync of this kind that existed: a
// change-guard that notices g_stepCalculationMode moving under the open card.
// It answered the E/Tools half of the problem and left every other shared state
// unsynchronised — which is exactly the "some switches work, some don't" shape
// of the report. It is also the wrong shape to copy N times: one guarded
// comparison per shared state, per tick, forever.
//
// The generalisation: a writer that cannot repaint RAISES A REQUEST
// (RequestUISync, GlobalVariables — the hotkeys live in a file included before
// this one, and Lite has no panel at all), and the UI layer drains it here. The
// drain repaints what the ring and the open card DISPLAY, reading the same live
// values the rows already read, so nothing can disagree about a value and no
// state needs its own guard.
void PnlSyncOpenCard()
{
   if(g_PnlOpen < 0) return;
   if(g_PnlOpen == 13) { BkMiniRefresh(); return; }   // item 13 is one toolbar, not rows
   int rows = PnlRowsCount(g_PnlOpen);
   for(int r = 0; r < rows; r++) PnlUpdateRow(g_PnlOpen, r);
   // R-KEYCAP: the header .key cap shows (and now flips) the card's master, so
   // it follows a hotkey / ring toggle exactly like the row that owns the value.
   PnlKeycapSync(g_PnlOpen);
}

// The drain. Called from the event tail (so a hotkey is reflected in the SAME
// event) and from RefreshKitOnBar (so a path that misses the tail still settles
// within a tick). Consuming the request first is what keeps it idempotent: two
// drains cost one repaint.
void UISyncDrain()
{
   if(!UISyncRequested()) return;
   UISyncConsume();
   // The ring's own layer: item activity state + the badges derived from it.
   UpdateCircularItemStates();
   UpdateCircularBadges();
   PnlSyncOpenCard();
}

//+------------------------------------------------------------------+
//| Kit lifecycle entry points (called from Biotak Trigger TH3.mq4)  |
//+------------------------------------------------------------------+
void InitializeBiotakKit()
{
   InitializeUISupport();
}

void SaveBiotakKit()
{
   SaveUISupport();
}

// P-UI-142: snapshot the open surfaces at teardown START (Full entry calls this
// BEFORE PnlCloseAll/DeleteMenu clear the flags they would otherwise persist as
// closed). Plain Sets: teardown-time only, the teardown flush makes them durable.
// Lite owns no surfaces and never calls this (its unit has no panels/menu).
void SnapshotOpenSurfaces()
{
   GlobalVariableSet(GetGVName("PNLOPN"), (double)(g_PnlOpen == 13 ? -1 : g_PnlOpen));   // mini strip is box-bound: never reopened blind
   GlobalVariableSet(GetGVName("TOOLS"), g_ToolsOpen ? 1.0 : 0.0);
   // P-UI-146 (2026-10-13): AND THE DRAW STRIP'S OWN STATE — the strip is the one
   // surface the panels' restore (PNLOPN) never covered: it shut at every attach
   // and nothing brought it back, so «پنل رو باز میذارم، ری‌استارت، نمیاد سرجاش».
   // Five keys, per symbol+period (two charts of one symbol share the record, the
   // same granularity PNLOPN has), written here where the live statics are still
   // intact — DrawStripClose runs after this line and clears them:
   //   O open · N the served drawing's hash pair (a GV is a double; DSNamePack,
   //        DrawStrip_Head.mqh, is the ONE encoding) · G the gear tab · C its
   //        collapse · P the pin.
   // The pickers, the board and the palette popups are deliberately NOT in the
   // record: they are transient popups of a surface, not surfaces — a popup
   // reopened blind would float over a strip nobody asked for.
   const string sfx = "DS" + IntegerToString(Period());
   GlobalVariableSet(GetGVName(sfx + "O"), s_dsOpen ? 1.0 : 0.0);
   GlobalVariableSet(GetGVName(sfx + "N"), DSNamePack(s_dsObj));
   GlobalVariableSet(GetGVName(sfx + "G"), (double)(s_dsGear > 0 ? s_dsGear : 0));
   GlobalVariableSet(GetGVName(sfx + "C"), s_dsGearCollapsed ? 1.0 : 0.0);
   GlobalVariableSet(GetGVName(sfx + "P"), s_dsPinned ? 1.0 : 0.0);
}

// P-UI-142: reopen what the snapshot saw open — once, on the first tick after a
// FRESH attach (terminal restart / re-add). A timeframe switch closes panels by
// design: the switch stamp is fresh then, so this stays out of its way. Item 13
// (box-bound mini strip) is never reopened blind; an already-open card wins.
void PnlRestoreSaved()
{
   // P-UI-227 (2026-12-11) - DO NOT RETIRE YOURSELF BEFORE DOING THE WORK.
   // 'done = true' used to be set on the FIRST call, before anything was read,
   // so one early frame - a cold attach where the saved global was not there
   // yet, or g_PnlOpen still -1 because the kit had not seated the panel -
   // settled the restore for the whole life of the chart and the panel stayed
   // shut. The strip's twin (DrawStripStateRestore) was rewritten for exactly
   // this reason and retries five times; both are driven from the same
   // RefreshKitOnBar, so the asymmetry was the bug. Retry the same five times,
   // then settle: a panel the user never had must not be waited on forever.
   static int tries = 0;
   if(tries >= 5) return;
   // P-COLD-16 (both trees): retries are not spent against an unmeasurable
   // box - at a cold attach five tries burn while the window is still 0,
   // and PnlOpen then clamps the place against the 1920 fallback.
   { int rcw = 0, rch = 0; if(!HomeChartSizeRaw(rcw, rch)) return; }
   if(g_PnlOpen >= 0) { tries = 5; return; }          // already open: nothing to restore
   string vn = GetGVName("PNLOPN");
   if(!GlobalVariableCheck(vn)) { tries++; return; }   // not written yet: ask again next bar
   int want = (int)GlobalVariableGet(vn);
   if(want < 0 || want >= PNL_COUNT || want == 13) { tries = 5; return; }
   string stamp = "Biotak_LastTFSwitch_" + GetCachedChartIdStr();
   datetime nowT = TimeCurrent();
   if(nowT > 0 && GlobalVariableCheck(stamp))
   {
      datetime lastSw = (datetime)GlobalVariableGet(stamp);
      if(lastSw > 0 && (nowT - lastSw) <= 20) { tries = 5; return; }   // a switch just closed these: stay closed
   }
   tries = 5;
   PnlOpen(want);
}

//--- P-UI-146 (2026-10-13) — THE STRIP COMES BACK THE WAY IT WAS LEFT.
//--- The strip's open state is the snapshot `SnapshotOpenSurfaces` writes at
//--- teardown START (O/N/G/C/P), and this is its restore — once, on the first
//--- tick after a FRESH attach, under exactly the gate `PnlRestoreSaved` uses
//--- (an already-open strip wins; a fresh timeframe switch stays closed, because
//--- the stamp above proves the teardown that just ran was a switch).
//---
//--- The served drawing is identified by its hash pair: the name rides the
//--- record as a double (`DSNamePack`), the chart is walked ONCE to find the
//--- name that packs to the same pair, and a match is still verified with
//--- `DrawKindOf` before anything opens — a drawing the user deleted, renamed
//--- or never had simply leaves the strip shut, which is the only correct
//--- answer for a target that is no longer there.
//---
//--- What comes back: the strip at its home (`DrawStripOpen` wears it), the gear
//--- tab that was open with its collapse, and the pin. What deliberately does
//--- NOT: the pickers, the colour board and the palette popup — transient
//--- popups of the surface, reopened by a tap, not by a layout.
void DrawStripStateRestore()
{
   static bool done = false;
   static int tries = 0;
   static uint lastTry = 0;
   if(done) return;
   if(tries >= 5) { done = true; return; }
   const uint nowMs = GetTickCount();
   if(lastTry != 0 && (nowMs - lastTry) < 1000) return;
   if(s_dsOpen) { done = true; return; }      // a click already opened one �?" it wins
   const string sfx = "DS" + IntegerToString(Period());
   string kO = GetGVName(sfx + "O");
   if(!GlobalVariableCheck(kO)) { done = true; return; }
   if(GlobalVariableGet(kO) < 0.5) { done = true; return; }   // it was left shut: nothing to bring back
   string stamp = "Biotak_LastTFSwitch_" + GetCachedChartIdStr();
   datetime nowT = TimeCurrent();
   if(nowT > 0 && GlobalVariableCheck(stamp))
   {
      datetime lastSw = (datetime)GlobalVariableGet(stamp);
      if(lastSw > 0 && (nowT - lastSw) <= 20) { done = true; return; }   // a switch just closed it: stay closed
   }
   string kN = GetGVName(sfx + "N");
   if(!GlobalVariableCheck(kN)) { done = true; return; }
   const double want = GlobalVariableGet(kN);
   if(want < 0.0) { done = true; return; }
   string target = "";
   const int total = ObjectsTotal(0, -1, -1);
   for(int i = 0; i < total; i++)
   {
      string nm = ObjectName(0, i, -1, -1);
      if(nm == "") continue;
      if(!DSNameMatches(want, nm)) continue;
      if(ObjectFind(0, nm) < 0) continue;
      if(DrawKindOf(nm) == DK_NONE) continue;   // not a drawing this strip serves
      target = nm;
      break;
   }
   // P-UI-146d: the first frames after attach can run before a drawing is
   // enumerable or before the window can hold the strip. Retry that miss a
   // bounded five times, one second apart; a drawing that is really gone (or a
   // permanent open failure) stops at the same ceiling instead of scanning for
   // the life of the chart.
   if(target == "")
   {
      tries++;
      lastTry = nowMs;
      return;                                  // not enumerable yet, or gone/renamed
   }
   // P-UI-146c: the PIN is read and written BEFORE the open, because DrawStripOpenAt
   // keeps the pin it finds (`keepPin`) and paints at the end of that same pass. A pin
   // restored after the open would leave the first frame's icon and rim on the old
   // state; a gear tab may repaint later, but `gid==0` has no repaint at all.
   bool pin = false;
   string kP = GetGVName(sfx + "P");
   if(GlobalVariableCheck(kP)) pin = (GlobalVariableGet(kP) > 0.5);
   const bool oldPin = s_dsPinned;
   s_dsPinned = pin;
   if(!DrawStripOpen(target))
   {
      s_dsPinned = oldPin;
      tries++;
      lastTry = nowMs;
      return;
   }
   done = true;
   int g = 0;
   string kG = GetGVName(sfx + "G");
   if(GlobalVariableCheck(kG)) g = (int)GlobalVariableGet(kG);
   bool col = false;
   string kC = GetGVName(sfx + "C");
   if(GlobalVariableCheck(kC)) col = (GlobalVariableGet(kC) > 0.5);
   if(g > 0)
      DrawStripGearRestoreTab(g, col);   // the strip's OWN door: a repaint is a
                                         // REQUEST the strip spends (P-PAL-19f),
                                         // so the caller never paints its surface
}

//--- per-tick / per-bar UI refresh (HTF forming candle + menu badge sync)
//--- P-UI-75a: THE DRAG'S POLLED SHADOW — the tick/timer half of the grab.
//|     A press that never moved emits NO CHARTEVENT_MOUSE_MOVE (the P-BK-03
//|     trap `UILeftButtonDown` documents), and the button bit of `sparam` is a
//|     second witness that can be wrong on its own — so a drag reachable only
//|     from a fresh mouse-move press edge is dead for that whole gesture, which
//|     is the fourth report of the same shape. This runs beside `BkHoldPoll`
//|     (per tick + 250 ms timer) and can only ADD entries, never re-route one:
//|       * it arms ONLY while the physical button is down and the event latch
//|         never saw that press (`!g_MouseWasDown`) — a working event channel
//|         keeps its own gesture, always;
//|       * the grab itself is the SAME `PnlTryGrabMove` the press chain uses,
//|         so the control list, the palette exclusion and the claim cannot
//|         drift from it;
//|       * it steps through the SAME `PnlDragStep`, so the adaptive window and
//|         the single frame owner are shared, not duplicated;
//|       * it ends through the SAME `PnlDragFinish`, and it PINS the spot only
//|         when it can prove the card moved (a recovery path stays conservative
//|         — the `UILeftButtonUp` rule one gesture up).
//|     Cost when no drag is live: four reads.
//--- P-UI-127: STILL NOT CALLED, and that is the measurement, not a retirement:
//--- P-UI-75a measured 197 drags armed by the event channel against ZERO by this
//--- poll, so the per-tick KEYSTATE probe bought nothing (G-09 — the cheaper of
//--- two equal paths ships). Kept compiled: it is the one path to a drag whose
//--- press edge the terminal never delivered.
void PnlDragPoll()
{
   if(g_PnlMoveItem >= 0)
   {
      // The release MT4 never reported (cursor held still, focus lost, another
      // chart). Both KEYSTATE conventions must agree it is free (P-UI-73a) —
      // TWICE in a row (P-UI-78): a single up-reading is a rumour, the probe
      // flickers mid-gesture (P-BK-05) and one agreement murdered live drags
      // mid-press. A real release spans many passes, and the event path plus
      // the CLICK finalizer usually finish first anyway — so this costs a live
      // drag nothing and a real release at most one poll period.
      // P-UI-83: TWO witnesses again — the probe AND the event bit's recency (see
      // the P-UI-83 block above PnlPointerQuiet). This rule was the OTHER way a
      // live press died: on a terminal whose probe always reads "free", the
      // poll's second pass (a tick or the 250 ms timer) executed every drag it
      // had not armed — 253-500 ms per press, exactly what the ledger shows. A
      // gesture whose event channel is still delivering down-readings is live,
      // whatever the probe says about the button.
      if(UILeftButtonUp() && PnlPointerQuiet())
      {
         if(!s_PnlPollUpArmed) { s_PnlPollUpArmed = true; return; }
         s_PnlPollUpArmed = false;
         PnlDragFinish(s_PnlMoveMoved, s_PnlMoveMoved);
         return;
      }
      s_PnlPollUpArmed = false;
      PnlDragStep(g_LastUIX, g_LastUIY);   // apply what the event channel missed
      return;
   }
   if(g_PnlOpen < 0 || g_PnlOpen == 13) return;
   if(g_PnlDragItem >= 0 || g_PalMixDrag > 0) return;   // another panel gesture owns it
   if(g_DragOwner != DRAG_NONE) return;                 // the ring / orb owns it
   if(g_MouseWasDown) return;      // the event channel saw this press: its gesture
   if(s_PnlClickActed) return;     // a control already consumed this gesture
   if(!UILeftButtonDown()) return;
   if(!PnlTryGrabMove(g_LastUIX, g_LastUIY,true)) return;
   _LOG_GATE_W Print("[W][PERF] panel drag armed by the poll (no mouse-move press edge)");
}

void RefreshKitOnBar()
{
   // Called from OnCalculate AND OnTimer — i.e. on every tick twice.
   PnlRestoreSaved();   // P-UI-142: once — reopens the teardown snapshot's panel, if any
   LegMeasureUpgradeRetry();   // P-COLD-15: normalise legs deferred at a cold attach (one bool test when nothing is owed)
   DrawStripStateRestore();   // P-UI-146: once — the strip, its gear tab and its pin, same gate
   // RefreshUIPerTick() already self-throttles (500ms + change guards), so
   // this is a straight pass-through; kept as a seam for future bar-only work.
   RefreshUIPerTick();
   BkHoldPoll();   // stationary-press hold needs key-state polling (no event exists for it)
   CpHoldPoll();   // P-UI-101: the custom price line's own hold, same zero-move backup
   DrawStripHoldSelectPoll();   // P-UI-113g: restore native selection after MT4's release
   BoxExtrasPump();             // P-DRAW-21/22: box mid follow + extend steps (2s/new-bar throttled)
   // P-UI-127: the card drag's polled shadow stays out, on its own measurement
   // (P-UI-75a): it armed ZERO of that session's 197 drags (the terminal's
   // KEYSTATE probe never reads "down", P-UI-83) while its per-tick probe was
   // the feature's ONLY always-on cost. The event channel arms every real drag,
   // so serving the poll too is exactly the «هزینه اضافی» the user removed. The
   // function stays below; restore = uncomment this call.
   // PnlDragPoll();  // P-UI-75a: the same net for the card drag (one press contract)
   PnlSyncOpenStepRow();   // open Step card follows E/Tools changes (change-guarded)
   UISyncDrain();          // P-UI-40: hotkey-raised requests settle here too
   BkMiniStripHeal();      // strip closes itself when its box vanished (R-BKSTRIP)
   // P-UI-93: the display is a measurement too. The tick/timer pump is where a
   // DPI change that emits NO chart event is still caught (a Windows scale
   // change with the window in place); the probe is 2 s-gated, and the rebuild
   // happens only when the value really moved.
   if(PnlDpiPoll() || PnlDpiRebuildOwed()) UIRebuildForMetrics();   // P-COLD-13: owed spends on the first drag-free frame
   // P-ANCHOR-LAST-MOVE: the strip's LAST OBJECT cell is the ONE seat whose state
   // is not an object property, so its tap can only ASK (`DrawStripRefreshAsk`) —
   // and nothing took the ask, so a leg's strip kept reading `read` at its tip and
   // never moved to the anchor the user had just armed («توی نوار استریپش last
   // object هم باش ... برای اینجا هم باشه»). The take lands on this clock (the
   // strip is include 105, this one 130) and asks the ONE dispatcher; the two
   // readers of `CalcAnchorAt()` — the TH3 captions and the ATR labels — rebuild
   // in that pass. One bool read while nothing is asked.
   if(DrawStripRefreshTake()) ApplyRefreshFlags(REFRESH_TH3 | REFRESH_LABELS);
}
#endif // BIOTAK_PANELS_LIFE_MQH
