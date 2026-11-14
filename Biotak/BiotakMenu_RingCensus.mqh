//| BiotakMenu_RingCensus.mqh — P-UI-200 (2026-10-22)                  |
//|                                                                   |
//| «مربع شده» is a PIXEL report, and the seat's art is only one       |
//| writer of those pixels: the panel's cards, the tip face and any    |
//| orphan of an older build sit in the same rect. So the ring's       |
//| census READS BACK every seat's BMPFILE from the object (a write    |
//| proves nothing — P-DRAW-125) and names every object whose rect     |
//| touches the ring's bounding box with its type, live box and art.   |
//|                                                                   |
//| Reads only: no write, no pixel (P-DRAW-125). The body lives in     |
//| its own file because BiotakMenu_B is at the 1500 ceiling           |
//| (contract §7) and MQL4 warns on a body-less prototype (warning 46).|
//| Included AFTER BiotakMenu_A (CircBg) and BiotakMenu_Ring (the      |
//| seat's side, the outer radius), BEFORE BiotakMenu_B (CircNoteBuilt |
//| is the one-per-build caller).                                      |
//+------------------------------------------------------------------+
#ifndef BIOTAK_MENU_RINGCENSUS_MQH
#define BIOTAK_MENU_RINGCENSUS_MQH

//--- P-PERF-177 (2026-11-06) — THE CENSUS WALKS EVERY OBJECT, IT DOES NOT
//--- TRANSCRIBE EVERY OBJECT.
//--- MEASURED: `MQL4\Logs\20261106.log` ends at 02:02:27.770 in the MIDDLE of an
//--- `[P-UI-200] inRing obj=...` line — this loop was on the interface thread
//--- when the terminal stopped draining. On a 1,458-object chart a rebuild asked
//--- for one flushed line per intersecting object. The rect math and `hits` are
//--- unchanged: the summary below still reports every hit and the full chart
//--- count, so the judge loses nothing. Only the per-object transcript is bounded.
#define RING_CENSUS_MAX_DETAIL 12

void CircRingCensus(const int n)
{
   // P-UI-204: the rect is the FAMILY's own box (the orb + every seat box), not the ring's
   // radius. MEASURED 10:29: a 12-seat TRAIN ran from x=688 to x=1182 while the census rect
   // ended at 804 - hit=7 and the tail was outside the judge's field of view entirely.
   int x0 = g_UI.menuX - CIRC_ORB_SIZE / 2, y0 = g_UI.menuY - CIRC_ORB_SIZE / 2;
   int x1 = g_UI.menuX + CIRC_ORB_SIZE / 2, y1 = g_UI.menuY + CIRC_ORB_SIZE / 2;
   for(int i = 0; i < n; i++)
   {
      string nm = CircBg(i);
      if(ObjectFind(0, nm) < 0) { DrawStripDiagEmit(StringFormat("[P-UI-200] seat=%d bg MISSING", i)); continue; }
      int bx = (int)ObjectGetInteger(0, nm, OBJPROP_XDISTANCE);
      int by = (int)ObjectGetInteger(0, nm, OBJPROP_YDISTANCE);
      int bw = (int)ObjectGetInteger(0, nm, OBJPROP_XSIZE);
      int bh = (int)ObjectGetInteger(0, nm, OBJPROP_YSIZE);
      DrawStripDiagEmit(StringFormat("[P-UI-200] seat=%d s=%d box=%dx%d at=%d,%d bmp=%s",
                                     i, CircSeatSize(i), bw, bh, bx, by,
                                     ObjectGetString(0, nm, OBJPROP_BMPFILE, 0)));
      x0 = MathMin(x0, bx);           y0 = MathMin(y0, by);
      x1 = MathMax(x1, bx + bw);      y1 = MathMax(y1, by + bh);
   }
   int total = ObjectsTotal(0, -1, -1), hits = 0;
   for(int k = 0; k < total; k++)
   {
      string nm = ObjectName(0, k, -1, -1);
      if(nm == "") continue;
      int ty = (int)ObjectGetInteger(0, nm, OBJPROP_TYPE);
      if(ty != OBJ_BITMAP_LABEL && ty != OBJ_RECTANGLE_LABEL && ty != OBJ_BUTTON) continue;
      int ow = (int)ObjectGetInteger(0, nm, OBJPROP_XSIZE);
      int oh = (int)ObjectGetInteger(0, nm, OBJPROP_YSIZE);
      int ox = (int)ObjectGetInteger(0, nm, OBJPROP_XDISTANCE);
      int oy = (int)ObjectGetInteger(0, nm, OBJPROP_YDISTANCE);
      if(ox > x1 || oy > y1 || ox + ow < x0 || oy + oh < y0) continue;
      hits++;
      if(hits <= RING_CENSUS_MAX_DETAIL)   // P-PERF-177: bounded transcript, unbounded count
         DrawStripDiagEmit(StringFormat("[P-UI-200] inRing obj=%s ty=%d x=%d y=%d w=%d h=%d bmp=%s bg=%s",
                                        nm, ty, ox, oy, ow, oh,
                                        (ty == OBJ_BITMAP_LABEL ? ObjectGetString(0, nm, OBJPROP_BMPFILE, 0) : "-"),
                                        (ty == OBJ_RECTANGLE_LABEL ? (string)(int)ObjectGetInteger(0, nm, OBJPROP_BGCOLOR, 0) : "-")));
   }
   DrawStripDiagEmit(StringFormat("[P-UI-200] ring census n=%d rect=%d,%d..%d,%d hits=%d chart=%d",
                                  n, x0, y0, x1, y1, hits, total));
   if(hits > RING_CENSUS_MAX_DETAIL)
      DrawStripDiagEmit("[P-UI-200] inRing transcript capped at " +
                        IntegerToString(RING_CENSUS_MAX_DETAIL) + " of " +
                        IntegerToString(hits) + " hits (P-PERF-177)");
}

#endif // BIOTAK_MENU_RINGCENSUS_MQH
