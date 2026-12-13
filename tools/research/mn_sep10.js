// mn_sep10.js — SMA43 vs Wilder30/31 on the Sep-10 exact-window MN pair (his panel 3144)
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const buf = fs.readFileSync(path.join(HIST, 'XAUUSD43200.hst'));
const n = Math.floor((buf.length - 148) / 60);
const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
for (let i = 0; i < n; i++) { const o = i * 60 + 148; time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16); lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32); }
const tr = new Float64Array(n);
for (let i = 1; i < n; i++) tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1]));
const pref = new Float64Array(n + 1);
for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
const T = Date.UTC(2026, 8, 10, 21, 20) / 1000;
let a = -1;
for (let i = 0; i < n; i++) if (time[i] + 43200 * 60 <= T) a = i;
const sma = (p) => (pref[a + 1] - pref[a - p + 1]) / p / 0.1;
const wil = (p) => { let v = 0; for (let i = 1; i <= p; i++) v += tr[i]; v /= p; for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + tr[i]) / p; return v / 0.1; };
console.log('anchor bar:', new Date(time[a] * 1000).toISOString().slice(0, 10), ' his panel MN = 3144');
for (const p of [30, 31, 43, 55]) console.log(`  wil${p} = ${wil(p).toFixed(1)} (${(((wil(p) - 3144) / 3144) * 100).toFixed(1)}%)   sma${p} = ${sma(p).toFixed(1)} (${(((sma(p) - 3144) / 3144) * 100).toFixed(1)}%)`);
