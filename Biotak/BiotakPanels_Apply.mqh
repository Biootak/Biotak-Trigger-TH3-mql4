// BiotakPanels_Apply.mqh - BiotakPanels split 2026-09-29: exact lines 3819-4850 of BiotakPanels.mqh, byte-identical, zero renames.
#ifndef BIOTAK_PANELS_APPLY_MQH
#define BIOTAK_PANELS_APPLY_MQH

string g_BkMiniBox = "";

//+------------------------------------------------------------------+
//| Base Box STYLE presets — one tap applies a curated full look      |
//| (border + R + 3 line colors). Custom = manual edits (selector     |
//| only, tapping it is a no-op). Same mirrors as card 12 — the mini |
//| and full PRESET rows delegate here, never duplicated.             |
//+------------------------------------------------------------------+
struct BkPreset
{
   color border;
   int   style;   // native ENUM_LINE_STYLE value
   int   width;
   int   tr;
   int   rr;
   color entry;
   color sl;
   color tp;
   color fill;    // TV-parity 2026-09-07: Style-tab bucket
   int   fillTr;  // (the shipped preset = 100 invisible = the hollow look)
   color text;    // TV-parity: Text-tab color
   int   textSize;
   int   bi;      // 0 Reg · 1 Bold · 2 Italic · 3 B+I
   int   align;   // 0 Left · 1 Center · 2 Right
   int   valign;  // 0 Top · 1 Inside · 2 Bottom (TV Inside-dropdown)
};
void BkPresetGet(const int i, BkPreset &p)
{
   if(i == 1)         // Ocean
   {
      p.border=C'41,182,246'; p.style=STYLE_SOLID; p.width=2; p.tr=0; p.rr=BK_TP_PLAN_MAX;   // P-BK-50: all three plan legs (the shipped look)
      p.entry=C'41,182,246'; p.sl=C'240,98,146'; p.tp=C'102,187,106';
      p.fill=C'41,182,246'; p.fillTr=80;
      p.text=C'255,255,255'; p.textSize=10; p.bi=0; p.align=2; p.valign=1;
   }
   else if(i == 2)    // Mono
   {
      p.border=C'176,190,197'; p.style=STYLE_DASH; p.width=1; p.tr=0; p.rr=BK_TP_PLAN_MAX;   // P-BK-50
      p.entry=C'144,164,174'; p.sl=C'120,144,156'; p.tp=C'207,216,220';
      p.fill=C'176,190,197'; p.fillTr=88;
      p.text=C'207,216,220'; p.textSize=10; p.bi=0; p.align=2; p.valign=1;
   }
   else               // 0 Navy (the shipped look — P-BK-69)
   {
      p.border=C'0,0,139'; p.style=STYLE_SOLID; p.width=2; p.tr=0; p.rr=BK_TP_PLAN_MAX;   // P-BK-69: the mark's ink (and its points') — dark blue
      p.entry=C'46,139,87'; p.sl=C'220,50,50'; p.tp=C'30,144,255';
      p.fill=BIO_CLR_BRAND; p.fillTr=100;   // P-UI-117: the brand token, not a second literal
      p.text=C'255,255,255'; p.textSize=10; p.bi=0; p.align=2; p.valign=1;
   }
}
int BkPresetMatch()   // 0/1/2 = preset, 3 = Custom (manual edits)
{
   for(int i = 0; i < 3; i++)
   {
      BkPreset p; BkPresetGet(i, p);
      if(g_boxBorderColor==p.border && (int)g_boxBorderStyle==p.style &&
         g_boxBorderWidth==p.width && g_boxBorderTransparency==p.tr &&
         g_bkTargetR==p.rr && g_bkEntryColor==p.entry &&
         g_bkStopColor==p.sl && g_bkTargetColor==p.tp &&
         g_boxFillColor==p.fill && g_boxFillTransparency==p.fillTr &&
         g_bkTextColor==p.text && g_bkTextSize==p.textSize &&
         BkBIFromMirrors()==p.bi && ClampInt(g_bkAlign,0,2)==p.align && ClampInt(g_bkVAlign,0,2)==p.valign) return i;
   }
   return 3;
}
int BkApplyPreset(const int i)   // apply + restyle live boxes + persist via flags
{
   if(i < 0 || i > 2) return REFRESH_NONE;   // Custom — nothing to apply
   BkPreset p; BkPresetGet(i, p);
   g_boxBorderColor=p.border; g_boxBorderStyle=(ENUM_LINE_STYLE)ClampInt(p.style,0,4);
   g_boxBorderWidth=ClampInt(p.width,1,5); g_boxBorderTransparency=ClampInt(p.tr,0,100);
   g_bkTargetR=ClampInt(p.rr,1,BK_TP_PLAN_MAX);   // P-BK-50: TP COUNT
   g_bkEntryColor=p.entry; g_bkStopColor=p.sl; g_bkTargetColor=p.tp;
   g_boxFillColor=p.fill; g_boxFillTransparency=ClampInt(p.fillTr,0,100);
   g_bkTextColor=p.text; g_bkTextSize=ClampInt(p.textSize,8,24);
   BkBIToMirrors(ClampInt(p.bi,0,3)); g_bkAlign=ClampInt(p.align,0,2); g_bkVAlign=ClampInt(p.valign,0,2);
   BaseKnotRestyleAll();
   return REFRESH_BUFFERS;   // OV_ persist rides via ApplyRefreshFlags
}

//+------------------------------------------------------------------+
//| Factory default for a row.                                        |
//| NOTE: must NOT read inpX — the RuntimeSettings #defines redirect    |
//| inpX to the CURRENT runtime copy (self-assign → Reset no-op).    |
//| Returns FactoryDefault() captures from RuntimeSettingsInit instead.|
//+------------------------------------------------------------------+
// ══════════════════════════════════════════════════════════════════════════
// PnlDefVal / PnlCurrent / PnlApply — PUBLIC entry points are DISPLAY-row
// keyed (that is what the renderer, the hit-tests and the click handler
// hold). Each one translates to the SETTING row first and delegates to its
// *Set twin below, which keeps the original per-card switch untouched. A
// section band owns no setting, so it answers a neutral value and applies
// nothing (PnlResetItem skips bands explicitly).
// ══════════════════════════════════════════════════════════════════════════
double PnlDefVal(const int item,const int row)
{
   int s = PnlSetRow(item,row);
   if(s < 0) return 0.0;
   return PnlDefValSet(item,s);
}

double PnlCurrent(const int item,const int row)
{
   int s = PnlSetRow(item,row);
   if(s < 0) return 0.0;
   return PnlCurrentSet(item,s);
}

int PnlApply(const int item,const int row,const double v)
{
   int s = PnlSetRow(item,row);
   if(s < 0) return REFRESH_NONE;      // a section band is not a control
   return PnlApplySet(item,s,v);
}

