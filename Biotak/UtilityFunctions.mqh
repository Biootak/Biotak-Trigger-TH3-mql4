  //+------------------------------------------------------------------+
//|                                            UtilityFunctions.mqh |
//|                                  Copyright 2025, Biotak Project  |
//|                                      General Utility Functions   |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, Biotak Project"
#property link      "https://www.mql5.com"
#property strict

// CRITICAL: Include guard to prevent duplicate symbols
#ifndef UTILITY_FUNCTIONS_MQH
#define UTILITY_FUNCTIONS_MQH

#include "Util_A.mqh"
//--- P-PERF-174: the repaint's ONE owner, split out of Util_A by owner (contract §7).
//--- Included AFTER Util_A because it paces with CHASE_FRAME_DUTY, the constant the
//--- chase frame beside ChaseFrameRedraw already owns — one spelling, one rule.
#include "RepaintPace.mqh"
#include "Util_B.mqh"

#endif // UTILITY_FUNCTIONS_MQH

