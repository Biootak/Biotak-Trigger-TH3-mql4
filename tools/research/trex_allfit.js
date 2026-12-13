// trex_allfit.js — per-TF minimax search vs the professor's panel row.
// Samples (clean): NZ Oct19 same-minute fractional | EUR today | XAU today |
// XAU Oct13 row. Excluded: EUR Oct19 row (history-truncated that day),
// GBP Sep2 card (ambiguous capture time), gold decode (capped cells).
// Metric: effErr = raw% minus his rounding tolerance (0.5 pip if integer,
// 0.05 pip if fractional). Winner per TF = min max-effErr; shipped shown too.
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const utc = (y, mo, d, h = 0, mi = 0) => Date.UTC(y, mo - 1, d, h, mi) / 1000;
const TFC = { M1: 60, M5: 300, M15: 900, H1: 3600, H4: 14400, D1: 86400 };
const PIP = { EURUSD: 0.0001, NZDUSD: 0.0001, XAUUSD: 0.1 };
const P6 = [5, 10, 21, 66, 132, 264], W6 = [1, 1, 2, 3, 5, 8];

const SAMPLES = [
  { sym: 'NZDUSD', t: utc(2026, 10, 19, 21, 43), his: { M1: 0.7, M5: 2.0, M15: 3.9, H1: 7.8, H4: 17.5, D1: 47.9 } },
  { sym: 'EURUSD', t: utc(2026, 12, 12), his: { M1: 1, M5: 3, M15: 6, H1: 13, H4: 27, D1: 66 } },
  { sym: 'XAUUSD', t: utc(2026, 12, 12), his: { M1: 13, M5: 41, M15: 94, H1: 212, H4: 441, D1: 1092 } },
  { sym: 'XAUUSD', t: utc(2026, 10, 13, 7, 0), his: { M1: 11, M5: 32, M15: 62, H1: 133, H4: 288, D1: 991 } },
];

function loadBars(sym, tf) {
  const buf = fs.readFileSync(path.join(HIST, sym + TFC[tf] / 60 + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const out = [];
  for (let i = 0; i < n; i++) { const o = i * 60 + 148; out.push({ t: buf.readUInt32LE(o), h: buf.readDoubleLE(o + 16), l: buf.readDoubleLE(o + 24), c: buf.readDoubleLE(o + 32) }); }
  return out;
}
function agg(m1, sec, off) {
  const out = [];
  for (const b of m1) {
    const key = Math.floor((b.t - off) / sec) * sec + off;
    const last = out[out.length - 1];
    if (last && last.t === key) { last.h = Math.max(last.h, b.h); last.l = Math.min(last.l, b.l); last.c = b.c; last.n++; }
    else out.push({ t: key, h: b.h, l: b.l, c: b.c, n: 1 });
  }
  return out;
}
const seriesCache = {};
function seriesFor(sym, tf) {
  const key = sym + tf;
  if (seriesCache[key]) return seriesCache[key];
  let bars;
  if (tf === 'M1' || tf === 'D1') bars = loadBars(sym, tf);
  else {
    // aggregate from M1 with the broker alignment read off the TF file itself
    const tfFile = loadBars(sym, tf);
    const off = ((tfFile[tfFile.length - 1].t % TFC[tf]) + TFC[tf]) % TFC[tf];
    bars = agg(loadBars(sym, 'M1'), TFC[tf], off);
  }
  seriesCache[key] = bars;
  return bars;
}
function prep(bars, pip) {
  const n = bars.length;
  const tr = new Float64Array(n), trQ = new Float64Array(n), rng = new Float64Array(n);
  for (let i = 1; i < n; i++) {
    tr[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i - 1].c), Math.abs(bars[i].l - bars[i - 1].c));
    trQ[i] = Math.max(bars[i].h - bars[i].l, Math.abs(bars[i].h - bars[i].c), Math.abs(bars[i].l - bars[i].c));
    rng[i] = bars[i].h - bars[i].l;
  }
  const mkPref = (a) => { const p = new Float64Array(n + 1); for (let i = 0; i < n; i++) p[i + 1] = p[i] + a[i]; return p; };
  const pTr = mkPref(tr), pQ = mkPref(trQ), pR = mkPref(rng);
  const leg = (pref, a, p) => (a - p + 1 >= 1 ? (pref[a + 1] - pref[a - p + 1]) / p / pip : null);
  const smooth = (a, p, fam) => {
    if (a < p + 1) return null;
    let v = 0; for (let i = 1; i <= p; i++) v += tr[i]; v /= p;
    if (fam === 'wil') for (let i = p + 1; i <= a; i++) v = (v * (p - 1) + tr[i]) / p;
    else { const al = 2 / (p + 1); for (let i = p + 1; i <= a; i++) v += al * (tr[i] - v); }
    return v / pip;
  };
  return { leg, smooth, prefQ: pQ, prefTr: pTr, prefR: pR, trQ, tr };
}
const blend = (legs, ws) => { let s = 0, w = 0; legs.forEach((v, i) => { if (v !== null && v > 0) { s += v * ws[i]; w += ws[i]; } }); return w ? s / w : null; };
const flat = (legs) => { const ok = legs.filter((v) => v !== null && v > 0); return ok.length ? ok.reduce((a, b) => a + b, 0) / ok.length : null; };
const geom = (legs, ws) => { let s = 0, w = 0; legs.forEach((v, i) => { if (v !== null && v > 0) { s += Math.log(v) * ws[i]; w += ws[i]; } }); return w ? Math.exp(s / w) : null; };

