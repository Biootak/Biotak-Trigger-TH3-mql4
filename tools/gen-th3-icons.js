// gen-th3-icons.js — premium glassy 32-bit alpha BMP icons for Biotak Trigger TH3.
// Output: ./Files/Icons/*.bmp (embedded into the .ex4 via #resource at compile time).
// BMP format: 32bpp BI_RGB, BGRA (premultiplied alpha), bottom-up rows.
// Rendering engine (4x supersampling + glass skins) derived from the shared
// family project ../ichimoku/tools/gen-icons.js — the visual language of the
// circular menu is identical there. Glyph art below is the TH3 semantic set:
//   zone=trigger/zone levels, chk=visibility check, tl=(legacy) trend arrow,
//   atr=ATR range labels (vertical range bracket + double arrow),
//   dots=TH dotted levels, box=(dead) timeframe-lock padlock, custom=TH3 tool,
//   basemark=the B-key base mark (a box with its middle level),
//   ruler=Base / Knot measurement (replaced the padlock on the ring),
//   htf=HTF candles, pin=price pin, step=step-mode stairs,
//   factor=factor gauge, tools=tools menu, eye=hide/show all.
// Run: node tools/gen-th3-icons.js   (regenerates every BMP in Files/Icons)
// Full deploy (regenerate + compile + sync to every MT4 terminal + verify):
//   powershell -NoProfile -ExecutionPolicy Bypass -File tools/deploy.ps1
'use strict';
const fs = require('fs');
const path = require('path');

// ---------------------------------------------------------------- colors
// Warm Amber Professional Palette — high contrast on both dark & light charts.
// Ring buttons use the orb's dark-glass identity: near-opaque slate core,
// amber accent for ON. Icons stay legible on white AND black charts.
const OFF = [214, 224, 238];   // cool silver: inactive/off
const ON  = [255, 194, 71];    // warm gold: active/selected
const ORB = [255, 225, 120];   // pale amber orb highlight
const CYAN = [255, 171, 0];    // amber accent retained for existing skins
const BADGE_RING = [17, 24, 34];    // deep navy ring

// ---------------------------------------------------------------- shapes
// L    = line segment {x1,y1,x2,y2,w}
// CF   = filled circle {cx,cy,r}
// RF   = filled rect {x1,y1,x2,y2}
// RING = circle ring {cx,cy,r,w}

function seg(x1, y1, x2, y2, w) { return { t: 'L', x1, y1, x2, y2, w }; }
function cfill(cx, cy, r) { return { t: 'CF', cx, cy, r }; }
function rfill(x1, y1, x2, y2) { return { t: 'RF', x1, y1, x2, y2 }; }
function ring(cx, cy, r, w) { return { t: 'RING', cx, cy, r, w }; }
function rect(x1, y1, x2, y2, w) {
  return [seg(x1, y1, x2, y1, w), seg(x2, y1, x2, y2, w), seg(x2, y2, x1, y2, w), seg(x1, y2, x1, y1, w)];
}

function dashSegs(x1, y1, x2, y2, dash, gap, w) {
  const out = [];
  const dx = x2 - x1, dy = y2 - y1;
  const len = Math.hypot(dx, dy);
  if (len <= 0) return out;
  const ux = dx / len, uy = dy / len;
  let t = 0;
  while (t < len) {
    const t1 = Math.min(t + dash, len);
    out.push(seg(x1 + ux * t, y1 + uy * t, x1 + ux * t1, y1 + uy * t1, w));
    t += dash + gap;
  }
  return out;
}

function pl(points, w, color) { return { t: 'PL', pts: points, w, color }; }
function poly(points, color) { return { t: 'POLY', pts: points, color }; }

function arrowArt(x1, y1, x2, y2, w = 2.0, head = 4.0, both = false, color) {
  const out = [seg(x1, y1, x2, y2, w)];
  const a = Math.atan2(y2 - y1, x2 - x1);
  const wing = (x, y, angle) => [
    seg(x, y, x - head * Math.cos(angle - 0.55), y - head * Math.sin(angle - 0.55), w),
    seg(x, y, x - head * Math.cos(angle + 0.55), y - head * Math.sin(angle + 0.55), w),
  ];
  out.push(...wing(x2, y2, a));
  if (both) out.push(...wing(x1, y1, a + Math.PI));
  return color ? out.map(s => Object.assign({ color }, s)) : out;
}

function gearArt(cx = 16, cy = 16, r = 6.2, color) {
  const out = [];
  for (let i = 0; i < 8; i++) {
    const a = i * Math.PI / 4;
    out.push(seg(cx + Math.cos(a) * (r - 0.8), cy + Math.sin(a) * (r - 0.8),
                 cx + Math.cos(a) * (r + 2.6), cy + Math.sin(a) * (r + 2.6), 2.5));
  }
  out.push(ring(cx, cy, r, 2.4), ring(cx, cy, 2.3, 1.8));
  return color ? out.map(s => Object.assign({ color }, s)) : out;
}

// ---------------------------------------------------------------- icon art (32x32 space)
// Semantic icon set — each glyph IS the Ichimoku component it toggles:
//   tenkan : fast conversion wave + momentum arrow + pivot dots
//   kijun  : flat equilibrium base line + centered balance diamond
//   kumo   : two-bump cloud with flat base (the cloud itself)
//   chikou : lagging wave + back-arrow (close shifted back in time)
//   dots   : dotted line style toggle (bold dotted wave + baseline)
//   mtf    : stacked timeframe frames + ichimoku wave inside
//   box    : (legacy) padlock — the retired View-Lock art, NOT a rectangle
//   ruler  : scale bar with ticks — Base / Knot measurement
//   htf    : candlesticks with wicks (higher timeframe)
//   orb    : bow-medallion ingest — tools/orb/orb-bow-master.bgra (built by
//            tools/orb/make-orb-bow.ps1). No yy overlay anymore (retired).
const ART = {
  zone: [
    // Trigger ladder: three price rails on a shared axis, not a filled band.
    seg(5, 7, 5, 25, 1.8),
    seg(5, 8, 27, 8, 2.0), seg(5, 16, 27, 16, 2.0), seg(5, 24, 27, 24, 2.0),
    seg(9, 8, 9, 12, 1.4), seg(16, 16, 16, 20, 1.4), seg(23, 24, 23, 20, 1.4),
  ],
  zones: [
    // Mid-zone band: two dashed boundaries with open side brackets.
    ...dashSegs(6, 10, 26, 10, 3, 2, 1.8),
    ...dashSegs(6, 22, 26, 22, 3, 2, 1.8),
    seg(6, 10, 6, 22, 1.6), seg(26, 10, 26, 22, 1.6),
    seg(3.5, 10, 6, 10, 1.6), seg(3.5, 22, 6, 22, 1.6),
    seg(26, 10, 28.5, 10, 1.6), seg(26, 22, 28.5, 22, 1.6),
  ],
  ssls: [
    // ssls — SS/LS STEP LINES: short (SS) level over long (LS) level with ticks.
    seg(5, 10, 27, 10, 2.2),
    ...dashSegs(5, 22, 27, 22, 2.6, 2.2, 2.0),
    seg(11, 10, 11, 22, 1.4), seg(21, 10, 21, 22, 1.4),
  ],
  chk: [
    // chk — circle with check (visibility / enabled)
    ring(16, 16, 9.0, 2.0),
    seg(11.5, 16.3, 14.4, 19.2, 2.2), seg(14.4, 19.2, 20.6, 12.6, 2.2),
  ],
  tl: [
    // tl — LEGACY rising trend arrow (was the ATR glyph; kept generating so
    // the shipped tl_*.bmp files stay fresh — nothing references them now).
    seg(5, 25, 22, 8, 2.2),
    seg(22, 8, 17.6, 9.4, 1.8), seg(22, 8, 20.6, 12.4, 1.8),
  ],
  atr: [
    // ATR: a measured high/low range beside a compact volatility trace.
    seg(5, 6, 5, 26, 1.8),
    seg(2.5, 6, 8.5, 6, 1.8), seg(2.5, 26, 8.5, 26, 1.8),
    ...arrowArt(5, 8, 5, 24, 1.6, 2.8, true),
    pl([[10, 19], [13, 12], [16, 17], [20, 8], [24, 14], [28, 10]], 1.9),
  ],
  dots: [
    // dots — TH DOTTED LEVELS: three harmonic price levels measured from a
    // left axis, dotted exactly like the TH lines drawn on the chart.
    // (The old dashed-wave-over-baseline was ichimoku heritage — a wave
    // reads as "trend", not as horizontal harmonic levels.)
    seg(4.5, 8, 4.5, 24, 1.8),
    ...dashSegs(8, 9, 27, 9, 2.4, 2.8, 2.0),
    ...dashSegs(8, 16, 27, 16, 2.4, 2.8, 2.0),
    ...dashSegs(8, 23, 27, 23, 2.4, 2.8, 2.0),
  ],
  box: [
    // box — RETIRED ART (DEAD_ART): a PADLOCK (shackle + body + keyhole), drawn
    // for the retired View-Lock ring slot. Nothing builds it any more: the
    // Base/Knot tool borrowed the name `box` back when the lock slot died and
    // therefore shipped a LOCK icon for a measuring tool (2026-09-14). Kept
    // here — not emitted — so a one-line restore stays possible.
    ...rect(9.5, 14.5, 22.5, 25.5, 1.9),
    seg(12.5, 14.5, 12.5, 10.5, 1.9), seg(12.5, 10.5, 19.5, 10.5, 1.9), seg(19.5, 10.5, 19.5, 14.5, 1.9),
    cfill(16, 19.5, 1.7),
  ],
  ruler: [
    // Base / Knot measurement: one horizontal scale with clear graduations.
    ...rect(3.5, 10, 28.5, 22, 1.9),
    seg(8, 10, 8, 15, 1.5), seg(12.5, 10, 12.5, 13.5, 1.4),
    seg(17, 10, 17, 16, 1.5), seg(21.5, 10, 21.5, 13.5, 1.4), seg(26, 10, 26, 15, 1.5),
  ],
  leg: [
    // Leg measure: a three-node leg with a separate vertical range bracket.
    seg(5, 23, 13, 13, 2.1), seg(13, 13, 26, 6, 2.1),
    cfill(5, 23, 2.4), cfill(13, 13, 2.4), cfill(26, 6, 2.4),
    seg(20, 9, 20, 20, 1.5), seg(17, 9, 23, 9, 1.5), seg(17, 20, 23, 20, 1.5),
  ],
  custom: [
    // Legacy TH3 analysis tool: chart axes, a measured leg and two pivots.
    seg(4, 27, 4, 5, 1.4), seg(4, 27, 28, 27, 1.4),
    seg(7, 22, 13, 14, 2.1), seg(13, 14, 18, 18, 2.1), seg(18, 18, 25, 7, 2.1),
    cfill(13, 14, 2.0), cfill(25, 7, 2.0),
  ],
  basemark: [
    // B-key base mark: the committed box with its middle level.
    ...rect(5.5, 8.5, 26.5, 23.5, 1.8),
    seg(5.5, 16, 26.5, 16, 1.6),
    seg(9, 11.5, 9, 20.5, 1.3), seg(23, 11.5, 23, 20.5, 1.3),
    cfill(5.5, 8.5, 1.7), cfill(26.5, 8.5, 1.7),
    cfill(5.5, 23.5, 1.7), cfill(26.5, 23.5, 1.7),
  ],
  htf: [
    // Higher timeframe: two full candles inside a stacked-frame hint.
    ...rect(4, 5, 28, 27, 1.4),
    seg(10, 8, 10, 13, 1.4), rfill(7.5, 13, 12.5, 21), seg(10, 21, 10, 25, 1.4),
    seg(21, 7, 21, 11, 1.4), rfill(18.5, 11, 23.5, 19), seg(21, 19, 21, 24, 1.4),
  ],
  pin: [
    // pin — map pin: halo head, tapered tip, anchor dot
    ring(16, 11.5, 7.5, 2.0),
    seg(10.6, 16.5, 16, 29, 2.4), seg(21.4, 16.5, 16, 29, 2.4),
    cfill(16, 11.5, 2.6),
  ],
  tools: [
    // Tools: an open-end wrench, distinct from the settings gear.
    pl([[8, 25], [18, 15], [22, 11], [20, 7], [22, 4], [27, 7], [24, 11], [20, 14], [11, 23]], 2.6),
    ring(10, 22, 2.5, 1.6),
  ],
  step: [
    // step — step-mode override: ascending staircase
    seg(4.5, 22, 11, 22, 2.1), seg(11, 22, 11, 15.5, 2.1), seg(11, 15.5, 17, 15.5, 2.1),
    seg(17, 15.5, 17, 9, 2.1), seg(17, 9, 23.5, 9, 2.1),
    seg(23.5, 9, 19.4, 10.4, 1.8), seg(23.5, 9, 22.1, 13.1, 1.8),
  ],
  hray: [
    // hray — horizontal ray: anchor dot left, line running right with arrow tip
    cfill(6, 16, 2.6),
    seg(9.5, 16, 25, 16, 2.1),
    seg(25, 16, 20.8, 13.6, 1.8), seg(25, 16, 20.8, 18.4, 1.8),
  ],
  path: [
    // path — polyline through three vertices with dots
    seg(5, 23, 12, 11, 2.1), seg(12, 11, 20, 19, 2.1), seg(20, 19, 27, 7, 2.1),
    cfill(5, 23, 2.2), cfill(12, 11, 2.2), cfill(20, 19, 2.2), cfill(27, 7, 2.2),
  ],
  scale: [
    // Chart scale: a vertical price axis with right-side graduations.
    seg(9, 4, 9, 28, 2.0),
    seg(9, 7, 15, 7, 1.6), seg(9, 11, 13, 11, 1.4),
    seg(9, 16, 15, 16, 1.6), seg(9, 20, 13, 20, 1.4), seg(9, 25, 15, 25, 1.6),
    pl([[18, 22], [21, 16], [24, 18], [28, 10]], 1.7),
  ],
  eye: [
    // OFF = visible. The ON face adds a slash below because ON means hidden.
    seg(3.6, 16, 8.6, 10.9, 1.9), seg(8.6, 10.9, 16, 8.0, 1.9),
    seg(16, 8.0, 23.4, 10.9, 1.9), seg(23.4, 10.9, 28.4, 16, 1.9),
    seg(3.6, 16, 8.6, 21.1, 1.9), seg(8.6, 21.1, 16, 24.0, 1.9),
    seg(16, 24.0, 23.4, 21.1, 1.9), seg(23.4, 21.1, 28.4, 16, 1.9),
    ring(16, 16, 4.9, 1.8),
    cfill(16, 16, 2.0),
  ],
  sessions: [
    // sessions — P-SESS (2026-10-17): the Sessions Zones ring/Tools cell.
    // A clock face — the world clock the feature draws on: session boxes and
    // their countdown ride the chart's own clock, and card 15's strip mark is
    // the same clock idea. ONE shape in two inks, like every toggle: silver
    // OFF = sessions hidden, amber ON = the master switch is on. No other cell
    // wears a ring with two hands at 28px (eye's ring is concentric iris).
    ring(16, 16, 10.0, 2.0),
    seg(16, 16, 16, 9.2, 1.9),       // minute hand, straight up
    seg(16, 16, 20.9, 19.3, 1.9),    // hour hand, toward 4 o'clock
    cfill(16, 16, 1.7),              // hub
  ],
  factor: [
    // factor — factor override: dial/gauge with needle
    ring(16, 16, 7.2, 2.0),
    seg(16, 16, 20.8, 11.2, 2.4),
    cfill(16, 16, 2.2),
  ],
};
const EYE_HIDDEN_SLASH = [seg(5, 26, 27, 6, 2.6)];

