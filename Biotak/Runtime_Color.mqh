//+------------------------------------------------------------------+
//| Runtime_Color.mqh - P-SIZE-1500 (2026-11-16)                      |
//| THE EFFECTIVE LINE COLOUR.                                        |
//|                                                                   |
//| ONE OWNER, split out of Runtime_A.mqh at the 1500-line ceiling    |
//| (contract 7): the [08.4] line colour blended toward the chart      |
//| background by the line's own transparency, one cached answer for   |
//| every pipeline line. Included beside Runtime_A by                  |
//| RuntimeSettings.mqh, above every paint path that reads it.         |
//+------------------------------------------------------------------+
#ifndef RUNTIME_COLOR_MQH
#define RUNTIME_COLOR_MQH

//==============================================================================
//==============================================================================
// EFFECTIVE UNIFIED LINE COLOR — [08.4] line color blended toward the chart
// background by the [08.4] line transparency. SINGLE appearance for ALL
// pipeline lines (trigger-subdivision + structure-interval). Independent of
// the trigger overlay switch (T gates only the trigger ZONES in RenderZones).
//==============================================================================
color GetLineRenderColor()
{
    static color s_cachedBase = clrNONE;
    static int s_cachedTransparency = -1;
    static color s_cachedBackground = clrNONE;
    static color s_cachedRenderColor = clrNONE;

    int t = (int)MathMax(0, MathMin(100, g_lineTransparency));
    // Stronger visual fade for line objects:
    // 60 -> 84, 50 -> 75, 30 -> 51
    int tVis = 100 - ((100 - t) * (100 - t)) / 100;
    color bg = (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND);

    if(s_cachedBase == g_lineColor && s_cachedTransparency == tVis && s_cachedBackground == bg) {
        return s_cachedRenderColor;
    }

    s_cachedBase = g_lineColor;
    s_cachedTransparency = tVis;
    s_cachedBackground = bg;

    if(tVis <= 0) {
        s_cachedRenderColor = g_lineColor;
        return s_cachedRenderColor;
    }

    if(tVis >= 100) {
        s_cachedRenderColor = bg;
        return s_cachedRenderColor;
    }

    int fr = ((int)g_lineColor) & 0xFF;
    int fg = (((int)g_lineColor) >> 8) & 0xFF;
    int fb = (((int)g_lineColor) >> 16) & 0xFF;

    int br = ((int)bg) & 0xFF;
    int bgc = (((int)bg) >> 8) & 0xFF;
    int bb = (((int)bg) >> 16) & 0xFF;

    int outR = (fr * (100 - tVis) + br * tVis) / 100;
    int outG = (fg * (100 - tVis) + bgc * tVis) / 100;
    int outB = (fb * (100 - tVis) + bb * tVis) / 100;

    s_cachedRenderColor = (color)(outR | (outG << 8) | (outB << 16));
    return s_cachedRenderColor;
}
#endif // RUNTIME_COLOR_MQH
