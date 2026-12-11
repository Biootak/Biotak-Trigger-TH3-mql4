// BiotakMenu_C.mqh - BiotakMenu.mqh split 2026-09-29: exact lines 2842-4015, byte-identical, zero renames.
#ifndef BIOTAK_MENU_C_MQH
#define BIOTAK_MENU_C_MQH

//+------------------------------------------------------------------+
//| P-PERF-55 — THE RING IS APPLIED WHEN IT CHANGES, NOT WHEN THE     |
//| CHART NOTICES SOMETHING.                                          |
//| `CHARTEVENT_CHART_CHANGE` is not "the window resized": MT4 fires  |
//| it on scroll, zoom and every scale change too, so with            |
//| auto-scroll on it lands many times a second. The branch that       |
//| answers it called `UpdateCircularMenuPosition()` — and that call   |
//| re-applied the WHOLE ring through `CircApplyMenuPosition()`, whose |
//| write set with the ring up is 1 orb + the seats (9 then) x (2      |
//| `ObjectFind` + 4 `ObjectSetInteger`) + the badge seats + the tools |
//| row and its header/pager = roughly 60-100 terminal calls, every    |
//| one of them re-writing a number that had not changed.             |
//|                                                                   |
//| `CircLayout(i,x,y)` is a PURE function of (i, menuX, menuY, cw,    |
//| ch) — `CircFitLimit` beside it already caches on the same four     |
//| (then `CircFitRadius`) — so the applied position is a derivation of |
//| exactly those four plus the metrics it read them against, plus what |
//| is on screen. When all of those are the value the LAST apply        |
//| already wrote, the write set is identical and the call is pure cost.|
//| Nothing below the guard can be owed by a chart-change alone:       |
//| `CircCreateItem`/`CircCreateOrb` position themselves at birth, the |
//| sub-panel keeps its OWN shape key (`SubRelayoutIfNeeded`, which    |
//| still runs), and                                                   |
//| `SaveUIStates` is compare-guarded on the very values the key holds.|
//|                                                                   |
//| The CHROME GENERATION is in the key so this can never skip a       |
//| rebuild: a newly created object was never placed by the apply the  |
//| key remembers, so `CreateMenu`/`DeleteRing` bump the counter and   |
//| the next call always passes. Cost of a miss: two integer reads,    |
//| two compares and three bool reads. Cost of a hit: those, and the   |
//| work above is not done.                                            |
//+------------------------------------------------------------------+
static int s_circChromeGen = 0;   // bumped by every rebuild of the ring/orb family

void ToolsCreateBadge(const int i)
{
   int badgeX, badgeY;
   ToolsBadgePos(i, badgeX, badgeY);
   int feat = ToolFeature(i);

   string bg = ToolsBadgeBg(i);
   if(ObjectFind(0, bg) < 0)
   {
      if(!ObjectCreate(0, bg, OBJ_BITMAP_LABEL, 0, 0, 0)) return;
   }
   ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, badgeX);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, badgeY);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, CIRC_BADGE_SIZE);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, CIRC_BADGE_SIZE);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, CLR_CIRC_BADGE_BG);
   // BADGEBMP-OFF (P-UI-71c): this used to point BMPFILE at `badge.bmp`, a file
   // that has never existed in Files/Icons and was never declared with
   // `#resource` — so it resolved to nothing on every build (badges are retired
   // anyway, NOBADGES) and asked MT4 to re-load a missing bitmap on every badge
   // repaint. The badge is its BGCOLOR + the value label below; a dead bitmap
   // reference can only ever fail silently, so it is gone. Restore the two
   // OBJPROP_BMPFILE writes together with a real, DECLARED `badge.bmp` if the
   // badge skin ever comes back.          ObjectSetString(0, bg, OBJPROP_TOOLTIP, "");   // P-UI-119
   ObjectSetInteger(0, bg, OBJPROP_STATE, false);
   ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, bg, OBJPROP_ZORDER, Z_MENU_BADGE);

   string txt = ToolsBadgeTxt(i);
   if(ObjectFind(0, txt) < 0)
   {
      if(!ObjectCreate(0, txt, OBJ_LABEL, 0, 0, 0)) return;
   }
   ObjectSetInteger(0, txt, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, txt, OBJPROP_ANCHOR, ANCHOR_CENTER);
   ObjectSetInteger(0, txt, OBJPROP_XDISTANCE, badgeX + CIRC_BADGE_SIZE / 2);
   ObjectSetInteger(0, txt, OBJPROP_YDISTANCE, badgeY + CIRC_BADGE_SIZE / 2);
   ObjectSetString(0, txt, OBJPROP_TEXT, CircBadgeText(feat));
   ObjectSetInteger(0, txt, OBJPROP_COLOR, CLR_CIRC_BADGE_TXT);
   ObjectSetInteger(0, txt, OBJPROP_FONTSIZE, PnlPt(CIRC_PT_BADGE));
   ObjectSetString(0, txt, OBJPROP_FONT, BioChromeFont());          ObjectSetString(0, txt, OBJPROP_TOOLTIP, "");   // P-UI-119
   ObjectSetInteger(0, txt, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, txt, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, txt, OBJPROP_ZORDER, Z_MENU_BADGE_TX);
}

void CircBadgeDir(const int i, double &dx, double &dy)
{
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(cw <= 0) cw = 1920;
   if(ch <= 0) ch = 1080;
   int cx, cy;
   CircLayout(i, cx, cy);
   dx = cx - g_UI.menuX;
   dy = cy - g_UI.menuY;
   if(g_UI.menuX <= CIRC_EDGE_TRIGGER)           { dx = 1;  dy = 0;  return; }
   if(g_UI.menuX >= cw - CIRC_EDGE_TRIGGER)      { dx = -1; dy = 0;  return; }
   if(g_UI.menuY <= CIRC_EDGE_TRIGGER)           { dx = 0;  dy = 1;  return; }
   if(g_UI.menuY >= ch - CIRC_EDGE_TRIGGER)      { dx = 0;  dy = -1; return; }
   double len = MathSqrt(dx * dx + dy * dy);
   if(len > 0.1) { dx /= len; dy /= len; } else { dx = 0; dy = -1; }
}

void CircBadgePos(const int i, int &x, int &y)
{
   int cx, cy;
   CircLayout(i, cx, cy);
   double dx, dy;
   CircBadgeDir(i, dx, dy);
   // P-UI-161: follows the ring's own side — P-UI-195: the SEAT's own side (two circles).
   double off = CircSeatSize(i) / 2 + CIRC_BADGE_FLOAT;
   x = (int)MathRound(cx + dx * off - CIRC_BADGE_SIZE / 2.0);
   y = (int)MathRound(cy + dy * off - CIRC_BADGE_SIZE / 2.0);
}

void CircCreateBadge(const int i)
{
   int size = CIRC_BADGE_SIZE;
   int badgeX, badgeY;
   CircBadgePos(i, badgeX, badgeY);
   int feat = RingFeature(i);

   string bg = CircBadgeBg(i);
   if(ObjectFind(0, bg) < 0)
   {
      if(!ObjectCreate(0, bg, OBJ_BITMAP_LABEL, 0, 0, 0)) return;
   }
   ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, badgeX);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, badgeY);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, size);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, size);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, CLR_CIRC_BADGE_BG);
   // BADGEBMP-OFF (P-UI-71c): this used to point BMPFILE at `badge.bmp`, a file
   // that has never existed in Files/Icons and was never declared with
   // `#resource` — so it resolved to nothing on every build (badges are retired
   // anyway, NOBADGES) and asked MT4 to re-load a missing bitmap on every badge
   // repaint. The badge is its BGCOLOR + the value label below; a dead bitmap
   // reference can only ever fail silently, so it is gone. Restore the two
   // OBJPROP_BMPFILE writes together with a real, DECLARED `badge.bmp` if the
   // badge skin ever comes back.          ObjectSetString(0, bg, OBJPROP_TOOLTIP, "");   // P-UI-119
   ObjectSetInteger(0, bg, OBJPROP_STATE, false);
   ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, bg, OBJPROP_ZORDER, Z_MENU_BADGE);

   // Badge text label (value shown inside the amber badge)
   string txt = CircBadgeTxt(i);
   if(ObjectFind(0, txt) < 0)
   {
      if(!ObjectCreate(0, txt, OBJ_LABEL, 0, 0, 0)) return;
   }
   ObjectSetInteger(0, txt, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, txt, OBJPROP_ANCHOR, ANCHOR_CENTER);
   ObjectSetInteger(0, txt, OBJPROP_XDISTANCE, badgeX + size / 2);
   ObjectSetInteger(0, txt, OBJPROP_YDISTANCE, badgeY + size / 2);
   ObjectSetString(0, txt, OBJPROP_TEXT, CircBadgeText(feat));
   ObjectSetInteger(0, txt, OBJPROP_COLOR, CLR_CIRC_BADGE_TXT);
   ObjectSetInteger(0, txt, OBJPROP_FONTSIZE, PnlPt(CIRC_PT_BADGE));
   ObjectSetString(0, txt, OBJPROP_FONT, BioChromeFont());          ObjectSetString(0, txt, OBJPROP_TOOLTIP, "");   // P-UI-119
   ObjectSetInteger(0, txt, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, txt, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, txt, OBJPROP_ZORDER, Z_MENU_BADGE_TX);
}

