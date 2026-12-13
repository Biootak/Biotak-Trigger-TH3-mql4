// w1mn_formula_search.js — discover the professor's W1/MN formula by brute force.
// Every calculation family is scored on every clean sample we have:
//   NZ Oct19 same-minute fractional | EUR/XAU today (saved rows, Dec11 close)
//   XAU Oct13 row | XAU Sep10 panel MN (exact pair)
// BRENT Dec11 (live screenshot, tenths) is VALIDATION only: its .hst W1 file
// ends Nov 1 (anchor gap ~4 weeks); MN Nov bar IS the Dec11 shift-1 bar, valid.
// EUR Oct19 row + Sep9 gold decode are shown as validation too (suspect anchors).
// Candidates per TF: single Wilder/SMA/EMA periods 2..120 (EMA to 200) at
// shift 1 AND shift 0 (forming bar), plus 6-leg composites (SMA-quirk, Wilder,
// EMA, flat, geometric) and 5-leg variants (drop 264).
// Metric: mean|err| + max|err| on the FIT set. Winner = min max|err|.
// Run: node tools/research/w1mn_formula_search.js
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const MIN = { W1: 10080, MN: 43200 };
const PIP = { EURUSD: 0.0001, NZDUSD: 0.0001, XAUUSD: 0.1, BRENT: 0.1, GBPUSD: 0.0001 };
const utc = (y, mo, d, h = 0, mi = 0) => Date.UTC(y, mo - 1, d, h, mi) / 1000;
const P6 = [5, 10, 21, 66, 132, 264], W6 = [1, 1, 2, 3, 5, 8];

const FIT = [
  { sym: 'NZDUSD', tf: 'W1', t: utc(2026, 10, 19, 21, 43), his: 111.9 },
  { sym: 'NZDUSD', tf: 'MN', t: utc(2026, 10, 19, 21, 43), his: 259.6 },
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 12, 12), his: 147 },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 12, 12), his: 351 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 12, 12), his: 2094 },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 12, 12), his: 3249 },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 10, 13, 7, 0), his: 1925 },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 10, 13, 7, 0), his: 3139 },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 9, 10, 21, 20), his: 3144 },
];
const VALID = [
  { sym: 'BRENT', tf: 'W1', t: utc(2026, 12, 12), his: 80, note: 'W1 file ends Nov1 - anchor gap' },
  { sym: 'BRENT', tf: 'MN', t: utc(2026, 12, 12), his: 142, note: 'Nov bar = Dec11 shift1 bar' },
  { sym: 'EURUSD', tf: 'W1', t: utc(2026, 10, 19, 18, 0), his: 198, note: 'suspect row' },
  { sym: 'EURUSD', tf: 'MN', t: utc(2026, 10, 19, 18, 0), his: 411, note: 'suspect row' },
  { sym: 'XAUUSD', tf: 'W1', t: utc(2026, 9, 9, 12, 18), his: 600 * 4.266666, note: 'gold decode' },
  { sym: 'XAUUSD', tf: 'MN', t: utc(2026, 9, 9, 12, 18), his: 982.978 * 4.266666, note: 'gold decode' },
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
const cache = {};
const getS = (s, tf) => cache[s + tf] || (cache[s + tf] = load(s, tf));

function smaAt(S, a, p, quirk) {
  if (a - p + 1 < 1) return null;
  let v = (S.pref[a + 1] - S.pref[a - p + 1]) / p;
  if (quirk) v += (S.trQ[a] - S.tr[a]) / p;
  return v / S.pip;
}
function smoothAt(S, a, p, fam) {
  if (a < p + 1) return null;
  let v = 0; for (let i = 1; i <= p; i++) v += S.tr[i];
  v /= p;
  if (fam === 'wil') for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + S.tr[i]) / p;
  else { const al = 2 / (p + 1); for (let i = p + 1; i <= a; i++) v += al * (S.tr[i] - v); }
  return v / S.pip;
}
const blendW = (legs, ws) => { let s = 0, w = 0; legs.forEach((v, i) => { if (v !== null && v > 0) { s += v * ws[i]; w += ws[i]; } }); return w ? s / w : null; };
const geomW = (legs, ws) => { let s = 0, w = 0; legs.forEach((v, i) => { if (v !== null && v > 0) { s += Math.log(v) * ws[i]; w += ws[i]; } }); return w ? Math.exp(s / w) : null; };
const flatW = (legs) => { const ok = legs.filter((v) => v !== null && v > 0); return ok.length ? ok.reduce((a, b) => a + b, 0) / ok.length : null; };

