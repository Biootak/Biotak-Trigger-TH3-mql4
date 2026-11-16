//+------------------------------------------------------------------+
//|                                                  GestureNative.mqh |
//|  P-TOOL-DRAW-01 (2026-11-13) — THE TERMINAL'S OWN DRAWING OWNS ITS  |
//|  OWN CLICK.                                                        |
//+------------------------------------------------------------------+
// P-SIZE-1500 (contract §7): the arbiter has its own owner because both files it
// used to sit in — GlobalVariables (the gesture arbiter) and EventHandlers_Router
// (the create branch) — stand at exactly 1500 lines, and a rule never grows a file
// past the ceiling: it moves to an owner.
//
// THE REPORT: «وقتی دارم ابزار رسم و کلیک میکنه هی نوار استریپ الکی باز و بسته میشه».
// With MT4's own Trend Line tool armed, every click of the drawing opened or closed
// our surfaces, because the terminal's tool acts on a chart click exactly like a
// hand does and all three doors answered it:
//   * `DrawStripClickToggle` opens on a `CHARTEVENT_CLICK` whose release pixel
//     resolves to a DRAWING (`DrawObjectAtCached` + `DrawKindOf`) — and the object
//     the tool has just created IS under that pixel: its first anchor is the click;
//   * the plate's click-away dismissal closes the strip on the next one;
//   * the orb toggles the ring, because MT4 hands the click to OUR BUTTON even
//     while its own tool is armed (the user's screenshot: ring open, the trend
//     line starting ON the orb).
//
// MT4 answers no question about an armed tool — eleven CHARTEVENT_* kinds and none
// of them is that one (P-UI-142's own note) — so the answer is the OUTCOME the
// terminal cannot hide: A GESTURE OF OURS NEVER CREATES A DRAWING, and its own
// tools always do. `CHARTEVENT_OBJECT_CREATE` of a served drawing kind that is not
// ours is that proof, and the terminal creates the object on the PRESS (P-UI-100b's
// measured note), so it is on record before the release arrives.
//
// ONE writer (`GestureNativeCreateSeen`, fed by `ForeignDrawSeen` — the create
// branch's one call site) and ONE question (`GestureNativeToolOwns`). A second copy
// of this rule anywhere is a copy that will drift from it.
//
// The window is the creating gesture: `NATIVE_DRAW_WITNESS_MS` spans the longest
// press→release a click can be, and the terminal's own drag heartbeat
// (`GestureGrabBlocked`, 400 ms, P-UI-130) carries the same verdict while the new
// drawing still follows the hand. Cost: one compare per create (ours returns on the
// prefix test) and one per click that names a foreign drawing. Nothing per frame,
// nothing on a tick.
#ifndef GESTURE_NATIVE_MQH
#define GESTURE_NATIVE_MQH

#define NATIVE_DRAW_WITNESS_MS 1200
static uint   g_nativeDrawMs   = 0;
static string g_nativeDrawName = "";

void GestureNativeDrawSeen(const string name)
{
   g_nativeDrawName = name;
   g_nativeDrawMs   = GetTickCount();
}
bool GestureNativeDrawLive()
{
   if(g_nativeDrawMs == 0) return false;
   return TickDeadlinePending(g_nativeDrawMs + NATIVE_DRAW_WITNESS_MS);
}
uint GestureNativeDrawAge()
{
   return (g_nativeDrawMs == 0 ? 0 : (GetTickCount() - g_nativeDrawMs));
}
string GestureNativeDrawName() { return g_nativeDrawName; }
//--- The one question every open/close door asks. The heartbeat is the second half
//--- because a drawing that is still being placed is DRAGGED by the terminal, and
//--- that voice is already the gesture arbiter's (P-UI-142).
bool GestureNativeToolOwns()
{
   return (GestureNativeDrawLive() || GestureGrabBlocked());
}
//--- The predicate. Our chrome never stamps — a button, a label and a rect-label
//--- are not a served kind (`DrawKindOf` = DK_NONE) — and every drawing of OURS
//--- wears a name family (`DrawIsIndicatorObject`), so this fires for a native
//--- trend line / box / fib / arrow and for nothing else.
void GestureNativeCreateSeen(const string name)
{
   if(name == "" || DrawIsIndicatorObject(name)) return;
   // P-TH3-LEG-01j (2026-11-15): THE INDICATOR'S OWN TH3 DRAWINGS ARE NOT THE
   // TERMINAL'S TOOL. `DrawIsIndicatorObject` answers by the configured prefix
   // (THLevels) and the overlay namespace, and the TH3 tool's families are
   // neither: a leg's body is `ABCD_Pattern_*_Line` (OBJ_TREND), its rulers are
   // `LM_*`, its previews `TH3_*`. So drawing a TH3 leg stamped ITSELF as the
   // user's native drawing, `GestureNativeToolOwns` answered true for 1.2 s, and
   // `DrawStripClickToggle` refused every click on that leg for the whole window
   // — the reported «این نوار استریپ گاه اوقات هر چی کلیک میکنم هم باز نمیشه»:
   // draw a leg, click it to open the strip, nothing. One prefix test per create.
   if(StringFind(name, TH3_PATTERN_PREFIX) == 0 ||
      StringFind(name, TH3_LEG_PREFIX) == 0 ||
      StringFind(name, "TH3_") == 0) return;
   if(DrawKindOf(name) == DK_NONE) return;
   GestureNativeDrawSeen(name);
}

#endif // GESTURE_NATIVE_MQH
