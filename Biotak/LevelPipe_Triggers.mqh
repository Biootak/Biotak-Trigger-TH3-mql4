//+------------------------------------------------------------------+
//| LevelPipe_Triggers.mqh - P-SIZE-1500 (2026-11-16)                 |
//| STAGE 5b: THE TRIGGER LINE PAINT.                                  |
//|                                                                   |
//| ONE OWNER, split out of LevelPipe_A.mqh at the 1500-line ceiling  |
//| (contract 7). Creates/updates the horizontal trigger lines and    |
//| owns the step-1 handle's face; it builds no geometry. Included    |
//| between LevelPipe_A (what it reads) and LevelPipe_B (its only     |
//| caller), so the name the pipeline calls resolves unchanged.       |
//+------------------------------------------------------------------+
#ifndef LEVELPIPE_TRIGGERS_MQH
#define LEVELPIPE_TRIGGERS_MQH

void RenderTriggerLines(
    const STriggerLine &lines[],
    const int lineCount,
    const SModeConfig &config,
    const bool makeLines,
    const double vpTop,
    const double vpBottom)
{
    // P-UI-98f: the step-1 handle is picked by GEOMETRY once per render (the
    // line one step from the custom price on each side - see Step1HandlePick),
    // so the face owner below is reached by the same pair the click and drag
    // channels will answer, in every start-point mode (the owner itself makes
    // the handle grabbable in the custom-price mode only).
    string s1AboveName = "", s1BelowName = "";
    Step1HandlePick(lines, lineCount, GetMidpointPrice(g_thStartPointType),
                    StepOverrideFactor() * NaturalFirstStep(),
                    StepOverrideFactorBelow() * NaturalFirstStep(),
                    s1AboveName, s1BelowName);

    // P-UI-66: THE LOOK IS A PAINT PROPERTY. `lines[].clr/lineStyle/lineWidth`
    // are the BUILD's copy of the unified [08.4] look, and they are only correct
    // in the frame that rebuilt the geometry (see PipelineGeometryKey). Painting
    // from them is what made the Lines card's WIDTH and STYLE rows dead: the
    // panel wrote the global, the key stayed equal, the cache served the old
    // array, and the old array painted the old look.
    //
    // Read once per pass - `GetLineRenderColor()` is change-cached internally,
    // and every writer below is already change-guarded against the object cache
    // (`CreateOrUpdateHLine` compares colour/style/width before it writes), so a
    // steady frame still costs zero terminal calls for an unchanged look.
    color           lineClr   = GetLineRenderColor();
    ENUM_LINE_STYLE lineStyle = inpLineStyle;
    int             lineWidth = inpLineWidth;

    // P-PERF-03: record the level prices in the pass that already has them in
    // hand. CheckAlerts() then scans this array instead of walking the chart
    // with 2 x inpMaxLevels ObjectFind/ObjectGetDouble calls per heavy frame.
    // NOTE: recorded BEFORE the viewport cull, so an off-screen level can
    // still alert (the chart holds it; we simply do not paint it).
    AlertCacheReset(g_drawGeneration);

    for(int i = 0; i < lineCount; i++)
    {
        AlertCacheAdd(lines[i].name, lines[i].price, lines[i].logicalStep,
                      lines[i].direction > 0);

        // P-UI-98: the step-1 handle. While ITS gesture is live the line is
        // MT4's to move: nothing on the object (P-BK-15), and the recomputed
        // line price equals the dragged price anyway (it is where F came
        // from) — the settle frame re-asserts it. Keyed on the NAME alone
        // (P-UI-98f): the handle is not always the ladder's rung 1, so a rung
        // number here let the render write the line the hand was holding.
        if(g_s1DragLive && lines[i].name == g_s1DragName)
            continue;

        // ALL pipeline lines (trigger-subdivision AND structure-interval)
        // share the unified [08.4] appearance set in ClassifyLevels. They are
        // drawn whenever the Lines switch (L / g_linesVisible) shows them and
        // are NEVER hidden or restyled by the trigger switch. RenderZones is
        // the ONLY place the trigger overlay hides things — the trigger ZONES.
        // (The old Factor hideLineWhenTriggerOnly inversion is retired: every
        //  mode config leaves it false, and line visibility belongs to L alone.)
        // P-VIEW-01 (2026-09-29) — THE CULL DECIDES PAINT, THE VIEWPORT NEVER OWNS
        // VISIBILITY. This branch used to write OBJ_NO_PERIODS on the line AND its
        // label, i.e. the window HID them, and only the frame that re-evaluated
        // `inViewport` could bring them back. Measured on this machine: the cull
        // window is deliberately allowed to lag P_P4_VP_HYSTERESIS_PCT = 0.20 of the
        // visible range (ExtDraw_A.mqh 105-125) while the geometry signature that
        // decides whether a render runs AT ALL carries that same window
        // (EventHandlers_Calc.mqh 1329-1330). So a level the price walked to could sit
        // hidden through any number of frames — exactly the report «سطوح حذف میشه
        // ولی دیگه نمیاد تا یک تکونی به چارت بدم» — and every window re-derivation
        // flipped the mask on hundreds of objects in ONE frame, which is the flicker
        // that carried the whole chart with it (the card and the countdown are
        // re-created by the same rebuild).
        //
        // The mask is now the OWNER's (F / L / IsIndicatorHidden), asserted exactly as
        // the in-window path asserts it and read-guarded in ApplyTfMaskGuarded — zero
        // writes in steady state, one cache read per object — and this branch only
        // skips the PAINT. The object keeps its price, so when the user scrolls to it
        // MT4 draws it from its own state at its own paint time: nothing to wait for,
        // nothing to flip, no cost on this side (that is the "قبل از کاربر" order).
        long lineTf  = (IsIndicatorHidden() || !g_linesVisible) ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS;
        // P-VIEW-03 (2026-09-29) — THE WINDOW IS NOT AN OWNER OF THE OBJECT, AND A
        // FRAME THAT SKIPS A PAINT IS A LEVEL THAT CAN STAY MISSING.
        //
        // This is where an `if(!inView) { assert mask; continue; }` fence stood (and,
        // before that, an `if(!inView) SetPipelineObjectTimeframesIfExists(...,
        // OBJ_NO_PERIODS)`). Both shapes are the same defect with different clothes:
        // they make the object's EXISTENCE depend on the moment the render happened
        // to run, and nothing guarantees a later frame re-decides it. MEASURED in the
        // user's own chart (2026-09-29, EURUSD M15, this build): the family above the
        // live price was drawn from 1.15185 up to 1.17630 and two rungs at the bottom
        // (1.11520 / 1.11250) were drawn, while the whole band around the price —
        // 1.11520..1.15185, nine rungs on the same 41-pip pitch — was simply ABSENT.
        // A hole in the MIDDLE cannot come from the level list (the ladder is built
        // outward from the centre and is contiguous, and BuildZonesAndLines culls
        // nothing — it only FLAGS `inViewport`), so the band existed in `lines[]` and
        // was skipped here, with no later frame to bring it back after a scale change.
        //
        // The law this restores, and it is the same one the class already follows for
        // zones and labels: THE WINDOW DECIDES NOTHING. Every level the build produced
        // is asserted with the OWNER's mask (F / L / IsIndicatorHidden, read-guarded in
        // ApplyTfMaskGuarded) and painted; MT4 clips what is off the chart itself, and
        // that clipping costs this indicator nothing. "Painted but off-screen" is free;
        // "not painted and back in view" is a hole.
        //
        // Cost, stated: the loop no longer skips, so a level outside the window now
        // runs the same change-guarded `CreateOrUpdateHLine` the in-window ones run —
        // a handful of property reads that write NOTHING when the object already holds
        // those values (P-PERF-51's law), against a full level family (bounded by the
        // ladder's own count, the same number the level list already carries). And it
        // removes the reason for a pan to rebuild anything: with no window term in the
        // frame signature (P-VIEW-02) a scroll now costs zero indicator work AND the
        // picture is complete, which is the "قبل از کاربر" order the user asked for.
        //

        // Use the individual line color instead of config.triggerColor
        if(makeLines) {
            bool isNew = CreateOrUpdateHLine(lines[i].name, lines[i].price,
                                              lineClr, lineStyle, lineWidth,
                                              lines[i].tooltip);
            SetPipelineObjectTimeframesIfExists(lines[i].name, lineTf);   // P-VIEW-01: hoisted, one owner

            // Set mode-specific properties on new objects
            if(isNew) {
                if(config.useObjPropBack) {
                    ObjectSetInteger(0, lines[i].name, OBJPROP_BACK, false);
                }
                if(config.zOrder > 0) {
                    ObjectSetInteger(0, lines[i].name, OBJPROP_ZORDER, config.zOrder);
                }
            }
            // P-UI-98: the face is owned AFTER the creator — CreateOrUpdateHLine
            // writes SELECTABLE=false on every fresh object, so a face write
            // before it landed on nothing and a just-created handle stayed
            // un-grabbable until a topology change re-rendered the family.
            if(lines[i].name == s1AboveName || lines[i].name == s1BelowName)
                Step1HandleOwnFace(lines[i].name, lines[i].price, lines[i].direction,
                                   lineTf, lines[i].tooltip);
        }

        // P-LBL-12 (2026-10-17): THE PIP-DISTANCE LABEL BLOCK STOOD HERE.
        //
        // The user's screenshot pointed at the "+7 | 4161.4" texts and the
        // order was to remove them («این پیپ لیبل ها رو کامل حذف کن») - they
        // were an extra surface per level, and the feature cost one object
        // per rung plus its own row-lift machinery. Both feeders are gone:
        // this level-family block (CreatePipDistanceLabel, deleted from
        // ObjectFunctions) and the High/Low pair's blocks (Labels_A).
        // The build no longer derives per-level label text either (see
        // GetLabelTextForLevel's seat). And the names are out of the ladder
        // sweep's produced set, so the ONE handoff sweep
        // (P-LEVEL-FOREIGN-02) deletes every legacy `<line>_Label` object a
        // previous build left on the chart - the upgrade cleans itself, once.
    }
}
#endif // LEVELPIPE_TRIGGERS_MQH
