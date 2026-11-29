#ifndef RUNTIME_PERSIST_MQH
#define RUNTIME_PERSIST_MQH

//==============================================================================
// P-PERF-27 — PERSISTED-OVERRIDE WRITE SHADOW
//
// RuntimeSettingsSaveOverrides() writes all of the override keys and then calls
// GlobalVariablesFlush(), which per docs.mql4.com/globals/globalvariablesflush
// "forcibly saves contents of all global variables to a disk" — the terminal's
// ENTIRE global-variable table, not just ours. It is reached from
// SaveUISupport() during OnDeinit, so every timeframe switch and every chart
// close paid ~100 terminal writes plus a full disk flush even when the session
// had edited nothing. The live log measured exactly that:
//   [W][PERF] OnDeinit breakdown: pnl=15 menu=0 htf=0 save=78 cleanup=63 ...
// i.e. 141 ms of a 172 ms teardown, on a chart that had not been edited.
//
// Fix: a positional write shadow. The write order in the save pass is fixed, so
// a running slot index is a stable key — no second key list that can drift out
// of sync with the writer. A value equal to the one this instance last wrote
// costs ZERO terminal calls, and the disk flush is skipped entirely unless at
// least one key really changed. Primed from the load pass (see
// RuntimeSettingsPrimeOverrideShadow), so an untouched session saves nothing.
//==============================================================================
#define RS_SAVE_SLOTS 160
static int    s_rsSlot = 0;                 // next shadow slot; reset per pass
static bool   s_rsDirty = false;            // did this pass write anything?
static bool   g_gvShadowDry = false;         // record, touch nothing (P-PERF-44: ONE latch for every block)
static double s_rsShadow[RS_SAVE_SLOTS];
static bool   s_rsShadowKnown[RS_SAVE_SLOTS];

//==============================================================================
// P-PERF-44 — ONE DRY RUN, ONE FLUSH OWNER, ONE LEDGER
//
// P-PERF-37 taught the teardown line to REPORT the override pass (`writes=0/106
// flushed=0`) and the same `save=125ms` kept coming back on every timeframe
// switch, i.e. the number had an owner the line could not see. FOUR savers run in
// that window and only the override table was ever PRIMED — `SavePalRecent`
// (13 keys) and `SaveUIStates` (6 keys) recorded their first value in the ONE
// save that mattered (the teardown itself), so every switch paid their writes
// plus a terminal-wide `GlobalVariablesFlush` although nothing had been edited,
// while `SaveHTFCandlesSettings` wrote its 15 keys unconditionally with no
// shadow at all. Three of those blocks each flushed the terminal's whole table.
//
// The three rules that make a shadow free instead of decorative:
//  (1) ONE dry-run latch (`GVShadowDryRun`) obeyed by EVERY sink, so any block is
//      primed by REPLAYING ITS OWN WRITE ORDER from its own load pass - no second
//      key list that can drift out of sync with the writer;
//  (2) every saver only REQUESTS the disk copy (`GVFlushRequest`) while ONE owner
//      commits it (`GVFlushCommit`, this project's only `GlobalVariablesFlush`),
//      so a teardown with four writers touches the disk at most ONCE;
//  (3) every block REPORTS what it did (`GVLedger*`), so the next teardown line
//      NAMES its owner instead of leaving a duration unattributed.
//==============================================================================
static bool s_gvFlushOwed = false;
static int  s_gvFlushRuns  = 0;

#define GV_BLOCK_OVERRIDES 0
#define GV_BLOCK_PALETTE   1
#define GV_BLOCK_UI        2
#define GV_BLOCK_HTF       3
#define GV_BLOCK_COUNT     4
static int s_gvBlockWrites[GV_BLOCK_COUNT];
static int s_gvBlockSkipped[GV_BLOCK_COUNT];
static int s_gvBlockTotal[GV_BLOCK_COUNT];

