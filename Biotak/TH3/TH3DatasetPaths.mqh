//+------------------------------------------------------------------+
//| TH3/TH3DatasetPaths.mqh                                          |
//| P-TH3-REC — THE DATASET TREE, BY OWNER.                          |
//|                                                                  |
//| The recorder's paths are BEHAVIOUR, not text: a reader looking in |
//| MQL4\Files\TH3_Dataset must find a sample where the spec says.    |
//| This file is the ONE home for those paths so the recorder and the |
//| harness cannot disagree about where a sample lands. It is PURE:   |
//| string/datetime in, string out — no chart reads and no objects —  |
//| which is also what makes it harness-safe (P-BUILD-02:             |
//| Biotak_TH3_Test.mq4 cannot include the recorder itself, because    |
//| that pulls TH3Pivots_A/TH3Tool_A and the whole chart chain with  |
//| it).                                                             |
//|                                                                  |
//| MQL4 has no mkdir; the terminal's own FolderCreate is the only    |
//| way and it takes a path RELATIVE to MQL4\Files. It is idempotent  |
//| and returns 0 when the folder already exists, so these calls are |
//| safe on every press. A refusal is NOT fatal: the recorder then    |
//| falls back to the flat Screenshots/Logs pair and still records    |
//| the sample rather than losing it.                                |
//|                                                                  |
//| P-TH3-DB (2026-10-05) — ONE FOLDER PER SAMPLE, AND A DATABASE   |
//| THAT CAN BE READ WITHOUT OPENING A CHART. The flat pair put 20   |
//| shots in one folder and 20 TXT in another, so a reader had to    |
//| join Sample_015.txt with Sample_015_EURUSD_M5.png by NAME and    |
//| then read the numbers out of prose to compare them. Now every     |
//| sample owns a folder named <date>-<clock>_<SYMBOL>_<TF>_S<NNN>  |
//| [_<pattern>] holding its TXT, its PNG and its own one-row CSV,    |
//| and the global index TH3_Dataset/Dataset.csv holds one row per   |
//| sample with the date, the symbol, the timeframe, the pattern and |
//| the formula's answer beside the market's. The folder NAME is     |
//| derived from the capture stamp, so the tree sorts by time without |
//| a database, and the same rule is pinned by the harness.          |
//+------------------------------------------------------------------+
#ifndef TH3_DATASET_PATHS_MQH
#define TH3_DATASET_PATHS_MQH
#property strict

#define TH3_DATASET_DIR      "TH3_Dataset"
#define TH3_DATASET_SAMPLES  "TH3_Dataset/Samples"     // one folder per sample
#define TH3_DATASET_SHOTS    "TH3_Dataset/Screenshots"  // flat fallback only
#define TH3_DATASET_LOGS     "TH3_Dataset/Logs"         // flat fallback only
#define TH3_DATASET_DB_NAME  "Dataset.csv"
#define TH3_RECORDER_MAX     100

//+------------------------------------------------------------------+
//| The tree, and whether it took. `dirsOk` is the recorder's only   |
//| answer to "did the folders appear" — it is passed by reference so|
//| the caller can name the mode in its own output (the TXT says which|
//| path mode wrote it, so a flat fallback is never mistaken for the |
//| tree).                                                          |
//+------------------------------------------------------------------+
void TH3RecorderEnsureDirs(bool &dirsOk)
{
   // FolderCreate answers bool (true = created OR already there): a `< 0`
   // test on it is dead (warning 65) and `!FolderCreate` would call an
   // existing tree a failure and reroute everything flat. Unconditional —
   // exactly what the old code always did.
   FolderCreate(TH3_DATASET_SAMPLES);
   FolderCreate(TH3_DATASET_SHOTS);
   FolderCreate(TH3_DATASET_LOGS);
   FolderCreate(TH3_DATASET_DIR);
   dirsOk = true;
}

//+------------------------------------------------------------------+
//| One joiner, so the tree prefix and the fallback are the SAME rule |
//| on both sides. Pure: string in, string out.                     |
//+------------------------------------------------------------------+
string TH3RecorderPath(const string dir, const string leaf, const bool dirsOk)
{
   return dirsOk ? (dir + "/" + leaf) : leaf;
}

