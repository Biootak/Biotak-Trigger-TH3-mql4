  //+------------------------------------------------------------------+
//| BasePriceHistoryManager.mqh                                       |
//| Persistent storage for base price history                         |
//| Matches Java BasePriceHistoryManager.java implementation         |
//+------------------------------------------------------------------+
#ifndef BASE_PRICE_HISTORY_MANAGER_MQH
#define BASE_PRICE_HISTORY_MANAGER_MQH
#property strict

// Constants for history file management
#define HISTORY_DIR ".biotak\\history\\"
#define HISTORY_FILE_PREFIX "base_price_history_"
#define HISTORY_FILE_EXT ".txt"
#define HISTORY_VERSION_FILE ".biotak\\history\\.version"
#define DEFAULT_DAYS_TO_KEEP 30
#define MAX_FILE_SIZE_KB 1024  // 1MB max file size for safety

//+------------------------------------------------------------------+
//| HISTORY FORMAT VERSION                                           |
//| OWNER: this file - the version describes the FILE layout, so the  |
//| loader/saver must agree on it before either can use it.           |
//| Version History:                                                 |
//| - v1: Original format with Server Time                           |
//| - v2: GMT format (times stored in GMT/UTC)                       |
//| - v3: GMT format + Block boundary update timing fix              |
//| - v4: GMT format + Start from 00:00 GMT (not 00:00 Server Time)  |
//| - v5: same instants as v4; the file now DESCRIBES ITSELF with a  |
//|       format stamp on line 1 ("#FMT=5|GMT"). Read the long note  |
//|       below before changing the stamp or the version.            |
//+------------------------------------------------------------------+
#define HISTORY_FORMAT_VERSION 5

//+------------------------------------------------------------------+
//| P-PERF-11: SELF-DESCRIBING HISTORY FILES                         |
//|                                                                  |
//| WHY (measured, not guessed):                                     |
//| InitializeBasePriceSystem() used to GUESS whether a loaded file   |
//| was written in the retired Server-Time format with the heuristic  |
//| "any entry with hour >= 22:00 means yesterday's data". That guess |
//| cannot distinguish a legacy file from a correct one, because one  |
//| full trading session (00:xx .. 23:xx) ALWAYS contains a 22:xx     |
//| block. Every attach and every timeframe switch therefore loaded a |
//| valid file, saw its own 22:58 / 23:28 / 23:58 entries, deleted    |
//| the file, and rebuilt the whole day from M30 data - the measured  |
//| base=3797ms phase of OnInit, repeated on every init, with the     |
//| restored base price changing each time because the day was        |
//| recomputed instead of restored.                                   |
//|                                                                  |
//| FIX: the file describes itself. Line 1 is a stamp:                |
//|       #FMT=<version>|GMT                                          |
//| The loader strips it and reports the version it read; the caller  |
//| compares versions instead of guessing. A file with NO stamp is    |
//| genuinely legacy (or written by a build predating the stamp) and  |
//| is migrated exactly once - the rebuild saves it stamped, so it    |
//| can never be migrated a second time.                              |
//+------------------------------------------------------------------+
#define HISTORY_STAMP_PREFIX "#FMT="

// The line SaveBasePriceHistory() writes as line 1 of every new file.
string HistoryFileStampLine()
{
    return HISTORY_STAMP_PREFIX + IntegerToString(HISTORY_FORMAT_VERSION) + "|GMT";
}

// Format version stamped in the file's first line, or 0 when the file is
// missing, unreadable, or carries no stamp (= genuinely legacy).
int HistoryFileStampedVersion(const string filePath)
{
    if(!FileIsExist(filePath)) return 0;

    int handle = FileOpen(filePath, FILE_READ | FILE_TXT | FILE_ANSI);
    if(handle == INVALID_HANDLE) return 0;

    int version = 0;
    if(!FileIsEnding(handle))
    {
        string first = FileReadString(handle);
        first = StringTrimLeft(first);
        first = StringTrimRight(first);
        if(StringFind(first, HISTORY_STAMP_PREFIX) == 0)
        {
            string tail = StringSubstr(first, StringLen(HISTORY_STAMP_PREFIX));
            int bar = StringFind(tail, "|");
            if(bar > 0) tail = StringSubstr(tail, 0, bar);
            version = (int)StringToInteger(tail);
        }
    }
    FileClose(handle);

    return version;
}

// Written by LoadBasePriceHistory(): the stamp version of the file it just
// read (0 = legacy / unstamped). InitializeBasePriceSystem() reads it right
// after the load to decide whether a one-time migration is needed.
int g_loadedHistoryFormat = 0;

//+------------------------------------------------------------------+
//| Debug logging helper - only prints in DEBUG build                |
//| NOTE: Use #ifdef ENABLE_DEBUG_LOGS directly for multi-arg logs   |
//+------------------------------------------------------------------+