double PnlDefValSet(const int item,const int row)
{
   switch(item)
   {
      case 0: if(row==0) return FactoryDefault(FF_TRIGGER_TRANSPARENCY);
              if(row==1 || row==2) return 3;   // COLOR rows → palette sentinel
              if(row==4) return -1;            // P-UI-131j: LABEL OPACITY — AUTO
              return (FactoryDefault(FF_TRIGGER_SHOW)>0.5)?1.0:0.0;   // row 3 — SHOW
      case 1: if(row==0) return (FactoryDefault(FF_SHOW_MIDZONES)>0.5)?1.0:0.0;
              if(row==1) return (FactoryDefault(FF_SHOW_LINES)>0.5)?1.0:0.0;
              if(row==2) return (int)FactoryDefault(FF_MIDZONE_STYLE);
              if(row==3) return FactoryDefault(FF_MIDZONE_TRANSPARENCY);
              if(row==4) return FactoryDefault(FF_MIDZONE_HEIGHT);
              if(row==5) return (int)FactoryDefault(FF_MIDZONE_BORDER_STYLE);
              if(row==6) return FactoryDefault(FF_MIDZONE_BORDER_WIDTH);
              if(row==7) return FactoryDefault(FF_MIDZONE_BORDER_TRANSPARENCY);   // P-UI-63
              // P-UI-131h: the sentinel shape card 0 uses for its COLOR rows, and -1 =
              // AUTO for the two opacities — the factory look IS the derivation, so
              // Reset returns to the soft, surface-anchored edge and to nothing pinned.
               if(row==14 || row==15) return 3;   // COLOR rows → palette sentinel
               if(row==16) return -1;  // TOP OPACITY AUTO
               if(row==17) return 1;   // P-UI-143: BOTTOM OPACITY card look as shipped
               if(row==19) return 0.0; // P-ZB-02: OFF = the drag moves its own edge only
               if(row==20) return (FactoryDefault(FF_ZONE_LINK)>0.5)?1.0:0.0;   // P-ZB-13
              if(row==8) return (FactoryDefault(FF_LS_FIRST)>0.5)?1.0:0.0;
              if(row==9) return (FactoryDefault(FF_SHOW_MIDPOINT)>0.5)?1.0:0.0;
              return 0;                        // rows 10-13 and 18 = NAV rows
      case 2: if(row==0) return (FactoryDefault(FF_SHOW_COUNTDOWN)>0.5)?1.0:0.0;
              if(row==1) return 3;   // COLOR row → palette sentinel
              if(row==2) return FactoryDefault(FF_COUNTDOWN_SIZE);
              if(row==3) return FactoryDefault(FF_COUNTDOWN_GAP);
              if(row==4) return (FactoryDefault(FF_SHOW_ATR)>0.5)?1.0:0.0;
              if(row==5) return (FactoryDefault(FF_ATR_TARGETS)>0.5)?1.0:0.0;
              if(row==21) return (FactoryDefault(FF_ATR_STEPS)>0.5)?1.0:0.0;   // P-LBL-16
              if(row==22) return FactoryDefault(FF_ATR_SIDE);   // P-LBL-19 (0 = TOP)
              if(row==6) return (FactoryDefault(FF_ATR_TRADE)>0.5)?1.0:0.0;
              if(row==7) return (FactoryDefault(FF_ATR_TRADE_SL)>0.5)?1.0:0.0;
              if(row==8) return (FactoryDefault(FF_ATR_TRADE_TP)>0.5)?1.0:0.0;
              if(row==9) return (FactoryDefault(FF_PIP_LABELS)>0.5)?1.0:0.0;
              if(row==10) return FactoryDefault(FF_ATR_ROW_GAP);
              if(row==11) return FactoryDefault(FF_TRADE_SIZE);
              if(row==12) return FactoryDefault(FF_STAMP_ROWS);
              if(row==13) return FactoryDefault(FF_TRADE_MARGIN);
              // P-UI-70d: the colour cells are palette-only rows - the sentinel
              // mirrors the COUNT COLOR row above (PnlColorKindSet owns the
              // colour itself, so the reset path goes through PnlSetColor).
              if(row>=14 && row<=18) return 3;
              if(row==19) return (FactoryDefault(FF_USE_LEG_ATR)>0.5)?1.0:0.0;   // P-LEGATR (0 = OFF)
              if(row==20) return 1.0;   // P-ANCHOR-LAST (shipped ON)
              return (FactoryDefault(FF_USE_LEG_ATR)>0.5)?1.0:0.0;   // trailing answers the TOP address (row 19)
      case 3: if(row==0) return (FactoryDefault(FF_SHOW_TH_LABELS)>0.5)?1.0:0.0;
              if(row==1) return (FactoryDefault(FF_TH_FRACTAL)>0.5)?1.0:0.0;
              if(row==2) return (FactoryDefault(FF_TH_STANDARD)>0.5)?1.0:0.0;
              if(row==3) return (FactoryDefault(FF_TH_TARGETS)>0.5)?1.0:0.0;
              if(row==7) return (FactoryDefault(FF_TH_STEPS)>0.5)?1.0:0.0;   // P-LBL-16
              if(row==8) return 1.0 - FactoryDefault(FF_ATR_SIDE);   // P-LBL-20: the retired TH EDGE row mirrors the pair
              if(row==4) return 40;                    // default margin bottom
              if(row==6) return 0.0;                    // P-TH-VOLNORM — OFF = classic TH (address 5 retired with the knob)
              return 40;                               // default margin bottom
       // VIEWLOCK-OFF: case 4: return 0.0;   // view lock off by default
       // TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF.
       case 5: if(row==0) return (FactoryDefault(FF_ENABLE_TH3)>0.5)?1.0:0.0;
               if(row==1) return (int)FactoryDefault(FF_TH3_DRAW_MODE);
               if(row==2) return FactoryDefault(FF_TH3_BASE_STEP);
               if(row==3) return FactoryDefault(FF_TH3_WIDTH);
               if(row==4) return (int)FactoryDefault(FF_TH3_STYLE);
               if(row==7) return (FactoryDefault(FF_TH3_SHOW_LABELS)>0.5)?1.0:0.0;
               if(row==8) return (FactoryDefault(FF_TH3_BASE_LABEL)>0.5)?1.0:0.0;
               if(row==9) return FactoryDefault(FF_TH3_PIVOT_BASE);   // P-TH3-PB-MAN (0 = OFF, the pattern TF's own ATR)
               if(row==10) return FactoryDefault(FF_ENABLE_MAGNET);    // P-TH3-BAND-09 (the B box's OHLC magnet, OFF by default 2026-12-13 — one magnet, one switch)
               return 3;
       case 6: if(row==0) return 0.0;                   // HTF off by default
              if(row==1)
              {
                 // P-UI-92: factory default = the Structure rung, or the
                 // fixed ladder entry InpHTFTimeframe names (option 2+).
                 if(InpHTFAutoMode==HTF_AUTO_FRACTAL) return 0.0;
                 int vals[7]={240,60,30,15,1440,10080,43200};
                 for(int i=0;i<7;i++) if(vals[i]==(int)InpHTFTimeframe) return i+2;
                 return 0.0;
              }
               if(row==2) return 100-ClampInt(InpHTFOpacity,MIN_OPACITY_PCT,MAX_OPACITY_PCT);
              if(row==3) return 3; // BULL COLOR
              if(row==4) return 3; // BEAR COLOR
              if(row==5) return 3; // WICK COLOR
              if(row==6) return 3; // BORDER COLOR
              if(row==7) return ClampInt(InpHTFWickWidth,MIN_WIDTH,MAX_WIDTH);
              if(row==8) return ClampInt(InpHTFBorderWidth,MIN_WIDTH,MAX_WIDTH);
              if(row==9) return InpHTFShowWicks?1.0:0.0;
              if(row==10) return (int)InpHTFBoxMode;
              if(row==11) return ClampInt(InpHTFShadowPct,HTF_SHADOW_PCT_MIN,HTF_SHADOW_PCT_MAX);
              return ClampInt(InpHTFGapPct,HTF_GAP_PCT_MIN,HTF_GAP_PCT_MAX);
      case 7: if(row==0) return 0.0;                       // BACK nav row
              if(row==1) return (FactoryDefault(FF_SHOW_LINES)>0.5)?1.0:0.0;
              if(row==2) return FactoryDefault(FF_LINE_WIDTH);
              if(row==3) return (int)FactoryDefault(FF_LINE_STYLE);
              if(row==4) return FactoryDefault(FF_LINE_TRANSPARENCY);
              return 3;   // row 5 = COLOR row → palette sentinel
      case 8: if(row==0) return FactoryDefault(FF_CUSTOM_WIDTH);
               // P-UI-101: row 2 is the LOCK now (the magnet's retired row). Its
               // factory default is "unlocked" — a fresh placement is free.
               if(row==2) return 0.0;
               if(row==3) return FactoryDefault(FF_MAGNET_SENS);
               if(row==4) return (int)inpTHStartPointType;   // P-UI-154: factory = the dialog seed
               return 3;   // COLOR row → palette sentinel
      case 9: if(row==0) return (int)FactoryDefault(FF_STEP_CALC_MODE);
              if(row==PnlStepMaxLevelsRow()) return FactoryDefault(FF_MAX_LEVELS);
              return PnlStepSectionDefVal(row-1);
      case 11: if(row==0) return 0.0;                   // BACK nav row
              if(row==1) return (FactoryDefault(FF_SHOW_STRUCTURE)>0.5)?1.0:0.0;
              if(row==2) return (FactoryDefault(FF_SHOW_STRUCTURE_L1)>0.5)?1.0:0.0;
              if(row==3) return (FactoryDefault(FF_SHOW_STRUCTURE_L2)>0.5)?1.0:0.0;
              if(row==4) return (FactoryDefault(FF_SHOW_STRUCTURE_L3)>0.5)?1.0:0.0;
              if(row==5) return (FactoryDefault(FF_SHOW_STRUCTURE_L4)>0.5)?1.0:0.0;
              return (FactoryDefault(FF_SHOW_STRUCTURE_L5)>0.5)?1.0:0.0;
      case 10: if(row==0) return (int)FactoryDefault(FF_FACTOR_MODE);
               if(row==1) return (int)FactoryDefault(FF_FACTOR_DISPLAY);
               if(row==2) return (int)FactoryDefault(FF_FACTOR_BASIS);
               if(row==3) return FactoryDefault(FF_FACTOR_VALUE);
               if(row==4) return FactoryDefault(FF_FACTOR_WIDTH);
               if(row==5) return (int)FactoryDefault(FF_FACTOR_STYLE);
               return 3;
      case 12: if(row==0) return g_BkTab;   // TAB segments
               return BkSecDefVal(row-1);
      case 13: if(row==0) return 3;   // Mini BORDER COLOR → palette sentinel
               if(row==1) return FactoryDefault(FF_BK_TARGET_R);
               if(row==2) return FactoryDefault(FF_BK_SHOW_INFO);
               if(row==3) return 0;   // Mini PRESET (Navy shipped — P-BK-69)
               if(row==4) return 0;   // Mini LOCK off
               return 0;                        // action/nav rows
      // P-UI-131: a moved row reads the address it moved FROM (one default owner),
      // the grid's own rows are the new FF_ keys.
      case 14: if(row==0)  return PnlDefValSet(9, PnlStepMaxLevelsRow());
               if(row==1)  return FactoryDefault(FF_LABEL_SIZE);
               if(row==2)  return FactoryDefault(FF_LABEL_ROW_GAP);
               if(row==3)  { double df=FactoryDefault(FF_LABEL_FONT); return (df < 0 ? 0 : df); }
               if(row==4)  return FactoryDefault(FF_MARGIN_TOP);
               if(row==5)  return FactoryDefault(FF_MARGIN_LEFT);
               if(row==6)  return FactoryDefault(FF_COLUMN_GAP);
               if(row==7)  return FactoryDefault(FF_SECTION_GAP);
               if(row==8)  return FactoryDefault(FF_MAX_LABEL_W);
               if(row==9)  return PnlDefValSet(2, 13);   // CARD MARGIN
               if(row==10) return PnlDefValSet(3, 4);    // TH MARGIN
               if(row==11) return PnlDefValSet(2, 10);   // TRADE ROW GAP
                if(row==12) return PnlDefValSet(2, 11);   // TRADE SIZE
                if(row==13) return PnlDefValSet(2, 12);   // STAMP GAP
                return 0;                        // row 14 = NAV (a door resets nothing)
      // P-SESS: the overview's factory look and the editor's per-slot factory
      // preset. No FF_ addresses: these globals seed in Runtime_A, so the reset
      // returns the same numbers those seeds carry (one owner each — literal
      // here, and the literal is asserted against the seed by the P-SESS gate).
      case 15: if(row==0) return 0.0;                 // master OFF, as shipped
               if(row==1) return 5;                   // g_sessHistDays seed
               if(row==2) return 1;                   // g_sessFutDays seed
               if(row==3) return 1.0;                 // H/L LINES on
               if(row==4) return 1.0;                 // LINE LABELS on
               if(row==5) return 1.0;                 // RANGE TEXT on
               if(row==6) return 0.0;                 // PRIOR DAY off
               if(row==7) return 1.0;                 // OVERLAP on
               if(row==8) return 1.0;                 // COUNTDOWN on
               if(row==9) return 0.0;                 // ALERTS off
               if(row==10) return 62;                 // TRANSPARENCY: 62 % of the ink given up is the shipped 14 % visible (P-SESS-28: the paint fades 38^2/100)
               if(row==11) return 0.0;                // ZONE LAW: the standard table (P-SESS-15)
               if(row==16) return 1.0;                // STYLE: EMPTY ships — no fill over the candles (P-SESS-29)
               if(row==13) return 0;                  // TV LEVELS: OFF — TradingView's own default (Range only)
               if(row==14) return 1.0;                // STRIP: on (P-SESS-19)
              if(row==15) return -13;                // BROKER UTC: AUTO (P-SESS-23 - learn it)
               return 0;                              // row 12 = NAV
      case 16: {                                      // the selected slot's factory preset
               SessSlot fdef; SessSlotFactory(g_sessSlotsEdit, fdef);
               if(row==0) return (double)g_sessSlotsEdit;      // the pick itself
               if(row==1) return (double)g_sessSlotsEdit;      // preset name mirrors it
               if(row==2) return (double)fdef.zone;
               if(row==3) return (double)(fdef.customMin / 60);
               if(row==4) return (double)(fdef.startMin / 60);
               if(row==5) return (double)(fdef.startMin % 60);
               if(row==6) return (double)(fdef.endMin / 60);
               if(row==7) return (double)(fdef.endMin % 60);
               if(row==8) return (double)fdef.days;
               if(row==9) return (double)fdef.col;
               if(row==10) return (double)fdef.style;
               if(row==11) return fdef.enabled ? 1.0 : 0.0;
               return 0; }                            // row 12 = NAV
   }
   return 0;
}

//+------------------------------------------------------------------+
//| P-UI-93 — WHICH ROWS DISPLAY THE F MUTE.                          |
//|                                                                   |
//| Reported: «این روشن و خاموش کردن سطوح روی بقیه لیبلها چرا تاثیر    |
//| میزاره ... این دکمه های با پنل هماهنگ نیستش همه رو هماهنگ کن».     |
//|                                                                   |
//| The mute is ONE master and the ENGINE already shares it: every     |
//| family writer spells `... && !IsIndicatorHidden()` (labels, zones, |
//| the level writer, the countdown). That is the honest answer to the |
//| first half of the report — the F press reaching the labels is by   |
//| design, not a leak.                                                |
//|                                                                   |
//| What was NOT harmonised is the PANEL: these rows answered the      |
//| STORED switch alone, so after an F press every row still claimed   |
//| its family was painted while the chart was blank.                  |
//|                                                                   |
//| ONE OWNER for the list. Two spellings of the same set (one in the  |
//| display layer, one in the apply layer) drift the day a family is   |
//| added — the class of bug P-PERF-41 fixed for the zone walk.        |
//|                                                                   |
//| The RULE, applied mechanically, is one line: a row is gated iff the  |
//| writer its switch feeds already spells `!IsIndicatorHidden()` AND    |
//| the switch is the TOP of its own visibility family. The second half  |
//| is what keeps the sub-rows out — a piece of another row's family     |
//| (ATR TARGETS / TRADE SL / TRADE TP, TH FRACTAL / STANDARD / TARGETS) |
//| does not gate anything by itself, so a mute term on it would claim a |
//| control the F walk never reads.                                      |
//|                                                                     |
//| Verified writers, one per entry:                                     |
//|   trigger overlay  → LevelPipeline's zone mask                      |
//|   MID ZONES        → VisibilityZoneMask / GetZoneColorForLevel       |
//|   SHOW LINES       → LevelPipeline:803,1069 (the L switch)           |
//|   COUNTDOWN        → LiveCountdownEnabled()                          |
//|   ATR LABELS       → SetATRLabelsVisibility (`shouldShow`)           |
//|   TRADE LABELS     → SetATRLabelsVisibility (`cardOn`, P-UI-84)      |
//|   H/L PIP LABELS   → retired (P-LBL-12): the address keeps its read  |
//|                      branch and its mute term for shape stability,    |
//|                      but no display row reaches it                    |
//|   TH LABELS        → SetTHLabelsVisibility (`shouldShow`)            |
//|   STRUCTURE L1-L5  → LevelPipeline:802 (`visible && !hidden`)        |
//+------------------------------------------------------------------+
bool PnlSettingIsMuteGated(const int item,const int row)
{
   if(item==0)  return (row==3);              // trigger overlay
   if(item==1)  return (row==0 || row==1);    // MID ZONES · SHOW LINES
   if(item==2)  return (row==0 || row==4 || row==6 || row==9);
                                              // COUNTDOWN · ATR LABELS ·
                                              // TRADE LABELS · H/L PIP LABELS
   if(item==3)  return (row==0);              // TH LABELS (the family's master)
   // P-UI-194g (2026-10-31) — THE ONE FAMILY THE MUTE GATE DID NOT KNOW.
   // HTF CANDLES is a visibility family like every other: its mask composer
   // (`HTFBoxMask`) spells `!g_UI.showHTF || IsIndicatorHidden()`, so the F mute
   // hides the overlay exactly the way it hides the zones and the ATR labels. But
   // this list stopped at the five families the ring cycles and never named it, so
   // on a muted chart the card's master row answered the RAW flag: it drew ON while
   // the candles were gone, and the press computed `v = !displayed = 0` — one press
   // on an ON-looking switch turned the overlay OFF with nothing on screen changing.
   // Unhide, and the candles were gone for a reason the user never gave. The row is
   // gated now, so it reads OFF while muted and the press releases the mute first,
   // which is what P-UI-93 built this function for.
   if(item==6)  return (row==0);              // HTF CANDLES (the family's master)
   if(item==7)  return (row==1);              // SHOW LINES (same switch, other card)
   if(item==11) return (row>=1 && row<=6);    // SHOW STRUCTURE + L1..L5
   // P-SESS: the Sessions master is its family's top and its painter spells
   // `g_sessMaster && !IsIndicatorHidden()` (SessionsTick) — the switch gates,
   // every family row below it (lines/labels/range/prior/overlap/countdown) is
   // a PIECE of that one picture and stays ungated.
   if(item==15) return (row==0);
   return false;
}