//--- P-UI-202 — the bg's create-if-missing (P-UI-163's mirror): MEASURED, 11 of 13 seats drew a BARE GLYPH until a click rebuilt the ring.
void CircEnsureBg(const int i, const int x, const int y, const bool on)
{
   int s = CircSeatSize(i), bx = x - s / 2, by = y - s / 2;
   string bg = CircBg(i);
   if(ObjectFind(0, bg) < 0)
   {
      if(!ObjectCreate(0, bg, OBJ_BITMAP_LABEL, 0, 0, 0))
      { DrawStripDiagEmit(StringFormat("[P-UI-202] bg create FAILED seat=%d", i));
        ObjectDelete(0, CircIcon(i)); return; }   // P-UI-206: no tile, no glyph
      DrawStripDiagEmit(StringFormat("[P-UI-202] bg heal seat=%d s=%d", i, s));
   }
   string bgRes = CircBgRes(s, on);   // P-UI-162: the canvas is the seat's own box size (s + 2*margin)
   ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, bx - CIRC_BG_MARGIN);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, by - CIRC_BG_MARGIN);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, s + 2 * CIRC_BG_MARGIN);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, s + 2 * CIRC_BG_MARGIN);
   ObjectSetString(0, bg, OBJPROP_BMPFILE, 0, bgRes);
   ObjectSetString(0, bg, OBJPROP_BMPFILE, 1, bgRes);
   ObjectSetString(0, bg, OBJPROP_TOOLTIP, "");   // P-UI-119
   ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, bg, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, bg, OBJPROP_BACK, false);
   ObjectSetInteger(0, bg, OBJPROP_ZORDER, Z_MENU_ITEM);
}

void CircCreateItem(const int i)
{
   int x, y;
   CircLayout(i, x, y);
   int feat = RingFeature(i);
   bool on = CircFeatureLit(feat);

   CircEnsureBg(i, x, y, on); if(ObjectFind(0, CircBg(i)) < 0) return;   // P-UI-202 / P-UI-206: no tile, no glyph

   // P-UI-163: create-if-missing, NEVER delete+recreate in one tick — MEASURED 2026-10-17 (the 12:05:39 frame): a same-tick re-create that failed kept the bg and no glyph, and NO writer healed a MISSING icon (every path gates on ObjectFind>=0). Output-identical: the configure below rewrites all, and a BMPFILE re-set re-decodes (the P-UI-161 sync's own law).
   string icon = CircIcon(i);
   if(ObjectFind(0, icon) < 0)
   {
      if(!ObjectCreate(0, icon, OBJ_BITMAP_LABEL, 0, 0, 0)) { DrawStripDiagEmit(StringFormat("[P-UI-163] icon create FAILED seat=%d feat=%d", i, feat)); return; }
   }
   CircConfigureIcon(icon, feat, on, x, y);   // P-UI-162: the glyph's box is its own 28px canvas (no taper)

   if(CircHasBadge(feat))
   {
      CircCreateBadge(i);
      if(!on) CircShowBadge(i, false);   // feature off → keep badge hidden
   }
}

//--- P-UI-202, the Tools twin: same heal (the skin follows the MODE, see SubBgSize).
void ToolsEnsureBg(const int t, const int x, const int y, const bool on)
{
   int bgSize = SubBgSize(), bx = x - bgSize / 2, by = y - bgSize / 2;
   string bg = ToolsBg(t);
   if(ObjectFind(0, bg) < 0)
   {
      if(!ObjectCreate(0, bg, OBJ_BITMAP_LABEL, 0, 0, 0))
      { DrawStripDiagEmit(StringFormat("[P-UI-202] tools bg create FAILED cell=%d", t));
        ObjectDelete(0, ToolsIcon(t)); return; }   // P-UI-206: no tile, no glyph
      DrawStripDiagEmit(StringFormat("[P-UI-202] tools bg heal cell=%d size=%d", t, bgSize));
   }
   string bgRes = SubBgRes(on);
   ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, bx);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, by);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, bgSize);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, bgSize);
   ObjectSetString(0, bg, OBJPROP_BMPFILE, 0, bgRes);
   ObjectSetString(0, bg, OBJPROP_BMPFILE, 1, bgRes);
   ObjectSetString(0, bg, OBJPROP_TOOLTIP, "");   // P-UI-119
   ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, bg, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, bg, OBJPROP_BACK, false);
   ObjectSetInteger(0, bg, OBJPROP_ZORDER, Z_MENU_ITEM);
}

void ToolsCreateItem(const int toolIdx)
{
   int x, y;
   ToolsLayout(toolIdx, x, y);
   int feat = ToolFeature(toolIdx);
   bool on = CircFeatureLit(feat);

   ToolsEnsureBg(toolIdx, x, y, on); if(ObjectFind(0, ToolsBg(toolIdx)) < 0) return;   // P-UI-202 / P-UI-206: no tile, no glyph

   // P-UI-163: the same create-if-missing law as CircCreateItem's icon (one class, two live writers — see the measured note there).
   string icon = ToolsIcon(toolIdx);
   if(ObjectFind(0, icon) < 0)
   {
      if(!ObjectCreate(0, icon, OBJ_BITMAP_LABEL, 0, 0, 0)) { DrawStripDiagEmit(StringFormat("[P-UI-163] tools icon create FAILED cell=%d feat=%d", toolIdx, feat)); return; }
   }
   CircConfigureIcon(icon, feat, on, x, y);

   // Settings badge (click → open the item's panel). Created only when the
   // feature has a panel; hidden (off-screen) when the feature is off.
   if(CircHasBadge(feat))
   {
      ToolsCreateBadge(toolIdx);
      if(!CircFeatureLit(feat)) ToolsShowBadge(toolIdx, false);
   }

   // P-UI-161: the membership star — born AFTER the badge, on its own Z rung
   // (Z_MENU_STAR), so the corner mark is the object the click lands on.
   ToolsCreateStar(toolIdx);
}

void ToolsShowBadge(const int i, const bool show)
{
   int x = CIRC_HIDE_POS, y = CIRC_HIDE_POS;
   if(show)
      ToolsBadgePos(i, x, y);
   int tx = (show ? x + CIRC_BADGE_SIZE / 2 : x);
   int ty = (show ? y + CIRC_BADGE_SIZE / 2 : y);
   if(ObjectFind(0, ToolsBadgeBg(i)) >= 0)
   {
      ObjectSetInteger(0, ToolsBadgeBg(i), OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, ToolsBadgeBg(i), OBJPROP_YDISTANCE, y);
   }
   if(ObjectFind(0, ToolsBadgeTxt(i)) >= 0)
   {
      ObjectSetInteger(0, ToolsBadgeTxt(i), OBJPROP_XDISTANCE, tx);
      ObjectSetInteger(0, ToolsBadgeTxt(i), OBJPROP_YDISTANCE, ty);
   }
}

//+------------------------------------------------------------------+
//| P-UI-122 — THE ORB GOES WHERE THE HAND PUTS IT.                  |
//|                                                                  |
//| P-UI-121c reserved the face's crown (124 px) inside this band so |
//| "above" was always available — and the answer was «الان خیلی از  |
//| فاصله گرفته»: a parked orb could no longer reach the top of its  |
//| own chart. The reserve is gone; a top where "above" does not fit |
//| is answered by the placer's own ladder, not by moving the orb.    |
//|                                                                  |
//| ONE owner: CircCreateOrb, UpdateCircularMenuPosition and the orb   |
//| drag each carried their own copy of the same four clamp lines      |
//| (H-06) — all three ask here now.                                  |
//+------------------------------------------------------------------+
void CircOrbBounds(const int cw, const int ch,
                   int &minX, int &minY, int &maxX, int &maxY)
{
   minX = CIRC_PAD + CIRC_ORB_RADIUS;
   minY = CIRC_PAD + CIRC_ORB_RADIUS;
   maxX = cw - CIRC_PAD - CIRC_ORB_RADIUS;
   maxY = ch - CIRC_PAD - CIRC_ORB_RADIUS;
   if(minY > maxY) minY = maxY;
}

void CircCreateOrb()
{
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(cw <= 0) cw = 1920;
   if(ch <= 0) ch = 1080;
   int bnX, bnY, bxX, bxY;
   CircOrbBounds(cw, ch, bnX, bnY, bxX, bxY);   // P-UI-121c: the orb's one allowed band
   g_UI.menuX = ClampInt(g_UI.menuX, bnX, bxX);
   g_UI.menuY = ClampInt(g_UI.menuY, bnY, bxY);

   int x = g_UI.menuX - CIRC_ORB_SIZE / 2;
   int y = g_UI.menuY - CIRC_ORB_SIZE / 2;

   string orbBg = CircOrbBg();
   if(ObjectFind(0, orbBg) < 0)
      ObjectCreate(0, orbBg, OBJ_BITMAP_LABEL, 0, 0, 0);
   ObjectSetInteger(0, orbBg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, orbBg, OBJPROP_XDISTANCE, x - CIRC_ORB_BG_MARGIN);
   ObjectSetInteger(0, orbBg, OBJPROP_YDISTANCE, y - CIRC_ORB_BG_MARGIN);
   ObjectSetInteger(0, orbBg, OBJPROP_XSIZE, CIRC_ORB_BG_SIZE);
   ObjectSetInteger(0, orbBg, OBJPROP_YSIZE, CIRC_ORB_BG_SIZE);
   ObjectSetString(0, orbBg, OBJPROP_BMPFILE, 0, CircOrbRes());
   ObjectSetString(0, orbBg, OBJPROP_BMPFILE, 1, CircOrbRes());
   ObjectSetInteger(0, orbBg, OBJPROP_BGCOLOR, CLR_CIRC_ORB_SKIN);   // P-UI-69c: was a call-site literal
   ObjectSetInteger(0, orbBg, OBJPROP_STATE, false);
   ObjectSetInteger(0, orbBg, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, orbBg, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, orbBg, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, orbBg, OBJPROP_BACK, false);
   ObjectSetInteger(0, orbBg, OBJPROP_ZORDER, Z_MENU_ORB);
   ObjectSetString(0, orbBg, OBJPROP_TOOLTIP, "");   // P-UI-119: the drawn chip is the ONE hover box

   // No center overlay: the medallion lives entirely in orb_bg.bmp (P-ICONS-04).
   // Delete the retired CircOrbIcon object on charts that still have it.
   ObjectDelete(0, CircOrbIcon());
}

