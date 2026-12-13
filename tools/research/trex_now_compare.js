// trex_now_compare.js — TODAY's verdict: our ATR numbers vs the professor's,
// read off the saved chart profiles (Saturday 2026-12-12: market closed, both
// indicators frozen at Friday-close values).
//
// His side: profiles/default/chart01.chr (XAUUSD H4, SD.TRex Th3) and
// chart02.chr (EURUSD H1, SD.TRex G21 (2)) — object descriptions
// "TF: a - b - c". The middle number is the panel composite (atr_horizon_fit).
// Our side: the shipped SMA composite (+ Wilder/EMA composites) cut at the
// last .hst bars (Friday close), plus our live label saved in chart02
// (THLevels_LBL_TREX_ATR = 12.8 for EURUSD H1).
//
// Run: node tools/research/trex_now_compare.js
'use strict';
const fs = require('fs');
const path = require('path');

const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const PROF = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\profiles\default`;
const MIN = { M1: 1, M5: 5, M15: 15, H1: 60, H4: 240, D1: 1440, W1: 10080, MN: 43200 };
const PERIODS = [5, 10, 21, 66, 132, 264];
const WEIGHTS = [1, 1, 2, 3, 5, 8];
const PIP = { EURUSD: 0.0001, XAUUSD: 0.1 };

function hisRow(chrFile) {
  const lines = fs.readFileSync(path.join(PROF, chrFile), 'utf8').split(/\r?\n/);
  const out = {};
  for (let i = 0; i < lines.length; i++) {
    const m = lines[i].match(/^object_name=TR_ATR (M1|M5|M15|H1|H4|D1|W1|MN)$/);
    if (!m) continue;
    for (let j = i + 1; j < Math.min(i + 6, lines.length); j++) {
      const d = lines[j].match(/^description=.*?:\s*([-\d.]+)\s*-\s*([-\d.]+)\s*-\s*([-\d.]+)/);
      if (d) { out[m[1]] = [+d[1], +d[2], +d[3]]; break; }
    }
  }
  return out;
}

function loadSeries(sym, tf) {
  const buf = fs.readFileSync(path.join(HIST, sym + MIN[tf] + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    const o = i * 60 + 148;
    time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16);
    lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32);
  }
  const tr = new Float64Array(n), trQ = new Float64Array(n);
  for (let i = 1; i < n; i++) {
    tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1]));
    trQ[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i]), Math.abs(lo[i] - cl[i]));
  }
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const smaLeg = (a, p) => (a - p + 1 >= 1 ? (pref[a + 1] - pref[a - p + 1]) / p : null);
  const smaQLeg = (a, p) => { const v = smaLeg(a, p); return v === null ? null : v + (trQ[a] - tr[a]) / p; };
  const smooth = (p, alpha) => {
    const out = new Float64Array(n).fill(NaN);
    if (n <= p + 1) return out;
    let s = 0; for (let i = 1; i <= p; i++) s += tr[i];
    let v = s / p; out[p] = v;
    for (let i = p + 1; i < n; i++) { v += alpha * (tr[i] - v); out[i] = v; }
    return out;
  };
  const wil = {}, ema = {};
  for (const p of PERIODS) { wil[p] = smooth(p, 1 / p); ema[p] = smooth(p, 2 / (p + 1)); }
  const wil55 = smooth(55, 1 / 55), wil30 = smooth(30, 1 / 30);
  const blend = (legs) => {
    let s = 0, w = 0;
    legs.forEach((v, i) => { if (v !== null && !Number.isNaN(v) && v > 0) { s += v * WEIGHTS[i]; w += WEIGHTS[i]; } });
    return w ? s / w : null;
  };
  const at = (a) => {
    const pip = PIP[sym];
    const f = (v) => (v === null || Number.isNaN(v) ? null : v / pip);
    const smaQ = f(blend(PERIODS.map((p) => smaQLeg(a, p))));
    const sma = f(blend(PERIODS.map((p) => smaLeg(a, p))));
    const w = f(blend(PERIODS.map((p) => wil[p][a])));
    const e = f(blend(PERIODS.map((p) => ema[p][a])));
    return { smaQ, sma, wil: w, ema: e, shipW1: f(wil55[a]), shipMN: f(wil30[a]),
             legs: PERIODS.map((p) => f(smaLeg(a, p))) };
  };
  return { n, time, at };
}

const fmt = (v) => (v === null ? '-' : v.toFixed(1));
const pct = (v, tgt) => (v === null ? '---' : (((v - tgt) / tgt) * 100).toFixed(1) + '%');

for (const [sym, chr] of [['XAUUSD', 'chart01.chr'], ['EURUSD', 'chart02.chr']]) {
  const his = hisRow(chr);
  console.log(`\n=== ${sym} (${chr}) — his row vs ours at .hst last bars ===`);
  console.log('  TF   | his a/b/c          | ours smaQ@last (err vs b) | ours smaQ@last-1 | wil@last | ema@last | shipW1/MN');
  for (const tf of Object.keys(MIN)) {
    const h = his[tf];
    if (!h) continue;
    let S; try { S = loadSeries(sym, tf); } catch (e) { console.log(`  ${tf} no data`); continue; }
    const last = S.at(S.n - 1), prev = S.at(S.n - 2);
    const tLast = new Date(S.time[S.n - 1] * 1000).toISOString().slice(0, 16);
    const ship = tf === 'W1' ? last.shipW1 : tf === 'MN' ? last.shipMN : last.smaQ;
    console.log(`  ${tf.padEnd(3)} | ${String(h[0]).padStart(5)} - ${String(h[1]).padStart(5)} - ${String(h[2]).padStart(5)} | ` +
      `${fmt(ship).padStart(8)} (${pct(ship, h[1])}) | ${fmt(prev.smaQ).padStart(8)} (${pct(prev.smaQ, h[1])}) | ${fmt(last.wil).padStart(7)} (${pct(last.wil, h[1])}) | ${fmt(last.ema).padStart(7)} (${pct(last.ema, h[1])}) | lastBar=${tLast}`);
    console.log(`      legsSMA=${last.legs.map((v) => (v === null ? '-' : v.toFixed(1))).join('/')}`);
  }
}
console.log('\nours live label in chart02 (EURUSD H1): THLevels_LBL_TREX_ATR = 12.8 (his H1 middle = 13)');
console.log('verdict rule: |err| < 1% vs his MIDDLE number = same formula at same data');