// The displayed value of a mute-gated row: the family's own switch AND the
// master mute. `storedOn` is passed in, never re-read, so this stays a pure
// fold of the two terms and cannot become a third owner of either.
double PnlMuteGatedValue(const bool storedOn)
{
   if(!storedOn) return 0.0;
   return IsIndicatorHidden() ? 0.0 : 1.0;
}

//+------------------------------------------------------------------+
//| Current displayed value of a row                                  |
//+------------------------------------------------------------------+
double PnlCurrentSet(const int item,const int row)
{
   switch(item)
   {
      case 0: if(row==0) return g_triggerTransparency;
              if(row==1 || row==2) return 0;   // COLOR rows (palette only)
              if(row==4) return g_triggerLabelTransparency;   // P-UI-131j
              // P-UI-93: row 3 is this card's TOP address, so the muted form rides
              // the trailing statement — the wiring audit reads the trailing
              // statement as answering exactly `top`, and rows 0..2 above are
              // already explicit, so no address moves and no branch is added.
              return PnlMuteGatedValue(g_triggerLevelsEnabled);   // row 3 — SHOW
      case 1: if(row==0) return PnlMuteGatedValue(g_showMidZones);   // P-UI-93
              if(row==1) return PnlMuteGatedValue(g_showLines);      // P-UI-93
              if(row==2) return (int)g_midZoneStyle;
              if(row==3) return g_midZoneTransparency;
              if(row==4) return g_midZoneHeightPercent;
              if(row==5) return (int)g_midZoneBorderStyle;
              if(row==6) return g_midZoneBorderWidth;
              if(row==7) return g_midZoneBorderTransparency;   // P-UI-63
              if(row==8) return g_lsFirst?1.0:0.0;
              if(row==9) return g_showMidpointLine?1.0:0.0;
              if(row==14 || row==15) return 0;                 // P-UI-131h: colour rows
              if(row==16) return g_zoneEdgeTopTransparency;
              if(row==17) return g_zoneEdgeBottomTransparency;
              if(row==20) return g_zoneBandLink?1.0:0.0;   // P-ZB-13
              return 0;                        // rows 10-13, 18 and the retired 19 = NAV / gone
      case 2: if(row==0) return PnlMuteGatedValue(g_showLiveCountdown);   // countdown's own layer · P-UI-93
              if(row==1) return 0;   // COUNT COLOR (palette only)
              if(row==2) return g_countdownFontSize;
              if(row==3) return g_countdownGapPx;
              // P-UI-93: the ATR block and the TRADE CARD are each their own
              // family top (the trade card owns its master switch alone, P-UI-84),
              // so those two rows answer the mute. Rows 5 / 7 / 8 are PIECES of
              // one of those families - a mute term on them would claim a control
              // the F walk never reads (see PnlSettingIsMuteGated).
              if(row==4) return PnlMuteGatedValue(g_showATRLabels);
              if(row==5) return g_showATRTargets?1.0:0.0;
              if(row==21) return g_showATRSteps?1.0:0.0;   // P-LBL-16 (a PIECE of the ATR block: no mute term, same as row 5)
              // P-LBL-19: the block's EDGE is not a visibility piece, so it answers no
              // mute term either.
              if(row==22) return g_atrLabelSide;   // P-LBL-19
              if(row==6) return PnlMuteGatedValue(g_showATRTradeLabels);
              if(row==7) return g_showATRTradeSLLabels?1.0:0.0;
              if(row==8) return g_showATRTradeTPLabels?1.0:0.0;
              // H/L pip labels are retired (P-LBL-12, 2026-10-17) and their
              // display row is off the card; this read branch stays as the
              // address stub, reading the persisted-and-inert setting.
              if(row==9) return PnlMuteGatedValue(g_showPipDistanceLabels);
              if(row==10) return g_atrLabelRowGap;
              if(row==11) return g_atrTradeFontSize;
              if(row==12) return g_trexStampGapRows;
              if(row==13) return g_tradeMarginBottom;
              if(row>=14 && row<=18) return 0;   // palette-only (P-UI-70d)
              if(row==19) return g_useLegATR?1.0:0.0;   // P-LEGATR (not a visibility family: no mute term)
              // P-ANCHOR-LAST-MOVE (2026-10-22): row 20 is OFF THE CARD, so this is
              // an address stub (MIDPOINT precedent, P-UI-47) — no descriptor and no
              // spec row asks it any more, and the switch now belongs to the two
              // tools that own the anchor. Kept so a stale reader cannot fall into
              // the trailing branch and answer PRE-CP ATR's value instead.
              if(row==20) return g_calcAnchorOn?1.0:0.0;   // P-ANCHOR-LAST
              return g_useLegATR?1.0:0.0;   // trailing answers the TOP address (row 19)
      case 3: // P-UI-93: SetTHLabelsVisibility spells its mask
              // `(mode != 0) && !IsIndicatorHidden()`, so the TH family's master
              // row answers the mute. Rows 1/2/3 are the mode's SOURCES and the
              // targets piece inside that one family, so they stay as they were.
              if(row==0) return PnlMuteGatedValue(g_showTHLabels);
              if(row==1) return g_showFractalTHs?1.0:0.0;
              if(row==2) return g_showStandardTHs?1.0:0.0;
              if(row==3) return g_showTHTargets?1.0:0.0;
              if(row==7) return g_showTHSteps?1.0:0.0;   // P-LBL-16 (a PIECE of the TH family: no mute term, same as row 3)
              if(row==8) return g_thLabelSide;   // P-LBL-20: derived — the pair's opposite edge
              // Row 4 is spelled out rather than left to the trailing
              // `return` below, because the wiring audit reads the trailing
              // statement as answering only the card's TOP address.
              if(row==4) return g_thLabelsMarginBottom;
              if(row==6) return g_thVolNorm?1.0:0.0;   // P-TH-VOLNORM (address 5 retired with the knob)
              return g_thLabelsMarginBottom;
       case 4: if(row==0) return g_UI.tipPin?1.0:0.0;   // P-UI-126: ALWAYS SHOWN
               return 0.0;
       // TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF.
       case 5: if(row==0) return g_enableTH3Tool?1.0:0.0;
               if(row==1) return (int)g_th3DrawingMode;
               if(row==2) return g_th3BaseStepPercent;
               if(row==3) return g_th3Width;
               if(row==4) return (int)g_th3Style;
               if(row==7) return g_showTH3Labels?1.0:0.0;
               if(row==8) return g_showTH3BaseLabel?1.0:0.0;
               if(row==9) return g_th3BaseRangePips;   // P-TH3-PB-MAN (0 = OFF, the pattern TF's own ATR)
               if(row==10) return g_enableMagnet?1.0:0.0;  // P-TH3-BAND-09 (the B box's OHLC magnet)
               return 0;
       case 6: if(row==0) return PnlMuteGatedValue(g_UI.showHTF);   // P-UI-194g: the F mute hides the overlay, so this row answers it too
               if(row==1) return HTFOptionFromPeriod(g_HTFPeriod);
               if(row==2) return 100-g_HTFOpacity;   // stored as opacity, shown as transparency
              if(row==7) return g_HTFWickWidth;
              if(row==8) return g_HTFBorderWidth;
              if(row==9) return g_HTFShowWicks?1.0:0.0;
              if(row==10) return g_HTFBoxMode;
              if(row==11) return g_HTFShadowPct;
              return g_HTFGapPct;
      case 7: if(row==0) return 0;            // BACK nav row
              if(row==1) return PnlMuteGatedValue(g_showLines);   // P-UI-93 (same switch as card 1 row 1)
              if(row==2) return g_lineWidth;
              if(row==3) return (int)g_lineStyle;
              if(row==4) return g_lineTransparency;
              return 0;   // row 5 = COLOR row (palette only)
      case 8: if(row==0) return g_customPriceLevelWidth;
               if(row==2) return g_customPriceLocked ? 1.0 : 0.0;   // P-UI-101
               if(row==4) return (int)g_thStartPointType;   // P-UI-154: live type (override/placement/dialog)
               return g_magnetSensitivityPips;
      case 9: if(row==0) return (int)g_stepCalculationMode;
              if(row==PnlStepMaxLevelsRow()) return g_maxLevels;
              return PnlStepSectionCurrent(row-1);
      case 11: if(row==0) return 0;            // BACK nav row
              // P-UI-93: the structure zones and their five rungs are all zone
              // objects, and LevelPipeline writes their mask as
              // `visible && !IsIndicatorHidden()` (line 802) — so the mute is one
              // of their two terms and every row here answers both.
              if(row==1) return PnlMuteGatedValue(g_showStructure);
              if(row==2) return PnlMuteGatedValue(g_showStructureL1);
              if(row==3) return PnlMuteGatedValue(g_showStructureL2);
              if(row==4) return PnlMuteGatedValue(g_showStructureL3);
              if(row==5) return PnlMuteGatedValue(g_showStructureL4);
              return PnlMuteGatedValue(g_showStructureL5);
      case 10: if(row==0) return (int)g_factorMode;
               if(row==1) return (int)g_factorDisplayMode;
               if(row==2) return (int)g_factorAutoBasis;
               if(row==3) return g_factorValue;
               if(row==4) return g_factorLevelWidth;
               if(row==5) return (int)g_factorLevelStyle;
               return 0;
      case 12: if(row==0) return g_BkTab;   // TAB segments
               return BkSecCurrent(row-1);
      case 13: if(row==0) return 0;   // Mini BORDER COLOR (palette only)
               if(row==1) return g_bkTargetR;
               if(row==2) return g_bkShowInfo;
               if(row==3) return BkPresetMatch();
               if(row==4) return (BaseKnotLocked(g_BkMiniBox) ? 1 : 0);
               return 0;                        // action/nav rows
      case 14: if(row==0)  return PnlCurrentSet(9, PnlStepMaxLevelsRow());
               if(row==1)  return g_labelFontSize;
               if(row==2)  return g_labelRowGap;
               if(row==3)  return (g_labelFontIdx < 0 ? 0 : g_labelFontIdx);
               if(row==4)  return g_labelsMarginTop;
               if(row==5)  return g_labelsMarginLeft;
               if(row==6)  return g_labelColumnGap;
               if(row==7)  return g_sectionGap;
               if(row==8)  return g_maxLabelWidth;
               if(row==9)  return PnlCurrentSet(2, 13);   // CARD MARGIN
               if(row==10) return PnlCurrentSet(3, 4);    // TH MARGIN
               if(row==11) return PnlCurrentSet(2, 10);   // TRADE ROW GAP
                if(row==12) return PnlCurrentSet(2, 11);   // TRADE SIZE
                if(row==13) return PnlCurrentSet(2, 12);   // STAMP GAP
                return 0;                        // row 14 = NAV
       // P-SESS: the overview reads the g_sess* mirrors the renderer itself
       // reads (one owner — the switch and the picture cannot disagree), and
       // the editor reads the SELECTED slot's decode. The slot pick is view
       // state (g_sessSlotsEdit), never persisted.
       case 15: if(row==0) return PnlMuteGatedValue(g_sessMaster);
                if(row==1) return g_sessHistDays;
                if(row==2) return g_sessFutDays;
                if(row==3) return g_sessHlLines ? 1.0 : 0.0;
                if(row==4) return g_sessHlLabels ? 1.0 : 0.0;
                if(row==5) return g_sessRangeText ? 1.0 : 0.0;
                if(row==6) return g_sessPrior ? 1.0 : 0.0;
                if(row==7) return g_sessOverlap ? 1.0 : 0.0;
                if(row==8) return g_sessCountdown ? 1.0 : 0.0;
                if(row==9) return g_sessAlerts ? 1.0 : 0.0;
                if(row==10) return 100 - g_sessFill;       // P-SESS-25: TRANSPARENCY (the face of the stored ink)
                if(row==11) return g_sessDst ? 1.0 : 0.0;  // P-SESS-15
                if(row==16) return SessAllStyleIs(SESS_STYLE_OUTLINE) ? 1.0 : 0.0;   // P-SESS-25
                if(row==13) return g_sessTv;               // P-SESS-18 the TV levels
                if(row==14) return g_sessStrip ? 1.0 : 0.0;// P-SESS-19 the bottom strip
                return 0;                        // row 12 = NAV
       case 16: {                                // decode the selected slot once
                SessSlot cs; SessSlotGet(g_sessSlotsEdit, cs);
                if(row==0) return (double)g_sessSlotsEdit;
                if(row==1) return (double)g_sessSlotsEdit;   // preset name mirrors the pick
                if(row==2) return (double)cs.zone;
                if(row==3) return (double)(cs.customMin / 60);
                if(row==4) return (double)(cs.startMin / 60);
                if(row==5) return (double)(cs.startMin % 60);
                if(row==6) return (double)(cs.endMin / 60);
                if(row==7) return (double)(cs.endMin % 60);
                if(row==8) return (double)cs.days;
                if(row==9) return (double)cs.col;
                if(row==10) return (double)cs.style;
                if(row==11) return cs.enabled ? 1.0 : 0.0;
                return 0; }                      // row 12 = NAV
   }
   return 0;
}