// ---------------------------------------------------------------- Base Box MINI strip icons
// R-BKSTRIP 2026-09-07 — TradingView-style icon set for the floating strip
// (item 13), modeled on TV's floating drawing toolbar: WHITE rounded strip
// (bk_strip.bmp) with dark outlined glyphs (bk_*). Files:
//   bk_bucket       : paint-bucket fill-color button (opens the color popover)
//   bk_style0..4    : border line-style glyphs (button + dropdown rows)
//   bk_w1..5        : border width glyphs (line + end ticks, thickness 1..5)
//   bk_lock_off     : OPEN padlock (unlocked)
//   bk_lock_on      : closed padlock, amber-filled body (locked)
//   bk_lock_on_g    : closed padlock in ACCENT ink — the ON toggle's own face
//                     (P-DRAW-47: the ON chip is a wash, so the ink is the accent)
//   bk_del          : outlined trash can
//   bk_more         : three horizontal dots (full-settings menu)
//   bk_chev         : small down-chevron (STYLE/WIDTH ▾ selectors — a text
//                     "▼" label renders as "?" in MT4/Wine fonts, so the
//                     chevron is a bitmap like every other strip glyph)
//   bk_dds          : WIDE obsidian dropdown popover (STYLE menu — fits
//                     "Dash-Dot-Dot" with headroom, content 216x192)
//   bk_ddw          : NARROW obsidian dropdown popover (WIDTH menu —
//                     short "Npx" rows only, content 120x192)
// Obsidian 2026-09-11 — the strip left the white TV family with the cards:
// light icon ink on the dark glass (was near-black on white).
const BK_DARK = [218, 228, 242];        // cool silver ink for the obsidian strip
const BK_AMBER = [255, 194, 71];      // selected/locked accent
const BK_STYLES = [
  [ seg(4, 16, 28, 16, 3.0) ],
  [ ...dashSegs(4, 16, 28, 16, 4.2, 3.0, 2.6) ],
  [ cfill(7, 16, 1.9), cfill(13.5, 16, 1.9), cfill(20, 16, 1.9), cfill(26.5, 16, 1.9) ],
  [ ...dashSegs(4, 16, 17, 16, 4.2, 3.0, 2.6), cfill(24, 16, 2.0) ],
  [ ...dashSegs(4, 16, 12, 16, 4.2, 3.0, 2.6), cfill(19.5, 16, 1.9), cfill(26, 16, 1.9) ],
];
function bkWidthArt(n) {
  // A vertical stroke makes width readable without echoing the horizontal ray samples.
  return [seg(16, 6, 16, 26, 1.2 + (n - 1) * 1.15)];
}
const BK_BUCKET = [
  seg(7.5, 9.5, 24.5, 9.5, 1.9),                  // rim
  seg(9.5, 9.5, 12.5, 18.5, 1.9),                 // left wall
  seg(12.5, 18.5, 19.5, 18.5, 1.9),               // bottom
  seg(19.5, 18.5, 22.5, 9.5, 1.9),                // right wall
  cfill(20.8, 21.2, 1.7),                         // falling droplet
];
// TV-parity 2026-09-07 — pencil = BORDER color button (TV's border-color tool
// is the pencil with a color underline; the dynamic underline bar itself is a
// PnlSetRect drawn under this glyph, recolored live in BkMiniRefresh).
const BK_PENCIL = [
  seg(7.5, 24.5, 10.5, 21.5, 2.4),                // tip point
  seg(10.5, 21.5, 21.0, 11.0, 3.4),               // wooden shaft
  seg(21.0, 11.0, 24.5, 7.5, 3.0),                // eraser cap
  seg(19.2, 12.8, 22.8, 9.2, 1.2),                // ferrule band
];
// TV-parity 2026-09-07 — "T" = TEXT button (TV's text-color tool). Bold serif
// T; the dynamic text-color underline is a live PnlSetRect like the pencil.
const BK_TEXT = [
  seg(8.5, 8.0, 23.5, 8.0, 3.2),                  // top bar
  seg(16.0, 8.0, 16.0, 24.0, 3.2),                // stem
];
const BK_LOCK_OFF = [   // OPEN padlock — shackle floats above the body (gap)
  ...rect(9.5, 15.5, 22.5, 24.5, 2.2),
  seg(11.5, 14.5, 11.5, 9.5, 2.2), seg(11.5, 9.5, 20.5, 9.5, 2.2), seg(20.5, 9.5, 20.5, 14.5, 2.2),
  cfill(16, 19.5, 1.9),
];
const BK_LOCK_ON = [   // CLOSED padlock, shackle meets the body; amber body
  { ...rfill(10.5, 16.5, 21.5, 23.5), color: BK_AMBER },
  ...rect(9.5, 15.5, 22.5, 24.5, 2.2),
  seg(12.5, 15.5, 12.5, 10.5, 2.2), seg(12.5, 10.5, 19.5, 10.5, 2.2), seg(19.5, 10.5, 19.5, 15.5, 2.2),
];
const BK_DEL = [   // outlined trash can (TV style)
  seg(8, 10.5, 24, 10.5, 2.4),
  ...rect(13.5, 7.5, 18.5, 10.5, 2.0),
  ...rect(10.5, 13.5, 21.5, 24.5, 2.2),
  seg(13, 16.5, 13, 21.5, 1.7), seg(16, 16.5, 16, 21.5, 1.7), seg(19, 16.5, 19, 21.5, 1.7),
];
const BK_MORE = [   // three horizontal dots (TV "more")
  cfill(8.5, 16, 2.1), cfill(16, 16, 2.1), cfill(23.5, 16, 2.1),
];
const BK_CHEV = [   // down-chevron for the STYLE/WIDTH ▾ selector buttons
  seg(8.0, 12.5, 16.0, 20.0, 4.2),
  seg(16.0, 20.0, 24.0, 12.5, 4.2),
];
// P-BK-111 (2026-10-09) - DIRECTION FLIP: a vertical TWO-HEADED arrow. It is the
// one shape that says «this bit can go both ways» with no caption: a single head
// reads as «go up» (a fixed side), which is the opposite of what the cell does.
// It sits on the strip's own 24px grid like every other bk_* glyph.
const BK_DIRFLIP = [   // up/down double arrow - the side is the user's to turn
  seg(16, 5.5, 16, 22.5, 2.6),                        // shaft
  seg(10.5, 11.0, 16, 5.5, 2.6), seg(16, 5.5, 21.5, 11.0, 2.6),   // up head
  seg(10.5, 17.0, 16, 22.5, 2.6), seg(16, 22.5, 21.5, 17.0, 2.6), // down head
];
// P-DRAW-13 (2026-09-23) — DrawStrip V6 icon set: the strip is icon-only, so
// every value/toggle/action needs a face. State-carrying families vary per
// value (ray0..3 like w/style); pure glyphs are one raster and the gold face
// carries the state. 16px for in-cell value samples, 24px for glyphs.
const BK_RAYS = [
  [ seg(5, 16, 27, 16, 2.8), seg(5, 11, 5, 21, 1.8), seg(27, 11, 27, 21, 1.8) ],
  [ cfill(5, 16, 2.2), ...arrowArt(8, 16, 28, 16, 2.6, 4.0) ],
  [ cfill(27, 16, 2.2), ...arrowArt(24, 16, 4, 16, 2.6, 4.0) ],
  [ ...arrowArt(5, 16, 27, 16, 2.6, 4.0, true) ],
];
const BK_GLYPH = [   // character-code control: code brackets around a mark
  seg(10, 7, 4, 16, 2.2), seg(4, 16, 10, 25, 2.2),
  seg(22, 7, 28, 16, 2.2), seg(28, 16, 22, 25, 2.2),
  poly([[16, 9], [20, 16], [16, 23], [12, 16]], null),
];
const BK_LEVELS = [   // editable level list: three rows with selection nodes
  cfill(7, 8, 2.0), seg(12, 8, 27, 8, 2.0),
  cfill(7, 16, 2.0), seg(12, 16, 23, 16, 2.0),
  cfill(7, 24, 2.0), seg(12, 24, 27, 24, 2.0),
  seg(23, 13, 25, 15, 1.4), seg(25, 15, 29, 11, 1.4),
];
const BK_GEAR = gearArt(16, 16, 6.4);
// P-UI-131: the General Settings icon. The gear shape above already existed for
// the strip's "..." cell (bk_gear.bmp); the ring family needs its own ON/OFF
// pair at 28px, so it is folded into ART under its own name.
ART.gear = BK_GEAR;
const BK_GRIP = [   // six-dot drag handle
  cfill(12, 8, 2.0), cfill(20, 8, 2.0),
  cfill(12, 16, 2.0), cfill(20, 16, 2.0),
  cfill(12, 24, 2.0), cfill(20, 24, 2.0),
];
const BK_COPY = [   // duplicate: two documents, the front one with text lines
  ...rect(5, 5, 19, 21, 2.0),
  pl([[19, 5], [23, 9], [27, 9], [27, 25], [11, 25], [11, 21]], 2.0),
  seg(14, 13, 24, 13, 1.5), seg(14, 17, 22, 17, 1.5), seg(14, 21, 20, 21, 1.5),
];
const BK_UNDO = [   // single-step undo: left arrow
  seg(13.5, 7.5, 6.5, 14.5, 2.8),
  seg(6.5, 14.5, 13.5, 21.5, 2.8),
  seg(6.5, 14.5, 25.5, 14.5, 2.8),
];

// --- orb center art: bow-medallion ingest (NOT procedural) ---
// Single source of truth: tools/orb/orb-bow-master.bgra — 72x72 premultiplied
// BGRA top-down bytes built by tools/orb/make-orb-bow.ps1 from the artwork
// (circle-cropped, checkerboard removed, black-lifted for dark charts).
// P-ICONS-05: the retired yy overlay object is gone from the MQL side, so
// yy.bmp is no longer generated at all — the orb is ONE 72px image.
const ORB_MASTER_SIZE = 72;
// Shared ingest for the TWO orb states (the preview's .orb / .orbtext split):
//   closed -> orb_bg.bmp   (the bow medallion)      make-orb-bow.ps1
//   open   -> orb_word.bmp (the same disc + "TRex") make-orb-word.ps1
// Both masters are the same 72x72 premultiplied top-down BGRA, built by
// ingesting the bow artwork, so the two states share one chrome and the orb
// only changes in the middle (P-ICONS-04/05).
function orbMasterFrom(file, script) {
  const master = path.join(__dirname, 'orb', file);
  if (!fs.existsSync(master))
    throw new Error('missing ' + master + ' — run powershell -File tools/orb/' + script + ' first');
  const m = fs.readFileSync(master);
  if (m.length !== ORB_MASTER_SIZE * ORB_MASTER_SIZE * 4)
    throw new Error(file + ' bad size: ' + m.length + ' (want ' + (ORB_MASTER_SIZE * ORB_MASTER_SIZE * 4) + ')');
  return Buffer.from(m);
}
function orbSkinFromMaster() {
  return orbMasterFrom('orb-bow-master.bgra', 'make-orb-bow.ps1');
}
function orbWordFromMaster() {
  return orbMasterFrom('orb-word-master.bgra', 'make-orb-word.ps1');
}

// --- the hover chip's FACE art (P-UI-120) ---
// Single source of truth: tools/orb/tip-face-master.bgra, ingested by
// tools/orb/make-tip-face.ps1 from the user's own calligraphy banner
// (tools/orb/tip-face-src.png - the Persian 'Trigger Price Action' plate, keyed out
// of its PAINTED checkerboard into real alpha and baked at chip size, since MT4
// crops a bitmap label instead of scaling it). It is NOT square like the orb pair,
// so the byte length is checked against the pair of numbers the MQL side also sizes
// the object with (BiotakMenu's CIRC_TIP_FACE_W/H) - a re-bake at another size fails
// HERE, loudly, instead of drawing a cropped face on a chart.
const TIP_FACE_W = 200;
const TIP_FACE_H = 76;
function tipFaceFromMaster() {
  const master = path.join(__dirname, 'orb', 'tip-face-master.bgra');
  if (!fs.existsSync(master))
    throw new Error('missing ' + master + ' - run: powershell -NoProfile -ExecutionPolicy Bypass -File tools\\orb\\make-tip-face.ps1');
  const m = fs.readFileSync(master);
  if (m.length !== TIP_FACE_W * TIP_FACE_H * 4)
    throw new Error('tip-face-master.bgra is ' + m.length + ' bytes, not ' +
                    TIP_FACE_W + 'x' + TIP_FACE_H + 'x4 - re-bake and update TIP_FACE_W/H here AND CIRC_TIP_FACE_W/H in BiotakMenu.mqh');
  return { w: TIP_FACE_W, h: TIP_FACE_H, buf: Buffer.from(m) };
}

// --- P-UI-126: ONE MASTER, ONE FACE. The chip no longer turns: it opens ABOVE the orb
// while there is room, else at its own place (BiotakMenu's own home, the chart's middle
// by default), so ONE orientation is the whole art. P-UI-123's derived sides are gone
// with the shapes that needed them - a rotated raster carries the Persian calligraphy
// SIDEWAYS and MT4 cannot turn it back (a label takes no angle, error 230, and a bitmap
// label is cropped, never scaled). The single number BiotakMenu places by is
// CIRC_TIP_FACE_INSET (18 px, the band's own row-57 hug line) - a re-bake that moved
// that line fails the size check above, instead of drawing a gap nobody can name.
function tipFaceArt() {
  return [{ name: 'tip_face.bmp', ...tipFaceFromMaster() }];
}

const BADGE_ART = [
  { ...cfill(16, 16, 15), color: CYAN },
  { ...ring(16, 16, 13.5, 3), color: BADGE_RING },
];

// ---------------------------------------------------------------- rasterizer
function distSeg(px, py, x1, y1, x2, y2) {
  const dx = x2 - x1, dy = y2 - y1;
  const l2 = dx * dx + dy * dy;
  if (l2 <= 0) return Math.hypot(px - x1, py - y1);
  let t = ((px - x1) * dx + (py - y1) * dy) / l2;
  t = Math.max(0, Math.min(1, t));
  return Math.hypot(px - (x1 + t * dx), py - (y1 + t * dy));
}

