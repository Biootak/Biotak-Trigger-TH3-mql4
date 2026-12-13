// scan_gbpusd.js — window scan around the GBPUSD H1 card moment
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const P = [5, 10, 21, 66, 132, 264], W = [1, 1, 2, 3, 5, 8], PIP = 0.0001;
const buf = fs.readFileSync(path.join(HIST, 'GBPUSD60.hst'));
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
const MOMENT = Date.UTC(2026, 8, 2, 15, 0) / 1000;
let a0 = -1;
for (let i = 0; i < n; i++) if (time[i] + 3600 <= MOMENT) a0 = i;
for (let a = a0 - 8; a <= a0 + 4; a++) {
  if (a < 300 || a >= n) continue;
  const v = blend(P.map((p) => smaQLeg(a, p)));
  console.log(new Date(time[a] * 1000).toISOString().slice(0, 16), v.toFixed(2), a === a0 ? '<- anchor (last closed)' : '');
}