//--- P-UI-203 — ONE FAMILY, NEVER A TAIL. Removing a star re-lays every seat at the new
//--- pitch and leaves the old tail painted at its old place («به‌هم‌ریختگی»); sweep = DeleteRing's width.
void CircRebuildRing()
{
   CircNoteBuilt(); int n = CircPlacedCount();   // P-UI-206: the count the LAYOUT uses, not the live one
   for(int i = n; i < RING_MAX_SEATS; i++)
   {
      ObjectDelete(0, CircIcon(i)); ObjectDelete(0, CircBg(i));
      ObjectDelete(0, CircBadgeBg(i)); ObjectDelete(0, CircBadgeTxt(i));
   }
   for(int i = 0; i < n; i++) CircCreateItem(i);
   #ifdef DSTRIP_DIAG
   #ifdef DEBUG_BUILD   // P-PERF-179: the ring census exists only to feed the silent channel
   CircRingCensus(n);   // P-UI-200
   #endif
   #endif
}
void CreateMenu()
{
   // P-UI-65: this is the one UI entry point every attach (and every TF switch)
   // runs, and the click claim is gesture state - it must not cross instances.
   // Idempotent, and a no-op while the button is down.
   UIReleaseClaimReset();
   // P-COLD-08: a hover tip left VISIBLE by the previous session (terminal
   // closed or killed mid-hover; on MT5 the menu family is kept across a
   // close) sits at its old pixels as a ghost - CircTipHide() can never
   // park it because this instance's s_CircTipFeat starts at the -2
   // "nothing shown" sentinel. Park once per attach (one ObjectFind when
   // nothing was ever shown). A PINNED chip re-places itself on the first
   // CircTipTick (P-UI-126), so it is left alone.
   if(!g_UI.tipPin) CircTipPark();
   CircCreateOrb();
   CircRefreshOrbSkin();   // ORBSTATE: bow when closed, TRex when open
   // P-PERF-55: the family is (re)born here - the apply guard must pass next time.
   s_circChromeGen++;
   if(!g_UI.menuVisible) return;
   // The ring stays hidden while the Tools submenu is open (CreateToolsMenu
   // deleted it, CircItemAt refuses it) — rebuilding it here painted both.
   if(!g_ToolsOpen) CircRebuildRing();             // P-UI-203: tail sweep + the live set, one owner
   if(g_ToolsOpen)
      for(int t = 0; t < CAT_COUNT; t++) ToolsCreateItem(t);
}

void CreateToolsMenu()
{
   if(!g_UI.menuVisible) return;
   if(CAT_COUNT <= 0) return;                   // nothing to show — stay closed
   g_ToolsOpen = true;
   g_ToolsPage = 0;                             // always open on the first page
   SubInvalidateLayout();                       // fresh geometry for this open
   // P-UI-163c: the ring is deleted below, so a shown seat tip (and a pending arm) must
   // not outlive the seat it describes. The pinned orb banner survives.
   CircTipDisarm();
   // SUB-MENU: hide EVERY main-ring item first (the orb stays). With nothing else
   // on screen the chosen geometry provably cannot overlap anything — any
   // position, any edge. The fan (r=112) and the full ring (r=100) genuinely
   // cannot coexist with the main ring at r=64: 44px buttons + their glow overlap.
   // P-UI-161: the sweep is RING_MAX_SEATS, not the live count — a star toggled
   // while the Tools menu is open must not leave the previous set's tail behind.
   for(int i = 0; i < RING_MAX_SEATS; i++)
   {
      // P-UI-163c: the WHOLE seat family, the way DeleteRing's own sweep names it —
      // the badge objects (alive while the feature is on) are part of the seat, so
      // leaving them behind was the same bare-artifact class one layer down. The
      // restore path is already complete: DeleteToolsMenu's CircCreateItem(i) walks
      // CircCreateBadge (P-UI-163's own create-if-missing).
      ObjectDelete(0, CircIcon(i));
      ObjectDelete(0, CircBg(i));
      ObjectDelete(0, CircBadgeBg(i));
      ObjectDelete(0, CircBadgeTxt(i));
   }
   SubChromeCreate();                           // panel backdrop + header + pager
   for(int t = 0; t < CAT_COUNT; t++) ToolsCreateItem(t);
   // P-UI-168: the fan's own open is a writer of the same 24-name sweep.
   DrawStripDiagEmit(StringFormat("[P-UI-168] fan open=1 cells=%d placed=%d", CAT_COUNT, CircPlacedCountLive()));
   ChartRedraw();
}

// restoreRing=false when the whole menu is being torn down: DeleteMenu() has already
// wiped the ring, and recreating it here would leak objects onto the chart.
void DeleteToolsMenu(const bool restoreRing = true)
{
   for(int t = 0; t < CAT_COUNT; t++)
   {
      ObjectDelete(0, ToolsBg(t));
      ObjectDelete(0, ToolsIcon(t));
      ObjectDelete(0, ToolsBadgeBg(t));
      ObjectDelete(0, ToolsBadgeTxt(t));
      ObjectDelete(0, ToolsStar(t));   // P-UI-161: the membership mark dies with its cell
   }
   SubChromeDelete();                           // panel + header + pager + dots
   g_ToolsOpen = false;
   g_ToolsPage = 0;                             // next open starts on page 1 again
   SubInvalidateLayout();
   // P-UI-163c: the twin edge, a cell tip cannot describe a deleted cell.
   CircTipDisarm();
   if(restoreRing && g_UI.menuVisible) CircRebuildRing();   // P-UI-203: the shrunken mask's tail leaves with it
   // P-UI-168: restore=0 is the tear-down's own close, restore=1 the ring coming back.
   DrawStripDiagEmit(StringFormat("[P-UI-168] fan open=0 restore=%d placed=%d built=%d", (restoreRing ? 1 : 0), CircPlacedCountLive(), s_circBuiltSeats));
   ChartRedraw();
}

// Re-place every cell + refresh the pager for the CURRENT page (a page flip).
// Cheap: CAT_COUNT object moves and no bitmap re-decode — the panel BMP depends
// on the row count, and a flip never changes that.
void SubApplyPage()
{
   if(!g_ToolsOpen) return;
   for(int t = 0; t < CAT_COUNT; t++) ToolsMoveItem(t);
   SubChromeCreate();
}

// Rebuild the sub-menu objects IN PLACE after the geometry shape changed (chart
// resized / TF switched / the orb was dragged out of a chart corner). Keeps the
// user where they were: no page reset, no ring restore, no close.
void SubRebuild()
{
   if(!g_ToolsOpen) return;
   SubChromeDelete();
   for(int t = 0; t < CAT_COUNT; t++)
   {
      ObjectDelete(0, ToolsBg(t));
      ObjectDelete(0, ToolsIcon(t));
      ObjectDelete(0, ToolsBadgeBg(t));
      ObjectDelete(0, ToolsBadgeTxt(t));
      ObjectDelete(0, ToolsStar(t));   // P-UI-161
   }
   // A shorter chart pages MORE, so the current page may no longer exist.
   int pages = SubPageCount();
   if(g_ToolsPage > pages - 1) g_ToolsPage = pages - 1;
   if(g_ToolsPage < 0)          g_ToolsPage = 0;
   SubChromeCreate();
   for(int t = 0; t < CAT_COUNT; t++) ToolsCreateItem(t);
   ChartRedraw();
}

// Shape fingerprint of what is currently BUILT on the chart. Comparing against
// this (rather than against a before/after snapshot) is what makes the drag
// release correct: while dragging, SubMode() returns the FROZEN value, so a
// snapshot taken at release time would already show the new mode and skip the
// rebuild the release actually needs.
static int  s_SubBuiltMode  = -1;
static int  s_SubBuiltRows  = 0;
static bool s_SubBuiltPaged = false;

void SubNoteBuilt()
{
   s_SubBuiltMode  = SubMode();
   s_SubBuiltRows  = SubVisibleRows();
   s_SubBuiltPaged = SubIsPaged();
}

void SubRelayoutIfNeeded()
{
   if(!g_ToolsOpen || !g_UI.menuVisible) return;
   if(s_SubBuiltMode == SubMode() && s_SubBuiltRows == SubVisibleRows()
      && s_SubBuiltPaged == SubIsPaged())
      return;                                   // same shape — the move already ran
   SubRebuild();
}

//--- P-UI-161: the RING's shape fingerprint — the seat set. A star toggled under the Tools
//--- menu lands on its own rebuild; a resize/orb drag can change how many seats FIT, answered
//--- here (release + chart-change), never mid-drag: CircPlacedCount() reads the BUILT count.
void CircRelayoutIfNeeded()
{
   if(!g_UI.menuVisible || g_ToolsOpen || g_OrbDragging) return;
   if(s_circBuiltSeats == CircPlacedCountLive()) return;   // same set — the move already ran
   // P-UI-168: the rebuild edge names itself, with the compare's own two numbers.
   DrawStripDiagEmit(StringFormat("[P-UI-168] ring relayout built=%d live=%d", s_circBuiltSeats, CircPlacedCountLive()));
   DeleteRing();
   CreateMenu();          // rebuilds orb + the new seat set and re-notes the fingerprint
   ChartRedraw();
}

//--- P-UI-129 (2026-09-25): the RING family alone, ONE owner. `DeleteMenu`
//--- (every teardown) and the orb TOGGLE both want exactly this, and the toggle
//--- wants nothing else — so it is a function, not a loop written twice.
void DeleteRing()
{
   s_circChromeGen++;   // P-PERF-55: the family is gone - a later apply must not be skipped
   // P-UI-161: the sweep is RING_MAX_SEATS, not the live count — a name a previous
   // (larger) mask wrote must not survive the star that removed its seat.
   for(int i = 0; i < RING_MAX_SEATS; i++)
   {
      ObjectDelete(0, CircIcon(i));
      ObjectDelete(0, CircBg(i));
      ObjectDelete(0, CircBadgeBg(i));
      ObjectDelete(0, CircBadgeTxt(i));
   }
}

