  #ifndef PROPERTIES_AND_INPUTS_MQH
#define PROPERTIES_AND_INPUTS_MQH

#property copyright "Formula by Professor Saeed Khakestar, Indicator by Biotak."
#property link "@biotak"
#property version "3.12"
#property strict
#property indicator_chart_window
#property description "Biotak Trigger TH3 v3.12 - Freeware, not for sale."

#include "ConstantsAndEnums.mqh"

//==============================================================================
// VISUAL ALIGNMENT NOTE:
// All defaults below match MT5 PropertiesAndInputs.mqh so the chart output is
// visually identical between MT4 and MT5. MT4-specific inputs that do not exist
// in MT5 (inpCalculationBasis, inpInitialX/Y, inpLabelSpacing) are kept for
// backward compatibility with existing MT4 users' saved settings. The single
// inpMaxLevels input is the source for the number of levels on both sides and
// is used consistently by drawing and alert checks.

input group "01) CALCULATION - MODE & CORE"
input string S3 = "[01] CALCULATION / MODE & CORE";
input int inpMaxLevels = 144;                                    // Max Levels per side (single source)
input ENUM_STEP_CALCULATION_MODE inpStepCalculationMode = TH_STEP;
input ENUM_CALCULATION_BASIS inpCalculationBasis = CALC_BASIS_TH; // MT4-only: kept for compat
input ENUM_APPLIED_PRICE inpTHPriceType = PRICE_CLOSE;
input bool inpUseDynamicTradingDay = true;
input bool inpBasePriceThresholdEnabled = true;
input double inpBasePriceThresholdPercent = 0.066;
input ENUM_ADAPTIVE_MODE inpAdaptiveMode = ADAPTIVE_FRACTAL;      // Adaptive Mode (v3.11: default changed to FRACTAL)
input double inpAdaptiveBlendRatio = 0.5;                        // Adaptive Blend Ratio
input int inpAdaptiveSmoothingPeriod = 10;                       // Adaptive Smoothing (v3.11: reduced to 10 for better response)
input ENUM_FRACTAL_JUMP_STRATEGY inpFractalJumpStrategy = JUMP_AGGRESSIVE; // Fractal Jump Strategy

input group "02) BASE PRICE - ANCHOR"
input string S4 = "[02] BASE PRICE / ANCHOR";
input ENUM_TH_START_POINT_TYPE inpTHStartPointType = TH_START_POINT_PREVIOUS_CLOSE;
input double inpCustomTHStartPrice = 0.0;          // Custom Start Price
input color inpCustomPriceLevelColor = clrDodgerBlue; // Custom Line Color
input int inpCustomPriceLevelWidth = 1;            // Custom Line Width
input bool inpEnableMagnet = false;                // Enable Magnet (default OFF, 2026-12-13)
input int inpMagnetSensitivityPips = 10;           // Magnet Sensitivity (pips)

input group "03) DISPLAY - VISIBILITY"
input string S1 = "[03] DISPLAY / VISIBILITY";
input bool inpShowLines = false;              // Show level lines (default OFF — zones/structure only)
input bool inpShowTHLevels = true;
input bool inpShowTHLabels = false;
input bool inpShowTHTargets = false;             // Show TH Targets (default OFF)
input bool inpShowPipDistanceLabels = true;
input bool inpShowMidpointLine = true;
input bool inpShowTimeframeInLabels = true;
input bool inpShowFractalTHs = false;
input bool inpShowStandardTHs = false;
// P-TH-VOLNORM (2026-10-08): TH label columns scaled by the price's own
// relative range (THVolNorm.mqh). OFF = the professor's table, byte-identical.
input bool inpTHVolNorm = false;                // Scale TH labels to the pair's own volatility (OFF = classic TH)
input bool inpShowATRLabels = false;              // Show ATR Labels
input bool inpShowATRTargets = false;            // Show ATR Targets (default OFF)
input bool inpShowATRTradeLabels = true;         // Master switch for ATR trade labels
input bool inpShowATRTradeSLLabels = true;       // Show Hunter row (Str Bond row retired 2026-09-10 — R-STBOND)
input bool inpShowATRTradeTPLabels = true;       // Show #SL/#TP1-3 row
// The bottom-right trade card's OWN seam (P-LBL-09): the card is three rows in
// a corner, the label columns are grids, and one shared number cannot be right
// for both - `inpLabelRowGap` (18) made the card read as stretched. This input
// is what `TRexTradeCardLayout()` reads (it was dead until 2026-09-14), clamped
// by hand to 0..TREX_CARD_MAX_ROW_GAP so an input of 0 or -5 cannot collapse
// the stack. The panel's ATR/AXIS slider writes the same runtime copy.
input int inpATRTradeLabelRowGap = 10;           // Trade card row gap (px, its own seam)
// --- Live countdown tag: its OWN switch (the ATR labels toggle no longer
//     takes it away) + its own look. All four are panel-editable in the ATR
//     LABELS card's top rows (persisted per chart as OV_CD/CDC/CDS/CDG).
input bool  inpShowLiveCountdown = true;         // Show the compact bar-close countdown tag beside the live candle
input color inpCountdownColor    = clrRed;       // Countdown tag color
input int   inpCountdownFontSize = 0;            // Countdown font size (0 = the other labels' size)
input int   inpCountdownGapPx    = 6;            // Countdown gap from the candle edge (px)

