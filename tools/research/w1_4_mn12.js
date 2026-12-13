// w1_4_mn12.js — the user's hypothesis: W1 = ATR(4), MN = ATR(12), single period.
// Scores p=4/12 against every dated sample, next to the shipped 55/30.
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const MIN = { W1: 10080, MN: 43200 };
const PIP = { EURUSD: 0.0001, NZDUSD: 0.0001, XAUUSD: 0.1 };
const DIV = 4.266666;
const utc = (y, mo, d, h = 0, mi = 0) => Date.UTC(y, mo - 1, d, h, mi) / 1000;
const OBS = [
  { sym: 'NZDUSD', tf: 'W1', t: utc(2026, 10, 19, 21, 43), his: 111.9, tag: 'NZ same-min' },
  { sym: 'NZDUSD', tf: 'MN', t: utc(2026, 10, 19, 21, 43), his: 259.6, tag: 'NZ same-min' },
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 12, 12), his: 147, tag: 'today saved' },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 12, 12), his: 351, tag: 'today saved' },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 12, 12), his: 2094, tag: 'today saved' },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 12, 12), his: 3249, tag: 'today saved' },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 10, 13, 7, 0), his: 1925, tag: 'XAU row (anchor?)' },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 10, 13, 7, 0), his: 3139, tag: 'XAU row (anchor?)' },
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 10, 19, 18, 0), his: 198, tag: 'EUR row (anchor?)' },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 10, 19, 18, 0), his: 411, tag: 'EUR row (anchor?)' },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 9, 9, 12, 18), his: 600.0 * DIV, tag: 'gold decoded' },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 9, 9, 12, 18), his: 982.978 * DIV, tag: 'gold decoded' },
];
function load(sym, tf) {
  const buf = fs.readFileSync(path.join(HIST, sym + MIN[tf] + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
  for (let i = 0; i < n; i++) { const o = i * 60 + 148; time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16); lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32); }
  const tr = new Float64Array(n);
  for (let i = 1; i < n; i++) tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1]));
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const idx = (t) => { let a = -1; for (let i = 0; i < n; i++) if (time[i] + MIN[tf] * 60 <= t) a = i; return a; };
  return { tr, pref, idx, pip: PIP[sym] };
}
function valueAt(S, a, p, fam) {
  if (a < p + 2) return null;
  if (fam === 'sma') return (S.pref[a + 1] - S.pref[a - p + 1]) / p / S.pip;
  let v = 0; for (let i = 1; i <= p; i++) v += S.tr[i];
  v /= p;
  if (fam === 'wilder') { for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + S.tr[i]) / p; }
  else { const al = 2 / (p + 1); for (let i = p + 1; i <= a; i++) v += al * (S.tr[i] - v); }
  return v / S.pip;
}
const cache = {};
const getS = (s, tf) => cache[s + tf] || (cache[s + tf] = load(s, tf));
const pc = (v, t) => (v === null ? '---' : (((v - t) / t) * 100).toFixed(1) + '%');
for (const tf of ['W1', 'MN']) {
  const candP = tf === 'W1' ? 4 : 12;
  const shipP = tf === 'W1' ? 55 : 30;
  console.log(`\n=== ${tf}: hypothesis n=${candP} vs shipped n=${shipP} ===`);
  console.log('  sample                 his      | wil12 wil55/30 sma | ema');
  for (const o of OBS.filter((x) => x.tf === tf)) {
    const S = getS(o.sym, tf), a = S.idx(o.t);
    const wC = valueAt(S, a, candP, 'wilder'), wS = valueAt(S, a, shipP, 'wilder');
    const sC = valueAt(S, a, candP, 'sma'), eC = valueAt(S, a, candP, 'ema');
    console.log(`  ${o.sym} ${o.tag.padEnd(18)} ${String(o.his.toFixed(1)).padStart(8)} | wil${candP}=${wC === null ? '-' : wC.toFixed(1)} (${pc(wC, o.his)}) wil${shipP}=${wS === null ? '-' : wS.toFixed(1)} (${pc(wS, o.his)}) sma${candP}=${sC === null ? '-' : sC.toFixed(1)} (${pc(sC, o.his)}) ema${candP}=${eC === null ? '-' : eC.toFixed(1)} (${pc(eC, o.his)})`);
  }
}
