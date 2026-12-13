// holes_gbpusd.js — GBPUSD60.hst continuity Aug..Nov (a hole shifts every SMA window after it)
'use strict';
const fs = require('fs');
const path = require('path');
const H = path.join(String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`, 'GBPUSD60.hst');
const b = fs.readFileSync(H);
const n = Math.floor((b.length - 148) / 60);
const t = [];
for (let i = 0; i < n; i++) t.push(b.readUInt32LE(i * 60 + 148));
const gaps = [];
for (let i = 1; i < n; i++) {
  const d = (t[i] - t[i - 1]) / 3600;
  if (d > 3) gaps.push(`${new Date(t[i - 1] * 1000).toISOString().slice(0, 16)} -> ${new Date(t[i] * 1000).toISOString().slice(0, 16)}  ${d}h`);
}
console.log(`GBPUSD60.hst ${n} bars, span ${new Date(t[0] * 1000).toISOString().slice(0, 16)} .. ${new Date(t[n - 1] * 1000).toISOString().slice(0, 16)}`);
console.log(`gaps > 3h: ${gaps.length}`);
gaps.slice(0, 40).forEach((g) => console.log(' ', g));