function candidateValue(S, a, cand) {
  const [fam, p] = cand.split(':');
  if (fam === 'wil') return smoothAt(S, a, +p, 'wil');
  if (fam === 'ema') return smoothAt(S, a, +p, 'ema');
  if (fam === 'sma') return smaAt(S, a, +p, false);
  if (fam === 'smaQ') return smaAt(S, a, +p, true);
  const legsQ = P6.map((x) => smaAt(S, a, x, true));
  const legsW = P6.map((x) => smoothAt(S, a, x, 'wil'));
  const legsE = P6.map((x) => smoothAt(S, a, x, 'ema'));
  switch (fam) {
    case 'compSmaQ': return blendW(legsQ, W6);
    case 'compWil': return blendW(legsW, W6);
    case 'compEma': return blendW(legsE, W6);
    case 'compFlat': return flatW(legsQ);
    case 'compGeom': return geomW(legsQ, W6);
    case 'smaQ5': return blendW(legsQ.slice(0, 5), W6.slice(0, 5));
    case 'wil5': return blendW(legsW.slice(0, 5), W6.slice(0, 5));
    case 'ema5': return blendW(legsE.slice(0, 5), W6.slice(0, 5));
  }
  return null;
}

const CANDS = [];
for (let p = 2; p <= 120; p++) { CANDS.push('wil:' + p, 'sma:' + p, 'smaQ:' + p); }
for (let p = 2; p <= 200; p++) CANDS.push('ema:' + p);
CANDS.push('compSmaQ', 'compWil', 'compEma', 'compFlat', 'compGeom', 'smaQ5', 'wil5', 'ema5');
const SHIP = { W1: 'wil:55', MN: 'wil:30' };

for (const tf of ['W1', 'MN']) {
  const rows = FIT.filter((o) => o.tf === tf).map((o) => {
    const S = getS(o.sym, tf);
    return { ...o, S, a1: S.idx(o.t), a0: Math.min(S.n - 1, S.idx(o.t) + 1) };
  });
  const vrows = VALID.filter((o) => o.tf === tf).map((o) => {
    const S = getS(o.sym, tf);
    return { ...o, S, a1: S.idx(o.t), a0: Math.min(S.n - 1, S.idx(o.t) + 1) };
  });
  console.log(`\n===== ${tf} — fit samples: ${rows.map((r) => `${r.sym} ${r.his}`).join(' | ')} =====`);
  const scored = [];
  for (const shiftTag of ['a1', 'a0']) {
    for (const cand of CANDS) {
      const es = [];
      for (const r of rows) { const v = candidateValue(r.S, r[shiftTag], cand); if (v !== null) es.push(Math.abs(v - r.his) / r.his); }
      if (es.length < rows.length) continue;
      scored.push({ cand, shiftTag, mean: es.reduce((x, y) => x + y, 0) / es.length, max: Math.max(...es) });
    }
  }
  scored.sort((x, y) => x.max - y.max || x.mean - y.mean);
  console.log('  top by MAX err:');
  for (const s of scored.slice(0, 8)) console.log(`    ${s.cand.padEnd(12)} shift=${s.shiftTag === 'a1' ? '1' : '0'}  mean=${(s.mean * 100).toFixed(1)}%  max=${(s.max * 100).toFixed(1)}%`);
  for (const s of scored.filter((x) => x.cand === SHIP[tf])) {
    console.log(`  shipped ${s.cand} shift=${s.shiftTag === 'a1' ? '1' : '0'}: mean=${(s.mean * 100).toFixed(1)}% max=${(s.max * 100).toFixed(1)}%`);
  }
  for (const s of scored.filter((x) => x.cand === (tf === 'W1' ? 'wil:46' : 'wil:31'))) {
    console.log(`  alt ${s.cand} shift=${s.shiftTag === 'a1' ? '1' : '0'}: mean=${(s.mean * 100).toFixed(1)}% max=${(s.max * 100).toFixed(1)}%`);
  }
  const best = scored[0];
  console.log(`  detail winner ${best.cand} shift=${best.shiftTag === 'a1' ? '1' : '0'}:`);
  for (const r of rows) {
    const v = candidateValue(r.S, r[best.shiftTag], best.cand);
    console.log(`    ${r.sym.padEnd(7)} his=${String(r.his).padStart(8)} calc=${v === null ? '-' : v.toFixed(1)} (${v === null ? '-' : (((v - r.his) / r.his) * 100).toFixed(1) + '%'})`);
  }
  const ship1 = scored.find((x) => x.cand === SHIP[tf] && x.shiftTag === 'a1');
  console.log(`  detail shipped ${SHIP[tf]} shift=1:`);
  for (const r of rows) {
    const v = candidateValue(r.S, r.a1, SHIP[tf]);
    console.log(`    ${r.sym.padEnd(7)} his=${String(r.his).padStart(8)} calc=${v === null ? '-' : v.toFixed(1)} (${v === null ? '-' : (((v - r.his) / r.his) * 100).toFixed(1) + '%'})`);
  }
  void ship1;
  console.log('  validation (not fitted):');
  for (const r of vrows) {
    const vB = candidateValue(r.S, r[best.shiftTag], best.cand);
    const vS = candidateValue(r.S, r.a1, SHIP[tf]);
    console.log(`    ${r.sym.padEnd(7)} his=${r.his.toFixed(1)} winner=${vB === null ? '-' : vB.toFixed(1)} (${vB === null ? '-' : (((vB - r.his) / r.his) * 100).toFixed(1) + '%'}) shipped=${vS === null ? '-' : vS.toFixed(1)} (${vS === null ? '-' : (((vS - r.his) / r.his) * 100).toFixed(1) + '%'})  [${r.note}]`);
  }
}
console.log('\ndone.');
