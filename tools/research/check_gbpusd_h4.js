// check_gbpusd_h4.js — decide whether his GBPUSD card was AS-OF the crosshair bar
// (Sept 2 15:00) or LIVE at capture (~Oct 2): his TP1 19 implies structure Eng
// 6.79 -> structure (H4) ATR ~28.96. Which bar does OUR H4 composite match?
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const P = [5, 10, 21, 66, 132, 264], W = [1, 1, 2, 3, 5, 8], PIP = 0.0001;

function load(tfMin) {
  const buf = fs.readFileSync(path.join(HIST, 'GBPUSD' + tfMin + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
  for (let i = 0; i < n; i++) { const o = i * 60 + 148; time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16); lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32); }
  const tr = new Float64Array(n), trQ = new Float64Array(n);
  for (let i = 1; i < n; i++) { tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1])); trQ[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i]), Math.abs(lo[i] - cl[i])); }
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const smaLeg = (a, p) => (a - p + 1 >= 1 ? (pref[a + 1] - pref[a - p + 1]) / p : null);
  const smaQLeg = (a, p) => { const v = smaLeg(a, p); return v === null ? null : v + (trQ[a] - tr[a]) / p; };
  const blend = (a) => { let s = 0, w = 0; P.forEach((p, i) => { const v = smaQLeg(a, p); if (v !== null && v > 0) { s += v * W[i]; w += W[i]; } }); return w ? s / w / PIP : null; };
  const idx = (t) => { let a = -1; for (let i = 0; i < n; i++) if (time[i] + tfMin * 60 <= t) a = i; return a; };
  return { n, time, blend, idx };
}

const T = Date.UTC(2026, 8, 2, 15, 0) / 1000;
const h1 = load(60), h4 = load(240);
const a1 = h1.idx(T), a4 = h4.idx(T);
console.log('targets from his card: H1 TRex source 14.51 | H4 (structure) from TP1 19 ->', (19 * 3 / 7 / 1.2 * 4.266666).toFixed(2));
console.log(`ours at Sept 2 15:00 : H1 ${h1.blend(a1).toFixed(2)} (${new Date(h1.time[a1] * 1000).toISOString().slice(0, 16)})  H4 ${h4.blend(a4).toFixed(2)} (${new Date(h4.time[a4] * 1000).toISOString().slice(0, 16)})`);
// live hypothesis: scan Oct 1-3 H1+H4 pairs where BOTH match their targets within 1%
let hits = 0;
for (let a = 300; a < h1.n; a++) {
  const t = h1.time[a];
  if (t < Date.UTC(2026, 9, 1) / 1000 || t > Date.UTC(2026, 9, 4) / 1000) continue;
  const v1 = h1.blend(a);
  const v4 = h4.blend(h4.idx(t + 3600));
  if (v1 === null || v4 === null) continue;
  const e1 = Math.abs(v1 - 14.51) / 14.51, e4 = Math.abs(v4 - 28.96) / 28.96;
  if (e1 < 0.01 && e4 < 0.01) { hits++; console.log('  LIVE-HIT', new Date(t * 1000).toISOString().slice(0, 16), 'H1', v1.toFixed(2), 'H4', v4.toFixed(2)); }
}
console.log(hits ? `live hypothesis: ${hits} bars match BOTH within 1%` : 'live hypothesis: no bar in Oct 1-3 matches BOTH within 1%');