//+------------------------------------------------------------------+
//| P-TH3-DB — A FOLDER NAME IS A FILENAME, SO IT IS SANITISED.     |
//| The symbol, the timeframe and the pattern name all end up on    |
//| disk, and the pattern name is a free string the renderer built.  |
//| Windows forbids \ / : * ? " < > | in a folder name, and a name  |
//| with a space in it is awkward in git; every other character      |
//| becomes '_' and the result is capped, so a pathological pattern |
//| name cannot produce a path longer than the terminal tolerates.   |
//| Pure: string in, string out, no chart, no files.                 |
//+------------------------------------------------------------------+
string TH3SafeName(const string raw, const int maxLen)
{
   string s = raw;
   for(int i = 0; i < StringLen(s); i++)
   {
      ushort c = StringGetCharacter(s, i);
      bool keep = ((c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') ||
                   (c >= 'a' && c <= 'z') || c == '_' || c == '-');
      if(!keep) StringSetCharacter(s, i, '_');   // in place: it returns success, not the string
   }
   if(maxLen > 0 && StringLen(s) > maxLen) s = StringSubstr(s, 0, maxLen);
   return s;
}

//+------------------------------------------------------------------+
//| P-TH3-DB — THE DASHBOARD AND THE DATABASE SORT LIKE FOLDERS.     |
//| "20261005-1743_EURUSD_M5_S015_ABCD_Pattern_7040265" sorts by     |
//| capture time, then symbol, then timeframe, then the counter, and |
//| every piece of that is a fact already in the sample — the date   |
//| and clock come from the capture stamp, not from a filesystem     |
//| mtime that a copy would rewrite. Pure.                           |
//+------------------------------------------------------------------+
string TH3SampleStamp(const datetime when)
{
   //--- NOT TimeToString(when, TIME_DATE): this build resolves that two-argument
   //--- form as a symbol, not the builtin (compile error 137), and a folder name
   //--- has to be locale-free anyway - a German or Persian terminal would spell
   //--- the same capture differently. So the stamp is formatted from the integer
   //--- parts, which is pure, exact, and identical on every machine.
   return StringFormat("%04d%02d%02d-%02d%02d",
                       TimeYear(when), TimeMonth(when), TimeDay(when),
                       TimeHour(when), TimeMinute(when));
}

//+------------------------------------------------------------------+
//| The same stamp split for the database: the day, and the clock.   |
//| The dashboard groups by these, so they must be plain text a     |
//| spreadsheet sorts - not "2026.10.05 17:43" in one field.        |
//+------------------------------------------------------------------+
string TH3SampleDate(const datetime when)
{
   return StringFormat("%04d.%02d.%02d", TimeYear(when), TimeMonth(when), TimeDay(when));
}

string TH3SampleClock(const datetime when)
{
   return StringFormat("%02d:%02d", TimeHour(when), TimeMinute(when));
}

string TH3SampleFolderName(const datetime when, const string sym, const string tf,
                           const int idx, const string pattern)
{
   string name = TH3SampleStamp(when) + "_" + TH3SafeName(sym, 12) + "_"
               + TH3SafeName(tf, 6) + "_" + StringFormat("S%03d", idx);
   string p = TH3SafeName(pattern, 20);
   if(p != "") name += "_" + p;
   return name;
}

//+------------------------------------------------------------------+
//| The sample's own folder, relative to MQL4\Files.                 |
//+------------------------------------------------------------------+
string TH3SampleFolder(const datetime when, const string sym, const string tf,
                       const int idx, const string pattern)
{
   return TH3_DATASET_SAMPLES + "/" + TH3SampleFolderName(when, sym, tf, idx, pattern);
}

//+------------------------------------------------------------------+
//| P-TH3-DB — A CSV FIELD CANNOT CARRY A COMMA. The pattern name is |
//| free text; MQL4's CSV writer does not quote it, so one pattern   |
//| containing ',' would silently shift every later column. Pure.    |
//+------------------------------------------------------------------+
string TH3CsvField(const string raw)
{
   string s = raw;                    // StringReplace edits in place and returns the COUNT, not the string
   StringReplace(s, ",", " ");
   StringReplace(s, "\n", " ");
   StringReplace(s, "\r", " ");
   StringReplace(s, "\"", "'");
   return s;
}

//+------------------------------------------------------------------+
//| P-TH3-CSVLINE (2026-11-14) — ONE ROW IS ONE LINE.                |
//| MEASURED on the live dataset (2026-11-14): the recorder wrote    |
//| the header and the row with `FileWriteArray(..., FILE_CSV)`, and |
//| MT4 wrote ONE FIELD PER LINE — the terminal's Dataset.csv held   |
//| 68 lines (34 header + 34 row) and each sample.csv the same.      |
//| `tools/th3-dataset-sync.js` reads a row with split(',') and asks  |
//| for TH3_DATASET_COLS cells, so it rejected every sample ("has 1  |
//| columns, expected 34") and the repo index stayed header-only.    |
//| This joiner is the writer half: the row and the header both go   |
//| through it, so the two cannot be formatted differently.          |
//+------------------------------------------------------------------+
string TH3CsvLine(const string &cells[])
{
   string line = "";
   int n = ArraySize(cells);
   for(int i = 0; i < n; i++)
   {
      if(i > 0) line += ",";
      line += cells[i];
   }
   return line;
}

//+------------------------------------------------------------------+
//| P-TH3-DB — THE DATABASE'S COLUMNS, ONCE.                         |
//| The global Dataset.csv and every per-sample sample.csv are       |
//| written from THIS list, so a reader can join the two without     |
//| guessing. Pure, and pinned by the harness: the column COUNT and  |
//| the first names are behaviour (a tool reads them by name), and a |
//| silent change would empty a dashboard instead of breaking it.    |
//|                                                                  |
//| Ordered so the file reads by eye: who and when, what was drawn,  |
//| what the formula answered, what the market did, where the files  |
//| are.                                                             |
//+------------------------------------------------------------------+
// P-TH3-REC-07 (2026-11-15): 34 -> 44. A sample is only useful to a fit if it
// carries the FORMULA'S OWN INPUTS. The 34-column row carried the answer and the
// market's reaction, but neither the base the leg left, nor the collision ATR,
// nor the leg's bar count / efficiency — the exact features a model needs were
// the ones missing, so every fit had to guess them. The label was worse: it was
// read off the LADDER (TH3HitPivotMeasure takes baseUnit), so two samples of one
// D written with different steps recorded two different "actual turns"
// (measured 2026-11-15: 3889.54 vs 3893.45 on the SAME D). R_Turn_Pips is the
// same 38.2% definition the offline exporter uses, and takes no step at all.
// Appended last: every index already pinned and every tool reading by position
// stays where it was.
#define TH3_DATASET_COLS 45

void TH3DatasetHeader(string &cols[])
{
   ArrayResize(cols, TH3_DATASET_COLS);
   cols[0]  = "Sample_ID";
   cols[1]  = "Capture_Date";       // yyyy.MM.dd — the day the press happened
   cols[2]  = "Capture_Clock";      // HH:mm
   cols[3]  = "Capture_Stamp";      // yyyyMMdd-HHmm — the folder's own prefix
   cols[4]  = "Symbol";
   cols[5]  = "TF";
   cols[6]  = "Owner_TF";
   cols[7]  = "Pattern";
   cols[8]  = "Direction";          // down | up
   //--- P-TH3-REC-11 (2026-11-15): THE MODEL IS A -> B, ONE LEG. The pattern
   //--- struct keeps four points for compatibility, but the trader's read is two:
   //--- the leg's start (A) and the collision (B). The column NAMES follow the
   //--- model, so a reader never has to translate "D means B" in their head.
   cols[9]  = "B_Time";            // the collision bar (was D_Time)
   cols[10] = "B_Price";           // the collision price (was D_Price)
   cols[11] = "Digits";
   cols[12] = "Pip_Size";
   cols[13] = "Mother_Pips";        // P-TH3-BASE-01: the typed BASE range, in pips (1:1)
   cols[14] = "Leg_AB";
   cols[15] = "Leg_BC";
   cols[16] = "Leg_CD";
   cols[17] = "Ratio_BC_AB";
   cols[18] = "Ratio_CD_BC";
   cols[19] = "K";
   cols[20] = "Step_Mother";        // P-TH3-BASE-01: the base COMPONENT (TH3StepBaseComponent), not a /3 of it
   cols[21] = "Step_Pattern";
   cols[22] = "Step_Pips";
   cols[23] = "Target_1";
   cols[24] = "Target_3";
   cols[25] = "Target_5";
   cols[26] = "Target_7";
   cols[27] = "Actual_Turn";
   cols[28] = "Error_Pips";
   cols[29] = "Rungs_Hit";
   cols[30] = "Folder";
   cols[31] = "Log_File";
   cols[32] = "Screenshot";
   // P-TH3-DB: the owning TF's rung (TH3PatternStepRungTF) is an INPUT of the
   // formula — it is the gear grid every step snaps to (P-TH3-STEP-17) and the
   // base component's fallback when the hand entered nothing — and the dataset
   // that exists to tune the formula has to carry it, or a tuner can only guess.
   // Appended last so every column index already pinned and every tool that
   // reads by position stays exactly where it was.
   // P-TH3-BASE-01: the two Mother_* NAMES stay. They are a stored-data
   // contract (every sample on disk carries this header, and four tools read
   // them by name); the meaning is stated beside them, above.
   cols[33] = "Rung_Pips";
   //--- P-TH3-REC-07: the INPUTS (a fit can only use what is on disk) ...
   cols[34] = "Base_Zone_Pips";    // range of the CD-duration window just before C
   cols[35] = "Base_PrevLeg_Pips"; // the swing that led into the leg's start (ABCD |C-B|, else measured)
   cols[36] = "ATR14_Pips";        // collision ATR: chart TF, last CLOSED bar before D
   cols[37] = "ATR_H1_Pips";
   cols[38] = "ATR_H4_Pips";
   cols[39] = "ATR_D1_Pips";
   cols[40] = "Bars_CD";
   cols[41] = "ER";                // |CD| / sum|dClose| over the leg
   //--- ... and the LABEL, measured without the ladder.
   cols[42] = "R_Turn_Pips";       // post-D extreme, ending at the first >=38.2% retrace
   cols[43] = "Bars_To_Turn";      // bars from D to that extreme
   //--- P-TH3-REC-14 (2026-11-15): the label's OTHER half. The exporter's S is
   //--- min(R/3, Ret) — R puts the third rung on the extreme, Ret caps it so the
   //--- turn gives one full step back. A dataset without Ret can only be scored
   //--- on R/3, i.e. on a different label than the one the offline fit trains
   //--- on, and the two can never be compared. Measured from price alone.
   cols[44] = "Ret_Pips";          // the pullback after the reversal (next opposite pivot)
}

#endif // TH3_DATASET_PATHS_MQH