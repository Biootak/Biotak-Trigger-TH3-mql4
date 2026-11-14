//+------------------------------------------------------------------+
//| Toolbar_TagText.mqh â€” THE TAG WRITER AND ITS CUT (P-HANG-02)      |
//|                                                                  |
//| P-SIZE-1500 (2026-11-06): `Toolbar_A.mqh` was at 1,526 lines and  |
//| the ceiling is 1,500. The split is by OWNER, not by length: the  |
//| one tag WRITER (`DrawDescTag`) and the one CUT it heals with     |
//| (`DrawTagCut`) are the whole of the string surgery; the tag      |
//| STORE (rows, extractor, blob/put, attach heal) stays in          |
//| `Toolbar_A.mqh` where the kind test lives. Included MID-FILE,    |
//| right where these two stood, because `DrawDescTag` is called     |
//| from `DrawSlotColorStore` below and from FibPen/Toolbar_B after. |
//+------------------------------------------------------------------+
#ifndef BIOTAK_TOOLBAR_TAGTEXT_MQH
#define BIOTAK_TOOLBAR_TAGTEXT_MQH

//--- P-HANG-02 (2026-11-06) â€” THE HEAD THAT IS NOTHING IS NOT "EVERYTHING".
//---
//--- MEASURED, this terminal (MT4 build 1492): `StringSubstr(s, 0, 0)` answers the WHOLE
//--- string, not "". The tag cut asks exactly that whenever the tag stands at position 0 â€”
//--- and the tag LEADS by construction (`return want + " " + out` below), so the SECOND
//--- colour change on any drawing IS that case. The heal loop in `DrawDescTag` then read
//--- the same bytes back every pass and never finished:
//---   [STRESS] S11x i=1 enter=s0d-tag                       <- then nothing, ever
//---   [STRESS] S11x i=1 probe at=0 e=9 sub10_len=0 sub10=[]  <- the TAIL is ""
//---   [STRESS] S11x i=1 probe=loop iters=40 out_len=10 [[CL887700]]  <- unchanged
//--- CPU 100% on one core, RAM flat at 412 MB for 90 s, terminal killed by the launcher.
//--- That is the user's Â«ÙˆÙ‚ØªÛŒ Ø±Ù†Ú¯ Ø¹ÙˆØ¶ Ù…ÛŒÚ©Ù†Ù… Ø¨Ø§Ú©Ø³ Ø±Ùˆ Ù‡Ù†Ú¯ Ù…ÛŒÚ©Ù†Ù‡Â»: the FIRST pick is clean
//--- (no tag to cut), the second hangs. A cut whose head is empty is an empty head.
//--- ONE owner for the cut â€” every tag site in Toolbar_A and in FibPen asks it.
string DrawTagCut(const string s, const int at, const int e)
{
   int len = StringLen(s);
   string head = (at > 0) ? StringSubstr(s, 0, at) : "";
   string tail = (e + 1 < len) ? StringSubstr(s, e + 1) : "";
   return head + tail;
}
//--- set/replace ONE `[TAGvalue]`, keeping every other byte. The tag LEADS, so
//--- `BoxMarkWrite`'s `pre` (everything before ` [BX`) keeps it and the extras of
//--- P-DRAW-21/22 survive a colour write.
string DrawDescTag(const string d, const string tag, const string val)
{
   string out = d;
   //--- P-DRAW-136b (2026-11-01) â€” EVERY copy, not just the first. An orphan `[CLâ€¦`
   //--- left without its `]` by an older build's string surgery could never be matched
   //--- again (`StringFind` walked to a `]` that was not there), so each new colour
   //--- prepended a FRESH tag and never removed the old one: MEASURED on his own fibo,
   //--- six `[CLâ€¦` blocks in one description. The loop is the healer; a desc with one
   //--- tag pays exactly the one pass it paid before.
   //--- P-HANG-02: and the healer must SHRINK. `DrawTagCut` always removes `tag + "]"`,
   //--- so this loop ends; the length fence below turns any future non-shrinking cut
   //--- into Â«the tag staysÂ» (the old bytes, the old look) instead of a frozen terminal.
   while(true)
   {
      int at = StringFind(out, tag);
      if(at < 0) break;
      int e = StringFind(out, "]", at + StringLen(tag));
      if(e <= at) break;
      string cut = DrawTagCut(out, at, e);
      if(StringLen(cut) >= StringLen(out)) break;   // P-HANG-02 fence: never spin on a cut that cut nothing
      out = cut;
   }
   while(StringLen(out) > 0 && StringGetCharacter(out, 0) == ' ') out = StringSubstr(out, 1);
   string want = tag + val + "]";
   return (out == "") ? want : (want + " " + out);
}

#endif // BIOTAK_TOOLBAR_TAGTEXT_MQH