function contains(sh, x, y) {
  if (sh.t === 'L')  return distSeg(x, y, sh.x1, sh.y1, sh.x2, sh.y2) <= sh.w / 2;
  if (sh.t === 'CF') return Math.hypot(x - sh.cx, y - sh.cy) <= sh.r;
  if (sh.t === 'RF') return x >= sh.x1 && x <= sh.x2 && y >= sh.y1 && y <= sh.y2;
  if (sh.t === 'RING') return Math.abs(Math.hypot(x - sh.cx, y - sh.cy) - sh.r) <= sh.w / 2;
  // R-PANELCHIP: flattened SVG glyph geometry (tools/svgpath.js)
  if (sh.t === 'PL') {
    const p = sh.pts;
    for (let i = 1; i < p.length; i++)
      if (distSeg(x, y, p[i - 1][0], p[i - 1][1], p[i][0], p[i][1]) <= sh.w / 2) return true;
    return false;
  }
  if (sh.t === 'POLY') {
    let inside = false;
    const p = sh.pts;
    for (let a = 0, b = p.length - 1; a < p.length; b = a++) {
      const xi = p[a][0], yi = p[a][1], xj = p[b][0], yj = p[b][1];
      if ((yi > y) !== (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
    }
    return inside;
  }
  return false;
}

function render(outSize, shapes, color) {
  const S = 32, SS = 4, N = SS * SS;
  const buf = Buffer.alloc(outSize * outSize * 4);
  for (let py = 0; py < outSize; py++) {
    for (let px = 0; px < outSize; px++) {
      let hits = 0, r = 0, g = 0, b = 0;
      for (let sy = 0; sy < SS; sy++) {
        for (let sx = 0; sx < SS; sx++) {
          const x = (px + (sx + 0.5) / SS) * S / outSize;
          const y = (py + (sy + 0.5) / SS) * S / outSize;
          let col = null;
          for (const sh of shapes) if (contains(sh, x, y)) col = sh.color || color;
          if (col) { hits++; r += col[0]; g += col[1]; b += col[2]; }
        }
      }
      const idx = (py * outSize + px) * 4;
      buf[idx]     = Math.round(b / N);          // B (premultiplied)
      buf[idx + 1] = Math.round(g / N);          // G
      buf[idx + 2] = Math.round(r / N);          // R
      buf[idx + 3] = Math.round(hits / N * 255); // A
    }
  }
  return buf;
}

// ---------------------------------------------------------------- fx rasterizer (skins)
// pixelFn(x, y) returns a PREMULTIPLIED [r,g,b,a] sample in output-pixel space.
function renderFx(outSize, pixelFn) {
  return renderFxWH(outSize, outSize, pixelFn);
}

function renderFxWH(w, h, pixelFn) {
  const SS = 4, N = SS * SS;
  const buf = Buffer.alloc(w * h * 4);
  for (let py = 0; py < h; py++) {
    for (let px = 0; px < w; px++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let sy = 0; sy < SS; sy++) {
        for (let sx = 0; sx < SS; sx++) {
          const c = pixelFn(px + (sx + 0.5) / SS, py + (sy + 0.5) / SS);
          if (c) { r += c[0]; g += c[1]; b += c[2]; a += c[3]; }
        }
      }
      const idx = (py * w + px) * 4;
      buf[idx]     = Math.round(b / N);
      buf[idx + 1] = Math.round(g / N);
      buf[idx + 2] = Math.round(r / N);
      buf[idx + 3] = Math.round(a / N);
    }
  }
  return buf;
}

const clamp01 = v => (v < 0 ? 0 : v > 1 ? 1 : v);
const lerp = (a, b, t) => a + (b - a) * t;

// premultiplied rgba helper
function pm(rgb, a) { return [rgb[0] * a / 255, rgb[1] * a / 255, rgb[2] * a / 255, a]; }
// "src over dst", premultiplied inputs
function over(dst, src) {
  const sa = src[3] / 255;
  const k = 1 - sa;
  return [src[0] + dst[0] * k, src[1] + dst[1] * k, src[2] + dst[2] * k, src[3] + dst[3] * k];
}

// Gaussian halo around a circle (glow for ON/orb, drop shadow for OFF)
function halo(x, y, cx, cy, r, sigma, peak, rgb, dy = 0) {
  const d = Math.hypot(x - cx, y - (cy + dy));
  const q = (d - r) / sigma;
  const a = peak * Math.exp(-q * q);
  if (a < 0.5) return null;
  return pm(rgb, a);
}

// Vertical gradient fill inside a circle
function gradCircle(x, y, cx, cy, r, top, bot) {
  const d = Math.hypot(x - cx, y - cy);
  if (d > r) return null;
  const t = clamp01((y - (cy - r)) / (2 * r));
  return pm(lerpColor(top, bot, t), Math.round(lerp(top[3], bot[3], t)));
}
function lerpColor(a, b, t) {
  return [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
}

// 1px circle border band
function circleBorder(x, y, cx, cy, r, rgb, a, w = 1.4) {
  const d = Math.hypot(x - cx, y - cy);
  if (Math.abs(d - r) > w / 2) return null;
  return pm(rgb, a);
}

// Rounded-rect SDF distance (negative inside)
function rrSdf(x, y, cx, cy, hw, hh, rad) {
  const qx = Math.abs(x - cx) - (hw - rad);
  const qy = Math.abs(y - cy) - (hh - rad);
  const ox = Math.max(qx, 0), oy = Math.max(qy, 0);
  return Math.hypot(ox, oy) + Math.min(Math.max(qx, qy), 0) - rad;
}

// --- circ_off.bmp / circ_on.bmp (44) + circ_off_<s>.bmp / circ_on_<s>.bmp
// (43/39/35/32/30): the ring item's circle — canvas = BUTTON SIDE + 4px glow
// margin on every side. P-UI-162: MT4 blits a bitmap-label's BMP 1:1 from the
// object's top-left and CLIPS it at XSIZE/YSIZE (never scales), so canvas != box
// is a CUT disc — the shipped 52px canvas inside the taper's smaller box read as
// rounded squares (2026-10-17). The files.push block below bakes one pair per
// side CircBtnSizeForN can return.
// Dark-glass skin (matches the orb): near-opaque slate core reads on BOTH
// white and dark charts. off  = slate glass + light rim + top sheen + shadow
//                               on  = same base + amber tint + amber border/glow
function circSkin(on, s = 44) {
  const S = s + 8, c = S / 2, r = s / 2;
  // P-UI-201: the halo must DIE before the canvas edge. MEASURED 2026-10-22: the
  // border alpha of every circ_*.bmp was 29..87 (off) / 29..104 (on) — MT4 clips a
  // bitmap label at its box, so the cut glow drew four STRAIGHT edges around the
  // disc and the seat read as a rounded SQUARE on a light chart («بعضی وقتا»: the
  // ON seats' cyan rim cut hardest). A radial window at rmax (inside the 4px
  // margin) keeps the inner glow untouched and the silhouette circular.
  const rmax = r + 2.8;
  const win = (x, y) => clamp01((rmax - Math.hypot(x - c, y - c)) / 0.9);
  return renderFx(S, (x, y) => {
    let col = [0, 0, 0, 0];
    const s = halo(x, y, c, c, r, 3.5, 89, [0, 0, 0], 3);        // drop shadow
    if (s) { const k = win(x, y); if (k > 0) col = over(col, [s[0] * k, s[1] * k, s[2] * k, s[3] * k]); }
    if (on) {
      const g = halo(x, y, c, c, r, 3.2, 85, CYAN);               // amber glow
      if (g) { const k = win(x, y); if (k > 0) col = over(col, [g[0] * k, g[1] * k, g[2] * k, g[3] * k]); }
    }
    const f = gradCircle(x, y, c, c, r,
      on ? [74, 62, 36, 244] : [62, 72, 92, 244],                 // warm/slate top
      on ? [28, 23, 14, 250] : [17, 22, 33, 250]);                // dark bottom
    if (f) col = over(col, f);
    if (on) {
      const t = gradCircle(x, y, c, c, r,
        [CYAN[0], CYAN[1], CYAN[2], 92], [CYAN[0], CYAN[1], CYAN[2], 26]);
      if (t) col = over(col, t);                                  // amber tint
    }
    const sheen = gradCircle(x, y, c, c - 2, r - 1.8,
      [255, 255, 255, on ? 30 : 50], [255, 255, 255, 0]);         // top glass sheen
    if (sheen) col = over(col, sheen);
    const b = circleBorder(x, y, c, c, r,
      on ? CYAN : [235, 241, 250], on ? 245 : 88, on ? 2.0 : 1.4);
    if (b) col = over(col, b);
    return col[3] > 0 ? col : null;
  });
  return { w: CW, h: CH, buf };
}

// --- pnl_cardfade.bmp : the narrow card's 26px `.fade` wash as its OWN
//     transparent overlay, at full card width (PNL_W + 2*PNL_MARGIN).
// ICON-DIET 2026-09-27. Baking it in cost ten skins (pnl_card1f..10f = 4.71 MB,
// 34% of the payload) that differed from their plain twins in 26 rows. The wide
// body already carries the same wash as an overlay (pnl_cardWfade → "cardf"), so
// this is that mechanism at narrow width, and the same pixels: over(body,
// pm(CARD_BOT, a)) and MT4 compositing a premultiplied wash of alpha a are one
// operation. Cost: +1 object, on the 5 PnlCardFade cards only, one card open.
function cardFadeWash() {
  const W = PNL_W + 2 * PNL_MARGIN, H = PNL_FADE_H;
  const buf = renderFxWH(W, H, (x, y) => {
    // P-DRAW-47: THE WASH BELONGS TO THE CARD FACE. The overlay is blitted at
    // px-PNL_MARGIN with the FULL card width (BiotakPanels.mqh, PnlCardFade
    // block), so an unmasked margin paints a dark bar OUTSIDE both card edges:
    // measured on the shipped file, x=0 and x=339 read (9,11,14) alpha 127 —
    // invisible on a dark chart, a black ledge across a light one. The wide
    // body never had it: its fade is a slice of the body, so it carries the
    // body's own margin shadow (x=0 alpha 0).
    if (x < PNL_MARGIN || x >= PNL_MARGIN + PNL_W) return null;
    const u = clamp01(y / (H - 1));
    const a = Math.round(235 * u);
    return a < 0.5 ? null : pm(CARD_BOT, a);
  });
  return { w: W, h: H, buf };
}

// --- orb_bg.bmp : 72x72 bow-medallion, embedded from tools/orb/orb-bow-master.bgra
// (ingested artwork — see orbSkinFromMaster above, NOT a procedural skin)
function orbSkin() { return orbSkinFromMaster(); }

// --- badge.bmp : 12x12 GEAR icon (uniform settings affordance on every item)
// Amber cog with dark navy outline + hub — legible on white AND dark charts.
function badgeSkin() {
  const S = 12, c = 6, TEETH = 8;
  const Rbody = 3.3, H = 1.7, hole = 1.5;
  return renderFx(S, (x, y) => {
    const dx = x - c, dy = y - c;
    const d = Math.hypot(dx, dy);
    if (d > Rbody + H + 0.4) return null;
    const a = Math.atan2(dy, dx);
    const tooth = Math.pow(Math.abs(Math.cos(TEETH * a)), 1.4);
    const edge = Rbody + H * tooth;
    if (d <= hole) return pm(BADGE_RING, 255);              // dark center hub
    if (d <= edge) {
      if (d >= edge - 0.7) return over(pm(BADGE_RING, 235), pm(CYAN, 90)); // dark rim
      return pm(CYAN, 255);                                 // amber body
    }
    return null;
  });
}

// --- knob.bmp : 14x14 slider thumb, accent amber circle (preview range thumb)
function knobSkin() {
  const S = 14, c = 7, r = 6;
  return renderFx(S, (x, y) => {
    const d = Math.hypot(x - c, y - c);
    if (d > r) return null;
    let col = pm(CYAN, 255);
    if (Math.abs(d - 5.4) <= 0.7) col = over(col, pm([170, 110, 0], 255));
    return col;
  });
}

// --- chk_on.bmp / chk_off.bmp : 16x16 rounded checkbox (preview .prow checkbox)
function checkSkin(on) {
  const S = 16;
  return renderFx(S, (x, y) => {
    const d = rrSdf(x, y, 8, 8, 7, 7, 4);
    if (d > 0.7) return null;
    let col;
    if (on) {
      col = pm(CYAN, 255);
      const d1 = distSeg(x, y, 4.4, 8.4, 6.9, 10.9, 2.0);
      const d2 = distSeg(x, y, 6.9, 10.9, 11.6, 5.4, 2.0);
      if (Math.min(d1, d2) <= 1.0) col = over(col, pm(BADGE_RING, 255));
      if (d > -0.4) col = over(col, pm([255, 255, 255], 90)); // subtle edge
    } else {
      col = pm([42, 52, 66], 235);
      if (d > -0.8) col = over(col, pm([255, 255, 255], 64));
    }
    return col;
  });
}

// ---------------------------------------------------------------- settings-panel skins (v3)
// Obsidian Gold — the panel_all_redesign_preview.html card language (2026-09-11).
// The settings cards left the TV-white family: dark body, 14px corners, hairline
// row dividers, deep drop shadow. Geometry is UNCHANGED
// (PNL_W/HEAD/ROW/FOOT/MARGIN) so no .mqh coordinate moves — only paint.
//   .card { width:312px; border-radius:14px;
//           background:linear-gradient(180deg,#1E242F,#171C25 52%,#12161D);
//           border:1px solid #2C3444;
//           box-shadow:0 28px 62px rgba(0,0,0,.70), inset 0 1px 0 rgba(255,255,255,.075) }
//   .row { border-top:1px solid rgba(255,255,255,.055) }
const PNL_W = 312;          // card width (content area)
// WIDE-CARDS contract (2026-09-11): PNL_WIDE_WEL = PNL_WIDE_WEL in
// Biotak/BiotakPanels.mqh (624 = two full 312 slots: 16+280+16|16+280+16).
// Change together — the MQL blits cardW+2*MARGIN and a wrong canvas leaves
// bare background. P-UI-25: 608 let right-column glow pads bleed past the
// card edge, so the card is two whole slots, not 608.
const PNL_WIDE_WEL = 624;
const PNL_HEAD_H = 56;
const PNL_ROW_H = 42;       // TV-dense single-line rows (matches BiotakPanels.mqh)
// ICON-DIET 2026-09-27: the .fade wash height, as its OWN overlay (see
// cardFadeWash below). Must equal the MQL's PNL_FADE_H (BiotakPanels.mqh:645).
const PNL_FADE_H = 26;
const PNL_FOOT_H = 48;
const PNL_MARGIN = 14;      // baked-in shadow margin around the card
const PNL_RAD = 14;         // .card border-radius

const CARD_TOP = [0x1E, 0x24, 0x2F];   // #1E242F
const CARD_MID = [0x17, 0x1C, 0x25];   // #171C25  (at 52%)
const CARD_BOT = [0x12, 0x16, 0x1D];   // #12161D
const CARD_BD  = [0x2C, 0x34, 0x44];   // #2C3444
const HAIR_A   = 14;                   // rgba(255,255,255,.055) * 255
const CARD_SHADOW = [6, 9, 14];        // near-black shadow tint

// 3-stop vertical gradient, exactly the preview's stops.
function cardGrad(t) {
  if (t <= 0.52) {
    const u = t / 0.52;
    return [lerp(CARD_TOP[0], CARD_MID[0], u), lerp(CARD_TOP[1], CARD_MID[1], u), lerp(CARD_TOP[2], CARD_MID[2], u)];
  }
  const u = (t - 0.52) / 0.48;
  return [lerp(CARD_MID[0], CARD_BOT[0], u), lerp(CARD_MID[1], CARD_BOT[1], u), lerp(CARD_MID[2], CARD_BOT[2], u)];
}

// --- pnl_cardN.bmp / pnl_cardW{N}.bmp : Obsidian-Gold card incl. shadow,
//     14px corners and the hairline row/footer dividers the preview draws
//     with border-top. wide=true bakes the 608px two-column card.
function pnlCardSkin(rows, fade, wide) {
  const W = wide ? PNL_WIDE_WEL : PNL_W;
  const H = PNL_HEAD_H + rows * PNL_ROW_H + PNL_FOOT_H;
  const CW = W + 2 * PNL_MARGIN, CH = H + 2 * PNL_MARGIN;

  // .fade — 26px band hugging the footer, transparent -> rgba(18,22,29,.92).
  // Only the preview's scrollable cards carry it (CARDS[].fade), so it is a
  // per-skin OPTION: PnlCardFade() picks pnl_card<N>f.bmp for those cards.
  const fadeTop = H - PNL_FOOT_H - 26, fadeBot = H - PNL_FOOT_H;

  // hairline y positions (card-local): header/rows + each row seam + rows/footer
  const seams = [PNL_HEAD_H];
  for (let k = 1; k < rows; k++) seams.push(PNL_HEAD_H + k * PNL_ROW_H);
  seams.push(H - PNL_FOOT_H);

  const buf = renderFxWH(CW, CH, (x, y) => {
    const cx = x - PNL_MARGIN, cy = y - PNL_MARGIN;
    let col = [0, 0, 0, 0];

    // drop shadow: silhouette nudged down, blurred. The baked margin is only
    // PNL_MARGIN wide, so the blur is tightened from the CSS 62px to fit —
    // a wider margin would move every .mqh coordinate.
    const sd = rrSdf(x, y, PNL_MARGIN + W / 2 + 1, PNL_MARGIN + H / 2 + 5,
                     W / 2 - 1, H / 2 - 1, PNL_RAD);
    if (sd > 0 && sd < 13) {
      const k = 1 - sd / 13;
      col = over(col, pm(CARD_SHADOW, Math.round(175 * k * k)));
    }

    const d = rrSdf(cx, cy, W / 2, H / 2, W / 2, H / 2, PNL_RAD);
    if (d < 0.7) {
      if (d > -1.2) {
        col = over(col, pm(CARD_BD, 255));                     // 1px #2C3444 border
      } else {
        const g = cardGrad(cy / H);
        col = over(col, pm(g, 255));                           // obsidian body
        // inset 0 1px 0 rgba(255,255,255,.075) — light catching the top edge
        if (cy > -1.2 && cy < 0.2) col = over(col, pm([255, 255, 255], 19));
        // hairline dividers
        for (const s of seams) {
          if (Math.abs(cy - s) < 0.6) { col = over(col, pm([255, 255, 255], HAIR_A)); break; }
        }
        // .fade wash over the last row, just above the footer
        if (fade && cy >= fadeTop && cy <= fadeBot) {
          const u = (cy - fadeTop) / (fadeBot - fadeTop);
          col = over(col, pm([18, 22, 29], Math.round(235 * u)));
        }
      }
    }
    return col[3] > 0 ? col : null;
  });
  return { w: CW, h: CH, buf };
}

// ---------------------------------------------------------------- sub-menu skins (R-SUBLADDER)
// The Tools grid panel + its cells — Obsidian Gold, mirroring
// panel_all_redesign_preview.html (.tgrid / .tcell / .pgbar) 1:1.
// These live in the RING-MENU family (dark glass), NOT the TV-white settings
// cards: the sub-menu hangs off the ring, so it must read as ring chrome.
// Geometry mirrors BiotakMenu.mqh SUB_* defines exactly — if one side moves,
// the other must move with it or the objects stop lining up with the art.
const SUB_CELL_VIS  = 40;    // visible rounded square (the .tcell)
const SUB_CELL_GAP  = 6;     // .cells gap
// The canvas is EXACTLY the pitch (40+6): adjacent canvases abut with zero
// overlap, so an ON cell's glow can never wash onto its neighbour — with a
// larger canvas the winner depended on object Z-order, i.e. it flickered.
const SUB_CELL_MARG  = 3;    // baked margin around a cell (glow + shadow room)
const SUB_GRID_COLS = 4;
const SUB_GRID_ROWS_MAX = 4; // panel BMPs are generated for 1..4 visible rows
const SUB_GRID_PAD  = 10;    // panel padding around the cell block
const SUB_GRID_HDR  = 28;    // header strip (dot + TOOLS + count)
const SUB_GRID_PGR  = 24;    // pager strip (paged panels only)
const SUB_PANEL_MARG = 12;   // baked shadow margin around the panel
const SUB_PANEL_W = SUB_GRID_COLS * SUB_CELL_VIS + (SUB_GRID_COLS - 1) * SUB_CELL_GAP
                    + 2 * SUB_GRID_PAD;

// --- cell_off.bmp / cell_on.bmp : 48x48 (40px tile + 4px glow margin)
// Rounded-square glass tile: radial sheen at 34%/28%, off = slate, on = amber
// tint + amber border + outer glow (the .tcell.on). The ring's circular
// circ_*.bmp is deliberately NOT reused: a grid of discs reads as scattered
// debris, a grid of tiles reads as one control block.
function cellSkin(on) {
  const S = SUB_CELL_VIS + 2 * SUB_CELL_MARG, V = SUB_CELL_VIS, r = 10;
  const buf = renderFxWH(S, S, (x, y) => {
    const cx = x - SUB_CELL_MARG, cy = y - SUB_CELL_MARG;
    let col = [0, 0, 0, 0];
    const sd = rrSdf(x, y, SUB_CELL_MARG + V / 2 + 1, SUB_CELL_MARG + V / 2 + 1.6,
                     V / 2 - 1, V / 2 - 1, r);
    if (sd > 0 && sd < 3.2) col = over(col, pm([0, 0, 0], Math.round(120 * (1 - sd / 3.2))));
    if (on) {   // outer amber glow (box-shadow 0 0 14px), clipped to the canvas
      const g = rrSdf(x, y, SUB_CELL_MARG + V / 2, SUB_CELL_MARG + V / 2, V / 2 + 0.8, V / 2 + 0.8, r + 0.8);
      if (g < 0 && g > -2.6) col = over(col, pm(CYAN, Math.round(120 * (1 + g / 2.6))));
    }
    const d = rrSdf(cx, cy, V / 2, V / 2, V / 2, V / 2, r);
    if (d < 0.6) {
      if (d > -1.0) {                                        // 1px border
        col = over(col, pm(on ? CYAN : [255, 255, 255], on ? 140 : 26));
      } else {
        // radial-gradient(circle at 34% 28%, top, bottom) over a 40px tile.
        // The base tile is IDENTICAL for on/off — .on only adds the amber
        // overlay + border + glow, exactly like the preview's .tcell.on.
        const t = clamp01(Math.hypot(cx - V * 0.34, cy - V * 0.28) / (V * 0.98));
        col = over(col, pm(lerpColor([42, 50, 66], [22, 27, 36], t), 250));
        if (on) col = over(col, pm(CYAN, Math.round(255 * lerp(0.30, 0.12, t))));
        if (d > -2.2 && d < -1.0 && cy < 3) col = over(col, pm([255, 255, 255], 26));  // top sheen
      }
    }
    return col[3] > 0 ? col : null;
  });
  return { w: S, h: S, buf };
}

// --- sub_panel_r<N>[p].bmp : the grid panel backdrop.
// ONE BMP PER VISIBLE ROW COUNT (1..4, +24px when paged) because the height
// varies: stretching a single rounded panel would turn its 13px corners into
// ellipses and blur its 1px border — the "blur by scaling" trap. Width is
// fixed (4 columns), so only the height multiplies.
function subPanelSkin(rows, paged) {
  const H = SUB_GRID_HDR + rows * SUB_CELL_VIS + (rows - 1) * SUB_CELL_GAP
            + SUB_GRID_PAD + (paged ? SUB_GRID_PGR : 0);
  const M = SUB_PANEL_MARG, W = SUB_PANEL_W, CW = W + 2 * M, CH = H + 2 * M;
  const buf = renderFxWH(CW, CH, (x, y) => {
    const cx = x - M, cy = y - M;
    let col = [0, 0, 0, 0];
    // baked drop shadow (box-shadow 0 22px 48px rgba(0,0,0,.72))
    const sd = rrSdf(x, y, M + W / 2 + 1, M + H / 2 + 5, W / 2 - 2, H / 2 - 2, 13);
    if (sd > 0 && sd < 15) col = over(col, pm([5, 8, 14], Math.round(165 * (1 - sd / 15))));
    const d = rrSdf(cx, cy, W / 2, H / 2, W / 2, H / 2, 13);
    if (d < 0.6) {
      if (d > -1.1) {
        col = over(col, pm([44, 52, 68], 255));              // #2C3444 border
      } else {
        // linear-gradient(180deg,#1E242F,#141922)
        col = over(col, pm(lerpColor([30, 36, 47], [20, 25, 34], clamp01(cy / H)), 249));
        if (cy < 1.6) col = over(col, pm([255, 255, 255], 20));   // inset 0 1px 0 highlight
        // faint divider above the pager strip so the strip reads as its own band
        if (paged && Math.abs(cy - (H - SUB_GRID_PGR)) < 0.6)
          col = over(col, pm([255, 255, 255], 22));
      }
    }
    return col[3] > 0 ? col : null;
  });
  return { w: CW, h: CH, buf };
}


//     the backdrop of the Base Box MINI floating toolbar — obsidian glass
//     (dark body #1E242F->#141922, #2C3444 border, deep drop shadow, light
//     outlined icons). Geometry untouched (380px, 8 slots); only paint left
//     the white TV family with the cards. R-BKSTRIP 2026-09-07.
function bkStripSkin() {
  const W = 380, H = 58, M = 14, CW = W + 2 * M, CH = H + 2 * M;
  const buf = renderFxWH(CW, CH, (x, y) => {
    const cx = x - M, cy = y - M;
    let col = [0, 0, 0, 0];
    const sd = rrSdf(x, y, M + W / 2 + 2, M + H / 2 + 4, W / 2 - 1, H / 2 - 1, 12);
    if (sd > 0 && sd < 15) col = over(col, pm([5, 8, 14], Math.round(165 * (1 - sd / 15))));
    const d = rrSdf(cx, cy, W / 2, H / 2, W / 2, H / 2, 10);
    if (d < 0.7) {
      if (d > -1.2) col = over(col, pm([44, 52, 68], 255));                // #2C3444 border
      else {
        col = over(col, pm(lerpColor([30, 36, 47], [20, 25, 34], clamp01(cy / H)), 249));
        if (d > -2.4 && d < -1.2) col = over(col, pm([255, 255, 255], 20));
      }
    }
    return col[3] > 0 ? col : null;
  });
  return { w: CW, h: CH, buf };
}

// --- bk_dds.bmp / bk_ddw.bmp : OBSIDIAN dropdown popovers (baked shadow) —
//     the STYLE (wide, fits "Dash-Dot-Dot") and WIDTH (narrow, short "Npx"
//     rows) selector menus of the strip. Content-fitted pair so no label
//     ever truncates; R-BKSTRIP.
function bkDdSkin(W, H) {
  const M = 8, CW = W + 2 * M, CH = H + 2 * M;
  const buf = renderFxWH(CW, CH, (x, y) => {
    const cx = x - M, cy = y - M;
    let col = [0, 0, 0, 0];
    const sd = rrSdf(x, y, M + W / 2 + 2, M + H / 2 + 3, W / 2 - 1, H / 2 - 1, 10);
    if (sd > 0 && sd < 15) col = over(col, pm([5, 8, 14], Math.round(165 * (1 - sd / 15))));
    const d = rrSdf(cx, cy, W / 2, H / 2, W / 2, H / 2, 10);
    if (d < 0.7) {
      if (d > -1.2) col = over(col, pm([44, 52, 68], 255));
      else col = over(col, pm(lerpColor([30, 36, 47], [20, 25, 34], clamp01(cy / H)), 249));
    }
    return col[3] > 0 ? col : null;
  });
  return { w: CW, h: CH, buf };
}

// --- pnl_knob.bmp : 18x18 slider thumb — the preview's .knob: white face
//     lit from 35%/28%, dark hairline rim, soft drop shadow + the faint 3px
//     outer halo (rgba(255,255,255,.04)) that lifts it off the track
function pnlKnobSkin() {
  const S = 18, c = 9;
  const buf = renderFxWH(S, S, (x, y) => {
    let col = [0, 0, 0, 0];
    const sh = halo(x, y, c, c + 1.2, 6.4, 2.0, 55, [15, 20, 30]);
    if (sh) col = over(col, sh);
    const d = Math.hypot(x - c, y - c);
    if (d > 6.4 && d < 9.0) col = over(col, pm([255, 255, 255], 10));  // faint halo
    if (d <= 6.4) {
      // RICH-MT4 (2026-09-11): the old gray ring #BEC6D4 exists nowhere in the
      // preview (its rim is rgba(0,0,0,.38)) and read as a blurry outline —
      // bake the spec's dark rim instead so the knob sits crisp on the track.
      col = over(col, pm([0, 0, 0], 97));                 // spec rim .38*255
      if (d <= 5.6) {
        const t = clamp01(Math.hypot(x - c * 0.7, y - c * 0.56) / 9.5);  // lit 35%/28%
        col = over(col, pm(lerpColor([255, 255, 255], [221, 227, 236], t), 255));
      }
      if (d > 4.6 && d <= 5.6 && y < c - 1) col = over(col, pm([255, 255, 255], 70));  // top catchlight
    }
    return col[3] > 0 ? col : null;
  });
  return { w: S, h: S, buf };
}

// --- pnl_cb_on.bmp / pnl_cb_off.bmp : 20px TV-style checkboxes (panel
//     kind=1 rows) — white/gray off, navy + white check on. Two-color art via
//     per-shape color (render() honors sh.color).
function rrFill(x1, y1, x2, y2, r) {
  return [
    rfill(x1 + r, y1, x2 - r, y2),
    rfill(x1, y1 + r, x2, y2 - r),
    cfill(x1 + r, y1 + r, r), cfill(x2 - r, y1 + r, r),
    cfill(x1 + r, y2 - r, r), cfill(x2 - r, y2 - r, r),
  ];
}
const tint = (arr, c) => arr.map(s => Object.assign({ color: c }, s));
const CB_NAVY = [38, 44, 56];
function cbArt(on) {
  if (on) return [
    ...tint(rrFill(6, 6, 26, 26, 5), CB_NAVY),
    { ...seg(11, 16.5, 14.2, 19.7, 2.6), color: [255, 255, 255] },
    { ...seg(14.2, 19.7, 21, 12, 2.6), color: [255, 255, 255] },
  ];
  return [
    ...tint(rrFill(6, 6, 26, 26, 5), [178, 186, 200]),
    ...tint(rrFill(8.4, 8.4, 23.6, 23.6, 3), [255, 255, 255]),
  ];
}

// (pill-switch skins retired with the dark-glass panels — kind=1 rows are TV
// checkboxes now: pnl_cb_on/off.bmp above. R-PANELS 2026-09-07.)

// ---------------------------------------------------------------- panel row chips (R-PANELCHIP)
// The 13 redesign cards put a 22px icon chip on every row (preview CSS .gl):
//   off -> background rgba(255,255,255,.045), border rgba(255,255,255,.08),
//          glyph var(--muted)  #8C96A6
//   on  -> background var(--aSoft) rgba(accent,.12), border var(--aBd)
//          rgba(accent,.38..42), glyph var(--a1) (the accent's light stop)
// Chip and glyph are SEPARATE objects so one chip skin serves every glyph.
const GLYPHS = require('./glyphs');
const { parseGlyph } = require('./svgpath');

const ACCENTS = {
  gold:   { a1: [0xFF, 0xC2, 0x47], soft: [255, 171, 0],  softA: 31, bdA: 97  },
  jade:   { a1: [0x63, 0xEC, 0xBD], soft: [18, 184, 134], softA: 31, bdA: 102 },
  cyan:   { a1: [0x79, 0xDC, 0xFF], soft: [31, 168, 224], softA: 31, bdA: 102 },
  violet: { a1: [0xBC, 0xA6, 0xFF], soft: [124, 92, 255], softA: 36, bdA: 107 },
  ember:  { a1: [0xFF, 0xC0, 0x8C], soft: [255, 106, 43], softA: 33, bdA: 107 },
  rose:   { a1: [0xFF, 0xA7, 0xB6], soft: [240, 69, 95],  softA: 33, bdA: 107 },
};
const ACCENT_NAMES = Object.keys(ACCENTS);
const GLYPH_MUTED = [0x96, 0xA4, 0xB8];

const CHIP_VIS = 22;                       // .gl width/height
const CHIP_PAD = 2;                        // antialias room baked into the BMP
const CHIP_CANVAS = CHIP_VIS + 2 * CHIP_PAD;
const GLYPH_VIS = 13;                      // .gl svg { width:13px }
const GLYPH_PAD = 1;
const GLYPH_CANVAS = GLYPH_VIS + 2 * GLYPH_PAD;

const _glyphCache = {};
function glyphPrims(name) {
  if (!_glyphCache[name]) _glyphCache[name] = parseGlyph(GLYPHS[name] || '');
  return _glyphCache[name];
}

// Flattened glyph geometry (24-grid) -> render() shapes on a `target` grid.
function glyphShapes(name, target, strokeW, color) {
  const k = target / 24;
  const out = [];
  for (const p of glyphPrims(name)) {
    const pts = p.pts.map(([x, y]) => [x * k, y * k]);
    out.push(p.kind === 'fill' ? { t: 'POLY', pts, color } : { t: 'PL', pts, w: strokeW * k, color });
  }
  return out;
}

// ══════════════════════════════════════════════════════════════════════
// P-PAL-11 (2026-10-02) — THE QUICK ROW WEARS THE BOARD'S FACE.
// The MEASURED reason the strip's own chip was the last old-looking thing on
// screen: it is a FLAT TONE plus a 1px rim, so its only depth cue is a hard
// line — the same defect P-PAL-09 measured on the palette's cell, twenty pixels
// away on the same card. One modern recipe, THREE values, and all three are
// reachable in a baked face, so `chipSkin` now reads the same constants the
// board's cells read (see MODERN_* below): a 0.34 squircle, a 13% white
// hairline instead of a border, and the top inner highlight that fades over the
// first 45% of the height. The middle stays TRANSPARENT — the chip's middle is
// the glyph's ground, and an accent chip's own colour is what says «on», so the
// frame is depth and never a second opinion about the state.
// The accent chip keeps its exact softA/bdA (RICH-MT4, 2026-09-11: its colour
// carries it), so «on» is still read from the tint, not from the rim.
// ══════════════════════════════════════════════════════════════════════
function chipSkin(acc) {
  const S = CHIP_CANVAS;
  const c = (S - 1) / 2;
  const hw = (CHIP_VIS - 1) / 2;           // half-extent of the visible square
  const rad = MODERN_RAD * CHIP_VIS;        // the SAME squircle the cells wear
  const fill = acc ? acc.soft : [255, 255, 255];
  const fillA = acc ? acc.softA : 14;       // RICH-MT4: the neutral runs one step brighter
  const hair = acc ? acc.soft : MODERN_HAIR_RGB;
  const hairA = acc ? acc.bdA : MODERN_HAIR;

  const buf = renderFxWH(S, S, (x, y) => {
    const d = rrSdf(x, y, c, c, hw, hw, rad);
    let col = [0, 0, 0, 0];
    if (d > -0.5) {
      const m = clamp01((d + 0.5) / 1.5);
      if (m > 0) col = over(col, pm(fill, fillA * m));
    }
    const bw = clamp01(0.5 - Math.abs(d + 0.5));   // a whisper of a rim on the edge
    if (bw > 0) col = over(col, pm(hair, hairA * bw));
    const ty = clamp01(1 - y / (CHIP_VIS * MODERN_HIGHL_SPAN));
    const inner = clamp01(1 - Math.abs(d) / 6);
    if (ty > 0 && inner > 0) col = over(col, pm([255, 255, 255], MODERN_HIGHL * ty * ty * inner));
    return col[3] > 0 ? [col[0], col[1], col[2], col[3]] : null;
  });
  return { w: S, h: S, buf };
}

// 13px glyph, transparent background, single flat colour.
// RICH-MT4 (2026-09-11): stroke 2.3 on the 32-grid (≈0.93px at 13px). The
// preview's SVG keeps 1.7 — but its browser AA holds a 0.69px stem while the
// MT4 blit + chart backdrop eats it, so the MT4 bake runs one weight heavier.
//
// P-UI-132 (2026-09-29) — A GLYPH CAN BE CELL-SIZED. GLYPH_VIS (13+2 pad = 15)
// is the glyph size the HUNDREDS of 22/24/26px panel seats were laid out on, so
// it stays the default. Three gl_* faces are painted somewhere else entirely: the
// strip's own chrome cells are 32px, and the sheet (tools/icon-sheet.py) measured
// pin / layers / textsize at 15px with 17px of air beside a 24px gear and bin —
// one row, two icon scales, exactly the defect bk_style/bk_w/bk_ray had. Those
// three names render at 24 instead; their ONLY consumers are DrawStrip.mqh's
// chrome cells (32) and the board header's pin seat (26), both ≥ 24
// (`grep -n "gl_pin_m\|gl_layers_m\|gl_textsize_m" Biotak/*.mqh`, non-resource).
const GLYPH_BIG = new Set(['pin', 'layers', 'textsize']);
const glyphPx = (name) => (GLYPH_BIG.has(name) ? 24 : GLYPH_VIS);

function glyphSkin(name, color) {
  const vis = glyphPx(name), pad = GLYPH_PAD, canvas = vis + 2 * pad;
  const buf = render(vis, glyphShapes(name, 32, 2.3, color), color);
  if (pad === 0) return { w: vis, h: vis, buf };
  // pad with a transparent frame so the glyph never touches the bitmap edge
  const S = canvas;
  const out = Buffer.alloc(S * S * 4);
  for (let y = 0; y < vis; y++)
    buf.copy(out, ((y + pad) * S + pad) * 4, y * vis * 4, (y + 1) * vis * 4);
  return { w: S, h: S, buf: out };
}

// ---------------------------------------------------------------- BMP writer (32bpp, bottom-up)
function writeBmp(file, w, h, topDownBgra) {
  const rowSize = w * 4;
  const fileSize = 54 + rowSize * h;
  const buf = Buffer.alloc(fileSize);
  buf.write('BM', 0, 'ascii');
  buf.writeUInt32LE(fileSize, 2);
  buf.writeUInt32LE(54, 10);
  buf.writeUInt32LE(40, 14);
  buf.writeInt32LE(w, 18);
  buf.writeInt32LE(h, 22);
  buf.writeUInt16LE(1, 26);
  buf.writeUInt16LE(32, 28);
  buf.writeUInt32LE(0, 30);
  buf.writeUInt32LE(rowSize * h, 34);
  buf.writeInt32LE(2835, 38);
  buf.writeInt32LE(2835, 42);
  for (let y = 0; y < h; y++)
    topDownBgra.copy(buf, 54 + (h - 1 - y) * rowSize, y * rowSize, (y + 1) * rowSize);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, buf);
}

// ---------------------------------------------------------------- R-PANELUI2
// Chrome the redesign needs BEYOND the 22px chip (preview CSS author is the
// source of every colour here — do not re-derive):
//   .mark 30px accent chip (header)      .sw   40x22 pill switch
//   .val.chip 46x22 accent pill           .row.sec 6px accent dot
//   .row.sec .cnt neutral count pill      .key  18x18 keycap
//   .x 26x26 ghost close button           .card::before 3px accent top bar
//   .hd::after accent hairline            .row.sec band wash
//   .row.act accent wash                  .rail 2px active-row rail
// Every skin keeps a 2px antialias pad (PAD), so the MQL side must offset the
// object by -PAD: OBJ_BITMAP_LABEL always renders at native canvas size.
const PAD2 = 2;
const A2 = {
  gold:   [0xFF, 0x8A, 0x00], jade:   [0x12, 0xB8, 0x86], cyan:   [0x1F, 0xA8, 0xE0],
  violet: [0x7C, 0x5C, 0xFF], ember:  [0xFF, 0x6A, 0x2B], rose:   [0xF0, 0x45, 0x5F],
};
const A_INK = {
  gold:   [0x1A, 0x12, 0x06], jade:   [0x04, 0x14, 0x0F], cyan:   [0x04, 0x12, 0x1A],
  violet: [0x0C, 0x07, 0x22], ember:  [0x1A, 0x0A, 0x03], rose:   [0x1C, 0x04, 0x09],
};
const A_NAME = ['gold', 'jade', 'cyan', 'violet', 'ember', 'rose'];

// --aGlow — the coloured halo behind .mark / .sw.on / .btn.primary. Taken from
// the preview's .ac-* rules (rgba). Only the RGB is baked; the alpha is applied
// per-use by halo()'s `peak`.
const A_GLOW = {
  gold:   [255, 159, 10], jade:   [18, 184, 134], cyan:   [31, 168, 224],
  violet: [124, 92, 255], ember:  [255, 106, 43], rose:   [240, 69, 95],
};

// Glyphs that can sit ON an accent-filled surface (.mark, .btn.primary) — the
// preview gives them `color: var(--aInk)`, i.e. a DARK ink on the bright ramp.
// Emitted as gl_<name>_i_<accent>.bmp. Only these are needed; emitting an ink
// variant for all 57 glyphs would add 342 files for nothing.
// ICON-DIET 2026-09-27: 'bolt' out (DEAD_GLYPHS, never had a builder call) and
// 'template' in. PnlMarkIcon(14) returns "template" — the GENERAL card's mark —
// and it resolves gl_template_i_gold.bmp, which was constructed at runtime but
// emitted and declared NOWHERE: that card has been loading no mark at all.
// A swap, not growth: 13 files in, 13 files out.
const INK_GLYPHS = [
  'crosshair', 'layers', 'gauge', 'wave', 'candle', 'line', 'pin', 'steps',
  'sigma', 'box', 'type', 'target', 'template', 'check',
];

// Rounded box with optional vertical fill gradient, 1px border and a glow.
// visW/visH = the CSS element size; the canvas adds o.pad (default PAD2) on
// every side. Skins WITH a glow need a pad that holds ~2 sigma of it or the
// halo clips at the canvas edge and the control reads flat next to the
// preview (mark sigma 3.4 -> pad 7, switch 2.6 -> pad 6, secdot 1.8 -> pad 4;
// the MQL PNL_*_PAD twin must equal it — MT4 blits at native size).
function uiBox(o) {
  const P = (o.pad === undefined) ? PAD2 : o.pad;
  const W = o.w + 2 * P, H = o.h + 2 * P;
  const cx = W / 2, cy = H / 2;
  const hw = (o.w - 1) / 2, hh = (o.h - 1) / 2;
  const buf = renderFxWH(W, H, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, o.rad);
    if (d > 0.5 && !o.glow) return null;
    let col = [0, 0, 0, 0];
    if (o.glow) {
      const g = halo(x, y, cx, cy, Math.max(hw, hh), o.glow[1], o.glow[2], o.glow[0]);
      if (g) col = over(col, g);
    }
    if (d > 0.5) return col[3] > 0 ? col : null;
    const cov = clamp01(0.5 - d);
    if (o.top) {
      const t = clamp01((y - (cy - hh)) / (2 * hh));
      col = over(col, pm(lerpColor(o.top, o.bot, t), 255));
    }
    if (o.flat) col = over(col, pm(o.flat, o.flatA === undefined ? 255 : o.flatA));
    if (o.bd) {
      const bw = clamp01(0.5 - Math.abs(d + 0.5));
      if (bw > 0) col = over(col, pm(o.bd, o.bdA * bw));
    }
    return [col[0] * cov, col[1] * cov, col[2] * cov, col[3] * cov];
  });
  return { w: W, h: H, buf };
}

