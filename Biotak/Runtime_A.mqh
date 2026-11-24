// Runtime_A.mqh - RuntimeSettings.mqh split 2026-09-29: exact lines 38-1446, byte-identical, zero renames.
#ifndef RUNTIME_A_MQH
#define RUNTIME_A_MQH

#property strict

//==============================================================================
// RUNTIME COPIES OF THE PANEL-EDITABLE INPUTS
// Seeded from PropertiesAndInputs.mqh on attach (RuntimeSettingsInit), then
// overridden live by the settings panels / persisted OV_ overrides.
//==============================================================================
static bool g_useDynamicTradingDay = true;                       // [01] inpUseDynamicTradingDay
static bool g_basePriceThresholdEnabled = true;                  // [01] inpBasePriceThresholdEnabled
static double g_basePriceThresholdPercent = 0.066;               // [01] inpBasePriceThresholdPercent
static int g_maxLevels = 144;                                    // [01] inpMaxLevels
static bool g_triggerLevelsEnabled = false;                      // [09.3] inpShowTrigger (+ hotkey
                                                                 // toggle state). P-UI-119: the
                                                                 // initial now MATCHES the input's
                                                                 // own default (false) — it used to
                                                                 // advertise ON before the seed ran.
static int g_triggerWidth = 1;                                   // [08.1] inpTriggerWidth (legacy — pipeline lines use g_line* [08.4])
static ENUM_LINE_STYLE g_triggerStyle = STYLE_DOT;               // [08.1] inpTriggerStyle (legacy — pipeline lines use g_line* [08.4])
static color g_triggerColor = clrBlack;                          // [08.1] inpTriggerColor (trigger ZONE fill)
// [08.4] UNIFIED LINES — the SINGLE appearance store for ALL pipeline
// lines (trigger-subdivision AND structure-interval lines). The T switch
// (g_triggerLevelsEnabled) gates ONLY the trigger zones, never these.
static int g_lineWidth = 1;                                      // [08.4] inpLineWidth
static ENUM_LINE_STYLE g_lineStyle = STYLE_DOT;                  // [08.4] inpLineStyle
static color g_lineColor = clrBlack;                             // [08.4] inpLineColor
static int g_lineTransparency = 50;                              // [08.4] inpLineTransparency
// [08.5] BASE BOX BORDER — the committed box look (border only, never
// filled — like MT4's own rectangle). Edited from the Base Box card (12).
static color g_boxBorderColor = C'0,0,139';                      // [08.5] inpBoxBorderColor (P-BK-69: dark blue default — the mark and its two points)
static ENUM_LINE_STYLE g_boxBorderStyle = STYLE_SOLID;           // [08.5] inpBoxBorderStyle
static int g_boxBorderWidth = 2;                                 // [08.5] inpBoxBorderWidth
static int g_boxBorderTransparency = 0;                          // [08.5] palette TR (default solid)
static int g_bkTargetR = 3;                                      // [08.5] inpBKTargetR (P-BK-50: TP COUNT — how many of the plan's TP1..TP3 legs are drawn)
static color g_bkEntryColor = C'46,139,87';                      // [08.5] inpBKEntryColor
static color g_bkStopColor = C'220,50,50';                       // [08.5] inpBKStopColor
static color g_bkTargetColor = C'30,144,255';                    // [08.5] inpBKTargetColor
static int g_bkShowInfo = 0;                                     // [08.5] inpBKShowInfo (0=Auto-hide on the box, 1=Always on the box,
                                                                 //         2=the label family's corner row — P-BK-58: the note's TWO HOMES,
                                                                 //         the user picks one; the text and its writer never change)
// P-BK-27: the INFO readout's own size (user: «اطلاعات بیس نوت خیلی ریزه»).
// 0 = follow `g_bkTextSize` (raw pt — the box' own text), else its own raw pt:
// the readout is a USER setting, so it carries the SAME unit as the SIZE row
// beside it and never the module's PnlPt chrome scale (P-UI-34).
static int g_bkInfoFontSize = 0;                                 // [08.5] inpBKInfoFontSize (0 = follow inpBKTextSize)
// [08.5] BASE BOX FILL + USER TEXT — TV-parity 2026-09-07 (Style/Text tabs).
// Fill default transparency = 100 (invisible) so pre-fill charts stay
// pixel-identical hollow boxes until the user touches FILL.
static color g_boxFillColor = C'255,171,0';                    // [08.5] inpBoxFillColor
static int g_boxFillTransparency = 100;                        // [08.5] palette TR (default invisible)
static color g_bkTextColor = C'255,255,255';                   // [08.5] inpBKTextColor
static int g_bkTextSize = 10;                                  // [08.5] inpBKTextSize (TV default 10)
static bool g_bkBold = false;                                  // [08.5] inpBKBold
static bool g_bkItalic = false;                                // [08.5] inpBKItalic
static int g_bkAlign = 2;                                      // [08.5] inpBKAlign (0=Left,1=Center,2=Right)
static int g_bkVAlign = 1;                                     // [08.5] inpBKVAlign (0=Top,1=Inside,2=Bottom)
// P-UI-131j: THE TRIGGER'S LABEL IS A SURFACE OF ITS OWN - colour AND opacity, the shape the
// trigger ZONE has had since the beginning. The colour shipped DEAD (mirrored, persisted and
// painted on a card row, read by no renderer), so the pip label kept wearing the unified [08.4]
// line colour whatever the row said. AUTO (`clrNONE` / `-1`) is the shipped picture, so an
// untouched chart is pixel-identical. P-LBL-12 (2026-10-17): the labels are retired and both
// rows are off the card; the values stay persisted and inert (MIDPOINT precedent).
static color g_triggerLabelColor = clrNONE;                      // [09.3] inpTriggerLabelColor (clrNONE = AUTO)
static int g_triggerLabelTransparency = -1;                      // P-UI-131j (-1 = AUTO: follow the Lines TR)
static int g_triggerTransparency = 50;                           // [09.3] inpTriggerTransparency
static int g_ssLevelWidth = 1;                                   // [04] inpSSLevelWidth
static ENUM_LINE_STYLE g_ssLevelStyle = STYLE_DOT;               // [04] inpSSLevelStyle
static color g_ssLevelColor = clrGoldenrod;                      // [04] inpSSLevelColor
static int g_ssTransparency = 0;                                 // palette TR (default solid)
static int g_lsLevelWidth = 1;                                   // [04] inpLSLevelWidth
static ENUM_LINE_STYLE g_lsLevelStyle = STYLE_DOT;               // [04] inpLSLevelStyle
static color g_lsLevelColor = clrOrange;                         // [04] inpLSLevelColor
static int g_lsTransparency = 0;                                 // palette TR (default solid)
static bool g_lsFirst = true;                                    // [04] inpLSFirst
static ENUM_STEP_CALCULATION_MODE g_stepCalculationMode = TH_STEP; // [01] inpStepCalculationMode
static bool g_showLines = false;                                 // [03] inpShowLines (P-UI-119: the initial MATCHES the input's own default)
static bool g_showTHLevels = true;                               // [03] inpShowTHLevels
static bool g_showStructure = true;                              // [09.1] inpShowStructure
static bool g_showStructureL1 = true;                            // [09.2] inpShowStructureL1
static bool g_showStructureL2 = true;                            // [09.2] inpShowStructureL2
static bool g_showStructureL3 = true;                            // [09.2] inpShowStructureL3
static bool g_showStructureL4 = true;                            // [09.2] inpShowStructureL4
static bool g_showStructureL5 = true;                            // [09.2] inpShowStructureL5
static bool g_showMidpointLine = true;                           // [03] inpShowMidpointLine
static bool g_showMidZones = true;                               // [07.1] inpShowMidZones (P-UI-143: card look as shipped)
static ENUM_ZONE_STYLE g_midZoneStyle = ZONE_STYLE_BOX_FILLED;   // [07.1] inpMidZoneStyle
static int g_midZoneTransparency = 66;                           // [07.2] inpMidZoneTransparency (P-UI-143)
static double g_midZoneHeightPercent = 100.0;                    // [07.2] inpMidZoneHeightPercent (P-ZB-14b: 100% = the bands tile the pattern-step ladder) (P-ZB-14: 33% of the trigger TF's step — the user's chosen default)
static double g_zoneBandUpOff = 0.0, g_zoneBandDownOff = 0.0;      // P-ZB-06: a hand-set edge is a PRICE distance; 0.0 = the panel's own half
static bool g_zoneBandLink = true;                               // P-ZB-23: ON by default — the band edge sets the movement step (user order 2026-11-18)
// P-ZB-06: the band's two hand-set edges are PRICE offsets, not multiples of a live
// number. `bandBase` comes from the step, and the step is ATR-derived - a ratio would
// re-position the edge the user did NOT touch on every rebuild (reported: «لبه بالا
// سرجایش و در همون قیمت باشه»). An offset keeps the drawn price. The keys carry the
// chart's PERIOD (`ZOU<period>` / `ZOD<period>`): a hand shape is a DRAWING, so M1's
// shape never lands on H1.
// P-ZB-07: ONE drag shapes BOTH sides - the gesture pins the edge it did not take at
// its last painted price - so the HEIGHT % row no longer moves a hand-shaped band, and
// that is the point («اون که جابجا نکردم که»). `ZoneBandShapeReset` hands it back.
// P-ZB-06/07: `ZHU`/`ZHD` (the retired ratio pair), `ZBL` (a retired rung key) and
// `ZBM` (P-ZB-01's retired `DRAG STEP` mode) are ORPHANS on any terminal an older
// build touched - nothing reads them, so the load pass deletes them (Touch rule 2: a
// renamed key ships with its sweep).
static ENUM_LINE_STYLE g_midZoneBorderStyle = STYLE_SOLID;       // [07.2] inpMidZoneBorderStyle
static int g_midZoneBorderWidth = 5;                             // [07.2] inpMidZoneBorderWidth (P-UI-143)
// P-UI-63: the EDGE's transparency, the band's sibling (`g_midZoneTransparency` owns the BAND).
static int g_midZoneBorderTransparency = 50;                     // [07.2] inpMidZoneBorderTransparency
// P-UI-131h: THE EDGE'S TWO HALVES, each one surface of its own. The bevel derives a LIT tone
// (top/left) and a SHADED one (bottom); either can be pinned instead (clrNONE = AUTO, and -1
// opacity = follow `g_midZoneBorderTransparency`), the factory default AUTO on all four.
static color g_zoneEdgeTopColor = clrNONE;
static color g_zoneEdgeBottomColor = clrNONE;
static int   g_zoneEdgeTopTransparency = -1;
static int   g_zoneEdgeBottomTransparency = 1;   // P-UI-143: card look as shipped (was AUTO)
static bool g_showPipDistanceLabels = true;                      // [03] inpShowPipDistanceLabels
static bool g_showATRLabels = false;                             // [03] inpShowATRLabels
static bool g_showATRTargets = false;                            // [03] inpShowATRTargets (default OFF)
static bool g_showATRTradeLabels = true;                         // [03] inpShowATRTradeLabels
static bool g_showATRTradeSLLabels = true;                       // [03] inpShowATRTradeSLLabels
static bool g_showATRTradeTPLabels = true;                       // [03] inpShowATRTradeTPLabels
static int g_atrLabelRowGap = 10;                                // [03] inpATRTradeLabelRowGap
// P-UI-70d — the trade card's OWN personalisation, promoted from "dialog only"
// to live settings so the ATR card's TRADE CARD band can drive them. Each one
// has exactly ONE reader (the card's layout owner), so a panel row and the
// dialog input are the same value, never two copies.
static int g_atrTradeFontSize = 0;                               // [03] inpATRTradeLabelFontSize (0 = follow inpFontSize)
static int g_trexStampGapRows = 0;                               // [13] inpTrexStampGapRows
static int g_tradeMarginBottom = 8;                              // [13] inpLabelsMarginBottom (the card's floor)
// P-LEGATR: the plan's ATR source. OFF = the live composite (shipped numbers);
// ON = the pre-CP leg composite (TradePlanLegAnchor's as-of read). Panel switch
// on the ATR LABELS card, persisted as OV_ALG, FF_ address appended (never renumbered).
static bool g_useLegATR = false;                                 // inpUseLegATR
// P-UI-131 — the LABEL GRID's own two knobs, promoted from "Inputs only" to live
// settings so the GENERAL SETTINGS card can drive them. Each has ONE reader family
// (the label layout), so the dialog input and the panel row are the same value.
static int g_labelFontSize = 8;                                  // [11] inpFontSize (the label grid's own size)
static int g_labelRowGap   = 18;                                 // [13] inpLabelRowGap (the shared column pitch)
// P-UI-131 — the rest of group 13, the LABEL LAYOUT. All six were "dialog only"
// until the GENERAL card: they are the grid's own geometry (one font, four
// margins/gaps, one width cap), read by LabelFunctions, BaseKnotTool,
// ObjectFunctions, UtilityFunctions and TH3Tool. Each mirror keeps ONE reader
// family, so the panel row and the dialog input are the same value.
static int g_labelFontIdx     = 0;                               // [11] inpFontName, as a list index
static int g_labelsMarginTop  = 30;                              // [13] inpLabelsMarginTop
static int g_labelsMarginLeft = 25;                              // [13] inpLabelsMarginLeft
static int g_labelColumnGap   = 50;                              // [13] inpLabelColumnGap
static int g_sectionGap       = 30;                              // [13] inpSectionGap
static int g_maxLabelWidth    = 250;                             // [13] inpMaxLabelWidth
// The card's five colours (P-UI-70d). Defaults are the SHIPPED literals, so a
// chart that never touches them looks exactly as before.
static color g_atrTradeTRColor = clrBlue;                        // [13] inpATRTradeTRColor
static color g_atrTradeExColor = clrRed;                         // [13] inpATRTradeExColor
static color g_atrTradeHunterColor = clrRed;                     // [13] inpATRTradeHunterColor
static color g_atrTradeRowColor = clrBlue;                       // [13] inpATRTradeRowColor
static color g_atrTradeSpreadColor = clrBlack;                   // [13] inpATRTradeSpreadColor
// [03] LIVE COUNTDOWN TAG — its own switch/look (2026-09-11, user request):
// it must survive the ATR labels toggle (A / g_atrLabelsVisible).
static bool g_showLiveCountdown = true;                          // [03] inpShowLiveCountdown
static color g_countdownColor = clrRed;                          // [03] inpCountdownColor
static int g_countdownFontSize = 0;                              // [03] inpCountdownFontSize (0 = follow inpFontSize)
static int g_countdownGapPx = 6;                                 // [03] inpCountdownGapPx
static bool g_showTHLabels = false;                              // [03] inpShowTHLabels
static bool g_showFractalTHs = false;                            // [03] inpShowFractalTHs
static bool g_showStandardTHs = false;                           // [03] inpShowStandardTHs
static bool g_thVolNorm = false;                                 // [03] inpTHVolNorm (P-TH-VOLNORM)
static bool g_showTHTargets = false;                             // [03] inpShowTHTargets (default OFF)
static int g_thLabelsMarginBottom = 40;                          // [13] inpTHLabelsMarginBottom
static bool g_enableTH3Tool = true;                              // [14] inpEnableTH3Tool
static ENUM_TH3_DRAWING_MODE g_th3DrawingMode = TH3_MODE_ABCD;  // [14] inpTH3DrawingMode
static double g_th3BaseStepPercent = 28.125;                     // [14] inpTH3BaseStepPercent
static double g_th3BaseRangePips = 0.0;                            // [14] inpTH3BaseRangePips (P-TH3-BASE-01: 1:1, 0 = OFF -> the pattern TF's own TH rung)
static int g_th3Width = 1;                                       // [14] inpTH3Width
static ENUM_LINE_STYLE g_th3Style = STYLE_SOLID;                 // [14] inpTH3Style
static color g_th3Color = clrDarkBlue;                           // [14] inpTH3Color
static color g_th3PipTextColor = clrDarkBlue;                    // [14] inpTH3PipTextColor
static bool g_showTH3Labels = false;                              // [14] inpShowTH3Labels
static bool g_showTH3BaseLabel = true;                            // [14] inpShowTH3BaseLabel
static bool g_showNestedBaseZone = false;                       // [14] inpShowNestedBaseZone (P-TH3-DISC: detector zone OFF)
static int g_customPriceLevelWidth = 1;                          // [02] inpCustomPriceLevelWidth
static color g_customPriceLevelColor = clrDodgerBlue;            // [02] inpCustomPriceLevelColor
static int g_customPriceTransparency = 0;                        // palette TR (default solid)
static bool g_enableMagnet = true;                               // [02] inpEnableMagnet
static int g_magnetSensitivityPips = 10;                         // [02] inpMagnetSensitivityPips
// P-UI-101 (2026-09-22): THE CUSTOM PRICE PLACEMENT'S OWN LOCK.
//
// User order: «روی خط کاستوم پرایس که هولد کردم پنل تنظیماتش بازه بشه و بشه از
// اونجا قفلش کرد». A LOCK is not the armed/set state (P-UI-98d): SET is one click
// away from being undone — a double-click re-arms it — and the user asked for a
// state that only a deliberate act in the panel can release. It is therefore its
// own flag, and it is PERSISTED (the placement survives a re-attach, so its lock
// must too, or the line would be free again after every recompile).
static bool g_customPriceLocked = false;                         // [02] P-UI-101 — no Input: a placement's own lock
static ENUM_FACTOR_MODE g_factorMode = FACTOR_MODE_AUTO;         // [06] inpFactorMode
static ENUM_FACTOR_DISPLAY_MODE g_factorDisplayMode = FACTOR_DISPLAY_DIRECT; // [06] inpFactorDisplayMode
static ENUM_FACTOR_AUTO_BASIS g_factorAutoBasis = FACTOR_BASIS_CONTROL;      // [06] inpFactorAutoBasis
static double g_factorValue = 50.0;                              // [06] inpFactorValue
static color g_factorLevelColor = C'0,100,0';                    // [06] inpFactorLevelColor
static int g_factorTransparency = 0;                             // palette TR (default solid)
static ENUM_LINE_STYLE g_factorLevelStyle = STYLE_DOT;           // [06] inpFactorLevelStyle
static int g_factorLevelWidth = 1;                               // [06] inpFactorLevelWidth
// [05] STYLE / COMBO STEP — runtime mirrors so the Step card's inline Combo
// section can edit them live (same rails as every other mirror: FF_ defaults,
// OV_ persistence, Q-reset). Consumers read inpComboX == these copies.
static ENUM_COMBO_MODE g_comboMode = COMBO_MODE_PRESET;           // [05] inpComboMode
static ENUM_COMBO_PRESET g_comboPreset = COMBO_PRESET_RATIO_4_3; // [05] inpComboPreset (P-COMBO-01)
static ENUM_COMBO_TIMEFRAME_TYPE g_comboComp1TF = COMBO_TF_PATTERN;    // [05] inpComboComp1TF
static ENUM_COMBO_STEP_TYPE g_comboComp1Step = COMBO_STEP_TH;     // [05] inpComboComp1Step
static ENUM_COMBO_OPERATION g_comboOp1 = COMBO_OP_AVERAGE;        // [05] inpComboOp1
static bool g_comboComp2Enabled = true;                           // [05] inpComboComp2Enabled
static ENUM_COMBO_TIMEFRAME_TYPE g_comboComp2TF = COMBO_TF_TRIGGER;    // [05] inpComboComp2TF
static ENUM_COMBO_STEP_TYPE g_comboComp2Step = COMBO_STEP_TH;     // [05] inpComboComp2Step