input group "04) STYLE - SS/LS STEP"
input string S6 = "[04] STYLE / SS-LS STEP";
input bool inpLSFirst = true; // Default SS/LS order; double-click Custom Price for a quick override
input color inpSSLevelColor = clrGoldenrod;
input color inpLSLevelColor = clrOrange;
input ENUM_LINE_STYLE inpSSLevelStyle = STYLE_DOT;
input ENUM_LINE_STYLE inpLSLevelStyle = STYLE_DOT;
input int inpSSLevelWidth = 1;
input int inpLSLevelWidth = 1;

input group "05) STYLE - COMBO STEP"
input string S8 = "[05] STYLE / COMBO STEP";
input ENUM_COMBO_MODE inpComboMode = COMBO_MODE_ADVANCED;
input ENUM_COMBO_PRESET inpComboPreset = COMBO_PRESET_RATIO_4_3; // P-COMBO-01: shipped default is 4/3
input ENUM_COMBO_TIMEFRAME_TYPE inpComboComp1TF = COMBO_TF_PATTERN; // Advanced: Component 1 timeframe
input ENUM_COMBO_STEP_TYPE inpComboComp1Step = COMBO_STEP_SS;       // Advanced: Component 1 step
input ENUM_COMBO_OPERATION inpComboOp1 = COMBO_OP_AVERAGE;          // Advanced: operation
input bool inpComboComp2Enabled = true;                             // Advanced: enable Component 2
input ENUM_COMBO_TIMEFRAME_TYPE inpComboComp2TF = COMBO_TF_PATTERN; // Advanced: Component 2 timeframe
input ENUM_COMBO_STEP_TYPE inpComboComp2Step = COMBO_STEP_LS;       // Advanced: Component 2 step
input bool inpComboContinuousFractal = false; // Exact continuous fractal levels for Trigger/Sub (fixes M30 collapse). Default = legacy nearest-standard-TF mapping.

input group "06) STYLE - FACTOR STEP"
input string S9 = "[06] STYLE / FACTOR STEP";
input ENUM_FACTOR_MODE inpFactorMode = FACTOR_MODE_AUTO;
input ENUM_FACTOR_DISPLAY_MODE inpFactorDisplayMode = FACTOR_DISPLAY_DIRECT; // DIRECT = Step Size, CLASSIC = Factor Value
input ENUM_FACTOR_AUTO_BASIS inpFactorAutoBasis = FACTOR_BASIS_CONTROL;
input double inpFactorValue = 50.0;
input double inpFactorAdjustStep = 0.1;
input color inpFactorLevelColor = C'0,100,0';
input ENUM_LINE_STYLE inpFactorLevelStyle = STYLE_DOT;
input int inpFactorLevelWidth = 1;