// --- .mark — 30px header chip: accent gradient, glow, inset top highlight
function markSkin(name) {
  const a1 = ACCENTS[name].a1, a2 = A2[name];
  const s = uiBox({ w: 30, h: 30, rad: 10, top: a1, bot: a2, pad: 7,
                    glow: [a2, 3.4, 90] });
  // inset 0 1px 0 rgba(255,255,255,.35) — a 1px light line hugging the top edge
  const buf = s.buf;
  const W = s.w, cx = W / 2, hw = (30 - 1) / 2, hh = (30 - 1) / 2, cy = W / 2;
  for (let x = 0; x < W; x++) {
    for (let y = 0; y < W; y++) {
      const d = rrSdf(x, y, cx, cy, hw, hh, 10);
      if (d > -1.4 && d < -0.2) {   // just inside the top border
        const i = (y * W + x) * 4;
        const bev = pm([255, 255, 255], 90);
        // premultiplied "over" on the already-rendered pixel
        const sa = bev[3] / 255;
        buf[i]     = bev[0] + buf[i]     * (1 - sa);
        buf[i + 1] = bev[1] + buf[i + 1] * (1 - sa);
        buf[i + 2] = bev[2] + buf[i + 2] * (1 - sa);
        buf[i + 3] = bev[3] + buf[i + 3] * (1 - sa);
      }
    }
  }
  return s;
}

// --- .sw — 40x22 pill switch. on = accent gradient + aInk knob at x=28,
//     off = #232A37 face + #3A4353 border + #8D97A8 knob at x=10.
function swSkin(name, on) {
  const P = 6;   // holds the ON glow (~2 sigma); OFF shares the canvas so the
                 // MQL can place both states with one PNL_SW_PAD
  const s = uiBox(on
    ? { w: 40, h: 22, rad: 11, top: ACCENTS[name].a1, bot: A2[name], bd: A2[name], bdA: 255, pad: P,
        glow: [A2[name], 2.6, 70] }
    : { w: 40, h: 22, rad: 11, flat: [0x23, 0x2A, 0x37], bd: [0x3A, 0x43, 0x53], bdA: 255, pad: P });
  const buf = s.buf, W = s.w, H = s.h;
  const kc = on ? 28 : 10;
  const kcol = on ? A_INK[name] : [0x8D, 0x97, 0xA8];
  for (let x = 0; x < W; x++) {
    for (let y = 0; y < H; y++) {
      const d = Math.hypot(x - (kc + P), y - (H / 2));
      if (d > 8.6) continue;
      const i = (y * W + x) * 4;
      const a = clamp01(8.0 - d + 0.5) * 255;
      const src = pm(kcol, a);
      const sa = src[3] / 255;
      buf[i]     = src[0] + buf[i]     * (1 - sa);
      buf[i + 1] = src[1] + buf[i + 1] * (1 - sa);
      buf[i + 2] = src[2] + buf[i + 2] * (1 - sa);
      buf[i + 3] = src[3] + buf[i + 3] * (1 - sa);
    }
  }
  return s;
}

// --- .val.chip — 46x22 accent-soft pill behind the slider value
function vchipSkin(name) {
  const ac = ACCENTS[name];
  return uiBox({ w: 46, h: 22, rad: 6, flat: ac.soft, flatA: ac.softA, bd: ac.soft, bdA: ac.bdA });
}

// --- .rail — 2px active-row accent rail (gradient a1 -> a2 over the row height)
function railSkin(name) {
  const W = 2 + PAD2, H = 42;
  const buf = renderFxWH(W, H, (x, y) => {
    if (x < 0.5 || x > 2.5) return null;
    const cov = Math.min(clamp01(x - 0.5 + 0.5), clamp01(2.5 - x + 0.5));
    const t = clamp01(y / (H - 1));
    return pm(lerpColor(ACCENTS[name].a1, A2[name], t), 255 * cov);
  });
  return { w: W, h: H, buf };
}

// --- .row.sec .sl i — 6px accent square dot (radius 2) with its glow.
// pad 4 holds the glow; the MQL PNL_SECDOT_PAD twin must equal it.
function secDotSkin(name) {
  const s = uiBox({ w: 6, h: 6, rad: 2, top: ACCENTS[name].a1, bot: A2[name], pad: 4,
                    glow: [A2[name], 1.8, 120] });
  return s;
}

