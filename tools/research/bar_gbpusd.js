// bar_gbpusd.js — print the .hst bars around the card moment with OHLC
'use strict';
const fs = require('fs');
const path = require('path');
const H = path.join(String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`, 'GBPUSD60.hst');
const b = fs.readFileSync(H);
const n = Math.floor((b.length - 148) / 60);
const from = Date.UTC(2026, 8, 2, 10, 0) / 1000, to = Date.UTC(2026, 8, 2, 18, 0) / 1000;
for (let i = 0; i < n; i++) {
  const o = i * 60 + 148;
  const t = b.readUInt32LE(o);
  if (t < from || t > to) continue;
  const O = b.readDoubleLE(o + 8), Hi = b.readDoubleLE(o + 16), Lo = b.readDoubleLE(o + 24), C = b.readDoubleLE(o + 32);
  console.log(new Date(t * 1000).toISOString().slice(0, 16), 'O', O.toFixed(5), 'H', Hi.toFixed(5), 'L', Lo.toFixed(5), 'C', C.toFixed(5));
}
console.log('screenshot bar 15:00: O 1.34838 H 1.34878 L 1.34733 C 1.34740');