// Helper function for history logging - checks HISTORY_LOG_ENABLED at runtime
// This allows variadic Print() calls while still being controlled by build mode
#ifdef ENABLE_DEBUG_LOGS
#define HISTORY_PRINT Print
#else
// Define as a macro that ignores arguments to ensure strings are stripped
// Note: This only works if HISTORY_PRINT is called like a function
// MQL4 doesn't fully support variadic macros in older versions, but if the compiler supports it:
// #define HISTORY_PRINT(msg, ...) 
// Since we can't rely on variadic macros, we use if(0) but ensuring string stripping is compiler dependent.
// The safest way for string stripping is to NOT include the code.
// But we can't easily replace variadic usage with #ifdef blocks everywhere.
// So we stick to if(0) Print but optimize the macro to be explicit.
#define HISTORY_PRINT if(0) Print
#endif

//+------------------------------------------------------------------+
//| P-HANG-01 (2026-11-02) — A LOCKED FILE IS DEFERRED, NEVER SLEPT  |
//|                                                                  |
//| THE DOCUMENT RULE. MQL's own reference for this function says it  |
//| outright: «The Sleep() function can't be called for custom         |
//| indicators, since indicators are executed in the interface thread  |
//| and should not slow it down.» (mql5.com/en/docs/common/sleep). The  |
//| interface thread IS the chart: it paints, it answers the mouse and  |
//| it delivers `OnChartEvent`. This project already ruled on the same  |
//| shape from its own measurement (P-TH3-REC-04, TH3Recorder.mqh:166 —  |
//| «a Sleep in the press froze the terminal for a second and showed    |
//| nothing»).                                                         |
//|                                                                  |
//| WHAT USED TO BE HERE. Four retry loops slept between attempts, and |
//| all four are reachable from the tick path:                         |
//|   `OnCalculate` → `UpdateBasePrice` (EventHandlers_Calc.mqh:622)   |
//|      → `AddBasePriceHistoryEntry` → `AppendBasePriceHistoryEntry`  |
//|      → 2 x Sleep(100) = 200 ms per new 30-minute block             |
//|   `OnInit` / the 3 s `!g_systemInitialized` retry                  |
//|      (EventHandlers_Calc.mqh:607) → `InitializeBasePriceSystem`    |
//|      → Load 2x100 + Save 4x2x100 + Cleanup 2x100 PER OLD FILE      |
//|      = 1.0 s and up, at attach, and again every 3 s while the flag |
//|      stays false.                                                  |
//| So a day file held by anything else — a second chart of the symbol,|
//| an editor, a scanner — froze the chart thread for a second on the  |
//| clock's own beat. That is the class this card closes: not one slow  |
//| site, the whole class of a wait inside the interface thread.       |
//|                                                                  |
//| WHAT REPLACED IT — THE ASK SURVIVES, THE THREAD DOES NOT STOP.     |
//| A refused open is no longer retried HERE. It records the ask (the  |
//| target day) and the pump drains it at the next 250 ms beat         |
//| (`CoopPump`, EventHandlers_Tail.mqh) — the same mechanism the      |
//| project already owes its heavy frames to, and with the same        |
//| argument: the RAM state (`basePriceHistory[]`) is the source of    |
//| truth, so a late write is a LATE write, never a lost one.          |
//|                                                                  |
//| Why a FULL rewrite is the right drain: `SaveBasePriceHistory` is   |
//| whole-file (temp + rename), and every caller's array is itself a    |
//| disk+RAM merge of the same day (RebuildHistoryFromStartOfDay:      |
//| BasePrice_B.mqh:536, Append's unstamped branch: this file), so     |
//| re-deriving from the live state reproduces the same lines plus the  |
//| entry the refused append already pushed into RAM                    |
//| (AddBasePriceHistoryEntry pushes at BasePrice_A.mqh:1192-1194,      |
//| BEFORE the persist call at 1204). Nothing new is invented here.    |
//+------------------------------------------------------------------+
#define HIST_FLUSH_MAX_TRIES 40          // ~10 s at the pump's 250 ms beat
static bool  s_histFlushOwed  = false;
static int   s_histFlushYear  = 0;
static int   s_histFlushDay   = 0;
static int   s_histFlushTries = 0;
static int   s_histFlushErr   = 0;
static int   s_histLockErr    = 0;       // the LAST refused open, for the witness
static uint  s_histFlushFirstMs = 0;     // when this ask was armed
static uint  s_histDeferredN  = 0;       // asks armed  (the stall this card prevents)
static uint  s_histDrainedN   = 0;       // asks the pump completed
static uint  s_histDroppedN   = 0;       // asks that outlived the deadline

//--- the ask: refuse, remember, return. Zero waiting, zero sleeps.
void BasePriceHistoryAskFlush(const int year, const int dayOfYear, const int err)
{
   if(!s_histFlushOwed)
   {
      s_histFlushTries = 0;
      s_histFlushFirstMs = GetTickCount();
      s_histDeferredN++;
   }
   s_histFlushOwed = true;
   s_histFlushYear = year;
   s_histFlushDay  = dayOfYear;
   s_histLockErr   = err;
}

bool   BasePriceHistoryFlushPending() { return s_histFlushOwed; }
int    BasePriceHistoryFlushErr()     { return s_histLockErr; }
int    BasePriceHistoryFlushTries()   { return s_histFlushTries; }
uint   BasePriceHistoryDeferredN()    { return s_histDeferredN; }
uint   BasePriceHistoryDrainedN()     { return s_histDrainedN; }
uint   BasePriceHistoryDroppedN()     { return s_histDroppedN; }
uint   BasePriceHistoryFlushAgeMs()   { return (s_histFlushOwed ? GetTickCount() - s_histFlushFirstMs : 0); }
void   BasePriceHistoryFlushTarget(int &year, int &dayOfYear)
{
   year = s_histFlushYear; dayOfYear = s_histFlushDay;
}