//==============================================================================
// [15] SESSIONS (P-SESS) — the session-box layer's mirrors.
//
// A slot is ONE packed double (codec in Sessions_Model.mqh): the terminal's
// GlobalVariable table is doubles-only, and 18 new keys (10 display knobs +
// 8 slots) is the whole persistence budget. A==0 decodes to the factory
// preset, so a chart that never touched a slot carries the preset with no
// init pass and no migration stamp.
//
// The bounds live HERE, with the settings: the loader's clamp and the
// editor slider read the same numbers (contract: a value the control can
// reproduce is the only value that may be saved).
//==============================================================================
#define SESS_SLOTS      8
#define SESS_HIST_MAX   40     // boxes: 0..40 zone days back
#define SESS_FUT_MAX    5      // ghosts: 0..5 upcoming sessions
#define SESS_FILL_MAX   100    // P-SESS-14: the filled body's ink kept (%) - 0 = no fill ink
static bool   g_sessMaster = false;      // [15] master (ring cell + card 15 row 0)
static int    g_sessHistDays = 5;        // [15] days that get a box
static int    g_sessFutDays = 1;         // [15] upcoming-session ghosts
static bool   g_sessHlLines = true;      // [15] H/L lines on the live/last window
static bool   g_sessHlLabels = true;     // [15] their price labels
static bool   g_sessRangeText = true;    // [15] range caption (pips)
static bool   g_sessPrior = false;       // [15] prior session H/L (dashed)
static bool   g_sessOverlap = true;      // [15] overlap rectangles (today)
static bool   g_sessCountdown = true;    // [15] next-boundary countdown text
static bool   g_sessAlerts = false;      // [15] open/close alerts
static int    g_sessFill = 38;           // [15] LOOK (P-SESS-14/28): the body's ink knob; the PAINT fades it with the house curve (38^2/100 = 14 % visible == the shipped tint). Stored value, one meaning: ink.
static bool   g_sessDst = false;         // [15] ZONE (P-SESS-15): true = the city's own clock (DST), false = standard time year-round
static int    g_sessTv = 0; static bool g_sessStrip = true; static int g_sessSrvUtc = -13;   // [15] TV LEVELS (P-SESS-18: 0=off 1=mid 2=mean 3=vwap 4=trend 5=all — OFF is TradingView's own default: Range only) + STRIP (P-SESS-19: the bottom divider) + BROKER UTC (P-SESS-23: -13 = AUTO learn, -12..+14 = hours east of UTC PINNED — the one door that needs no feed)
static int    g_sessSlotsEdit = 0;       // [15] editor's picked slot (view only)
static double g_sessSlot[SESS_SLOTS];    // [15] packed slot configs (0 = factory preset)

//==============================================================================
// FACTORY DEFAULTS — the raw Inputs-dialog values as attached, captured in
// RuntimeSettingsInit BEFORE the #define block below rewrites every inpX into
// its runtime copy. Reset actions (panel Reset button via PnlDefVal, and the
// Q hotkey "Reset All Overrides") must restore these captured values — reading
// inpX there would silently read the CURRENT runtime copy (a no-op).
//==============================================================================
enum FactorySetting
{
   FF_MAX_LEVELS,          // inpMaxLevels
   FF_TRIGGER_WIDTH,       // inpTriggerWidth (legacy)
   FF_TRIGGER_STYLE,       // inpTriggerStyle (legacy)
   FF_TRIGGER_TRANSPARENCY,// inpTriggerTransparency
   FF_TRIGGER_SHOW,        // inpShowTrigger
   FF_LINE_WIDTH,          // inpLineWidth
   FF_LINE_STYLE,          // inpLineStyle
   FF_LINE_TRANSPARENCY,   // inpLineTransparency
   FF_SHOW_LINES,          // inpShowLines
   FF_SHOW_MIDZONES,       // inpShowMidZones
   FF_MIDZONE_STYLE,       // inpMidZoneStyle
   FF_MIDZONE_TRANSPARENCY,// inpMidZoneTransparency
   FF_MIDZONE_HEIGHT,      // inpMidZoneHeightPercent
   FF_MIDZONE_BORDER_STYLE,// inpMidZoneBorderStyle
   FF_MIDZONE_BORDER_WIDTH,// inpMidZoneBorderWidth
   FF_MIDZONE_BORDER_TRANSPARENCY, // inpMidZoneBorderTransparency (P-UI-63)
   FF_LS_FIRST,            // inpLSFirst
   FF_SHOW_MIDPOINT,       // inpShowMidpointLine
   FF_SHOW_ATR,            // inpShowATRLabels
   FF_ATR_TARGETS,         // inpShowATRTargets
   FF_ATR_TRADE,           // inpShowATRTradeLabels
   FF_ATR_TRADE_SL,        // inpShowATRTradeSLLabels
   FF_ATR_TRADE_TP,        // inpShowATRTradeTPLabels
   FF_PIP_LABELS,          // inpShowPipDistanceLabels
   FF_ATR_ROW_GAP,         // inpATRTradeLabelRowGap
   FF_TRADE_SIZE,          // inpATRTradeLabelFontSize  (P-UI-70d)
   FF_STAMP_ROWS,          // inpTrexStampGapRows       (P-UI-70d)
   FF_TRADE_MARGIN,        // inpLabelsMarginBottom     (P-UI-70d)
   FF_ATR_TR_COLOR,        // inpATRTradeTRColor        (P-UI-70d; the five
   FF_ATR_EX_COLOR,        // inpATRTradeExColor         entries are CONSECUTIVE
   FF_ATR_HUNTER_COLOR,    // inpATRTradeHunterColor     on purpose: the cset row's
   FF_ATR_ROW_COLOR,       // inpATRTradeRowColor        cell index maps 1:1)
   FF_ATR_SPREAD_COLOR,    // inpATRTradeSpreadColor
   FF_SHOW_COUNTDOWN,      // inpShowLiveCountdown
   FF_COUNTDOWN_COLOR,     // inpCountdownColor
   FF_COUNTDOWN_SIZE,      // inpCountdownFontSize
   FF_COUNTDOWN_GAP,       // inpCountdownGapPx
   FF_SHOW_TH_LABELS,      // inpShowTHLabels
   FF_TH_FRACTAL,          // inpShowFractalTHs
   FF_TH_STANDARD,         // inpShowStandardTHs
   FF_TH_TARGETS,          // inpShowTHTargets
   FF_TH_MARGIN_BOTTOM,    // inpTHLabelsMarginBottom
   FF_ENABLE_TH3,          // inpEnableTH3Tool
   FF_TH3_DRAW_MODE,       // inpTH3DrawingMode
   FF_TH3_BASE_STEP,       // inpTH3BaseStepPercent
   FF_TH3_WIDTH,           // inpTH3Width
   FF_TH3_STYLE,           // inpTH3Style
   FF_TH3_SHOW_LABELS,     // inpShowTH3Labels
   FF_TH3_BASE_LABEL,      // inpShowTH3BaseLabel
   FF_CUSTOM_WIDTH,        // inpCustomPriceLevelWidth
   FF_ENABLE_MAGNET,       // inpEnableMagnet
   FF_MAGNET_SENS,         // inpMagnetSensitivityPips
   FF_STEP_CALC_MODE,      // inpStepCalculationMode
   FF_FACTOR_MODE,         // inpFactorMode
   FF_FACTOR_DISPLAY,      // inpFactorDisplayMode
   FF_FACTOR_BASIS,        // inpFactorAutoBasis
   FF_FACTOR_VALUE,        // inpFactorValue
   FF_FACTOR_WIDTH,        // inpFactorLevelWidth
   FF_FACTOR_STYLE,        // inpFactorLevelStyle
   FF_SHOW_STRUCTURE,      // inpShowStructure
   FF_SHOW_STRUCTURE_L1,   // inpShowStructureL1
   FF_SHOW_STRUCTURE_L2,   // inpShowStructureL2
   FF_SHOW_STRUCTURE_L3,   // inpShowStructureL3
   FF_SHOW_STRUCTURE_L4,   // inpShowStructureL4
   FF_SHOW_STRUCTURE_L5,   // inpShowStructureL5
   FF_COMBO_MODE,        // inpComboMode
   FF_COMBO_PRESET,      // inpComboPreset
   FF_COMBO_C1TF,        // inpComboComp1TF
   FF_COMBO_C1STEP,      // inpComboComp1Step
   FF_COMBO_OP1,         // inpComboOp1
   FF_COMBO_C2ON,        // inpComboComp2Enabled
   FF_COMBO_C2TF,        // inpComboComp2TF
   FF_COMBO_C2STEP,      // inpComboComp2Step
   FF_BOX_WIDTH,         // inpBoxBorderWidth
   FF_BOX_STYLE,         // inpBoxBorderStyle
   FF_BOX_TRANSPARENCY,  // palette TR (default solid, no input)
   FF_BK_TARGET_R,       // inpBKTargetR (P-BK-50: the same address now means TP COUNT)
   FF_BK_ENTRY,          // inpBKEntryColor
   FF_BK_SL,             // inpBKStopColor
   FF_BK_TP,             // inpBKTargetColor
   FF_BK_SHOW_INFO,      // inpBKShowInfo
   FF_BOX_FILL,          // inpBoxFillColor
   FF_BOX_FILL_TR,       // fill transparency (default invisible, no input)
   FF_BK_TEXT,           // inpBKTextColor
   FF_BK_TEXT_SIZE,      // inpBKTextSize
   FF_BK_BOLD,           // inpBKBold
   FF_BK_ITALIC,         // inpBKItalic
   FF_BK_ALIGN,          // inpBKAlign
   FF_BK_VALIGN,         // inpBKVAlign
    FF_BK_INFO_SIZE,      // inpBKInfoFontSize (P-BK-27 — appended: FF_ addresses never renumber)
     FF_TH_PERCENT,        // RETIRED (P-TH-01 removed 2026-10-08: knob gone, scale is 1.0) — slot kept: FF_ addresses never renumber
    FF_TH3_PIVOT_BASE,    // inpTH3BaseRangePips (P-TH3-BASE-01 — the address is the slot, never renamed)
    FF_LABEL_SIZE,        // inpFontSize (P-UI-131 — appended: FF_ addresses never renumber)
    FF_LABEL_ROW_GAP,     // inpLabelRowGap (P-UI-131)
    FF_LABEL_FONT,        // inpFontName, as the list index (P-UI-131)
    FF_MARGIN_TOP,        // inpLabelsMarginTop (P-UI-131)
    FF_MARGIN_LEFT,       // inpLabelsMarginLeft (P-UI-131)
    FF_COLUMN_GAP,        // inpLabelColumnGap (P-UI-131)
    FF_SECTION_GAP,       // inpSectionGap (P-UI-131)
     FF_MAX_LABEL_W,       // inpMaxLabelWidth (P-UI-131)
     FF_USE_LEG_ATR,       // inpUseLegATR (P-LEGATR — appended: FF_ addresses never renumber)
     FF_TH_VOLNORM,   // inpTHVolNorm (P-TH-STEP-18 appended: FF_ addresses never renumber; FF_TH3_REGIME retired P-TH3-STEP-19 — it was last, nothing renumbered)
     FF_ZONE_LINK,    // inpZoneBandLink (P-ZB-13 appended: FF_ addresses never renumber)
     FF_COUNT
};
static double g_factoryDefaults[FF_COUNT];

