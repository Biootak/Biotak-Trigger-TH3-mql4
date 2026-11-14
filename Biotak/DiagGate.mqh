// DiagGate.mqh — P-PERF-178 (2026-11-06) — THE SHIPPED BUILD IS SILENT.
//
// MEASURED. Process 12600 sat Responding=False on 0/10 samples over 20 s with
// one thread burning CPU; the journal stopped at 02:02:27.770 and the flushed
// channel stopped after the PALAPPLY witness at 02:07:20.541. Its last 400
// lines were 145 [gest], 93 [pal] and 66 [drawstrip] lines; the previous day's
// journal held 1,645 lines in ONE second and 18,116 copies of one [gest]
// shape. P-PERF-177 put a 120 lines/s budget on the channel, but a budget is
// still a Print + FileWrite + FileFlush on the interface thread, and every one
// of the 220 call sites builds its whole string BEFORE asking the budget.
//
// The user's ruling (2026-11-06): «لاگ ها اگر لازم نیستش غیر فعال بشه پیش فرض»
// — if the logs are not needed, they are OFF by default. They are not needed
// in a shipped build. WARN/ERROR witnesses do NOT ride this switch: Logger.mqh
// keeps _LOG_GATE_W / _LOG_GATE_E always active (BuildConfig.mqh:28-36), and
// [STRESS] verdicts also Print directly (TH3_Stress_Test.mq4:148), so every
// measurement this project relies on survives the flip.
//
// HOW TO RE-ENABLE FOR A HUNT: uncomment `//#define DEBUG_BUILD` in
// BuildConfig.mqh (the project's existing debug opt-in — do NOT invent a new
// flag). With DEBUG_BUILD defined this file defines NO macro at all, so all
// 220 call sites call the real flushed writer in DrawStrip_Base.mqh again.
// That is an investigation build, never a release build.
//
// P-PERF-181 (2026-11-06) — AN #include IS NOT A RE-ARM. MEASURED with the
// three compile probes in build-logs/_DiagGateProbe{A,B,C}.mq4:
//   A: `#define F(_line) Nop()` + F(<undefined call>) -> 0 errors, 0 warnings,
//      so build 1492 DOES support function-like macros and DOES discard the
//      argument (this gate's mechanism is sound).
//   B: the same undefined call with NO macro -> error 168, so A's green is real.
//   C: arm -> #undef -> real function -> `#include` the guard-free header again
//      -> error 168, and its compiler log prints exactly ONE
//      "including '_ProbeInc.mqh'" line. MetaEditor includes a file only ONCE
//      per compilation unit and SILENTLY SKIPS every later include of the same
//      path, even with no include guard.
// The original P-PERF-178 re-armed by re-including THIS file after
// DrawStrip_Base.mqh / FibPen.mqh. After their #undef the interceptor was
// therefore NEVER restored and every call site below them called the real
// flushed writer. LIVE PROOF: the shipped PRODUCTION (FULL) build loaded at
// 04:16:36 (src=e77d1d7726767039, compiled 04:12:35) still created EIGHT
// biotak_diag_*.txt files at 04:16:50, ~394 bytes each, full of [P-SESS] /
// [BK-OWNER] init lines; that session was idle, so the zero [gest]/[pal]
// counts were "no trigger", NOT "gate worked".
//
// THIS FILE IS INCLUDED EXACTLY ONCE (BuildConfig.mqh, the first include).
// Every real writer re-arms INLINE with the SAME define, under a DEBUG_BUILD
// guard, immediately after its own undef + definition. The undef below still
// exists so an accidental re-include is legal instead of a macro redefinition.

#ifdef DrawStripDiagEmit
   #undef DrawStripDiagEmit
#endif

#ifndef DEBUG_BUILD
   // The replacement NEVER mentions _line. The preprocessor therefore DISCARDS
   // the argument: not one StringFormat, ObjectGetInteger/ObjectGetString,
   // concatenation, Print, FileWrite or FileFlush inside those 220 call sites
   // is compiled. A macro that passed _line to ANY function would still
   // evaluate every argument and keep the per-object census loops as expensive
   // as ever, so what it calls must take NO argument at all.
   // A CALL (not `nothing` and not `(0)`) is deliberate. An empty replacement
   // leaves `if(cond) ;` at six call sites -> MetaEditor warning 69 "empty
   // controlled statement"; `(0)` leaves `(0);` at 47 sites -> warning 178
   // "expression has no effect". The verification contract demands 0 warnings.
   // `DrawStripDiagGateNop()` is one real statement, binds a trailing `else`
   // correctly, and still never touches _line, so the argument is discarded.
   // The call sites keep their names: P-LOG-3 / P-DRAW-126 and dozens of
   // witness gates own those names as the flushed-channel contract.
   #ifndef BIOTAK_DIAG_NOP_DEFINED
   #define BIOTAK_DIAG_NOP_DEFINED
   void DrawStripDiagGateNop() { }
   #endif
   #define DrawStripDiagEmit(_line) DrawStripDiagGateNop()
#endif