//--- the pump's bookkeeping. 0 = still owed, 1 = written, 2 = dropped (deadline).
//--- The DEADLINE is what keeps a permanently held file from turning the refusal
//--- into a per-beat FileOpen forever; past it the RAM state stands alone until
//--- the next 30-minute block arms a fresh ask.
int BasePriceHistoryFlushStep(const bool wrote)
{
   if(wrote)
   {
      s_histDrainedN++;
      s_histFlushOwed = false;
      s_histFlushTries = 0;
      return 1;
   }
   if(++s_histFlushTries >= HIST_FLUSH_MAX_TRIES)
   {
      s_histDroppedN++;
      s_histFlushOwed = false;
      s_histFlushTries = 0;
      return 2;
   }
   return 0;
}

//+------------------------------------------------------------------+
//| Get history file path for a specific date and symbol             |
//| Format: .biotak/history/base_price_history_SYMBOL_YYYY_DDD.txt   |
//+------------------------------------------------------------------+
// GOLD FIX #9: Comprehensive filename sanitization
string SanitizeSymbolForFilename(const string symbol) {
    string safe = symbol;
    
    // Remove path traversal attempts
    StringReplace(safe, "..", "");
    StringReplace(safe, "/", "");
    StringReplace(safe, "\\", "");
    StringReplace(safe, ":", "");
    
    // Remove null bytes and control characters
    StringReplace(safe, "\0", "");
    StringReplace(safe, "\n", "");
    StringReplace(safe, "\r", "");
    StringReplace(safe, "\t", "");
    
    // Remove pipe and other dangerous characters
    StringReplace(safe, "|", "");
    StringReplace(safe, "<", "");
    StringReplace(safe, ">", "");
    StringReplace(safe, "\"", "");
    StringReplace(safe, "*", "");
    StringReplace(safe, "?", "");
    
    // Ensure not empty after sanitization
    if(StringLen(safe) == 0) {
        safe = "UNKNOWN";
    }
    
    return safe;
}

string GetHistoryFilePath(int year, int dayOfYear)
{
    // GOLD FIX #9: Use comprehensive sanitization
    string symbol = SanitizeSymbolForFilename(Symbol());
    
    // Format: base_price_history_EURUSD_2024_325.txt
    string filename = StringFormat("%s%s_%d_%03d%s", 
                                    HISTORY_FILE_PREFIX,
                                    symbol,
                                    year, 
                                    dayOfYear, 
                                    HISTORY_FILE_EXT);
    
    // Full path: .biotak/history/base_price_history_EURUSD_2024_325.txt
    string fullPath = HISTORY_DIR + filename;
    
    return fullPath;
}

