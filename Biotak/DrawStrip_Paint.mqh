// DrawStrip_Paint.mqh - DrawStrip split 2026-09-29: exact lines 5339-6238 of DrawStrip.mqh, byte-identical, zero renames.
#ifndef DRAW_STRIP_PAINT_MQH
#define DRAW_STRIP_PAINT_MQH

//--- two latches: the picker sweep owes ONE pass per open, the cell tail one per count change.
static bool s_dsPaintPickOwed = false;
static int  s_dsPaintCellN = -1;

//--- ONE painter, called on open and after every tap: reads the held object and
//--- writes only what changed (the guarded-write law of this codebase), and asks
//--- for a repaint only when something really moved (P-DRAW-09d).
void DrawStripPaint()
{
   #ifdef DEBUG_BUILD   // P-PERF-179: the AFTER walk exists only to feed the silent channel
   if(s_dsDiagAfter == 1) DrawStripDiagAfterRun();   // P-LOG-8: the next pass re-walks the dump's own name list
   #endif
   //--- P-DRAW-120 (2026-10-01): this line was BELOW the gate, so P-DRAW-42's own
   //--- promise ("NO ORPHAN SURVIVES A REATTACH ... one sweep, once per session, at
   //--- the first paint") only held for a session whose FIRST paint happened with the
   //--- strip open — the one case that never needs it. A chart reloaded with nothing
   //--- open (every byte of this unit's state resets while `PnlDrawS_*` stays) painted
   //--- nothing, swept nothing, and left the previous instance's family on screen as
   //--- the half-drawn panel of the 2026-10-01 report. The sweep is one flag read after
   //--- the first call and belongs to the paint that runs at all, closed or open.
   DrawStripOrphanSweep();
   // P-UI-226 (2026-11-05): every paint re-asserts the close path. A panel can
   // be open while the strip is closed (gear opened, then strip closed via
   // delete/toggle on the served drawing); the gear family would float with
   // s_dsOpen==false and never be reaped (the screenshot: STYLE/COLOR panel
   // with no strip, its X dead because the click router requires s_dsOpen).
   if(!s_dsOpen || s_dsObj == "")
   {
      if(s_dsGear != 0 || s_dsGRN > 0 || s_dsGGN > 0) DrawStripGearClose();
      return;
   }
   if(s_dsKind == DK_NONE || ObjectFind(0, s_dsObj) < 0)
   { DrawStripDiagEmit("[drawstrip] close: paint found no object obj=\"" + s_dsObj + "\" kind=" + IntegerToString((int)s_dsKind)); DrawStripClose(); return; }
   // P-DRAW-08c: the strip is the indicator's surface, so the indicator's own
   // hide-all (the F key) hides it too — a toolbar left floating over a chart the
   // user just muted is the same complaint as a label that stays lit.
   if(IsIndicatorHidden()) { DrawStripDiagEmit("[drawstrip] close: indicator hidden (F) obj=\"" + s_dsObj + "\""); DrawStripClose(); return; }
   // P-DRAW-08f: and a drawing the user put away ON THIS TIMEFRAME (the terminal's
   // own "hide on this period", which is OBJPROP_TIMEFRAMES) must not leave a
   // toolbar floating over nothing — the strip serves what is on screen.
   if((long)ObjectGetInteger(0, s_dsObj, OBJPROP_TIMEFRAMES) == OBJ_NO_PERIODS)
   { DrawStripDiagEmit("[drawstrip] close: drawing masked off this timeframe obj=\"" + s_dsObj + "\""); DrawStripClose(); return; }
   s_dsN = DrawStripQuickCount(s_dsKind);
   bool dirty = false;

   //--- P-LOG-10 (2026-10-02): THE REBIRTH ANSWER. A 9-slice plate the !fits purge
   //--- took down while its content lived is answered HERE — at the very top of the
   //--- next pass, before ANY painter runs — with one purge of the whole UI family.
   //--- Every painter below re-creates what it owns from the state it already holds,
   //--- plate-first, so nothing can be born over content again.
   if(s_dsSkinPlateDied)
   {
      s_dsSkinPlateDied = false;
      ObjectsDeleteAll(0, "PnlDrawS_", -1, -1);
   }

   //--- the plate: the cards' own skin when it fits (P-DRAW-29), the legacy
   //--- flat rect when the layout cannot be skinned — created once, guarded
   //--- after (X, Y, W, H all drift).
   dirty |= DrawStripSkinPaint();
   string bg = DrawStripBgName();
   if(!DrawStripSkinFits())
   {
      if(ObjectFind(0, bg) < 0)
      {
         //--- P-DRAW-101 (2026-09-30) — A PLATE THAT WILL NOT BUILD IS NOT A REASON
         //--- TO BUILD NOTHING. This was `if(!ObjectCreate(...)) return;`, and the
         //--- `return` is the whole painter: one refused object name (the terminal's
         //--- own object budget, a name already taken by a chart that died dirty)
         //--- took the grip, the badge, the quick cells, the actions, the colour
         //--- board, its RECENT band, the HEX field, the opacity bar, the popover,
         //--- AND the two calls at the bottom that place, plate and paint the gear
         //--- panel — with `dirty` never reaching ChartRedraw, so the frame before it
         //--- stayed frozen. Three surfaces to nothing, over one rectangle label.
         //--- The plate is the one piece that may be missing; everything after it
         //--- degrades to the previous look, which is what the guarded writes below
         //--- already are (a write aimed at a name the chart does not carry answers
         //--- nothing and costs one read).
         if(ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0))
         {
            ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
            ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, DrawStripPlateFill());

            ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
            ObjectSetInteger(0, bg, OBJPROP_COLOR, DSTRIP_CLR_LINE);
            ObjectSetInteger(0, bg, OBJPROP_WIDTH, 1);
            ObjectSetInteger(0, bg, OBJPROP_BACK, false);
            ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
            ObjectSetInteger(0, bg, OBJPROP_ZORDER, Z_STRIP);
            dirty = true;
         }
      }
      //--- P-DRAW-122 (2026-10-01): the flat plate's rung and back flag are re-asserted
      //--- every paint, beside the geometry above. The rect is created once and guarded
      //--- after, so a plate that survives a reattach kept the rung of the OLD instance
      //--- while every painter on top was born again — the strip's own body under its
      //--- own plate. Compare-guarded; a still frame writes nothing.
      dirty |= DrawStripSetInt(bg, OBJPROP_ZORDER, Z_STRIP);
      dirty |= DrawStripSetInt(bg, OBJPROP_BACK, false);
      dirty |= DrawStripSetInt(bg, OBJPROP_XDISTANCE, s_dsX);
      dirty |= DrawStripSetInt(bg, OBJPROP_YDISTANCE, s_dsY);
      dirty |= DrawStripSetInt(bg, OBJPROP_XSIZE, s_dsW);
      dirty |= DrawStripSetInt(bg, OBJPROP_YSIZE, s_dsH);
   }

   int rowY = s_dsY + DSTRIP_PAD;
   //--- grip (drag) + badge (kind xN, info only).
   string hg = DrawStripGripName();
   string tipGrip = "Drag to move the strip";
   dirty |= DrawStripBtn(hg, s_dsX + DSTRIP_PAD, rowY, DSTRIP_CELL, DSTRIP_CELL,
                         DrawStripPlateFill(), DSTRIP_CLR_LABEL, DrawStripPlateFill(), "", tipGrip);
   dirty |= DrawStripFace(DrawStripGripIconName() + "C", s_dsX + DSTRIP_PAD, rowY,
                          DSTRIP_CELL, DSTRIP_CELL, "::Files\\Icons\\pnl_chip.bmp", tipGrip);
   dirty |= DrawStripFace(DrawStripGripIconName(), s_dsX + DSTRIP_PAD, rowY,
                          DSTRIP_CELL, DSTRIP_CELL, "::Files\\Icons\\bk_grip.bmp", tipGrip);
   string badgeTip = "This toolbar serves " + DrawStripTitle() +
                     " — hold the left button on a drawing to bring it up, click away to dismiss" +
                     DrawStripTipScope();
   // P-DRAW-66: the badge's band is the quick row — its ink sits on the row's own
   // centre (the retired writer put it 5px above it) and speaks the title rung.
   dirty |= DrawStripLblIn(DrawStripBadgeName(),
                           s_dsX + s_dsBadgeX, rowY, DSTRIP_CELL,
                           DrawStripTitle(), DSTRIP_CLR_LABEL, badgeTip, 9, true);
   //--- P-DRAW-66: the two group separators (identity | values | commands).
   for(int g = 0; g < 2; g++)
      dirty |= DrawStripRect(DrawStripSepName(g), s_dsX + s_dsSepX[g],
                             rowY + (DSTRIP_CELL - DSTRIP_SEP_H) / 2,
                             DSTRIP_SEP_W, DSTRIP_SEP_H, DSTRIP_CLR_LINE, Z_STRIP_ICON);

   //--- quick icon cells (icon-only; the colour cell is a swatch, no raster).
   //--- DIAG-135 (2026-10-02) — THE RARE ONE, CAUGHT BY ITS OWN PAINT.
   //--- User report: «بعضی وقتان … باکس اصلا رنگ نمیکره … گاهی به ندرت پیش میاد», and
   //--- then, asked to reproduce it: «الان من هر کاری میکنم اون حالت پیش نمیاد». That
   //--- pair is the whole shape of an intermittent, and it is not a bug to reproduce —
   //--- it is a bug to INSTRUMENT. MEASURED on the screenshot that came with it: THREE
   //--- cells whose interior measured EXACTLY the plate colour (nothing drawn at all),
   //--- and 148 px of empty row after them. The icons were deployed and had ink (both
   //--- measured, so neither), so the failure is not the art: it is a cell that PAINTED
   //--- NOTHING while the layout still reserved it.
   //--- So the paint checks its own invariant and writes the evidence the moment it is
   //--- false — whether or not anyone is looking, and months later. Three attempts at
   //--- this class already cost this project a day each (the `[BX…]` cuts); every one
   //--- of them guessed from a model while the live box disagreed. THE COST, honestly:
   //--- `res` and the seat are already in hand, so the check is a compare plus ONE
   //--- `ObjectFind` on the paint path — an interaction, never a tick — and the
   //--- signature is emitted once per DISTINCT state, so a healthy panel writes nothing
   //--- and a sick one writes one line instead of a flood. The file is flushed
   //--- (P-DRAW-126), so the answer is readable the next time it happens.
   string dsBad = "";
   int dsBadX = 0;
   int dsBadPainted = 0;
   //--- the LIVE row only; a slot past the count is swept once per count change (below).
   int dsLim = (s_dsN > DSTRIP_MAX_SLOTS ? DSTRIP_MAX_SLOTS : s_dsN);
   for(int i = 0; i < dsLim; i++)
   {
      string on = DrawStripObjName(i);
      string ic = DrawStripIconName(i);
      int slot = DrawStripQuickSlotAt(s_dsKind, i);
      if(slot < 0)
      {
          if(ObjectFind(0, on) >= 0) { ObjectDelete(0, on); dirty = true; }
          if(ObjectFind(0, ic) >= 0) { ObjectDelete(0, ic); dirty = true; }
          if(ObjectFind(0, ic + "C") >= 0) { ObjectDelete(0, ic + "C"); dirty = true; }
          if(ObjectFind(0, ic + "S") >= 0) { ObjectDelete(0, ic + "S"); dirty = true; }
          if(ObjectFind(0, ic + "C2") >= 0) { ObjectDelete(0, ic + "C2"); dirty = true; }
          if(ObjectFind(0, ic + "R") >= 0) { ObjectDelete(0, ic + "R"); dirty = true; }  // P-DRAW-64a2: the BORDER bar
          continue;
      }
      int x = s_dsX + s_dsCX[i];
      string res = DrawStripIconRes(slot, s_dsObj);
      string tip = DrawStripSlotTip(s_dsKind, slot, s_dsObj);
       //--- P-DRAW-64a (2026-09-27) — THE ONE COLOUR SEAT: A RING AROUND A CENTRE.
       //--- User order: «این دوتا باکس ... میشه یکی بشه» + «اونیکه برای رنگ بوردر
       //--- هستش رو ایکونش نباید وسط رنگی باشه باید دورش رنگ باشه». So the seat's own
       //--- button wears the BORDER colour and the nested 24px swatch wears the
       //--- interior's — the border really is AROUND — and a kind with no interior
       //--- shows the plate tone in the middle, i.e. a ring with a hole. Each layer
       //--- names its own role, because the hand lands on one of them (the tip and
       //--- the tap both read which).
      if(DrawStripIsColorSlot(slot))
      {
         bool merged = (slot == DRAW_SLOT_FILLCLR);
         //--- P-DRAW-64a2 (2026-10-02) — THE RING WAS 4 PIXELS OF TARGET. P-DRAW-64a
         //--- drew the border as the cell's 1px OUTLINE and the interior as the 24px
         //--- centre, so the seat named two roles and gave one of them a 32-24=4px
         //--- band: «از کجا رنگ بوردر رو عوض کنم» had no visible answer, and the only
         //--- other route was the popup's `cycle >>`, which walks all 29 product
         //--- targets. Two bars, each wearing ITS OWN colour and each half the cell,
         //--- is the same law with fair hands: the pointer lands on the mark it names.
         //--- The bars also stay INSIDE P-DRAW-66's budget (a whole 32x32 face of a
         //--- bright border colour is what it forbade; 28x13 is a third of that, and
         //--- it is less ink than the 24x24 centre it replaces).
         int sw = DSTRIP_SWATCH;   // B-05's 24px floor, the centre's own target
         int swx = x + (DSTRIP_CELL - sw) / 2, swy = rowY + (DSTRIP_CELL - sw) / 2;
         int bw = DSTRIP_CELL - 4, bh = (DSTRIP_CELL - 6) / 2;   // 28 x 13, 6px between
         int bx = x + 2, bty = rowY + 1, bby = rowY + 1 + bh + 6;
         //--- P-DRAW-BODY-UI: a single-role seat wears ITS OWN slot — the
         //--- handle's cell reads the handle, never the levels.
         bool isBody = (slot == DRAW_SLOT_BODYCOLOR);
         color bcol = DrawStripColorRead(s_dsObj, isBody ? DRAW_SLOT_BODYCOLOR : DRAW_SLOT_COLOR);
         color ccol = DrawStripColorFace(s_dsObj, DRAW_SLOT_FILLCLR);
         string rtip = DrawStripColorRingTip(s_dsObj, merged);
         string ctip = (merged ? DrawStripColorMidTip(s_dsObj) : rtip);
         if(isBody)
         {
            rtip = DrawStripSlotTip(s_dsKind, DRAW_SLOT_BODYCOLOR, s_dsObj);
            ctip = rtip;
         }
         bool bOpen = (s_dsPicker == (isBody ? DRAW_SLOT_BODYCOLOR : DRAW_SLOT_COLOR));
         if(merged)
         {
            //--- the cell, then TWO marks: the top bar is the BORDER's and the bottom
            //--- bar the INTERIOR's. Their names are the hit test's whole answer —
            //--- `DrawStripTap` asks the OBJECT the terminal reported, so a role can
            //--- never be guessed from a coordinate (P-DRAW-64a's own rule).
            dirty |= DrawStripBtn(on, x, rowY, DSTRIP_CELL, DSTRIP_CELL, DrawStripPlateFill(),
                                  DSTRIP_CLR_LABEL,
                                  bOpen ? DSTRIP_CLR_ACCENT : StrapRingInk(bcol, DSTRIP_CLR_PANEL),
                                  "", rtip);
            dirty |= DrawStripFace(ic + "C", x, rowY, DSTRIP_CELL, DSTRIP_CELL,
                                   bOpen ? "::Files\\Icons\\pnl_chip_gold.bmp"
                                         : "::Files\\Icons\\pnl_chip.bmp", rtip);
            dirty |= DrawStripBtn(ic + "R", bx, bty, bw, bh, bcol, DrawStripInkOn(bcol),
                                  (s_dsPicker == DRAW_SLOT_COLOR) ? DSTRIP_CLR_ACCENT
                                                                  : BioSwatchBorder(bcol, BIO_CLR_CARD),
                                  "", rtip);
            dirty |= DrawStripBtn(ic + "S", bx, bby, bw, bh, ccol, DrawStripInkOn(ccol),
                                  (s_dsPicker == DRAW_SLOT_FILLCLR) ? DSTRIP_CLR_ACCENT
                                                                    : BioSwatchBorder(ccol, BIO_CLR_CARD),
                                  "", ctip);
            if(ObjectFind(0, ic + "C2") >= 0) { ObjectDelete(0, ic + "C2"); dirty = true; }
            if(ObjectFind(0, ic) >= 0) { ObjectDelete(0, ic); dirty = true; }
            continue;
         }
         //--- one role only: the cell wears it whole, the centre stays the plate tone
         //--- (a ring with a hole), exactly as P-DRAW-64a left it.
         ccol = DrawStripPlateFill();
         ctip = rtip;
          //--- P-DRAW-66 — THE RING, NOT THE BLOCK. The seat's own button wore the
          //--- BORDER colour as its whole 32x32 face, so a bright border painted
          //--- 1024 px of pure red into a dark row (the crop that started this).
          //--- The cell is the plate's tone now and the border is its 1px OUTLINE —
          //--- the ring IS the rect's own border, so no bake was needed — with the
          //--- interior's swatch nested inside. 124 coloured px instead of 1024,
          //--- and the seat finally wears the same chip face as its neighbours (it
          //--- was the quick row's one ds_cell32).
          dirty |= DrawStripBtn(on, x, rowY, DSTRIP_CELL, DSTRIP_CELL, DrawStripPlateFill(),
                                DSTRIP_CLR_LABEL,
                                bOpen ? DSTRIP_CLR_ACCENT : StrapRingInk(bcol, DSTRIP_CLR_PANEL),
                                "", rtip);
          dirty |= DrawStripFace(ic + "C", x, rowY, DSTRIP_CELL, DSTRIP_CELL,
                                 bOpen ? "::Files\\Icons\\pnl_chip_gold.bmp"
                                       : "::Files\\Icons\\pnl_chip.bmp", rtip);
          dirty |= DrawStripBtn(ic + "S", swx, swy, sw, sw, ccol, DrawStripInkOn(ccol),
                                (s_dsPicker == DRAW_SLOT_FILLCLR) ? DSTRIP_CLR_ACCENT
                                                                  : BioSwatchBorder(ccol, BIO_CLR_CARD),
                                "", ctip);
          dirty |= DrawStripFace(ic + "C2", swx, swy, sw, sw, "::Files\\Icons\\ds_swatch24.bmp", ctip);
          if(ObjectFind(0, ic) >= 0) { ObjectDelete(0, ic); dirty = true; }   // the seat has no glyph
          continue;
       }
       color face = DrawStripPlateFill(), ink = DSTRIP_CLR_LABEL, rim = DrawStripPlateFill();
       bool chipOn = false;
       if(DrawStripSlotOn(slot, s_dsObj))
          chipOn = true;
       if(DrawStripHasPicker(slot))
          rim = (s_dsPicker == slot) ? DSTRIP_CLR_ACCENT : DSTRIP_CLR_PICK;
       else if(chipOn)
          //--- TV parity: an ON toggle wears the accent hairline (the preview's
          //--- `.scell.on{box-shadow:inset 0 0 0 1px rgba(255,194,71,.34)}`) on
          //--- top of the accent wash the chip below lays down.
          rim = DSTRIP_CLR_ACCENT;
       dirty |= DrawStripBtn(on, x, rowY, DSTRIP_CELL, DSTRIP_CELL, face, ink, rim, "", tip);
       dirty |= DrawStripFace(ic + "C", x, rowY, DSTRIP_CELL, DSTRIP_CELL,
                              chipOn ? "::Files\\Icons\\pnl_chip_gold.bmp" : "::Files\\Icons\\pnl_chip.bmp", tip);
       //--- S/C2/R exist only at a COLOUR index (painted there, deleted with the close): no probe.
       dirty |= DrawStripFace(ic, x, rowY, DSTRIP_CELL, DSTRIP_CELL, res, tip);
       dsBadPainted++;
       //--- DIAG-135: a raster seat MUST leave its glyph on the chart, and a seat with
       //--- no raster and no swatch is invisible BY CONSTRUCTION — which is exactly
       //--- what the screenshot measured. The first offender is named; the rest would
       //--- only repeat it.
       if(res == "" || ObjectFind(0, ic) < 0)
       {
          if(dsBad == "")
          {
             dsBad = "QUICKCELL slot=" + IntegerToString(slot) + " res=\"" + res + "\"";
             dsBadX = x;
          }
       }

   }

   //--- the tail past the live count: one sweep per COUNT CHANGE, never per frame.
   if(dsLim != s_dsPaintCellN)
   {
      s_dsPaintCellN = dsLim;
      for(int t = dsLim; t < DSTRIP_MAX_SLOTS; t++)
      {
         string ton = DrawStripObjName(t), tic = DrawStripIconName(t);
         if(ObjectFind(0, ton) >= 0) { ObjectDelete(0, ton); dirty = true; }
         if(ObjectFind(0, tic) >= 0) { ObjectDelete(0, tic); dirty = true; }
         if(ObjectFind(0, tic + "C") >= 0) { ObjectDelete(0, tic + "C"); dirty = true; }
         if(ObjectFind(0, tic + "S") >= 0) { ObjectDelete(0, tic + "S"); dirty = true; }
         if(ObjectFind(0, tic + "C2") >= 0) { ObjectDelete(0, tic + "C2"); dirty = true; }
         if(ObjectFind(0, tic + "R") >= 0) { ObjectDelete(0, tic + "R"); dirty = true; }
      }
   }

   //--- chrome actions: more / gear / pin / del.
   for(int a = 0; a < DSTRIP_ACT_N; a++)
   {
      string an = DrawStripActName(a), ai = DrawStripActIconName(a);
      int x = s_dsX + DrawStripActX(a);
      string tip = DrawStripActTip(a);
       color face = DrawStripPlateFill(), ink = DSTRIP_CLR_LABEL, rim = DrawStripPlateFill();
       bool chipOn = false;
       //--- P-DRAW-66: the chrome wears a rim ONLY while it is active (closed more
       //--- and gear were rimmed into a constant glow), and the bin wears the same
       //--- chip as its neighbours with the destructive INK as its only colour.
       if(a == DSTRIP_ACT_DEL) ink = DSTRIP_CLR_DEL_INK;
       if(a == DSTRIP_ACT_PIN && s_dsPinned) { rim = DSTRIP_CLR_ACCENT; chipOn = true; }
       if(a == DSTRIP_ACT_MORE && s_dsPicker == DSTRIP_MORE) { rim = DSTRIP_CLR_ACCENT; chipOn = true; }
       if(a == DSTRIP_ACT_GEAR && s_dsGear != 0) { rim = DSTRIP_CLR_ACCENT; chipOn = true; }
       dirty |= DrawStripBtn(an, x, rowY, DSTRIP_CELL, DSTRIP_CELL, face, ink, rim, "", tip);
       dirty |= DrawStripFace(ai + "C", x, rowY, DSTRIP_CELL, DSTRIP_CELL,
                              chipOn ? "::Files\\Icons\\pnl_chip_gold.bmp" : "::Files\\Icons\\pnl_chip.bmp", tip);
       string ares = DrawStripActRes(a);
      dirty |= DrawStripFace(ai, x, rowY, DSTRIP_CELL, DSTRIP_CELL, ares, tip);
      dsBadPainted++;
      //--- DIAG-135: the chrome row is the other half of the same screenshot — the
      //--- black square 148 px in was an ACTION cell, not a value cell, so the quick-row
      //--- check alone would have called the row healthy.
      if(ares == "" || ObjectFind(0, ai) < 0)
      {
         if(dsBad == "")
         {
            dsBad = "ACTCELL a=" + IntegerToString(a) + " res=\"" + ares + "\"";
            dsBadX = x;
         }
      }

   }

   //--- DIAG-135: one line per DISTINCT state, not one per paint. The signature carries
   //--- what the next run needs and nothing it would only re-derive: the kind, the
   //--- reserved-vs-painted count (the 148 px gap is a COUNT disagreement, so the count
   //--- is the fact), and the offending seat's own name and raster.
   if(dsBad != "")
   {
      string sig = IntegerToString((int)s_dsKind) + "|" + dsBad + "|" +
                   IntegerToString(s_dsN) + "|" + IntegerToString(dsBadX);
      if(sig != dsWitnessSig)
      {
         dsWitnessSig = sig;
         DrawStripDiagEmit("[drawstrip] ROWBLANK " + sig +
                           " painted=" + IntegerToString(dsBadPainted) +
                           " x=" + IntegerToString(dsBadX));
      }
   }
   else if(dsWitnessSig != "") dsWitnessSig = "";   // recovered: arm the line again next time

   //--- P-PAL-21 (2026-10-02) — FAMILY 2 IS THE COLOUR BOARD'S PLATE, and the board is
   //--- gone, so nothing paints family 2 any more. The probe stays, unconditional and
   //--- in the same place: one `ObjectFind` per paint, and a plate a PATH left behind
   //--- (or an older build left on this chart) can never sit under the strip again.
   //--- Same law as P-DRAW-75's, one answer stronger — there is no state to consult.
   if(ObjectFind(0, DrawStripBoardBgName()) >= 0)
      dirty |= DrawStripSkinPurgeAt(2);

   //--- popover block (ONE at a time).
   int contentW = s_dsW - 2 * DSTRIP_PAD;
   //--- P-PAL-21 (2026-10-02) — THE BOARD'S OWN BRANCH IS GONE. This was the whole
   //--- colour board: its plate, its header (grip, name, pin, close, the two role
   //--- segments, the page arrows and the «1/2»), the 8x8 grid, the RECENT band, the
   //--- HEX field, the opacity bar and the family captions with the HSV studio under
   //--- them. A colour seat cannot be the picker since P-PAL-19 — the quick row's
   //--- colour cell asks the CARDS' palette, and that popup's own TR track writes the
   //--- drawing's slot alpha (P-PAL-19) — so every pixel below was painted for a
   //--- surface no code path reaches. What remains is the list picker: the rows, the
   //--- chip, the rail and the MORE page.
   if(s_dsPicker != DSTRIP_PICK_NONE)
   {
      s_dsPaintPickOwed = true;   // this pass paints the family, so its close owes one sweep
      //--- P-PAL-21: the slot switch no longer has board chrome to drop.
      //--- P-DRAW-75: the board's plate goes with it, and the ONE decision above the
      //--- branches (family 2 lives iff a colour board is open) has already asked.
      for(int r = 0; r < DSTRIP_PICK_MAX; r++)
      {
         string pn = DrawStripPickName(r), pi = DrawStripPickIconName(r),
                pt = DrawStripPickLabelName(r), pc = DrawStripPickChipName(r),
                pr = DrawStripPickRailName(r);
         //--- P-DRAW-134: every template row's own ✕ rides the family too — the
         //--- button and its glyph face, swept with the row they belong to.
         string pd = DrawStripPickDelName(r), pj = DrawStripPickDelFaceName(r);
         if(r >= s_dsPN)
         {
            if(ObjectFind(0, pn) >= 0) { ObjectDelete(0, pn); dirty = true; }
            if(ObjectFind(0, pi) >= 0) { ObjectDelete(0, pi); dirty = true; }
            if(ObjectFind(0, pt) >= 0) { ObjectDelete(0, pt); dirty = true; }
            if(ObjectFind(0, pc) >= 0) { ObjectDelete(0, pc); dirty = true; }
            if(ObjectFind(0, pr) >= 0) { ObjectDelete(0, pr); dirty = true; }
            if(ObjectFind(0, pd) >= 0) { ObjectDelete(0, pd); dirty = true; }
            if(ObjectFind(0, pj) >= 0) { ObjectDelete(0, pj); dirty = true; }
            continue;
         }
         int py = s_dsY + s_dsPY[r];
         int px = s_dsX + DSTRIP_PAD;
         bool cur = DrawStripPopRowIsCur(r);
         string res = DrawStripPopRowRes(r);
         string txt = DrawStripPopRowText(r);
         string tip = DrawStripPopRowTip(r);
         bool dimmed = (s_dsPicker == DSTRIP_MORE && s_dsMoreKind[r] == DSTRIP_MK_UNDO && !s_duValid);
         color ink = dimmed ? DSTRIP_CLR_TITLE : DSTRIP_CLR_LABEL;
         if(s_dsPicker == DSTRIP_MORE && s_dsMoreKind[r] == DSTRIP_MK_APPLYALL)
            ink = DSTRIP_CLR_ACCENT;
         color popTone = StrapCellTone(s_dsPY[r], DSTRIP_STRIP_BODY_TOP, DSTRIP_STRIP_GRID_TOP, s_dsH);   // P-DRAW-69
         dirty |= DrawStripBtn(pn, px, py, contentW, DSTRIP_PICK_ROW,
                               popTone, ink, popTone, "", tip);
         dirty |= DrawStripFace(pr, px, py, 2, DSTRIP_PICK_ROW,
                                cur ? "::Files\\Icons\\pnl_rail_gold.bmp" : "", tip);
         if(res != "")
         {
            dirty |= DrawStripFace(pc, px, py + 10, 22, 22,
                                   cur ? "::Files\\Icons\\pnl_chip_gold.bmp" : "::Files\\Icons\\pnl_chip.bmp", tip);
            dirty |= DrawStripFace(pi, px - 2, py + 8, 26, 26, res, tip);
         }
         int labelX = px + (res == "" ? 12 : 32);
         //--- P-DRAW-134: a template row reserves the ✕'s seat in its label's fit —
         //--- text under a button reads as two controls fighting over one word.
         bool isTpl = (s_dsPicker == DSTRIP_MORE && s_dsMoreKind[r] == DSTRIP_MK_PRESET);
         dirty |= DrawStripLblIn(pt, labelX, py, DSTRIP_PICK_ROW,
                                 PnlFit(txt, 9, contentW - (labelX - px) - 12 -
                                        (isTpl ? DSTRIP_PICK_DEL_W : 0)),
                                 ink, tip, 9, true);   // P-DRAW-68: the cards' row label
         if(isTpl)
         {
            //--- the delete ITSELF: an OBJ_BUTTON at the row's far end, on the row's
            //--- own z rung so its native click is its own (Z_STRIP_OVER over the row
            //--- button's Z_STRIP_ICON), with the gold ✕ glyph above it — one shape in
            //--- the surface's two inks, exactly like the panel head's close.
            int dx = px + contentW - DSTRIP_PICK_DEL_W;
            int dy = py + (DSTRIP_PICK_ROW - DSTRIP_PICK_DEL_W) / 2;
            string tipd = "Delete \"" + txt + "\" from the list";
            dirty |= DrawStripBtnZ(pd, dx, dy, DSTRIP_PICK_DEL_W, DSTRIP_PICK_DEL_W,
                                   popTone, ink, popTone, "", tipd, Z_STRIP_OVER);
            dirty |= DrawStripFace(pj, dx, dy, DSTRIP_PICK_DEL_W, DSTRIP_PICK_DEL_W,
                                   "::Files\\Icons\\gl_x_gold.bmp", tipd);
         }
      }
   }
   else
   {
      //--- P-DRAW-75 (2026-09-28): the board's PLATE is taken by the ONE decision
      //--- above the branches, so this branch carries only the board's own CELLS.
      //--- P-DRAW-73 put the purge here, on a bool that could not see a plate; the
      //--- reported artefact is the empty 42px banded tower under the panel (ten
      //--- bands of family 2 at 328 wide, no content, nothing owning them).
      //--- the family is dead before this branch runs (DrawStripClosePicker deletes it): one pass per open.
      if(s_dsPaintPickOwed)
      {
         s_dsPaintPickOwed = false;
         for(int r = 0; r < DSTRIP_PICK_MAX; r++)
         {
            bool gone = false;
            if(ObjectFind(0, DrawStripPickName(r)) >= 0)
            { ObjectDelete(0, DrawStripPickName(r)); gone = true; }
            if(ObjectFind(0, DrawStripPickIconName(r)) >= 0)
            { ObjectDelete(0, DrawStripPickIconName(r)); gone = true; }
            if(ObjectFind(0, DrawStripPickLabelName(r)) >= 0)
            { ObjectDelete(0, DrawStripPickLabelName(r)); gone = true; }
            if(ObjectFind(0, DrawStripPickChipName(r)) >= 0)
            { ObjectDelete(0, DrawStripPickChipName(r)); gone = true; }
            if(ObjectFind(0, DrawStripPickRailName(r)) >= 0)
            { ObjectDelete(0, DrawStripPickRailName(r)); gone = true; }
            ObjectDelete(0, DrawStripPickGlassName(r));   // no painter owns it: no find needed
            //--- P-DRAW-134: the template rows' ✕ family dies with the popover it served.
            if(ObjectFind(0, DrawStripPickDelName(r)) >= 0)
            { ObjectDelete(0, DrawStripPickDelName(r)); gone = true; }
            if(ObjectFind(0, DrawStripPickDelFaceName(r)) >= 0)
            { ObjectDelete(0, DrawStripPickDelFaceName(r)); gone = true; }
            if(gone) dirty = true;
         }
      }
   }

   //--- P-DRAW-32: the SETTINGS PANEL — its own plate, at its own origin. Placed
   //--- FIRST (plate, head, tabs, rows and the carry all read one origin), then
   //--- painted; a shut panel takes its plate away with its controls.
   if(s_dsGear != 0)
   {
      //--- P-DRAW-73 (2026-09-28): the panel's plate and its content both read the
      //--- LAYOUT (`s_dsGearH` + the item arrays), and only a tap runs one. An open
      //--- panel with no layout would paint its controls onto a bare chart, so the
      //--- state is named once instead of being drawn wrong (F2: the log IS a channel).
      if(s_dsGearH <= 0)
      {
         static bool said = false;
         if(!said)
         {
            said = true;
            DrawStripDiagEmit("[drawstrip] panel open with no layout (gearH=" + IntegerToString(s_dsGearH) +
                  ") — a path changed the content without DrawStripLayout()");
         }
      }
      DrawStripPlaceGear();
      dirty |= DrawStripGearPlate();
      dirty |= DrawStripGearPaint();
   }
   else if(ObjectFind(0, DrawStripGearBgName()) >= 0)
   {
      //--- P-DRAW-75: the gate is the plate itself, not a flag about it (the
      //--- board's own decision above). It is owed nothing when it was never painted,
      //--- so the popover's own path still probes nothing it does not own.
      dirty |= DrawStripGearPurge();
      dirty |= DrawStripGearSkinPurge();
   }

   DrawStripPublishRect();   // P-DRAW-31: the cards' placement reads the plate here
   if(dirty) ChartRedraw();
}

