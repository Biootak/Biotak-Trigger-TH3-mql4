// trex_today_all.js — full sweep vs the professor, today (Friday close Dec 11,
// read Saturday Dec 12 from saved profiles) + NZ Oct19 same-minute + GBP Sep2 card.
// Anchor = last COMPLETE bar (end <= last M1 bar end) — fixes the off-by-one
// M5 anchor in trex_now_agg.js. W1/MN use the NEW overrides (Wilder 46 / SMA 43).
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const PERIODS = [5, 10, 21, 66, 132, 264];
const WEIGHTS = [1, 1, 2, 3, 5, 8];
const PIP = { EURUSD: 0.0001, NZDUSD: 0.0001, XAUUSD: 0.1, GBPUSD: 0.0001 };
const TFSEC = { M1: 60, M5: 300, M15: 900, H1: 3600, H4: 14400, D1: 86400, W1: 604800, MN: 2592000 };

function load(sym, tf) {
  const buf = fs.readFileSync(path.join(HIST, sym + TFSEC[tf] / 60 + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const bars = [];
  for (let i = 0; i < n; i++) { const o = i * 60 + 148; bars.push({ t: buf.readUInt32LE(o), h: buf.readDoubleLE(o + 16), l: buf.readDoubleLE(o + 24), c: buf.readDoubleLE(o + 32) }); }
  return bars;
}
function aggFromM1(m1, sec) {
  const out = [];
  for (const b of m1) {
    const key = Math.floor(b.t / sec) * sec;
    const last = out[out.length - 1];
    if (last && last.t === key) { last.h = Math.max(last.h, b.h); last.l = Math.min(last.l, b.l); last.c = b.c; last.n++; }
    else out.push({ t: key, h: b.h, l: b.l, c: b.c, n: 1 });
  }
  return out;
}
function compAt(bars, a, pip) {
  const n = bars.length;
  const tr = new Float64Array(n), trQ = new Float64Array(n);
  for (let i = 1; i < n; i++) { tr[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i - 1].c), Math.abs(bars[i].l - bars[i - 1].c)); trQ[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i].c), Math.abs(bars[i].l - bars[i].c)); }
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const leg = (p, q) => { if (a - p + 1 < 1) return null; const v = (pref[a + 1] - pref[a - p + 1]) / p; return q ? v + (trQ[a] - tr[a]) / p : v; };
  const blend = (ls) => { let s = 0, w = 0; ls.forEach((v, i) => { if (v !== null && v > 0) { s += v * WEIGHTS[i]; w += WEIGHTS[i]; } }); return w ? s / w / pip : null; };
  const wilAt = (p) => {
    if (a < p + 1) return null;
    let v = 0; for (let i = 1; i <= p; i++) v += tr[i]; v /= p;
    for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + tr[i]) / p;
    return v;
  };
  return {
    smaQ: blend(PERIODS.map((p) => leg(p, true))),
    wilNew: tf_isW1(bars) ? null : null,
    smaLeg: (p) => leg(p, false) === null ? null : leg(p, false) / pip,
    wil: (p) => { const v = wilAt(p); return v === null ? null : v / pip; },
  };
}
function tf_isW1() { return false; }
const pc = (v, t) => (v === null ? '---' : (((v - t) / t) * 100).toFixed(1) + '%');

// ---- today: EUR + XAU from M1 aggregation (M5..H4), own files (M1/D1/W1/MN)
const HIS_TODAY = {
  EURUSD: { M1: 1, M5: 3, M15: 6, H1: 13, H4: 27, D1: 66, W1: 147, MN: 351 },
  XAUUSD: { M1: 13, M5: 41, M15: 94, H1: 212, H4: 441, D1: 1092, W1: 2094, MN: 3249 },
};
for (const sym of ['EURUSD', 'XAUUSD']) {
  const pip = PIP[sym];
  const m1 = load(sym, 'M1');
  const endT = m1[m1.length - 1].t + 60;
  console.log(`\n=== ${sym} TODAY (his middle | ours shipped | diff) ===`);
  for (const tf of ['M1', 'M5', 'M15', 'H1', 'H4', 'D1', 'W1', 'MN']) {
    let bars, a;
    if (['M5', 'M15', 'H1', 'H4'].includes(tf)) {
      bars = aggFromM1(m1, TFSEC[tf]);
      a = bars.length - 1;
      while (a > 0 && (bars[a].t + TFSEC[tf] > endT || bars[a].n < TFSEC[tf] / 60 * 0.8)) a--;
    } else {
      bars = load(sym, tf);
      a = bars.length - 1;
      if (tf === 'M1') { /* last record = last closed at sync */ }
      else while (a > 0 && bars[a].t + TFSEC[tf] > Date.UTC(2026, 11, 12) / 1000) a--;
    }
    const c = compAt(bars, a, pip);
    let ours;
    if (tf === 'W1') ours = c.wil(46);
    else if (tf === 'MN') ours = c.smaLeg(43);
    else ours = c.smaQ;
    const his = HIS_TODAY[sym][tf];
    console.log(`  ${tf.padEnd(3)} his=${String(his).padStart(5)} ours=${ours === null ? '-' : ours.toFixed(1).padStart(7)} diff=${pc(ours, his)}  abs=${ours === null ? '-' : Math.abs(ours - his).toFixed(1)} pip  (anchor ${new Date(bars[a].t * 1000).toISOString().slice(0, 16)})`);
  }
}

// ---- GBP Sep 2 card: as-of anchor vs live-at-capture scan
console.log('\n=== GBPUSD card (his H1 source 14.51, H4 source 28.95) ===');
{
  const h1 = load('GBPUSD', 'H1'), h4 = load('GBPUSD', 'H4');
  const at = (bars, t, sec) => { let a = -1; for (let i = 0; i < bars.length; i++) if (bars[i].t + sec <= t) a = i; return a; };
  const T = Date.UTC(2026, 8, 2, 15, 0) / 1000;
  const c1 = compAt(h1, at(h1, T, 3600), PIP.GBPUSD), c4 = compAt(h4, at(h4, T, 14400), PIP.GBPUSD);
  console.log(`  as-of Sept 2 15:00: H1 ours=${c1.smaQ.toFixed(2)} (${pc(c1.smaQ, 14.51)})  H4 ours=${c4.smaQ.toFixed(2)} (${pc(c4.smaQ, 28.95)})`);
  let best = null;
  for (let i = 300; i < h1.length; i++) {
    const t = h1[i].t;
    if (t < Date.UTC(2026, 8, 25) / 1000 || t > Date.UTC(2026, 9, 6) / 1000) continue;
    const v1 = compAt(h1, i, PIP.GBPUSD).smaQ;
    const v4 = compAt(h4, at(h4, t + 3600, 14400), PIP.GBPUSD).smaQ;
    const m = Math.max(Math.abs(v1 - 14.51) / 14.51, Math.abs(v4 - 28.95) / 28.95);
    if (!best || m < best.m) best = { m, t, v1, v4 };
  }
  console.log(`  best joint bar Sept25-Oct6: ${new Date(best.t * 1000).toISOString().slice(0, 16)} H1=${best.v1.toFixed(2)} H4=${best.v4.toFixed(2)} worst-err=${(best.m * 100).toFixed(1)}%`);
}