#ifndef BUILD_LITE
input group "06.1) FACTOR - HARMONIC"
input string S11 = "[06.1] FACTOR / HARMONIC";
input bool inpEnableHarmonicPattern = false;
input double inpHarmonicRatio = 1.333;
input color inpHarmonicBaseColor = C'0,0,128';
input color inpHarmonicLargeColor = C'220,20,60';
input int inpHarmonicBaseWidth = 1;
input int inpHarmonicLargeWidth = 2;
#endif

input group "07) ZONES - MID"
input string S10 = "[07] ZONES / MID";
input group "07.1) ZONES - ENABLE & TYPE"
input string S10a = "[07.1] ZONES / ENABLE & TYPE";
input bool inpShowMidZones = true;    // P-UI-143 (user order 2026-10-06: the card's own
                                      // look as shipped — supersedes P-UI-119's OFF default
                                      // for THIS family only; trigger/lines/TH/ATR stay OFF).
                                      // The ring's own light is still the switch.
input ENUM_ZONE_STYLE inpMidZoneStyle = ZONE_STYLE_BOX_FILLED;
input group "07.2) ZONES - VISUAL DENSITY"
input string S10b = "[07.2] ZONES / VISUAL DENSITY";
input int inpMidZoneTransparency = 71;   // P-UI-143: card look as shipped
input double inpMidZoneHeightPercent = 100.0;             // P-ZB-14b (2026-11-18): 100% of the one-below pattern step P = interval/2 — the bands TILE the ladder (2=structure, 3=leg SS=3P, 4=next structure). 33% left 67% gaps and broke the TH/gait tiling («زون ها خیلی باریکاند»)
input bool inpZoneBandLink = true;                         // P-ZB-23 (2026-11-18): ON by default — the band edge sets the movement step (user: «استپ لینک پیش فرض فعال»); OFF = the band's own offsets only
input ENUM_LINE_STYLE inpMidZoneBorderStyle = STYLE_SOLID; // Box border line style (Solid/Dash/Dot/...)
input int inpMidZoneBorderWidth = 5;                       // P-UI-143: card look as shipped (1-5)
// P-UI-63: the EDGE's own transparency, independent of inpMidZoneTransparency (which
// owns the BAND's). Two rows on the card, two owners - see ENUM_ZONE_STYLE's note.
input int inpMidZoneBorderTransparency = 50;               // Box border (edge) transparency (0-100)

input group "08) LEVEL STYLE - LINES (ALL)"
input string S16 = "[08] LEVEL STYLE / LINES";
input group "08.1) LINES - BASE & TRIGGER"
input string S15b = "[08.1] LINES / BASE & TRIGGER";
input color inpTriggerColor = clrBlack;            // Trigger Zone Color
input ENUM_LINE_STYLE inpTriggerStyle = STYLE_DOT; // (legacy) Trigger Line Style — lines moved to [08.4]
input int inpTriggerWidth = 1;                     // (legacy) Trigger Line Width — lines moved to [08.4]

input group "08.2) LINES - STRUCTURE L1-L5"
input string S16b = "[08.2] LINES / STRUCTURE L1-L5";
input color inpStructureL1Color = C'100,149,237';     // L1 Line Color
input ENUM_LINE_STYLE inpStructureL1Style = STYLE_DOT; // L1 Line Style
input int inpStructureL1Width = 1;                    // L1 Line Width
input color inpStructureL2Color = C'60,179,113';      // L2 Line Color
input ENUM_LINE_STYLE inpStructureL2Style = STYLE_DOT; // L2 Line Style
input int inpStructureL2Width = 1;                    // L2 Line Width
input color inpStructureL3Color = C'138,43,226';      // L3 Line Color
input ENUM_LINE_STYLE inpStructureL3Style = STYLE_DOT; // L3 Line Style
input int inpStructureL3Width = 1;                    // L3 Line Width
input color inpStructureL4Color = C'255,140,0';       // L4 Line Color
input ENUM_LINE_STYLE inpStructureL4Style = STYLE_DOT; // L4 Line Style
input int inpStructureL4Width = 1;                    // L4 Line Width
input color inpStructureL5Color = C'205,92,92';       // L5 Line Color
input ENUM_LINE_STYLE inpStructureL5Style = STYLE_DOT; // L5 Line Style
input int inpStructureL5Width = 1;                    // L5 Line Width