void DeleteMenu()
{
   DeleteRing();
   DeleteToolsMenu(false);   // ring already wiped above — do not recreate it
   ObjectDelete(0, CircOrbBg());
   ObjectDelete(0, CircOrbIcon());
   s_CircTipFeat = -2;   // tooltip objects share the prefix pattern below
   s_TipPendFeat = -2;
   ObjectDelete(0, CircTipBg());
   ObjectDelete(0, CircTipTxT());
   ObjectDelete(0, CircTipTxH());
   ObjectDelete(0, CircTipArt());
}

void CircMoveItem(const int i)
{
   int x, y;
   CircLayout(i, x, y);
   int s  = CircSeatSize(i);   // P-UI-161: matches CircCreateItem's own side — P-UI-195: per circle
   int bx = x - s / 2;
   int by = y - s / 2;
   if(ObjectFind(0, CircIcon(i)) >= 0)
   {
      // P-UI-162: the glyph is CIRC_ICON_SIZE (28) on every path — a drag must not shift it
      ObjectSetInteger(0, CircIcon(i), OBJPROP_XDISTANCE, x - CIRC_ICON_SIZE / 2);
      ObjectSetInteger(0, CircIcon(i), OBJPROP_YDISTANCE, y - CIRC_ICON_SIZE / 2);
   }
   if(ObjectFind(0, CircBg(i)) < 0 || (int)ObjectGetInteger(0, CircBg(i), OBJPROP_XSIZE) != s + 2 * CIRC_BG_MARGIN)
      CircEnsureBg(i, x, y, CircFeatureLit(RingFeature(i)));
   else { ObjectSetInteger(0, CircBg(i), OBJPROP_XDISTANCE, bx - CIRC_BG_MARGIN);
          ObjectSetInteger(0, CircBg(i), OBJPROP_YDISTANCE, by - CIRC_BG_MARGIN); }
   int feat = RingFeature(i);
   if(CircHasBadge(feat)) CircMoveBadge(i);
}

void CircMoveBadge(const int i)
{
   int feat = RingFeature(i);
   if(!CircFeatureLit(feat))
   {
      CircShowBadge(i, false);
      return;
   }
   int x, y;
   CircBadgePos(i, x, y);
   if(ObjectFind(0, CircBadgeBg(i)) >= 0)
   {
      ObjectSetInteger(0, CircBadgeBg(i), OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, CircBadgeBg(i), OBJPROP_YDISTANCE, y);
   }
   if(ObjectFind(0, CircBadgeTxt(i)) >= 0)
   {
      ObjectSetInteger(0, CircBadgeTxt(i), OBJPROP_XDISTANCE, x + CIRC_BADGE_SIZE / 2);
      ObjectSetInteger(0, CircBadgeTxt(i), OBJPROP_YDISTANCE, y + CIRC_BADGE_SIZE / 2);
   }
}

void ToolsMoveItem(const int t)
{
   // Off-page items are parked EXPLICITLY: ToolsLayout() refuses to clamp a
   // parked item (the clamp would drag it back on-chart), so without this a cell
   // from the previous page keeps sitting at its old coordinates after a flip.
   if(!SubItemOnPage(t)) { SubParkItem(t); return; }

   int x, y;
   ToolsLayout(t, x, y);
   int bgSize = SubBgSize();
   if(ObjectFind(0, ToolsBg(t)) < 0 || (int)ObjectGetInteger(0, ToolsBg(t), OBJPROP_XSIZE) != bgSize)
      ToolsEnsureBg(t, x, y, CircFeatureLit(ToolFeature(t)));
   else { ObjectSetInteger(0, ToolsBg(t), OBJPROP_XDISTANCE, x - bgSize / 2);
          ObjectSetInteger(0, ToolsBg(t), OBJPROP_YDISTANCE, y - bgSize / 2); }
   if(ObjectFind(0, ToolsIcon(t)) >= 0)
   {
      ObjectSetInteger(0, ToolsIcon(t), OBJPROP_XDISTANCE, x - CIRC_ICON_SIZE / 2);
      ObjectSetInteger(0, ToolsIcon(t), OBJPROP_YDISTANCE, y - CIRC_ICON_SIZE / 2);
   }
   // Badge follows the item while dragging the orb
   int featT = ToolFeature(t);
   if(CircHasBadge(featT) && ObjectFind(0, ToolsBadgeBg(t)) >= 0)
      ToolsShowBadge(t, CircFeatureOn(featT));
   // P-UI-161: the star follows its cell (and parks itself when off-page)
   ToolsMoveStar(t);
}

void CircApplyMenuPosition()
{
   int orbX = g_UI.menuX - CIRC_ORB_SIZE / 2;
   int orbY = g_UI.menuY - CIRC_ORB_SIZE / 2;
   if(ObjectFind(0, CircOrbBg()) >= 0)
   {
      ObjectSetInteger(0, CircOrbBg(), OBJPROP_XDISTANCE, orbX - CIRC_ORB_BG_MARGIN);
      ObjectSetInteger(0, CircOrbBg(), OBJPROP_YDISTANCE, orbY - CIRC_ORB_BG_MARGIN);
   }

   if(g_UI.menuVisible)
   {
      // P-UI-217: the ring's family does not exist while the fan is open — CreateToolsMenu's
      // sweep took it and five writers gate on g_ToolsOpen. Walking it here moved DELETED
      // seats, CircMoveItem's P-UI-202 heal re-created every missing bg, and the bare plates
      // landed ON TOP of the panel (born later = painted above, P-LOG-10).
      if(!g_ToolsOpen)
         for(int i = 0; i < CircPlacedCount(); i++)   // P-UI-161: exactly the built set (frozen mid-drag)
            CircMoveItem(i);
      else
      {
         SubChromeMove();   // panel + header + pager translate with the orb
         for(int t = 0; t < CAT_COUNT; t++) ToolsMoveItem(t);
      }
   }
}

void UpdateCircularMenuPosition()
{
   if(ObjectFind(0, CircOrbBg()) < 0) return;
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(cw <= 0) cw = 1920;
   if(ch <= 0) ch = 1080;

   // P-UI-131e: the HOME is the truth, the live pair is DERIVED from it. A resize used to
   // ratchet the clamped value for the rest of the session and never give the place back
   // when the chart grew again. Guarded off mid-drag: the hand owns the pair until release.
   if(!g_OrbDragging)
   {
      int hx = 0, hy = 0;
      if(CircOrbHomeGet(hx, hy)) { g_UI.menuX = hx; g_UI.menuY = hy; }
   }

   int bnX, bnY, bxX, bxY;
   CircOrbBounds(cw, ch, bnX, bnY, bxX, bxY);   // P-UI-121c: one band, three clamps
   g_UI.menuX = ClampInt(g_UI.menuX, bnX, bxX);
   g_UI.menuY = ClampInt(g_UI.menuY, bnY, bxY);

   // P-PERF-55 — THE GUARD. Everything below writes what (menuX, menuY, cw, ch, what is
   // on screen, the chrome generation) already decides, so when those are still the value
   // the last apply wrote, the write set is IDENTICAL and every terminal call below is
   // pure cost. This function's only caller is the CHART_CHANGE branch, and MT4 fires
   // that on scroll and zoom - not only on a resize - so on a scrolling chart the ring
   // was being re-written many times a second, ~60-100 calls each time.
   // The clamp above still runs on every call: it is arithmetic on the live pair and it
   // is what keeps `g_UI` honest, which is upstream of the guard, not downstream of it.
   const int chromeFlags = (g_UI.menuVisible ? 1 : 0) | (g_ToolsOpen ? 2 : 0);
   static int s_ucmX = -2147483647, s_ucmY = -2147483647;
   static int s_ucmCw = 0, s_ucmCh = 0, s_ucmFlags = -1, s_ucmGen = -1;
   if(g_UI.menuX == s_ucmX && g_UI.menuY == s_ucmY && cw == s_ucmCw && ch == s_ucmCh &&
      chromeFlags == s_ucmFlags && s_circChromeGen == s_ucmGen)
   {
      // The sub-panel keeps its OWN shape key and a settings change can re-shape it with
      // no move at all, so its own check is never skipped — it is three compares and a
      // return when nothing changed, and a rebuild when something did.
      SubRelayoutIfNeeded();
      return;
   }
   s_ucmX = g_UI.menuX;  s_ucmY = g_UI.menuY;
   s_ucmCw = cw;         s_ucmCh = ch;
   s_ucmFlags = chromeFlags; s_ucmGen = s_circChromeGen;

   CircApplyMenuPosition();
   // A resize / TF switch can change the sub-menu's SHAPE (the arc may no longer
   // fit, or fewer rows may fit and the panel must page). Rebuild only when the
   // shape actually changed — a plain move already ran above.
   SubRelayoutIfNeeded();
   // P-UI-161: and the RING's seat set is a function of the SAME box — a resize can
   // change how many starred seats fit. Answered HERE, on the apply path only (the
   // skip path's key covers every input CircPlacedCountLive reads, so a change that
   // reaches this line is the only one that can move the count).
   CircRelayoutIfNeeded();
   CircTipPinnedTouch();   // P-UI-126: a pinned banner "above the orb" follows by tick, not per move
   SaveUIStates();
}

