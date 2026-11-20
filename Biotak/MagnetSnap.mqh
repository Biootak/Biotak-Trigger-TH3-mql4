//+------------------------------------------------------------------+
//| MagnetSnap.mqh — THE OHLC MAGNET, ONE OWNER.                      |
//|                                                                  |
//| P-TH3-BAND-09 (2026-11-20). The B box («باکس B» = the TH3 base    |
//| band, TH3Tool_Band.mqh) snaps its dragged edge to the candle the  |
//| hand points at: the nearest of that bar's four PRINTED prices —   |
//| High, Low, Open, Close — inside a reach the hand can see.         |
//|                                                                  |
//| WHY A PIXEL REACH AND NOT A PIP COUNT (P-BK-64, measured): the    |
//| hand aims at a wick it can SEE. On a zoomed-out chart ±5 px IS     |
//| ±50 pips, so a pip gate narrower than the eye never fires («مگنت  |
//| درست کار نمی‌کنه»), and on a zoomed-in chart it fires from a      |
//| neighbouring candle. Every shipped magnet utility (MT5's own       |
//| chart magnet, MQL5 «OHLC Magnet», «KT Drawing Tool») does the      |
//| same: a PIXEL proximity to the nearest Open/High/Low/Close. The    |
//| conversion is the chart's own price→Y projection, so nothing here  |
//| assumes a zoom, a timeframe or an instrument.                      |
//|                                                                  |
//| WHY ONE FILE: the same snap is wanted by the B box's own resize and  |
//| by the two-click base mark (both ask `TH3BaseMagnetPrice`); a new    |
//| surface gets the magnet by calling THAT function, never by copying   |
//| the loop. A second copy is a second grid (the P-DRAW-84 lesson one   |
//| layer down).                                                        |
//|                                                                  |
//| COST: reads only, and only on a gesture's own step or its release: |
//| one bar lookup + up to 4 projections. A still chart costs ZERO.    |
//| No logging here — the caller owns its witness (the flushed channel,|
//| never `Print`: P-DRAW-126).                                       |
//+------------------------------------------------------------------+
#ifndef MAGNET_SNAP_MQH
#define MAGNET_SNAP_MQH

//--- which of a bar's four printed prices may win a snap
#define MAGNET_SNAP_HIGH   1
#define MAGNET_SNAP_LOW    2
#define MAGNET_SNAP_OPEN   4
#define MAGNET_SNAP_CLOSE  8
#define MAGNET_SNAP_OHLC   (MAGNET_SNAP_HIGH | MAGNET_SNAP_LOW | MAGNET_SNAP_OPEN | MAGNET_SNAP_CLOSE)

//--- the reach, in pixels: a hand cannot aim finer than this at any zoom,
//--- and a snap must stay local (never across the candle)
#define MAGNET_MIN_PX 8
#define MAGNET_MAX_PX 26

//--- the bar whose OPEN is at or before `t`, or -1 when `t` is not inside a
//--- bar (the future side of the chart, or before the first bar). The band's
//--- right edge often lives in the future, and a future time has no candle to
//--- snap to — an absence is answered as an absence, never invented.
int MagnetBarShift(const datetime t)
{
   if(t <= 0) return -1;
   int shift = iBarShift(_Symbol, 0, t, false);
   if(shift < 0) return -1;
   datetime open = iTime(_Symbol, 0, shift);
   if(open <= 0) return -1;
   if(t < open || t >= open + PeriodSeconds()) return -1;
   return shift;
}

//--- pixels per pip at (t, price) — the LIVE projection, never a fixed ratio
double MagnetPipPx(const datetime t, const double price)
{
   if(t <= 0 || price <= 0.0) return 0.0;
   int x0 = 0, y0 = 0, x1 = 0, y1 = 0;
   if(!ChartTimePriceToXY(0, 0, t, price, x0, y0)) return 0.0;
   double pip = GetCachedPipSize();
   if(pip <= 0.0) pip = Point;
   if(!ChartTimePriceToXY(0, 0, t, price + pip, x1, y1)) return 0.0;
   return MathAbs((double)(y1 - y0));
}

//--- the reach in pixels: the user's sensitivity (pips) through the LIVE scale,
//--- clamped so it is never unreachable and never wild (P-BK-64)
double MagnetGatePx(const datetime t, const double price, const int sensPips)
{
   double gate = MagnetPipPx(t, price) * (double)sensPips;
   if(gate < (double)MAGNET_MIN_PX) gate = (double)MAGNET_MIN_PX;
   if(gate > (double)MAGNET_MAX_PX) gate = (double)MAGNET_MAX_PX;
   return gate;
}

//--- nearest of ONE bar's OHLC to `price`, measured in PIXELS at `t`.
//--- `which` = 0 high · 1 low · 2 open · 3 close · -1 none.
//--- Returns `price` unchanged when nothing is inside `gatePx`.
double MagnetSnapBar(const int shift, const datetime t, const double price,
                     const int mask, const double gatePx,
                     double &distPx, int &which)
{
   distPx = -1.0; which = -1;
   if(shift < 0 || t <= 0 || price <= 0.0) return price;
   double cand[4];
   cand[0] = ((mask & MAGNET_SNAP_HIGH)  != 0) ? iHigh (_Symbol, 0, shift) : 0.0;
   cand[1] = ((mask & MAGNET_SNAP_LOW)   != 0) ? iLow  (_Symbol, 0, shift) : 0.0;
   cand[2] = ((mask & MAGNET_SNAP_OPEN)  != 0) ? iOpen (_Symbol, 0, shift) : 0.0;
   cand[3] = ((mask & MAGNET_SNAP_CLOSE) != 0) ? iClose(_Symbol, 0, shift) : 0.0;
   int cx = 0, cy = 0;
   if(!ChartTimePriceToXY(0, 0, t, price, cx, cy)) return price;
   double best = price, bestPx = -1.0;
   int bestIdx = -1;
   for(int i = 0; i < 4; i++)
   {
      if(cand[i] <= 0.0) continue;   // an absence (no data for that bar) — never invented
      int px = 0, py = 0;
      if(!ChartTimePriceToXY(0, 0, t, cand[i], px, py)) continue;
      double d = MathAbs((double)(py - cy));
      if(bestPx < 0.0 || d < bestPx) { bestPx = d; best = cand[i]; bestIdx = i; }
   }
   if(bestPx < 0.0 || bestPx > gatePx) return price;   // nothing inside the proximity
   distPx = bestPx; which = bestIdx;
   return best;
}

//--- the common call: the bar UNDER `t`, the caller's sensitivity in pips, all
//--- four printed prices. `t` may be a click's time or the cursor's own bar.
double MagnetSnapPriceAt(const datetime t, const double price, const int sensPips,
                         const int mask, double &distPx, int &which)
{
   distPx = -1.0; which = -1;
   int shift = MagnetBarShift(t);
   if(shift < 0) return price;
   double gatePx = MagnetGatePx(t, price, sensPips);
   return MagnetSnapBar(shift, t, price, mask, gatePx, distPx, which);
}

#endif // MAGNET_SNAP_MQH