input group "08.3) LINES - HIGH/LOW"
input string S14a = "[08.3] LINES / HIGH-LOW";
input color inpHighColor = C'220,20,60';  // High Line Color
input color inpLowColor = C'0,0,128';     // Low Line Color
input ENUM_LINE_STYLE inpHighStyle = STYLE_DASHDOT; // High Line Style
input ENUM_LINE_STYLE inpLowStyle = STYLE_DASHDOT;  // Low Line Style
input int inpHighWidth = 1;                         // High Line Width
input int inpLowWidth = 1;                          // Low Line Width

input group "08.4) LINES - UNIFIED"
input string S16d = "[08.4] LINES / UNIFIED";
input color inpLineColor = clrBlack;               // Lines Color (ALL pipeline lines)
input ENUM_LINE_STYLE inpLineStyle = STYLE_DOT;    // Lines Style (ALL pipeline lines)
input int inpLineWidth = 1;                        // Lines Width (ALL pipeline lines)
input int inpLineTransparency = 50;                // Lines Transparency (0=Solid, 100=Invisible)

input group "08.5) BASE BOX - BORDER"
input string S16e = "[08.5] BASE BOX / BORDER";
input color inpBoxBorderColor = C'0,0,139';              // Base Box Border Color (P-BK-69: DARK BLUE — the mark's ink, and the ink of its two points)
input ENUM_LINE_STYLE inpBoxBorderStyle = STYLE_SOLID;   // Base Box Border Style
input int inpBoxBorderWidth = 2;                         // Base Box Border Width (1-5)
input int inpBKTargetR = 3;                              // Base Box TP COUNT (P-BK-50: how many of the trade plan's TP1..TP3 legs the box draws, 1..3)
input color inpBKEntryColor = C'46,139,87';              // Base Box Entry Line Color (green)
input color inpBKStopColor = C'220,50,50';               // Base Box Stop Line Color (red)
input color inpBKTargetColor = C'30,144,255';            // Base Box Target Line Color (bold blue, width 2 tick)
input int inpBKShowInfo = 0;                             // Base Box Info Label: 0=Auto (hide after set), 1=Show on the box, 2=Corner (the label family's column — P-BK-58)
// P-BK-27: the "[H Pips | R:R]" readout's OWN size. 0 = follow "Base Box Text
// Size" (the readout is the box' own text); 1-24 = raw points.
input int inpBKInfoFontSize = 0;                         // Base Box Info Size (0 = follow Base Box Text Size)
input color inpBoxFillColor = C'255,171,0';              // Base Box Fill Color (bucket — TV Style tab)
// P-UI-117: this literal STAYS one (it is the brand amber's own value): this file
// is included at 25, BEFORE the palette owner `ConstantsAndEnums` (26), so A-12
// forbids naming `BIO_CLR_BRAND` here. Every runtime reader of the colour takes the
// seed from this input and asks the owner.
input color inpBKTextColor = C'255,255,255';             // Base Box Text Color (T button — TV Text tab)
input int inpBKTextSize = 10;                            // Base Box Text Size (TV default 10)
input bool inpBKBold = false;                            // Base Box Text Bold
input bool inpBKItalic = false;                          // Base Box Text Italic
input int inpBKAlign = 2;                                // Base Box Text Align: 0=Left, 1=Center, 2=Right (TV default Right)
input int inpBKVAlign = 1;                               // Base Box Text Vertical: 0=Top, 1=Inside, 2=Bottom (TV Text tab)

input group "09) VISIBILITY - STRUCTURE & TRIGGER"
input string S15 = "[09] VISIBILITY / STRUCTURE & TRIGGER";
input group "09.1) STRUCTURE - MASTER"
input string S16a = "[09.1] STRUCTURE / MASTER";
input bool inpShowStructure = true;                               // Show Structure
input ENUM_STRUCTURE_BASE_MULTIPLIER inpStructureBase = BASE_MULTIPLIER_2; // Structure Base