//+------------------------------------------------------------------+
//| P-UI-140 (2026-10-05) — THE PASS THAT KEEPS A PLACE A PLACE.      |
//| Report: «این دوتا موقع ریستارت ترمینال از جاش تکون میخوره» — the  |
//| orb and the chip moved on restart. A home is stored as a FRACTION |
//| of the chart box (BiotakMenu_A), so when the BOX itself changes —  |
//| a restart that lays the window out again, a resize, maximize /    |
//| restore, another monitor's DPI, another symbol — the pixels must  |
//| be RE-DERIVED from that fraction against the NEW metrics. Before   |
//| this they were the same absolute numbers painted into a different  |
//| box and then clamped into it, which is the drift.                  |
//|                                                                   |
//| The HOME is what is updated, never the live pair: P-UI-131e made   |
//| the pair a DERIVATION of the home, and a refresh that wrote the    |
//| pair would be the ratchet that block removed. The repaint then     |
//| rides the two owners that already exist for a moved orb and for a  |
//| pinned chip — no third paint path is born here.                    |
//|                                                                   |
//| Guards: a live drag owns its surface until release. Cost: two      |
//| terminal reads per quarter second, and nothing else until the box  |
//| really is a different box (the common case is two compares).       |
//| Called from the CHART_CHANGE branch (immediately, so a resize      |
//| lands on the same frame) and from the 250 ms OnTimer pass (the     |
//| safety net for a missed notification, exactly P-PERF-16's shape).  |
//+------------------------------------------------------------------+
void CircHomesRefresh()
{
   //--- P-UI-157 (2026-10-13) — THE GATE MUST BE THE READER'S OWN MEASURE.
   //--- This is the ONE pass that turns a stored fraction back into a place, and its
   //--- change gate read a DIFFERENT number than its own reader did: `HomeChartSize`
   //--- substitutes 1920x1080 for a box the terminal reports as 0 (which it does at
   //--- attach and during a CHART_CHANGE), while `GVHomeFracRead` asks
   //--- `HomeChartSizeRaw` and REFUSES that same box. So the gate could record a box the
   //--- read then refused — and once the recorded pair equalled a later real box, the
   //--- early return fired for the rest of the session and the home was NEVER applied.
   //--- The orb then kept whatever `LoadUIPlaces` had seeded (the chart CENTRE, because
   //--- that same unmeasurable box sent it to `CircDefaultMenuPos`) — the report's
   //--- «جایی دیگه باز میشه», and non-deterministic because it depended only on the
   //--- order of the first two timer ticks.
   //--- Asking the SAME question twice is the fix: no measurable box, no derivation AND
   //--- nothing remembered, so the first real box always counts as a change.
   int cw = 0, ch = 0;
   if(!HomeChartSizeRaw(cw, ch)) return;
   static int s_cw = 0, s_ch = 0;
   if(cw == s_cw && ch == s_ch) return;
   s_cw = cw; s_ch = ch;
   int x = 0, y = 0;
   if(!g_OrbDragging && GVHomeFracRead("ORB", x, y))
   {
      CircOrbHomeSet(x, y);            // the home is the truth
      //--- P-UI-157: and the ORB follows it. This used to run only `if(g_UI.menuVisible)`,
      //--- so with the ring SHUT — the normal state — the home was updated in memory and
      //--- the orb object was left wherever the seed put it. `UpdateCircularMenuPosition`
      //--- moves the orb itself unconditionally and walks the ring only when it is open.
      UpdateCircularMenuPosition();
   }
   if(!CircTipDragging() && GVHomeFracRead("CHIP", x, y))
   {
      CircTipHomeSet(x, y);
      CircTipPinnedTouch();   // the banner re-places itself on the next tick
   }
   // P-COLD-11 (both trees): the STRIP home re-derives like orb/chip. At a
   // cold attach the load can only SEED (frac x 1920 fallback) because the
   // box is not measurable yet, and nothing ever re-derived it.
   if(GVHomeFracRead("STRIP", x, y))
      DrawStripHomeSet(x, y);
   PnlHomesRefresh();   // P-COLD-16: panel places re-derive from their fractions on the same box change
}

static bool g_PnlForegroundWasOn = false;
static int  g_PnlForegroundLock = 0;
void PnlLockForeground()
{
   if(g_PnlForegroundLock++ == 0)
   {
      g_PnlForegroundWasOn = (ChartGetInteger(0, CHART_FOREGROUND) != 0);
      if(g_PnlForegroundWasOn) ChartSetInteger(0, CHART_FOREGROUND, false);
   }
}
void PnlUnlockForeground()
{
   if(g_PnlForegroundLock == 0) return;
   if(--g_PnlForegroundLock == 0 && g_PnlForegroundWasOn)
      ChartSetInteger(0, CHART_FOREGROUND, true);
}

// P-UI-73 (2026-09-14) - OPENING A CARD TAKES THE POINTER AWAY FROM THE RING.
//
// The ring's long-press latch is ARMED by the press on a ring item and normally
// consumed by that press's own release - but the card it opens exists from the
// moment the hold fires, while the latch lives until the button comes up. The
// latch's block sits at the TOP of CircHandleMouseMove, i.e. BEFORE the modal
// guard P-UI-72 added, so for as long as it is set the ring answers the press:
// a press landing within LONG_PRESS_MOVE of the arming point is swallowed (it
// returns without ever reaching the card), and a press further away is only
// rescued by the move-cancel. The card therefore reads as un-draggable and its
// controls as dead for that whole gesture - P-UI-72's "one press, one owner"
// failure, one state further in. The abort is called from PnlOpen, the instant
// the card really does own the pointer, and it takes back exactly what the
// armer took: the latch, its DRAG_MENU claim and its chart lock.
//
// What it deliberately does NOT touch:
//   * `g_LongPressFired` - the release-click claim still has to eat the
//     release that ends this hold (the card was opened BY it), and that claim
//     is what clears the fired flag in the CLICK handler (P-UI-40c).
//   * a LIVE orb drag - its own release must reach its own branch.
void CircAbortRingGesture()
{
   if(g_OrbDragging) return;
   if(g_LongPressItem < 0) return;
   g_LongPressItem = -1;
   DragReleaseIf(DRAG_MENU);
   CircUnlockChart();   // the lock the long-press armer took, released once
}

// ══════════════════════════════════════════════════════════════════════════
// P-UI-90 (2026-09-15) — A NEW PRESS IS THE WITNESS THAT ENDED THE OLD ONE.
//
// The ring's own latches (`g_OrbDragging` + its DRAG_MENU claim + the orb's
// `CircLockChart`) all end in the SAME place: the MOUSE_MOVE that carries the
// button-up bit. MT4 emits no such move for a release that does not travel
// (P-BK-03), and the button-up finalizer is itself gated by a physical probe
// (P-UI-73a) — lose both (off-window release, a dialog stealing focus, a probe
// that disagrees) and `g_OrbDragging` stays TRUE forever. The consequences are
// exactly the reported pair:
//   * `ChartLockIntended()` keeps returning true, so `ChartScrollReconcile`
//     re-forces the lock on every 250 ms timer tick, forever;
//   * the orb's `CircLockChart` is never paired with its unlock, and the
//     poisoned "what the user had" that the old capture recorded was written
//     back on the next release — the CHART stayed scroll-locked even after the
//     indicator was removed.
//
// THE WITNESS THAT CANNOT BE MISSED IS THE NEXT PRESS — the same rule
// `PnlReapStaleGestures` (P-UI-81) already uses for the panel's latches. A
// press EDGE means the button went up and came back down; nothing else can
// produce one. So while the ring is being told a NEW press just began, any
// ring latch still set belongs to a gesture that is already over, by
// construction. The heal is FORWARD (the user's next press IS the repair), it
// costs one bool per move, and `MousePressStart`'s rising edge emits exactly
// once per genuine press — so a live drag has no second edge left to reap it,
// and if the terminal ever does deliver one the same press re-arms the claim on
// the very next lines (with the grab offsets recomputed from the orb's current
// spot, so nothing jumps).
// ══════════════════════════════════════════════════════════════════════════
void CircReapStaleRingClaims()
{
   // P-UI-141 (2026-10-06, user: «منوی اصلی وقتی ریستارت میشه سر جاش
   // قبلیش نیست»): A DANGLING TRAVELLED DRAG IS AN UNRECORDED ANSWER, NOT
   // GARBAGE. MEASURED in gvariables.dat: the stored home said bottom-left
   // (0.0424,0.9493) while the orb painted mid-left — the pair had travelled
   // and neither the release nor anything after it recorded the home, so the
   // restart faithfully restored the stale one. The release is not guaranteed
   // (a button-up the terminal never delivers, a release another surface eats):
   // then the pair sits travelled, the home sits stale, and the NEXT press —
   // this one — used to clear the flags and lock the divergence in. So a press
   // that finds travelled flags commits the pair FIRST, through the same two
   // calls every release path uses (no new writer), and only then does the
   // old reap below run. A press with no travel behind it changes nothing (the
   // save dedupes through its own shadow: zero writes). Cost: two compares on
   // a press that already reaps; the steady state pays nothing.
   if(g_OrbMoved || g_OrbWasDragged)
   {
      GVHomeAnswerNew("ORB");   // P-UI-158: the hand's own answer — the one write the store takes
      CircOrbHomeSet(g_UI.menuX, g_UI.menuY); SaveUIStates();
      g_OrbMoved = false;   // consumed (WasDragged stays the click-eater's own)
   }
   if(g_LongPressItem < 0 && !g_OrbDragging && g_DragOwner != DRAG_MENU) return;
   _LOG_GATE_W Print("[W][UI] P-UI-90: reaped a stale ring claim on a new press "
                     "(orb=", (g_OrbDragging ? 1 : 0), " hold=", g_LongPressItem, ")");
   g_LongPressItem  = -1;
   g_LongPressFired = false;
   g_OrbDragging    = false;   // the press edge proves the previous press is over
   DragReleaseIf(DRAG_MENU);
   CircUnlockChart();          // its chart lock, released once (paired with the arm)
}