// P-PERF-44 (1): the ONE priming latch. Set it, replay a saver's own write order,
// clear it: the shadow now knows what the terminal already holds.
void GVShadowDryRun(const bool on) { g_gvShadowDry = on; }

// P-PERF-44 (2): a saver ASKS, exactly one owner ANSWERS. Idempotent by design -
// the flag collapses four requests into the one disk serialisation they need.
void GVFlushRequest() { s_gvFlushOwed = true; }

bool GVFlushCommit()
{
   if(!s_gvFlushOwed) return false;
   s_gvFlushOwed = false;
   s_gvFlushRuns++;
   GlobalVariablesFlush();
   return true;
}

// P-PERF-44 (3): the block ledger. Every saver reports on EVERY pass and always
// BEFORE its own early return, because a counter that survives a no-op pass is a
// counter that lies about the next teardown.
void GVLedgerReport(const int block, const int writes, const int total)
{
   if(block < 0 || block >= GV_BLOCK_COUNT) return;
   s_gvBlockWrites[block]  = writes;
   s_gvBlockSkipped[block] = (total > writes) ? (total - writes) : 0;
   s_gvBlockTotal[block]   = total;
}

void GVLedgerResetAll()
{
   for(int i = 0; i < GV_BLOCK_COUNT; i++)
   {
      s_gvBlockWrites[i]  = 0;
      s_gvBlockSkipped[i] = 0;
      s_gvBlockTotal[i]   = 0;
   }
   s_gvFlushRuns = 0;
}

int GVLedgerWrites(const int block)  { if(block < 0 || block >= GV_BLOCK_COUNT) return 0; return s_gvBlockWrites[block]; }
int GVLedgerSkipped(const int block) { if(block < 0 || block >= GV_BLOCK_COUNT) return 0; return s_gvBlockSkipped[block]; }
int GVFlushRuns() { return s_gvFlushRuns; }

//==============================================================================
// P-PERF-37 - THE SAVE PASS MUST BE ABLE TO SAY WHAT IT ACTUALLY WROTE
//
// The teardown ledger reports save=78ms on an ordinary timeframe switch, and a
// number without a cause is exactly what this project refuses to act on. The
// whole point of the P-PERF-27 write shadow is that an untouched session costs
// ZERO terminal calls and NO disk flush - so either the shadow is being defeated
// by a handful of volatile keys (which then drag a terminal-wide
// GlobalVariablesFlush along with them), or the pass is not what it claims.
//
// These counters answer it from the log instead of from an argument, and the
// first few NAMES are kept so the culprit is named, not merely counted.
//==============================================================================
static int    s_rsWrites  = 0;   // keys that really reached the terminal
static int    s_rsSkipped = 0;   // keys the shadow proved already on disk
static bool   s_rsFlushed = false;
static int    s_rsNamedCount = 0;
static string s_rsNamed[4];      // the first few writers of this pass
#define RS_NAMED_MAX 4

void RSShadowReset()
{
   s_rsSlot = 0;
   s_rsDirty = false;
   s_rsWrites = 0;
   s_rsSkipped = 0;
   s_rsFlushed = false;
   s_rsNamedCount = 0;
}

int  RSSaveWrites()  { return s_rsWrites; }
int  RSSaveSkipped() { return s_rsSkipped; }
bool RSSaveFlushed() { return s_rsFlushed; }
string RSSaveNamed(const int i)
{
   if(i < 0 || i >= s_rsNamedCount) return "";
   return s_rsNamed[i];
}
int RSSaveNamedCount() { return s_rsNamedCount; }

// P-PERF-37: remember the first few keys that really wrote, so the teardown line
// can NAME what defeated the shadow instead of only reporting how long it took.
void RSNameWriter(const string name)
{
   if(s_rsNamedCount >= RS_NAMED_MAX) return;
   s_rsNamed[s_rsNamedCount++] = name;
}

#endif // RUNTIME_PERSIST_MQH