//--- P-DRAW-20 (2026-09-24) — THE FRESH PLACEMENT IS THE DRAWING'S OWN CORNER.
//---
//--- User order: «به صورت پیش فرض استریپ در جای هوشمند ظاهر بشه». The hold that
//--- opens the strip fires ON the drawing, so the old +12/+12 CURSOR offset parked
//--- the plate on top of the very object it serves — and near the right/bottom
//--- edge the clamp then pushed it further onto that object, never off it. The box
//--- strip's own rule (P-BK-27) is the precedent this wears: THE TOOLBAR NEVER
//--- COVERS THE HANDLE IT BELONGS TO. P-DRAW-41 asks it ONE time only: from then
//--- on the plate wears its home and no placement runs.
//---
//--- P-DRAW-41 (2026-09-25) — THE HOME'S OWNERS. One reader pair and one clamp, so
//--- "where does the strip live" and "is it still reachable" each have one answer.
bool DrawStripHomeGet(int &x, int &y)
{
   if(s_dsHomeX < 0 || s_dsHomeY < 0) return false;
   x = s_dsHomeX;
   y = s_dsHomeY;
   return true;
}

void DrawStripHomeSet(const int x, const int y)
{
   if(x < 0 || y < 0) return;
   s_dsHomeX = x;
   s_dsHomeY = y;
}