double FactoryDefault(const int f)
{
   if(f < 0 || f >= FF_COUNT) return 0.0;
   return g_factoryDefaults[f];
}

//==============================================================================
// SEEDING — copies the real MT4 Inputs-dialog values into the runtime copies.
// MUST stay above the #define block: down there the input names are rewritten
// by the macros and an assignment like `g_maxLevels = inpMaxLevels;` would
// silently become `g_maxLevels = g_maxLevels;` (a no-op). Called first thing
// in OnInitHandler so every consumer sees the attached settings.
//==============================================================================
void RuntimeSettingsInit()
{
   // ── FACTORY DEFAULTS (capture FIRST — below this function the #define
   //    block rewrites every inpX into its runtime copy) ──
   g_factoryDefaults[FF_MAX_LEVELS]          = inpMaxLevels;
   g_factoryDefaults[FF_TRIGGER_WIDTH]       = inpTriggerWidth;
   g_factoryDefaults[FF_TRIGGER_STYLE]       = inpTriggerStyle;
   g_factoryDefaults[FF_TRIGGER_TRANSPARENCY]= inpTriggerTransparency;
   g_factoryDefaults[FF_TRIGGER_SHOW]        = inpShowTrigger;
   g_factoryDefaults[FF_LINE_WIDTH]          = inpLineWidth;
   g_factoryDefaults[FF_LINE_STYLE]          = inpLineStyle;
   g_factoryDefaults[FF_LINE_TRANSPARENCY]   = inpLineTransparency;
   g_factoryDefaults[FF_SHOW_LINES]          = inpShowLines;
   g_factoryDefaults[FF_SHOW_MIDZONES]       = inpShowMidZones;
   g_factoryDefaults[FF_MIDZONE_STYLE]       = inpMidZoneStyle;
   g_factoryDefaults[FF_MIDZONE_TRANSPARENCY]= inpMidZoneTransparency;
   g_factoryDefaults[FF_MIDZONE_HEIGHT]      = inpMidZoneHeightPercent;
   g_factoryDefaults[FF_MIDZONE_BORDER_STYLE]= inpMidZoneBorderStyle;
   g_factoryDefaults[FF_MIDZONE_BORDER_WIDTH]= inpMidZoneBorderWidth;
   g_factoryDefaults[FF_MIDZONE_BORDER_TRANSPARENCY] = inpMidZoneBorderTransparency;   // P-UI-63
   g_factoryDefaults[FF_LS_FIRST]            = inpLSFirst;
   g_factoryDefaults[FF_SHOW_MIDPOINT]       = inpShowMidpointLine;
   g_factoryDefaults[FF_SHOW_ATR]            = inpShowATRLabels;
   g_factoryDefaults[FF_ATR_TARGETS]         = inpShowATRTargets;
   g_factoryDefaults[FF_ATR_TRADE]           = inpShowATRTradeLabels;
   g_factoryDefaults[FF_ATR_TRADE_SL]        = inpShowATRTradeSLLabels;
   g_factoryDefaults[FF_ATR_TRADE_TP]        = inpShowATRTradeTPLabels;
   g_factoryDefaults[FF_PIP_LABELS]          = inpShowPipDistanceLabels;
   g_factoryDefaults[FF_ATR_ROW_GAP]         = inpATRTradeLabelRowGap;
   g_factoryDefaults[FF_TRADE_SIZE]          = inpATRTradeLabelFontSize;
   g_factoryDefaults[FF_STAMP_ROWS]          = inpTrexStampGapRows;
   g_factoryDefaults[FF_TRADE_MARGIN]        = inpLabelsMarginBottom;
   g_factoryDefaults[FF_ATR_TR_COLOR]        = inpATRTradeTRColor;
   g_factoryDefaults[FF_ATR_EX_COLOR]        = inpATRTradeExColor;
   g_factoryDefaults[FF_ATR_HUNTER_COLOR]    = inpATRTradeHunterColor;
   g_factoryDefaults[FF_ATR_ROW_COLOR]       = inpATRTradeRowColor;
   g_factoryDefaults[FF_ATR_SPREAD_COLOR]    = inpATRTradeSpreadColor;
   g_factoryDefaults[FF_SHOW_COUNTDOWN]      = inpShowLiveCountdown;
   g_factoryDefaults[FF_COUNTDOWN_COLOR]     = inpCountdownColor;
   g_factoryDefaults[FF_COUNTDOWN_SIZE]      = inpCountdownFontSize;
   g_factoryDefaults[FF_COUNTDOWN_GAP]       = inpCountdownGapPx;
   g_factoryDefaults[FF_SHOW_TH_LABELS]      = inpShowTHLabels;
   g_factoryDefaults[FF_TH_FRACTAL]          = inpShowFractalTHs;
   g_factoryDefaults[FF_TH_STANDARD]         = inpShowStandardTHs;
   g_factoryDefaults[FF_TH_TARGETS]          = inpShowTHTargets;
   g_factoryDefaults[FF_TH_MARGIN_BOTTOM]    = inpTHLabelsMarginBottom;
   g_factoryDefaults[FF_LABEL_SIZE]          = inpFontSize;            // P-UI-131
   g_factoryDefaults[FF_LABEL_ROW_GAP]       = inpLabelRowGap;         // P-UI-131
   g_factoryDefaults[FF_LABEL_FONT]          = LabelFontIdxOf(inpFontName);
   g_factoryDefaults[FF_MARGIN_TOP]          = inpLabelsMarginTop;
   g_factoryDefaults[FF_MARGIN_LEFT]         = inpLabelsMarginLeft;
   g_factoryDefaults[FF_COLUMN_GAP]          = inpLabelColumnGap;
   g_factoryDefaults[FF_SECTION_GAP]         = inpSectionGap;
    g_factoryDefaults[FF_MAX_LABEL_W]         = inpMaxLabelWidth;
    g_factoryDefaults[FF_USE_LEG_ATR]         = inpUseLegATR;   // P-LEGATR (seeded HERE, above the #defines, like every mirror)
    g_factoryDefaults[FF_TH_VOLNORM]          = inpTHVolNorm;   // P-TH-VOLNORM (OFF = classic TH)
    g_factoryDefaults[FF_ZONE_LINK]           = inpZoneBandLink ? 1.0 : 0.0;   // P-ZB-13 (seeded HERE, above the #defines)
#ifndef BUILD_LITE
    // TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF.
    g_factoryDefaults[FF_ENABLE_TH3]          = inpEnableTH3Tool;
    g_factoryDefaults[FF_TH3_DRAW_MODE]       = inpTH3DrawingMode;
    g_factoryDefaults[FF_TH3_BASE_STEP]       = inpTH3BaseStepPercent;
    g_factoryDefaults[FF_TH3_PIVOT_BASE]      = inpTH3BaseRangePips;   // P-TH3-BASE-01
    g_factoryDefaults[FF_TH3_WIDTH]           = inpTH3Width;
    g_factoryDefaults[FF_TH3_STYLE]           = inpTH3Style;
    g_factoryDefaults[FF_TH3_SHOW_LABELS]     = inpShowTH3Labels;
    g_factoryDefaults[FF_TH3_BASE_LABEL]      = inpShowTH3BaseLabel;
#else
   // Lite: TH3 inputs don't exist; factory = the same static defaults the
   // runtime copies keep (no input seeding happens in Lite for TH3).
    g_factoryDefaults[FF_ENABLE_TH3]          = true;
    g_factoryDefaults[FF_TH3_DRAW_MODE]       = TH3_MODE_LEG;
    g_factoryDefaults[FF_TH3_BASE_STEP]       = 28.125;
    g_factoryDefaults[FF_TH3_PIVOT_BASE]      = 0.0;   // P-TH3-PB-MAN (Lite: same OFF default, no input seeding)
   g_factoryDefaults[FF_TH3_WIDTH]           = 1;
   g_factoryDefaults[FF_TH3_STYLE]           = STYLE_SOLID;
   g_factoryDefaults[FF_TH3_SHOW_LABELS]     = false;
   g_factoryDefaults[FF_TH3_BASE_LABEL]      = true;
#endif
   g_factoryDefaults[FF_CUSTOM_WIDTH]        = inpCustomPriceLevelWidth;
   g_factoryDefaults[FF_ENABLE_MAGNET]       = inpEnableMagnet;
   g_factoryDefaults[FF_MAGNET_SENS]         = inpMagnetSensitivityPips;
   g_factoryDefaults[FF_STEP_CALC_MODE]      = inpStepCalculationMode;
   g_factoryDefaults[FF_FACTOR_MODE]         = inpFactorMode;
   g_factoryDefaults[FF_FACTOR_DISPLAY]      = inpFactorDisplayMode;
   g_factoryDefaults[FF_FACTOR_BASIS]        = inpFactorAutoBasis;
   g_factoryDefaults[FF_FACTOR_VALUE]        = inpFactorValue;
   g_factoryDefaults[FF_FACTOR_WIDTH]        = inpFactorLevelWidth;
   g_factoryDefaults[FF_FACTOR_STYLE]        = inpFactorLevelStyle;
   g_factoryDefaults[FF_SHOW_STRUCTURE]      = inpShowStructure;
   g_factoryDefaults[FF_SHOW_STRUCTURE_L1]   = inpShowStructureL1;
   g_factoryDefaults[FF_SHOW_STRUCTURE_L2]   = inpShowStructureL2;
   g_factoryDefaults[FF_SHOW_STRUCTURE_L3]   = inpShowStructureL3;
   g_factoryDefaults[FF_SHOW_STRUCTURE_L4]   = inpShowStructureL4;
   g_factoryDefaults[FF_SHOW_STRUCTURE_L5]   = inpShowStructureL5;
   g_factoryDefaults[FF_COMBO_MODE]           = inpComboMode;
   g_factoryDefaults[FF_COMBO_PRESET]         = inpComboPreset;
   g_factoryDefaults[FF_COMBO_C1TF]           = inpComboComp1TF;
   g_factoryDefaults[FF_COMBO_C1STEP]         = inpComboComp1Step;
   g_factoryDefaults[FF_COMBO_OP1]            = inpComboOp1;
   g_factoryDefaults[FF_COMBO_C2ON]           = inpComboComp2Enabled;
   g_factoryDefaults[FF_COMBO_C2TF]           = inpComboComp2TF;
   g_factoryDefaults[FF_COMBO_C2STEP]         = inpComboComp2Step;
   g_factoryDefaults[FF_BOX_WIDTH]           = inpBoxBorderWidth;
   g_factoryDefaults[FF_BOX_STYLE]           = inpBoxBorderStyle;
   g_factoryDefaults[FF_BOX_TRANSPARENCY]    = 0;
   g_factoryDefaults[FF_BK_TARGET_R]         = inpBKTargetR;
   g_factoryDefaults[FF_BK_ENTRY]            = inpBKEntryColor;
   g_factoryDefaults[FF_BK_SL]               = inpBKStopColor;
   g_factoryDefaults[FF_BK_TP]               = inpBKTargetColor;
   g_factoryDefaults[FF_BK_SHOW_INFO]        = inpBKShowInfo;
   g_factoryDefaults[FF_BOX_FILL]            = inpBoxFillColor;
   g_factoryDefaults[FF_BOX_FILL_TR]         = 100;
   g_factoryDefaults[FF_BK_TEXT]             = inpBKTextColor;
   g_factoryDefaults[FF_BK_TEXT_SIZE]        = inpBKTextSize;
   g_factoryDefaults[FF_BK_BOLD]             = inpBKBold;
   g_factoryDefaults[FF_BK_ITALIC]           = inpBKItalic;
   g_factoryDefaults[FF_BK_ALIGN]            = inpBKAlign;
   g_factoryDefaults[FF_BK_VALIGN]           = inpBKVAlign;
   g_factoryDefaults[FF_BK_INFO_SIZE]        = inpBKInfoFontSize;   // P-BK-27

   // [01] CALCULATION / MODE & CORE
   g_useDynamicTradingDay = inpUseDynamicTradingDay;
   g_basePriceThresholdEnabled = inpBasePriceThresholdEnabled;
   g_basePriceThresholdPercent = inpBasePriceThresholdPercent;
   g_maxLevels = inpMaxLevels;
   g_stepCalculationMode = inpStepCalculationMode;

   // [02] BASE PRICE / ANCHOR (custom line + magnet)
   g_customPriceLevelWidth = inpCustomPriceLevelWidth;
   g_customPriceLevelColor = inpCustomPriceLevelColor;
   g_enableMagnet = inpEnableMagnet;
   g_magnetSensitivityPips = inpMagnetSensitivityPips;

   // [03] DISPLAY / VISIBILITY
   g_showLines = inpShowLines;
   g_showTHLevels = inpShowTHLevels;
   g_showTHLabels = inpShowTHLabels;
   g_showTHTargets = inpShowTHTargets;
   g_showPipDistanceLabels = inpShowPipDistanceLabels;
   g_showMidpointLine = inpShowMidpointLine;
   g_showFractalTHs = inpShowFractalTHs;
   g_showStandardTHs = inpShowStandardTHs;
   g_showATRLabels = inpShowATRLabels;
   g_showATRTargets = inpShowATRTargets;
   g_showATRTradeLabels = inpShowATRTradeLabels;
   g_showATRTradeSLLabels = inpShowATRTradeSLLabels;
   g_showATRTradeTPLabels = inpShowATRTradeTPLabels;
   g_atrLabelRowGap = inpATRTradeLabelRowGap;
   g_useLegATR = inpUseLegATR;   // P-LEGATR (seeded HERE, above the #defines — below it this is a no-op self-assign)
   g_thVolNorm = inpTHVolNorm;   // P-TH-VOLNORM (seeded HERE, above the #defines)
   g_zoneBandLink = inpZoneBandLink;   // P-ZB-13 (seeded HERE, above the #defines)
   g_showLiveCountdown = inpShowLiveCountdown;
   g_countdownColor = inpCountdownColor;
   g_countdownFontSize = inpCountdownFontSize;
   g_countdownGapPx = inpCountdownGapPx;

   // [04] STYLE / SS-LS STEP
   g_lsFirst = inpLSFirst;
   g_ssLevelColor = inpSSLevelColor;
   g_ssLevelStyle = inpSSLevelStyle;
   g_ssLevelWidth = inpSSLevelWidth;
   g_lsLevelColor = inpLSLevelColor;
   g_lsLevelStyle = inpLSLevelStyle;
   g_lsLevelWidth = inpLSLevelWidth;

   // [06] STYLE / FACTOR STEP
   g_factorMode = inpFactorMode;
   g_factorDisplayMode = inpFactorDisplayMode;
   g_factorAutoBasis = inpFactorAutoBasis;
   g_factorValue = inpFactorValue;
   g_factorLevelColor = inpFactorLevelColor;
   g_factorLevelStyle = inpFactorLevelStyle;
   g_factorLevelWidth = inpFactorLevelWidth;

   // [05] STYLE / COMBO STEP
   g_comboMode = inpComboMode;
   g_comboPreset = inpComboPreset;
   g_comboComp1TF = inpComboComp1TF;
   g_comboComp1Step = inpComboComp1Step;
   g_comboOp1 = inpComboOp1;
   g_comboComp2Enabled = inpComboComp2Enabled;
   g_comboComp2TF = inpComboComp2TF;
   g_comboComp2Step = inpComboComp2Step;

   // [07] ZONES / MID
   g_showMidZones = inpShowMidZones;
   g_midZoneStyle = inpMidZoneStyle;
   g_midZoneTransparency = inpMidZoneTransparency;
   g_midZoneHeightPercent = inpMidZoneHeightPercent;
   g_midZoneBorderStyle = inpMidZoneBorderStyle;
   g_midZoneBorderWidth = inpMidZoneBorderWidth;
   g_midZoneBorderTransparency = inpMidZoneBorderTransparency;   // P-UI-63

   // [08] LEVEL STYLE / LINES + [09] VISIBILITY / STRUCTURE & TRIGGER
   g_showStructure = inpShowStructure;
   g_showStructureL1 = inpShowStructureL1;
   g_showStructureL2 = inpShowStructureL2;
   g_showStructureL3 = inpShowStructureL3;
   g_showStructureL4 = inpShowStructureL4;
   g_showStructureL5 = inpShowStructureL5;
   g_triggerLevelsEnabled = inpShowTrigger;
   g_triggerTransparency = inpTriggerTransparency;
   g_triggerColor = inpTriggerColor;
   g_triggerStyle = inpTriggerStyle;
   g_triggerWidth = inpTriggerWidth;
   g_triggerLabelColor = inpTriggerLabelColor;
   g_lineWidth = inpLineWidth;
   g_lineStyle = inpLineStyle;
   g_lineColor = inpLineColor;
   g_lineTransparency = inpLineTransparency;
   g_boxBorderWidth = inpBoxBorderWidth;
   g_boxBorderStyle = inpBoxBorderStyle;
   g_boxBorderColor = inpBoxBorderColor;
   g_boxBorderTransparency = 0;
   g_bkTargetR = inpBKTargetR;
   g_bkEntryColor = inpBKEntryColor;
   g_bkStopColor = inpBKStopColor;
   g_bkTargetColor = inpBKTargetColor;
   g_bkShowInfo = ClampSettingInt(inpBKShowInfo, 0, 2);   // P-BK-58: three rungs — box (Auto/Always) or the family's corner
   g_boxFillColor = inpBoxFillColor;
   g_boxFillTransparency = 100;
   g_bkTextColor = inpBKTextColor;
   g_bkTextSize = inpBKTextSize;
   g_bkBold = inpBKBold;
   g_bkItalic = inpBKItalic;
   g_bkAlign = inpBKAlign;
   g_bkVAlign = inpBKVAlign;
   g_bkInfoFontSize = inpBKInfoFontSize;   // P-BK-27

   // [13] ADVANCED / LABEL LAYOUT
   g_thLabelsMarginBottom = inpTHLabelsMarginBottom;
   // P-UI-131: the label grid's own size and pitch — seeded HERE, above the #define
   // block (below it `inpFontSize` already IS the mirror and this is a no-op).
   g_labelFontSize = inpFontSize;
   g_labelRowGap = inpLabelRowGap;
   g_labelFontIdx = LabelFontIdxOf(inpFontName);   // -1 = a name typed in the dialog
   g_labelsMarginTop = inpLabelsMarginTop;
   g_labelsMarginLeft = inpLabelsMarginLeft;
   g_labelColumnGap = inpLabelColumnGap;
   g_sectionGap = inpSectionGap;
   g_maxLabelWidth = inpMaxLabelWidth;

#ifndef BUILD_LITE
    // TH3TOOL-ON (2026-09-19): restored from TH3TOOL-OFF.
    // [14] TH3 TOOL
    g_enableTH3Tool = inpEnableTH3Tool;
    g_th3DrawingMode = inpTH3DrawingMode;
    g_th3BaseStepPercent = inpTH3BaseStepPercent;
    g_th3BaseRangePips = inpTH3BaseRangePips;   // P-TH3-BASE-01 (seeded HERE, above the #defines, like every mirror)
    g_th3Width = inpTH3Width;
    g_th3Style = inpTH3Style;
    g_th3Color = inpTH3Color;
    g_th3PipTextColor = inpTH3PipTextColor;
    g_showTH3Labels = inpShowTH3Labels;
    g_showTH3BaseLabel = inpShowTH3BaseLabel;
    g_showNestedBaseZone = inpShowNestedBaseZone;   // P-TH3-P6e (no FF_/OV_: display-only, like the TH3 inks)
#endif
}