void CircHandleMouseMove(const int mx, const int my, const bool leftDown,
                         const bool pressStart)
{
   g_OrbMovedThisEvent = false;

   // P-UI-90: BEFORE anything below claims, drop what a previous press left
   // behind (see the block note). One bool on the steady-state path.
   if(pressStart) CircReapStaleRingClaims();

   // P-UI-126: THE CHIP'S OWN DRAG. A press edge proves the last gesture is over, so
   // the latch is cleared there (the same forward heal the ring uses); a press ON the
   // banner then takes the claim BEFORE any ring arithmetic can, because the chip is
   // drawn over the menu — it is what was pressed. While it is held, nothing else moves.
   if(pressStart) { s_TipDrag = false; s_TipMoved = false; }
   if(s_TipDrag)
   {
      if(leftDown) CircTipDragTo(mx, my);
      else CircTipDragFinalize();   // one ender, shared with the button-up net
      return;
   }
   if(pressStart && CircTipGrabStart(mx, my))
   {
      DragClaim(DRAG_MENU);
      CircLockChart();
      return;
   }

   CircTipOnMove(mx, my, leftDown);   // custom hover tooltip (runs before
   // the hidden-menu guard below so a stale tip also hides when hidden)

   // Hidden menu: only the orb is interactive — and it must STAY draggable
   // while the ring is collapsed. A fresh press may therefore fall through to
   // the orb-grab logic below; hover and everything else is ignored.
   if(!g_UI.menuVisible && !g_OrbDragging && g_LongPressItem < 0 && !pressStart) return;

   if(g_LongPressItem >= 0)
   {
      if(leftDown)
      {
         if(MathAbs(mx - g_LongPressX) > LONG_PRESS_MOVE ||
            MathAbs(my - g_LongPressY) > LONG_PRESS_MOVE)
         {
            g_LongPressItem = -1;
            CircUnlockChart();
         }
         else if(!g_LongPressFired && GetTickCount() - g_LongPressStart >= LONG_PRESS_TIME)
         {
             g_LongPressFired = true;
             // P-UI-169: a hold that owns NO card must not eat the release.
             if(g_LongPressItem < 0 || g_LongPressItem >= PNL_COUNT) { g_LongPressFired = false; return; }
             PnlOpen(g_LongPressItem);
             UISuppressNextClick();
         }
         return;
      }
      else
      {
         bool panelOpened = g_LongPressFired;   // long-press already opened the panel
         g_LongPressItem = -1;
         DragReleaseIf(DRAG_MENU);
         // Only an opened panel must swallow the release click; a plain item
          // click (released before the 500ms hold) must still reach the toggle.
         if(panelOpened) UISuppressNextClick();
         CircUnlockChart();
      }
   }

   // P-UI-72 (2026-09-14) - A SETTINGS CARD OWNS EVERY PRESS WHILE IT IS OPEN.
   //
   // The ring's hit boxes are GEOMETRIC (CircItemAt / ToolsItemAt / the orb
   // rect), not objects, and the card is movable - so parking the card on the
   // menu (or onto the orb, which is where the menu usually sits) put a ring
   // item UNDER the control the user was aiming at. The press then claimed
   // DRAG_MENU before PnlHandleMouseMove ever saw it, and the two symptoms the
   // user reported as separate bugs were one bug:
   //   * `PnlPressAllowed()` returns false for a foreign live claim, so every
   //     card control under that hit box read as DEAD ("the colour buttons do
   //     nothing when I click them");
   //   * the orb followed the cursor out from under the card ("the panel
   //     detaches and moves to another part").
    // A long-press armed BEFORE the card opened still finishes (its own block
    // above), and a live orb drag still runs to its release. While a card is
    // open the RING arms stay refused (P-UI-72: a ring box under the card would
    // claim DRAG_MENU before the panel sees the press, killing its controls),
    // but the ORB itself stays draggable from pixels the card + palette do not
    // cover — read from the published cover rects, the only panel geometry
    // this earlier include can see. A press ON the card still belongs to it.
    bool panelModal = (g_UIPanelOpen && g_LongPressItem < 0 && !g_OrbDragging);
    bool onCard = (panelModal && g_UIPanelRX >= 0 && g_UIPanelRW > 0 &&
                   mx >= g_UIPanelRX && mx <= g_UIPanelRX + g_UIPanelRW &&
                   my >= g_UIPanelRY && my <= g_UIPanelRY + g_UIPanelRH);
    bool onPal = (panelModal && g_UIPPalRX >= 0 && g_UIPPalRW > 0 &&
                  mx >= g_UIPPalRX && mx <= g_UIPPalRX + g_UIPPalRW &&
                  my >= g_UIPPalRY && my <= g_UIPPalRY + g_UIPPalRH);
    if(panelModal && (onCard || onPal)) return;
    bool orbOnly = (panelModal && !onCard && !onPal);

   if(!g_OrbDragging)
   {
      if(!pressStart) return;
      if(!DragCanGrab(DRAG_MENU)) return;

       const int hitIdx = CircItemAt(mx, my);
       // Items do not exist while the menu is hidden — never arm a long-press
       // on an invisible ring position (only the orb is interactive then).
       // While a card is open only the orb grabs (`orbOnly` above).
       if(hitIdx >= 0 && g_UI.menuVisible && !orbOnly)
      {
         int feat = RingFeature(hitIdx);
         if(feat == CIR_TOOLS) return; // tools toggles submenu on click, no long press
         int rp = RingPanel(hitIdx);
         if(rp < 0) return;             // P-UI-169: this item owns no card - its own click answers
         g_LongPressItem  = rp;
         g_LongPressStart = GetTickCount();
         g_LongPressX     = mx;
         g_LongPressY     = my;
         g_LongPressFired = false;
         DragClaim(DRAG_MENU);
         CircLockChart();
         return;
      }
       const int toolHit = ToolsItemAt(mx, my);
       if(toolHit >= 0 && !orbOnly)
      {
          // Base/Knot arms drawing on CLICK; a hold opens its style card
          // instead (g_LongPressFired guard below skips the arm then).
         if(ToolPanel(toolHit) < 0) return;
         g_LongPressItem  = ToolPanel(toolHit);
         g_LongPressStart = GetTickCount();
         g_LongPressX     = mx;
         g_LongPressY     = my;
         g_LongPressFired = false;
         DragClaim(DRAG_MENU);
         CircLockChart();
         return;
      }

      int ox = g_UI.menuX - CIRC_ORB_SIZE / 2;
      int oy = g_UI.menuY - CIRC_ORB_SIZE / 2;
      if(mx < ox || mx > ox + CIRC_ORB_SIZE || my < oy || my > oy + CIRC_ORB_SIZE) return;
      g_OrbDragging = true;
      g_OrbWasDragged = false;
      g_OrbMoved = false;   // P-UI-147: a fresh press owes the release its own answer
      g_OrbGrabDX = g_UI.menuX - mx;
      g_OrbGrabDY = g_UI.menuY - my;
      g_OrbPressX = mx;
      g_OrbPressY = my;
      DragClaim(DRAG_MENU);
      CircLockChart();
      return;
   }

   if(!leftDown)
   {
      g_OrbDragging = false;
      DragReleaseIf(DRAG_MENU);
      // Only a REAL drag (>= ORB_DRAG_THRESHOLD px) may eat the release click.
      // Suppressing unconditionally made plain orb clicks unreliable whenever
      // the cursor was still moving at button-up (no click → menu won't toggle).
      if(g_OrbWasDragged) UISuppressNextClick();
      CircUnlockChart();
      // P-UI-131e: the RELEASE is the hand's answer, so the HOME is what may be saved
      // from here on — the live pair is clamped and must never become the stored one.
      // P-UI-147: it reads `g_OrbMoved`, the flag ONLY the release clears — so a trailing
      // click that ate `g_OrbWasDragged` can no longer cost the user their drag.
      if(g_OrbMoved)
      {
         GVHomeAnswerNew("ORB");   // P-UI-158: the release is the hand's answer
         CircOrbHomeSet(g_UI.menuX, g_UI.menuY); SaveUIStates(); g_OrbMoved = false;
      }
      // The mode was FROZEN for the whole drag (rebuilding geometry under the
      // hand would flicker). The release is where it is allowed to change, so
      // re-derive it now: dragging out of a corner may turn the arc into a
      // train, or a train into the grid panel. P-UI-161: the ring's SEAT COUNT
      // was frozen the same way — the release is where it may change too.
      SubRelayoutIfNeeded();
      CircRelayoutIfNeeded();
      // P-UI-206: a release is a frame, not only a rebuild.
      ChartRedraw(); DrawStripDiagEmit(StringFormat("[P-UI-206] orb release built=%d live=%d mode=%d", s_circBuiltSeats, CircPlacedCountLive(), SubMode()));
      return;
   }

   if(MathAbs(mx - g_OrbPressX) > ORB_DRAG_THRESHOLD ||
      MathAbs(my - g_OrbPressY) > ORB_DRAG_THRESHOLD)
   {
      //--- P-UI-147 (2026-10-02, user: «چرا این منوی اصلی رو که درگ میکنم بعضی وقتا
      //--- بریمیگرده سرجای قبلیش»): TWO FACTS WERE ONE FLAG, and each reader wanted a
      //--- different half. `g_OrbWasDragged` used to mean «the hand really moved the orb»
      //--- AND «the click that follows a drag must be eaten» — so BiotakMenu_D.mqh:16, which
      //--- CLEARS it when the trailing click arrives, could clear it BEFORE the release read
      //--- it, and the home was never saved: the next repaint put the orb back exactly where
      //--- it was. That is the «بعضی وقتا». The movement keeps its own flag, which only the
      //--- release may clear, and the click-eater keeps its own — two facts, two owners, and
      //--- nothing that reads the other.
      g_OrbMoved = true;
      g_OrbWasDragged = true;   // the click-eater's own flag (unchanged meaning)
   }
   if(!g_OrbMoved) return;
   CircReassertLock();   // LEARNING §5: the orb owns the view until release

   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(cw <= 0) cw = 1920;
   if(ch <= 0) ch = 1080;
   int nx = mx + g_OrbGrabDX;
   int ny = my + g_OrbGrabDY;
   int orbMinX, orbMinY, orbMaxX, orbMaxY;
   CircOrbBounds(cw, ch, orbMinX, orbMinY, orbMaxX, orbMaxY);   // P-UI-121c: one band, three clamps
   if(nx <= CIRC_EDGE_TRIGGER || nx >= cw - CIRC_EDGE_TRIGGER ||
      ny <= CIRC_EDGE_TRIGGER || ny >= ch - CIRC_EDGE_TRIGGER)
   {
      int rx = MathMax(orbMinX, MathMin(orbMaxX, nx));
      int ry = MathMax(orbMinY, MathMin(orbMaxY, ny));
      int dLeft = rx - orbMinX, dRight = orbMaxX - rx;
      int dTop = ry - orbMinY, dBottom = orbMaxY - ry;
      int edge = 0, best = dLeft;
      if(dRight < best) { edge = 1; best = dRight; }
      if(dTop < best) { edge = 2; best = dTop; }
      if(dBottom < best) { edge = 3; best = dBottom; }
      if(edge == 0) rx = orbMinX;
      else if(edge == 1) rx = orbMaxX;
      else if(edge == 2) ry = orbMinY;
      else ry = orbMaxY;
      nx = rx; ny = ry;
   }
   else
   {
      nx = MathMax(orbMinX, MathMin(orbMaxX, nx));
      ny = MathMax(orbMinY, MathMin(orbMaxY, ny));
   }
   if(nx == g_UI.menuX && ny == g_UI.menuY) return;

   uint now = GetTickCount();
   if(now - g_OrbLastRedrawTick < CIRC_DRAG_REDRAW_INTERVAL) return;
   g_OrbLastRedrawTick = now;

   g_UI.menuX = nx;
   g_UI.menuY = ny;
   CircApplyMenuPosition();
   g_OrbMovedThisEvent = true;
   ChartRedraw();
}