//+------------------------------------------------------------------+
//| Load history for a specific date                                 |
//| Returns number of entries loaded                                 |
//| P-HANG-01: one attempt — a refused open returns 0, it is not slept|
//|   through (see the deferred-flush block above)                    |
//+------------------------------------------------------------------+
int LoadBasePriceHistory(int year, int dayOfYear, string &history[])
{
    string filePath = GetHistoryFilePath(year, dayOfYear);

    // P-PERF-11: assume legacy until the file's own stamp proves otherwise.
    g_loadedHistoryFormat = 0;

    // P-HANG-01: ONE attempt, and a refusal is a fact we return with — never a
    // wait. A locked file here is retried by the caller's own gate: the load runs
    // inside InitializeBasePriceSystem, which OnCalculate re-asks every 3 s while
    // `g_systemInitialized` is false (EventHandlers_Calc.mqh:607). That is the
    // retry, on the terminal's clock instead of a Sleep in the interface thread.
    int maxRetries = 1;
    
    // GOLD FIX #6: Declare fileHandle outside loop for proper cleanup
    int fileHandle = INVALID_HANDLE;
    bool fileOpened = false;
    
    for(int attempt = 0; attempt < maxRetries; attempt++)
    {
        // GOLD FIX #6: Enhanced file handle management with guaranteed cleanup
        fileHandle = FileOpen(filePath, FILE_READ | FILE_TXT | FILE_ANSI);
        fileOpened = (fileHandle != INVALID_HANDLE);
        
        if(!fileOpened)
        {
            int errorCode = GetLastError();
            
            // Check if file doesn't exist (normal for first run)
            if(errorCode == 4103 || errorCode == 5019)  // ERR_CANNOT_OPEN_FILE or file not found
            {
                HISTORY_PRINT("[BasePriceHistoryManager] LoadHistory: No history file found for ", year, "/", dayOfYear);
                ArrayResize(history, 0);
                return 0;
            }
            
            s_histLockErr = errorCode;
            HISTORY_PRINT("[BasePriceHistoryManager] LoadHistory: ERROR - File refused (error ", errorCode, ") - no wait, the init gate re-asks");
            ArrayResize(history, 0);
            return 0;
        }
        
        // Read all lines from file
        int count = 0;
        ArrayResize(history, 0);
        // Chunked growth: one ArrayResize(count+1) per line turned every load O(n^2)
        // and a resize failure mid-file would leave `history` SHORTER than `count`,
        // i.e. the next line's `history[count] =` would be out of bounds.
        int histCap = 512;
        if(ArrayResize(history, histCap) != histCap)
        {
            // No memory at all: report nothing and grow by one per line instead — slower, never wrong.
            histCap = 0;
        }
        int emptyLines = 0;
        int invalidLines = 0;
        
        while(!FileIsEnding(fileHandle))
        {
            string line = FileReadString(fileHandle);
            
            // Trim whitespace
            line = StringTrimLeft(line);
            line = StringTrimRight(line);
            
            if(StringLen(line) == 0)
            {
                emptyLines++;
                continue;
            }

            // P-PERF-11: a '#' line is the file's own format stamp, never a
            // data entry - it is reported to the caller and stripped here so
            // no in-memory history array ever contains it.
            if(StringGetCharacter(line, 0) == '#')
            {
                if(StringFind(line, HISTORY_STAMP_PREFIX) == 0)
                {
                    string stampTail = StringSubstr(line, StringLen(HISTORY_STAMP_PREFIX));
                    int stampBar = StringFind(stampTail, "|");
                    if(stampBar > 0) stampTail = StringSubstr(stampTail, 0, stampBar);
                    g_loadedHistoryFormat = (int)StringToInteger(stampTail);
                }
                continue;
            }
            
            // Basic validation: should contain at least one pipe character
            if(StringFind(line, "|") == -1)
            {
                invalidLines++;
                HISTORY_PRINT("[BasePriceHistoryManager] LoadHistory: WARNING - Invalid line format: ", line);
                continue;
            }
            
            if(count >= histCap)
            {
                // Cap grows geometrically; on refusal we stop accepting entries
                // rather than corrupt past the buffer (histCap halves back).
                histCap = (histCap <= 0) ? 1 : histCap * 2;
                if(ArrayResize(history, histCap) != histCap)
                {
                    histCap = (histCap > 0) ? histCap / 2 : 0;
                    break;
                }
            }
            history[count] = line;
            count++;
        }

        // Shrink the tail back to what was actually read.
        if(count > 0) ArrayResize(history, count);
        
        // CRITICAL: Guaranteed file handle cleanup
        if(fileHandle != INVALID_HANDLE) {
            FileClose(fileHandle);
            fileHandle = INVALID_HANDLE;
        }
        
        HISTORY_PRINT("[BasePriceHistoryManager] LoadHistory: Loaded ", count, " valid entries from ", filePath);
        if(emptyLines > 0 || invalidLines > 0)
        {
            HISTORY_PRINT("[BasePriceHistoryManager] LoadHistory: Skipped ", emptyLines, " empty lines and ", invalidLines, " invalid lines");
        }
        
        return count;
    }
    
    // GOLD FIX #6: Ensure cleanup even on unexpected exit
    if(fileHandle != INVALID_HANDLE) {
        FileClose(fileHandle);
    }
    
    ArrayResize(history, 0);
    return 0;
}

//+------------------------------------------------------------------+
//| Save history for a specific date                                 |
//| Overwrites existing file with atomic write (temp file + rename)  |
//| P-HANG-01: one attempt — a refusal ARMS the deferred flush and    |
//|   returns; the pump at EventHandlers_Tail.mqh rewrites the day    |
//+------------------------------------------------------------------+
bool SaveBasePriceHistory(int year, int dayOfYear, const string &history[], int count)
{
    string filePath = GetHistoryFilePath(year, dayOfYear);
    string tempPath = filePath + ".tmp";
    
    // P-HANG-01: ONE attempt. A refusal ARMS the deferred flush (the pump rewrites
    // this day file from the live RAM state at the next 250 ms beat) and this call
    // returns — it never waits here, because waiting here is the interface thread.
    // Step 1: Write to temporary file
    int fileHandle = FileOpen(tempPath, FILE_WRITE | FILE_TXT | FILE_ANSI);
    if(fileHandle == INVALID_HANDLE)
    {
        int errorCode = GetLastError();
        HISTORY_PRINT("[BasePriceHistoryManager] SaveHistory: ERROR - Temp file refused (error ", errorCode, ") - deferred to the pump");
        BasePriceHistoryAskFlush(year, dayOfYear, errorCode);
        return false;
    }

    // P-PERF-11: line 1 states the format this file was written in, so the
    // loader never has to guess (see the note at the top of this file).
    FileWriteString(fileHandle, HistoryFileStampLine() + "\n");

    // Write each entry as a line with error checking
    bool writeSuccess = true;
    int  failErr = 0;
    for(int i = 0; i < count; i++)
    {
        // CRITICAL FIX: Check write operation success
        if(!FileWriteString(fileHandle, history[i] + "\n"))
        {
            failErr = GetLastError();
            HISTORY_PRINT("[BasePriceHistoryManager] SaveHistory: ERROR - Write failed at entry ", i, ", error=", failErr);
            writeSuccess = false;
            break;
        }
    }

    FileClose(fileHandle);

    // If write failed, the ask is owed to the pump, not to a wait
    if(!writeSuccess)
    {
        FileDelete(tempPath);
        HISTORY_PRINT("[BasePriceHistoryManager] SaveHistory: ERROR - Write refused - deferred to the pump");
        BasePriceHistoryAskFlush(year, dayOfYear, failErr);
        return false;
    }

    // Step 2: Delete old file if exists. A refusal is not fatal: step 3 below
    // carries FILE_REWRITE, so the rename replaces the file either way.
    if(FileIsExist(filePath))
    {
        if(!FileDelete(filePath))
            HISTORY_PRINT("[BasePriceHistoryManager] SaveHistory: WARNING - Could not delete old file, keeping temp file");
    }

    // Step 3: Rename temp file to final name
    if(!FileMove(tempPath, 0, filePath, FILE_REWRITE))
    {
        int moveError = GetLastError();
        HISTORY_PRINT("[BasePriceHistoryManager] SaveHistory: ERROR - Failed to rename temp file (error ", moveError, ") - deferred to the pump");
        BasePriceHistoryAskFlush(year, dayOfYear, moveError);
        return false;
    }

    HISTORY_PRINT("[BasePriceHistoryManager] SaveHistory: Saved ", count, " history entries to ", filePath);
    return true;
}