input group "09.2) STRUCTURE - LEVEL TOGGLES & LABEL COLORS"
input string S16c = "[09.2] STRUCTURE / LEVEL TOGGLES & LABELS";
input bool inpShowStructureL1 = true;                 // L1 Show
input bool inpShowStructureL2 = true;                 // L2 Show
input bool inpShowStructureL3 = true;                 // L3 Show
input bool inpShowStructureL4 = true;                 // L4 Show
input bool inpShowStructureL5 = true;                 // L5 Show

input group "09.3) TRIGGER - ENABLE & LABEL"
input string S15c = "[09.3] TRIGGER / ENABLE & LABEL";
input bool inpShowTrigger = false;       // Show Trigger Levels
input int inpTriggerTransparency = 82;   // Trigger Transparency (0=Solid, 100=Invisible)
// P-UI-131j: clrNONE = AUTO. The trigger family's pip label wears the unified [08.4]
// line look until this is pinned (P-UI-66: a label wears its own line's live look);
// the trigger card's LABEL COLOR / LABEL OPACITY rows own the pinned state.
// P-LBL-12 (2026-10-17): the pip labels are retired and those two rows are off the
// card — this input is persisted and inert now, kept so nothing renumbers.
input color inpTriggerLabelColor = clrNONE;      // Trigger Label Color (none = AUTO)

input group "10) HIGH/LOW - TOOLTIPS"
input string S14c = "[10] HIGH-LOW / TOOLTIPS";
input string inpHighLineTooltip = "Historical High"; // High Tooltip
input string inpLowLineTooltip = "Historical Low";   // Low Tooltip

input group "11) DISPLAY - TEXT & FONT"
input string S2 = "[11] DISPLAY / TEXT & FONT";
input string inpFontName = "Arial Bold";         // Font Name (matches MT5)
input int inpFontSize = 8;                       // Font Size

input group "12) DISPLAY - MODE LABEL"
input string S18 = "[12] DISPLAY / MODE LABEL";
input bool inpShowModeChangeLabel = true;
input int inpModeLabelDuration = 2;              // Label Duration (sec, 0=Permanent)
input ENUM_BASE_CORNER inpModeLabelCorner = CORNER_LEFT_UPPER;
input int inpModeLabelXDistance = 15;
input int inpModeLabelYDistance = 25;
input int inpModeLabelFontSize = 12;
input color inpModeLabelColor = clrDarkBlue;

