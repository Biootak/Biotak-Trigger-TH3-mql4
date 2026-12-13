// gbpusd_breadth.js — which simple leg set gives H1 14.5 AND H4 29 at Sept 2 15:00?
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const PIP = 0.0001;
function load(tfMin) {
  const buf = fs.readFileSync(path.join(HIST, 'GBPUSD' + tfMin + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
  for (let i = 0; i < n; i++) { const o = i * 60 + 148; time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16); lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32); }
  const tr = new Float64Array(n);
  for (let i = 1; i < n; i++) tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1]));
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const leg = (a, p) => (a - p + 1 >= 1 ? (pref[a + 1] - pref[a - p + 1]) / p / PIP : null);
  const idx = (t) => { let a = -1; for (let i = 0; i < n; i++) if (time[i] + tfMin * 60 <= t) a = i; return a; };
  return { leg, idx };
}
const T = Date.UTC(2026, 8, 2, 15, 0) / 1000;
const h1 = load(60), h4 = load(240);
const a1 = h1.idx(T), a4 = h4.idx(T);
const sets = {
  std: [5, 10, 21, 66, 132, 264], fib: [5, 8, 13, 21, 34, 55], fibLong: [8, 13, 21, 34, 55, 89],
  half: [3, 5, 11, 33, 66, 132], dbl: [10, 20, 42, 132, 264, 528], th3: [3, 7, 15, 31, 63, 127],
};
const W = [1, 1, 2, 3, 5, 8];
const blend = (legs) => { let s = 0, w = 0; legs.forEach((v, i) => { if (v !== null && v > 0) { s += v * W[i]; w += W[i]; } }); return w ? s / w : null; };
console.log('target: H1 14.51   H4 28.95');
for (const [name, P] of Object.entries(sets)) {
  const v1 = blend(P.map((p) => h1.leg(a1, p)));
  const v4 = blend(P.map((p) => h4.leg(a4, p)));
  const e = (v, t) => (v === null ? '---' : (((v - t) / t) * 100).toFixed(0) + '%');
  console.log(`  ${name.padEnd(8)} H1 ${v1 === null ? '-' : v1.toFixed(2)} (${e(v1, 14.51)})   H4 ${v4 === null ? '-' : v4.toFixed(2)} (${e(v4, 28.95)})`);
}
const l1 = sets.std.map((p) => h1.leg(a1, p)), l4 = sets.std.map((p) => h4.leg(a4, p));
console.log('  H1 legs std:', l1.map((v) => v.toFixed(1)).join('/'));
console.log('  H4 legs std:', l4.map((v) => v.toFixed(1)).join('/'));
