  #property copyright "Copyright 2025, Biotak Project"
#property link      "https://www.mql5.com"
#property strict

#ifndef LEVEL_PIPELINE_MQH
#define LEVEL_PIPELINE_MQH

#include "ZoneBand_Owner.mqh"   // P-ZB-01: the band's ONE resolver, its seats and its drag flag (above its caller)
#include "LevelPipe_A.mqh"
#include "LevelPipe_Structure.mqh"   // P-SIZE-1500: the structure recolour walk (asked by LevelPipe_B + EventHandlers_Objects)
#include "LevelPipe_Triggers.mqh"    // P-SIZE-1500: stage 5b, the trigger line paint (called by LevelPipe_B)
#include "LevelPipe_B.mqh"

#endif // LEVEL_PIPELINE_MQH