// --- .subttl i — the 4px round dot the preview puts before EVERY subtitle
//     segment, alternating amber/jade (odd children get .j). Two fixed
//     colours, no accent ramp: the preview hard-codes #FFAB00 / #12B886 here,
//     unlike every other row which rides the card accent. The 4px dot sits
//     centred in an 8px canvas (PAD2=2), so the MQL places it at dot-2.
function subDotSkin(col) {
  return uiBox({ w: 4, h: 4, rad: 2, flat: col, flatA: 255 });
}

// --- .row.sec .cnt — neutral count pill (white .05 face, white .09 border)
function cntChipSkin() {
  return uiBox({ w: 24, h: 16, rad: 5, flat: [255, 255, 255], flatA: 13,
                 bd: [255, 255, 255], bdA: 23 });
}

// --- .key — 18x18 keycap (#242B38 face, #39424F border, 2px bottom edge)
function keycapSkin() {
  const s = uiBox({ w: 18, h: 18, rad: 5, flat: [0x24, 0x2B, 0x38],
                    bd: [0x39, 0x42, 0x4F], bdA: 255 });
  const W = s.w, H = s.h, buf = s.buf;
  const cx = W / 2, cy = H / 2, hw = (18 - 1) / 2, hh = (18 - 1) / 2;
  for (let x = 0; x < W; x++) {
    for (let y = 0; y < H; y++) {
      // border-bottom-width:2px — the lower edge reads as a physical key
      if (y - PAD2 < 18 - 2.5) continue;
      const d = rrSdf(x, y, cx, cy, hw, hh, 5);
      if (d > 0) continue;
      const i = (y * W + x) * 4;
      const src = pm([0x39, 0x42, 0x4F], 255);
      const sa = src[3] / 255;
      buf[i]     = src[0] + buf[i]     * (1 - sa);
      buf[i + 1] = src[1] + buf[i + 1] * (1 - sa);
      buf[i + 2] = src[2] + buf[i + 2] * (1 - sa);
      buf[i + 3] = src[3] + buf[i + 3] * (1 - sa);
    }
  }
  return s;
}

// --- .x — 26x26 ghost close button (#1C222C face, #313A4A border)
function xBtnSkin() {
  return uiBox({ w: 26, h: 26, rad: 8, flat: [0x1C, 0x22, 0x2C], bd: [0x31, 0x3A, 0x4A], bdA: 255 });
}

// --- .card::before — 3px accent top bar (a2 -> a1 42% -> transparent)
function topBarSkin(name, wide) {
  // .card::before is inset 0 0 auto 0 — it spans the FULL 312px card, not the
  // 280px content box. OBJ_BITMAP_LABEL renders at native size, so a 300px
  // canvas would leave the right 12px of the card without its accent bar.
  const W = wide ? PNL_WIDE_WEL : PNL_W, H = 3 + 2 * PAD2;
  const a2 = A2[name], a1 = ACCENTS[name].a1;
  // NB: renderFxWH samples at sub-pixel centres, so a 1px/3px band must be
  // written in continuous coordinates — never as integer y equality.
  const buf = renderFxWH(W, H, (x, y) => {
    const yy = y - PAD2;                       // 0..3 across the visible bar
    if (yy < 0 || yy >= 3) return null;
    const t = clamp01((x - PAD2) / (W - 2 * PAD2));
    const col = t < 0.42 ? lerpColor(a2, a1, t / 0.42) : a1;
    const a = t < 0.42 ? 255 : 255 * clamp01(1 - (t - 0.42) / 0.58);
    return pm(col, a);
  });
  return { w: W, h: H, buf };
}

// --- .hd::after — header hairline (accent border -> white .02 at 70% -> gone)
// P-UI-29: FULL card width (spec inset 0), never the 280 content box — the
// fade percentages are of the full row box, so a content-width skin ends its
// visible run 84px early (card x212 of 312).
function hairSkin(name, wide) {
  const W = wide ? PNL_WIDE_WEL : PNL_W, H = 1 + 2 * PAD2;
  const bd = ACCENTS[name].soft, bdA = ACCENTS[name].bdA;
  const buf = renderFxWH(W, H, (x, y) => {
    const yy = y - PAD2;                       // 0..1 across the visible hairline
    if (yy < 0 || yy >= 1) return null;
    const t = clamp01((x - PAD2) / (W - 2 * PAD2));
    if (t < 0.70) return pm([bd[0], bd[1], bd[2]], bdA);
    const a = bdA * clamp01(1 - (t - 0.70) / 0.30);
    return a < 0.5 ? null : pm([255, 255, 255], a * 0.08);
  });
  return { w: W, h: H, buf };
}

// --- .row.sec band wash — white .028 -> transparent at 62% (over the card).
//     P-UI-29: FULL row width like every other row background (spec .row.sec
//     is the row's own background, spanning the padding too) — was 280/592.
function secBandSkin(wide) {
  const W = wide ? PNL_WIDE_WEL : PNL_W, H = 42;
  const buf = renderFxWH(W, H, (x, y) => {
    const t = clamp01(x / (W - 1));
    // RICH-MT4 (2026-09-11): spec white .028 (a=7) vanishes on the blit —
    // the MT4 bake runs at 11, still a whisper next to the preview.
    const a = 11 * clamp01(1 - t / 0.62);
    return a < 0.5 ? null : pm([255, 255, 255], a);
  });
  return { w: W, h: H, buf };
}

// --- .row.act wash — accent .12 -> transparent at 70%
// P-UI-29: one column wide (312), full-bleed like the band — was 280.
function actWashSkin(name) {
  const W = PNL_W, H = 42;
  const ac = ACCENTS[name];
  const buf = renderFxWH(W, H, (x, y) => {
    const t = clamp01(x / (W - 1));
    const a = ac.softA * clamp01(1 - t / 0.70);
    return a < 0.5 ? null : pm(ac.soft, a);
  });
  return { w: W, h: H, buf };
}

// --- .cset / .q.add / .dd .chev — the small pieces the row engine needs
//     34x19 dual switch (.dual .sw), 22x22 dashed "+" cell (.q.add),
//     6x6 accent chevron (.dd .chev).
// RICH-MT4 (2026-09-11): pad 6, NOT PAD2 — BiotakPanels.mqh lays the dual
// switch out at 34+12 x 19+12 (same PAD 6 twin as the full switch), so a
// PAD2 canvas (38x23) blitted into a 46x31 slot. Canvas MUST stay 46x31.
const DUAL_PAD = 6;
function dualSwSkin(name, on) {
  const s = uiBox(on
    ? { w: 34, h: 19, rad: 9, pad: DUAL_PAD, top: ACCENTS[name].a1, bot: A2[name], bd: A2[name], bdA: 255 }
    : { w: 34, h: 19, rad: 9, pad: DUAL_PAD, flat: [0x23, 0x2A, 0x37], bd: [0x3A, 0x43, 0x53], bdA: 255 });
  const W = s.w, H = s.h, buf = s.buf;
  const kc = on ? 23.5 : 8.5;
  const kcol = on ? A_INK[name] : [0x8D, 0x97, 0xA8];
  for (let x = 0; x < W; x++) {
    for (let y = 0; y < H; y++) {
      const d = Math.hypot(x - (kc + DUAL_PAD), y - H / 2);
      if (d > 7.1) continue;
      const i = (y * W + x) * 4;
      const src = pm(kcol, clamp01(6.5 - d + 0.5) * 255);
      const sa = src[3] / 255;
      buf[i]     = src[0] + buf[i]     * (1 - sa);
      buf[i + 1] = src[1] + buf[i + 1] * (1 - sa);
      buf[i + 2] = src[2] + buf[i + 2] * (1 - sa);
      buf[i + 3] = src[3] + buf[i + 3] * (1 - sa);
    }
  }
  return s;
}
function addCellSkin(name) {
  const ac = ACCENTS[name];
  // .q.add: accent-soft face. The CSS dash border cannot be baked into a
  // raster without looking like noise, so the border is the SOLID aBd.
  return uiBox({ w: 22, h: 22, rad: 6, flat: ac.soft, flatA: ac.softA, bd: ac.soft, bdA: ac.bdA });
}
function chevSkin(name) {
  const W = 6 + 2 * PAD2, H = 6 + 2 * PAD2;
  const c = ACCENTS[name].a1;
  const buf = renderFxWH(W, H, (x, y) => {
    const px = x - PAD2, py = y - PAD2;
    const d = Math.min(distSeg(px, py, 0.5, 1.4, 3, 3.9), distSeg(px, py, 3, 3.9, 5.5, 1.4));
    if (d > 1.6) return null;
    return pm(c, clamp01(1.6 - d + 0.5) * 255);
  });
  return { w: W, h: H, buf };
}
// --- collapsed-band chevron (preview .acc.collapsed .cv): the same 6px
// --- accent chevron rotated to point right. Same canvas, same twin rule.
function chevRSkin(name) {
  const W = 6 + 2 * PAD2, H = 6 + 2 * PAD2;
  const c = ACCENTS[name].a1;
  const buf = renderFxWH(W, H, (x, y) => {
    const px = x - PAD2, py = y - PAD2;
    const d = Math.min(distSeg(px, py, 1.4, 0.5, 3.9, 3), distSeg(px, py, 3.9, 3, 1.4, 5.5));
    if (d > 1.6) return null;
    return pm(c, clamp01(1.6 - d + 0.5) * 255);
  });
  return { w: W, h: H, buf };
}

// --- .ft .btn — the footer button face. 92x28, radius 8, and a pad wide enough
//     for the primary's box-shadow glow (the preview's card has overflow:hidden,
//     so the glow is clipped to the card anyway — 8px is plenty).
//     ghost   = flat #1C222C + #313A4A border  (--ghostBg / --ghostBd)
//     primary = vertical a1->a2 ramp + a2 border + inset top highlight + aGlow
//     The MQL side puts an OBJ_BUTTON *under* this skin purely as a click
//     target, so the corners outside the radius must be transparent and the
//     button's own bg must be the card's footer colour (PNL_CLR_FOOTBG).
//     FT_BTN_W MUST equal the MQL's PNL_BTN_W (Biotak/BiotakPanels.mqh).
//     MT4 renders an OBJ_BITMAP_LABEL at its NATIVE size (XSIZE/YSIZE are
//     read-only), so a skin baked wider than the button's declared width
//     overhangs the card and leaves the overhang outside the click target.
//     It was 92 while PNL_BTN_W had already moved to 72 — the Done face ran
//     4px past the card's content edge and 20px of each face was dead.
const FT_BTN_W = 72, FT_BTN_H = 28, FT_BTN_PAD = 8;
function ftBtnSkin(accent, primary, width) {
  const BTW = width || FT_BTN_W;
  const W = BTW + 2 * FT_BTN_PAD, H = FT_BTN_H + 2 * FT_BTN_PAD;
  const a1 = primary ? ACCENTS[accent].a1 : null;
  const a2 = primary ? A2[accent] : null;
  const glow = primary ? A_GLOW[accent] : null;
  const cx = BTW / 2, cy = FT_BTN_H / 2;
  const hw = (BTW - 1) / 2, hh = (FT_BTN_H - 1) / 2;
  const buf = renderFxWH(W, H, (x, y) => {
    const px = x - FT_BTN_PAD, py = y - FT_BTN_PAD;
    let col = [0, 0, 0, 0];
    if (primary) {
      // box-shadow: 0 7px 20px var(--aGlow) — nudged down, tightened to fit
      const gd = rrSdf(px, py - 5, cx, cy, hw, hh, 8);
      if (gd > 0 && gd < 13) {
        const k = 1 - gd / 13;
        col = over(col, pm(glow, Math.round(112 * k * k)));
      }
    }
    const d = rrSdf(px, py, cx, cy, hw, hh, 8);
    if (d > 0.5) return col[3] > 0 ? col : null;
    const cov = clamp01(0.5 - d);
    if (primary) {
      const t = clamp01((py - (cy - hh)) / (2 * hh));
      col = over(col, pm(lerpColor(a1, a2, t), 255));
      // inset 0 1px 0 rgba(255,255,255,.32) — only along the TOP edge
      if (py < 1.6 && d > -1.7 && d < -0.3) col = over(col, pm([255, 255, 255], 82));
      const bw = clamp01(0.5 - Math.abs(d + 0.5));
      if (bw > 0) col = over(col, pm(a2, 255 * bw));           // border 1px a2
    } else {
      col = over(col, pm([0x1C, 0x22, 0x2C], 255));            // --ghostBg
      const bw = clamp01(0.5 - Math.abs(d + 0.5));
      if (bw > 0) col = over(col, pm([0x31, 0x3A, 0x4A], 255 * bw));   // --ghostBd
    }
    return [col[0] * cov, col[1] * cov, col[2] * cov, col[3] * cov];
  });
  return { w: W, h: H, buf };
}

// ---------------------------------------------------------------- RICH-MT4 skins (2026-09-11)
// MT4 buttons/rects are flat squares — no gradient, no radius, no glow. The
// trick for FIXED-geometry controls is a baked overlay with a TRANSPARENT
// middle: the live colour (fill level, swatch colour) shows through while
// the baked light/shadow gives the preview's gloss. Accent-independent
// (white/black alpha only), so one file serves all six accents.
// Contract (R-SUBLADDER pattern — change all three together):
//   PAL_W/H        = PalW()/PalH() in Biotak/BiotakPanels.mqh
//   TRACK_GLOSS    = PNL_TRACK_W-2 x PNL_TRK_H
//   NAV_W/H        = the NAV pill geometry in PnlCreateRow (118x26)
//   GLASS sizes    = PNL_QSW_W / PNL_QSW_PREV / PNL_CSET_W x row heights
// P-DRAW-49 (2026-09-27) resized the board to 268 wide and gave it TWO heights:
// the palette tab is 26px cells (509) and the 22px fallback is 477, and the
// popup CHOOSES between them from the chart's height (PalCellSize), so a bake
// that is off by one row leaves bare chart under the footer or crops the last
// row of the grid — the numbers below are the live PalHFor() arithmetic:
//   28 head + 32 readout + 8 + 24 tabs + 10+12+5+22 recents
//   + 10+12+16+grid + 10 + 28 hex + 26 apply-to + 30 footer
const PAL_W = 268;
const PAL_H_BIG = 509, PAL_H_SML = 477;
const TRACK_GLOSS_W = 278, TRACK_GLOSS_H = 7;
const NAV_W = 118, NAV_H = 26;

// --- pnl_trackgloss.bmp : gloss laid OVER the flat track+fill rects (Z between
//     the rects and the knob). Top-light + bottom-shade faux-gradient —
//     square, because the rects underneath are square.
function trackGlossSkin() {
  const W = TRACK_GLOSS_W, H = TRACK_GLOSS_H;
  const buf = renderFxWH(W, H, (x, y) => {
    let col = [0, 0, 0, 0];
    const top = clamp01(1 - y / 3.4);          // white 40 -> 0 over rows 0..3
    if (top > 0) col = over(col, pm([255, 255, 255], 40 * top));
    const bot = clamp01((y - 4.2) / 1.8);      // black 0 -> 38 over rows 4..6
    if (bot > 0) col = over(col, pm([0, 0, 0], 38 * bot));
    return col[3] < 0.5 ? null : col;
  });
  return { w: W, h: H, buf };
}

// --- pnl_glass{22,46,38}.bmp : rounded glass frame over a flat colour button.
//     Transparent middle (the colour shows through), light top edge, dark
//     bottom edge — the preview's inset highlight on a control MT4 draws flat.
function glassSkin(w, h) {
  const rad = 5, cx = w / 2, cy = h / 2;
  const hw = (w - 1) / 2, hh = (h - 1) / 2;
  const buf = renderFxWH(w, h, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, rad);
    if (d > 0.6 || d < -2.0) return null;
    const cov = clamp01(0.6 - d);
    const edge = clamp01(1 - Math.abs(d + 0.7) / 1.3);   // 1px band just inside
    let col = [0, 0, 0, 0];
    if (edge > 0) col = over(col, y < cy ? pm([255, 255, 255], 46 * edge)
                                         : pm([0, 0, 0], 58 * edge));
    return [col[0] * cov, col[1] * cov, col[2] * cov, col[3] * cov];
  });
  return { w, h, buf };
}

// TV parity: rounded palette-cell overlay. Corners outside the radius are
// masked OPAQUE in the owning surface tone (per-surface bake: MT4 crops,
// never scales, and one tone cannot mask two plates), the ring + sheen ride
// the edge, the middle stays transparent so the cell colour shows through.
function roundCellSkin(w, h, bg) {
  const rad = Math.min(w, h) * 0.28, cx = w / 2, cy = h / 2;
  const hw = (w - 1) / 2, hh = (h - 1) / 2;
  const buf = renderFxWH(w, h, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, rad);
    let col = [0, 0, 0, 0];
    if (d > -0.5) {
      const m = clamp01((d + 0.5) / 1.5);   // corner mask, eased over 1.5px
      if (m > 0) col = over(col, pm(bg, 255 * m));
    }
    const bw = clamp01(0.5 - Math.abs(d + 0.5));
    if (bw > 0) col = over(col, pm([235, 241, 250], 190 * bw));   // light rim
    const edge = clamp01(1 - Math.abs(d + 0.9) / 1.6);
    if (edge > 0 && y < cy) col = over(col, pm([255, 255, 255], 38 * edge));
    return col[3] > 0 ? [col[0], col[1], col[2], col[3]] : null;
  });
  return { w, h, buf };
}

// ══════════════════════════════════════════════════════════════════════
// THE MODERN RECIPE — THREE VALUES, ONE FAMILY (P-PAL-09, P-PAL-11).
// They live here, as names, because the failure they exist to prevent is a
// SILENT FORK: two bakes that each look modern on their own and disagree with
// each other by a few percent — the board modern, the row beside it not. A
// surface wears the recipe by READING these, so a change lands on every face
// at once and the gate can assert the sharing instead of the resemblance.
// ══════════════════════════════════════════════════════════════════════
const MODERN_RAD        = 0.34;          // radius as a fraction of the short side
const MODERN_HAIR       = 34;            // the rim: 13% white (34/255 ≈ .133)
const MODERN_HAIR_RGB   = [235, 241, 250];
const MODERN_HIGHL      = 30;            // the top inner highlight's peak
const MODERN_HIGHL_SPAN = 0.45;          // ...and the fraction of height it fades over

// ══════════════════════════════════════════════════════════════════════
// P-PAL-09 (2026-10-02) — THE MODERN CELL. «ظاهره مدرن بکن».
// The measured reason the old cell cannot be modernised by changing a number:
// it paints a flat tone plus a 1px rim, so its only depth cue is a hard line.
// The modern look needs depth from THREE VALUES — a low-alpha hairline, a top
// inner highlight, and a slightly rounder radius — and none of the three is
// reachable through `OBJ_BUTTON`'s four properties, so they have to be BAKED.
//   * radius 0.34 of the short side (was 0.28): a squircle, not a rounded rect.
//   * hairline at 13% white (was 190/255 ≈ 75%): a whisper, not a border.
//   * a TOP INNER HIGHLIGHT that fades out by 45% of the height — the single
//     cue that reads as «a surface catching light», and the reason a flat
//     32px button can look modern at all.
// The middle stays TRANSPARENT so the swatch's own colour shows through: the
// frame is depth, never a second opinion about the colour.
// ══════════════════════════════════════════════════════════════════════
function modernCellSkin(w, h, bg) {
  const rad = Math.min(w, h) * MODERN_RAD, cx = w / 2, cy = h / 2;
  const hw = (w - 1) / 2, hh = (h - 1) / 2;
  const buf = renderFxWH(w, h, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, rad);
    let col = [0, 0, 0, 0];
    if (d > -0.5) {
      const m = clamp01((d + 0.5) / 1.5);
      if (m > 0) col = over(col, pm(bg, 255 * m));
    }
    // the hairline: a whisper of white right on the edge
    const bw = clamp01(0.5 - Math.abs(d + 0.5));
    if (bw > 0) col = over(col, pm(MODERN_HAIR_RGB, MODERN_HAIR * bw));
    // the top inner highlight — fades over the first 45% of the height
    const ty = clamp01(1 - y / (h * MODERN_HIGHL_SPAN));
    const inner = clamp01(1 - Math.abs(d) / 6);
    if (ty > 0 && inner > 0) col = over(col, pm([255, 255, 255], MODERN_HIGHL * ty * ty * inner));
    return col[3] > 0 ? [col[0], col[1], col[2], col[3]] : null;
  });
  return { w, h, buf };
}

