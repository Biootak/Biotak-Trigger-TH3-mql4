//+------------------------------------------------------------------+
//| LevelPipe_Structure.mqh - P-SIZE-1500 (2026-11-16)                |
//| THE STRUCTURE RECOLOUR WALK.                                      |
//|                                                                   |
//| ONE OWNER, split out of LevelPipe_A.mqh at the 1500-line ceiling  |
//| (contract 7). A structure switch paints; it never recomputes. The |
//| walk rewrites the blended colour of the cached zone objects whose  |
//| live colour moved, and nothing else. It is included between       |
//| LevelPipe_A (the helpers and structs it reads) and its callers    |
//| (LevelPipe_B, EventHandlers_Objects), so no name changed.         |
//+------------------------------------------------------------------+
#ifndef LEVELPIPE_STRUCTURE_MQH
#define LEVELPIPE_STRUCTURE_MQH

//+------------------------------------------------------------------+
//| P-PERF-32: STRUCTURE RECOLOUR WALK -- the toggle paints, nothing  |
//| recomputes.                                                      |
//|                                                                  |
//| A structure switch (master / L1-L5, card 11) changes NO geometry: |
//| the level SET is switch-invariant (ClassifyLevels always builds   |
//| every step; the switches only choose zone colours via              |
//| PipelineBandBaseColor, exactly as ClassifyLevels does).           |
//| Re-deriving the whole level                                        |
//| family to repaint a few hundred zone colours is what made the     |
//| switch feel dead on a weak PC. So the switch never reaches the    |
//| render: this walk rewrites the blended colour of every cached     |
//| zone object whose live colour moved, and nothing else. Lines are  |
//| unified (switch-free), Center zones wear the mode colour, HTF/BK/ |
//| labels carry no "_Zone_" -- none of them is visited. Filled/empty  |
//| shape is toggle-invariant, so entries that do not exist (culled   |
//| zones, migrated-away rects/borders) are skipped, never created: a |
//| zone scrolled back into view is created later with live switches. |
//| The geometry key keeps the switch terms, so any LATER real render |
//| recomputes with live switches -- the walk can never desync it.     |
//+------------------------------------------------------------------+
// Tail step of a pipeline zone object name: "<pfx><mode>_Zone_Above_12"
// (or _Below_), with one optional border/legacy sub-suffix. Returns the
// step, or <= 0 when the name carries none (Center, foreign, malformed).
int StructureZoneStepFromName(const string nm)
{
    string base = nm;
    int blen = StringLen(base);
    // Longer sub-suffixes first: "_B_Bottom" ends with "_Bottom".
    if(blen > 9 && StringSubstr(base, blen - 9, 9) == "_B_Bottom") base = StringSubstr(base, 0, blen - 9);
    else if(blen > 8 && StringSubstr(base, blen - 8, 8) == "_B_Right") base = StringSubstr(base, 0, blen - 8);
    else if(blen > 7 && StringSubstr(base, blen - 7, 7) == "_B_Left") base = StringSubstr(base, 0, blen - 7);
    else if(blen > 7 && StringSubstr(base, blen - 7, 7) == "_Bottom") base = StringSubstr(base, 0, blen - 7);
    else if(blen > 6 && StringSubstr(base, blen - 6, 6) == "_B_Top") base = StringSubstr(base, 0, blen - 6);
    else if(blen > 4 && StringSubstr(base, blen - 4, 4) == "_Top") base = StringSubstr(base, 0, blen - 4);
    int ulen = StringLen(base);
    int sep = ulen - 1;
    while(sep >= 0 && StringGetCharacter(base, (ushort)sep) != '_') sep--;
    if(sep < 0 || sep + 1 >= ulen) return 0;
    return (int)StringToInteger(StringSubstr(base, sep + 1));
}

// Returns the number of colour writes issued.
int StructureRecolourWalk()
{
    // Same inputs ClassifyLevels (lines 395-400) reads: the walk repaints
    // exactly what a recompute would have stored.
    bool trigOn = IsTriggerLevelsEnabled();
    int baseMult = GetValidatedBaseMultiplier();
    int tr = inpMidZoneTransparency;
    if(tr < 0) tr = 0;
    if(tr > 100) tr = 100;

    int touched = 0;
    int visited = 0;
    for(int i = 0; i < CACHE_HASH_BUCKETS && visited < g_objectCacheSize; i++)
    {
        if(!g_objectCacheHash[i].occupied) continue;
        visited++;
        // P-UI-62: a dead slot is not "nothing painted under this name" - it is a name
        // this chart does not carry at all, and the colour it holds belongs to a
        // PICTURE (the edge-only zone), not to an object. Repainting it would be a
        // terminal write the terminal drops on the floor.
        if(!CacheSlotIsLive(i)) continue;
        const string nm = g_objectCacheHash[i].name;
        if(StringFind(nm, "_Zone_") < 0) continue;         // lines/labels/HTF
        if(StringFind(nm, "_Zone_Center_") >= 0) continue; // mode colour, not structure
        if(StringFind(nm, "_BK_") >= 0) continue;          // independent layer
        int step = StructureZoneStepFromName(nm);
        if(step <= 0) continue;
        // P-UI-131m: the walk repaints through the SAME two owners the paint path
        // uses, or a structure switch would write a trigger band a colour the
        // render never produces (it used to blend the mid-zone transparency into a
        // base that was already faded).
        bool isTrig = (GetHighestStructureLevel(step, g_cachedIntervals) <= 0);
        color zc = PipelineBandBaseColor(step, trigOn, baseMult);
        color want = GetZoneRenderColor(zc, PipelineBandTransparency(isTrig, tr));
        color have = clrNONE;
        if(!CacheGetColor(nm, have)) continue;   // nothing painted under this name
        if(have == want) continue;
        if(!ObjectSetInteger(0, nm, OBJPROP_COLOR, want)) continue;
        CacheSetColor(nm, want);
        touched++;
    }
    return touched;
}
#endif // LEVELPIPE_STRUCTURE_MQH