//+------------------------------------------------------------------+
//| Append a single entry to history file                            |
//| More efficient than loading, modifying, and saving entire list   |
//| P-HANG-01: one attempt — the entry is already in the RAM state,   |
//|   so a refusal arms the day's full rewrite instead of waiting     |
//+------------------------------------------------------------------+
bool AppendBasePriceHistoryEntry(int year, int dayOfYear, const string entry)
{
    string filePath = GetHistoryFilePath(year, dayOfYear);

    // P-PERF-11: never append into an UNSTAMPED file - the loader would read it
    // as a legacy file and rebuild the whole day from M30 data. A missing or
    // unstamped file is rewritten in one pass (a day file is ~50 short lines),
    // which stamps it and keeps every existing entry.
    if(HistoryFileStampedVersion(filePath) != HISTORY_FORMAT_VERSION)
    {
        string existing[];
        int existingCount = 0;
        int readHandle = FileOpen(filePath, FILE_READ | FILE_TXT | FILE_ANSI);
        if(readHandle != INVALID_HANDLE)
        {
            while(!FileIsEnding(readHandle))
            {
                string line = FileReadString(readHandle);
                line = StringTrimLeft(line);
                line = StringTrimRight(line);
                if(StringLen(line) == 0) continue;
                if(StringGetCharacter(line, 0) == '#') continue;   // stale stamp
                ArrayResize(existing, existingCount + 1);
                existing[existingCount] = line;
                existingCount++;
            }
            FileClose(readHandle);
        }
        ArrayResize(existing, existingCount + 1);
        existing[existingCount] = entry;
        existingCount++;
        return SaveBasePriceHistory(year, dayOfYear, existing, existingCount);
    }
    
    // P-HANG-01: ONE attempt, no wait. The entry is ALREADY in the RAM state —
    // AddBasePriceHistoryEntry pushes it (BasePrice_A.mqh:1192-1194) before it
    // asks for this persist — so a refusal is not a lost line: it arms the day's
    // full rewrite, which the pump runs from that same RAM state. Zero sleeps,
    // and the file still ends up carrying the entry.
    int fileHandle = FileOpen(filePath, FILE_WRITE | FILE_READ | FILE_TXT | FILE_ANSI);
    if(fileHandle != INVALID_HANDLE)
    {
        // Seek to end of file
        FileSeek(fileHandle, 0, SEEK_END);

        // Append entry with newline
        FileWriteString(fileHandle, entry + "\n");
        FileClose(fileHandle);
        return true;
    }

    int errorCode = GetLastError();
    HISTORY_PRINT("[BasePriceHistoryManager] AppendEntry: ERROR - File refused (error ", errorCode, ") - deferred to the pump");
    BasePriceHistoryAskFlush(year, dayOfYear, errorCode);
    return false;
}

//+------------------------------------------------------------------+
//| Remove duplicate entries from history                            |
//| Keeps only the last entry for each time block                    |
//| Returns new count after deduplication                            |
//+------------------------------------------------------------------+
int DeduplicateHistory(string &history[], int count)
{
    if(count <= 1) return count;  // No duplicates possible
    
    // Use a simple approach: track unique time blocks
    string uniqueTimeBlocks[];
    string uniqueEntries[];
    int uniqueCount = 0;
    
    ArrayResize(uniqueTimeBlocks, 0);
    ArrayResize(uniqueEntries, 0);
    
    // Process each entry
    for(int i = 0; i < count; i++)
    {
        // Extract time block (first field before "|")
        int pipePos = StringFind(history[i], "|");
        if(pipePos == -1) continue;  // Invalid entry
        
        string timeBlock = StringSubstr(history[i], 0, pipePos);
        
        // Check if this time block already exists
        bool found = false;
        int foundIndex = -1;
        
        for(int j = 0; j < uniqueCount; j++)
        {
            if(uniqueTimeBlocks[j] == timeBlock)
            {
                found = true;
                foundIndex = j;
                break;
            }
        }
        
        if(found)
        {
            // Replace existing entry (last-wins strategy)
            uniqueEntries[foundIndex] = history[i];
        }
        else
        {
            // Add new entry
            ArrayResize(uniqueTimeBlocks, uniqueCount + 1);
            ArrayResize(uniqueEntries, uniqueCount + 1);
            uniqueTimeBlocks[uniqueCount] = timeBlock;
            uniqueEntries[uniqueCount] = history[i];
            uniqueCount++;
        }
    }
    
    // Check if duplicates were found
    int duplicatesRemoved = count - uniqueCount;
    if(duplicatesRemoved > 0)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] DeduplicateHistory: WARNING - Removed ", duplicatesRemoved, " duplicate entries");
    }
    
    // Copy unique entries back to history array
    ArrayResize(history, uniqueCount);
    for(int i = 0; i < uniqueCount; i++)
    {
        history[i] = uniqueEntries[i];
    }
    
    return uniqueCount;
}