// The SELECTED cell: the same footprint and the same top highlight, with a
// 2px amber stroke INSIDE the edge and its glow. Same rule as before \u2014 the
// colour still shows through the middle, because the ring says «chosen», never
// «this is the colour».
function modernRingSkin(w, h, bg) {
  const rad = Math.min(w, h) * MODERN_RAD, cx = w / 2, cy = h / 2;
  const hw = (w - 1) / 2, hh = (h - 1) / 2;
  const buf = renderFxWH(w, h, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, rad);
    let col = [0, 0, 0, 0];
    const glow = clamp01(1 - Math.abs(d - 1.5) / 4.5);
    if (glow > 0) col = over(col, pm([255, 194, 71], 70 * glow * glow));
    const stroke = clamp01(1 - Math.abs(d + 1.0) / 1.6);
    if (stroke > 0) col = over(col, pm([255, 194, 71], 235 * stroke));
    const ty = clamp01(1 - y / (h * 0.45));
    const inner = clamp01(1 - Math.abs(d) / 6);
    if (ty > 0 && inner > 0) col = over(col, pm([255, 255, 255], 26 * ty * ty * inner));
    return col[3] > 0 ? [col[0], col[1], col[2], col[3]] : null;
  });
  return { w, h, buf };
}

// P-PAL-10 \u2014 THE STUDIO GLYPH: a hue ring, because the button opens the MIXER.
// A 20px dropper would be a lie about what is behind it; a ring of actual hues
// is the one mark that means «every colour» at a glance. Built per-pixel (a
// conic ramp cannot come from this generator's shape DSL), 2px stroke, hollow
// middle so it reads on both the chip and the plate.
// P-PAL-13 — THE STUDIO'S KNOB, i.e. «you are here». The preview draws it on the
// hue rail AND on the SV square: a white disc inside a dark ring with a soft drop
// shadow, so the mark reads on a bright yellow and on a near-black alike. Without
// it the studio answers «what colour is this» but never «where am I», and a colour
// picker with no position is a screenshot, not a control.
function palKnobSkin(size) {
  const c = size / 2, r = size * 0.34;
  const buf = renderFxWH(size, size, (x, y) => {
    const dx = x - c, dy = y - c;
    const d = Math.hypot(dx, dy);
    let col = [0, 0, 0, 0];
    // the shadow first — it is what lifts the disc off a same-value background
    const sh = clamp01(1 - Math.hypot(dx, dy - size * 0.08) / (r + size * 0.16));
    if (sh > 0) col = over(col, pm([0, 0, 0], 110 * sh * sh));
    const body = clamp01(1 - Math.abs(d - r) / 1.1);            // the dark ring
    if (body > 0) col = over(col, pm([6, 9, 14], 235 * body));
    const fill = clamp01(1 - Math.hypot(dx, dy) / (r - 1.2));   // the white disc
    if (fill > 0) col = over(col, pm([255, 255, 255], 255 * fill));
    const lip = clamp01(1 - Math.abs(Math.hypot(dx, dy - size * 0.06) - r * 0.62) / (r * 0.4));
    if (lip > 0) col = over(col, pm([255, 255, 255], 120 * lip * fill));
    return col[3] > 0 ? [col[0], col[1], col[2], col[3]] : null;
  });
  return { w: size, h: size, buf };
}
function studioRingSkin(size) {
  const c = size / 2, r = size * 0.36;
  const buf = renderFxWH(size, size, (x, y) => {
    const dx = x - c, dy = y - c;
    const d = Math.hypot(dx, dy);
    const w = Math.max(size * 0.115, 1.4);
    const a = clamp01(1 - Math.abs(d - r) / w);
    if (a <= 0) return null;
    let hh = (Math.atan2(dy, dx) * 180 / Math.PI + 450) % 360;
    const k = hh / 60, i = Math.floor(k) % 6, f = k - Math.floor(k);
    const q = 1 - f;
    let rgb;
    if (i === 0) rgb = [255, 255 * f, 0];
    else if (i === 1) rgb = [255 * q, 255, 0];
    else if (i === 2) rgb = [0, 255, 255 * f];
    else if (i === 3) rgb = [0, 255 * q, 255];
    else if (i === 4) rgb = [255 * f, 0, 255];
    else rgb = [255, 0, 255 * q];
    return [rgb[0] * a, rgb[1] * a, rgb[2] * a, 255 * a];
  });
  return { w: size, h: size, buf };
}
function roundRingSkin(w, h, bg) {
  const rad = Math.min(w, h) * 0.28, cx = w / 2, cy = h / 2;
  const hw = (w - 1) / 2, hh = (h - 1) / 2;
  const buf = renderFxWH(w, h, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, rad);
    let col = [0, 0, 0, 0];
    if (d > -0.5) {
      const m = clamp01((d + 0.5) / 1.5);
      if (m > 0) col = over(col, pm(bg, 255 * m));
    }
    const stroke = clamp01(1 - Math.abs(d + 1.9) / 1.1);
    if (stroke > 0) col = over(col, pm([255, 194, 71], 235 * stroke));   // #FFC247
    const glow = clamp01(1 - Math.abs(d + 4.4) / 2.2);
    if (glow > 0) col = over(col, pm([255, 194, 71], 55 * glow));
    return col[3] > 0 ? [col[0], col[1], col[2], col[3]] : null;
  });
  return { w, h, buf };
}

// --- pnl_nav.bmp : the 118x26 NAV pill (preview .nav). Dark gradient + rim +
//     top inset — the MQL button stays underneath purely as the click target
//     (footer-button pattern), caption + chevron ride on top.
function navSkin() {
  const W = NAV_W, H = NAV_H, rad = 7;
  const cx = W / 2, cy = H / 2;
  const hw = (W - 1) / 2, hh = (H - 1) / 2;
  const buf = renderFxWH(W, H, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, rad);
    if (d > 0.5) return null;
    const cov = clamp01(0.5 - d);
    const t = clamp01((y - (cy - hh)) / (2 * hh));
    let col = over([0, 0, 0, 0], pm(lerpColor([0x24, 0x2C, 0x39], [0x17, 0x1C, 0x26], t), 255));
    if (y < 1.6 && d > -1.7 && d < -0.3) col = over(col, pm([255, 255, 255], 24));
    const bw = clamp01(0.5 - Math.abs(d + 0.5));
    if (bw > 0) col = over(col, pm([0x33, 0x3C, 0x4C], 255 * bw));   // --fieldBd
    return [col[0] * cov, col[1] * cov, col[2] * cov, col[3] * cov];
  });
  return { w: W, h: H, buf };
}

// --- pal_card{26,22}.bmp : the palette popup face (preview .pal gradient +
//     radius). Replaces the flat CARD rect — same object name, same Z,
//     prefix-wiped. TWO bakes, one per cell size: MT4 crops a bitmap label and
//     never scales it, so one file cannot stand in for the other (P-DRAW-49).
function palCardSkin(h) {
  const W = PAL_W, H = h, rad = 13;
  const cx = W / 2, cy = H / 2;
  const hw = (W - 1) / 2, hh = (H - 1) / 2;
  const buf = renderFxWH(W, H, (x, y) => {
    const d = rrSdf(x, y, cx, cy, hw, hh, rad);
    if (d > 0.5) return null;
    const cov = clamp01(0.5 - d);
    const t = clamp01((y - (cy - hh)) / (2 * hh));
    let col = over([0, 0, 0, 0], pm(lerpColor([0x1E, 0x24, 0x2F], [0x14, 0x19, 0x22], t), 255));
    if (y < 1.6 && d > -1.7 && d < -0.3) col = over(col, pm([255, 255, 255], 19));
    const bw = clamp01(0.5 - Math.abs(d + 0.5));
    if (bw > 0) col = over(col, pm([0x2C, 0x34, 0x44], 255 * bw));
    return [col[0] * cov, col[1] * cov, col[2] * cov, col[3] * cov];
  });
  return { w: W, h: H, buf };
}

// --- pal_grip.bmp : the popup's carry grip (P-DRAW-49). Six muted dots on the
//     card's own grid, so the title says "I can be dragged" instead of only
//     being true. 12x12, the strip board's grip chip is a different asset.
function palGripSkin() {
  const S = 12;
  const buf = renderFx(S, (x, y) => {
    const dx = (x % 6) - 3, dy = (y % 6) - 3;
    const d = Math.hypot(dx, dy);
    if (d > 2.1) return null;
    return pm([0x8C, 0x96, 0xA6], Math.round(255 * clamp01(2.1 - d)));
  });
  return { w: S, h: S, buf };
}

// --- ds_top_l/m/r · ds_mid_l/r · ds_bot_l/m/r : DrawStrip plate skin (P-DRAW-29).
//     The strip wears the cards' own Obsidian-Gold surface at ITS OWN width: a
//     9-slice. Corners baked; middles baked wide (DS_MIDW) and cropped at runtime
//     via XSIZE/YSIZE (MT4 crops a smaller size, never stretches — the crop is
//     invisible because every middle is uniform along its crop axis).
//     Bands (content px): top 44 (quick row + gap) / mid 36 / bot 4; margin 14,
//     radius 10 — the same margin/radius language as pnl/bk skins. Body:
//     CARD_TOP->CARD_MID over the top band, flat CARD_MID middle (the mid-row
//     centre is a plain rect in DSTRIP_CLR_PANEL, one level off — invisible),
//     CARD_MID->CARD_BOT over the bottom 4px, so every seam lands on CARD_MID
//     and the composition cannot stripe. Shadow is uniform along each crop axis
//     by construction (straight-edge model), so caps and middles always agree.
// P-PAL-17 (2026-10-02) — THE COLOUR BOARD WEARS ITS OWN NINE, AT THE MODERN
// CORNER. `DS_R` is a `let` because the board bakes a rounder, brighter plate than
// the strip's: the board's cells already wear MODERN_* (P-PAL-11/12), and the last
// old-looking thing on that surface was the box AROUND them — a 14px corner and a
// flat #171C25 body under a 41px block of dead plate (the height was snapped up to
// the next 42px band, which the board no longer needs: its nine pieces are CROPPED).
// The set is baked at MODERN_PB_R with MODERN_PB_BD / MODERN_PB_HL, so the board's
// box speaks the same recipe as its cells, and the strip's and the settings panel's
// nine are byte-identical to what shipped before this (DS_R reset right after).
const DS_M = 14;
let   DS_R = 14;
const MODERN_PB_R  = 16;             // the modern corner radius (px, not a fraction)
const MODERN_PB_BD = [0x33, 0x3C, 0x4D];   // #333C4D — one step over the strip's #2C3444
const MODERN_PB_HL = 30;             // the top inner highlight's peak = MODERN_HIGHL
let   DS_CAP = DS_M + DS_R;          // 28 — corner cap width
const DS_EDGE = DS_M + 1;            // 15 — mid-row side strip (margin + border)
const DS_TOPC = 44, DS_MIDC = 42, DS_BOTC = 4;
const DS_TOPH = DS_M + DS_TOPC;      // 58
const DS_BOTH = DS_BOTC + DS_M;      // 18
const DS_MIDW = 640;                 // baked middle width (covers s_dsW <= 660)
const DS_MIDH = 42 * 24;             // 1008 — 24 mid bands of headroom

// signed distance to the card boundary, piece-local coords (negative inside).
// corner=0..3 (TL,TR,BL,BR) uses the infinite quarter-card model; edge=4..5
// (top/bottom straight edge) and 6..7 (left/right straight edge) the half-plane.
// P-DRAW-68 (2026-09-27): all FOUR half-planes measured the wrong side of their
// own edge. Every straight piece is blitted with its content rows/cols starting
// AT the plate's edge and its 14px shadow margin OUTSIDE, so "inside" is below
// the top edge, above the bottom, right of the left and left of the right — the
// shipped forms read the reverse, so each strip painted the BODY tone into the
// margin (13px of solid #171C25 where the card has a soft drop shadow), put its
// 1px border one pixel OUTSIDE the content rect, and left the top cap's 44px
// band transparent (measured: ds_top_m row 15..57 = A0, pnl_card7 at the same
// fraction = #212834..#1C222D). Net: a hard, shadowless, flat slab beside the
// cards' glass. The distance is now measured from the edge line towards the
// interior, which is what the corners' rrSdf always did.
function dsSdf(x, y, W, H, kind) {
  const big = 1000;
  if (kind <= 3) {
    let bx = x, by = y;
    if (kind === 1 || kind === 3) bx = W - 1 - bx;
    if (kind >= 2) by = H - 1 - by;
    return rrSdf(bx, by, DS_M + big, DS_M + big, big, big, DS_R);
  }
  if (kind === 4) return DS_M - y;             // top edge: content below
  if (kind === 5) return y - DS_BOTC;          // bottom edge: content above
  if (kind === 6) return DS_M - x;             // left edge: content right
  return x - (W - 1 - DS_M);                   // right edge: content left
}

// body tone at piece-local y for a band. P-DRAW-68: the content origin is the
// band's OWN edge, not DS_M — the bottom cap is blitted with its 4 content rows
// at its top (the margin hangs below), so its distance runs up from y = DS_BOTC
// and the band lands on CARD_BOT at the card's own bottom row, as the card bake
// does. The old shared `y - DS_M` read negative across the whole bottom cap, so
// it never reached CARD_BOT at all.
function dsBody(band, y) {
  if (band === 0) return lerpColor(CARD_TOP, CARD_MID, clamp01((y - DS_M) / DS_TOPC));
  if (band === 2) return lerpColor(CARD_MID, CARD_BOT, clamp01((DS_BOTC - y) / DS_BOTC));
  return CARD_MID.slice();
}

// --- P-DRAW-43 (2026-09-25) — THE PLATE'S TRANSPARENCY IS BAKED. MT4 has no
//     runtime image API and crops a bitmap instead of blending it, so a % plate
//     cannot be a slider over one file: every level is its own file set, and the
//     runtime row swaps the 8 piece resources. `t` is the level in percent; the
//     body, border, shadow and catchlight all scale by the same factor, so a
//     transparent plate is the SAME plate with its alpha multiplied — never a
//     different design. Level 0 keeps the shipped names (no file churn).
function dsSkinPiece(W, H, band, kind, t = 0, bd = CARD_BD, hl = 19) {
  const ka = 1 - clamp01(t / 100);
  const buf = renderFxWH(W, H, (x, y) => {
    let col = [0, 0, 0, 0];
    // drop shadow: the silhouette nudged down 5 (pnl's number), blurred to fit
    // the 14px margin — identical behaviour to the shipped panel cards.
    const sd = dsSdf(x, y - 5, W, H, kind);
    if (sd > 0 && sd < 13) {
      const k = 1 - sd / 13;
      col = over(col, pm(CARD_SHADOW, Math.round(175 * k * k * ka)));
    }
    const d = dsSdf(x, y, W, H, kind);
    if (d < 0.7) {
      if (d > -1.2) {
        col = over(col, pm(bd, 255 * ka));                      // 1px border
      } else {
        col = over(col, pm(dsBody(band, y), 255 * ka));        // obsidian body
        if (band === 0 && (y - DS_M) > -0.5 && (y - DS_M) < 1.0)
          col = over(col, pm([255, 255, 255], hl * ka));       // top catchlight
      }
    }
    return col[3] > 0 ? col : null;
  });
  return { w: W, h: buf.length / (W * 4), buf };
}

// The plate levels the gear's row offers, in percent. 0 == the shipped art.
const DS_PLATE_T = [0, 30, 60, 90];
function dsSkinFiles() {
  const set = [
    ['top_l', DS_CAP,  DS_TOPH, 0, 0],
    ['top_m', DS_MIDW, DS_TOPH, 0, 4],
    ['top_r', DS_CAP,  DS_TOPH, 0, 1],
    ['mid_l', DS_EDGE, DS_MIDH, 1, 6],
    ['mid_r', DS_EDGE, DS_MIDH, 1, 7],
    ['bot_l', DS_CAP,  DS_BOTH, 2, 2],
    ['bot_m', DS_MIDW, DS_BOTH, 2, 5],
    ['bot_r', DS_CAP,  DS_BOTH, 2, 3],
  ];
  const out = [];
  for (const t of DS_PLATE_T) {
    const sfx = t === 0 ? '' : '_t' + t;
    for (const [nm, W, H, band, kind] of set)
      out.push({ name: 'ds_' + nm + sfx + '.bmp', ...dsSkinPiece(W, H, band, kind, t) });
  }
  // P-PAL-17: the COLOUR BOARD's own nine — the modern corner, its own hairline
  // and its own highlight. Level 0 only: the board has no transparency levels
  // (P-DRAW-89 retired them), so a `_t*` set would be nine dead files per level.
  DS_R = MODERN_PB_R;
  DS_CAP = DS_M + DS_R;
  for (const [nm, W, H, band, kind] of set)
    out.push({ name: 'ds_pb_' + nm + '.bmp', ...dsSkinPiece(W, H, band, kind, 0, MODERN_PB_BD, MODERN_PB_HL) });
  DS_R = 14; DS_CAP = DS_M + DS_R;      // back to the shipped geometry for anything baked after this
  out.push(
    { name: 'dsg_btn_ghost.bmp', ...ftBtnSkin(null, false, 64) },
  );
  return out;
}

// ---------------------------------------------------------------- main
const outArg = process.argv.indexOf('--out');
if (outArg >= 0 && (!process.argv[outArg + 1] || process.argv[outArg + 1].startsWith('--')))
  throw new Error('--out needs a directory');
const outDirs = outArg >= 0
  ? [path.resolve(process.argv[outArg + 1])]
  : [path.join(__dirname, '..', 'Files', 'Icons')];
const iconsOnly = process.argv.includes('--icons-only');

function isIconSystemAsset(name) {
  if (name.startsWith('gl_')) return true;
  if (name.startsWith('bk_') && !['bk_strip.bmp', 'bk_dds.bmp', 'bk_ddw.bmp'].includes(name)) return true;
  if (/^(atr|basemark|custom|dots|eye|gear|hray|htf|leg|path|pin|ruler|scale|sessions|star|step|tools|zone|zones)_(off|on)\.bmp$/.test(name)) return true;
  if (/^(cp_handle|s1_handle|zb_handle|path_mid_dot)\.bmp$/.test(name)) return true;
  if (/^leg_handle_.*\.bmp$/.test(name)) return true;
  if (/^pnl_(knob|cb_|chip|dsw_|keycap|secdot_|subdot_|sw_|xbtn|add_|chev|chevr).*\.bmp$/.test(name)) return true;
  return name === 'pal_grip.bmp';
}