input group "13) ADVANCED - LABEL LAYOUT"
input string S21 = "[13] ADVANCED / LABEL LAYOUT";
// Group 13 — LABEL LAYOUT. WHICH input moves WHAT (verified by readers, not by
// name): `inpLabelsMarginBottom` is read by the bottom-right TRADE CARD ONLY —
// it is that card's floor, 8 px by default since 2026-09-14 (user: "it sits too
// far from the bottom"); the card's other knobs are `inpATRTradeLabelRowGap`
// (the seam between its three rows), `inpTrexStampGapRows` (extra blank
// rows) and `inpATRTradeLabelFontSize` (its row font), all below. P-UI-70d:
// ALL FOUR are live runtime settings, so the ATR card's TRADE CARD band renders
// them as ROW GAP / TRADE SIZE / STAMP GAP / CARD MARGIN and the panel slider
// and the dialog input write the same value. `inpLabelsMarginTop` / `inpLabelsMarginLeft` are SHARED
// with the ATR/TH label COLUMNS (`DisplayATRLabels`, `DisplayFractalTHs`,
// `DisplayStandardTHs`, the TH title), and `inpLabelRowGap` / `inpFontSize` are
// shared the same way — moving those moves the columns too, which is why the
// card's own seam is a separate input (P-LBL-09) and why the card's layout is
// banned from reading `inpLabelRowGap` by `tools/chart-label-audit.py`.
input int inpLabelsMarginTop = 30;        // Distance from top of chart
// The bottom-right trade card is (top to bottom): the TRex brand `TR`/`ex`
// with its live structure-fill superscript, the red `TRex / Trigger / Pricicle /
// Classic` row, and the blue `#TP1..#TP4` row. Their seams are `inpLabelRowGap` each (2026-09-14 user:
// "why are these so far apart" - the old card left a double gap under one row
// and a single one under the next); this input adds this many EXTRA blank rows
// between the trade row and the Hunter row when a looser card is wanted.
// 0 = the tight card (default), 1+ = extra air, capped by the chart's own
// height so no value can park the card off the top edge. (P-UI-70d: it is a
// LIVE runtime setting now — the ATR card's TRADE CARD band renders it as
// STAMP GAP, and the settings layer redirects this name to that copy, so the
// dialog and the slider are the same value.)
input int inpTrexStampGapRows = 0;        // TRex card: extra blank rows (0=tight)
// The card's ROW FONT, its own setting at last (P-UI-70d, user: «تنظیمات
// شخصی سازی این trex sl , tp ها چرا در پنل نیستش»): the card used to draw at
// `inpFontSize`, which is SHARED with the ATR/TH label columns — so a bigger
// trade card also blew up the whole label grid. 0 = follow `inpFontSize`
// (default, byte-identical to the old look), 4..24 = this card only. Every row
// of the card (brand included, at size + 6) is measured AND drawn from it.
input int inpATRTradeLabelFontSize = 0;   // Trade card row font pt (0 = follow inpFontSize)
// The card's five COLOURS (P-UI-70d) - the same five cells the ATR card's CARD
// COLORS row shows, so a colour can be picked either way. Defaults ARE the
// literals the card used to draw with, so this changes no shipped pixel.
input color inpATRTradeTRColor = clrBlue;       // TRex card: `TR` of the wordmark
input color inpATRTradeExColor = clrRed;        // TRex card: `ex` of the wordmark
input color inpATRTradeHunterColor = clrRed;    // TRex card: TRex / Trigger / Pricicle / Classic row
input color inpATRTradeRowColor = clrBlue;      // TRex card: #SL/#TP row
input color inpATRTradeSpreadColor = clrBlack;  // TRex card: live-fill superscript
// ...and the one naming trap in this group: the card is right-anchored
// (CORNER_RIGHT_LOWER), so for the CARD this number is the distance from the
// RIGHT edge; the column stacks are left-anchored, so for THEM it is the
// distance from the LEFT edge. Same input, two meanings - set it by the column
// side you care about, or move the card with a code-free margin instead.
input int inpLabelsMarginLeft = 25;       // Distance from left edge (card: from RIGHT)
input int inpLabelsMarginBottom = 8;       // Trade card: distance from bottom (px)
input int inpTHLabelsMarginBottom = 40;   // TH labels distance from bottom (bottom-left)
input int inpLabelRowGap = 18;            // Vertical gap between rows
input int inpLabelColumnGap = 50;         // Horizontal gap between columns
input int inpSectionGap = 30;             // Gap between ATR and TH sections
input int inpMaxLabelWidth = 250;

// TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF — the [14] TH3 TOOL group
// is LIVE again (was #ifndef BUILD_LITE).
#ifndef BUILD_LITE
input group "14) TH3 TOOL"
input string S12 = "[14] TH3 TOOL";
input bool inpEnableTH3Tool = true;
input ENUM_TH3_DRAWING_MODE inpTH3DrawingMode = TH3_MODE_LEG;
input double inpTH3BaseStepPercent = 28.125;
// P-TH3-BASE-01 (2026-10-24): the base is a RANGE, and the number typed here
// IS that range — 1:1, in pips. No division by 3, no `knot vs span` guess:
// CalculateUnifiedMasterStep uses it exactly as entered (TH3Pivots_B.mqh).
// 0 = OFF: the pattern timeframe's own TH rung answers.
input double inpTH3BaseRangePips = 0.0;
input color inpTH3Color = clrDarkBlue;            // Visual align MT5: was clrForestGreen
input color inpTH3PipTextColor = clrDarkBlue;     // Visual align MT5: was clrNavy
input ENUM_LINE_STYLE inpTH3Style = STYLE_SOLID;
input int inpTH3Width = 1;
input bool inpShowTH3Labels = false;
input bool inpShowTH3BaseLabel = true;
input ENUM_TH3_LABEL_POSITION inpTH3LabelPosition = TH3_LABEL_END;
input ENUM_ZONE_STYLE inpTH3ZoneStyle = ZONE_STYLE_BOX_FILLED;
input color inpTH3ZoneColor = clrNONE;
input int inpTH3ZoneTransparency = 50;
input double inpTH3ZoneHeightPercent = 33.0;
input ENUM_LINE_STYLE inpTH3ZoneBorderStyle = STYLE_DOT;
input int inpTH3ZoneBorderWidth = 1;
// P-TH3-P6e (2026-09-19) — NESTED-BASE OVERLAY SWITCH. OFF = the chart
// shows only the pattern + ladder (clean chart); ON = the active pattern
// also wears its matched nested base (two dotted bounds + one badge).
input bool inpShowNestedBaseZone = false;   // P-TH3-DISC: detector zone OFF — the hand-typed base is the only base
#endif

// TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF — the [15] AB=CD group is
// LIVE again (was #ifndef BUILD_LITE).
#ifndef BUILD_LITE
input group "15) AB=CD"
input string S13 = "[15] AB=CD";
input bool inpABCDShowLabels = false;             // Visual align MT5: was true
input color inpABCDPointColor = clrDarkBlue;      // Visual align MT5: was clrGold
input double inpABCDLabelOffsetPercent = 20.0;
input color inpABCDLineColor = clrDarkBlue;       // Visual align MT5: was clrDodgerBlue
input int inpABCDWidth = 2;
input bool inpABCDExtendCD = true;
input ENUM_BASE_CORNER inpABCDInfoCorner = CORNER_LEFT_UPPER;
input int inpABCDInfoXDistance = 10;
input int inpABCDInfoYDistance = 20;
input int inpABCDInfoFontSize = 9;
input color inpABCDInfoColor = clrDarkBlue;       // Visual align MT5: was clrNavy
#endif

input group "16) ALERTS"
input string S17 = "[16] ALERTS";
input bool inpEnableHighLowAlerts = false;        // High/Low Alerts
input bool inpEnableTHAlerts = false;             // TH Alerts
input bool inpAlertOnce = true;                   // Once Per Bar
input bool inpPlaySound = true;                   // Play Sound
input string inpAlertSoundFile = "alert.wav";    // Sound File
input bool inpSendNotification = false;           // Push Notification
input bool inpSendEmail = false;                  // Send Email

input group "17) HOTKEYS"
input string S19 = "[17] HOTKEYS";
input string inpHideKey = "F";
input string inpLinesToggleKey = "L";
input string inpLockKey = "G";
// VIEWLOCK-OFF: input string inpViewLockKey = "V";   // View Lock: keep this view across timeframes
input string inpCustomPriceKey = "C";
input string inpTriggerLevelsKey = "T";
input string inpStepModeKey = "E";
// TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF.
#ifndef BUILD_LITE
input string inpTH3ToolKey = "V";
input bool   inpTH3AutoPivots = true;   // P-TH3-P6: auto-find the course's six-condition pivots (PDF pp. 6-7) on the chart TF and one fractal step up; P-TH3-DISC: marks are OFF (Renderer_C), this now owns the draw-session click snap only
#endif
#ifndef BUILD_LITE
input string inpHTFKey = "R";            // Toggle HTF Candles overlay on/off (left-hand cluster)
#endif
input string inpATRLabelsKey = "A";        // Toggle ATR labels on/off
input string inpTHLabelsKey = "S";          // Toggle TH labels on/off
input string inpShowStatusKey = "W";        // Show current mode status
input string inpResetKey = "Q";
input string inpLogDumpKey = "X";           // On-demand log dump ([TRADEPLAN]+[SNAP]+[ATRLEGS]+[PROF*]) — no background auto-logging
input string inpCountdownKey = "D";         // Toggle the bar-close countdown tag (independent of the ATR labels key)
input bool inpUseAltTradeFormulas = false;  // EXPERIMENTAL (user 2026-09-10): chart-TF formulas SL=TR*1.66666, Eng=TR/4.266666, Hunt=TR/1.66666 — default OFF keeps the verified ladder
input bool inpUseLegATR = false;          // P-LEGATR: plan reads the pre-CP leg ATR (as-of composite at the compression run's start) — default OFF is the live read, byte-identical
// Eng divisor is HARD-CODED (TRADEPLAN_ENG_DIVISOR 4.266666 in TradePlanFormulas.mqh) —
// user decision 2026-09-10 (R-ENGONE): not an Input, one formula only.

