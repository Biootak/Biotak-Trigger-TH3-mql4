// w1_mn_find.js — find the suitable single period for W1 and MN.
// Fit ONLY on clean samples: NZ Oct19 same-minute (fractional), today's saved
// rows (EUR/XAU, Friday close = last closed bars), XAU Oct13 row (anchor
// proven by M15/H1/D1 within 1% that day). Excluded from the fit (shown as
// validation only): EUR Oct19 row (systematically off on every TF that day)
// and the Sep9 gold Eng decode (back-solved from capped cells).
// Families: Wilder / SMA / EMA single period 2..300 + 6-leg composites.
// Run: node tools/research/w1_mn_find.js
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const MIN = { W1: 10080, MN: 43200 };
const PIP = { EURUSD: 0.0001, NZDUSD: 0.0001, XAUUSD: 0.1 };
const DIV = 4.266666;
const utc = (y, mo, d, h = 0, mi = 0) => Date.UTC(y, mo - 1, d, h, mi) / 1000;
const PERIODS = [5, 10, 21, 66, 132, 264];
const WEIGHTS = [1, 1, 2, 3, 5, 8];

const CLEAN = [
  { sym: 'NZDUSD', tf: 'W1', t: utc(2026, 10, 19, 21, 43), his: 111.9 },
  { sym: 'NZDUSD', tf: 'MN', t: utc(2026, 10, 19, 21, 43), his: 259.6 },
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 12, 12), his: 147 },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 12, 12), his: 351 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 12, 12), his: 2094 },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 12, 12), his: 3249 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 10, 13, 7, 0), his: 1925 },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 10, 13, 7, 0), his: 3139 },
];
const VALID = [
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 10, 19, 18, 0), his: 198 },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 10, 19, 18, 0), his: 411 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 9, 9, 12, 18), his: 600.0 * DIV },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 9, 9, 12, 18), his: 982.978 * DIV },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 9, 10, 21, 20), his: 3144 },
];

function load(sym, tf) {
  const buf = fs.readFileSync(path.join(HIST, sym + MIN[tf] + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
  for (let i = 0; i < n; i++) { const o = i * 60 + 148; time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16); lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32); }
  const tr = new Float64Array(n), trQ = new Float64Array(n);
  for (let i = 1; i < n; i++) {
    tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1]));
    trQ[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i]), Math.abs(lo[i] - cl[i]));
  }
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const idx = (t) => { let a = -1; for (let i = 0; i < n; i++) if (time[i] + MIN[tf] * 60 <= t) a = i; return a; };
  return { n, tr, trQ, pref, idx, pip: PIP[sym] };
}
function valueAt(S, a, p, fam) {
  if (a < p + 2) return null;
  if (fam === 'sma') return (S.pref[a + 1] - S.pref[a - p + 1]) / p / S.pip;
  if (fam === 'smaQ') return ((S.pref[a + 1] - S.pref[a - p + 1]) / p + (S.trQ[a] - S.tr[a]) / p) / S.pip;
  let v = 0; for (let i = 1; i <= p; i++) v += S.tr[i];
  v /= p;
  if (fam === 'wilder') { for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + S.tr[i]) / p; }
  else { const al = 2 / (p + 1); for (let i = p + 1; i <= a; i++) v += al * (S.tr[i] - v); }
  return v / S.pip;
}
const blend6 = (legs) => { let s = 0, w = 0; legs.forEach((v, i) => { if (v !== null && v > 0) { s += v * WEIGHTS[i]; w += WEIGHTS[i]; } }); return w ? s / w : null; };
const flat6 = (legs) => { const ok = legs.filter((v) => v !== null && v > 0); return ok.length ? ok.reduce((x, y) => x + y, 0) / ok.length : null; };

const cache = {};
const getS = (s, tf) => cache[s + tf] || (cache[s + tf] = load(s, tf));
const prep = (rows) => rows.map((o) => ({ ...o, S: getS(o.sym, o.tf), a: getS(o.sym, o.tf).idx(o.t) }));
const pc = (v, t) => (v === null ? '---' : (((v - t) / t) * 100).toFixed(1) + '%');

for (const tf of ['W1', 'MN']) {
  const rows = prep(CLEAN.filter((o) => o.tf === tf));
  const vrows = prep(VALID.filter((o) => o.tf === tf));
  console.log(`\n===== ${tf} — clean samples: ${rows.map((r) => `${r.sym} ${r.his}`).join(' | ')} =====`);
  for (const fam of ['wilder', 'sma', 'smaQ', 'ema']) {
    const scored = [];
    for (let p = 2; p <= 300; p++) {
      const es = [];
      for (const r of rows) { const v = valueAt(r.S, r.a, p, fam); if (v !== null) es.push(Math.abs(v - r.his) / r.his); }
      if (es.length === rows.length) scored.push({ p, e: es.reduce((x, y) => x + y, 0) / es.length, max: Math.max(...es) });
    }
    scored.sort((x, y) => x.e - y.e);
    const ship = fam === 'wilder' ? (tf === 'W1' ? 55 : 30) : null;
    const sLine = ship ? (() => { const s = scored.find((x) => x.p === ship); return s ? ` shipped n=${ship}: mean ${(s.e * 100).toFixed(1)}% max ${(s.max * 100).toFixed(1)}%` : ''; })() : '';
    console.log(`  ${fam.padEnd(7)} best: ` + scored.slice(0, 5).map((s) => `n=${s.p} mean ${(s.e * 100).toFixed(1)}% max ${(s.max * 100).toFixed(1)}%`).join(' | ') + sLine);
  }
  // composites
  for (const [name, fn] of [
    ['smaQ-comp', (r) => blend6(PERIODS.map((p) => valueAt(r.S, r.a, p, 'smaQ')))],
    ['wil-comp', (r) => blend6(PERIODS.map((p) => valueAt(r.S, r.a, p, 'wilder')))],
    ['ema-comp', (r) => blend6(PERIODS.map((p) => valueAt(r.S, r.a, p, 'ema')))],
    ['sma-flat', (r) => flat6(PERIODS.map((p) => valueAt(r.S, r.a, p, 'smaQ')))],
  ]) {
    const es = rows.map((r) => Math.abs(fn(r) - r.his) / r.his);
    console.log(`  ${name.padEnd(11)} mean ${(es.reduce((x, y) => x + y, 0) / es.length * 100).toFixed(1)}% max ${(Math.max(...es) * 100).toFixed(1)}%`);
  }
  // detail table for shipped + best wilder
  const shipP = tf === 'W1' ? 55 : 30;
  console.log(`  detail (his | wil${shipP} shipped | best-wilder):`);
  for (const r of rows) {
    const vS = valueAt(r.S, r.a, shipP, 'wilder');
    console.log(`    ${r.sym.padEnd(7)} his=${String(r.his).padStart(7)} wil${shipP}=${vS.toFixed(1)} (${pc(vS, r.his)})`);
  }
  for (const r of vrows) {
    const vS = valueAt(r.S, r.a, shipP, 'wilder');
    console.log(`    [valid] ${r.sym.padEnd(7)} his=${r.his.toFixed(1)} wil${shipP}=${vS === null ? '-' : vS.toFixed(1)} (${pc(vS, r.his)})`);
  }
}