//==============================================================================
// MACRO REDIRECTIONS — every module compiled AFTER this file that reads an
// `inpX` setting actually reads its runtime copy (gX), which the settings
// panels can edit live. Modules compiled BEFORE this file (PropertiesAndInputs
// itself, InputValidator, ...) keep reading the real input variables — exactly
// what validators want.
//==============================================================================
#define inpUseDynamicTradingDay g_useDynamicTradingDay
#define inpBasePriceThresholdEnabled g_basePriceThresholdEnabled
#define inpBasePriceThresholdPercent g_basePriceThresholdPercent
#define inpMaxLevels g_maxLevels
#define inpShowTrigger g_triggerLevelsEnabled
#define inpShowLines g_showLines
#define inpShowTHLevels g_showTHLevels
#define inpShowStructure g_showStructure
#define inpShowStructureL1 g_showStructureL1
#define inpShowStructureL2 g_showStructureL2
#define inpShowStructureL3 g_showStructureL3
#define inpShowStructureL4 g_showStructureL4
#define inpShowStructureL5 g_showStructureL5
#define inpShowMidpointLine g_showMidpointLine
#define inpShowMidZones g_showMidZones
#define inpMidZoneStyle g_midZoneStyle
#define inpMidZoneTransparency g_midZoneTransparency
#define inpMidZoneHeightPercent g_midZoneHeightPercent
#define inpMidZoneBorderStyle g_midZoneBorderStyle
#define inpMidZoneBorderWidth g_midZoneBorderWidth
#define inpMidZoneBorderTransparency g_midZoneBorderTransparency
#define inpZoneEdgeTopColor g_zoneEdgeTopColor
#define inpZoneEdgeBottomColor g_zoneEdgeBottomColor
#define inpZoneEdgeTopTransparency g_zoneEdgeTopTransparency
#define inpZoneEdgeBottomTransparency g_zoneEdgeBottomTransparency
#define inpShowPipDistanceLabels g_showPipDistanceLabels
#define inpTriggerWidth g_triggerWidth
#define inpTriggerStyle g_triggerStyle
#define inpTriggerColor g_triggerColor
#define inpTriggerLabelColor g_triggerLabelColor
#define inpTriggerTransparency g_triggerTransparency
#define inpLineWidth g_lineWidth
#define inpLineStyle g_lineStyle
#define inpLineColor g_lineColor
#define inpLineTransparency g_lineTransparency
#define inpBoxBorderColor g_boxBorderColor
#define inpBoxBorderStyle g_boxBorderStyle
#define inpBoxBorderWidth g_boxBorderWidth
#define inpBKTargetR g_bkTargetR
#define inpBKEntryColor g_bkEntryColor
#define inpBKStopColor g_bkStopColor
#define inpBKTargetColor g_bkTargetColor
#define inpBKShowInfo g_bkShowInfo
#define inpBoxFillColor g_boxFillColor
#define inpBKTextColor g_bkTextColor
#define inpBKTextSize g_bkTextSize
#define inpBKBold g_bkBold
#define inpBKItalic g_bkItalic
#define inpBKAlign g_bkAlign
#define inpBKVAlign g_bkVAlign
#define inpBKInfoFontSize g_bkInfoFontSize
#define inpSSLevelWidth g_ssLevelWidth
#define inpSSLevelStyle g_ssLevelStyle
#define inpSSLevelColor g_ssLevelColor
#define inpLSLevelWidth g_lsLevelWidth
#define inpLSLevelStyle g_lsLevelStyle
#define inpLSLevelColor g_lsLevelColor
#define inpLSFirst g_lsFirst
#define inpStepCalculationMode g_stepCalculationMode
#define inpShowATRLabels g_showATRLabels
#define inpShowATRTargets g_showATRTargets
#define inpShowATRTradeLabels g_showATRTradeLabels
#define inpShowATRTradeSLLabels g_showATRTradeSLLabels
#define inpShowATRTradeTPLabels g_showATRTradeTPLabels
#define inpATRTradeLabelRowGap g_atrLabelRowGap
#define inpUseLegATR g_useLegATR   // P-LEGATR
#define inpATRTradeLabelFontSize g_atrTradeFontSize
#define inpTrexStampGapRows g_trexStampGapRows
#define inpLabelsMarginBottom g_tradeMarginBottom
#define inpFontSize g_labelFontSize           // P-UI-131 — the label grid's own size
#define inpLabelRowGap g_labelRowGap          // P-UI-131 — the shared column pitch
// The font: the panel row is an INDEX (a dropdown), the readers want a STRING. A
// name typed into the dialog has no list slot (index -1) and keeps winning until
// the row is used, which is what makes this a promotion and not a lock-out.
string LabelFontName()
{
   if(g_labelFontIdx < 0 || g_labelFontIdx >= LABEL_FONT_N) return inpFontName;
   return LabelFontNameAt(g_labelFontIdx);
}
#define inpFontName LabelFontName()
#define inpLabelsMarginTop  g_labelsMarginTop
#define inpLabelsMarginLeft g_labelsMarginLeft
#define inpLabelColumnGap   g_labelColumnGap
#define inpSectionGap       g_sectionGap
#define inpMaxLabelWidth    g_maxLabelWidth
#define inpATRTradeTRColor g_atrTradeTRColor
#define inpATRTradeExColor g_atrTradeExColor
#define inpATRTradeHunterColor g_atrTradeHunterColor
#define inpATRTradeRowColor g_atrTradeRowColor
#define inpATRTradeSpreadColor g_atrTradeSpreadColor
#define inpShowLiveCountdown g_showLiveCountdown
#define inpCountdownColor g_countdownColor
#define inpCountdownFontSize g_countdownFontSize
#define inpCountdownGapPx g_countdownGapPx
#define inpShowTHLabels g_showTHLabels
#define inpShowFractalTHs g_showFractalTHs
#define inpShowStandardTHs g_showStandardTHs
#define inpTHVolNorm g_thVolNorm   // P-TH-VOLNORM
#define inpZoneBandLink g_zoneBandLink   // P-ZB-13
#define inpShowTHTargets g_showTHTargets
#define inpTHLabelsMarginBottom g_thLabelsMarginBottom
#define inpEnableTH3Tool g_enableTH3Tool
#define inpTH3DrawingMode g_th3DrawingMode
#define inpTH3BaseStepPercent g_th3BaseStepPercent
#define inpTH3BaseRangePips g_th3BaseRangePips   // P-TH3-BASE-01
#define inpTH3Width g_th3Width
#define inpTH3Style g_th3Style
#define inpTH3Color g_th3Color
#define inpTH3PipTextColor g_th3PipTextColor
#define inpShowTH3Labels g_showTH3Labels
#define inpShowTH3BaseLabel g_showTH3BaseLabel
#define inpShowNestedBaseZone g_showNestedBaseZone   // P-TH3-P6e
#define inpCustomPriceLevelWidth g_customPriceLevelWidth
#define inpCustomPriceLevelColor g_customPriceLevelColor
#define inpEnableMagnet g_enableMagnet
#define inpMagnetSensitivityPips g_magnetSensitivityPips
#define inpFactorMode g_factorMode
#define inpFactorDisplayMode g_factorDisplayMode
#define inpFactorAutoBasis g_factorAutoBasis
#define inpFactorValue g_factorValue
#define inpFactorLevelColor g_factorLevelColor
#define inpFactorLevelStyle g_factorLevelStyle
#define inpFactorLevelWidth g_factorLevelWidth
#define inpComboMode g_comboMode
#define inpComboPreset g_comboPreset
#define inpComboComp1TF g_comboComp1TF
#define inpComboComp1Step g_comboComp1Step
#define inpComboOp1 g_comboOp1
#define inpComboComp2Enabled g_comboComp2Enabled
#define inpComboComp2TF g_comboComp2TF
#define inpComboComp2Step g_comboComp2Step

