// BiotakMenu_Tips.mqh - BiotakMenu_A.mqh split 2026-11-19: exact lines
// 1384-1536, byte-identical, zero renames (P-SIZE-1500: the file sat ON the
// 1500-line ceiling, so the base-mark wiring could not grow it by one line).
// Included BELOW BiotakMenu_A.mqh, because every name these two functions read
// (CIR_*, the g_ flags, CircHtfBadgeLabel, CircFeatureOn) is defined above them
// in A, and ABOVE BiotakMenu_B.mqh, which is the first caller (the hover tip).
#ifndef BIOTAK_MENU_TIPS_MQH
#define BIOTAK_MENU_TIPS_MQH

// Live status fragment for a ring/tools feature ("ON", "H4", "Combo", ...).
// CircItemTooltip embeds it so the hover text always shows the CURRENT state:
// every state change re-runs CircConfigureIcon (icon tooltip) +
// CircUpdateItemState/ToolsUpdateItemState (bg tooltip), and the per-tick
// UpdateMenuSyncIfChanged fingerprint already covers all these values
// (on/off flags + CircBadgeText), so hotkey/panel changes refresh tooltips too.
string CircTooltipStatus(const int i)
{
   if(i == CIR_ZONES)             return g_showMidZones ? "ON" : "OFF";
   if(i == CIR_TRIGGER)           return g_triggerLevelsEnabled ? "ON" : "OFF";
   if(i == CIR_ATR)               return g_atrLabelsVisible ? "ON" : "OFF";
   if(i == CIR_TH)
   {
       if(g_thLabelsMode == 1) return "Fractal";
       if(g_thLabelsMode == 2) return "Standard";
       return "Off";
   }
   // VIEWLOCK-OFF:
   //if(i == CIR_VLOCK)             return g_viewLockEnabled ? "ON" : "OFF";
   // TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF.
   // P-UI-96: the status is a STATE, not a sentence — the audit substitutes the
   // longest literal here into EVERY tooltip title (`ui-text-audit`
   // `tooltip_texts`), so a longer phrase does not just widen this one tip, it
   // pushes all ten past CIRC_TIP_INNER at every DPI (measured: 328px for 270px
   // of room). "Ready"/"Drawing"/"Disabled" are the same three words the
   // measuring tool next door uses, and they are what the NEXT press does.
   if(i == CIR_TH3)
   {
#ifndef BUILD_LITE
      if(TH3SessionActive())   return "Drawing";
      if(!g_enableTH3Tool)     return "Disabled";
      return "Ready";
#else
      return g_enableTH3Tool ? "Enabled" : "Disabled";
#endif
   }
   if(i == CIR_HTF)
   {
      string st = g_UI.showHTF ? "ON" : "OFF";
      // P-UI-92: the badge names the TF, so the MODE has to be named here or
      // Structure and Pattern are indistinguishable (both read "4H" on M15).
      string mode = HTFTfModeName();
      if(mode != "") st += " · " + mode;
      string lbl = CircHtfBadgeLabel(g_HTFPeriod);
      if(lbl != "") st += " · " + lbl;
      return st;
   }
   if(i == CIR_PIN)
   {
      if(g_customPriceLineCreated && g_customTHStartPrice > 0)
         return DoubleToString(g_customTHStartPrice, Digits);
      return "Not placed";
   }
   if(i == CIR_STEP_OVERRIDE)
   {
      ENUM_STEP_CALCULATION_MODE sm = GetCurrentStepMode();
      if(sm == SS_LS_STEP) return "SS-LS";
      if(sm == COMBO_STEP) return "Combo";
      if(sm == FACTOR_STEP) return "Factor";
      return "TH";
   }
   // FACTORBTN-OFF:
   //if(i == CIR_FACTOR_OVERRIDE)
   //{
   //   if(g_factorValueOverride > 0) return DoubleToString(g_factorValueOverride, 0);
   //   return "Auto";
   //}
   if(i == CIR_BASEKNOT)
   {
      if(BaseKnotSessionActive()) return "Drawing";
      int n = BaseKnotCount();
      return (n > 0 ? IntegerToString(n) + " set" : "Ready");
   }
    if(i == CIR_BASEMARK)   // P-BASEMARK-01 — what the NEXT press does
    {
       if(CircBaseMarkArmed()) return "Drawing";
       return "Ready";
    }
    if(i == CIR_HRAY)   // P-HR-01: the next press arms/cancels, like the measure tool
    {
       if(HRaySessionActive()) return "Drawing";
       return "Ready";
    }
    if(i == CIR_PATH)
    {
       if(PathSessionActive()) return "Drawing";
       return "Ready";
    }
    if(i == CIR_SCALE)   // P-UI-159: the chart's own bit, not an indicator state
    {
       return (ChartGetInteger(0, CHART_SCALEFIX) != 0) ? "Fixed" : "Auto";
    }
   if(i == CIR_HIDE)    // P-UI-160: the mute's own reader answers — what the NEXT press shows
   {
      return IsIndicatorHidden() ? "Hidden" : "Visible";
   }
   if(i == CIR_SESSIONS)          return g_sessMaster ? "ON" : "OFF";   // P-SESS
   if(i == CIR_TH3MODE)           return (g_th3DrawingMode == TH3_MODE_LEG ? "LEG" : "AB=CD");   // P-TH3-STEP-23
#ifndef BUILD_LITE
   if(i == CIR_LEG)
   {
      if(LegMeasureSessionActive()) return "Drawing";
      return "Ready";
   }
#endif
   if(i == CIR_TOOLS)             return g_ToolsOpen ? "Open" : "Closed";
   return "";
}