input group "18) ADVANCED - OBJECTS"
input string S20 = "[18] ADVANCED / OBJECTS";
input string inpObjectPrefix = "THLevels";
input ENUM_LINE_OBJECT_TYPE inpTHLineObjectType = LINE_OBJECT_HORIZONTAL_LINE;
input ENUM_LABEL_CORNER_POSITION inpLabelCornerPosition = LABEL_CORNER_LEFT_TOP; // Visual align MT5: was LEFT_BOTTOM
input ENUM_LABEL_ARRANGEMENT inpLabelArrangement = LABEL_ARRANGEMENT_HORIZONTAL;
input int inpInitialX = 20;                 // MT4-only: kept for compat
input int inpInitialY = 10;                 // MT4-only: kept for compat
input int inpLabelSpacing = 18;             // MT4-only: kept for compat

input group "19) ADVANCED - HISTORY & LOG"
input string S22 = "[19] ADVANCED / HISTORY & LOG";
input ENUM_TIMEFRAMES inpHistoricalTimeframe = PERIOD_MN1;
input int inpHistoricalPeriods = 0;
input ENUM_LOG_LEVEL inpLogLevel = LOG_LEVEL_OFF;   // Minimum log level (TRACE=all, OFF=none)

// P-BK-116 (2026-10-21) — THE LINE-END INK'S OWN BASIS, AND IT LIVES AT THE END ON PURPOSE.
// MT4 keeps an indicator's parameters BY ORDER in the chart/template, so an input inserted
// mid-list shifts every value below it on the next re-attach; the last slot shifts nothing.
// The knot's STOP pips ARE its risk, so one percentage turns every Entry/SL/TP line into
// money: lot = balance x this% / (stop pips x pip value), and each line's $ is its own pips
// at that lot. 0 = the ink is off — the tool never guesses a size.
input group "20) BASE BOX - LINE END (PIPS + MONEY)"
input string S23 = "[20] BASE BOX / LINE END";
input double inpBKRiskPct = 1.0;                         // Base Box Risk % of Balance (line ends: pips + money)

//--- P-KEY-BK-01 (2026-11-04) — THE BASE KNOT'S KEYBOARD DOOR, AND THE LAST SLOT
//--- ON PURPOSE. The tool had two doors (the ring's base-knot seat and the strip's
//--- measurement cell) and no key. MT4 keeps an indicator's parameters BY ORDER in
//--- the chart/template, so an input typed into [17] HOTKEYS would shift every value
//--- below it on the next re-attach (P-BK-116's own rule); the last slot shifts nothing,
//--- so the key lives in its own group at the end.
//--- WHY "Z": the matcher answers ONE key, because the terminal delivers one virtual
//--- key (P-UI-185), and every letter of the left-hand cluster is already spent —
//--- `F L G C T E R A S W Q X D` on inputs, `P B M K` as raw lparam compares
//--- (EventHandlers_Router.mqh:638/651/665/681), `V` retired with the TH3 tool, and
//--- `1 2 3 4` on the factor/frequency steps. `Z` (90) is the only one left under the
//--- left hand's own hand. HOTKEYAUDIT answers it at the attach (`[keys]`).
input group "21) BASE KNOT - KEYBOARD"
input string S24 = "[21] BASE KNOT / KEYBOARD";
input string inpBaseKnotKey = "Z";                       // Arm/cancel the Base Knot tool (one key; left-hand cluster)

//==============================================================================
// This module ONLY declares the user-facing `input` parameters.
// The panel-editable subset (SS/LS, trigger, factor, TH3, visibility ...) is
// mirrored into runtime copies in RuntimeSettings.mqh, which seeds them from
// these inputs at attach (RuntimeSettingsInit) — so both the MT4 Inputs dialog
// and the on-chart panels drive the same settings. Derived render helpers
// (e.g. GetLineRenderColor) also live in RuntimeSettings.mqh.
//==============================================================================

#endif // PROPERTIES_AND_INPUTS_MQH