//==============================================================================
// PERSISTED OVERRIDES — panel edits survive re-attach through chart-scoped
// GlobalVariables (prefix + "OV_"). The prefix is chart/symbol-scoped and is
// configured by the UI (BiotakMenu) via RuntimeSettingsSetPersistPrefix();
// when it is empty (e.g. Lite build, no panels) save/load are no-ops.
//==============================================================================
static string g_settingsGVPrefix = "";

void RuntimeSettingsSetPersistPrefix(const string prefix)
{
   g_settingsGVPrefix = prefix;
}

int ClampSettingInt(const int v, const int lo, const int hi)
{
   if(v < lo) return lo;
   if(v > hi) return hi;
   return v;
}

// ClampSettingDbl: the double sibling of the above. One caller left (PBP,
// the pivot-base override): the bound is named at the caller because the
// panel's slider reads the same number: a slider whose max is past the
// engine's clamp stops responding at the end of its travel.
double ClampSettingDbl(const double v, const double lo, const double hi)
{
   // P-UI-57: NaN passes every range test, so a non-finite value fell through
   // both gates and was returned as-is (a NaN pivot-base override
   // persisted and reloaded). Non-finite clamps to the floor: for the caller
   // (PBP) the floor is 0.0 = OFF, the safe default.
   if(!MathIsValidNumber(v)) return lo;
   if(v < lo) return lo;
   if(v > hi) return hi;
   return v;
}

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

// The single sink for every persisted override. Call order defines the slot.
void RSSetNext(const string name, const double value)
{
   if(s_rsSlot >= RS_SAVE_SLOTS)   // never silently drop a key
   {
      if(!g_gvShadowDry)
      {
         GlobalVariableSet(name, value);
         s_rsDirty = true;
         s_rsWrites++;
         RSNameWriter(name);
      }
      return;
   }
   int i = s_rsSlot++;
   if(s_rsShadowKnown[i] && s_rsShadow[i] == value)   // already on disk
   {
      if(!g_gvShadowDry) s_rsSkipped++;
      return;
   }
   s_rsShadow[i] = value;
   s_rsShadowKnown[i] = true;
   if(!g_gvShadowDry)
   {
      GlobalVariableSet(name, value);
      s_rsDirty = true;
      s_rsWrites++;
      RSNameWriter(name);
   }
}

// Only a pass that really wrote something pays the terminal-wide disk flush.
void RSShadowCommit()
{
   s_rsFlushed = s_rsDirty;   // P-PERF-37: this pass owes a disk copy
   // P-PERF-44 (3): a dry run reports nothing - the REAL pass overwrites this.
   if(!g_gvShadowDry) GVLedgerReport(GV_BLOCK_OVERRIDES, s_rsWrites, s_rsWrites + s_rsSkipped);
   if(!s_rsDirty) return;
   // P-PERF-44 (2): the overrides ASK for the disk copy; GVFlushCommit is this
   // project's only GlobalVariablesFlush and the teardown calls it once.
   GVFlushRequest();
   s_rsDirty = false;
}

// A shadow is only valid while the terminal still holds the values it recorded.
// Anything that DELETES those keys (ClearAllGVs on a UI-version reset or a
// REASON_REMOVE teardown) must invalidate every block's shadow, otherwise the
// guard would compare against values that no longer exist and skip the write
// that puts them back. One shared epoch keeps that correct across files without
// a forward declaration (MQL4 has no clean one, and this source must stay at
// zero warnings).
static int g_gvShadowEpoch = 0;

void GVShadowsInvalidate()
{
   g_gvShadowEpoch++;
   for(int i = 0; i < RS_SAVE_SLOTS; i++) s_rsShadowKnown[i] = false;
}

// P-UI-119 — the mid-zone switch's SAVED state, forgotten on purpose.
//
// This file is the ONE owner of that key's spelling (`p + "ZO"` above, with
// `p = g_settingsGVPrefix + "OV_"`), so the one-time levels-start-off migration
// (EventHandlers, OnInit) asks HERE instead of re-spelling the prefix at a second
// site. Deleting the key — not just overwriting the runtime flag — is what makes
// the new default real: the loader re-applies `OV_*` on EVERY attach, so a stored
// `ZO = 1` would have brought the band back and the user would call that "the
// default did not change". The shadow epoch is bumped with it, or the saver would
// compare against a key that no longer exists and skip writing the new value.
void MidZonesStateForget()
{
   GlobalVariableDel(g_settingsGVPrefix + "OV_ZO");
   GVShadowsInvalidate();
}

// P-PERF-27c: shared change-guard for the OTHER two blocks that persisted their
// state during the same teardown (SaveUIStates, SavePalRecent). Each keeps its
// own shadow array and passes an index; returns true only when the value really
// differs, so the caller can skip BOTH the writes and the disk flush. Three
// flushes used to run back to back on every timeframe switch (one per block) -
// GlobalVariablesFlush serialises the whole terminal table each time.
bool GVSlotChanged(int &blockEpoch, bool &known[], double &shadow[], const int slot, const double value)
{
   if(blockEpoch != g_gvShadowEpoch)   // shadows were invalidated - re-learn
   {
      blockEpoch = g_gvShadowEpoch;
      for(int i = 0; i < ArraySize(known); i++) known[i] = false;
   }
   if(slot < 0 || slot >= ArraySize(shadow)) return true;   // never drop a key
   if(known[slot] && shadow[slot] == value) return false;
   shadow[slot] = value;
   known[slot] = true;
   // P-PERF-44 (1): a dry run RECORDS the value and claims no change, which is
   // exactly what priming needs - the caller must not write anything.
   return !g_gvShadowDry;
}

