// scan_gbpusd_oct.js — where does our H1 composite read ~14.5? (his TRex 3.4)
// The screenshot's crosshair was on Sept 2 but the chart's right edge is ~Oct 2:
// his card may be LIVE at capture time, not as-of the crosshair.
'use strict';
const fs = require('fs');
const path = require('path');
const H = path.join(String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`, 'GBPUSD60.hst');
const P = [5, 10, 21, 66, 132, 264], W = [1, 1, 2, 3, 5, 8], PIP = 0.0001;
const buf = fs.readFileSync(H);
const n = Math.floor((buf.length - 148) / 60);
const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
for (let i = 0; i < n; i++) { const o = i * 60 + 148; time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16); lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32); }
const tr = new Float64Array(n), trQ = new Float64Array(n);
for (let i = 1; i < n; i++) { tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1])); trQ[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i]), Math.abs(lo[i] - cl[i])); }
const pref = new Float64Array(n + 1);
for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
const smaLeg = (a, p) => (a - p + 1 >= 1 ? (pref[a + 1] - pref[a - p + 1]) / p : null);
const smaQLeg = (a, p) => { const v = smaLeg(a, p); return v === null ? null : v + (trQ[a] - tr[a]) / p; };
const blend = (l) => { let s = 0, w = 0; l.forEach((v, i) => { if (v !== null && v > 0) { s += v * W[i]; w += W[i]; } }); return w ? s / w / PIP : null; };
const from = Date.UTC(2026, 8, 25) / 1000, to = Date.UTC(2026, 9, 6) / 1000;
console.log('bars 2026-09-25..10-05 with composite (his target 14.51):');
for (let a = 300; a < n; a++) {
  if (time[a] < from || time[a] > to) continue;
  const v = blend(P.map((p) => smaQLeg(a, p)));
  if (Math.abs(v - 14.51) / 14.51 < 0.05) console.log(' ', new Date(time[a] * 1000).toISOString().slice(0, 16), v.toFixed(2));
}
console.log('\nlast bars of the file:');
for (let a = n - 1; a >= n - 5; a--) {
  const v = blend(P.map((p) => smaQLeg(a, p)));
  console.log(' ', new Date(time[a] * 1000).toISOString().slice(0, 16), v.toFixed(2));
}