//+------------------------------------------------------------------+
//| Verify file integrity and size                                   |
//| Returns true if file is valid, false otherwise                   |
//+------------------------------------------------------------------+
bool VerifyHistoryFileIntegrity(int year, int dayOfYear)
{
    string filePath = GetHistoryFilePath(year, dayOfYear);
    
    if(!FileIsExist(filePath))
    {
        return true;  // Non-existent file is not an error
    }
    
    // Check file size
    int fileHandle = FileOpen(filePath, FILE_READ | FILE_BIN);
    if(fileHandle == INVALID_HANDLE)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] VerifyIntegrity: Cannot open file for size check");
        return false;
    }
    
    int fileSize = (int)FileSize(fileHandle);
    FileClose(fileHandle);
    
    // Check if file is too large (possible corruption)
    if(fileSize > MAX_FILE_SIZE_KB * 1024)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] VerifyIntegrity: WARNING - File too large (", fileSize, " bytes), possible corruption");
        return false;
    }
    
    // Check if file is empty
    if(fileSize == 0)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] VerifyIntegrity: WARNING - File is empty");
        return false;
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Repair corrupted history file                                    |
//| Attempts to recover valid entries from corrupted file            |
//+------------------------------------------------------------------+
int RepairHistoryFile(int year, int dayOfYear)
{
    HISTORY_PRINT("[BasePriceHistoryManager] RepairHistoryFile: Attempting to repair file for ", year, "/", dayOfYear);
    
    string filePath = GetHistoryFilePath(year, dayOfYear);
    string backupPath = filePath + ".backup";
    
    // Create backup
    if(FileIsExist(filePath))
    {
        if(FileIsExist(backupPath))
        {
            FileDelete(backupPath);
        }
        
        if(!FileMove(filePath, 0, backupPath, 0))
        {
            HISTORY_PRINT("[BasePriceHistoryManager] RepairHistoryFile: ERROR - Cannot create backup");
            return -1;
        }
    }
    
    // Try to load from backup
    string history[];
    int count = 0;
    
    int fileHandle = FileOpen(backupPath, FILE_READ | FILE_TXT | FILE_ANSI);
    if(fileHandle == INVALID_HANDLE)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] RepairHistoryFile: ERROR - Cannot open backup file");
        return -1;
    }
    
    // Read and validate each line (histories restored here can be big — chunk,
    // never one ArrayResize(count+1) per line, and never past the allocated cap).
    int histCap = 512;
    if(ArrayResize(history, histCap) != histCap) histCap = 0;
    while(!FileIsEnding(fileHandle))
    {
        string line = FileReadString(fileHandle);
        line = StringTrimLeft(line);
        line = StringTrimRight(line);

        if(StringLen(line) > 0 && StringFind(line, "|") > 0)
        {
            if(count >= histCap)
            {
                histCap = (histCap <= 0) ? 1 : histCap * 2;
                if(ArrayResize(history, histCap) != histCap)
                {
                    histCap = (histCap > 0) ? histCap / 2 : 0;
                    break;
                }
            }
            history[count] = line;
            count++;
        }
    }
    if(count > 0) ArrayResize(history, count);
    
    FileClose(fileHandle);
    
    // Save repaired history
    if(count > 0)
    {
        bool saved = SaveBasePriceHistory(year, dayOfYear, history, count);
        if(saved)
        {
            HISTORY_PRINT("[BasePriceHistoryManager] RepairHistoryFile: Successfully recovered ", count, " entries");
            return count;
        }
    }
    
    HISTORY_PRINT("[BasePriceHistoryManager] RepairHistoryFile: ERROR - Could not recover any entries");
    return -1;
}

