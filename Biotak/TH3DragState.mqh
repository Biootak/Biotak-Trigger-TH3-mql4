// TH3DragState.mqh - the live-gesture state, by owner (P-TH3-DRAG-01).
// Split out of GlobalVariables (2026-11-15, P-SIZE-1500): the TH3 renderer
// reads g_th3DragPoint on every pass, and the renderer is included above
// TH3Tool_B, so the owner sits above both.
#ifndef TH3_DRAG_STATE_MQH
#define TH3_DRAG_STATE_MQH

// P-TH3-DRAG-01 — THE OBJECT THE HAND HOLDS IS NEVER WRITTEN: MT4 cancels a
// native drag on its first write, and the redraw in that same event re-seated
// the arrow under the cursor (the drag died after one move). The delete cascade
// needs no clock — a deleted ANCHOR is the hand's, a deleted overlay is ours
// (TH3Tool_C's DEL6). Travel is measured from the seat the marker had AT THE
// GRAB (an anchor crossing its candle's mid would switch the paint side and
// jump the next reading by the whole span).
static string g_th3DragPoint   = "";
static uint   g_th3DragMs      = 0;     // last OBJECT_DRAG: the heartbeat's staleness read
static double g_th3DragAnchorP = 0.0;   // the anchor price at the grab
static double g_th3DragSeatP   = 0.0;   // the painted marker price at the grab

#endif // TH3_DRAG_STATE_MQH