function candidates(S, a) {
  const q6 = P6.map((p) => S.leg(S.prefQ, a, p) + (S.trQ[a] - S.tr[a]) / p); // approx quirk via prefQ sum minus proper? use direct below
  void q6;
  const sma = P6.map((p) => S.leg(S.prefTr, a, p));
  const rng = P6.map((p) => S.leg(S.prefR, a, p));
  const quirk = sma.map((v, i) => (v === null ? null : v + ((S.trQ[a] - S.tr[a]) / P6[i]) / 1)); // pip-scaled below via /pip already in leg? leg divides by pip; fix: recompute
  void quirk;
  const wil = P6.map((p) => S.smooth(a, p, 'wil'));
  const ema = P6.map((p) => S.smooth(a, p, 'ema'));
  const smaQlegs = P6.map((p) => { const v = S.leg(S.prefTr, a, p); return v === null ? null : v + (S.trQ[a] - S.tr[a]) / p; });
  return {
    smaQ: blend(smaQlegs, W6), sma: blend(sma, W6), rng: blend(rng, W6), wil: blend(wil, W6), ema: blend(ema, W6),
    flat: flat(smaQlegs), geom: geom(smaQlegs, W6),
    smaQ4: blend(smaQlegs.slice(0, 4), W6.slice(0, 4)), wil4: blend(wil.slice(0, 4), W6.slice(0, 4)), ema4: blend(ema.slice(0, 4), W6.slice(0, 4)),
    smaQ5: blend(smaQlegs.slice(0, 5), W6.slice(0, 5)), wil5: blend(wil.slice(0, 5), W6.slice(0, 5)), ema5: blend(ema.slice(0, 5), W6.slice(0, 5)),
    _S: S, _a: a,
  };
}
const effErr = (v, his) => {
  if (v === null || v <= 0) return 999;
  const tol = (Number.isInteger(his) ? 0.5 : 0.05) / his * 100;
  return Math.max(0, Math.abs(v - his) / his * 100 - tol);
};
const rawErr = (v, his) => (v === null ? 999 : Math.abs(v - his) / his * 100);

for (const tf of ['M1', 'M5', 'M15', 'H1', 'H4', 'D1']) {
  const rows = SAMPLES.map((s) => {
    const bars = seriesFor(s.sym, tf);
    const S = prep(bars, PIP[s.sym]);
    let a = -1;
    for (let i = 0; i < bars.length; i++) if (bars[i].t + TFC[tf] <= s.t) a = i;
    return { ...s, S, a, his: s.his[tf], c: candidates(S, a) };
  });
  const names = ['smaQ', 'sma', 'rng', 'wil', 'ema', 'flat', 'geom', 'smaQ4', 'wil4', 'ema4', 'smaQ5', 'wil5', 'ema5'];
  const scored = names.map((nm) => ({
    nm, maxEff: Math.max(...rows.map((r) => effErr(r.c[nm], r.his))),
    maxRaw: Math.max(...rows.map((r) => rawErr(r.c[nm], r.his))),
    nzEff: effErr(rows[0].c[nm], rows[0].his),
  })).sort((x, y) => x.maxEff - y.maxEff);
  console.log(`\n=== ${tf} (his: ${rows.map((r) => `${r.sym.slice(0, 3)} ${r.his}`).join(' | ')}) ===`);
  for (const s of scored.slice(0, 5)) console.log(`  ${s.nm.padEnd(7)} maxEff ${s.maxEff.toFixed(1)}%  maxRaw ${s.maxRaw.toFixed(1)}%  NZeff ${s.nzEff.toFixed(1)}%${s.nm === 'smaQ' ? '  <- shipped' : ''}`);
  const ship = scored.find((s) => s.nm === 'smaQ');
  console.log(`  shipped smaQ detail: ` + rows.map((r) => `${r.sym.slice(0, 3)}=${r.c.smaQ === null ? '-' : r.c.smaQ.toFixed(1)} (${rawErr(r.c.smaQ, r.his).toFixed(1)}%)`).join('  '));
  const win = scored[0];
  console.log(`  winner ${win.nm} detail: ` + rows.map((r) => `${r.sym.slice(0, 3)}=${r.c[win.nm] === null ? '-' : r.c[win.nm].toFixed(1)} (${rawErr(r.c[win.nm], r.his).toFixed(1)}%)`).join('  '));
  void ship;
}