//+------------------------------------------------------------------+
//| Migrate old format entries to new format                         |
//| Old: "HH:mm|price|status|oldM1|newM1" (5 fields)                 |
//| New: "HH:mm|30minPrice|refPrice|status|oldM1|newM1" (6 fields)   |
//| Returns number of entries migrated                               |
//+------------------------------------------------------------------+
int MigrateToNewFormat(string &history[], int count)
{
    int migratedCount = 0;
    
    for(int i = 0; i < count; i++)
    {
        // Count fields by counting pipe characters
        int fieldCount = 1;  // Start with 1 (first field before any pipe)
        for(int j = 0; j < StringLen(history[i]); j++)
        {
            if(StringGetCharacter(history[i], j) == '|')
            {
                fieldCount++;
            }
        }
        
        // Check if already in new format (6+ fields)
        if(fieldCount >= 6)
        {
            continue;  // Already in new format
        }
        
        // Old format with 5 fields: time|price|status|oldM1|newM1
        if(fieldCount == 5)
        {
            // Split entry into parts
            string parts[];
            int partCount = StringSplit(history[i], '|', parts);
            
            if(partCount >= 5)
            {
                string time = parts[0];
                string price = parts[1];
                string status = parts[2];
                string oldM1 = parts[3];
                string newM1 = parts[4];
                
                // For old format, both 30minPrice and refPrice are the same
                string newEntry = time + "|" + price + "|" + price + "|" + status + "|" + oldM1 + "|" + newM1;
                history[i] = newEntry;
                migratedCount++;
            }
        }
    }
    
    if(migratedCount > 0)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] MigrateToNewFormat: Migrated ", migratedCount, " entries from old format to new format");
    }
    
    return migratedCount;
}

//+------------------------------------------------------------------+
//| Convert year and day-of-year to datetime                         |
//| More accurate than using StructToTime with day_of_year           |
//+------------------------------------------------------------------+
datetime ConvertYearDayToDateTime(int year, int dayOfYear)
{
    // Create datetime for Jan 1 of the year
    MqlDateTime dt;
    dt.year = year;
    dt.mon = 1;
    dt.day = 1;
    dt.hour = 0;
    dt.min = 0;
    dt.sec = 0;
    
    datetime jan1 = StructToTime(dt);
    
    // Add days (dayOfYear is 1-based, so subtract 1)
    datetime result = jan1 + ((dayOfYear - 1) * 24 * 60 * 60);
    
    return result;
}

//+------------------------------------------------------------------+
//| Delete old history files (older than specified days)             |
//| Improved with better date parsing and symbol filtering           |
//+------------------------------------------------------------------+
void CleanupOldHistory(int daysToKeep = DEFAULT_DAYS_TO_KEEP)
{
    // Calculate cutoff time (use GMT for consistency)
    datetime cutoffTime = TimeGMT() - (daysToKeep * 24 * 60 * 60);
    
    // Get current symbol for filtering
    string currentSymbol = Symbol();
    StringReplace(currentSymbol, "/", "");
    StringReplace(currentSymbol, "\\", "");
    StringReplace(currentSymbol, ":", "");
    
    // Search for history files for current symbol only
    string searchPattern = HISTORY_DIR + HISTORY_FILE_PREFIX + currentSymbol + "_*" + HISTORY_FILE_EXT;
    string filename;
    int deletedCount = 0;
    int skippedCount = 0;
    int errorCount = 0;
    
    HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: Searching for files older than ", daysToKeep, " days...");
    HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: Pattern: ", searchPattern);
    
    // Find first file
    long searchHandle = FileFindFirst(searchPattern, filename);
    
    if(searchHandle == INVALID_HANDLE)
    {
        // No files found - this is normal
        HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: No history files found for ", currentSymbol);
        return;
    }
    
    // Check each file
    do
    {
        string fullPath = HISTORY_DIR + filename;
        
        // Parse filename: base_price_history_SYMBOL_YYYY_DDD.txt
        // Example: base_price_history_EURUSD_2024_325.txt
        
        // Find last two underscores (before year and day)
        int lastUnderscore = StringFind(filename, "_", StringLen(filename) - 8);  // _DDD.txt = 8 chars
        int secondLastUnderscore = StringFind(filename, "_", lastUnderscore - 5); // _YYYY = 5 chars
        
        if(lastUnderscore > 0 && secondLastUnderscore > 0)
        {
            // Extract year and day
            string yearStr = StringSubstr(filename, secondLastUnderscore + 1, lastUnderscore - secondLastUnderscore - 1);
            string dayStr = StringSubstr(filename, lastUnderscore + 1, 3);
            
            int fileYear = (int)StringToInteger(yearStr);
            int fileDay = (int)StringToInteger(dayStr);
            
            // Validate parsed values
            if(fileYear < 2020 || fileYear > 2100 || fileDay < 1 || fileDay > 366)
            {
                HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: WARNING - Invalid date in filename: ", filename);
                errorCount++;
                continue;
            }
            
            // Convert to datetime
            datetime fileTime = ConvertYearDayToDateTime(fileYear, fileDay);
            
            // Check if file is older than cutoff
            if(fileTime < cutoffTime)
            {
                HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: Deleting old file: ", filename, 
                      " (", TimeToString(fileTime, TIME_DATE), ")");
                
                // P-HANG-01: ONE delete attempt. A file that refuses today is
                // still a candidate at the next cleanup, and a retry loop here
                // bought 3 FileDelete calls plus 2 x Sleep(100) on the ATTACH
                // path — per old file, in the interface thread.
                if(FileDelete(fullPath))
                {
                    deletedCount++;
                }
                else
                {
                    int errorCode = GetLastError();
                    HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: WARNING - Failed to delete: ", fullPath, " (error ", errorCode, ")");
                    errorCount++;
                }
            }
            else
            {
                skippedCount++;
            }
        }
        else
        {
            HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: WARNING - Could not parse filename: ", filename);
            errorCount++;
        }
    }
    while(FileFindNext(searchHandle, filename));
    
    FileFindClose(searchHandle);
    
    // Summary
    HISTORY_PRINT("[BasePriceHistoryManager] CleanupOldHistory: Complete - Deleted: ", deletedCount, 
          ", Kept: ", skippedCount, ", Errors: ", errorCount);
}