void RuntimeSettingsSaveOverrides()
{
   if(StringLen(g_settingsGVPrefix) == 0) return;
   RSShadowReset();
   string p = g_settingsGVPrefix + "OV_";
   RSSetNext(p + "ML",  g_maxLevels);
   RSSetNext(p + "TW",  g_triggerWidth);
   RSSetNext(p + "TS",  g_triggerStyle);
   RSSetNext(p + "TC",  g_triggerColor);
   RSSetNext(p + "TL",  g_triggerLabelColor);
   RSSetNext(p + "TLT", g_triggerLabelTransparency);   // P-UI-131j
   RSSetNext(p + "TT",  g_triggerTransparency);
   RSSetNext(p + "LNW", g_lineWidth);
   RSSetNext(p + "LNS", g_lineStyle);
   RSSetNext(p + "LNC", g_lineColor);
   RSSetNext(p + "LNT", g_lineTransparency);
   RSSetNext(p + "BXW", g_boxBorderWidth);
   RSSetNext(p + "BXS", g_boxBorderStyle);
   RSSetNext(p + "BXC", g_boxBorderColor);
   RSSetNext(p + "BXT", g_boxBorderTransparency);
   RSSetNext(p + "BXR", g_bkTargetR);
   RSSetNext(p + "BXE", g_bkEntryColor);
   RSSetNext(p + "BXL", g_bkStopColor);
   RSSetNext(p + "BXG", g_bkTargetColor);
   RSSetNext(p + "BXI", g_bkShowInfo);
   RSSetNext(p + "BXF", g_boxFillColor);
   RSSetNext(p + "BXFT", g_boxFillTransparency);
   RSSetNext(p + "BXTX", g_bkTextColor);
   RSSetNext(p + "BXTS", g_bkTextSize);
   RSSetNext(p + "BXBO", g_bkBold ? 1 : 0);
   RSSetNext(p + "BXIT", g_bkItalic ? 1 : 0);
   RSSetNext(p + "BXAL", g_bkAlign);
   RSSetNext(p + "BXVA", g_bkVAlign);
   RSSetNext(p + "BXIF", g_bkInfoFontSize);   // P-BK-27 (same slot order as the restore)
   RSSetNext(p + "SW",  g_ssLevelWidth);
   RSSetNext(p + "SS",  g_ssLevelStyle);
   RSSetNext(p + "SC",  g_ssLevelColor);
   RSSetNext(p + "SST", g_ssTransparency);
   RSSetNext(p + "LW",  g_lsLevelWidth);
   RSSetNext(p + "LS",  g_lsLevelStyle);
   RSSetNext(p + "LC",  g_lsLevelColor);
   RSSetNext(p + "LST", g_lsTransparency);
   RSSetNext(p + "LF",  g_lsFirst ? 1 : 0);
   RSSetNext(p + "SM",  g_stepCalculationMode);
   RSSetNext(p + "SL",  g_showLines ? 1 : 0);
   RSSetNext(p + "ST",  g_showTHLevels ? 1 : 0);
   RSSetNext(p + "SR",  g_showStructure ? 1 : 0);
   RSSetNext(p + "S1",  g_showStructureL1 ? 1 : 0);
   RSSetNext(p + "S2",  g_showStructureL2 ? 1 : 0);
   RSSetNext(p + "S3",  g_showStructureL3 ? 1 : 0);
   RSSetNext(p + "S4",  g_showStructureL4 ? 1 : 0);
   RSSetNext(p + "S5",  g_showStructureL5 ? 1 : 0);
   RSSetNext(p + "MP",  g_showMidpointLine ? 1 : 0);
   RSSetNext(p + "ZO",  g_showMidZones ? 1 : 0);
   RSSetNext(p + "MZ",  g_midZoneStyle);
   // P-UI-62b: the migration stamp travels WITH the value it protects. The stamp
   // was load-only, so a freshly picked OUTLINED (MZ = 2, saved before any load
   // stamped it) reloaded as retired-HIDDEN: style forced to FILLED and zones
   // turned OFF. Load-before-save keeps the old-HIDDEN migration intact (it runs
   // before any save of this instance can stamp).
   RSSetNext(p + "MZ2", 1.0);
   RSSetNext(p + "ZT",  g_midZoneTransparency);
   RSSetNext(p + "ZH",  g_midZoneHeightPercent);
   RSSetNext(p + "ZL",  g_zoneBandLink ? 1.0 : 0.0);   // P-ZB-13
   RSSetNext(p + "ZOU" + IntegerToString((int)Period()), g_zoneBandUpOff);
   RSSetNext(p + "ZOD" + IntegerToString((int)Period()), g_zoneBandDownOff);
   RSSetNext(p + "ZB",  g_midZoneBorderStyle);
   RSSetNext(p + "ZW",  g_midZoneBorderWidth);
   RSSetNext(p + "ZBT", g_midZoneBorderTransparency);   // P-UI-63
   RSSetNext(p + "ZCT", g_zoneEdgeTopColor);            // P-UI-131h
   RSSetNext(p + "ZCB", g_zoneEdgeBottomColor);
   RSSetNext(p + "ZPT", g_zoneEdgeTopTransparency);
   RSSetNext(p + "ZPB", g_zoneEdgeBottomTransparency);
   RSSetNext(p + "PD",  g_showPipDistanceLabels ? 1 : 0);
   RSSetNext(p + "AL",  g_showATRLabels ? 1 : 0);
   RSSetNext(p + "A1",  g_showATRTargets ? 1 : 0);
   RSSetNext(p + "A2",  g_showATRTradeLabels ? 1 : 0);
   RSSetNext(p + "A3",  g_showATRTradeSLLabels ? 1 : 0);
   RSSetNext(p + "A4",  g_showATRTradeTPLabels ? 1 : 0);
   RSSetNext(p + "AG",  g_atrLabelRowGap);
   RSSetNext(p + "ATS", g_atrTradeFontSize);     // P-UI-70d
   RSSetNext(p + "ASG", g_trexStampGapRows);
   RSSetNext(p + "AMB", g_tradeMarginBottom);
   RSSetNext(p + "ATC", g_atrTradeTRColor);      // P-UI-70d, the card's colours
   RSSetNext(p + "AXC", g_atrTradeExColor);
   RSSetNext(p + "AHC", g_atrTradeHunterColor);
   RSSetNext(p + "ARC", g_atrTradeRowColor);
   RSSetNext(p + "ASC", g_atrTradeSpreadColor);
   RSSetNext(p + "CD",  g_showLiveCountdown ? 1 : 0);
   RSSetNext(p + "CDC", g_countdownColor);
   RSSetNext(p + "CDS", g_countdownFontSize);
   RSSetNext(p + "CDG", g_countdownGapPx);
   RSSetNext(p + "TH",  g_showTHLabels ? 1 : 0);
   RSSetNext(p + "TF",  g_showFractalTHs ? 1 : 0);
   RSSetNext(p + "TS2", g_showStandardTHs ? 1 : 0);
   RSSetNext(p + "TG",  g_showTHTargets ? 1 : 0);
   RSSetNext(p + "TB",  g_thLabelsMarginBottom);
   RSSetNext(p + "E3",  g_enableTH3Tool ? 1 : 0);
   RSSetNext(p + "D3",  g_th3DrawingMode);
   RSSetNext(p + "B3",  g_th3BaseStepPercent);
   RSSetNext(p + "W3",  g_th3Width);
   RSSetNext(p + "Y3",  g_th3Style);
   RSSetNext(p + "C3",  g_th3Color);
   RSSetNext(p + "P3",  g_th3PipTextColor);
    RSSetNext(p + "L3",  g_showTH3Labels ? 1 : 0);
    RSSetNext(p + "L4",  g_showTH3BaseLabel ? 1 : 0);
    RSSetNext(p + "PBP", g_th3BaseRangePips);   // P-TH3-BASE-01 ("R3" regime slot retired P-TH3-STEP-19)
   RSSetNext(p + "CW",  g_customPriceLevelWidth);
   RSSetNext(p + "CC",  g_customPriceLevelColor);
   RSSetNext(p + "CPT", g_customPriceTransparency);
   RSSetNext(p + "MG",  g_enableMagnet ? 1 : 0);
   RSSetNext(p + "MP2", g_magnetSensitivityPips);
   RSSetNext(p + "CPL", g_customPriceLocked ? 1 : 0);   // P-UI-101
   RSSetNext(p + "FM",  g_factorMode);
   RSSetNext(p + "FD",  g_factorDisplayMode);
   RSSetNext(p + "FB",  g_factorAutoBasis);
   RSSetNext(p + "FV",  g_factorValue);
   RSSetNext(p + "FC",  g_factorLevelColor);
   RSSetNext(p + "FCT", g_factorTransparency);
   RSSetNext(p + "FY",  g_factorLevelStyle);
   RSSetNext(p + "FW",  g_factorLevelWidth);
   RSSetNext(p + "CM",  g_comboMode);
   RSSetNext(p + "CP",  g_comboPreset);
   RSSetNext(p + "C1T", g_comboComp1TF);
   RSSetNext(p + "C1S", g_comboComp1Step);
   RSSetNext(p + "CO1", g_comboOp1);
   RSSetNext(p + "C2E", g_comboComp2Enabled ? 1 : 0);
   RSSetNext(p + "C2T", g_comboComp2TF);
   RSSetNext(p + "C2S", g_comboComp2Step);
   RSSetNext(p + "LFS", g_labelFontSize);   // P-UI-131 — the label grid's own
   RSSetNext(p + "LRG", g_labelRowGap);
   RSSetNext(p + "LFI", g_labelFontIdx);    // -1 = the dialog's own typed font
   RSSetNext(p + "LMT", g_labelsMarginTop);
   RSSetNext(p + "LML", g_labelsMarginLeft);
   RSSetNext(p + "LCG", g_labelColumnGap);
   RSSetNext(p + "LSG", g_sectionGap);
   RSSetNext(p + "LMW", g_maxLabelWidth);
   RSSetNext(p + "ALG", g_useLegATR ? 1 : 0);   // P-LEGATR (appended LAST: the shadow is positional, older slots never move)
   RSSetNext(p + "TSH", g_triggerLevelsEnabled ? 1 : 0);   // P-UI-142: the T toggle rides the OV_ mirror home (was RAM + per-chart key only)
   RSSetNext(p + "TVN", g_thVolNorm ? 1 : 0);   // P-TH-VOLNORM (appended LAST: the shadow is positional, older slots never move)
   // P-SESS (appended LAST: the shadow is positional, older slots never move).
   // The slots go last of all: one packed double each (codec in Sessions_Model).
   RSSetNext(p + "SSON", g_sessMaster ? 1 : 0);
   RSSetNext(p + "SSHD", g_sessHistDays);
   RSSetNext(p + "SSFD", g_sessFutDays);
   RSSetNext(p + "SSHL", g_sessHlLines ? 1 : 0);
   RSSetNext(p + "SSLL", g_sessHlLabels ? 1 : 0);
   RSSetNext(p + "SSRT", g_sessRangeText ? 1 : 0);
   RSSetNext(p + "SSPL", g_sessPrior ? 1 : 0);
   RSSetNext(p + "SSOL", g_sessOverlap ? 1 : 0);
   RSSetNext(p + "SSCD", g_sessCountdown ? 1 : 0);
   RSSetNext(p + "SSAL", g_sessAlerts ? 1 : 0);
   RSSetNext(p + "SSFA", g_sessFill); RSSetNext(p + "SSDZ", g_sessDst ? 1 : 0); RSSetNext(p + "SSTV", g_sessTv); RSSetNext(p + "SSTS", g_sessStrip ? 1 : 0); RSSetNext(p + "SSBU", g_sessSrvUtc);   // P-SESS-14/15/18/19/23 (one line: the 1500 ceiling)
   for(int ss = 0; ss < SESS_SLOTS; ss++)
      RSSetNext(p + "SS" + IntegerToString(ss), g_sessSlot[ss]);
   RSShadowCommit();
}

// P-PERF-27b: prime the shadow with what the load pass just read, so the
// teardown save of an unedited session is a no-op instead of ~100 writes and a
// disk flush. Recorded in dry-run: same sink, same order, no terminal calls.
void RuntimeSettingsPrimeOverrideShadow()
{
   if(StringLen(g_settingsGVPrefix) == 0) return;
   GVShadowDryRun(true);
   RuntimeSettingsSaveOverrides();
   GVShadowDryRun(false);
}