//--- A shrunk window must never strand the home off-screen (E-05: no dead zone).
//--- While the strip is open this is ALL a zoom or a scroll still owes the plate:
//--- window arithmetic, zero projections, and a paint only if it really moved.
//---
//--- P-UI-144 (2026-10-13): AND THE HOME ITSELF IS NO LONGER TOUCHED HERE. This
//--- clamp used to write the clamped pair back into the home («what was placed
//--- (or clamped) IS the home», below), which is the P-UI-131e ratchet said in
//--- fractions: a window that came back smaller moved the STORED place inward,
//--- and the plate never returned to the hand's spot when the window grew back
//--- again — the same defect class the orb and the chip were fixed for in
//--- P-UI-140, and the one docs/th3-ui-placement.md still owes the strip. The
//--- home is the hand's place (a fresh placement or a drag release); the LIVE
//--- pair is its derivation and is clamped here so the plate always paints
//--- inside the window. Contract §4: the value that paints (clamped) is never
//--- the value stored.
void DrawStripHomeClamp()
{
   if(!s_dsOpen || s_dsHomeX < 0) return;
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0); if(cw <= 0) cw = 1920;
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0); if(ch <= 0) ch = 1080;
   int nx = s_dsHomeX, ny = s_dsHomeY;
   if(nx > cw - s_dsW - 4) nx = cw - s_dsW - 4;
   if(ny > ch - s_dsH - 4) ny = ch - s_dsH - 4;
   if(nx < 4) nx = 4;
   if(ny < 4) ny = 4;
   if(nx == s_dsX && ny == s_dsY)
   {
      //--- P-UI-222 (2026-10-31) — THE PANEL IS A SECOND WINDOW INSIDE THIS ONE.
      //--- The plate is already where the clamp wants it, but the OPEN PANEL hangs
      //--- off the plate and the window that just moved is ITS window too. The
      //--- placer is called from the PAINT (`DrawStripPaint`), and this branch used
      //--- to return before any paint ran — so a chart that shrank under a panel
      //--- whose own plate needed no move kept the panel at its old y, its foot and
      //--- Done button below the chart edge (P-UI-188's law, one surface over).
      //--- `DrawStripPlaceGear` stays the ONE owner of that arithmetic: it is asked
      //--- here, and the paint runs only when its answer moved. A still frame costs
      //--- two int compares; a resize that moved the panel costs one paint.
      if(s_dsGear != 0 && s_dsGearH > 0)
      {
         const int gx0 = s_dsGEX, gy0 = s_dsGEY;
         DrawStripPlaceGear();
         if(s_dsGEX != gx0 || s_dsGEY != gy0) DrawStripPaint();
      }
      return;   // the plate is already where the clamp wants it
   }
   s_dsX = nx; s_dsY = ny;                  // the live pair follows; the home does not
   DrawStripLayout();
   DrawStripPaint();
}
//---
//--- So the fresh spot is measured off the drawing itself, not the hand: its pixel
//--- box (every anchor that projects — 1 for a hline, 2 for a segment/box, 3 for a
//--- channel/fork) answers four candidates — above its top edge, below its bottom
//--- edge, left of it, right of it — all right/edge-aligned so the plate sits where
//--- the eye expects it, and the FIRST candidate that needs no clamping AND does
//--- not overlap the drawing wins. A drawing too big for the window has no such
//--- spot: then the reading order stands (above, else below) and the result is
//--- clamped, never left inside the drawing by accident. And a drawing whose
//--- anchors do not project at all (off-window) falls back to the PRE-P-DRAW-20
//--- spot: a placement that cannot measure the object must not invent one.
//--- The user's own carry rewrites the HOME (`DrawStripHomeSet`), and the home wins
//--- every open after it (P-DRAW-41).
#define DSTRIP_PLACE_GAP 14    // clear air between the drawing's pixel box and the plate
void DrawStripPlaceFresh(const string name, const int mx, const int my, int &x, int &y)
{
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0); if(cw <= 0) cw = 1920;
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0); if(ch <= 0) ch = 1080;
   int x1 = 0, y1 = 0, x2 = 0, y2 = 0;
   bool have = DrawStripDrawingBox(name, x1, y1, x2, y2);   // P-DRAW-40: one owner
   if(!have)
   {
      x = mx + 12; y = my + 12;   // the pre-P-DRAW-20 spot (unmeasurable drawing)
      int cm0 = 4 + DSTRIP_SKIN_M;   // P-DRAW-29: the skin stands past the content
      if(x < cm0) x = cm0;
      if(y < cm0) y = cm0;
      if(x > cw - s_dsW - cm0) x = cw - s_dsW - cm0;
      if(y > ch - s_dsH - cm0) y = ch - s_dsH - cm0;
      return;
   }
   int cx[4], cy[4];
   cx[0] = x2 - s_dsW;                    cy[0] = y1 - s_dsH - DSTRIP_PLACE_GAP;   // above
   cx[1] = x2 - s_dsW;                    cy[1] = y2 + DSTRIP_PLACE_GAP;           // below (P-BK-27)
   cx[2] = x1 - s_dsW - DSTRIP_PLACE_GAP; cy[2] = y1;                              // left of it
   cx[3] = x2 + DSTRIP_PLACE_GAP;         cy[3] = y1;                              // right of it
   // P-DRAW-31: and the OPEN CARD is a third thing every spot must clear — the user's
   // rule is that two surfaces never sit on one pixel («جایی که روی هم نیافتن»). The
   // card publishes its own rect (g_UIPanelR*, P-UI-98r) for exactly this kind of
   // reader; when no card is open the terms are inert. Priority: a spot that clears
   // BOTH beats one that only clears the drawing, which beats the clamped fallback.
   bool card = (g_UIPanelRX >= 0 && g_UIPanelRW > 0 && g_UIPanelRH > 0);
   int fb = -1;
   for(int c = 0; c < 4; c++)
   {
      int px = cx[c], py = cy[c];
      int cm = 4 + DSTRIP_SKIN_M;   // P-DRAW-29: keep the skin, not just the content
      bool onWin  = (px >= cm && py >= cm && px <= cw - s_dsW - cm && py <= ch - s_dsH - cm);
      bool misses = (px + s_dsW <= x1 || px >= x2 || py + s_dsH <= y1 || py >= y2);
      bool onCard = card && !(px + s_dsW <= g_UIPanelRX - DSTRIP_PLACE_GAP ||
                              px >= g_UIPanelRX + g_UIPanelRW + DSTRIP_PLACE_GAP ||
                              py + s_dsH <= g_UIPanelRY - DSTRIP_PLACE_GAP ||
                              py >= g_UIPanelRY + g_UIPanelRH + DSTRIP_PLACE_GAP);
      if(onWin && misses && !onCard) { x = px; y = py; return; }
      if(onWin && !onCard && fb < 0) fb = c;   // clears the card, not the drawing
   }
   if(fb >= 0) { x = cx[fb]; y = cy[fb]; return; }
   x = cx[0]; y = cy[0];   // no clean spot: reading order (above, else below), clamped
   if(y < 4 + DSTRIP_SKIN_M)
   {
      y = cy[1];
      if(y > ch - s_dsH - 4 - DSTRIP_SKIN_M) y = ch - s_dsH - 4 - DSTRIP_SKIN_M;
   }
   if(x < 4 + DSTRIP_SKIN_M) x = 4 + DSTRIP_SKIN_M;
   if(y < 4 + DSTRIP_SKIN_M) y = 4 + DSTRIP_SKIN_M;
   if(x > cw - s_dsW - 4 - DSTRIP_SKIN_M) x = cw - s_dsW - 4 - DSTRIP_SKIN_M;
   if(y > ch - s_dsH - 4 - DSTRIP_SKIN_M) y = ch - s_dsH - 4 - DSTRIP_SKIN_M;
}

