// DrawStrip_DiagBudget.mqh — P-PERF-177 (2026-11-06)
// The ONE owner of "how many FLUSHED diagnostic lines may one second cost".
// Split out of DrawStrip_Base.mqh by owner (contract §7: 1500-line ceiling —
// Base sat AT 1500 before this rule, so it had no room for another line).
// The emitter itself stays in Base: P-LOG-3's gate owns that body.
#ifndef BIOTAK_DRAWSTRIP_DIAGBUDGET_MQH
#define BIOTAK_DRAWSTRIP_DIAGBUDGET_MQH

//--- P-LOG-3b (moved verbatim from DrawStrip_Base.mqh) — AND THE FILE IS PER
//--- CHART, NOT PER SYMBOL. MEASURED 21:52..21:58 with the panel open on
//--- EURUSD,M1 AND EURUSD,H1: `Symbol()` names both charts the same, so each
//--- instance opened its OWN handle to ONE path and wrote it from its own
//--- position. The file stopped growing (62,965 bytes at 21:52:50 and again at
//--- 21:58:51) while two charts were emitting whole frames, and the two frames
//--- the bytes actually held were both the M1 chart's (221 and 230 lines,
//--- matching the journal's EURUSD,M1 at 21:52:49/21:52:50) — the H1 frames
//--- the screen was showing were nowhere in it. `ChartID()` is what separates
//--- two charts of one symbol, so the name carries it.

//--- P-PERF-177 — A FLUSHED LINE IS A BUDGET, NOT A RIGHT.
//--- MEASURED on the live AMarkets terminal, 2026-11-06 02:02..02:07 (XAUUSD,M15):
//--- `MQL4\Files\biotak_diag_XAUUSD_134362571361933148.txt` grew to 1,247 lines;
//--- the journal logged 100 lines in ONE second, and the 2026-11-05 stress frame
//--- hit 1,645 lines in one second. EVERY line costs a Print (terminal RAM
//--- buffer), a FileWrite AND a FileFlush, on the interface thread, inside the
//--- user's own gesture. `DSTRIP_DIAG` stays 1 (contract.md:321) and P-LOG-3's
//--- rule is kept WHOLE: every line that IS emitted is still flushed. What
//--- changes is that a runaway producer can no longer emit an unbounded number.
//--- A dropped line is counted and reported once at the next window, so a silent
//--- channel can never be mistaken for a quiet one. Critical witnesses
//--- (warnings, stress verdicts, the hang ledger and the PALAPPLY witness the
//--- 02:07 freeze ends on) are NEVER dropped — those are the lines a hang is
//--- read from.
#define DSTRIP_DIAG_MAX_LPS 120
static uint s_dsDiagWinMs    = 0;
static int  s_dsDiagWinLines = 0;
static int  s_dsDiagWinDrop  = 0;

bool DrawStripDiagCritical(const string line)
{
   return (StringFind(line, "[W]") == 0 || StringFind(line, "[E]") == 0 ||
           StringFind(line, "[STRESS]") == 0 || StringFind(line, "[P-HANG]") == 0 ||
           StringFind(line, "[P-COLOR]") == 0 ||
           StringFind(line, "[drawstrip] PALAPPLY") == 0);
}

bool DrawStripDiagBudgetAllow(const string line)
{
   uint now = GetTickCount();
   if(s_dsDiagWinMs == 0 || now < s_dsDiagWinMs || now - s_dsDiagWinMs >= 1000)
   {
      if(s_dsDiagWinDrop > 0)
         Print("[diag] dropped " + IntegerToString(s_dsDiagWinDrop) +
               " lines in the last second (budget " +
               IntegerToString(DSTRIP_DIAG_MAX_LPS) + "/s, P-PERF-177)");
      s_dsDiagWinMs = now;            // a GetTickCount wrap starts a fresh window
      s_dsDiagWinLines = 0;
      s_dsDiagWinDrop  = 0;
   }
   bool critical = DrawStripDiagCritical(line);
   if(!critical && s_dsDiagWinLines >= DSTRIP_DIAG_MAX_LPS)
   { s_dsDiagWinDrop++; return false; }
   s_dsDiagWinLines++;
   return true;
}

#endif // BIOTAK_DRAWSTRIP_DIAGBUDGET_MQH
