// gaps_gbpusd.js — continuity of GBPUSD60.hst around the card moment
'use strict';
const fs = require('fs');
const path = require('path');
const H = path.join(String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`, 'GBPUSD60.hst');
const b = fs.readFileSync(H);
const n = Math.floor((b.length - 148) / 60);
const t = [];
for (let i = 0; i < n; i++) t.push(b.readUInt32LE(i * 60 + 148));
const from = Date.UTC(2026, 7, 28) / 1000, to = Date.UTC(2026, 8, 5) / 1000;
let prev = 0;
const gaps = [];
for (const x of t) {
  if (x >= from && x <= to) {
    if (prev && x - prev > 3600) gaps.push([new Date(prev * 1000).toISOString().slice(0, 16), new Date(x * 1000).toISOString().slice(0, 16), ((x - prev) / 3600) | 0]);
    prev = x;
  } else if (x > to) break;
  else prev = x;
}
console.log('gaps (from,to,hours) in Aug28..Sep5:');
gaps.forEach((g) => console.log(' ', g.join('  ')));
console.log('bars in window:', t.filter((x) => x >= from && x <= to).length);
