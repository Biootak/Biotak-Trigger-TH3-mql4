// trex_reality_check.js — our ATR vs candle-size reality, every symbol with a
// complete .hst set in AMarkets-Demo, at each file's last bar (Friday close).
// Reality = mean/median true range over the last 66 bars of the same TF.
// Flags TFs where our composite sits >25% away from meanTR66.
// Run: node tools/research/trex_reality_check.js
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const MIN = { M1: 1, M5: 5, M15: 15, H1: 60, H4: 240, D1: 1440, W1: 10080, MN: 43200 };
const P6 = [5, 10, 21, 66, 132, 264], W6 = [1, 1, 2, 3, 5, 8];

function syms() {
  const files = fs.readdirSync(HIST);
  const set = new Set();
  for (const f of files) {
    const m = f.match(/^([A-Z]+)(\d+)\.hst$/);
    if (m && MIN[Object.keys(MIN).find((k) => MIN[k] === +m[2])]) set.add(m[1]);
  }
  return [...set].sort();
}
function pipOf(sym) {
  if (sym.includes('XAU') || sym.includes('XAG') || sym === 'BRENT' || sym.startsWith('WTI')) return 0.1;
  if (sym.endsWith('JPY')) return 0.01;
  return 0.0001;
}
function load(sym, tf) {
  const buf = fs.readFileSync(path.join(HIST, sym + MIN[tf] + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const bars = [];
  for (let i = 0; i < n; i++) { const o = i * 60 + 148; bars.push({ t: buf.readUInt32LE(o), h: buf.readDoubleLE(o + 16), l: buf.readDoubleLE(o + 24), c: buf.readDoubleLE(o + 32) }); }
  return bars;
}
function stats(bars, pip) {
  const n = bars.length;
  const tr = new Float64Array(n), trQ = new Float64Array(n);
  for (let i = 1; i < n; i++) {
    tr[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i - 1].c), Math.abs(bars[i].l - bars[i - 1].c));
    trQ[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i].c), Math.abs(bars[i].l - bars[i].c));
  }
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const a = n - 1;
  const leg = (p, q) => { if (a - p + 1 < 1) return null; const v = (pref[a + 1] - pref[a - p + 1]) / p; return (q ? v + (trQ[a] - tr[a]) / p : v) / pip; };
  const legs = P6.map((p) => leg(p, true));
  const blend = (ls, ws) => { let s = 0, w = 0; ls.forEach((v, i) => { if (v !== null && v > 0) { s += v * ws[i]; w += ws[i]; } }); return w ? s / w : null; };
  const geom = (ls, ws) => { let s = 0, w = 0; ls.forEach((v, i) => { if (v !== null && v > 0) { s += Math.log(v) * ws[i]; w += ws[i]; } }); return w ? Math.exp(s / w) : null; };
  const wil = (p) => {
    if (a < p + 1) return null;
    let v = 0; for (let i = 1; i <= p; i++) v += tr[i]; v /= p;
    for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + tr[i]) / p;
    return v / pip;
  };
  const meanTR = (k) => { const m = Math.min(k, a); let s = 0; for (let i = a - m + 1; i <= a; i++) s += tr[i]; return s / m / pip; };
  const medTR = (k) => { const m = Math.min(k, a); const arr = []; for (let i = a - m + 1; i <= a; i++) arr.push(tr[i]); arr.sort((x, y) => x - y); return arr[Math.floor(arr.length / 2)] / pip; };
  return { legs, blend, geom, wil, meanTR, medTR, lastT: new Date(bars[a].t * 1000).toISOString().slice(0, 16), n };
}

for (const sym of syms()) {
  const pip = pipOf(sym);
  // need at least M1 file to consider the symbol live in this terminal
  let header = false;
  for (const tf of Object.keys(MIN)) {
    let bars;
    try { bars = load(sym, tf); } catch (e) { continue; }
    if (bars.length < 300 && tf === 'M1') continue;
    const S = stats(bars, pip);
    let ours;
    if (tf === 'W1') ours = S.wil(46);
    else if (tf === 'MN') ours = S.legs[2] !== null && bars.length >= 44 ? (S.blend([S.legs[2]], [1])) : null; // placeholder replaced below
    if (tf === 'MN') { // SMA43 single leg proper
      const a = bars.length - 1;
      let s = 0; const trA = [];
      for (let i = 1; i < bars.length; i++) trA[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i - 1].c), Math.abs(bars[i].l - bars[i - 1].c));
      if (a >= 44) { for (let i = a - 42; i <= a; i++) s += trA[i]; ours = s / 43 / pip; } else ours = null;
    }
    else if (tf === 'M5' || tf === 'M15') ours = S.geom(S.legs, W6);
    else if (tf === 'H4') ours = S.blend(S.legs.slice(0, 5), W6.slice(0, 5));
    else if (tf === 'W1') { /* wil46 above */ }
    else ours = S.blend(S.legs, W6);
    const m66 = S.meanTR(66), med66 = S.medTR(66);
    const dev = ours === null || m66 === 0 ? null : ((ours - m66) / m66) * 100;
    if (!header) { console.log(`\n=== ${sym} (pip=${pip}) ===`); header = true; }
    console.log(`  ${tf.padEnd(3)} ours=${ours === null ? '-' : ours.toFixed(1).padStart(8)}  meanTR66=${m66.toFixed(1).padStart(8)} dev=${dev === null ? '---' : (dev >= 0 ? '+' : '') + dev.toFixed(0) + '%'}  medTR66=${med66.toFixed(1)}  last=${S.lastT}${dev !== null && Math.abs(dev) > 25 ? '  <<<< FLAG' : ''}`);
  }
}