// (THModeFromFlags / SyncTHFlagsFromMode live in GlobalVariables.mqh — the
//  TH labels state model is single-sourced on g_thLabelsMode.)

//+------------------------------------------------------------------+
//| Apply a new value for a row → returns REFRESH_* flags             |
//+------------------------------------------------------------------+
int PnlApplySet(const int item,const int row,const double v)
{
   int rk=0; string rl="",ru="",ro=""; int rMin=0,rMax=0; double rst=1;
   PnlSetDef(item,row,rk,rl,rMin,rMax,rst,ru,ro);
   if(rk==4) return REFRESH_NONE;   // COLOR rows change only via the palette popup
   if(rk==5) return REFRESH_NONE;   // NAV rows only open another card (PnlHandleClick)
   // P-UI-93: while the chart is muted every gated row READS OFF (PnlCurrentSet),
   // so the press arrives here as v=1 for a family that is already stored ON and
   // would paint the moment the mute went. Writing the switch alone would change
   // nothing the user can see - the row would snap straight back to OFF and the
   // two controls would still disagree. The press releases the mute instead, and
   // then the switch below is written normally (a family stored OFF comes ON in
   // the same press, which is what the OFF row promised).
   //
   // The `v>0.5` term is what keeps this to the PRESS paths: while muted every
   // gated row displays 0, so any press computes 1. A reset that restores an
   // ON-by-default family passes 1 too - and a reset that leaves the chart blank
   // would be the same lie in the other direction.
   if(v>0.5 && PnlSettingIsMuteGated(item,row) && IsIndicatorHidden())
      ReleaseIndicatorMute();   // P-UI-93: one owner, shared with the ring
   int flags=REFRESH_NONE;
   switch(item)
   {
      case 0:   // TRIGGER ZONES — zone appearance + overlay toggle only.
                // Unified line look lives on the LINES card (7).
         if(row==0)       { g_triggerTransparency=ClampInt((int)MathRound(v),0,100); flags=REFRESH_BUFFERS; }
         // P-UI-131j: the LABEL's own opacity — the LABEL COLOR row's pair. -1 is the
         // AUTO end the slider reaches at its far left, so the clamp floor is -1.
         else if(row==4)  { g_triggerLabelTransparency=ClampInt((int)MathRound(v),-1,100); flags=REFRESH_BUFFERS; }
         else             { // row 3 — SHOW. P-PERF-32b: ONE owner paints it - the
                            // state, the persisted key, the family's own mask walk
                            // and the discrete repaint (the T hotkey and the ring's
                            // TRIGGER light call the same owner). This row used to
                            // return REFRESH_BUFFERS: the pixels were the RENDER's,
                            // so the press waited for a heavy frame. P-PERF-21 still
                            // holds: NO force-clear, the overlay owns one family.
                            SetTriggerLevelsVisible(v>0.5);
                            flags=REFRESH_NONE; }
         break;
      case 1:   // ZONES & LEVELS — main card. Row 0 = MID ZONES (ring master).
         if(row==0)       { g_showMidZones=(v>0.5);
                            // P-PERF-41: the ring's Zones & Levels light is this row
                            // AND row 1, so the ring must be repainted too.
                            RequestUISync();
                            flags=REFRESH_BUFFERS; }
         else if(row==1)  // SHOW LINES — master visibility. P-PERF-29: one owner
                          // writes the state, the mirror, the persisted key AND the
                          // object mask. This row used to skip the mask, and the
                          // P-PERF-25 render skip then trusted that: the switch did
                          // nothing until a timeframe switch rebuilt the chart.
                         { g_showLines=(v>0.5);
                           SetLinesVisible(g_showLines, true);
                           RequestUISync();   // P-PERF-41: the ring light reads this row too
                           flags=REFRESH_BUFFERS; }
         else if(row==2)  // ZONE STYLE — the picture itself (P-UI-62: Filled / Empty /
                          // Outlined, i.e. WHICH halves of the zone are drawn)
                         { ENUM_ZONE_STYLE newPicture=(ENUM_ZONE_STYLE)(int)MathRound(v);
                           // P-UI-64: A PICTURE THAT DRAWS AN EDGE BRINGS A VISIBLE WIDTH.
                           // The edge is created UNDER the band and painted OVER it (they
                           // share Z_CHART_ZONE), so at the older default of 1px half the
                           // line is covered by the band and the combined picture reads as
                           // the filled one - exactly «در حالت ترکیب خطوط سایز 5 باشن پیش
                           // فرض که دیده بشه». It fires ONLY while the width is still that
                           // older default, so a width the user chose is never overwritten,
                           // and the BORDER WIDTH row shows the value it lands on.
                           if(newPicture != ZONE_STYLE_BOX_FILLED && g_midZoneBorderWidth <= 1)
                              g_midZoneBorderWidth = MIDZONE_EDGE_VISIBLE_WIDTH;
                           g_midZoneStyle=newPicture; flags=REFRESH_BUFFERS; }
         else if(row==3)  { g_midZoneTransparency=ClampInt((int)MathRound(v),0,100); flags=REFRESH_BUFFERS; }
         else if(row==4)  { g_midZoneHeightPercent=ClampInt((int)MathRound(v),1,100);
                            // P-ZB-07: THE HEIGHT ROW IS THE PANEL'S SHAPE, so writing it
                            // takes the bands back. After a hand drag BOTH edges are price
                            // offsets (the gesture pins the side it did not take), so this
                            // row could move no pixel - a dead control. Releasing the hand
                            // shape here is what keeps the row alive, and it is the same
                            // owner the RESET ALL path spends (`ZoneBandShapeReset`).
                            ZoneBandShapeReset();
                            flags=REFRESH_BUFFERS; }
         else if(row==5)  { g_midZoneBorderStyle=NativeStyleFromIdx((int)MathRound(v)); flags=REFRESH_BUFFERS; }
         else if(row==6)  { g_midZoneBorderWidth=ClampInt((int)MathRound(v),1,5); flags=REFRESH_BUFFERS; }
         // P-UI-63: the EDGE's transparency - the same shape as the band's row above,
         // one owner per value (the band row writes g_midZoneTransparency, this one
         // writes the edge's). P-UI-64 rides along in the ZONE STYLE row below.
         else if(row==7)  { g_midZoneBorderTransparency=ClampInt((int)MathRound(v),0,100); flags=REFRESH_BUFFERS; }
         // P-UI-131h: the two halves' opacity. -1 is kept as the AUTO state, so the
         // clamp is its own (-1..100) and never the slider's left end.
         else if(row==16) { g_zoneEdgeTopTransparency=ClampInt((int)MathRound(v),-1,100); flags=REFRESH_BUFFERS; }
         else if(row==17) { g_zoneEdgeBottomTransparency=ClampInt((int)MathRound(v),-1,100); flags=REFRESH_BUFFERS; }
         // P-ZB-07 (2026-11-16): row 19 (`DRAG STEP`) is RETIRED with the mode it
         // owned. Its destination was the STEP, and the step is symmetric, so a drag
         // on one edge moved the opposite edge of every band - «الان لبه زون پایین رو
         // فقط من کشیدم پس چرا بالای تغییر کرد». The address is gone from the spec
         // (`BiotakPanels_PalSpec.mqh`), from the caption map (`…_PalB`) and from
         // `PnlCurrentSet`; the persisted `ZBM` key is deleted by the loader's own
         // sweep (`Runtime_A.mqh`), so no terminal keeps an orphan.
         else if(row==8)  {
                            // P-UI-67: ONE ANSWER PER QUESTION. This flag has TWO
                            // owners that both answer "which of SS/LS comes first":
                            // the chart prompt's per-chart OVERRIDE and this switch.
                            // The override WINS, so pressing the switch while a stale
                            // override existed wrote `g_lsFirst` and changed NOTHING on
                            // the chart — a dead-looking row. A press here is the
                            // user's latest explicit answer FOR THIS CHART, so it
                            // takes the question over and the override dies with it;
                            // the prompt owns the opposite direction.
                            SSLSOrderOverrideClear();
                            g_lsFirst=(v>0.5);
                            g_forceClearOnNextDraw=true; g_redrawTHLevelsNeeded=true;
                            flags=REFRESH_RECALC; }
         else if(row==9) { g_showMidpointLine=(v>0.5); flags=REFRESH_BUFFERS; }
         else if(row==20) {
                           // P-ZB-13: LINK STEP. The toggle SEEDS the other model
                           // from the painted edge so the picture never jumps
                           // (`ZoneBandLinkSet`), then the factor change misses the
                           // geometry key and the ladder rebuilds with the linked
                           // halves. RECALC, not a force-clear: the switch is a
                           // handoff, not a wipe (P-VIEW-06).
                           ZoneBandLinkSet(v>0.5);
                           g_redrawTHLevelsNeeded=true;
                           flags=REFRESH_RECALC; }
         break;
      case 2:   // ATR LABELS — rows 0-3 are the countdown tag's OWN layer (own
                // switch/color/size/gap, independent of the ATR block); rows
                // 4-10 are the ATR block itself (g_atrLabelsVisible, hotkey A).
         if(row==0)       { g_showLiveCountdown=(v>0.5);
                            RuntimeSettingsSaveOverridesThrottled();   // OV_CD
                            RefreshLiveCountdown();
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==1)  { /* COUNT COLOR — the palette owns this row */ }
         else if(row==2)  { g_countdownFontSize=ClampInt((int)MathRound(v),0,24);
                            RuntimeSettingsSaveOverridesThrottled();   // OV_CDS
                            RefreshLiveCountdown();
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==3)  { g_countdownGapPx=ClampInt((int)MathRound(v),0,40);
                            RuntimeSettingsSaveOverridesThrottled();   // OV_CDG
                            RefreshLiveCountdown();
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==4)  { g_showATRLabels=(v>0.5);
                            g_atrLabelsVisible=g_showATRLabels;
                            GlobalVariableSet("Biotak_ATRLabels_"+GetCachedChartIdStr(),
                                              g_atrLabelsVisible?1.0:0.0);
                            string opA=GetLevelObjectPrefix();
                            SetATRLabelsVisibility(opA,g_atrLabelsVisible);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==5)  { g_showATRTargets=(v>0.5);
                            string opB=GetLevelObjectPrefix();
                            SetATRLabelsVisibility(opB,g_atrLabelsVisible);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-LBL-16: the step triplet owns its row; the mask writer places it.
         else if(row==21) { g_showATRSteps=(v>0.5);
                            string opS=GetLevelObjectPrefix();
                            SetATRLabelsVisibility(opS,g_atrLabelsVisible);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-LBL-19: the EDGE. The block that stands on an edge OPENS it, so the
         // relayout is the whole change — no margin is written, and the block that
         // left the other edge leaves no gap behind it.
         else if(row==22) { LabelPairSetSide((v>0.5)?1:0);   // P-LBL-20: the ONE door - TH follows
                            // P-LBL-22: AND IT REACHES THE DISK. This row wrote the
                            // pair and asked for a relayout, but called no saver - so
                            // `OV_ASD` kept its OLD value, and the next attach (a
                            // timeframe switch re-inits the indicator) loaded the old
                            // edge and the block jumped back up: the reported
                            // «چرا تایم جابجا میکنم atr ارتفاعش بالاتر میاد». A switch
                            // is ONE event, never a drag, so it takes the immediate
                            // write every other switch takes (P-SESS-34 rule).
                            RuntimeSettingsSaveOverrides();
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==6)  { g_showATRTradeLabels=(v>0.5);
                            string opC=GetLevelObjectPrefix();
                            SetATRLabelsVisibility(opC,g_atrLabelsVisible);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==7)  { g_showATRTradeSLLabels=(v>0.5);
                            string opD=GetLevelObjectPrefix();
                            SetATRLabelsVisibility(opD,g_atrLabelsVisible);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==8)  { g_showATRTradeTPLabels=(v>0.5);
                            string opE=GetLevelObjectPrefix();
                            SetATRLabelsVisibility(opE,g_atrLabelsVisible);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==9)  { g_showPipDistanceLabels=(v>0.5); g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-UI-70d — the trade card's four knobs. Every write is clamped by the
         // SAME named bound the card's owner applies, so the slider's travel and
         // the engine's clamp cannot disagree (P-LBL-11's rule, on the panel
         // side), and every row asks for a label RELAYOUT: the card's geometry is
         // read by the label pass, so a value with no relayout is a control that
         // moves nothing until an unrelated repaint.
         else if(row==10) { g_atrLabelRowGap=ClampInt((int)MathRound(v),0,TREX_CARD_MAX_ROW_GAP);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==11) { g_atrTradeFontSize=ClampInt((int)MathRound(v),0,24);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==12) { g_trexStampGapRows=ClampInt((int)MathRound(v),0,TREX_CARD_MAX_GAP_ROWS);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==13) { g_tradeMarginBottom=ClampInt((int)MathRound(v),0,TREX_CARD_MAX_MARGIN_BOTTOM);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-LEGATR (trailing answers the TOP address, row 19): the plan's ATR
         // source. ON = pre-CP leg composite, OFF = the live read (shipped
         // numbers). The relayout re-resolves every plan leg at once.
         else if(row==19) { g_useLegATR=(v>0.5);
                            RuntimeSettingsSaveOverridesThrottled();   // OV_ALG
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-ANCHOR-LAST-MOVE (2026-10-22): the switch left this card, so this is
         // the address stub for row 20 (MIDPOINT precedent, P-UI-47) — nothing on
         // the card paints it. The write stays so an older build's saved press
         // cannot fall through to PRE-CP ATR's branch and flip the plan's ATR
         // source instead.
         else             { CalcAnchorSetOn(v>0.5);   // P-ANCHOR-LAST
                            flags=REFRESH_ALL; }
         break;
      case 3:   // TH LABELS — single source of truth is g_thLabelsMode;
                // flags are derived back from it via SyncTHFlagsFromMode()
         if(row==0)
         {
            // P-UI-44 (2026-09-13) — THE MASTER ROW WAS DEAD IN ITS OFF DIRECTION.
            // `g_showTHLabels` is NOT an independent mute: SyncTHFlagsFromMode()
            // re-derives it (and rows 1/2's mirrors) FROM `g_thLabelsMode`, so the only
            // thing this row can actually write is the MODE. Reading the mode back out
            // of the source mirrors while switching OFF is what killed the press: with
            // STANDARD on, THModeFromFlags() returned 2, the mode was re-derived to 2,
            // SyncTHFlagsFromMode() set g_showTHLabels = (mode != 0) = true again and
            // the switch snapped back ON with nothing changed. OFF is now mode 0 — the
            // same value the ring's TH cycle and the S key produce for "off" — and ON
            // restores the remembered selection, defaulting to STANDARD when none is set.
            bool masterOn=(v>0.5);
            int m0 = masterOn ? THModeFromFlags() : 0;
            // P-UI-194h: was a third spelling of "remembered mode, default STANDARD".
            if(masterOn && m0==0) m0 = THRememberedOnMode();
            // P-UI-194h: `g_showTHLabels=masterOn;` stood here and was provably dead —
            // SyncTHFlagsFromMode() below writes exactly that value: masterOn false
            // gives m0=0, and masterOn true gives m0=THModeFromFlags() or a non-zero
            // remembered mode, so m0!=0 either way. Same second-writer P-UI-194d
            // removed from the ring and the hotkey; this was the last door holding it.
            g_thLabelsMode=m0;
            SyncTHFlagsFromMode();
            GlobalVariableSet("Biotak_THLabels_"+GetCachedChartIdStr(),(double)m0);
            // Rows 1/2 DISPLAY the mirrors this press just re-derived, and a press
            // normally repaints only its OWN row (PnlUpdateRow(item,row)) — the same
            // asymmetry P-UI-40 fixed for the hotkeys. The drain repaints the open card
            // and the ring's light in this same event, so the card cannot be left
            // showing a source that is no longer drawn.
            RequestUISync();
            string opT=GetLevelObjectPrefix();
            SetTHLabelsVisibility(opT,m0);
            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL;
         }
         else if(row==1 || row==2)
         {
            // P-UI-46 (2026-09-13) — rows 1/2 were the SAME one-way control row 0
            // was (P-UI-44), one line down. `if(g_showTHLabels && m1==0) m1=1;`
            // re-derived the mode the press was about to write: switching the LAST
            // lit source off left m1==0, the guard forced it back to 1, and
            // SyncTHFlagsFromMode() re-lit the switch the user had just pressed —
            // so "the last source cannot be switched off" (the residual P-UI-44
            // recorded; the user asked for it here).
            // Mode 0 IS the honest state for "no source": the ring's TH cycle, the
            // S key and the master row already write exactly that, and
            // SyncTHFlagsFromMode() then reports the master row OFF too, so the card
            // can no longer show a source that is not drawn. Switching a source ON
            // from the both-off state re-lights the master the same way.
            // Exclusive radio: one source ON turns the other OFF, never both.
            if(row==1) { bool on1=(v>0.5); g_showFractalTHs=on1; if(on1) g_showStandardTHs=false; }
            else       { bool on2=(v>0.5); g_showStandardTHs=on2; if(on2) g_showFractalTHs=false; }
            int m1=THModeFromFlags();
            g_thLabelsMode=m1;
            SyncTHFlagsFromMode();
            GlobalVariableSet("Biotak_THLabels_"+GetCachedChartIdStr(),(double)m1);
            // Row 0 (and the ring's light) display the master this press just
            // re-derived; a press repaints only its OWN row, so the other surface
            // must be asked explicitly (same asymmetry P-UI-40/44 fixed).
            RequestUISync();
            string opT2=GetLevelObjectPrefix();
            SetTHLabelsVisibility(opT2,m1);
            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL;
         }
         else if(row==3)  { g_showTHTargets=(v>0.5);
                            string opT3=GetLevelObjectPrefix();
                            SetTHLabelsVisibility(opT3,g_thLabelsMode);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-LBL-16: the step triplet's own switch. The mask writer owns the row,
         // so the press only moves the flag and asks for the relayout — the
         // column's height is re-derived from the same flag.
         else if(row==7)  { g_showTHSteps=(v>0.5);
                            string opTS=GetLevelObjectPrefix();
                            SetTHLabelsVisibility(opTS,g_thLabelsMode);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-LBL-19: the TH block's EDGE, same rule as the ATR one above — the block
         // that stands on an edge opens it, so the relayout is the whole change.
         else if(row==8)  { LabelPairSetSide((v>0.5)?0:1);   // P-LBL-20: the retired row still answers, mirrored
                            RuntimeSettingsSaveOverrides();   // P-LBL-22: same disk write as the pair row
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-TH-01: row 4 (MARGIN BOTTOM) is spelled out rather than left to the
         // trailing `else` below, because the wiring audit reads the trailing
         // statement as answering only the card's TOP address (setting 5).
         else if(row==4)  { g_thLabelsMarginBottom=ClampInt((int)MathRound(v),10,200); g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         // P-TH-VOLNORM: the price-only scale switch. Writes ONE flag; the
         // label pass re-resolves V through THVolNormLabelV, so OFF restores
         // the classic numbers with no other state to unwind. Guarded by
         // `!=`: a no-op press costs nothing.
         else if(row==6)
         {
            bool nvOn = (v>0.5);
            if(nvOn != g_thVolNorm)
            {
               g_thVolNorm = nvOn;
               if(nvOn) g_fractalShift = 0;   // the jump stands down: rung back to base (OFF resumes via updates)
               else UpdateATRScalingFactor(g_dailyClosePriceForTH, GetCachedDigits(), true);   // forced: snap the jump back in THIS press, not at the background gate
               // Toggle witness (ungated: a press is rare): what the hand asked,
               // and what the jump stood at after it.
               Print("[P-LBL] TH volnorm toggle ", (nvOn ? "ON" : "OFF"),
                     " shift=", g_fractalShift);
               InvalidateTimeframeDependentCaches();   // the rung resolution moved under the pct cache
               RuntimeSettingsSaveOverridesThrottled();   // OV_TVN
               g_labelsRelayoutNeeded=true; flags=REFRESH_ALL;
            }
         }
         else             { g_thLabelsMarginBottom=ClampInt((int)MathRound(v),10,200); g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         break;
       case 4:   // P-UI-126 — HOVER CHIP: the mode, and nothing else. The chip is a
                 // chart surface, so the switch needs no recalc (REFRESH_NONE);
                 // `CircTipModeChanged` raises or parks the banner itself.
          if(row==0) { g_UI.tipPin=(v>0.5); CircTipModeChanged(); }
          break;
       //   flags=REFRESH_NONE;
       //   break;
       // TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF.
       case 5:   // TH3 TOOL
         if(row==0)       { g_enableTH3Tool=(v>0.5); flags=REFRESH_ALL; }
         else if(row==1)  { g_th3DrawingMode=(ENUM_TH3_DRAWING_MODE)(int)MathRound(v); flags=REFRESH_TH3; }
         else if(row==2)  { g_th3BaseStepPercent=MathMax(0.5,v); flags=REFRESH_TH3; }
         else if(row==3)  { g_th3Width=ClampInt((int)MathRound(v),1,5); flags=REFRESH_TH3; }
         else if(row==4)  { g_th3Style=NativeStyleFromIdx((int)MathRound(v)); flags=REFRESH_TH3; }
         else if(row==7)  { g_showTH3Labels=(v>0.5); flags=REFRESH_TH3; }
         else if(row==8)  { g_showTH3BaseLabel=(v>0.5); flags=REFRESH_TH3; }
         // P-TH3-BASE-01: the hand-typed base range, in pips, used 1:1.
         // 0 = OFF (the pattern TF's own TH rung). A ladder input, so it
         // re-steps every pattern exactly like the rows above (REFRESH_TH3
         // owns the redraw AND the throttled OV_ persist in ApplyRefreshFlags).
         // P-TH3-PB-UI: typing also re-projects the editor band around its
         // own centre (0 deletes it) — the band and the row never disagree.
         else if(row==9)  { g_th3BaseRangePips=MathMax(0.0,v); TH3BaseEditorSync(); flags=REFRESH_TH3; }
         // P-TH3-BAND-09 (2026-11-20): the B box's OHLC magnet. It paints
         // NOTHING, so it owes no frame - a REFRESH_TH3 here would re-step every
         // pattern for a switch that cannot move a pixel. The value persists on
         // its own (the card-8 SENS row's pattern), which is all this row owns.
         else if(row==10) { g_enableMagnet=(v>0.5); RuntimeSettingsSaveOverridesThrottled(); }
         break;
       case 6:   // HTF CANDLES
         // P-HTF-PROBE (2026-09-30, Touch rule 5): "the shadow vanished and the body
         // has no fill" is a LOOK, and a look only moves when one of the three flags
         // below moves. The card is the only writer, so ONE change-gated line names
         // the row and the resolved triple whenever a press really changed
         // something — a press that changed nothing stays silent.
         {
            double htfBefore = PnlCurrent(6, row);
          if(row==0)       { SetHTFVisible(v>0.5); flags=REFRESH_NONE; }   // P-HTF-KEY: owner masked + painted
         else if(row==1)
         {
            // P-UI-92: option 0/1 are the DYNAMIC rungs (they follow the
            // chart TF), 2+ is a fixed period. The mode is the state; the
            // period is mirrored here only so the ring badge has a value
            // before the next resolve (ResolveHTFPeriod() recomputes).
            int opt=(int)MathRound(v);
            if(opt<=0)      { g_HTFTfMode=HTF_TF_STRUCTURE; g_HTFPeriod=ResolveAutoHTFPeriod(); }
            else if(opt==1) { g_HTFTfMode=HTF_TF_PATTERN;   g_HTFPeriod=ResolvePatternHTFPeriod(); }
            else            { g_HTFTfMode=HTF_TF_FIXED;     g_HTFPeriod=HTFPeriodFromOption(opt); }
            flags=REFRESH_HTF;
         }
          else if(row==2)  { g_HTFOpacity=100-(int)MathRound(v); flags=REFRESH_HTF; }
         else if(row==7)  { g_HTFWickWidth=ClampInt((int)MathRound(v),MIN_WIDTH,MAX_WIDTH); flags=REFRESH_HTF; }
         else if(row==8)  { g_HTFBorderWidth=ClampInt((int)MathRound(v),1,5); flags=REFRESH_HTF; }
         else if(row==9)  { g_HTFShowWicks=(v>0.5); flags=REFRESH_HTF; }
         else if(row==10) { g_HTFBoxMode=ClampInt((int)MathRound(v),0,2); flags=REFRESH_HTF; }
         // P-UI-68: the two geometry rows write through the SAME clamp the
         // engine applies on load — a slider is not the only way in (a GV from
         // another build is the other), so the bound lives in one place and
         // both callers use it.
         else if(row==11) { g_HTFShadowPct=ClampInt((int)MathRound(v),HTF_SHADOW_PCT_MIN,HTF_SHADOW_PCT_MAX); flags=REFRESH_HTF; }
         else             { g_HTFGapPct=ClampInt((int)MathRound(v),HTF_GAP_PCT_MIN,HTF_GAP_PCT_MAX); flags=REFRESH_HTF; }
         if(htfBefore != v)
            HTFProbeSettings("apply row=" + IntegerToString(row) + " v=" + DoubleToString(v, 0));
         }
         break;
      case 7:   // LINES — unified [08.4] appearance. Row 1 SHOW mirrors the
                // Zones card row 1 (same g_showLines / g_linesVisible pair).
          if(row==1)       { g_showLines=(v>0.5);
                             SetLinesVisible(g_showLines, true);   // P-PERF-29: mask included
                             flags=REFRESH_BUFFERS; }
         else if(row==2)  { g_lineWidth=ClampInt((int)MathRound(v),1,5); flags=REFRESH_BUFFERS; }
         else if(row==3)  { g_lineStyle=NativeStyleFromIdx((int)MathRound(v)); flags=REFRESH_BUFFERS; }
         else if(row==4)  { g_lineTransparency=ClampInt((int)MathRound(v),0,100); flags=REFRESH_BUFFERS; }
         break;
      case 8:   // CUSTOM PRICE PIN — the pin only
         if(row==0)       { g_customPriceLevelWidth=ClampInt((int)MathRound(v),1,5); flags=REFRESH_BUFFERS; }
          // P-UI-101: row 2 is the LOCK — the one control the hold-on-line gesture
          // exists for. It goes through the ONE owner, which is also where the
          // lock is ENFORCED (a locked line never arms) and persisted.
          else if(row==2)  { CustomPriceLineOwnLock(v > 0.5); flags=REFRESH_BUFFERS; }
          // P-UI-154: START POINT. A bare write would die on the next frame:
          // the per-frame resolver re-derives the type from placement/seed
          // (EventHandlers_Calc.mqh:1205), so the row takes any placement down
          // first (like Q) and records an override the resolver honors. No
          // mirror/FF_/OV_: session-live like its ten sibling writers, and the
          // dialog seed stays the durable value. Custom arms click-to-place
          // (the PIN button's shape); the other four switch the anchor.
          else if(row==4)
          {
             ENUM_TH_START_POINT_TYPE nvSp = (ENUM_TH_START_POINT_TYPE)ClampInt((int)MathRound(v), 0, 4);
             if((int)nvSp != (int)g_thStartPointType || nvSp == TH_START_POINT_CUSTOM_PRICE)
             {
                if(nvSp == TH_START_POINT_CUSTOM_PRICE)
                {
                   g_startPointOverride = -1;
                   g_waitingForCustomPriceClick = true;
                   g_customPriceKeyboardOverride = true;
                   ObjectDelete(0, g_customPriceHorizontalLineName);
                   g_customPriceLineCreated = false;
                }
                else
                {
                   CustomPriceForgetPlacement();
                   g_startPointOverride = (int)nvSp;
                   g_thStartPointType = nvSp;
                }
                RequestUISync();
                g_forceClearOnNextDraw = true; g_redrawTHLevelsNeeded = true;
                g_labelsRelayoutNeeded = true; flags = REFRESH_ALL;
                // P-UI-220: «اثار هستش یا نه» is answered by THIS line, not by a
                // screenshot — the type the per-frame resolver reads back, the
                // override it reads it from, and the rebuild the write asked for.
                DrawStripDiagEmit("[P-UI-220] start point set type=" +
                                  IntegerToString((int)g_thStartPointType) +
                                  " override=" + IntegerToString(g_startPointOverride) +
                                  " rebuild=1");
             }
          }
          else             { g_magnetSensitivityPips=ClampInt((int)MathRound(v),0,100); RuntimeSettingsSaveOverridesThrottled(); }
         break;
      case 9:   // STEP MODE — mode segments + the SELECTED mode's own
                // settings inline below + MAX LEVELS last. Section rows
                // delegate to their home cards so behavior never diverges.
         if(row==0)
         {
            g_stepCalculationMode=(ENUM_STEP_CALCULATION_MODE)(int)MathRound(v);
            // Same confirmation the E key shows: the redraw below only
            // repositions it (RepositionAllOverlayLabels), never deletes it.
            UpdateStepModeLabel();
            g_forceClearOnNextDraw=true; g_redrawTHLevelsNeeded=true;
            flags=REFRESH_ALL;
         }
         else if(row==PnlStepMaxLevelsRow())
         {
            g_maxLevels=ClampInt((int)MathRound(v),1,MAX_SAFE_LEVELS);
            g_redrawTHLevelsNeeded=true; flags=REFRESH_RECALC;
         }
          else
          {
             int sec=row-1, md=(int)g_stepCalculationMode;
             // NOTE: TH mode has no section rows.
             if(md==1) return PnlApplySet(1, 8, v);       // SS/LS ORDER (card 1 setting 8)
            if(md==3) return PnlApplySet(10, sec, v);    // Factor rows 0..6
            // COMBO section — same rails as the Factor rows above
            // (OV_CM/CP/... persist via ApplyRefreshFlags).
            if(sec==0)      { g_comboMode=(ENUM_COMBO_MODE)(int)MathRound(v); }
            else if(sec==1) { g_comboPreset=(ENUM_COMBO_PRESET)(int)MathRound(v); }
            else if(sec==2) { g_comboComp1TF=(ENUM_COMBO_TIMEFRAME_TYPE)(int)MathRound(v); }
            else if(sec==3) { g_comboComp1Step=(ENUM_COMBO_STEP_TYPE)(int)MathRound(v); }
            else if(sec==4) { g_comboOp1=(ENUM_COMBO_OPERATION)(int)MathRound(v); }
            else if(sec==5) { g_comboComp2Enabled=(v>0.5); }
            else if(sec==6) { g_comboComp2TF=(ENUM_COMBO_TIMEFRAME_TYPE)(int)MathRound(v); }
            else            { g_comboComp2Step=(ENUM_COMBO_STEP_TYPE)(int)MathRound(v); }
            g_redrawTHLevelsNeeded=true; flags=REFRESH_RECALC;
         }
         break;
       case 11:  // STRUCTURE sub-card (opened from Zones & Levels)
         // P-PERF-32: recolour-only owner (no recompute, no render — the
         // level SET is switch-invariant). REFRESH_NONE: the owner persists
         // the OV_ key and forces the discrete repaint itself (P-UI-02).
         if(row==1)       { SetStructureVisible(0, (v>0.5)); flags=REFRESH_NONE; }
         else if(row==2)  { SetStructureVisible(1, (v>0.5)); flags=REFRESH_NONE; }
         else if(row==3)  { SetStructureVisible(2, (v>0.5)); flags=REFRESH_NONE; }
         else if(row==4)  { SetStructureVisible(3, (v>0.5)); flags=REFRESH_NONE; }
         else if(row==5)  { SetStructureVisible(4, (v>0.5)); flags=REFRESH_NONE; }
         else if(row==6)  { SetStructureVisible(5, (v>0.5)); flags=REFRESH_NONE; }
         break;
      case 10:  // FACTOR
         if(row==0)       { g_factorMode=(ENUM_FACTOR_MODE)(int)MathRound(v); g_redrawTHLevelsNeeded=true; flags=REFRESH_RECALC; }
         else if(row==1)  { g_factorDisplayMode=(ENUM_FACTOR_DISPLAY_MODE)(int)MathRound(v); g_redrawTHLevelsNeeded=true; flags=REFRESH_RECALC; }
         else if(row==2)  { g_factorAutoBasis=(ENUM_FACTOR_AUTO_BASIS)(int)MathRound(v); g_redrawTHLevelsNeeded=true; flags=REFRESH_RECALC; }
         else if(row==3)  { g_factorValue=MathMax(1.0,(double)MathRound(v)); g_redrawTHLevelsNeeded=true; flags=REFRESH_RECALC; }
         else if(row==4)  { g_factorLevelWidth=ClampInt((int)MathRound(v),1,5); flags=REFRESH_BUFFERS; }
         else             { g_factorLevelStyle=NativeStyleFromIdx((int)MathRound(v)); flags=REFRESH_BUFFERS; }
         break;
       case 12:  // BASE BOX — tabbed card (row 0 = TAB). Section rows delegate
                 // to BkSecApply (same mirrors as the strip — never duplicated);
                 // OV_ persist rides on REFRESH_BUFFERS via ApplyRefreshFlags.
          if(row==0)       { g_BkTab=ClampInt((int)MathRound(v),0,2); }
          else             { flags=BkSecApply(row-1,v); }
          break;
       case 13:  // BASE BOX MINI — same mirrors as card 12, never duplicated.
          if(row==1)       { g_bkTargetR=ClampInt((int)MathRound(v),1,BK_TP_PLAN_MAX); BaseKnotRestyleAll(); flags=REFRESH_BUFFERS; }   // P-BK-50: TP COUNT
          else if(row==2)  { g_bkShowInfo=ClampInt((int)MathRound(v),0,2); BaseKnotRestyleAll(); flags=REFRESH_BUFFERS; }   // P-BK-58
          else if(row==3)  { flags=BkApplyPreset((int)MathRound(v)); }
          else if(row==4)  { if(g_BkMiniBox!="" && BaseKnotFind(g_BkMiniBox)>=0) BaseKnotSetLocked(g_BkMiniBox, v>0.5); }
          break;
      case 14:  // P-UI-131 — GENERAL SETTINGS. A MOVED row delegates to the address it
                // moved from (one clamp, one refresh flag, one OV_ key per value); a
                // GRID row writes its own mirror and asks for the relayout the label
                // pass reads.
         if(row==0)       { return PnlApplySet(9, PnlStepMaxLevelsRow(), v); }
         else if(row==1)  { g_labelFontSize=ClampSettingInt((int)MathRound(v),4,24);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==2)  { g_labelRowGap=ClampSettingInt((int)MathRound(v),0,TREX_CARD_MAX_ROW_GAP);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==3)  { g_labelFontIdx=ClampSettingInt((int)MathRound(v),0,LABEL_FONT_N-1);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==4)  { g_labelsMarginTop=ClampSettingInt((int)MathRound(v),0,200);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==5)  { g_labelsMarginLeft=ClampSettingInt((int)MathRound(v),0,300);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==6)  { g_labelColumnGap=ClampSettingInt((int)MathRound(v),0,200);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==7)  { g_sectionGap=ClampSettingInt((int)MathRound(v),0,200);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==8)  { g_maxLabelWidth=ClampSettingInt((int)MathRound(v),50,600);
                            g_labelsRelayoutNeeded=true; flags=REFRESH_ALL; }
         else if(row==9)  { return PnlApplySet(2, 13, v); }   // CARD MARGIN
         else if(row==10) { return PnlApplySet(3, 4, v); }    // TH MARGIN
         else if(row==11) { return PnlApplySet(2, 10, v); }   // TRADE ROW GAP
         else if(row==12) { return PnlApplySet(2, 11, v); }   // TRADE SIZE
         else if(row==13) { return PnlApplySet(2, 12, v); }   // STAMP GAP
          break;   // row 14 = NAV (PnlApplySet returns before the switch for kind 5)
       case 15:  // P-SESS — SESSIONS. Every row here is a g_sess* mirror the
                 // renderer's own pump reads; the picture is NOT the chart
                 // render's (SessionsTick owns it, wipes and repaints from the
                 // mirrors), so the flags stay REFRESH_NONE and the write is
                 // answered by one tick + the OV_ block. The master (row 0) is
                 // mute-gated: while F is held the generic path above already
                 // released the mute and this line stores the family ON.
          if(row==0)       { g_sessMaster = (v>0.5); }
          else if(row==1)  { g_sessHistDays = ClampSettingInt((int)MathRound(v),0,SESS_HIST_MAX); }
          else if(row==2)  { g_sessFutDays  = ClampSettingInt((int)MathRound(v),0,SESS_FUT_MAX); }
          else if(row==3)  { g_sessHlLines  = (v>0.5); }
          else if(row==4)  { g_sessHlLabels = (v>0.5); }
          else if(row==5)  { g_sessRangeText= (v>0.5); }
          else if(row==6)  { g_sessPrior    = (v>0.5); }
          else if(row==7)  { g_sessOverlap  = (v>0.5); }
          else if(row==8)  { g_sessCountdown= (v>0.5); }
          else if(row==9)  { g_sessAlerts   = (v>0.5); }
          // P-SESS-14: the look. P-SESS-25: the row speaks TRANSPARENCY (0 = solid),
          // while the stored value stays the ink the body KEEPS (SSFA), so every
          // saved chart decodes exactly as before.
          else if(row==10) { g_sessFill     = ClampSettingInt(100 - (int)MathRound(v),0,SESS_FILL_MAX); }
          else if(row==11) { g_sessDst      = (v>0.5); }      // P-SESS-15: the zone law — every window moves
          // P-SESS-25: Filled|Empty for the whole family — ONE write, every slot.
          else if(row==16) { SessSetAllStyle((v > 0.5) ? SESS_STYLE_OUTLINE : SESS_STYLE_FILLED); }
          else if(row==13) { g_sessTv       = ClampSettingInt((int)MathRound(v),0,5); }   // P-SESS-18: the TV levels
          else if(row==14) { g_sessStrip    = (v>0.5); }      // P-SESS-19: the bottom strip
          //--- P-SESS-34 (2026-10-31): A SINGLE CLICK MUST REACH THE DISK.
          //--- MEASURED on the live chart: `OV_SSTS` sat at 0 while the panel showed
          //--- STRIP on (the store's last write was 20:26, the panel's was later) —
          //--- the 500 ms throttle behind a one-click SWITCH can drop the only write
          //--- that click makes, so the next attach came back with the strip off and
          //--- the boxes on. A switch is ONE event, never a drag; the throttle stays
          //--- for the SLIDERS, which really are a stream of events.
          if(row==1 || row==2 || row==10 || row==13) RuntimeSettingsSaveOverridesThrottled();  // days / transparency / TV (drags)
          else                                        RuntimeSettingsSaveOverrides();            // switches + STYLE: one write, always
          SessionsTick();                            // paint now, not next tick
          break;
       case 16: { // P-SESS — SESSION EDITOR. One slot at a time: decode, change
                  // the ONE field the row owns, encode. Row 0 is not a slot field
                  // at all — it is the editor's pick (view state), and the pick
                  // is answered by the caller's rebuild, not by this store.
          SessSlot cs; SessSlotGet(g_sessSlotsEdit, cs);
          if(row==0)       { g_sessSlotsEdit = ClampInt((int)MathRound(v),0,SESS_SLOTS-1); }
          else if(row==1)  { SessSlotFactory(ClampInt((int)MathRound(v),0,SESS_SLOTS-1), cs); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==2)  { cs.zone = ClampInt((int)MathRound(v),0,SZ_CUSTOM); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==3)  { cs.customMin = ClampSettingInt((int)MathRound(v)*60,SESS_CUSTOM_OFF_LO,SESS_CUSTOM_OFF_HI); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==4)  { cs.startMin = ClampInt((int)MathRound(v),0,23)*60 + (cs.startMin%60); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==5)  { cs.startMin = (cs.startMin/60)*60 + ClampInt((int)MathRound(v),0,55); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==6)  { cs.endMin   = ClampInt((int)MathRound(v),0,23)*60 + (cs.endMin%60); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==7)  { cs.endMin   = (cs.endMin/60)*60 + ClampInt((int)MathRound(v),0,55); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==8)  { cs.days = ((int)MathRound(v)) & 127; SessSlotSet(g_sessSlotsEdit, cs); }   // 7 bits, weekend included (the codec packs 0x7F)
          else if(row==9)  { cs.col = ClampInt((int)MathRound(v),0,7); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==10) { cs.style = ClampInt((int)MathRound(v),0,2); SessSlotSet(g_sessSlotsEdit, cs); }
          else if(row==11) { cs.enabled = (v>0.5); SessSlotSet(g_sessSlotsEdit, cs); }
          if(row!=0)                                 // the pick changed nothing painted
          {
             RuntimeSettingsSaveOverridesThrottled();   // OV_SS<n>
             SessionsTick();
          }
          break; }
    }
   if(flags!=REFRESH_NONE)
   {
      UpdateCircularItemStates();
      UpdateCircularBadges();
      SaveUIStates();
   }
   return flags;
}

//+------------------------------------------------------------------+
//| Restore every row of an item to factory defaults → OR'd flags     |
//+------------------------------------------------------------------+
int PnlResetItem(const int item)
{
   int flags=REFRESH_NONE;
   int savedMask=g_PnlCollapsed[item];   // reset touches HIDDEN members too
   g_PnlCollapsed[item]=0;
   g_PnlSpecStamp[item]=0;
   int rowsCount=PnlRowsCount(item);
   for(int r=0;r<rowsCount;r++)
   {
      int rk=0; string rl="",ru="",ro=""; int rMin=0,rMax=0; double rst=1;
      PnlRowDef(item,r,rk,rl,rMin,rMax,rst,ru,ro);
      if(rk==PNL_K_SEC) continue;   // a section band restores nothing
      int f;
      if(rk==8 || rk==9)   // folded row: restore EVERY member, not just s0
      {
         f=REFRESH_NONE;
         int nm=PnlRowMembers(item,r);
         for(int mi2=0;mi2<nm;mi2++)
         {
            int sr=PnlMemberRow(item,r,mi2);
            if(sr<0) continue;
            int mk=PnlMemberKind(item,r,mi2);
            if(mk==4)
            {
               int ckind=PnlColorKindSet(item,sr);
               if(ckind>=0) f|=PaletteApplyColor(ckind,PnlDefColorSet(item,sr));
            }
            else f|=PnlApplySet(item,sr,PnlDefValSet(item,sr));
         }
      }
      else if(rk==4) f = PnlSetColor(item,r,PnlDefColor(item,r));   // restore default color
      else      f = PnlApply(item,r,PnlDefVal(item,r));
      flags|=f;
      // STEP card: restoring row 0 can switch the mode, which reshapes the
      // rows below — recount before continuing so every new row is restored.
      // Same for the Base Box TAB row (Style|Text|Setup reshape the card).
      if(item==9 && r==0) rowsCount=PnlRowsCount(item);
      if(item==12 && r==0) rowsCount=PnlRowsCount(item);
   }
   UpdateCircularItemStates();
   UpdateCircularBadges();
   SaveUIStates();
   g_PnlCollapsed[item]=savedMask;   // restore the user's collapse state…
   g_PnlSpecStamp[item]=0;            // …but rebuild through it
   if(g_PnlOpen==item) PnlRebuildKeepSpot(item);   // rebuild so widgets show restored values
   return flags;
}

//+------------------------------------------------------------------+
//| P-UI-RESET-ALL (2026-10-30) — ONE BUTTON, THE WHOLE INDICATOR BACK |
//| TO THE INPUTS' OWN VALUES.                                        |
//|                                                                  |
//| The per-card Reset above walks the rows of the card it was pressed |
//| on and stops there: every OTHER card's `OV_` override is still on  |
//| disk and is re-applied on the next attach. This is the global one. |
//|                                                                  |
//|   1. the settings store is WIPED — `RuntimeSettingsClearOverrides` |
//|      is the one door that DELETES `OV_*` (rows, session slots      |
//|      `OV_SS<n>`, the learned hour `OV_SSBD`), because writing a    |
//|      default over a key would be re-read as the user's own choice; |
//|   2. the mirrors are re-seeded from the Inputs dialog              |
//|      (`RuntimeSettingsInit`) and the loader then finds nothing to  |
//|      apply — the factory value IS what the inputs say;             |
//|   3. the session slots go back to the factory table                |
//|      (`SessSlotsResetToFactory` — 0 IS the preset);                |
//|   4. the override shadow is primed with what the load read, so the |
//|      next save is a no-op instead of ~100 writes (P-PERF-27b);     |
//|   5. the open card is rebuilt and the chart re-rendered WHOLE.     |
//|                                                                  |
//| WHERE THINGS STAND IS NOT A SETTING: the orb, the chip and the     |
//| strip keep the hand's places — their homes live under HOME_/STAR,  |
//| which this path never touches (P-UI-174/190).                      |
//+------------------------------------------------------------------+
int PnlResetAll()
{
   const int keys = RuntimeSettingsClearOverrides();   // (1) the store's one wipe
   RuntimeSettingsInit();                              // (2) seed from the Inputs dialog
   RuntimeSettingsLoadOverrides();                     //     nothing left to apply
   // P-ZB-06: the drawn zone shape goes back to the factory picture too. Its two keys
   // are `OV_ZOU<period>` / `OV_ZOD<period>` (the wipe above deleted them), but the two
   // LIVE numbers are not inputs, so no re-seed can reach them - and the next throttled
   // save would write them back as the user's own choice, i.e. a reset that returns.
   ZoneBandShapeReset();
   SessSlotsResetToFactory();                          // (3) sessions back to the preset table
   RuntimeSettingsPrimeOverrideShadow();               // (4) the next save writes nothing
   UpdateCircularItemStates();
   UpdateCircularBadges();
   SaveUIStates();
   if(g_PnlOpen >= 0) PnlRebuildKeepSpot(g_PnlOpen);   // the widgets show the restored values
   //--- P-UI-219: the FLUSHED channel, not the journal (AGENTS law 3). The report
   //--- «روی ریست ال کلیک میکنم این میاد» was undecidable from the Experts tab
   //--- precisely because a `Print` here sat unread in MT4's RAM buffer: the count
   //--- of deleted keys is the difference between "the button never ran" and
   //--- "it ran and wiped nothing".
   DrawStripDiagEmit("[P-UI-219] reset ALL keys=" + IntegerToString(keys) +
                     " open=" + IntegerToString(g_PnlOpen));
   return REFRESH_ALL | REFRESH_HTF;                   // (5) every surface, HTF candles included
}

//+------------------------------------------------------------------+
//| P-UI-145 (2026-10-13) — THE SEAT REGISTRY: NO UI CONTROL MAY BE    |
//| DRAGGED OFF ITS SEAT.                                             |
//|                                                                  |
//| Every card and palette control USED to be born `OBJPROP_SELECTABLE |
//| =true` (PnlSetButton below — the name router needed OBJECT_CLICK), |
//| and the project's own measured law says what that cost (P-UI-48 /  |
//| P-BK-15, BaseKnot_Base.mqh:848): «MT4 grabs a selectable object    |
//| exactly once, on the press that lands on it» — a press that then  |
//| travels native-drags the OBJECT, and a selected object is moved   |
//| by every later drag anywhere on the chart (the hijack). A shaky   |
//| hand (3–10 px, below the card's own PNL_DRAG_CTRL_PX proof)       |
//| therefore displaced a swatch / cell / tab / × off its seat, and   |
//| the displaced button was then saved into the chart profile at its  |
//| absolute pixels and restored as a ghost after the next restart —  |
//| the user's «ممکن است به‌اشتباه درگ شده … روی هم افتاده».          |
//|                                                                  |
//| P-UI-219 (2026-10-30) closes the first half of that story: the     |
//| factory no longer sets the flag at all, so no panel control can be |
//| grabbed, native-dragged, or opened in the properties dialog. The   |
//| registry SURVIVES because it became the delivery: with no           |
//| OBJECT_CLICK to route, `PnlSeatPressAct` (BiotakPanels_Route.mqh)  |
//| hit-tests the SAME seats this paint wrote. One list, two readers,  |
//| zero second grid.                                                 |
//|                                                                  |
//| The answer is ONE registry filled by the ONE factory that paints  |
//| buttons (never a second arithmetic — contract item 7): the seat   |
//| an object was painted at is remembered AS IT IS WRITTEN, and a    |
//| native drag of one of our own controls writes the seat back and   |
//| drops the selection, so the displacement is undone in the same    |
//| event the terminal reports it. The intentional drags are spared   |
//| by name (the mixer knobs) and by state (a live card/palette       |
//| gesture re-seats its own family each batch through PnlMoveOne,    |
//| which keeps the registry in lockstep).                            |
//+------------------------------------------------------------------+
#define PNL_SEAT_MAX 192
static string s_pnlSeatNm[PNL_SEAT_MAX];
static int    s_pnlSeatX[PNL_SEAT_MAX];
static int    s_pnlSeatY[PNL_SEAT_MAX];
static int    s_pnlSeatN = 0;
static bool   s_pnlSeatFullSaid = false;   // P-UI-145c: the FULL state is said ONCE, never per paint
//--- called by every painter that writes a control's seat (the factory below,
//--- and PnlMoveOne when the card carries its family). One entry per name;
//--- a re-paint re-teaches the same seat.
void PnlSeatRemember(const string n,const int x,const int y)
{
   if(n == "") return;
   for(int i = 0; i < s_pnlSeatN; i++)
      if(s_pnlSeatNm[i] == n) { s_pnlSeatX[i] = x; s_pnlSeatY[i] = y; return; }
   if(s_pnlSeatN >= PNL_SEAT_MAX)
   {
      // P-UI-145c (2026-10-13): a FULL registry is a real state, and it used to be a
      // silent one — the guard returned and every later control lost its revert with
      // nothing said. The slots are handed back by `PnlSeatForget` now, so reaching
      // 192 LIVE names is the only way here; say so ONCE and stay bounded.
      if(!s_pnlSeatFullSaid)
      {
         s_pnlSeatFullSaid = true;
         Print("[P-UI-145] seat registry FULL at ", PNL_SEAT_MAX,
               " live control(s) — a natively dragged control past this point is not reverted");
      }
      return;
   }
   s_pnlSeatNm[s_pnlSeatN] = n; s_pnlSeatX[s_pnlSeatN] = x; s_pnlSeatY[s_pnlSeatN] = y;
   s_pnlSeatN++;
}
//--- ONE owner for the "put it back" write. Returns false for a name the
//--- registry does not know (or a deleted object) — the caller then leaves the
//--- drag to the owners that meant it (the mixer, the hand lines, a box).
bool PnlSeatRevert(const string n)
{
   if(ObjectFind(0, n) < 0) return false;
   for(int i = 0; i < s_pnlSeatN; i++)
   {
      if(s_pnlSeatNm[i] != n) continue;
      if((int)ObjectGetInteger(0, n, OBJPROP_XDISTANCE) != s_pnlSeatX[i])
         ObjectSetInteger(0, n, OBJPROP_XDISTANCE, s_pnlSeatX[i]);
      if((int)ObjectGetInteger(0, n, OBJPROP_YDISTANCE) != s_pnlSeatY[i])
         ObjectSetInteger(0, n, OBJPROP_YDISTANCE, s_pnlSeatY[i]);
      // the selection is the HIJACK: a selected object rides every later drag
      if((bool)ObjectGetInteger(0, n, OBJPROP_SELECTED))
         ObjectSetInteger(0, n, OBJPROP_SELECTED, false);
      return true;
   }
   return false;
}
//--- a family is gone (its card closed, the palette shut): its seats are
//--- meaningless and must not fill the registry — a name a future card reuses
//--- must be taught by its OWN paint, never answered by a dead entry.
//---
//--- P-UI-145c (2026-10-13) — AND THE SLOT IS HANDED BACK. This used to blank the
//--- NAME and keep the entry, while the counter above only ever grew: the ceiling
//--- `PNL_SEAT_MAX` was therefore a bound on the number of DISTINCT NAMES ever
//--- painted in one indicator lifetime, not on the number of LIVE controls. A card
//--- with 24 rows teaches more than a hundred names on its own, so two cards were
//--- enough to reach 192 and from then on `PnlSeatRemember` returned early for
//--- EVERY later card and palette — the P-UI-145 revert died silently, and the
//--- comment on the ceiling ("one card + one palette cannot reach 192") was
//--- counting a quantity the registry never measured.
//---
//--- MEASURED by reading the writers, not by guessing: `s_pnlSeatN++` above is the
//--- ONLY writer of the counter and `PnlSeatForget` was its only would-be releaser,
//--- so nothing ever decremented it. Every reader matches by NAME and none reads
//--- the index, so the tail is compacted down over the dropped entries and the
//--- slots become reusable. Cost: one pass over <=192 entries per family teardown,
//--- i.e. per USER ACTION, never per paint.
void PnlSeatForget(const string prefix)
{
   const int len = StringLen(prefix);
   if(len == 0) return;
   int w = 0;
   for(int i = 0; i < s_pnlSeatN; i++)
   {
      if(StringFind(s_pnlSeatNm[i], prefix) == 0) continue;   // this family's — dropped
      if(w != i)
      {
         s_pnlSeatNm[w] = s_pnlSeatNm[i];
         s_pnlSeatX[w]  = s_pnlSeatX[i];
         s_pnlSeatY[w]  = s_pnlSeatY[i];
      }
      w++;
   }
   for(int i = w; i < s_pnlSeatN; i++) s_pnlSeatNm[i] = "";   // no dead name past the new end
   s_pnlSeatN = w;
   s_pnlSeatFullSaid = false;   // the pool has room again — a later FULL is a new fact
}
//--- P-UI-219 (2026-10-30): the registry's READ side, for the press-time door in
//--- BiotakPanels_Route.mqh. The arrays stay private to this file — the door asks
//--- for a name, it never copies the grid (contract item 7: one owner per arithmetic).
int PnlSeatCount() { return s_pnlSeatN; }
string PnlSeatNameAt(const int i) { return (i < 0 || i >= s_pnlSeatN) ? "" : s_pnlSeatNm[i]; }

//+------------------------------------------------------------------+
//| Object factories                                                  |
//+------------------------------------------------------------------+
void PnlSetLabel(const string n,const int x,const int y,const string txt,const color clr,const int sz)
{
   if(ObjectFind(0,n)<0) { if(!ObjectCreate(0,n,OBJ_LABEL,0,0,0)) return; }
   ObjectSetInteger(0,n,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,n,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,n,OBJPROP_YDISTANCE,y);
   ObjectSetString(0,n,OBJPROP_TEXT,txt);
   ObjectSetString(0,n,OBJPROP_FONT,BioChromeFont(false));
   // P-UI-30: `sz` is a NOMINAL design size (px * 3/4); the terminal renders
   // fonts at ITS dpi, so the point size is re-expressed here once for every
   // caption in the panel.
   ObjectSetInteger(0,n,OBJPROP_FONTSIZE,PnlPt(sz));
   ObjectSetInteger(0,n,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,n,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,n,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,n,OBJPROP_ZORDER,Z_PANEL_TEXT);
}

void PnlSetRect(const string n,const int x,const int y,const int w,const int h,const color clr)
{
   if(ObjectFind(0,n)<0) { if(!ObjectCreate(0,n,OBJ_RECTANGLE_LABEL,0,0,0)) return; }
   ObjectSetInteger(0,n,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,n,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,n,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,n,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,n,OBJPROP_YSIZE,h);
   ObjectSetInteger(0,n,OBJPROP_BGCOLOR,clr);
   ObjectSetInteger(0,n,OBJPROP_ZORDER,Z_PANEL_BASE);
   ObjectSetInteger(0,n,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,n,OBJPROP_HIDDEN,true);
}

void PnlSetButton(const string n,const int x,const int y,const int w,const int h,
                  const string txt,const color bg,const color border)
{
   if(ObjectFind(0,n)<0) { if(!ObjectCreate(0,n,OBJ_BUTTON,0,0,0)) return; }
   ObjectSetInteger(0,n,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,n,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,n,OBJPROP_YDISTANCE,y);
   // P-UI-145: the seat is remembered AS IT IS WRITTEN — the registry a native
   // drag is reverted against is this paint's own output, never a second grid.
   PnlSeatRemember(n, x, y);
   ObjectSetInteger(0,n,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,n,OBJPROP_YSIZE,h);
   ObjectSetString(0,n,OBJPROP_TEXT,txt);
   ObjectSetString(0,n,OBJPROP_FONT,BioChromeFont());
   ObjectSetInteger(0,n,OBJPROP_FONTSIZE,PnlPt(PNL_PT_CTL));   // P-UI-30
   ObjectSetInteger(0,n,OBJPROP_COLOR,PNL_CLR_TITLE);
   ObjectSetInteger(0,n,OBJPROP_BGCOLOR,bg);
   ObjectSetInteger(0,n,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,n,OBJPROP_BORDER_COLOR,border);
   ObjectSetInteger(0,n,OBJPROP_STATE,false);
   //--- P-UI-219 (2026-10-30): NEVER selectable. MT4 grabs a selectable object on the
   //--- press that lands on it (P-UI-48's own law, quoted above at the seat registry),
   //--- so a press on a panel button is spent on SELECTION and the next press on the
   //--- same pixel opens the terminal's object-properties dialog — the user's «روی
   //--- ریست ال کلیک میکنم این میاد» with the `…_Pnl14_ral` window on screen and no
   //--- `[UI] reset ALL` line behind it. Delivery does NOT need the flag any more:
   //--- the coordinate hit tests and `PnlSeatPressAct` answer for every control this
   //--- factory paints, off the seat remembered two lines above.
   ObjectSetInteger(0,n,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,n,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,n,OBJPROP_ZORDER,Z_PANEL_CTL);
}

void PnlSetBitmap(const string n,const int x,const int y,const int w,const int h,
                  const string res,const int z)
{
   if(ObjectFind(0,n)<0) { if(!ObjectCreate(0,n,OBJ_BITMAP_LABEL,0,0,0)) return; }
   ObjectSetInteger(0,n,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,n,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,n,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,n,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,n,OBJPROP_YSIZE,h);
   ObjectSetString(0,n,OBJPROP_BMPFILE,0,res);
   ObjectSetString(0,n,OBJPROP_BMPFILE,1,res);
   ObjectSetInteger(0,n,OBJPROP_STATE,false);
   ObjectSetInteger(0,n,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,n,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,n,OBJPROP_BACK,false);
   ObjectSetInteger(0,n,OBJPROP_ZORDER,z);
}

//+------------------------------------------------------------------+
//| BASE BOX MINI — obsidian floating strip (item 13)                     |
//| A dark-glass toolbar (bk_strip.bmp, 380px) with light outlined      |
//| glyphs, slot-for-slot like TV's floating drawing toolbar:           |
//| [pencil → border color+TR][bucket → fill color+TR][T → Text tab]  |
//| [style ▾][width Npx ▾][padlock][trash][••• → full card 12].      |
//| Pencil/bucket/T carry a LIVE color underline bar (TV's            |
//| current-color underlines, a PnlSetRect recolored in BkMiniRefresh)|
//| STYLE/WIDTH are dropdown selectors (obsidian popovers bk_dds.bmp /|
//| bk_ddw.bmp, content-fitted widths, gold-pill selection;          |
//| the ▾ chevron is the bk_chev.bmp bitmap — a text "▼" label renders|
//| as "?" in MT4/Wine fonts); LOCK/trash act on the HELD box        |
//| (g_BkMiniBox); the strip dismisses                               |
//| TV-like via outside chart click / Esc. Same mirrors as card 12 —  |
//| never duplicated. R-BKSTRIP 2026-09-07; TV-parity 2026-09-07.     |
//+------------------------------------------------------------------+
#endif // BIOTAK_PANELS_APPLY_MQH