//+------------------------------------------------------------------+
//| Clean up temporary and backup files                              |
//| Removes .tmp and .backup files that may be left over             |
//+------------------------------------------------------------------+
void CleanupTemporaryFiles()
{
    string currentSymbol = Symbol();
    StringReplace(currentSymbol, "/", "");
    StringReplace(currentSymbol, "\\", "");
    StringReplace(currentSymbol, ":", "");
    
    // Search for temp files
    string searchPattern = HISTORY_DIR + HISTORY_FILE_PREFIX + currentSymbol + "_*.tmp";
    string filename;
    int deletedCount = 0;
    
    long searchHandle = FileFindFirst(searchPattern, filename);
    
    if(searchHandle != INVALID_HANDLE)
    {
        do
        {
            string fullPath = HISTORY_DIR + filename;
            if(FileDelete(fullPath))
            {
                deletedCount++;
                HISTORY_PRINT("[BasePriceHistoryManager] CleanupTemporaryFiles: Deleted temp file: ", filename);
            }
        }
        while(FileFindNext(searchHandle, filename));
        
        FileFindClose(searchHandle);
    }
    
    // Search for backup files
    searchPattern = HISTORY_DIR + HISTORY_FILE_PREFIX + currentSymbol + "_*.backup";
    searchHandle = FileFindFirst(searchPattern, filename);
    
    if(searchHandle != INVALID_HANDLE)
    {
        do
        {
            string fullPath = HISTORY_DIR + filename;
            if(FileDelete(fullPath))
            {
                deletedCount++;
                HISTORY_PRINT("[BasePriceHistoryManager] CleanupTemporaryFiles: Deleted backup file: ", filename);
            }
        }
        while(FileFindNext(searchHandle, filename));
        
        FileFindClose(searchHandle);
    }
    
    if(deletedCount > 0)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] CleanupTemporaryFiles: Cleaned up ", deletedCount, " temporary files");
    }
}


//+------------------------------------------------------------------+
//| Check and update history format version                          |
//| Returns true if version is current, false if cleanup needed      |
//+------------------------------------------------------------------+
bool CheckHistoryFormatVersion(int currentVersion)
{
    int fileHandle = FileOpen(HISTORY_VERSION_FILE, FILE_READ | FILE_TXT | FILE_ANSI);
    int storedVersion = 0;
    
    if(fileHandle != INVALID_HANDLE)
    {
        if(!FileIsEnding(fileHandle))
        {
            string versionStr = FileReadString(fileHandle);
            storedVersion = (int)StringToInteger(versionStr);
        }
        FileClose(fileHandle);
    }
    
    // If version doesn't match, cleanup is needed
    if(storedVersion != currentVersion)
    {
        HISTORY_PRINT("[BasePriceHistoryManager] History format version mismatch: stored=", storedVersion, ", current=", currentVersion);
        return false;
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Update history format version file                               |
//+------------------------------------------------------------------+
void UpdateHistoryFormatVersion(int currentVersion)
{
    int fileHandle = FileOpen(HISTORY_VERSION_FILE, FILE_WRITE | FILE_TXT | FILE_ANSI);
    
    if(fileHandle != INVALID_HANDLE)
    {
        FileWriteString(fileHandle, IntegerToString(currentVersion));
        FileClose(fileHandle);
        HISTORY_PRINT("[BasePriceHistoryManager] Updated history format version to: ", currentVersion);
    }
    else
    {
        HISTORY_PRINT("[BasePriceHistoryManager] ERROR: Failed to write version file");
    }
}

//+------------------------------------------------------------------+
//| Delete all history files for current symbol                      |
//| Used when format version changes                                 |
//+------------------------------------------------------------------+
void DeleteAllHistoryFiles()
{
    string currentSymbol = Symbol();
    StringReplace(currentSymbol, "/", "");
    StringReplace(currentSymbol, "\\", "");
    StringReplace(currentSymbol, ":", "");
    
    string searchPattern = HISTORY_DIR + HISTORY_FILE_PREFIX + currentSymbol + "_*" + HISTORY_FILE_EXT;
    string filename;
    int deletedCount = 0;
    
    HISTORY_PRINT("[BasePriceHistoryManager] Deleting all history files due to format version change...");
    
    long searchHandle = FileFindFirst(searchPattern, filename);
    
    if(searchHandle != INVALID_HANDLE)
    {
        do
        {
            string fullPath = HISTORY_DIR + filename;
            if(FileDelete(fullPath))
            {
                deletedCount++;
                HISTORY_PRINT("[BasePriceHistoryManager] Deleted: ", filename);
            }
        }
        while(FileFindNext(searchHandle, filename));
        
        FileFindClose(searchHandle);
    }
    
    HISTORY_PRINT("[BasePriceHistoryManager] Deleted ", deletedCount, " history files");
}

#endif // BASE_PRICE_HISTORY_MANAGER_MQH
