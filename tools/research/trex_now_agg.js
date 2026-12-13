// trex_now_agg.js — rebuild M5/M15/H1/H4 from the COMPLETE M1 file and compare
// with the professor's Friday-close row (chart01 XAUUSD / chart02 EURUSD .chr
// descriptions, Saturday 2026-12-12). The per-TF .hst files end early
// (XAUUSD5 at 20:15, EURUSD60 at the 20:00 bar) while M1 runs to 23:54.
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const PROF = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\profiles\default`;
const PERIODS = [5, 10, 21, 66, 132, 264];
const WEIGHTS = [1, 1, 2, 3, 5, 8];
const PIP = { EURUSD: 0.0001, XAUUSD: 0.1 };
const TFSEC = { M5: 300, M15: 900, H1: 3600, H4: 14400 };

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

function loadM1(sym) {
  const buf = fs.readFileSync(path.join(HIST, sym + '1.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const bars = [];
  for (let i = 0; i < n; i++) {
    const o = i * 60 + 148;
    bars.push({ t: buf.readUInt32LE(o), h: buf.readDoubleLE(o + 16), l: buf.readDoubleLE(o + 24), c: buf.readDoubleLE(o + 32) });
  }
  return bars;
}

function aggregate(m1, sec) {
  const out = [];
  for (const b of m1) {
    const key = Math.floor(b.t / sec) * sec;
    const last = out[out.length - 1];
    if (last && last.t === key) {
      if (b.h > last.h) last.h = b.h;
      if (b.l < last.l) last.l = b.l;
      last.c = b.c; last.n++;
    } else out.push({ t: key, h: b.h, l: b.l, c: b.c, n: 1 });
  }
  // keep only complete bars (n == sec/60 M1 bars, allowing gaps at day edges: require n>=expected*0.8 for intraday, drop the final partial)
  const exp = sec / 60;
  return out.filter((b, i, a) => i < a.length - 1 && b.n >= Math.max(1, exp * 0.8));
}

function composites(bars, pip) {
  const n = bars.length;
  const tr = new Float64Array(n), trQ = new Float64Array(n);
  for (let i = 1; i < n; i++) {
    tr[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i - 1].c), Math.abs(bars[i].l - bars[i - 1].c));
    trQ[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i].c), Math.abs(bars[i].l - bars[i].c));
  }
  const pref = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
  const smaLeg = (a, p) => (a - p + 1 >= 1 ? (pref[a + 1] - pref[a - p + 1]) / p : null);
  const smaQLeg = (a, p) => { const v = smaLeg(a, p); return v === null ? null : v + (trQ[a] - tr[a]) / p; };
  const smoothAt = (a, p, alpha) => {
    if (a < p) return null;
    let s = 0; for (let i = 1; i <= p; i++) s += tr[i];
    let v = s / p;
    for (let i = p + 1; i <= a; i++) v += alpha * (tr[i] - v);
    return v;
  };
  const blend = (legs) => {
    let s = 0, w = 0;
    legs.forEach((v, i) => { if (v !== null && v > 0) { s += v * WEIGHTS[i]; w += WEIGHTS[i]; } });
    return w ? s / w / pip : null;
  };
  const a = n - 1;
  return {
    smaQ: blend(PERIODS.map((p) => smaQLeg(a, p))), sma: blend(PERIODS.map((p) => smaLeg(a, p))),
    wil: blend(PERIODS.map((p) => smoothAt(a, p, 1 / p))), ema: blend(PERIODS.map((p) => smoothAt(a, p, 2 / (p + 1)))),
    legs: PERIODS.map((p) => { const v = smaLeg(a, p); return v === null ? null : v / pip; }),
    lastT: new Date(bars[a].t * 1000).toISOString().slice(0, 16), nbars: n,
  };
}

const pct = (v, tgt) => (v === null ? '---' : (((v - tgt) / tgt) * 100).toFixed(1) + '%');
const fmt = (v) => (v === null ? '-' : v.toFixed(1));

for (const [sym, chr] of [['XAUUSD', 'chart01.chr'], ['EURUSD', 'chart02.chr']]) {
  const his = hisRow(chr);
  const m1 = loadM1(sym);
  console.log(`\n=== ${sym} — aggregated from M1 (n=${m1.length}, last=${new Date(m1[m1.length - 1].t * 1000).toISOString().slice(0, 16)}) vs his middle ===`);
  console.log('  TF   | his a/b/c          | smaQ (err) | sma | wil | ema | legs');
  for (const tf of ['M5', 'M15', 'H1', 'H4']) {
    const bars = aggregate(m1, TFSEC[tf]);
    const c = composites(bars, PIP[sym]);
    const h = his[tf];
    console.log(`  ${tf.padEnd(3)} | ${h[0]} - ${h[1]} - ${h[2]} | ${fmt(c.smaQ)} (${pct(c.smaQ, h[1])}) | ${fmt(c.sma)} (${pct(c.sma, h[1])}) | ${fmt(c.wil)} (${pct(c.wil, h[1])}) | ${fmt(c.ema)} (${pct(c.ema, h[1])}) | last=${c.lastT} nb=${c.nbars}`);
    console.log(`      legs=${c.legs.map(fmt).join('/')}`);
  }
}