void RuntimeSettingsLoadOverrides()
{
   if(StringLen(g_settingsGVPrefix) == 0) return;
   string p = g_settingsGVPrefix + "OV_";
   RuntimeSettingsTargetsForgetOnce(p);   // P-LBL-11: the OFF default must beat a stored OV_A1/OV_TG (owner: Runtime_Save.mqh)
   if(GlobalVariableCheck(p + "ML"))  g_maxLevels = ClampSettingInt((int)GlobalVariableGet(p + "ML"), 1, MAX_SAFE_LEVELS);
   if(GlobalVariableCheck(p + "TW"))  g_triggerWidth = ClampSettingInt((int)GlobalVariableGet(p + "TW"), 1, 5);
   if(GlobalVariableCheck(p + "TS"))  g_triggerStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "TS"), 0, 4);
   if(GlobalVariableCheck(p + "TC"))  g_triggerColor = (color)(int)GlobalVariableGet(p + "TC");
   if(GlobalVariableCheck(p + "TL"))  g_triggerLabelColor = (color)(int)GlobalVariableGet(p + "TL");
   if(GlobalVariableCheck(p + "TLT")) g_triggerLabelTransparency = ClampSettingInt((int)GlobalVariableGet(p + "TLT"), -1, 100);   // P-UI-131j: -1 = AUTO
   if(GlobalVariableCheck(p + "TT"))  g_triggerTransparency = ClampSettingInt((int)GlobalVariableGet(p + "TT"), 0, 100);
   // [08.4] unified lines — upgrade path: charts customized under the old
   // layout (line look stored in TW/TS/TC/TT) carry their look over when the
   // new LNW/LNS/LNC/LNT keys are absent. g_trigger* above already holds the
   // persisted-or-seeded trigger values at this point.
   if(GlobalVariableCheck(p + "LNW")) g_lineWidth = ClampSettingInt((int)GlobalVariableGet(p + "LNW"), 1, 5);
   else if(GlobalVariableCheck(p + "TW")) g_lineWidth = ClampSettingInt((int)GlobalVariableGet(p + "TW"), 1, 5);
   if(GlobalVariableCheck(p + "LNS")) g_lineStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "LNS"), 0, 4);
   else if(GlobalVariableCheck(p + "TS")) g_lineStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "TS"), 0, 4);
   if(GlobalVariableCheck(p + "LNC")) g_lineColor = (color)(int)GlobalVariableGet(p + "LNC");
   else if(GlobalVariableCheck(p + "TC")) g_lineColor = (color)(int)GlobalVariableGet(p + "TC");
   if(GlobalVariableCheck(p + "LNT")) g_lineTransparency = ClampSettingInt((int)GlobalVariableGet(p + "LNT"), 0, 100);
   else if(GlobalVariableCheck(p + "TT")) g_lineTransparency = ClampSettingInt((int)GlobalVariableGet(p + "TT"), 0, 100);
   // [08.5] base box border (new keys — no legacy layout to upgrade from)
   if(GlobalVariableCheck(p + "BXW")) g_boxBorderWidth = ClampSettingInt((int)GlobalVariableGet(p + "BXW"), 1, 5);
   if(GlobalVariableCheck(p + "BXS")) g_boxBorderStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "BXS"), 0, 4);
   if(GlobalVariableCheck(p + "BXC")) g_boxBorderColor = (color)(int)GlobalVariableGet(p + "BXC");
   if(GlobalVariableCheck(p + "BXT")) g_boxBorderTransparency = ClampSettingInt((int)GlobalVariableGet(p + "BXT"), 0, 100);
   if(GlobalVariableCheck(p + "BXR")) g_bkTargetR = ClampSettingInt((int)GlobalVariableGet(p + "BXR"), 1, BK_TP_PLAN_MAX);   // P-BK-50: 1..3 plan legs (a saved 4 clamps in)
   if(GlobalVariableCheck(p + "BXE")) g_bkEntryColor = (color)(int)GlobalVariableGet(p + "BXE");
   if(GlobalVariableCheck(p + "BXL")) g_bkStopColor = (color)(int)GlobalVariableGet(p + "BXL");
   if(GlobalVariableCheck(p + "BXG")) g_bkTargetColor = (color)(int)GlobalVariableGet(p + "BXG");
   if(GlobalVariableCheck(p + "BXI")) g_bkShowInfo = ClampSettingInt((int)GlobalVariableGet(p + "BXI"), 0, 2);   // P-BK-58: the third rung
   if(GlobalVariableCheck(p + "BXF")) g_boxFillColor = (color)(int)GlobalVariableGet(p + "BXF");
   if(GlobalVariableCheck(p + "BXFT")) g_boxFillTransparency = ClampSettingInt((int)GlobalVariableGet(p + "BXFT"), 0, 100);
   if(GlobalVariableCheck(p + "BXTX")) g_bkTextColor = (color)(int)GlobalVariableGet(p + "BXTX");
   if(GlobalVariableCheck(p + "BXTS")) g_bkTextSize = ClampSettingInt((int)GlobalVariableGet(p + "BXTS"), 8, 24);
   if(GlobalVariableCheck(p + "BXBO")) g_bkBold = (GlobalVariableGet(p + "BXBO") > 0.5);
   if(GlobalVariableCheck(p + "BXIT")) g_bkItalic = (GlobalVariableGet(p + "BXIT") > 0.5);
   if(GlobalVariableCheck(p + "BXAL")) g_bkAlign = ClampSettingInt((int)GlobalVariableGet(p + "BXAL"), 0, 2);
   if(GlobalVariableCheck(p + "BXVA")) g_bkVAlign = ClampSettingInt((int)GlobalVariableGet(p + "BXVA"), 0, 2);
   if(GlobalVariableCheck(p + "BXIF")) g_bkInfoFontSize = ClampSettingInt((int)GlobalVariableGet(p + "BXIF"), 0, 24);   // P-BK-27
   if(GlobalVariableCheck(p + "SW"))  g_ssLevelWidth = ClampSettingInt((int)GlobalVariableGet(p + "SW"), 1, 5);
   if(GlobalVariableCheck(p + "SS"))  g_ssLevelStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "SS"), 0, 4);
   if(GlobalVariableCheck(p + "SC"))  g_ssLevelColor = (color)(int)GlobalVariableGet(p + "SC");
   if(GlobalVariableCheck(p + "SST")) g_ssTransparency = ClampSettingInt((int)GlobalVariableGet(p + "SST"), 0, 100);
   if(GlobalVariableCheck(p + "LW"))  g_lsLevelWidth = ClampSettingInt((int)GlobalVariableGet(p + "LW"), 1, 5);
   if(GlobalVariableCheck(p + "LS"))  g_lsLevelStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "LS"), 0, 4);
   if(GlobalVariableCheck(p + "LC"))  g_lsLevelColor = (color)(int)GlobalVariableGet(p + "LC");
   if(GlobalVariableCheck(p + "LST")) g_lsTransparency = ClampSettingInt((int)GlobalVariableGet(p + "LST"), 0, 100);
   if(GlobalVariableCheck(p + "LF"))  g_lsFirst = (GlobalVariableGet(p + "LF") > 0.5);
   if(GlobalVariableCheck(p + "SM"))  g_stepCalculationMode = (ENUM_STEP_CALCULATION_MODE)ClampSettingInt((int)GlobalVariableGet(p + "SM"), 0, 3);
   if(GlobalVariableCheck(p + "SL"))  g_showLines = (GlobalVariableGet(p + "SL") > 0.5);
   if(GlobalVariableCheck(p + "ST"))  g_showTHLevels = (GlobalVariableGet(p + "ST") > 0.5);
   if(GlobalVariableCheck(p + "SR"))  g_showStructure = (GlobalVariableGet(p + "SR") > 0.5);
   if(GlobalVariableCheck(p + "S1"))  g_showStructureL1 = (GlobalVariableGet(p + "S1") > 0.5);
   if(GlobalVariableCheck(p + "S2"))  g_showStructureL2 = (GlobalVariableGet(p + "S2") > 0.5);
   if(GlobalVariableCheck(p + "S3"))  g_showStructureL3 = (GlobalVariableGet(p + "S3") > 0.5);
   if(GlobalVariableCheck(p + "S4"))  g_showStructureL4 = (GlobalVariableGet(p + "S4") > 0.5);
   if(GlobalVariableCheck(p + "S5"))  g_showStructureL5 = (GlobalVariableGet(p + "S5") > 0.5);
   if(GlobalVariableCheck(p + "MP"))  g_showMidpointLine = (GlobalVariableGet(p + "MP") > 0.5);
   if(GlobalVariableCheck(p + "ZO"))  g_showMidZones = (GlobalVariableGet(p + "ZO") > 0.5);
   if(GlobalVariableCheck(p + "MZ"))  g_midZoneStyle = (ENUM_ZONE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "MZ"), 0, 2);
   // P-UI-62: THE ONE-TIME ADOPTION OF THE RETIRED "Hidden" ZONE STYLE.
   //
   // A layout saved before this cycle can carry `MZ = 2`, which used to mean HIDDEN -
   // i.e. "draw no zones", the SAME question the MID ZONES switch (`ZO`) already
   // answers; that duplication is why the slot was retired (see ENUM_ZONE_STYLE). Slot
   // 2 is a real picture again now (OUTLINED), so the old value has to be translated
   // ONCE, into the picture the user actually saw - zones off, style back to FILLED -
   // and then stamped. The stamp is not optional: 2 is a LEGAL choice again, so a user
   // who deliberately picks OUTLINED must never be migrated a second time. It lives
   // under the same key prefix as every other override, so it has the same fate as the
   // value it protects (neither is deleted on Remove - these keys ARE the settings).
   if(GlobalVariableCheck(p + "MZ") && !GlobalVariableCheck(p + "MZ2"))
   {
      if(ClampSettingInt((int)GlobalVariableGet(p + "MZ"), 0, 2) == 2)
      {
         g_midZoneStyle = ZONE_STYLE_BOX_FILLED;
         g_showMidZones  = false;
         // Written out NOW, not left for the next save: otherwise a session that ends
         // without one reloads `MZ = 2` under the stamp and the migrated chart silently
         // flips to OUTLINED. The two keys ARE the migrated state, so they are stored
         // as that state. (The save pass primes its shadow from these very globals a
         // few lines below, so this is not a second writer - it is the same value.)
         GlobalVariableSet(p + "MZ", ZONE_STYLE_BOX_FILLED);
         GlobalVariableSet(p + "ZO", 0.0);
      }
      GlobalVariableSet(p + "MZ2", 1.0);
   }
   if(GlobalVariableCheck(p + "ZT"))  g_midZoneTransparency = ClampSettingInt((int)GlobalVariableGet(p + "ZT"), 0, 100);
   // P-ZB-14b (2026-11-18): 100 % of pattern step P=interval/2 — the bands TILE the
   // ladder (2=structure, 3=leg SS=3P, 4=next structure). 33 % left 67 % gaps and
   // broke the TH/gait tiling. Migrate a saved 33 ONCE and rewrite ZH, or the
   // terminal keeps loading 33 and the fix reads as «sometimes works».
   double zhSaved = GlobalVariableCheck(p + "ZH") ? GlobalVariableGet(p + "ZH") : 100.0;
   if(MathRound(zhSaved) == 33.0) { zhSaved = 100.0; GlobalVariableSet(p + "ZH", 100.0); }
   g_midZoneHeightPercent = ClampSettingInt((int)MathRound(zhSaved), 1, 100);
   // P-ZB-23: LINK ships ON («استپ لینک پیش فرض فعال»); migrate a saved ZL=0 ONCE
   // (stamp ZLM) so an old chart does not override the new default. Later OFF is kept.
   if(!GlobalVariableCheck(p + "ZLM")) { if(GlobalVariableCheck(p + "ZL")) GlobalVariableSet(p + "ZL", 1.0); GlobalVariableSet(p + "ZLM", 1.0); }
   if(GlobalVariableCheck(p + "ZL"))  g_zoneBandLink = (GlobalVariableGet(p + "ZL") > 0.5);   // P-ZB-13
   if(GlobalVariableCheck(p + "ZH2")) GlobalVariableDel(p + "ZH2");   // retired P-ZB-10 stamp
   // P-ZB-06: the two hand-set edges of THIS period. A ratio key (`ZHU`/`ZHD`), a
   // rung key (`ZBL`) or the retired mode (`ZBM`) from an older build is deleted by the
   // sweep below.
   {
      string upKey = p + "ZOU" + IntegerToString((int)Period());
      string dnKey = p + "ZOD" + IntegerToString((int)Period());
      if(GlobalVariableCheck(upKey)) g_zoneBandUpOff = MathMax(0.0, MathMin(1.0e6, GlobalVariableGet(upKey)));
      if(GlobalVariableCheck(dnKey)) g_zoneBandDownOff = MathMax(0.0, MathMin(1.0e6, GlobalVariableGet(dnKey)));
      // P-ZB-15: the band is SYMMETRIC - a legacy per-side save loads as ONE half
      // (the larger), so an old asymmetric shape cannot paint a lopsided band.
      if(g_zoneBandUpOff > 0.0 || g_zoneBandDownOff > 0.0)
      {
         double oneHalf = MathMax(g_zoneBandUpOff, g_zoneBandDownOff);
         g_zoneBandUpOff = oneHalf; g_zoneBandDownOff = oneHalf;
      }
   }
   // P-ZB-06: the SWEEP for the two families this model retired (the ratio pair and
   // the rung key). Nothing reads them any more, so leaving them would be a stale
   // value a later build could mistake for state. Deleting IS the sweep; no build
   // writes them again.
   if(GlobalVariableCheck(p + "ZHU")) GlobalVariableDel(p + "ZHU");
   if(GlobalVariableCheck(p + "ZHD")) GlobalVariableDel(p + "ZHD");
   if(GlobalVariableCheck(p + "ZBL")) GlobalVariableDel(p + "ZBL");
   // P-ZB-07: P-ZB-01's `DRAG STEP` mode is retired - a band edge can no longer write
   // the step (that was what moved the OPPOSITE edge). The key an older build wrote is
   // an orphan: nothing reads it, so it is deleted here with the rest of the family.
   if(GlobalVariableCheck(p + "ZBM")) GlobalVariableDel(p + "ZBM");
   if(GlobalVariableCheck(p + "ZB"))  g_midZoneBorderStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "ZB"), 0, 4);
   if(GlobalVariableCheck(p + "ZW"))  g_midZoneBorderWidth = ClampSettingInt((int)GlobalVariableGet(p + "ZW"), 1, 5);
   // P-UI-63: absent key = the edge follows the band's value (the pre-split look), because
   // BOTH defaults are 50. There is no migration to write: the fallback IS the old look.
   if(GlobalVariableCheck(p + "ZBT")) g_midZoneBorderTransparency = ClampSettingInt((int)GlobalVariableGet(p + "ZBT"), 0, 100);
   // P-UI-131h: absent key = AUTO (clrNONE / -1), which IS the pre-override look - so
   // there is no migration to write and an older instance loads exactly as it shipped.
   if(GlobalVariableCheck(p + "ZCT")) g_zoneEdgeTopColor    = (color)(int)GlobalVariableGet(p + "ZCT");
   if(GlobalVariableCheck(p + "ZCB")) g_zoneEdgeBottomColor = (color)(int)GlobalVariableGet(p + "ZCB");
   if(GlobalVariableCheck(p + "ZPT")) g_zoneEdgeTopTransparency    = ClampSettingInt((int)GlobalVariableGet(p + "ZPT"), -1, 100);
   if(GlobalVariableCheck(p + "ZPB")) g_zoneEdgeBottomTransparency = ClampSettingInt((int)GlobalVariableGet(p + "ZPB"), -1, 100);
   if(GlobalVariableCheck(p + "PD"))  g_showPipDistanceLabels = (GlobalVariableGet(p + "PD") > 0.5);
   if(GlobalVariableCheck(p + "AL"))  g_showATRLabels = (GlobalVariableGet(p + "AL") > 0.5);
   if(GlobalVariableCheck(p + "A1"))  g_showATRTargets = (GlobalVariableGet(p + "A1") > 0.5);
   if(GlobalVariableCheck(p + "A2"))  g_showATRTradeLabels = (GlobalVariableGet(p + "A2") > 0.5);
   if(GlobalVariableCheck(p + "A3"))  g_showATRTradeSLLabels = (GlobalVariableGet(p + "A3") > 0.5);
   if(GlobalVariableCheck(p + "A4"))  g_showATRTradeTPLabels = (GlobalVariableGet(p + "A4") > 0.5);
   // P-UI-70c: the range IS the card's clamp (TREX_CARD_MAX_ROW_GAP), not a
   // literal — `AG` was clamped to 1..60 while the owner accepted 0..60, so a
   // stored 0 (a tight card) was silently lifted to 1 on every reload.
   if(GlobalVariableCheck(p + "AG"))  g_atrLabelRowGap = ClampSettingInt((int)GlobalVariableGet(p + "AG"), 0, TREX_CARD_MAX_ROW_GAP);
   if(GlobalVariableCheck(p + "ATS")) g_atrTradeFontSize = ClampSettingInt((int)GlobalVariableGet(p + "ATS"), 0, 24);          // P-UI-70d
   if(GlobalVariableCheck(p + "ASG")) g_trexStampGapRows = ClampSettingInt((int)GlobalVariableGet(p + "ASG"), 0, TREX_CARD_MAX_GAP_ROWS);
   if(GlobalVariableCheck(p + "AMB")) g_tradeMarginBottom = ClampSettingInt((int)GlobalVariableGet(p + "AMB"), 0, TREX_CARD_MAX_MARGIN_BOTTOM);
   if(GlobalVariableCheck(p + "ATC")) g_atrTradeTRColor = (color)(int)GlobalVariableGet(p + "ATC");        // P-UI-70d
   if(GlobalVariableCheck(p + "AXC")) g_atrTradeExColor = (color)(int)GlobalVariableGet(p + "AXC");
   if(GlobalVariableCheck(p + "AHC")) g_atrTradeHunterColor = (color)(int)GlobalVariableGet(p + "AHC");
   if(GlobalVariableCheck(p + "ARC")) g_atrTradeRowColor = (color)(int)GlobalVariableGet(p + "ARC");
   if(GlobalVariableCheck(p + "ASC")) g_atrTradeSpreadColor = (color)(int)GlobalVariableGet(p + "ASC");
   // [03] live countdown tag — new keys, no legacy layout to upgrade from
   if(GlobalVariableCheck(p + "CD"))  g_showLiveCountdown = (GlobalVariableGet(p + "CD") > 0.5);
   if(GlobalVariableCheck(p + "CDC")) g_countdownColor = (color)(int)GlobalVariableGet(p + "CDC");
   //--- P-BUILD-10 (2026-09-29) — A STORED COLOUR MUST BE A COLOUR, AND THE CARD'S
   //--- OWN FACTORY INK IS THE FALLBACK. The five card inks and the countdown colour
   //--- are read straight out of the GV file with no test: a `color` is UNSIGNED here,
   //--- so the `(color)(int)...` cast keeps -1 (clrNONE) and every widened junk value
   //--- as a legitimate-looking number, and MT4 paints a label it cannot read in the
   //--- terminal's own text grey — measured in the user's own screenshot: the `TR`
   //--- half of the wordmark went grey-blue while `ex` stayed red, i.e. the ink was
   //--- not the caller's. The user's order for this surface is explicit (2026-09-29:
   //--- «رنگ اصلی tr ابی پررنگ باید باشه»), so the rejection lands on the SHIPPED
   //--- default — clrBlue for `TR` — and never on a blend or the chart's own colour.
   //--- Scope: exactly the six inks the report touches (the card's five + the
   //--- countdown); the zone/TH3 colours keep their own paths untouched.
   //--- Cost: six compares on a path that runs once, at init.
   if(!BioColorIsValid(g_atrTradeTRColor))     g_atrTradeTRColor = clrBlue;       // the bold blue `TR`
   if(!BioColorIsValid(g_atrTradeExColor))     g_atrTradeExColor = clrRed;
   if(!BioColorIsValid(g_atrTradeHunterColor)) g_atrTradeHunterColor = clrRed;
   if(!BioColorIsValid(g_atrTradeRowColor))    g_atrTradeRowColor = clrBlue;
   if(!BioColorIsValid(g_atrTradeSpreadColor)) g_atrTradeSpreadColor = clrBlack;
   if(!BioColorIsValid(g_countdownColor))      g_countdownColor = clrRed;
   if(GlobalVariableCheck(p + "CDS")) g_countdownFontSize = ClampSettingInt((int)GlobalVariableGet(p + "CDS"), 0, 24);
   if(GlobalVariableCheck(p + "CDG")) g_countdownGapPx = ClampSettingInt((int)GlobalVariableGet(p + "CDG"), 0, 40);
   if(GlobalVariableCheck(p + "TH"))  g_showTHLabels = (GlobalVariableGet(p + "TH") > 0.5);
   if(GlobalVariableCheck(p + "TF"))  g_showFractalTHs = (GlobalVariableGet(p + "TF") > 0.5);
   if(GlobalVariableCheck(p + "TS2")) g_showStandardTHs = (GlobalVariableGet(p + "TS2") > 0.5);
   if(GlobalVariableCheck(p + "TG"))  g_showTHTargets = (GlobalVariableGet(p + "TG") > 0.5);
   if(GlobalVariableCheck(p + "TB"))  g_thLabelsMarginBottom = ClampSettingInt((int)GlobalVariableGet(p + "TB"), 10, 200);
   // P-TH-01 retired 2026-10-08: the knob is gone, so its old spelling is
   // swept instead of read — an orphan `TPC` must not outlive the setting.
   if(GlobalVariableCheck(p + "TPC")) GlobalVariableDel(p + "TPC");
   if(GlobalVariableCheck(p + "E3"))  g_enableTH3Tool = (GlobalVariableGet(p + "E3") > 0.5);
   if(GlobalVariableCheck(p + "D3"))  g_th3DrawingMode = (ENUM_TH3_DRAWING_MODE)ClampSettingInt((int)GlobalVariableGet(p + "D3"), 0, 2);
   if(GlobalVariableCheck(p + "B3"))  g_th3BaseStepPercent = MathMax(0.5, GlobalVariableGet(p + "B3"));
   if(GlobalVariableCheck(p + "W3"))  g_th3Width = ClampSettingInt((int)GlobalVariableGet(p + "W3"), 1, 5);
   if(GlobalVariableCheck(p + "Y3"))  g_th3Style = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "Y3"), 0, 4);
   if(GlobalVariableCheck(p + "C3"))  g_th3Color = (color)(int)GlobalVariableGet(p + "C3");
   if(GlobalVariableCheck(p + "P3"))  g_th3PipTextColor = (color)(int)GlobalVariableGet(p + "P3");
    if(GlobalVariableCheck(p + "L3"))  g_showTH3Labels = (GlobalVariableGet(p + "L3") > 0.5);
    if(GlobalVariableCheck(p + "L4"))  g_showTH3BaseLabel = (GlobalVariableGet(p + "L4") > 0.5);
    // P-TH3-PB-MAN: 0 = OFF (the pattern TF's own ATR); the panel slider and the
    // dialog input share this bound, so a stored value is always reproducible.
    if(GlobalVariableCheck(p + "PBP")) g_th3BaseRangePips = ClampSettingDbl(GlobalVariableGet(p + "PBP"), 0.0, 2000.0);   // P-TH3-BASE-01 ("R3" regime slot retired P-TH3-STEP-19)
   if(GlobalVariableCheck(p + "CW"))  g_customPriceLevelWidth = ClampSettingInt((int)GlobalVariableGet(p + "CW"), 1, 5);
   if(GlobalVariableCheck(p + "CC"))  g_customPriceLevelColor = (color)(int)GlobalVariableGet(p + "CC");
   if(GlobalVariableCheck(p + "CPT")) g_customPriceTransparency = ClampSettingInt((int)GlobalVariableGet(p + "CPT"), 0, 100);
   if(GlobalVariableCheck(p + "MG"))  g_enableMagnet = (GlobalVariableGet(p + "MG") > 0.5);
   if(GlobalVariableCheck(p + "MP2")) g_magnetSensitivityPips = ClampSettingInt((int)GlobalVariableGet(p + "MP2"), 0, 100);
   if(GlobalVariableCheck(p + "CPL")) g_customPriceLocked = (GlobalVariableGet(p + "CPL") > 0.5);   // P-UI-101
   if(GlobalVariableCheck(p + "FM"))  g_factorMode = (ENUM_FACTOR_MODE)ClampSettingInt((int)GlobalVariableGet(p + "FM"), 0, 1);
   if(GlobalVariableCheck(p + "FD"))  g_factorDisplayMode = (ENUM_FACTOR_DISPLAY_MODE)ClampSettingInt((int)GlobalVariableGet(p + "FD"), 0, 1);
   if(GlobalVariableCheck(p + "FB"))  g_factorAutoBasis = (ENUM_FACTOR_AUTO_BASIS)ClampSettingInt((int)GlobalVariableGet(p + "FB"), 0, 7);
   if(GlobalVariableCheck(p + "FV"))  g_factorValue = MathMax(0.0, GlobalVariableGet(p + "FV"));
   if(GlobalVariableCheck(p + "FC"))  g_factorLevelColor = (color)(int)GlobalVariableGet(p + "FC");
   if(GlobalVariableCheck(p + "FCT")) g_factorTransparency = ClampSettingInt((int)GlobalVariableGet(p + "FCT"), 0, 100);
   if(GlobalVariableCheck(p + "FY"))  g_factorLevelStyle = (ENUM_LINE_STYLE)ClampSettingInt((int)GlobalVariableGet(p + "FY"), 0, 4);
   if(GlobalVariableCheck(p + "FW"))  g_factorLevelWidth = ClampSettingInt((int)GlobalVariableGet(p + "FW"), 1, 5);
   if(GlobalVariableCheck(p + "CM"))  g_comboMode = (ENUM_COMBO_MODE)ClampSettingInt((int)GlobalVariableGet(p + "CM"), 0, 1);
    if(GlobalVariableCheck(p + "CP"))  g_comboPreset = (ENUM_COMBO_PRESET)ClampSettingInt((int)GlobalVariableGet(p + "CP"), 0, 8);
    if(GlobalVariableCheck(p + "C1T")) g_comboComp1TF = (ENUM_COMBO_TIMEFRAME_TYPE)ClampSettingInt((int)GlobalVariableGet(p + "C1T"), 0, 3);
    if(GlobalVariableCheck(p + "C1S")) g_comboComp1Step = (ENUM_COMBO_STEP_TYPE)ClampSettingInt((int)GlobalVariableGet(p + "C1S"), 0, 4);
   if(GlobalVariableCheck(p + "CO1")) g_comboOp1 = (ENUM_COMBO_OPERATION)ClampSettingInt((int)GlobalVariableGet(p + "CO1"), 0, 6);
   if(GlobalVariableCheck(p + "C2E")) g_comboComp2Enabled = (GlobalVariableGet(p + "C2E") > 0.5);
   if(GlobalVariableCheck(p + "C2T")) g_comboComp2TF = (ENUM_COMBO_TIMEFRAME_TYPE)ClampSettingInt((int)GlobalVariableGet(p + "C2T"), 0, 3);
    if(GlobalVariableCheck(p + "C2S")) g_comboComp2Step = (ENUM_COMBO_STEP_TYPE)ClampSettingInt((int)GlobalVariableGet(p + "C2S"), 0, 4);
   // P-UI-131: the label grid's own two knobs. Each bound is the SAME number the
   // panel row's slider reads, so a saved value is one the control can reproduce.
   if(GlobalVariableCheck(p + "LFS")) g_labelFontSize = ClampSettingInt((int)GlobalVariableGet(p + "LFS"), 4, 24);
   if(GlobalVariableCheck(p + "LRG")) g_labelRowGap = ClampSettingInt((int)GlobalVariableGet(p + "LRG"), 0, TREX_CARD_MAX_ROW_GAP);
   if(GlobalVariableCheck(p + "LFI")) g_labelFontIdx = ClampSettingInt((int)GlobalVariableGet(p + "LFI"), -1, LABEL_FONT_N - 1);
   if(GlobalVariableCheck(p + "LMT")) g_labelsMarginTop = ClampSettingInt((int)GlobalVariableGet(p + "LMT"), 0, 200);
   if(GlobalVariableCheck(p + "LML")) g_labelsMarginLeft = ClampSettingInt((int)GlobalVariableGet(p + "LML"), 0, 300);
   if(GlobalVariableCheck(p + "LCG")) g_labelColumnGap = ClampSettingInt((int)GlobalVariableGet(p + "LCG"), 0, 200);
   if(GlobalVariableCheck(p + "LSG")) g_sectionGap = ClampSettingInt((int)GlobalVariableGet(p + "LSG"), 0, 200);
   if(GlobalVariableCheck(p + "LMW")) g_maxLabelWidth = ClampSettingInt((int)GlobalVariableGet(p + "LMW"), 50, 600);
   if(GlobalVariableCheck(p + "ALG")) g_useLegATR = (GlobalVariableGet(p + "ALG") > 0.5);   // P-LEGATR (absent key = OFF, the shipped look)
   if(GlobalVariableCheck(p + "TSH")) g_triggerLevelsEnabled = (GlobalVariableGet(p + "TSH") > 0.5);   // P-UI-142: the T toggle's durable layer (per-chart key wins at restore)
    if(GlobalVariableCheck(p + "TVN")) g_thVolNorm = (GlobalVariableGet(p + "TVN") > 0.5);   // P-TH-VOLNORM (absent key = OFF, the shipped look)
    // P-SESS — read beside the save block; an absent key IS the shipped
    // default (master off: an untouched chart shows nothing new).
    if(GlobalVariableCheck(p + "SSON")) g_sessMaster = (GlobalVariableGet(p + "SSON") > 0.5);
    if(GlobalVariableCheck(p + "SSHD")) g_sessHistDays = ClampSettingInt((int)GlobalVariableGet(p + "SSHD"), 0, SESS_HIST_MAX);
    if(GlobalVariableCheck(p + "SSFD")) g_sessFutDays  = ClampSettingInt((int)GlobalVariableGet(p + "SSFD"), 0, SESS_FUT_MAX);
    if(GlobalVariableCheck(p + "SSHL")) g_sessHlLines  = (GlobalVariableGet(p + "SSHL") > 0.5);
    if(GlobalVariableCheck(p + "SSLL")) g_sessHlLabels = (GlobalVariableGet(p + "SSLL") > 0.5);
    if(GlobalVariableCheck(p + "SSRT")) g_sessRangeText = (GlobalVariableGet(p + "SSRT") > 0.5);
    if(GlobalVariableCheck(p + "SSPL")) g_sessPrior    = (GlobalVariableGet(p + "SSPL") > 0.5);
    if(GlobalVariableCheck(p + "SSOL")) g_sessOverlap  = (GlobalVariableGet(p + "SSOL") > 0.5);
    if(GlobalVariableCheck(p + "SSCD")) g_sessCountdown = (GlobalVariableGet(p + "SSCD") > 0.5);
    if(GlobalVariableCheck(p + "SSAL")) g_sessAlerts   = (GlobalVariableGet(p + "SSAL") > 0.5);
    if(GlobalVariableCheck(p + "SSFA")) g_sessFill  = ClampSettingInt((int)GlobalVariableGet(p + "SSFA"), 0, SESS_FILL_MAX); if(GlobalVariableCheck(p + "SSDZ")) g_sessDst = (GlobalVariableGet(p + "SSDZ") > 0.5); if(GlobalVariableCheck(p + "SSTV")) g_sessTv = ClampSettingInt((int)GlobalVariableGet(p + "SSTV"), 0, 5); if(GlobalVariableCheck(p + "SSTS")) g_sessStrip = (GlobalVariableGet(p + "SSTS") > 0.5); if(GlobalVariableCheck(p + "SSBU")) g_sessSrvUtc = ClampSettingInt((int)GlobalVariableGet(p + "SSBU"), -13, 14);   // P-SESS-14/15/18/19/23
    for(int ss = 0; ss < SESS_SLOTS; ss++)
       if(GlobalVariableCheck(p + "SS" + IntegerToString(ss)))
          g_sessSlot[ss] = GlobalVariableGet(p + "SS" + IntegerToString(ss));
    // P-PERF-27b: what was just read is what we would write back, so record it as
   // "already on disk" and stop the teardown from re-writing it.
   RuntimeSettingsPrimeOverrideShadow();
}

//--- THE THROTTLED SAVER IS NOT HERE. P-SESS-36 split it out to Runtime_Save.mqh
//--- (the throttle + the owe it raises + the drain that spends it) and this file
//--- kept a byte-identical second copy, so the build died on error 165
//--- («already defined and has body») at Runtime_Save.mqh:34 — measured on
//--- 2026-10-31, both entries, 1 error. ONE OWNER: the copy is deleted, not
//--- commented out, and every caller (15 sites) resolves to Runtime_Save.mqh.

//==============================================================================
// P-UI-131m: THE TRIGGER COLOUR IS A BASE, NOT AN EFFECTIVE COLOUR. The
// fade is card 0's own TRANSPARENCY row and is applied ONCE, at paint, by
// the pipeline (`PipelineBandBaseColor` / `PipelineBandTransparency`). The
// getter that used to live here pre-faded the colour, which is why the card's
// COLOR row could not reach the chart — deleted with the second blend.

#endif // RUNTIME_A_MQH
