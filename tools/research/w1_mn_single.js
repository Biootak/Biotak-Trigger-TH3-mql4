// w1_mn_single.js — did he use ONE period for W1 and MN? Search 1..300 on his
// own W1/MN numbers (fractional where we have them), anchored at the last
// closed bar. Families: Wilder ATR (iATR), SMA-of-TR, EMA-of-TR.
// Samples: NZD row Oct19, EUR row Oct19, XAU row Oct13, XAU gold Sep9 (Eng),
//          today's saved rows (EUR W1 147 MN 351 ; XAU W1 2094 MN 3249).
// Run: node tools/research/w1_mn_single.js
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const MIN = { W1: 10080, MN: 43200 };
const PIP = { EURUSD: 0.0001, NZDUSD: 0.0001, XAUUSD: 0.1 };
const DIV = 4.266666;
const utc = (y, mo, d, h = 0, mi = 0) => Date.UTC(y, mo - 1, d, h, mi) / 1000;

const OBS = [
  { sym: 'NZDUSD', tf: 'W1', t: utc(2026, 10, 19, 21, 43), his: 111.9 },
  { sym: 'NZDUSD', tf: 'MN', t: utc(2026, 10, 19, 21, 43), his: 259.6 },
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 10, 19, 18, 0), his: 198 },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 10, 19, 18, 0), his: 411 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 10, 13, 7, 0), his: 1925 },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 10, 13, 7, 0), his: 3139 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 9, 9, 12, 18), his: 600.0 * DIV },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 9, 9, 12, 18), his: 982.978 * DIV },
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 12, 12), his: 147 },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 12, 12), his: 351 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 12, 12), his: 2094 },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 12, 12), his: 3249 },
].filter((o) => o.his > 0);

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
  return { n, tr, pref, idx, pip: PIP[sym] };
}

// value of family at anchor a, period p
function valueAt(S, a, p, fam) {
  if (a < p + 2) return null;
  if (fam === 'sma') return (S.pref[a + 1] - S.pref[a - p + 1]) / p / S.pip;
  if (fam === 'wilder') {
    let v = 0; for (let i = 1; i <= p; i++) v += S.tr[i];
    v /= p;
    for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + S.tr[i]) / p;
    return v / S.pip;
  }
  // ema
  let v = 0; for (let i = 1; i <= p; i++) v += S.tr[i];
  v /= p;
  const al = 2 / (p + 1);
  for (let i = p + 1; i <= a; i++) v += al * (S.tr[i] - v);
  return v / S.pip;
}

const cache = {};
const getS = (sym, tf) => cache[sym + tf] || (cache[sym + tf] = load(sym, tf));

for (const fam of ['wilder', 'sma', 'ema']) {
  console.log(`\n=== ${fam} single period, per TF ===`);
  for (const tf of ['W1', 'MN']) {
    const rows = OBS.filter((o) => o.tf === tf).map((o) => ({ ...o, S: getS(o.sym, tf), a: getS(o.sym, tf).idx(o.t) }));
    const scored = [];
    for (let p = 2; p <= 300; p++) {
      const es = [];
      for (const r of rows) { const v = valueAt(r.S, r.a, p, fam); if (v !== null) es.push(Math.abs(v - r.his) / r.his); }
      if (es.length < Math.max(2, rows.length - 1)) continue;
      scored.push({ p, e: es.reduce((x, y) => x + y, 0) / es.length, max: Math.max(...es), k: es.length });
    }
    scored.sort((x, y) => x.e - y.e);
    console.log(`  ${tf} (samples ${rows.length}) best: ` + scored.slice(0, 6).map((s) => `n=${s.p} mean ${(s.e * 100).toFixed(1)}% max ${(s.max * 100).toFixed(1)}%`).join(' | '));
    const shipped = fam === 'wilder' ? (tf === 'W1' ? 55 : 30) : null;
    if (shipped) {
      const s = scored.find((x) => x.p === shipped);
      console.log(`  shipped n=${shipped}: ${s ? `mean ${(s.e * 100).toFixed(1)}% max ${(s.max * 100).toFixed(1)}%` : 'not scored'}`);
    }
    const best = scored[0];
    if (best) {
      for (const r of rows) {
        const v = valueAt(r.S, r.a, best.p, fam);
        console.log(`    ${r.sym} his=${r.his.toFixed ? r.his : r.his} calc=${v === null ? '-' : v.toFixed(1)} (${v === null ? '-' : (((v - r.his) / r.his) * 100).toFixed(1) + '%'})`);
      }
    }
  }
}