// ---------------------------------------------------------------- ICON-DIET (2026-09-12)
// Only emit what a runtime path can load — every other file is dead bytes
// in the repo AND link time in the compiler (each #resource is embedded).
// Audit 2026-09-12 (P-UI-28): ~485 of 727 files unreachable — retired accent
// families (R-GOLDALL forces gold everywhere), retired menu tools
// (TH3TOOL/FACTORBTN/NOBADGES), 14 unused glyph stems, card rows 17-20.
// Flip EMIT_RETIRED_ACCENTS + regen to restore all families. gl_nav_* stays:
// NAVC falls back to "nav" for forward nav rows (BiotakPanels.mqh:5078).
const EMIT_RETIRED_ACCENTS = false;
const ACCENT_EMIT = EMIT_RETIRED_ACCENTS ? ACCENT_NAMES : ['gold'];
// P-UI-131: 'alignL' left this set — the GENERAL card's MARGIN LEFT row wears it
// (a left-aligned stack IS the left margin picture), so the glyph is live art again.
const DEAD_GLYPHS = new Set(['alignR','bolt','down','grid','hand',
  'italic','lock','magnet','more','palette','search','trash','up','warn']);
// TH3TOOL-ON (2026-09-19): 'custom' left DEAD_ART — the TH3 ring item loads it
// again (BiotakMenu's CIR_TH3 resource + CircIconRes base).
const DEAD_ART = new Set(['ssls','chk','tl','factor','box']);

const files = [];
for (const [name, art] of Object.entries(ART)) {
  if (DEAD_ART.has(name)) continue;   // retired tools/glyphs, zero builders
  const onArt = name === 'eye' ? [...art, ...EYE_HIDDEN_SLASH] : art;
  files.push([name + '_off.bmp', () => render(28, art, OFF)]);
  files.push([name + '_on.bmp',  () => render(28, onArt, ON)]);
}

// Leg-meter HANDLE RINGS (P-LM-14/17/19) — baked, not chart-space: MT4 does not
// interpolate an object's time inside its own bar, so every chart-space ring
// the leg meter tried (an ellipse box on ±pixel probes, then a one-bar-wide
// one) collapsed to a hairline at working zoom. Direction pair: the user's own
// colours (2026-09-21, «لگ نزول قرمز و لگ صعودی آبی پررنگ») — a STRONG BLUE
// core for an up leg, RED for a down one, white halo under both so the handle
// reads on white AND black charts. Native-size canvases (15px ends, 11px mid) —
// OBJ_BITMAP_LABEL renders at the BMP's own size and TH3Tool centres it on the
// projected anchor (LegHandleAt/LegHandleAtXY).
const LEG_HALO_RGB  = [255, 255, 255];
const LEG_UP_RGB    = [31, 95, 255];     // bullish, strong blue — matches LEG_BULL_INK
const LEG_DN_RGB    = [224, 64, 64];     // bearish, red — matches LEG_BEAR_INK
files.push(['leg_handle_up.bmp', () => render(15, [
  Object.assign(ring(16, 16, 12.5, 7), { color: LEG_HALO_RGB }),
  Object.assign(cfill(16, 16, 10),     { color: LEG_UP_RGB }),
  ...arrowArt(16, 20, 16, 12, 1.8, 3.0, false, LEG_HALO_RGB),
], LEG_UP_RGB)]);
files.push(['leg_handle_up_mid.bmp', () => render(11, [
  Object.assign(ring(16, 16, 12.5, 7), { color: LEG_HALO_RGB }),
  Object.assign(cfill(16, 16,  9.5),   { color: LEG_UP_RGB }),
  Object.assign(seg(16, 12.5, 16, 19.5, 1.6), { color: LEG_HALO_RGB }),
], LEG_UP_RGB)]);
files.push(['leg_handle_dn.bmp', () => render(15, [
  Object.assign(ring(16, 16, 12.5, 7), { color: LEG_HALO_RGB }),
  Object.assign(cfill(16, 16, 10),     { color: LEG_DN_RGB }),
  ...arrowArt(16, 12, 16, 20, 1.8, 3.0, false, LEG_HALO_RGB),
], LEG_DN_RGB)]);
files.push(['leg_handle_dn_mid.bmp', () => render(11, [
  Object.assign(ring(16, 16, 12.5, 7), { color: LEG_HALO_RGB }),
  Object.assign(cfill(16, 16,  9.5),   { color: LEG_DN_RGB }),
  Object.assign(seg(16, 12.5, 16, 19.5, 1.6), { color: LEG_HALO_RGB }),
], LEG_DN_RGB)]);
// P-LM-18/P-LM-20 — the SELECTED pair: a RING AROUND A DOT — a thick
// direction-coloured ring with a small solid core inside it — against the
// resting SOLID DISC above. The user: «حالت سلکتش با سلکت نبودنش اصلا متوجه
// نمیشیم همش یک شکل» AND «موقع سلکت دایره‌ها بهم مریزه ... جز از یک چیز باید
// باشن». A hollow ring alone read as a THINNER dot at a glance and as a broken
// one at small zoom; the ring+core keeps the same visual WEIGHT as the resting
// disc (the family stays one shape) while changing its FACE completely, and the
// core keeps the direction colour through the selection so the ink never drops.
// Same canvases and centre, so the grab radii and the exact-centre rule are
// untouched; only the raster changes.
files.push(['leg_handle_up_sel.bmp', () => render(15, [
  Object.assign(ring(16, 16, 12.5, 7),  { color: LEG_HALO_RGB }),
  Object.assign(ring(16, 16, 11,   7.5), { color: LEG_UP_RGB }),
  Object.assign(cfill(16, 16,  4),      { color: LEG_UP_RGB }),
], LEG_UP_RGB)]);
files.push(['leg_handle_up_mid_sel.bmp', () => render(11, [
  Object.assign(ring(16, 16, 12.5, 7),  { color: LEG_HALO_RGB }),
  Object.assign(ring(16, 16, 10.5, 7),  { color: LEG_UP_RGB }),
  Object.assign(cfill(16, 16,  3),      { color: LEG_UP_RGB }),
], LEG_UP_RGB)]);
files.push(['leg_handle_dn_sel.bmp', () => render(15, [
  Object.assign(ring(16, 16, 12.5, 7),  { color: LEG_HALO_RGB }),
  Object.assign(ring(16, 16, 11,   7.5), { color: LEG_DN_RGB }),
  Object.assign(cfill(16, 16,  4),      { color: LEG_DN_RGB }),
], LEG_DN_RGB)]);
files.push(['leg_handle_dn_mid_sel.bmp', () => render(11, [
  Object.assign(ring(16, 16, 12.5, 7),  { color: LEG_HALO_RGB }),
  Object.assign(ring(16, 16, 10.5, 7),  { color: LEG_DN_RGB }),
  Object.assign(cfill(16, 16,  3),      { color: LEG_DN_RGB }),
], LEG_DN_RGB)]);
// P-UI-98d — the hand-set lines' drag handles: ONE circular icon per line,
// green for the custom price line, red for the step-1 handles. The leg meter's
// own disc language (white halo under a solid colour core, so the icon reads on
// white AND black charts), 15px, centred on the line at the screen's horizontal
// middle. User order: «نشانه ها هندلر وسط خط باشه و به صورت ایکون درگ و به
// صورت دایره باشه از هر طرف وسط».
const CP_HANDLE_RGB = [46, 204, 113];   // green — the armed custom price line
const S1_HANDLE_RGB = [235, 67, 52];    // red   — the armed step-1 handles
// P-UI-98q: the green circle is the placement's whole face (the custom price
// line is never painted), so it reads one size up (19px vs the reds' 15px).
// Same 32-unit art — the rasterizer scales it — centred with CP_HANDLE_HALF.
files.push(['cp_handle.bmp', () => render(19, [
  Object.assign(ring(16, 16, 12.5, 7), { color: LEG_HALO_RGB }),
  Object.assign(cfill(16, 16, 10),     { color: CP_HANDLE_RGB }),
  Object.assign(seg(10, 16, 22, 16, 1.7), { color: LEG_HALO_RGB }),
  Object.assign(seg(16, 10, 16, 22, 1.7), { color: LEG_HALO_RGB }),
], CP_HANDLE_RGB)]);
files.push(['s1_handle.bmp', () => render(15, [
  Object.assign(poly([[16, 2], [30, 16], [16, 30], [2, 16]]), { color: LEG_HALO_RGB }),
  Object.assign(poly([[16, 6], [26, 16], [16, 26], [6, 16]]), { color: S1_HANDLE_RGB }),
  Object.assign(pl([[10, 19], [13, 16], [16, 19], [19, 16], [22, 19]], 1.6), { color: LEG_HALO_RGB }),
], S1_HANDLE_RGB)]);
// P-ZB-01 (2026-11-16) - THE ZONE BAND'S OWN HANDLE, blue as the user asked
// («یک نقطه آبی بیاد»). ONE state: a solid blue core on the band's edge. P-ZB-07
// retired the second state (a donut that meant "this drag moves the step") together
// with the mode it advertised: a band edge can only write a band edge, so there is
// no second meaning to draw.
const ZB_HANDLE_RGB = [52, 152, 235];   // blue - the zone band's edge
files.push(['zb_handle.bmp', () => render(15, [
  Object.assign(poly([[16, 2], [30, 16], [16, 30], [2, 16]]), { color: LEG_HALO_RGB }),
  Object.assign(poly([[16, 6], [26, 16], [16, 26], [6, 16]]), { color: ZB_HANDLE_RGB }),
  Object.assign(seg(16, 10, 16, 22, 2.0), { color: LEG_HALO_RGB }),
], ZB_HANDLE_RGB)]);
// Base Box MINI floating strip (item 13) — obsidian glass: light outlined
// glyphs on the dark strip, amber only for the locked padlock.
// R-BKSTRIP 2026-09-07.
files.push(['bk_bucket.bmp',   () => render(24, BK_BUCKET,   BK_DARK)]);
files.push(['bk_pencil.bmp',   () => render(24, BK_PENCIL,   BK_DARK)]);
files.push(['bk_text.bmp',     () => render(24, BK_TEXT,     BK_DARK)]);
// P-UI-132 (2026-09-29) — THE THREE STATE FAMILIES ARE CELL-SIZED NOW. Measured
// by tools/icon-sheet.py: style/width/ray were 16px art in the strip's 32px
// cells, so they sat with 16px of air around them while every neighbour
// (bk_more, bk_gear, bk_levels, bk_bucket…) was 24px with 8 — one row, two icon
// scales, and the three state carriers read as smudges at chart zoom. The art is
// in the 32-unit space either way (render() rasterises it), so this is the same
// drawing one size up. The two seats that paint them are the strip's cells and
// the Base Box MINI dropdown rows (BiotakPanels BkDd), both re-derived for 24.
for (let i = 0; i < 5; i++) files.push(['bk_style' + i + '.bmp', () => render(24, BK_STYLES[i], BK_DARK)]);
for (let i = 1; i <= 5; i++) files.push(['bk_w' + i + '.bmp', () => render(24, bkWidthArt(i), BK_DARK)]);
files.push(['bk_lock_off.bmp', () => render(24, BK_LOCK_OFF, BK_DARK)]);
files.push(['bk_lock_on.bmp',  () => render(24, BK_LOCK_ON,  BK_DARK)]);
files.push(['bk_del.bmp',      () => render(24, BK_DEL,      BK_DARK)]);
files.push(['bk_dirflip.bmp',  () => render(24, BK_DIRFLIP,  BK_DARK)]);   // P-BK-111: the direction cell
files.push(['bk_more.bmp',     () => render(24, BK_MORE,     BK_DARK)]);
// P-DRAW-13 (2026-09-23) — DrawStrip V6 faces (see the art above).
for (let i = 0; i < 4; i++) files.push(['bk_ray' + i + '.bmp', () => render(24, BK_RAYS[i], BK_DARK)]);
files.push(['bk_glyph.bmp',    () => render(24, BK_GLYPH,    BK_DARK)]);
files.push(['bk_levels.bmp',   () => render(24, BK_LEVELS,   BK_DARK)]);
files.push(['bk_gear.bmp',     () => render(24, BK_GEAR,     BK_DARK)]);
files.push(['bk_grip.bmp',     () => render(24, BK_GRIP,     BK_DARK)]);
files.push(['bk_copy.bmp',     () => render(24, BK_COPY,     BK_DARK)]);
files.push(['bk_undo.bmp',     () => render(24, BK_UNDO,     BK_DARK)]);
// P-DRAW-13 — ON-state faces for the toggles (FILL / LOCK / BACK).
// P-DRAW-47 (2026-09-26) — THE INK IS THE ACCENT, not dark. These were drawn
// in `BK_DARKINK` for a SOLID gold plate, but the ON face the strip really lays
// down is `pnl_chip_gold.bmp`, a TRANSLUCENT gold wash: measured, that art's own
// mean luminance is ~12 over a wash whose premultiplied mean is (33,22,0), so an
// ON toggle showed NO glyph at all («کلیک میکنم روش تیره میشه و دیده نمیشه»).
// The preview's rule is accent ink on the accent wash (`.scell.on{color:accent}`).
const BK_GOLDINK = [255, 194, 71];   // ON ink: warm gold on the accent wash
const BK_FILL_ON = [   // filled rect (twin of the bucket's "on" meaning)
  { ...rfill(7.5, 10.5, 24.5, 21.5), color: BK_GOLDINK },
  ...rect(7.5, 10.5, 24.5, 21.5, 2.2),
];
const BK_BACK_ON = [   // two layers behind a foreground candle
  ...rect(4, 8, 20, 24, 2.0),
  ...rect(8, 4, 24, 20, 2.0),
  seg(16, 7, 16, 11, 1.5), rfill(13.5, 11, 18.5, 21), seg(16, 21, 16, 25, 1.5),
];
//--- P-UI-131 (2026-10-02): THE BACK SEAT'S OFF FACE IS A TWIN OF ITS ON FACE, not a
//--- different glyph. MEASURED on the live witness (`[drawstrip] SLOT slot=9
//--- name=Behind candles obj="Rectangle 16147" -> 1 read=1 fill=1 child=1`, then
//--- `-> 0 read=0 fill=1 child=1`): the tap writes exactly the right slot and
//--- `fill=1` never moves, so «این آیکون رنگ fill باکس رو خاموش و روشن میکنه» was the
//--- SEAT, not the write — and the seat was the reason. Every other toggle wears ONE
//--- shape in two inks (`bk_lock_off`/`bk_lock_on_g`, `bk_ext_off`/`bk_ext_on`,
//--- `bk_half_off`/`bk_half_on`, `bk_bucket`/`bk_fill_on` — P-DRAW-47's amber twins),
//--- but BACK wore `gl_layers_m` (grey chevrons, 26px) when off and `bk_back_on`
//--- (amber overlapping rects, 24px) when on: two shapes, two canvases, one control.
//--- So a press that moved the drawing BEHIND the candles read as a different button
//--- being pressed, and for a filled box the interior going behind the bars reads as
//--- its colour switching off. Same drawing, same 24 canvas, the plate ink.
files.push(['bk_back_off.bmp',  () => render(24, BK_BACK_ON,   BK_DARK)]);
const BK_LOCK_ON_G = [   // CLOSED padlock (twin of bk_lock_on for the gold-wash face)
  ...rect(9.5, 15.5, 22.5, 24.5, 2.2),
  seg(12.5, 15.5, 12.5, 10.5, 2.2), seg(12.5, 10.5, 19.5, 10.5, 2.2), seg(19.5, 10.5, 19.5, 15.5, 2.2),
  cfill(16, 19.5, 1.9),
];
// P-DRAW-64a (2026-09-27) — THE FILL FAMILY'S TWO EXTRAS (the strip's own cells).
// OFF is the plate ink, ON is the amber twin, and each ON art is deliberately
// QUIET — one shape, no clutter — because a box the user just switched on must
// not read as a busy cell («وقتی روشن کرد زیاد شلوغ به چشم نیاد»).
// The HALF cell is the user's own sketch (fourth cut): a solid block with a dashed
// line across its middle. The 50 % mark is a CUT, not a second ink — two solid slabs
// with the midline band open, the dashes the block's OWN colour bridging it — so the
// one art reads on the dark face and on the gold wash alike, and nothing in it can
// be read as a filled interior (the two cuts before it were refused for exactly that).
const BK_HALF_SOLID = [   // the 24x12 block (32-space art), split by its open midline band
  rfill(4.0, 8.0, 28.0, 15.1),
  rfill(4.0, 16.9, 28.0, 24.0),
  ...dashSegs(4.0, 16.0, 28.0, 16.0, 3.4, 2.0, 1.6),
];
const BK_HALF_OFF = [...BK_HALF_SOLID];
const BK_HALF_ON = [...BK_HALF_SOLID];
const BK_EXT_OFF = [   // the far edge, standing still
  seg(6.5, 8.0, 6.5, 24.0, 2.4),
  seg(11.0, 16.0, 24.0, 16.0, 2.2),
  seg(24.0, 16.0, 18.5, 11.0, 2.2), seg(24.0, 16.0, 18.5, 21.0, 2.2),
];
const BK_EXT_ON = [   // ... and the edge travelling with the newest bar
  seg(6.5, 8.0, 6.5, 24.0, 2.4),
  seg(15.5, 16.0, 27.5, 16.0, 2.2),
  seg(27.5, 16.0, 22.0, 11.0, 2.2), seg(27.5, 16.0, 22.0, 21.0, 2.2),
];
files.push(['bk_half_off.bmp', () => render(24, BK_HALF_OFF, BK_DARK)]);
files.push(['bk_half_on.bmp',  () => render(24, BK_HALF_ON,  BK_GOLDINK)]);
// P-UI-139/140 (2026-10-02, MEASURED: the tap that was meant for this cell landed on
// `slot=9 Behind candles` — `[drawstrip] SLOT slot=9 name=Behind candles obj=
// "THLevels_PATH_…_7" -> 1 read=1` — because a PATH wore the BOX's own art, a solid
// block cut by a dashed midline, at 24px beside two other block glyphs). A control
// whose face is the neighbour's face is the C-05/C-08 failure one row over. So the
// path's answer has its own art: TWO LEGS with a small dot ON each leg's middle —
// the feature itself, at the same 24 canvas and the same plate/amber twins.
// P-UI-140: the path's mid-marker ink — the path's OWN colour at draw time (the
// marker wears the drawing's blended ink by re-pointing the raster's `BGCOLOR`-free
// twin); the baked default is the path's birth blue so a marker whose path never
// picked a colour still reads on both chart themes.
const PATH_MID_INK_RGB = [65, 105, 225];  // royal blue, PATH_COLOR
const BK_MID_OFF = [  seg(6.5, 22.5, 14.0, 9.0, 2.3), seg(14.0, 9.0, 20.5, 20.0, 2.3),
  cfill(10.2, 15.7, 2.3), cfill(17.2, 14.5, 2.3),
];
const BK_MID_ON = [...BK_MID_OFF];
files.push(['bk_mid_off.bmp', () => render(24, BK_MID_OFF, BK_DARK)]);
files.push(['bk_mid_on.bmp',  () => render(24, BK_MID_ON,  BK_GOLDINK)]);
// P-UI-140 (2026-10-02, MEASURED: `mid PASS … made=6 … sz=0x0 ink=0 z=50 tf=0`).
// The marker is an OBJ_ELLIPSE and MT4 gives an ellipse its SIZE FROM THE SECOND
// ANCHOR, not from XSIZE/YSIZE — with 0,0 for the second anchor it measured 0x0 and
// carried no timeframe, i.e. six objects that exist and draw nothing. A fixed-PIXEL
// round marker therefore cannot be a time/price shape at all; it is a baked disc on a
// pixel seat, which is exactly what this product already does for the leg's own mid
// handle (P-LM-11/P-LM-19: an 11px raster with the white halo, placed by centre).
// One shape, the halo that makes it read on white AND black charts, 11px — SMALLER
// than the path's own vertex handles (19px), which is the whole ask.
files.push(['path_mid_dot.bmp', () => render(11, [
  Object.assign(ring(16, 16, 13.0, 6.0), { color: LEG_HALO_RGB }),
  Object.assign(ring(16, 16, 8.5, 5.0), { color: PATH_MID_INK_RGB }),
], PATH_MID_INK_RGB)]);
//--- P-ANCHOR-LAST-MOVE (2026-10-22): THE ANCHOR SEAT. It replaced a row on the ATR
//--- labels card, where the switch never belonged — its two owners are the BaseKnot
//--- box and the leg ruler, and it reads the ATR AT a bar instead of now. So the art
//--- is a TARGET: a ring with four ticks and a centre dot, i.e. "measure here". One
//--- shape in two inks like every other toggle on this row (bk_half, bk_mid, bk_back)
//--- — OFF in the plate ink, ON in the amber ink the ON wash needs.
const BK_ANCHOR = [
  ring(16, 8.5, 3.2, 1.9),
  seg(16, 11.5, 16, 27, 2.3),
  seg(9, 16, 23, 16, 2.1),
  pl([[10, 25], [16, 29], [22, 25]], 2.2),
  cfill(16, 16, 2.3),
];
files.push(['bk_anchor_off.bmp', () => render(24, BK_ANCHOR, BK_DARK)]);
files.push(['bk_anchor_on.bmp',  () => render(24, BK_ANCHOR, BK_GOLDINK)]);
files.push(['bk_ext_off.bmp',  () => render(24, BK_EXT_OFF,  BK_DARK)]);
files.push(['bk_ext_on.bmp',   () => render(24, BK_EXT_ON,   BK_GOLDINK)]);
files.push(['bk_fill_on.bmp',   () => render(24, BK_FILL_ON,   BK_GOLDINK)]);
files.push(['bk_back_on.bmp',   () => render(24, BK_BACK_ON,   BK_GOLDINK)]);
files.push(['bk_lock_on_g.bmp', () => render(24, BK_LOCK_ON_G, BK_GOLDINK)]);
files.push(['bk_chev.bmp',     () => render(16, BK_CHEV,     BK_DARK)]);
// ICON-DIET: badge.bmp (NOBADGES gates every create/show — purges use
// ObjectDelete and need no file) and knob.bmp (superseded by pnl_knob.bmp)
// have zero runtime paths, so they are not emitted.
files.push(['circ_off.bmp', () => circSkin(false)]);
files.push(['circ_on.bmp',  () => circSkin(true)]);
// P-UI-162: one baked pair per taper side (box s+8 == canvas s+8). The pair
// above IS the nine-seat look (byte-identical); these cover 10..13+ seats.
files.push(['circ_off_43.bmp', () => circSkin(false, 43)]);
files.push(['circ_on_43.bmp',  () => circSkin(true, 43)]);
files.push(['circ_off_39.bmp', () => circSkin(false, 39)]);
files.push(['circ_on_39.bmp',  () => circSkin(true, 39)]);
files.push(['circ_off_35.bmp', () => circSkin(false, 35)]);
files.push(['circ_on_35.bmp',  () => circSkin(true, 35)]);
files.push(['circ_off_32.bmp', () => circSkin(false, 32)]);
files.push(['circ_on_32.bmp',  () => circSkin(true, 32)]);
files.push(['circ_off_30.bmp', () => circSkin(false, 30)]);
files.push(['circ_on_30.bmp',  () => circSkin(true, 30)]);
files.push(['orb_bg.bmp',   () => orbSkin()]);
// P-UI-161 — THE RING-MEMBERSHIP STAR (the Tools cells' top-right mark). The
// badge's own disc language: a near-full deep-navy plate (BADGE_RING) so the
// mark reads on white AND black charts, carrying a 5-point star — silver when
// the item is NOT in the main ring, amber when it is. Same 16px canvas as the
// badge (CIRC_STAR_SIZE == CIRC_BADGE_SIZE 16), so it seats on the cell corner.
const STAR_PTS = (() => {
  const pts = [], cx = 16, cy = 16, R = 11.0, r = R * 0.382;
  for (let i = 0; i < 10; i++) {
    const a = -Math.PI / 2 + i * Math.PI / 5;
    const rad = (i % 2 === 0) ? R : r;
    pts.push([cx + rad * Math.cos(a), cy + rad * Math.sin(a)]);
  }
  return pts;
})();
const STAR_ART = [
  Object.assign(cfill(16, 16, 14.5), { color: BADGE_RING }),
  { t: 'POLY', pts: STAR_PTS },
];
files.push(['star_off.bmp', () => render(16, STAR_ART, OFF)]);
files.push(['star_on.bmp',  () => render(16, STAR_ART, ON)]);
// ICON-DIET 2026-09-27: orb_word.bmp is no longer emitted. ORBWORD-OFF
// (2026-09-12) commented out CircOrbRes's only word branch, so 20 KB rode
// along in every .ex4 drawing nothing. The builder (orbWordFromMaster) and its
// master stay in place; restoring the wordmark is one files.push() plus the
// #resource in BiotakMenu.mqh.