void CircUpdateItemState(const int i)
{
   int feat = RingFeature(i);
   bool on = CircFeatureLit(feat);

   string icon = CircIcon(i);
   int ix, iy;
   CircLayout(i, ix, iy);
   if(ObjectFind(0, icon) < 0)   // P-UI-163: the ONE state this pass used to skip — heal it, flushed (the sync's hash sees the desired state, not the chart)
   {
      if(!ObjectCreate(0, icon, OBJ_BITMAP_LABEL, 0, 0, 0)) return;
      DrawStripDiagEmit(StringFormat("[P-UI-163] icon heal seat=%d feat=%d", i, feat));
   }
   CircConfigureIcon(icon, feat, on, ix, iy);
   CircEnsureBg(i, ix, iy, on);   // P-UI-202: the sheddable half now heals through the create's own owner

   if(CircHasBadge(feat)) CircShowBadge(i, on);
}

void ToolsUpdateItemState(const int t)
{
   if(!SubItemOnPage(t)) { SubParkItem(t); return; }   // page not shown -> park

   int feat = ToolFeature(t);
   bool on = CircFeatureLit(feat);
   int tx, ty;
   ToolsLayout(t, tx, ty);
   string icon = ToolsIcon(t);
   if(ObjectFind(0, icon) < 0)   // P-UI-202: the ring's heal law, applied to the cells too
   {
      if(!ObjectCreate(0, icon, OBJ_BITMAP_LABEL, 0, 0, 0)) return;
      DrawStripDiagEmit(StringFormat("[P-UI-202] tools icon heal cell=%d feat=%d", t, feat));
   }
   CircConfigureIcon(icon, feat, on, tx, ty);
   ToolsEnsureBg(t, tx, ty, on);
   // Refresh badge text + visibility (e.g. Step/Factor override → Auto)
   if(CircHasBadge(feat) && ObjectFind(0, ToolsBadgeBg(t)) >= 0)
   {
      ToolsShowBadge(t, on);
      string ttxt = ToolsBadgeTxt(t);
      if(ObjectFind(0, ttxt) >= 0)
      {
         ObjectSetString(0, ttxt, OBJPROP_TEXT, CircBadgeText(feat));
         ObjectSetString(0, ttxt, OBJPROP_TOOLTIP, "");   // P-UI-119
      }
      string tbg = ToolsBadgeBg(t);
      ObjectSetString(0, tbg, OBJPROP_TOOLTIP, "");   // P-UI-119
   }
}

void CircShowBadge(const int i, const bool show)
{
   int x = CIRC_HIDE_POS, y = CIRC_HIDE_POS;
   if(show)
      CircBadgePos(i, x, y);
   int tx = (show ? x + CIRC_BADGE_SIZE / 2 : x);
   int ty = (show ? y + CIRC_BADGE_SIZE / 2 : y);
   if(ObjectFind(0, CircBadgeBg(i)) >= 0)
   {
      ObjectSetInteger(0, CircBadgeBg(i), OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, CircBadgeBg(i), OBJPROP_YDISTANCE, y);
   }
   if(ObjectFind(0, CircBadgeTxt(i)) >= 0)
   {
      ObjectSetInteger(0, CircBadgeTxt(i), OBJPROP_XDISTANCE, tx);
      ObjectSetInteger(0, CircBadgeTxt(i), OBJPROP_YDISTANCE, ty);
   }
}

void UpdateCircularItemStates()
{
   // P-UI-163c (2026-10-17) + P-UI-167 (2026-10-19): the ring does not exist while the fan
   // is open (CreateToolsMenu's sweep) and is GONE while the menu is shut (DeleteRing); this
   // pass rebuilt it in both states — every missing icon while open (13 × `[P-UI-163] icon
   // heal`, the bare-glyph ring), every glyph ALONE while closed (three bursts of 12 in one
   // frame — «منو بسته هستش» plus icons with no disc under them). The ring is built only while
   // the menu is OPEN and the fan SHUT (CreateMenu, ToggleMenuVisibility, CircRebuildRing via
   // CircRelayoutIfNeeded, CircHealRingStep, CircApplyMenuPosition — P-UI-217), so the loop
   // reads the pair. Cost: one bool read.
   if(g_UI.menuVisible && !g_ToolsOpen)
      for(int i = 0; i < CircPlacedCount(); i++)
         CircUpdateItemState(i);
   if(g_ToolsOpen)
      for(int t = 0; t < CAT_COUNT; t++) ToolsUpdateItemState(t);
}

void UpdateCircularBadges()
{
   for(int i = 0; i < CircPlacedCount(); i++)
   {
      int feat = RingFeature(i);
      if(!CircHasBadge(feat)) continue;
      string bg = CircBadgeBg(i);
      if(ObjectFind(0, bg) >= 0)
         ObjectSetString(0, bg, OBJPROP_TOOLTIP, "");   // P-UI-119
      string txt = CircBadgeTxt(i);
      if(ObjectFind(0, txt) >= 0)
      {
         ObjectSetString(0, txt, OBJPROP_TEXT, CircBadgeText(feat));
         ObjectSetString(0, txt, OBJPROP_TOOLTIP, "");   // P-UI-119
      }
   }
}

// P-SIZE-1500 (2026-10-17): UpdateMenuSyncIfChanged moved to BiotakMenu_D.mqh —
// its only caller (BiotakKit's per-tick pass) loads after both files.

int CircIndexFromName(const string name)
{
   string pfx;
   // NOTE: check "CircBadgeTxt" BEFORE "CircBadge" — the plain-prefix match
   // would otherwise swallow the text object and mis-parse its index.
   pfx = g_UI.btnPrefix + "CircBadgeTxt";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   pfx = g_UI.btnPrefix + "CircBg";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   pfx = g_UI.btnPrefix + "CircIcon";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   pfx = g_UI.btnPrefix + "CircBadge";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   return -1;
}

int ToolsIndexFromName(const string name)
{
   string pfx;
   // NOTE: check "ToolsBadgeTxt" BEFORE "ToolsBadge" — the plain-prefix match
   // would otherwise swallow the text object and mis-parse its index.
   // P-UI-161: "ToolsStar" is its own prefix (no other family starts with it).
   pfx = g_UI.btnPrefix + "ToolsBadgeTxt";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   pfx = g_UI.btnPrefix + "ToolsStar";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   pfx = g_UI.btnPrefix + "ToolsBg";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   pfx = g_UI.btnPrefix + "ToolsIcon";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   pfx = g_UI.btnPrefix + "ToolsBadge";
   if(StringFind(name, pfx) == 0) return (int)StringToInteger(StringSubstr(name, StringLen(pfx)));
   return -1;
}

//+------------------------------------------------------------------+
//| P-UI-161 — THE MEMBERSHIP STAR, one object per Tools cell.       |
//|                                                                  |
//| The user's own mechanism («توی همون تولز که هستش یک علامت ستاره   |
//| باشه که بهتر و سریع تره»): every cell of the Tools menu wears a   |
//| star at its top-right corner — amber when the item is IN the main |
//| ring, silver when it is not. A click on the star toggles the bit; |
//| the state and the ring are the SAME fact, so the witness below     |
//| carries the read-back the report needs (a click that "did       |
//| nothing" is unprovable without it — DIAG-131's law).              |
//|                                                                  |
//| Seat: the star box is 16px inside the cell's own visible half     |
//| (the grid tile is SUB_CELL_VIS wide, the disc fan/ring 44) — so   |
//| it reads as a corner mark of the icon, not a second control.      |
//| Z: it is born AFTER the badge (Z_MENU_STAR above Z_MENU_BADGE),   |
//| so a badge and a star can never fight over the corner.            |
//+------------------------------------------------------------------+
string ToolsStar(const int i) { return g_UI.btnPrefix + "ToolsStar" + IntegerToString(i); }