//--- OPEN AT CURSOR (P-DRAW-13, preview parity): the trigger's press point answers
//--- where, clamped like the preview's openStripAt (+12, +12, 4px margins).
//--- P-DRAW-20: the CURSOR only answers when the drawing itself cannot be measured
//--- (see `DrawStripPlaceFresh`). P-DRAW-41: and only on the ONE open that has no
//--- home yet — after that the plate wears the home and no placer runs at all.
bool DrawStripOpenAt(const string name, const int mx, const int my)
{
   if(name == "" || ObjectFind(0, name) < 0) return false;
   if(DrawIsHTFObject(name)) return false;   // HTF candles never open the strip
   EDrawKind k = DrawKindOf(name);
   if(k == DK_NONE) return false;
   // P-DRAW-41 (2026-09-25): the SAME object again is a re-state, not a move — the
   // plate wears its home and nothing is re-measured. This is what P-DRAW-37's ride
   // shrank to once the home existed: the rebuild it replaced deleted and re-created
   // the whole family (~40 objects) at the drawing's own drag cadence.
   if(s_dsOpen && s_dsObj == name)
   {
      if(s_dsKind == DK_RECT) BoxMidSync(name);   // P-DRAW-21: the mid rides this event
      return true;
   }
   int keepPicker = s_dsPicker, keepGear = s_dsGear;
   bool keepPin = s_dsPinned;
   //--- P-DRAW-150 (2026-11-08) — THE OPEN IS A GESTURE, NOT A MEASUREMENT.
   //--- This stood an `if(!DrawAnchorXY(name, 0, ax, ay)) return false;` and the
   //--- answer it computed was never used: the placer re-measures the drawing's
   //--- whole box itself (`DrawStripPlaceFresh`) and already has a documented
   //--- fallback for a drawing it cannot measure. The veto therefore did nothing
   //--- but REFUSE an open the terminal had just reported: `ChartTimePriceToXY`
   //--- answers false for a time or price outside the visible window, so a fibo,
   //--- channel or trendline whose FIRST anchor sits off the left edge (drawn from
   //--- an old swing, then scrolled or zoomed) could never open the strip — not on
   //--- the first click, not on the tenth («گاه اوقات هرچی کلیک میکنم باز نمیشه»).
   //--- MEASURED shape on this tree already: `[drawstrip] close: anchor projection
   //--- failed on "Horizontal Line 43389"` (P-UI-208) — that case was special-cased
   //--- by borrowing the mid-window axis, every other kind kept the dead click.
   //--- The recipe stays: nothing is torn down before the open can no longer fail
   //--- (name, kind and existence are the only refusals and they are all asked
   //--- ABOVE the close), so a failed projection now buys a fallback PLACEMENT
   //--- instead of a swallowed click.
   DrawStripClose();
   // P-DRAW-09b: THE GROUP IS TAKEN HERE, ONCE, and AFTER the close (a close
   // drops the group, because a group belongs to an open strip). The terminal's
   // own selection is the user's statement of "these", and an open is the only
   // moment it can legitimately change — a live read would walk the object list
   // on a stream, and a group that shifted mid-edit is worse than a stale one.
   DrawSelSnapshot(name);
   //--- P-DRAW-74: THE TERMINAL'S OWN DIALOG IS A SECOND WRITER. MT4's properties
   //--- window stores width and style straight onto the object and never passes
   //--- `DrawSlotWrite`, so an impossible pair (3 px + Dash) can be born there. One
   //--- ask on the open - the ONE place every served drawing passes - and the pair
   //--- is legal before the panel ever prints a caption for it.
   DrawStylePairCoerce(name);
   s_dsKind = k;
   s_dsObj = name;
   s_dsOpen = true;
   s_dsPicker = DSTRIP_PICK_NONE;
   if((keepPicker != DSTRIP_PICK_NONE) &&
      (keepPicker == DSTRIP_MORE || DrawStripHasPicker(keepPicker)))
      s_dsPicker = keepPicker;
   s_dsGear = 0;
   s_dsGearPressSpent = false;   // P-DRAW-84: a spent flag outlives its panel
   if(keepGear != 0) s_dsGear = keepGear;
   else
   {
      // fresh open: compact quick row only, no gear panel.
      s_dsTplNameArmed = false;
   }
   s_dsPinned = keepPin;
   s_dsN = DrawStripQuickCount(k);
   DrawStripLayout();
   //--- P-UI-157 (2026-10-13): the placement is measured in the LIVE window, and a
   //--- FRESH home is written only from a window that was really measured. The
   //--- 1920x1080 substitution below is kept for PAINTING — a frame must paint — but it
   //--- is never a denominator: a home measured in that window is a fraction of a box
   //--- the pixels did not come from, which is the creep P-UI-140/P-UI-142 ended for
   //--- the orb and the chip. This is the strip's half of the same law, and it was the
   //--- one still live: `gvariables.dat` moved STRIP_FX 0.296806 -> 0.606828 -> 0.504956
   //--- across two attach cycles on 2026-10-13 while the orb's and the chip's X
   //--- recovered (their reader was fixed in P-UI-156; the strip had no reader).
   int cw = 0, ch = 0;
   const bool dsBox = HomeChartSizeRaw(cw, ch);
   if(!dsBox) { cw = 1920; ch = 1080; }   // paint-time only — never a stored denominator
   // P-DRAW-41 (2026-09-25): the HOME is the placement, and the first open on a
   // chart is the only one without one — it measures the drawing through the
   // P-DRAW-20 placer once (the drawing's own corner, never the cursor under the
   // hand) and that answer becomes the home for every open after it.
   // P-UI-144 (2026-10-13): and the home is written ONLY here, on that fresh
   // placement. The clamps below keep the plate inside the window, but a clamped
   // pair saved back as the home is the P-UI-131e ratchet in fractions — one
   // small window then moves the stored place for good and the plate never comes
   // back to the hand's spot. The orb and the chip follow the same law since
   // P-UI-140 (docs/th3-ui-placement.md); this is that contract kept for the strip.
   const bool dsFreshHome = !DrawStripHomeGet(s_dsX, s_dsY);
   if(dsFreshHome) DrawStripPlaceFresh(name, mx, my, s_dsX, s_dsY);
   if(s_dsX < 4) s_dsX = 4;
   if(s_dsY < 4) s_dsY = 4;
   if(s_dsX > cw - s_dsW - 4) s_dsX = cw - s_dsW - 4;
   if(s_dsY > ch - s_dsH - 4) s_dsY = ch - s_dsH - 4;
   //--- P-DRAW-41 + P-UI-157/158: what a FRESH placement measured IS the home — but only
   //--- when the window it measured in is the one the fraction will be divided by. With no
   //--- measured box the plate still paints here; it just keeps no home, so the first open
   //--- that CAN measure one is the one that stores it. The write is the HAND's door: a
   //--- first measurement is a new answer like a release is, and P-UI-158 lets nothing else
   //--- through — which is why a later re-open (a derivation) can never move it.
   if(dsFreshHome && dsBox) { DrawStripHomeSet(s_dsX, s_dsY); GVHomeSaveFracHand("STRIP", s_dsX, s_dsY); }
      if(k == DK_RECT) BoxMidSync(name);   // P-DRAW-21: the drag/zoom ride moves the mid too
      FibPenSync(name, false);   // P-DRAW-74b: an open re-converges the pair with the drawing
      PenStackSync(name, false);   // P-DRAW-74c: ...and the line's rows with it
   DrawStripPaint();
   return true;
}
bool DrawStripOpen(const string name)
{
   // P-DRAW-20: no cursor in hand is the NORMAL case — the measured spot is what a
   // fresh open wears and `mx` only answers when the drawing cannot be measured.
   // P-DRAW-41: both only matter for the first open; a home answers every other.
   return DrawStripOpenAt(name, -1, -1);
}