// settings-panel v2 skins (non-square capable) — تا 12 ردیف برای پنل باکس‌ها
const panelFiles = [
  { name: 'bk_strip.bmp',    ...bkStripSkin() },
  { name: 'bk_dds.bmp',      ...bkDdSkin(216, 192) },   // STYLE menu (wide)
  { name: 'bk_ddw.bmp',      ...bkDdSkin(120, 192) },   // WIDTH menu (narrow)
  { name: 'pnl_knob.bmp',    ...pnlKnobSkin() },
  // RICH-MT4 (2026-09-11): baked gloss/glass/nav/palette skins — see the
  // RICH-MT4 block above for the contract. One accent-independent file each
  // (transparent middles), except the palette card which is one gradient.
  { name: 'pnl_trackgloss.bmp', ...trackGlossSkin() },
  { name: 'pnl_glass22.bmp',    ...glassSkin(22, 22) },
  { name: 'pnl_glass46.bmp',    ...glassSkin(46, 22) },
  { name: 'pnl_glass38.bmp',    ...glassSkin(38, 20) },
  // ICON-DIET 2026-09-27: pnl_glass32 and pnl_glass28 are GONE. P-DRAW-33
  // baked them for the strip's 32px cells and the gear's 28px swatch grid, but
  // the gear/picker/recent faces ended up on ds_cell32 / ds_ring32 /
  // ds_swatch24 instead, and the icon diet then deleted the last
  // pnl_glass28 caller. MT4 crops a bitmap and never scales it, so the rule
  // P-DRAW-33 states still holds — ds_* carries it at the sizes actually drawn.
  // TV parity rounded palette cells (opaque corner mask in the owning plate tone).
  // P-DRAW-49: the popup's cells are 26px (the design) with a 22px fallback for a
  // window the big one does not fit, and MT4 crops a bitmap and never scales it —
  // so each size is its own cell AND its own ring (P-DRAW-33's rule, unchanged).
  { name: 'pal_cell26.bmp',     ...roundCellSkin(26, 26, [26, 32, 42]) },
  { name: 'pal_cell22.bmp',     ...roundCellSkin(22, 22, [26, 32, 42]) },
  // ...and the ring the SELECTED cell wears in their place (same sizes).
  // ...and the STRIP's own 24px swatch (`#strip .swcell` — 24px, radius 6, a
  // 1px white hairline), the colour cell's face inside its 32px cell.
  { name: 'pal_ring26.bmp',     ...roundRingSkin(26, 26, [26, 32, 42]) },
  { name: 'pal_ring22.bmp',     ...roundRingSkin(22, 22, [26, 32, 42]) },
  { name: 'pnl_nav.bmp',        ...navSkin() },
  { name: 'pal_card26.bmp',     ...palCardSkin(PAL_H_BIG) },
  { name: 'pal_card22.bmp',     ...palCardSkin(PAL_H_SML) },
  { name: 'pal_grip.bmp',       ...palGripSkin() },
  // P-PAL-09/10 (2026-10-02): the MODERN faces of the colour board. The old
  // cell (ds_cell32 / ds_ring32) is RETIRED WITH THESE \u2014 same names would be two
  // looks for one control, so the new art takes the names and the painter needs
  // no edit at all. `tools/check-resources.js` answers that each is answered at
  // its own canvas, and `tools/check-icon-deploy.js` that every hosting terminal
  // serves these bytes.
  { name: 'ds_cell32.bmp',      ...modernCellSkin(32, 32, [23, 28, 37]) },
  { name: 'ds_ring32.bmp',      ...modernRingSkin(32, 32, [23, 28, 37]) },
  { name: 'ds_swatch24.bmp',    ...modernCellSkin(24, 24, [23, 28, 37]) },
  { name: 'ds_palstudio.bmp',   ...studioRingSkin(20) },
  { name: 'ds_palknob.bmp',     ...palKnobSkin(16) },
  // P-DRAW-29 (2026-09-24): the DrawStrip plate skin (9-slice, see above).
  // The mid-row centre is a plain DSTRIP_CLR_PANEL rect (no file); the two
  // side strips tile it vertically, the middles crop it horizontally.
  { name: 'pnl_cb_on.bmp',   w: 20, h: 20, buf: render(20, cbArt(true), CB_NAVY) },
  { name: 'pnl_cb_off.bmp',  w: 20, h: 20, buf: render(20, cbArt(false), [255, 255, 255]) },
  // R-SUBLADDER (2026-09-11): Tools sub-menu grid — cells + one panel per
  // visible row count (1..4), plus a paged variant (+SUB_GRID_PGR) per row count.
  { name: 'cell_off.bmp',    ...cellSkin(false) },
  { name: 'cell_on.bmp',     ...cellSkin(true)  },
];
panelFiles.push(...dsSkinFiles());

// One card skin per ROW COUNT: BiotakPanels.mqh resolves
// "::Files\Icons\pnl_card" + cardRows + ".bmp", so the file name IS the row
// count. Never stretch one skin across counts — the 14px corners and the 1px
// border distort. P-UI-131: counts 1 and 2 are emitted and the MQL floor is 1
// — the GENERAL card took MAX LEVELS off the Step card, whose TH mode is then
// a lone TAB row, and the Hover Chip card is two rows.
// ICON-DIET 2026-09-27: 11..16 (+f) follow 17..20 — 11.4 MB, 800 KB to 1.1 MB EACH
// for a row count no card can present. The lookup lives ONLY in the !wide branch
// and PnlIsWide() is rowsCount > PNL_WIDE_MIN_ROWS (10), so the index reaching
// this clamp can never exceed 10. Must stay equal to the MQL's PNL_CARD_ROWS_MAX.
const PNL_CARD_ROWS_MAX = 10;
for (let r = 1; r <= PNL_CARD_ROWS_MAX; r++) {
  panelFiles.push({ name: 'pnl_card' + r + '.bmp',  ...pnlCardSkin(r, false) });
  // ICON-DIET 2026-09-27: the `.fade` variant is RETIRED (pnl_card1f..10f =
  // 4.71 MB, 34% of the payload, differing from their plain twins in 26 rows).
  // PnlCardFade() cards now overlay pnl_cardfade.bmp instead — the same
  // mechanism the wide body already uses for pnl_cardWfade.bmp (cardFadeWash).
}
// ...so the wash itself, once, at narrow width:
panelFiles.push({ name: 'pnl_cardfade.bmp', ...cardFadeWash() });
// WIDE-CARDS: the pnl_cardW{1..12}[f] bake is RETIRED (ICON-DIET 2026-09-27,
// 25.4 MB — the largest byte win in the repo, and it produced nothing). Since
// P-UI-71b a wide body is COMPOSED from pnl_cardWtop/mid/bot + the .fade wash,
// so the MQL never looks a width up by row count. Only those four pieces ship.
for (let r = 1; r <= SUB_GRID_ROWS_MAX; r++) {
  panelFiles.push({ name: 'sub_panel_r' + r + '.bmp',  ...subPanelSkin(r, false) });
  panelFiles.push({ name: 'sub_panel_r' + r + 'p.bmp', ...subPanelSkin(r, true)  });
}

// R-PANELCHIP (2026-09-11): per-row icon chips for the 13 redesign cards.
//   1 neutral chip + 6 accent chips, then 57 glyphs in muted + 6 accent inks.
//   Chip and glyph are separate objects so one chip serves every glyph; the
//   accent travels in the glyph ink (preview .gl.on { color: var(--a1) }).
const chipFiles = [
  { name: 'pnl_chip.bmp', ...chipSkin(null) },
];
for (const a of ACCENT_EMIT) chipFiles.push({ name: 'pnl_chip_' + a + '.bmp', ...chipSkin(ACCENTS[a]) });

const glyphFiles = [];
const glyphNames = Object.keys(GLYPHS);
// ICON-DIET 2026-09-27: 'reset' is muted-only. The panel's Reset footer button is
// created with primary=false (BiotakPanels.mqh), so PnlGlyphRes only ever takes
// the false branch for it and asks for gl_reset_m.bmp; gl_reset_gold.bmp was
// 954 bytes of a face no call site makes. A glyph that has a muted face but no
// accent face belongs here — the row "one runtime bitmap = one #resource"
// (P-UI-06) then has nothing to miss.
const NO_ACCENT_GLYPHS = new Set(['reset']);
for (const g of glyphNames) {
  if (DEAD_GLYPHS.has(g)) continue;
  glyphFiles.push({ name: 'gl_' + g + '_m.bmp', ...glyphSkin(g, GLYPH_MUTED) });
  if (NO_ACCENT_GLYPHS.has(g)) continue;
  for (const a of ACCENT_EMIT) glyphFiles.push({ name: 'gl_' + g + '_' + a + '.bmp', ...glyphSkin(g, ACCENTS[a].a1) });
}
// --aInk inks for the glyphs that sit ON an accent ramp (.mark, .btn.primary)
for (const g of INK_GLYPHS) {
  if (glyphNames.indexOf(g) < 0 || DEAD_GLYPHS.has(g)) continue;
  for (const a of ACCENT_EMIT) glyphFiles.push({ name: 'gl_' + g + '_i_' + a + '.bmp', ...glyphSkin(g, A_INK[a]) });
}
panelFiles.push(...chipFiles, ...glyphFiles);

// R-PANELUI2: per-accent chrome (mark · switch · value chip · rail · dot ·
// washes) plus the neutral pieces (count pill, keycap, close button).
const uiFiles = [
  { name: 'pnl_cntchip.bmp', ...cntChipSkin() },
  { name: 'pnl_keycap.bmp',  ...keycapSkin()  },
  { name: 'pnl_xbtn.bmp',    ...xBtnSkin()    },
  { name: 'pnl_secband.bmp', ...secBandSkin(false) },
  { name: 'pnl_secbandW.bmp', ...secBandSkin(true) },
  { name: 'pnl_subdot_amber.bmp', ...subDotSkin([0xFF, 0xAB, 0x00]) },
  { name: 'pnl_subdot_jade.bmp',  ...subDotSkin([0x12, 0xB8, 0x86]) },
];
for (const a of ACCENT_EMIT) {
  uiFiles.push({ name: 'pnl_mark_' + a + '.bmp',    ...markSkin(a)     });
  uiFiles.push({ name: 'pnl_sw_on_' + a + '.bmp',   ...swSkin(a, true)  });
  uiFiles.push({ name: 'pnl_vchip_' + a + '.bmp',   ...vchipSkin(a)     });
  uiFiles.push({ name: 'pnl_rail_' + a + '.bmp',    ...railSkin(a)      });
  uiFiles.push({ name: 'pnl_secdot_' + a + '.bmp',  ...secDotSkin(a)    });
  uiFiles.push({ name: 'pnl_topbar_' + a + '.bmp',  ...topBarSkin(a, false)    });
  uiFiles.push({ name: 'pnl_hair_' + a + '.bmp',    ...hairSkin(a, false)      });
  uiFiles.push({ name: 'pnl_topbarW_' + a + '.bmp', ...topBarSkin(a, true)     });
  uiFiles.push({ name: 'pnl_hairW_' + a + '.bmp',   ...hairSkin(a, true)       });
  uiFiles.push({ name: 'pnl_actbg_' + a + '.bmp',   ...actWashSkin(a)   });
  uiFiles.push({ name: 'pnl_dsw_on_' + a + '.bmp',  ...dualSwSkin(a, true) });
  uiFiles.push({ name: 'pnl_add_' + a + '.bmp',     ...addCellSkin(a)      });
  uiFiles.push({ name: 'pnl_chev_' + a + '.bmp',    ...chevSkin(a)         });
  uiFiles.push({ name: 'pnl_chevr_' + a + '.bmp',   ...chevRSkin(a)        });
}
uiFiles.push({ name: 'pnl_sw_off.bmp',  ...swSkin('gold', false) });
uiFiles.push({ name: 'pnl_dsw_off.bmp', ...dualSwSkin('gold', false) });
// footer buttons — .btn.ghost (Reset) + .btn.primary (Done, per accent)
uiFiles.push({ name: 'pnl_btn_ghost.bmp', ...ftBtnSkin(null, false) });
for (const a of ACCENT_EMIT)
  uiFiles.push({ name: 'pnl_btn_prim_' + a + '.bmp', ...ftBtnSkin(a, true) });
panelFiles.push(...uiFiles);
// P-UI-120: the hover chip's face (plate + frame + tilted title) - a non-square
// skin, so it rides the skin list (the square `files` loop derives its side from
// the buffer length).
for (const v of tipFaceArt()) panelFiles.push(v);

let count = 0;
for (const [fname, make] of files) {
  if (iconsOnly && !isIconSystemAsset(fname)) continue;
  const bgra = make();
  const side = Math.round(Math.sqrt(bgra.length / 4));   // all skins are square
  for (const dir of outDirs) {
    writeBmp(path.join(dir, fname), side, side, bgra);
    count++;
  }
}
for (const pf of panelFiles) {
  if (iconsOnly && !isIconSystemAsset(pf.name)) continue;
  for (const dir of outDirs) {
    writeBmp(path.join(dir, pf.name), pf.w, pf.h, pf.buf);
    count++;
  }
}
if (!iconsOnly) {
  // Emit manifest: the EXACT runtime-reachable set. This file is the record of
  // what is live — a disk BMP outside this list is dead weight, a #resource
  // outside it embeds a ghost.
  // P-DRAW-29: the sliced wide-card body (pnl_cardWtop/mid/bot/fade.bmp) is
  // runtime-reachable but pixel-sliced offline, not drawn here — list it too, or
  // the wide cards' body is unaccounted for.
  const SLICED = ['pnl_cardWtop.bmp', 'pnl_cardWmid.bmp', 'pnl_cardWbot.bmp', 'pnl_cardWfade.bmp'];
  const manifest = [...files.map(f => f[0]), ...panelFiles.map(f => f.name), ...SLICED].sort();
  fs.writeFileSync(path.join(__dirname, 'icon-manifest.txt'),
                   manifest.join('\n') + '\n');
  console.log('Manifest: ' + manifest.length + ' files -> tools/icon-manifest.txt');
}
console.log('Generated ' + count + ' icons into:');
for (const dir of outDirs) console.log('  ' + dir);