void ToolsStarPos(const int i, int &x, int &y)
{
   int cx, cy;
   ToolsLayout(i, cx, cy);
   int half = SubIsPanelMode() ? SUB_CELL_VIS / 2 : CircBtnSizeForN(CAT_COUNT) / 2;
   x = cx + half - CIRC_STAR_SIZE - 1;
   y = cy - half + 1;
}

void ToolsCreateStar(const int i)
{
   int x, y;
   ToolsStarPos(i, x, y);
   string name = ToolsStar(i);
   if(ObjectFind(0, name) < 0)
      if(!ObjectCreate(0, name, OBJ_BITMAP_LABEL, 0, 0, 0)) return;
   string res = CircCatStarred(i) ? "::Files\\Icons\\star_on.bmp" : "::Files\\Icons\\star_off.bmp";
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, CIRC_STAR_SIZE);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, CIRC_STAR_SIZE);
   ObjectSetString(0, name, OBJPROP_BMPFILE, 0, res);
   ObjectSetString(0, name, OBJPROP_BMPFILE, 1, res);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, "");   // P-UI-119
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, Z_MENU_STAR);
}

void ToolsUpdateStar(const int i)
{
   string name = ToolsStar(i);
   if(ObjectFind(0, name) < 0) return;
   string res = CircCatStarred(i) ? "::Files\\Icons\\star_on.bmp" : "::Files\\Icons\\star_off.bmp";
   ObjectSetString(0, name, OBJPROP_BMPFILE, 0, res);
   ObjectSetString(0, name, OBJPROP_BMPFILE, 1, res);
}

void ToolsMoveStar(const int i)
{
   string name = ToolsStar(i);
   if(ObjectFind(0, name) < 0) return;
   if(!SubItemOnPage(i)) { ObjectSetInteger(0, name, OBJPROP_XDISTANCE, CIRC_HIDE_POS);
                           ObjectSetInteger(0, name, OBJPROP_YDISTANCE, CIRC_HIDE_POS); return; }
   int x, y;
   ToolsStarPos(i, x, y);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
}

//--- The star's ONE writer: flip the bit, repaint the mark, persist, witness.
//--- The ring follows on its own (DeleteToolsMenu's restore rebuilds it from the
//--- mask the moment the Tools menu closes), so nothing else needs telling.
void CircStarToggle(const int cat)
{
   bool on = !CircCatStarred(cat);
   CircStarSet(cat, on);
   ToolsUpdateStar(cat);
   SaveUIStates();
   DrawStripDiagEmit(StringFormat("[P-UI-161] star cat=%d on=%d mask=0x%X ringN=%d",
                                  cat, (on ? 1 : 0), (int)g_CircStarMask, RingCount()));
   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Base/Knot session → back to the ring menu (orb-cancel path).      |
//| The ESC / right-click path restores via BaseKnotTakeRestoreFlag() |
//| in HandleUIChartEvent (BiotakPanels.mqh) instead.                 |
//+------------------------------------------------------------------+
void BaseKnotExitToMenu()
{
   if(BaseKnotSessionActive()) BaseKnotCancel();
   BaseKnotTakeRestoreFlag();   // consumed here — the tick hook must not fire again
   if(!g_UI.menuVisible)
   {
      g_UI.menuVisible = true;
      DeleteMenu();
      CreateMenu();
      SaveUIStates();
      ChartRedraw();
   }
}

//+------------------------------------------------------------------+
//| P-UI-95 (2026-09-16) — THE MEASURING TOOL'S ARM PATH, ONE OWNER.  |
//|                                                                  |
//| The steps below used to be spelled INSIDE the Tools cell's        |
//| click branch, and the item they belong to is a MAIN-RING item now |
//| (RING_BASEKNOT, the user's «ایتم اندازه گیری بیس رو بیار توی منوی   |
//| اصلی»). A second copy is how the two surfaces would drift — the   |
//| ring forgetting `PnlCloseAll` (a stale style card or MINI strip    |
//| left floating over a live draw session), or the save landing      |
//| after the object wipe. So the steps MOVE here, verbatim: the ring  |
//| item calls it, and the retired Tools cell (UIBK-OFF) still calls   |
//| the same one — restoring that cell cannot restore a second path.  |
//|                                                                  |
//| Momentary by construction: the ring hides (room for analysis), the |
//| chart locks inside BaseKnotArm(), and the drag-draw flow starts.   |
//| No indicator recalc — REFRESH_NONE (Arm redraws itself).           |
//+------------------------------------------------------------------+
int CircArmBaseKnot()
{
   g_UI.menuVisible = false;
   DeleteMenu();
   CreateMenu();   // orb only — the ring is gone while menuVisible=false
   SaveUIStates();
   PnlCloseAll();   // a stale strip/card must not survive under the draw session
   if(HRaySessionActive()) HRayCancel();   // P-HR-06: the ray yields (its lock goes back)
   if(PathSessionActive()) { PathSessionClear(); PathCancel(); }
   BaseKnotArm();
   UpdateCircularBadges();
   ChartRedraw();
   return REFRESH_NONE;
}

int CircArmPath()
{
   if(BaseKnotSessionActive()) return REFRESH_NONE;
#ifndef BUILD_LITE
   if(LegMeasureSessionActive() || TH3SessionActive()) return REFRESH_NONE;
#endif
   if(PathSessionActive()) { PathSessionClear(); PathCancel(); }
   else PathArm();
   ChartRedraw();
   return REFRESH_NONE;
}

//+------------------------------------------------------------------+
//| P-HR-01 — THE HORIZONTAL RAY'S ARM PATH, ONE OWNER.              |
//| Toggle: press arms, second press cancels. The menu stays OPEN —   |
//| one chart click is what places the ray, and the lit cell is what  |
//| cancels it. No recalc — REFRESH_NONE (Arm redraws itself).        |
//+------------------------------------------------------------------+
int CircArmHRay()
{
   // P-HR-06: one gesture at a time — the ray yields to a live draw session
   // instead of arming under it (a second light whose clicks never arrive).
   if(BaseKnotSessionActive()) return REFRESH_NONE;
#ifndef BUILD_LITE
   if(LegMeasureSessionActive() || TH3SessionActive()) return REFRESH_NONE;
#endif
   if(HRaySessionActive()) HRayCancel();
   else HRayArm();
   ChartRedraw();
   return REFRESH_NONE;
}

//+------------------------------------------------------------------+
//| P-UI-96 (2026-09-19) — THE TH3 TOOL'S ARM PATH, ONE OWNER.        |
//|                                                                  |
//| The ring press used to flip `g_enableTH3Tool` and nothing else:   |
//| the switch moved, the light came on, and no drawing ever started  |
//| — the AB=CD session was reachable only from the V key, which no   |
//| surface of the panel ever mentions.                              |
//|                                                                  |
//| A press now does what the item's tooltip promises: it gets the    |
//| tool READY and takes the four pivots (X, A, B, C). Both           |
//| preconditions are REPAIRED when false, never obeyed silently:     |
//|                                                                  |
//|   * `g_enableTH3Tool` off — the four clicks would draw into a     |
//|     chart whose TH3 objects the visibility hooks skip, i.e. a     |
//|     pattern nobody can see;                                     |
//|   * drawing mode STEPS — that mode ships no click path at all     |
//|     (`ToggleTH3Tool` handles AB=CD only), so the press would be   |
//|     the dead press P-UI-93 forbids. The mode is switched, logged  |
//|     AND persisted, so the card's MODE row cannot disagree with    |
//|     the session that is running.                                |
//|                                                                  |
//| A second press CANCELS, so the item is a toggle whose "on" is the |
//| armed session — which is exactly what the ring light reads.      |
//|                                                                  |
//| The ring is deliberately NOT hidden while placing (BASEKNOT hides |
//| its own): that tool needs the whole chart for ONE drag gesture,   |
//| while four discrete clicks do not compete with a corner menu —    |
//| and the visible item is what lets the same press cancel.         |
//+------------------------------------------------------------------+
int CircArmTH3Draw()
{
#ifndef BUILD_LITE
   if(!g_enableTH3Tool)
   {
      g_enableTH3Tool = true;
      RequestUISync();   // the TH3 TOOL card's ENABLED row displays this flag
      Print("TH3: engine was DISABLED - enabled by the ring press that armed the draw");
   }
   // P-TH3-STEP-22: only the RETIRED mode is repaired — LEG has its own
   // two-click path now, so it must survive the ring press.
   if(g_th3DrawingMode == TH3_MODE_STEPS)
   {
      g_th3DrawingMode = TH3_MODE_ABCD;
      // The mode is a PERSISTED setting, so a repair that lived only in RAM
      // would come back as STEPS on the next attach (the E key's own save
      // rides the same owner).
      RuntimeSettingsSaveOverridesThrottled();
      RequestUISync();   // ...and the MODE row shows the mode the session is in
      Print("TH3: drawing mode STEPS has no click path - switched to AB=CD");
   }
   PnlCloseAll();        // a stale card must not sit under the four clicks (BASEKNOT's arm does the same)
   ToggleTH3Tool(true);  // ONE owner for the toggle; true = swallow the arming press
   CircTipDisarm();      // a hover tip describing "Ready" must not outlive the press
   ChartRedraw();
   return REFRESH_NONE;  // the session draws itself - nothing to recalculate
#else
   // Lite ships no chart-event routing for the AB=CD session (EventHandlers
   // compiles that block out), so an armed session there would take no click
   // and could never end. This build keeps the control it already had.
   g_enableTH3Tool = !g_enableTH3Tool;
   UpdateAllTH3Objects();
   return REFRESH_ALL;
#endif
}

#endif // BIOTAK_MENU_C_MQH