//--- P-DRAW-09b (retired 2026-10-03): ONE write for a value, delivered to the
//--- SERVED DRAWING. The loop is kept because every reader of `DrawSelCount` keeps
//--- its exact signature, and the store now holds one name (see `DrawSelSnapshot`) —
//--- so this iterates a list of ONE. The automatic fan-out that made a colour tap
//--- on one fibo land on the other is gone from every write path that came through
//--- here. The learning half lives in `DrawSlotWrite` (P-DRAW-01c).
//--- Every caller pushes undo FIRST (single-step looks).
//--- P-DRAW-130 (2026-10-13): `remember=false` (a hover preview) rides through to
//--- the slot writer, which then writes the drawing and learns nothing. Every other
//--- caller is a real pick and keeps the default.
int DrawStripWriteValue(const int slot, const double v, const bool remember=true)
{
   //--- P-DRAW-64a: the box's own 50 % needs no "show the interior" rule — it moves
   //--- the DRAWING's far anchor, so it is visible with the fill off, on, or never
   //--- (the user's own correction: «۵۰ درصد باکس فقط میخوام، fill بهکارم نمیاد»).
   DrawSelPrune();
   int n = DrawSelCount();
   if(n <= 0)
   {
      if(s_dsObj == "" || ObjectFind(0, s_dsObj) < 0) return 0;
      return (DrawSlotWrite(s_dsObj, slot, v, remember) ? 1 : 0);
   }
   int done = 0;
   for(int i = 0; i < n; i++)
   {
      string nm = DrawSelAt(i);
      if(nm == "" || ObjectFind(0, nm) < 0) continue;
      if(DrawSlotWrite(nm, slot, v, remember)) done++;
   }
   // DIAG-141 (2026-10-03) — THE GROUP LEAVES ITS NUMBER. One tap fanning out
   // to several drawings («رنگ یکی را عوض میکنم روی دیگری هم اعمال میشه») is
   // otherwise indistinguishable from a second writer. Discrete taps only.
   // P-DRAW-09b retired the same day: `n > 1` is now IMPOSSIBLE (`DrawSelSnapshot`
   // holds one name), so the line can no longer fire — which is the point. It stays
   // as the witness that proves it: a fan-out reaching a second drawing would have
   // to be a second WRITER, and that writer would have to go through here to be seen.
   if(n > 1)
      DrawStripDiagEmit("[drawstrip] GROUP n=" + IntegerToString(n) +
                        " slot=" + IntegerToString(slot) + " obj=\"" + s_dsObj + "\"");
   return done;
}

