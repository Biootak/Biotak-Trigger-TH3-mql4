// LegArt.mqh - the leg's HANDLE ART, by owner.
// Extracted from TH3Tool_B (2026-11-15, P-TH3-LEG-01) because the TH3 renderer
// now paints the same rings on a LEG family: the renderer is included ABOVE
// TH3Tool_B, so the one owner has to sit above both. Zero renames.
#ifndef LEG_ART_MQH
#define LEG_ART_MQH

// P-LM-11/14: baked rings (OBJ_BITMAP_LABEL) — MT4 cannot draw a chart-space
// circle at arbitrary zoom, so the handle is an icon centred on the projected
// anchor. 15px ends, 11px mid; the pixel whose centre maps to the 32-unit
// field's (16,16) is outSize/2 - 1.
#define LEG_HANDLE_HALF      7   // the 15px canvas's centre offset
#define LEG_HANDLE_MID_HALF  5   // the 11px canvas's centre offset
#define LEG_HANDLE_PARK    (-100)   // anchor off-window: park the icon outside it

// P-LM-17/19: DIRECTION inks (blue up, red down), same two as TH3's LEG inks.
#define LEG_HANDLE_UP_RES      "::Files\\Icons\\leg_handle_up.bmp"
#define LEG_HANDLE_UP_MID_RES  "::Files\\Icons\\leg_handle_up_mid.bmp"
#define LEG_HANDLE_DN_RES      "::Files\\Icons\\leg_handle_dn.bmp"
#define LEG_HANDLE_DN_MID_RES  "::Files\\Icons\\leg_handle_dn_mid.bmp"
// P-LM-18b: ONE handle shape; the selection face is the wider line.
#define LEG_LINE_W      2   // the resting line's width
#define LEG_LINE_W_SEL  3   // selected: one notch wider, same DIRECTION ink

// The SCREEN writer — one icon, its CENTRE on this exact pixel. Every handle
// comes through here, so the family's dots cannot be anywhere but ON the line
// (P-LM-16: «کاملا هارمونیک... جایی پرتی نره»): the same projection the drag
// and the follower read positions them, in the same pass, from the same
// anchors — there is no second geometry to keep in sync.
void LegHandleAtXY(const string hn, const int x, const int y,
                   const int half, const string bmp)
{
    if(ObjectFind(0, hn) < 0)
    {
        if(!ObjectCreate(0, hn, OBJ_BITMAP_LABEL, 0, 0, 0)) return;
        ObjectSetInteger(0, hn, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
        ObjectSetInteger(0, hn, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, hn, OBJPROP_HIDDEN,     true);
        ObjectSetInteger(0, hn, OBJPROP_BACK,       false);
        ObjectSetInteger(0, hn, OBJPROP_ZORDER,     Z_CHART_LEG_HANDLE);  // P-LM-20
    }
    if(ObjectFind(0, hn) < 0) return;
    // P-LM-20: the rung is re-asserted on EVERY pass, UNGUARDED: a leg the
    // pre-ZORDER build drew keeps its default 0 until something lifts it, and a
    // line widened for the selection face paints over its own discs at 0. The
    // rung is not read back - the zorder audit bans OBJPROP_ZORDER reads in
    // product code (a diagnostic, not a product question, P-UI-31's rule), and
    // the write is the same constant on the same object every pass anyway.
    ObjectSetInteger(0, hn, OBJPROP_ZORDER, Z_CHART_LEG_HANDLE);
    // the BMPFILE re-push forces MT4 to re-decode the bitmap — change-guarded,
    // so the re-decode happens only on the arm/disarm swap (P-LM-15)
    if((string)ObjectGetString(0, hn, OBJPROP_BMPFILE, 0) != bmp)
    {
        ObjectSetString(0, hn, OBJPROP_BMPFILE, 0, bmp);
        ObjectSetString(0, hn, OBJPROP_BMPFILE, 1, bmp);
    }
    if(x <= LEG_HANDLE_PARK)
    {
        // the anchor is off-window: park, never guess a screen position
        if((int)ObjectGetInteger(0, hn, OBJPROP_XDISTANCE) != LEG_HANDLE_PARK)
            ObjectSetInteger(0, hn, OBJPROP_XDISTANCE, LEG_HANDLE_PARK);
        return;
    }
    int nx = x - half, ny = y - half;    // the icon's CENTRE sits on the anchor
    if((int)ObjectGetInteger(0, hn, OBJPROP_XDISTANCE) != nx)
        ObjectSetInteger(0, hn, OBJPROP_XDISTANCE, nx);
    if((int)ObjectGetInteger(0, hn, OBJPROP_YDISTANCE) != ny)
        ObjectSetInteger(0, hn, OBJPROP_YDISTANCE, ny);
}

// A chart-anchored handle: project, then screen-place.
void LegHandleAt(const string hn, const datetime t, const double p,
                 const int half, const string bmp)
{
    int x = 0, y = 0;
    if(!ChartTimePriceToXY(0, 0, t, p, x, y))
        LegHandleAtXY(hn, LEG_HANDLE_PARK, LEG_HANDLE_PARK, half, bmp);
    else
        LegHandleAtXY(hn, x, y, half, bmp);
}

#endif // LEG_ART_MQH
