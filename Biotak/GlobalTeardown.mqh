//+------------------------------------------------------------------+
//| GlobalTeardown.mqh - P-SIZE-1500 (2026-11-16)                     |
//| THE TERMINAL'S OWN TABLE, SWEPT AND RESTORED.                     |
//|                                                                   |
//| ONE OWNER, split out of GlobalVariables.mqh at the 1500-line      |
//| ceiling (contract 7): the REMOVE sweep of every key this chart     |
//| wrote, and the epsilon read that turns a stored double back into   |
//| a bool. Both run at attach/deinit, never per frame. The file is    |
//| included at the END of GlobalVariables.mqh, so every key name and  |
//| helper above it is still in scope.                                |
//+------------------------------------------------------------------+
#ifndef GLOBAL_TEARDOWN_MQH
#define GLOBAL_TEARDOWN_MQH

void CleanupAllGlobalVariables() {
    string chartIdStr = GetCachedChartIdStr();
    string rawSymbolName = GetCachedSymbol();
    string sanitizedSymbolName = SanitizeSymbolName(rawSymbolName);
    string gvars[];
    ArrayResize(gvars, 34);
    gvars[24] = "Biotak_CustomPrice_" + chartIdStr;             // P-UI-56: the live (chart-scoped) pair
    gvars[25] = "Biotak_CustomPriceOverride_" + chartIdStr;     //   must not outlive the indicator
    gvars[0]  = "Biotak_isHidden_" + chartIdStr;
    gvars[1]  = "Biotak_CustomPrice_" + rawSymbolName;
    gvars[2]  = "Biotak_LockTF_" + chartIdStr;
    gvars[3]  = "Biotak_LockTFPeriod_" + chartIdStr;
    gvars[4]  = "Biotak_TriggerLevels_" + chartIdStr;
    gvars[5]  = "Biotak_CustomPriceOverride_" + rawSymbolName;
    gvars[6]  = "Biotak_StepMode_" + chartIdStr;
    gvars[7]  = "Biotak_Factor_" + chartIdStr;
    gvars[8]  = "Biotak_TH3Freq_" + chartIdStr;
    gvars[9]  = "Biotak_TH3FreqIdx_" + chartIdStr;
    gvars[10] = "Biotak_LinesVisible_" + chartIdStr;
    gvars[11] = "Biotak_ATRLabels_" + chartIdStr;
    gvars[12] = "Biotak_THLabels_" + chartIdStr;
    gvars[13] = "Biotak_LastTFSwitch_" + chartIdStr;
    gvars[14] = "Biotak_BaseInit_" + chartIdStr;
    gvars[15] = "Biotak_ATRWarmup_" + chartIdStr;
    gvars[16] = "Biotak_TH3_NeedsUpdate_" + chartIdStr;
    gvars[17] = "Biotak_SSLSFirst_" + chartIdStr;
    gvars[18] = "Biotak_CustomPrice_" + sanitizedSymbolName;
    gvars[19] = "Biotak_CustomPriceOverride_" + sanitizedSymbolName;
    gvars[20] = "Biotak_ViewLock_" + chartIdStr;
    gvars[21] = "Biotak_ViewAnchorT_" + chartIdStr;
    gvars[22] = "Biotak_ViewAnchorMin_" + chartIdStr;
    gvars[23] = "Biotak_ViewAnchorMax_" + chartIdStr;
    // P-UI-90: the view-ownership pair + its stamp go with the chart they describe —
    // a REMOVE empties the chart, so nothing here has a reason to outlive it.
    gvars[26] = "Biotak_ViewScroll_" + chartIdStr;
    gvars[27] = "Biotak_ViewCtx_" + chartIdStr;
    gvars[28] = "Biotak_ViewKnown_" + chartIdStr;
    gvars[29] = "Biotak_StepFactor_" + chartIdStr;              // P-UI-98: the step override dies with the chart
    gvars[30] = "Biotak_LockTFSym_" + rawSymbolName;              // P-UI-142: the lock's symbol twins
    gvars[31] = "Biotak_LockTFPeriodSym_" + rawSymbolName;
    gvars[32] = "Biotak_LevelsOffDefault_" + chartIdStr;         // P-UI-119: one-time default stamp
    gvars[33] = "Biotak_TargetsOffDefault_" + rawSymbolName;     // P-UI-119b: one-time targets stamp
    for(int i = 0; i < ArraySize(gvars); i++) {
        if(GlobalVariableCheck(gvars[i])) GlobalVariableDel(gvars[i]);
    }
    // Base/Knot tool direction keys are dynamic (one per box id) â€” sweep by
    // prefix so a removed indicator never leaves stale direction state.
    // (P-DRAW-05 retired: the drawing toolbar's templates live in a FILE now â€”
    //  P-DRAW-07 â€” because a slot's NAME does not fit in a double. Nothing of
    //  ours is left in the GV table, so this sweep stays the box's own.)
    // P-UI-142: the BKS_ symbol twins die here too (same boxes, other prefix).
    for(int k = GlobalVariablesTotal() - 1; k >= 0; k--)
    {
        string bkn = GlobalVariableName(k);
        if(StringFind(bkn, "Biotak_BK_") == 0) GlobalVariableDel(bkn);
        if(StringFind(bkn, "Biotak_BKS_") == 0) GlobalVariableDel(bkn);
    }
}

//+------------------------------------------------------------------+
//| Restore Bool GlobalVar (epsilon-based, matching MT5)             |
//+------------------------------------------------------------------+
bool RestoreBoolGlobalVar(const string gvarName, bool defaultVal) {
    if(GlobalVariableCheck(gvarName)) {
        double gvarValue = GlobalVariableGet(gvarName);
        bool isZero = MathAbs(gvarValue - 0.0) < EPSILON_GENERAL;
        bool isOne  = MathAbs(gvarValue - 1.0) < EPSILON_GENERAL;
        if(isZero || isOne) {
            return isOne;
        } else {
            DEBUG_PRINTF2("OnInit: Corrupted state for ", gvarName, ", resetting");
            GlobalVariableSet(gvarName, defaultVal ? 1.0 : 0.0);
            return defaultVal;
        }
    }
    return defaultVal;
}
#endif // GLOBAL_TEARDOWN_MQH