// ══════════════════════════════════════════════════════════════════════════
// P-DRAW-13 — SINGLE-STEP UNDO. The pre-mutation looks of the group (capped),
// the held drawing's level set, and a duplicate's copy name. Every mutating
// path pushes FIRST; undo pops once. Trash is not undoable (no undelete).
// ══════════════════════════════════════════════════════════════════════════
void DrawStripUndoLook(const string nm, const int i)
{
   s_duName[i] = nm;
   s_duClr[i] = (color)(int)DrawSlotRead(nm, DRAW_SLOT_COLOR);
   s_duW[i] = (int)DrawSlotRead(nm, DRAW_SLOT_WIDTH);
   s_duSt[i] = (int)DrawSlotRead(nm, DRAW_SLOT_STYLE);
   s_duFill[i] = (DrawSlotRead(nm, DRAW_SLOT_FILL) > 0.5 ? 1 : 0);
   //--- P-DRAW-64: undo restores the interior too — a 50% fill the user did not
   //--- want must come back off in ONE step like every other look change.
   s_duFillClr[i] = (color)(int)DrawSlotRead(nm, DRAW_SLOT_FILLCLR);
   s_duFillOp[i]  = DrawSlotAlphaGet(nm, DRAW_SLOT_FILLCLR);
   s_duRay[i] = (int)DrawSlotRead(nm, DRAW_SLOT_RAY);
   s_duFont[i] = (int)DrawSlotRead(nm, DRAW_SLOT_FONT);
   s_duGlyph[i] = (int)DrawSlotRead(nm, DRAW_SLOT_GLYPH);
   s_duBack[i] = (DrawSlotRead(nm, DRAW_SLOT_BACK) > 0.5 ? 1 : 0);
   //--- P-DRAW-BODY-UI: the handle rides the same single-step undo (same seats).
   if(DrawSlotAvailable(DrawKindOf(nm), DRAW_SLOT_BODYCOLOR))
   {
      s_duBodyClr[i] = (color)(int)DrawSlotRead(nm, DRAW_SLOT_BODYCOLOR);
      s_duBodyW[i] = (int)DrawSlotRead(nm, DRAW_SLOT_BODYWIDTH);
      s_duBodySt[i] = (int)DrawSlotRead(nm, DRAW_SLOT_BODYSTYLE);
   }
}
void DrawStripUndoPush()
{
   DrawSelPrune();
   s_duN = 0;
   int n = DrawSelCount();
   if(n <= 0 && s_dsObj != "" && ObjectFind(0, s_dsObj) >= 0)
   {
      DrawStripUndoLook(s_dsObj, 0);
      s_duN = 1;
   }
   else
   {
      for(int i = 0; i < n && s_duN < DSTRIP_UNDO_MAX; i++)
      {
         string nm = DrawSelAt(i);
         if(nm == "" || ObjectFind(0, nm) < 0) continue;
         DrawStripUndoLook(nm, s_duN);
         s_duN++;
      }
   }
   s_duLvN = 0;
   if(s_dsObj != "" && ObjectFind(0, s_dsObj) >= 0 && DrawKindHasLevels(s_dsKind))
   {
      int nl = DrawLevelCount(s_dsObj);
      for(int l = 0; l < nl && s_duLvN < DSTRIP_UNDO_LV; l++)
      {
         s_duLvT[s_duLvN] = ObjectGetString(0, s_dsObj, OBJPROP_LEVELTEXT, l);   // P-LVL-TEXT
         s_duLvV[s_duLvN] = DrawLevelValue(s_dsObj, l);
         s_duLvC[s_duLvN] = (color)(int)ObjectGetInteger(0, s_dsObj, OBJPROP_LEVELCOLOR, l);
         s_duLvW[s_duLvN] = FibPenLogicalWidth(s_dsObj, l);   // P-DRAW-74b: snapshot the remembered width
         s_duLvS[s_duLvN] = (int)ObjectGetInteger(0, s_dsObj, OBJPROP_LEVELSTYLE, l);
         s_duLvN++;
      }
   }
   s_duCopy = "";
   s_duValid = true;
}
bool DrawStripUndoPop()
{
   if(!s_duValid) return false;
   if(s_duCopy != "")
   {
      if(ObjectFind(0, s_duCopy) >= 0) ObjectDelete(0, s_duCopy);
      if(s_duCopy == s_dsObj)
      { DrawStripDiagEmit("[drawstrip] close: undo popped the strip's own copy"); DrawStripClose(); ChartRedraw(); s_duValid = false; return true; }
      s_duValid = false;
      DrawStripPaint();
      ChartRedraw();
      return true;
   }
   for(int i = 0; i < s_duN; i++)
   {
      string nm = s_duName[i];
      if(nm == "" || ObjectFind(0, nm) < 0) continue;
      DrawSlotWrite(nm, DRAW_SLOT_COLOR, (double)(int)s_duClr[i]);
      DrawSlotWrite(nm, DRAW_SLOT_WIDTH, (double)s_duW[i]);
      DrawSlotWrite(nm, DRAW_SLOT_STYLE, (double)s_duSt[i]);
      if(DrawSlotAvailable(DrawKindOf(nm), DRAW_SLOT_FILL))
         DrawSlotWrite(nm, DRAW_SLOT_FILL, (double)s_duFill[i]);
      if(DrawSlotAvailable(DrawKindOf(nm), DRAW_SLOT_RAY))
         DrawSlotWrite(nm, DRAW_SLOT_RAY, (double)s_duRay[i]);
      if(DrawSlotAvailable(DrawKindOf(nm), DRAW_SLOT_FONT))
         DrawSlotWrite(nm, DRAW_SLOT_FONT, (double)s_duFont[i]);
      if(DrawSlotAvailable(DrawKindOf(nm), DRAW_SLOT_GLYPH))
         DrawSlotWrite(nm, DRAW_SLOT_GLYPH, (double)s_duGlyph[i]);
      DrawSlotWrite(nm, DRAW_SLOT_BACK, (double)s_duBack[i]);
      if(DrawSlotAvailable(DrawKindOf(nm), DRAW_SLOT_FILLCLR))
      {
         DrawSlotWrite(nm, DRAW_SLOT_FILLCLR, (double)(int)s_duFillClr[i]);
         DrawSlotOpacitySet(nm, s_duFillOp[i], DRAW_SLOT_FILLCLR);
      }
      if(DrawSlotAvailable(DrawKindOf(nm), DRAW_SLOT_BODYCOLOR))
      {
         DrawSlotWrite(nm, DRAW_SLOT_BODYCOLOR, (double)(int)s_duBodyClr[i]);
         DrawSlotWrite(nm, DRAW_SLOT_BODYWIDTH, (double)s_duBodyW[i]);
         DrawSlotWrite(nm, DRAW_SLOT_BODYSTYLE, (double)s_duBodySt[i]);
      }
   }
   if(s_duLvN > 0 && s_dsObj != "" && ObjectFind(0, s_dsObj) >= 0 && DrawKindHasLevels(s_dsKind))
   {
      FibPenTagDrop(s_dsObj);   // P-DRAW-74b: restored truth spends the memory
      ObjectSetInteger(0, s_dsObj, OBJPROP_LEVELS, s_duLvN);
      for(int l = 0; l < s_duLvN; l++)
      {
         ObjectSetDouble(0, s_dsObj, OBJPROP_LEVELVALUE, l, s_duLvV[l]);
         ObjectSetInteger(0, s_dsObj, OBJPROP_LEVELCOLOR, l, s_duLvC[l]);
         ObjectSetInteger(0, s_dsObj, OBJPROP_LEVELWIDTH, l, s_duLvW[l]);
         ObjectSetInteger(0, s_dsObj, OBJPROP_LEVELSTYLE, l, s_duLvS[l]);
         ObjectSetString(0, s_dsObj, OBJPROP_LEVELTEXT, l, s_duLvT[l]);   // P-LVL-TEXT
      }
      FibPenSync(s_dsObj, false);   // P-DRAW-74b: the undo restores truth, the pair follows it
   }
   s_duValid = false;
   DrawStripPaint();
   ChartRedraw();
   return true;
}
//--- a whole LOOK onto the group (template rows, more + gear): undoable, learned.
//--- P-DRAW-134 (2026-10-18) — AND THE DELETE IS NO LONGER THIS FUNCTION'S. User
//--- order: «شیبف کلکی بردار بجاش یک دکمه حذف برای هر کدوم بزار» — the SHIFT+click
//--- door is retired with the modifier read; every template row now carries its own
//--- ✕ (`DrawStripPickDelTap`, DrawStrip_Tap.mqh) and both could only ever call the
//--- ONE body below. `row` IS the list index (the rack is COMPACT, so rows are
//--- 0..count-1), so the guard is the range plus "is a template standing there".
bool DrawStripTplRowDelete(const int row)
{
   EDrawKind k = s_dsKind;
   if(k == DK_NONE) return false;
   if(row < 0 || row >= DRAW_TPL_MAX || DrawTplName(k, row) == "") return false;
   int n0 = DrawTplCount(k);
   if(!DrawTplDelete(k, row)) return false;
   if(s_dsTpl[k] == row) s_dsTpl[k] = -1;   // nothing is applied any more
   else if(s_dsTpl[k] > row) s_dsTpl[k]--;  // the marked row moved down with the list
   //--- P-DRAW-132: the witness is the FLUSHED channel (P-LOG-3), and it names both
   //--- counts so a delete that did not compact is one line away from proof.
   DrawStripDiagEmit("[drawstrip] TPLDEL obj=\"" + s_dsObj + "\" row=" + IntegerToString(row) +
                     " was=" + IntegerToString(n0) + " now=" + IntegerToString(DrawTplCount(k)));
   return true;
}
bool DrawStripTplApplyGroup(const int row)
{
   if(s_dsObj == "" || ObjectFind(0, s_dsObj) < 0) return false;
   EDrawKind k = s_dsKind;
   if(k == DK_NONE) return false;
   //--- P-DRAW-132: `row` IS the list index (the rack is COMPACT, so rows are
   //--- 0..count-1), and the guard is that range plus "is a template standing there".
   //--- P-DRAW-134: this is APPLY alone — the delete door above is reached by the
   //--- row's ✕, never by a modifier on this path.
   if(row < 0 || row >= DRAW_TPL_MAX || DrawTplName(k, row) == "") return false;
   DrawStripUndoPush();
   DrawSelPrune();
   int gn = DrawSelCount();
   if(gn > 0) { for(int j = 0; j < gn; j++) DrawTplApply(DrawSelAt(j), row); }
   else DrawTplApply(s_dsObj, row);
   //--- P-DRAW-64a: a template re-inks the border, so a box wearing its level gets the
   //--- new blend at once — not on the pump's next pass. One guarded call per member.
   BoxMidSyncGroup();
   s_dsTpl[k] = row;
   DrawStripDiagEmit("[drawstrip] TPLTAP obj=\"" + s_dsObj + "\" row=" + IntegerToString(row) +
                     " name=\"" + DrawTplName(k, row) + "\" members=" + IntegerToString(gn > 0 ? gn : 1));
   return true;
}
//--- "New <kind> wears this look": learn the chart's current look into the
//--- kind's memory WITHOUT changing the drawing (same-value writes).
void DrawStripLearnCurrent()
{
   if(s_dsObj == "" || ObjectFind(0, s_dsObj) < 0) return;
   EDrawKind k = s_dsKind;
   if(k == DK_NONE) return;
   for(int s = 0; s < DRAW_SLOT_N; s++)
   {
      if(s == DRAW_SLOT_MORE || s == DRAW_SLOT_LOCK || s == DRAW_SLOT_BACK) continue;
      //--- P-DRAW-64a: the level and the travelling edge are ARRANGEMENTS, not looks —
      //--- "learn the look" must not touch them, and same-value writes on them would
      //--- cost two description reads for a guaranteed no-op.
      if(s == DRAW_SLOT_BOXHALF || s == DRAW_SLOT_EXTEND) continue;
      //--- P-ANCHOR-LAST-MOVE: the anchor seat is not a LOOK either — it holds the
      //--- chart's switch, not a property of this drawing. "Learn this look" must not
      //--- touch it (a same-value write there would be a no-op at best, and the seat's
      //--- read is the GV, not the object).
      if(s == DRAW_SLOT_ANCHOR) continue;
      if(!DrawSlotAvailable(k, s)) continue;
      DrawSlotWrite(s_dsObj, s, DrawSlotRead(s_dsObj, s));
   }
}
#endif // DRAW_STRIP_PAINT_MQH