string CircItemTooltip(const int i)
{
   switch(i)
   {
      // P-UI-120: ONE line per item now — the state fragment IS the second sentence
      // that used to sit under the title, so the chip says what the NEXT press does
      // without a second caption nobody's eye reached. The old "Click: … · Hold: …"
      // tails are in git history (this is a one-string restore, not a lost rule).
      case CIR_ZONES:           return "Zones & Levels · " + CircTooltipStatus(i);
      case CIR_TRIGGER:         return "Trigger Zones · " + CircTooltipStatus(i);
      case CIR_ATR:             return "ATR Labels · " + CircTooltipStatus(i);
      case CIR_TH:              return "TH Labels · " + CircTooltipStatus(i);
       // VIEWLOCK-OFF: case CIR_VLOCK: return "View Lock";
      // "Movement step", not "frequency": the badge/label number is how far one
      // step of the move is (AB cut into 100/step pieces), not a frequency.
      // P-UI-96: the press ARMS the AB=CD draw (X, A, B, C) — the tool's own
      // momentary path, the same shape BASEKNOT uses. It used to toggle the
      // ENABLED flag, which is why "Click: toggle TH3" produced no drawing: the
      // AB=CD session was reachable only from the V key. The status fragment is
      // the item's own state, so the tip says what the NEXT press does instead
      // of what one flag is set to.
      case CIR_TH3:             return "TH3 Movement Step · " + CircTooltipStatus(i);   // TH3TOOL-ON (2026-09-19)
      case CIR_HTF:             return "HTF Candles · " + CircTooltipStatus(i);
      case CIR_PIN:             return "Custom Price Pin · " + CircTooltipStatus(i);
       case CIR_STEP_OVERRIDE:   return "Step Mode · " + CircTooltipStatus(i);
      // FACTORBTN-OFF: case CIR_FACTOR_OVERRIDE: return "Factor Override · ...";
      case CIR_BASEKNOT:        return "Base / Knot Measure · " + CircTooltipStatus(i);
      // P-BASEMARK-01: the B-key base mark - the user named it "Step" (2026-11-19);
      // the (B) is the hotkey hint the F cell also carries, and the status says
      // what the NEXT press does. Renaming is this one literal.
      case CIR_BASEMARK:        return "Step (B) · " + CircTooltipStatus(i);
      case CIR_HRAY:            return "Horizontal Ray · " + CircTooltipStatus(i);   // P-HR-01
      case CIR_PATH:            return "Path · " + CircTooltipStatus(i);
      case CIR_SCALE:           return "Chart Scale · " + CircTooltipStatus(i);   // P-UI-159
      case CIR_HIDE:            return "Hide / Show All (F) · " + CircTooltipStatus(i);   // P-UI-160
      case CIR_SESSIONS:        return "Sessions · " + CircTooltipStatus(i);   // P-SESS
      case CIR_TH3MODE:         return "TH3 Draw Mode · " + CircTooltipStatus(i);   // P-TH3-STEP-23
      case CIR_LEG:             return "Leg Measure · " + CircTooltipStatus(i);
      case CIR_TOOLS:           return "Biotak Tools · " + CircTooltipStatus(i);
      // P-UI-131: a DOOR has no state to report, so the tip names the card instead
      // of appending an empty status fragment (" · " with nothing after it).
      case CIR_GENERAL:         return "General Settings · engine, grid, interface";
   }
   return "";
}
#endif // BIOTAK_MENU_TIPS_MQH
