// trex_atr_cuts.js — date-cut dump + family fit for the professor's TrexATR.
//
// WHY: the shipped composite (SMA-of-TR legs 5/10/21/66/132/264, weights
// 1/1/2/3/5/8, shift 1, quirk on the newest bar) is only claimed "~5% live"
// (ATR_A.mqh:900). EMA-per-TF was tried and failed; his MT4/MT5 buffers read
// empty. So: cut the .hst series at every dated moment where HIS numbers are
// on record, dump all leg families at that anchor, and score candidates
// against BOTH of his targets — the panel ATR row and the Eng source
// (Eng x 4.266666). Those two targets are NOT always the same number
// (gold_eng_window.js: panel MN 3144 vs Eng-source MN 4196 on 2026-09-10).
//
// Families per anchor: SMA legs (proper TR + shipped quirk), Wilder legs,
// EMA legs (alpha=2/(n+1), SMA seed), geometric SMA blend, flat SMA blend,
// the shipped W1/MN overrides (Wilder 55 / 30). Fits: free linear weights on
// each leg family, free log-linear (geometric) weights, single-period search
// 1..400 per family. Anchored at the last closed bar; a ±72h best-anchor
// search absorbs screenshot-timezone error (labelled, never pooled).
//
// Run: node tools/research/trex_atr_cuts.js
'use strict';
const fs = require('fs');
const path = require('path');

const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const MIN = { M1: 1, M5: 5, M15: 15, M30: 30, H1: 60, H4: 240, D1: 1440, W1: 10080, MN: 43200 };
const PERIODS = [5, 10, 21, 66, 132, 264];
const WEIGHTS = [1, 1, 2, 3, 5, 8];
const DIV = 4.266666;
const PIP = { EURUSD: 0.0001, NZDUSD: 0.0001, XAUUSD: 0.1 };
const utc = (y, mo, d, h = 0, mi = 0) => Date.UTC(y, mo - 1, d, h, mi) / 1000;

// ---- observations: panel row (pips) and Eng-source (Eng x DIV, pips) ----
const OBS = [
  { id: 'NZ-row', sym: 'NZDUSD', t: utc(2026, 10, 19, 21, 43),
    panel: { M1: 0.7, M5: 2.0, M15: 3.9, H1: 7.8, H4: 17.5, D1: 47.9, W1: 111.9, MN: 259.6 } },          // nz_fit.js:23
  { id: 'EUR-cards', sym: 'EURUSD', t: utc(2026, 10, 19, 21, 30),
    eng: ['M5', 'M15', 'H1', 'H4'].map((tf, i) => ({ tf, v: [9, 19, 45, 87][i] / 12 * DIV })) },        // atr_family_fit.js:20-25 (Classic)
  { id: 'EUR-row', sym: 'EURUSD', t: utc(2026, 10, 19, 18, 0),
    panel: { M1: 2, M5: 4, M15: 8, H1: 16, H4: 31, D1: 75, W1: 198, MN: 411 } },                          // weight_fit.js:25 (anchor approx)
  { id: 'XAU-row', sym: 'XAUUSD', t: utc(2026, 10, 13, 7, 0),
    panel: { M1: 11, M5: 32, M15: 62, H1: 133, H4: 288, D1: 991, W1: 1925, MN: 3139 } },                 // weight_fit.js:24 (anchor approx)
  { id: 'XAU-gold', sym: 'XAUUSD', t: utc(2026, 9, 9, 12, 18),
    eng: Object.entries({ M1: 3.800, M5: 7.900, M15: 16.515, H1: 39.854, H4: 87.766, D1: 252.338, W1: 600.000, MN: 982.978 })
      .map(([tf, e]) => ({ tf, v: e * DIV })) },                                                          // golden test:147-150 windows
  { id: 'XAU-0910a', sym: 'XAUUSD', t: utc(2026, 9, 10, 19, 55),
    panel: { M5: 54, H1: 192 }, eng: [{ tf: 'M5', v: 59.7 }, { tf: 'H1', v: 210.1 }] },                   // gold_eng_window.js:2-4
  { id: 'XAU-0910b', sym: 'XAUUSD', t: utc(2026, 9, 10, 21, 20),
    panel: { D1: 1060, MN: 3144 }, eng: [{ tf: 'D1', v: 1062.2 }, { tf: 'MN', v: 4195.8 }] },             // gold_eng_window.js:3-4
];
const engOf = (o, tf) => { const e = (o.eng || []).find((x) => x.tf === tf); return e ? e.v : null; };
const panelOf = (o, tf) => (o.panel && o.panel[tf] != null ? o.panel[tf] : null);

// ---- series ---------------------------------------------------------------
function loadSeries(sym, tf) {
  const buf = fs.readFileSync(path.join(HIST, sym + MIN[tf] + '.hst'));
  const n = Math.floor((buf.length - 148) / 60);
  const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    const o = i * 60 + 148;
    time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16);
    lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32);
  }
  const tr = new Float64Array(n), trQ = new Float64Array(n); // proper TR; quirk TR = own-close prev (== range when close inside)
  for (let i = 1; i < n; i++) {
    tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1]));
    trQ[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i]), Math.abs(lo[i] - cl[i]));
  }
  const pref = (a) => { const p = new Float64Array(n + 1); for (let i = 0; i < n; i++) p[i + 1] = p[i] + a[i]; return p; };
  const pTr = pref(tr);
  const smaAt = (p, prefArr) => (a) => (a - p + 1 >= 1 ? (prefArr[a + 1] - prefArr[a - p + 1]) / p : null);
  const smoothSeries = (p, alphaOf) => {
    const out = new Float64Array(n).fill(NaN);
    if (n <= p + 1) return out;
    let s = 0; for (let i = 1; i <= p; i++) s += tr[i];
    let v = s / p; out[p] = v;
    const al = alphaOf(p);
    for (let i = p + 1; i < n; i++) { v = v + al * (tr[i] - v); out[i] = v; }
    return out;
  };
  const wil = {}, ema = {};
  for (const p of PERIODS) { wil[p] = smoothSeries(p, (x) => 1 / x); ema[p] = smoothSeries(p, (x) => 2 / (x + 1)); }
  const wil55 = smoothSeries(55, () => 1 / 55), wil30 = smoothSeries(30, () => 1 / 30);
  const smaLegAt = (p, a) => (a - p + 1 >= 1 ? (pTr[a + 1] - pTr[a - p + 1]) / p : null);
  const smaQuirkLegAt = (p, a) => {
    const base = smaLegAt(p, a); if (base === null) return null;
    return base + (trQ[a] - tr[a]) / p; // only the newest bar differs (shipped quirk)
  };
  const blend = (legs) => {
    let s = 0, w = 0;
    legs.forEach((v, i) => { if (v !== null && v > 0 && !Number.isNaN(v)) { s += v * WEIGHTS[i]; w += WEIGHTS[i]; } });
    return w ? s / w : null;
  };
  const geom = (legs) => {
    let s = 0, w = 0;
    legs.forEach((v, i) => { if (v !== null && v > 0 && !Number.isNaN(v)) { s += Math.log(v) * WEIGHTS[i]; w += WEIGHTS[i]; } });
    return w ? Math.exp(s / w) : null;
  };
  const flat = (legs) => {
    const ok = legs.filter((v) => v !== null && v > 0 && !Number.isNaN(v));
    return ok.length ? ok.reduce((a, b) => a + b, 0) / ok.length : null;
  };
  // composite arrays (proper-SMA, quirk-SMA, Wilder, EMA, geom) for window search
  const compArr = { sma: new Float64Array(n).fill(NaN), smaQ: new Float64Array(n).fill(NaN),
    wil: new Float64Array(n).fill(NaN), ema: new Float64Array(n).fill(NaN), geom: new Float64Array(n).fill(NaN) };
  for (let a = 0; a < n; a++) {
    const ls = PERIODS.map((p) => smaLegAt(p, a));
    compArr.sma[a] = blend(ls) ?? NaN; compArr.geom[a] = geom(ls) ?? NaN;
    compArr.smaQ[a] = blend(PERIODS.map((p) => smaQuirkLegAt(p, a))) ?? NaN;
    compArr.wil[a] = blend(PERIODS.map((p) => wil[p][a])) ?? NaN;
    compArr.ema[a] = blend(PERIODS.map((p) => ema[p][a])) ?? NaN;
  }
  const lastClosed = (t) => {
    const dur = MIN[tf] * 60; let loI = 0, hiI = n - 1, best = -1;
    while (loI <= hiI) { const m = (loI + hiI) >> 1; if (time[m] + dur <= t) { best = m; loI = m + 1; } else hiI = m - 1; }
    return best;
  };
  const smoothCache = new Map();
  const smoothSeriesAny = (p, fam) => {
    const key = fam + p;
    if (!smoothCache.has(key)) smoothCache.set(key, smoothSeries(p, fam === 'wil' ? (x) => 1 / x : (x) => 2 / (x + 1)));
    return smoothCache.get(key);
  };
  return { n, time, pip: PIP[sym], smaLegAt, smaQuirkLegAt, wil, ema, wil55, wil30, blend, geom, flat, compArr, lastClosed, smoothSeriesAny,
           at: (arr, a) => (a >= 0 && a < n && !Number.isNaN(arr[a]) ? arr[a] : null) };
}

const seriesCache = {};
const getSeries = (sym, tf) => seriesCache[sym + tf] || (seriesCache[sym + tf] = loadSeries(sym, tf));

function candidatesAt(S, a) {
  if (a < 0) return null;
  const pip = S.pip;
  const ls = PERIODS.map((p) => S.smaLegAt(p, a));
  const lq = PERIODS.map((p) => S.smaQuirkLegAt(p, a));
  const lw = PERIODS.map((p) => S.wil[p][a]);
  const le = PERIODS.map((p) => S.ema[p][a]);
  const nz = (arr) => arr.map((v) => (v === null || Number.isNaN(v) ? null : v / pip));
  return {
    legsSma: nz(ls), legsWil: nz(lw), legsEma: nz(le),
    sma: div(S.blend(ls), pip), smaQ: div(S.blend(lq), pip), wil: div(S.blend(lw), pip),
    ema: div(S.blend(le), pip), geom: div(S.geom(ls), pip), flat: div(S.flat(ls), pip),
    shipW1: S.at(S.wil55, a) !== null ? S.at(S.wil55, a) / pip : null,
    shipMN: S.at(S.wil30, a) !== null ? S.at(S.wil30, a) / pip : null,
  };
}
const div = (v, pip) => (v === null || v === undefined || Number.isNaN(v) ? null : v / pip);
const rel = (v, tgt) => (v === null || tgt === null ? null : (v - tgt) / tgt);
const pct = (v) => (v === null ? '  ---' : ((v >= 0 ? '+' : '') + (v * 100).toFixed(1) + '%').padStart(6));

// ---- dump: anchored cuts ----------------------------------------------------
const CANDS = ['sma', 'smaQ', 'wil', 'ema', 'geom', 'flat'];
console.log('=== ANCHORED CUTS (last closed bar; + forming bar in brackets) ===');
const pooledPanel = [], pooledEng = []; // {tf, his, cand:{}, legsSma...}
for (const o of OBS) {
  console.log(`\n-- ${o.id} ${o.sym} ${new Date(o.t * 1000).toISOString().slice(0, 16)}Z`);
  const tfs = [...new Set([...Object.keys(o.panel || {}), ...(o.eng || []).map((e) => e.tf)])];
  for (const tf of tfs) {
    let S; try { S = getSeries(o.sym, tf); } catch (e) { console.log(`  ${tf} no data`); continue; }
    const a = S.lastClosed(o.t);
    const c1 = candidatesAt(S, a), c0 = candidatesAt(S, a + 1 < S.n ? a + 1 : a);
    const hisP = panelOf(o, tf), hisE = engOf(o, tf);
    const ship = tf === 'W1' ? c1.shipW1 : tf === 'MN' ? c1.shipMN : c1.smaQ;
    console.log(`  ${tf.padEnd(3)} anch=` + new Date(S.time[a] * 1000).toISOString().slice(0, 16) +
      ` panel=${hisP ?? '-'} eng=${hisE ? hisE.toFixed(1) : '-'} | ` +
      CANDS.map((k) => `${k}=${c1[k] ? c1[k].toFixed(1) : '-'}(${pct(rel(c1[k], hisP ?? hisE))}/${c0[k] ? c0[k].toFixed(1) : '-'})`).join(' ') +
      ` | ship=${ship ? ship.toFixed(1) : '-'}` +
      `\n      legsSMA=${c1.legsSma.map((v) => (v === null ? '-' : v.toFixed(1))).join('/')}`);
    const row = { tf, hisP, hisE, c: c1, c0 };
    if (hisP !== null) pooledPanel.push(row);
    if (hisE !== null) pooledEng.push(row);
  }
}

// ---- pooled anchored scoring -------------------------------------------------
function score(rows, targetOf, label) {
  console.log(`\n=== POOLED ANCHORED vs ${label} (n=${rows.length}) ===`);
  for (const k of [...CANDS, 'ship']) {
    const es = [];
    for (const r of rows) {
      const v = k === 'ship' ? (r.tf === 'W1' ? r.c.shipW1 : r.tf === 'MN' ? r.c.shipMN : r.c.smaQ) : r.c[k];
      const e = rel(v, targetOf(r)); if (e !== null) es.push(Math.abs(e));
    }
    if (es.length) console.log(`  ${k.padEnd(6)} mean|err| ${(es.reduce((a, b) => a + b, 0) / es.length * 100).toFixed(1)}%  max ${(Math.max(...es) * 100).toFixed(1)}%  (n=${es.length})`);
  }
}
score(pooledPanel, (r) => r.hisP, 'PANEL');
score(pooledEng, (r) => r.hisE, 'ENG-SOURCE');

// ---- free linear fits (legs normalised by his; target 1) ---------------------
function solve(A, b) {
  const n = b.length, M = A.map((row, i) => row.concat([b[i]]));
  for (let c = 0; c < n; c++) {
    let p = c; for (let r = c + 1; r < n; r++) if (Math.abs(M[r][c]) > Math.abs(M[p][c])) p = r;
    [M[c], M[p]] = [M[p], M[c]];
    const d = M[c][c]; if (Math.abs(d) < 1e-300) continue;
    for (let r = c + 1; r < n; r++) { const f = M[r][c] / d; for (let k = c; k <= n; k++) M[r][k] -= f * M[c][k]; }
  }
  const x = new Array(n).fill(0);
  for (let i = n - 1; i >= 0; i--) { let s = M[i][n]; for (let k = i + 1; k < n; k++) s -= M[i][k] * x[k]; x[i] = s / (M[i][i] || 1); }
  return x;
}
function freeFit(rows, targetOf, legKey, logSpace, label) {
  const usable = rows.filter((r) => { const t = targetOf(r); return t && r.c[legKey] && r.c[legKey].every((v) => v > 0); });
  if (usable.length < 7) { console.log(`  ${label}: only ${usable.length} full-leg rows — skipped`); return; }
  const n = 6, N = usable.length;
  const A = Array.from({ length: n }, () => new Array(n).fill(0)), b = new Array(n).fill(0);
  for (const r of usable) {
    const t = targetOf(r);
    const x = logSpace ? r.c[legKey].map((v) => Math.log(v)) : r.c[legKey].map((v) => v / t);
    const y = logSpace ? Math.log(t) : 1;
    for (let i = 0; i < n; i++) { for (let j = 0; j < n; j++) A[i][j] += x[i] * x[j] / N; b[i] += x[i] * y / N; }
  }
  for (let i = 0; i < n; i++) A[i][i] += 1e-9;
  const w = solve(A, b);
  let err = 0;
  for (const r of usable) {
    const t = targetOf(r);
    const v = logSpace ? Math.exp(r.c[legKey].reduce((s, leg, i) => s + w[i] * Math.log(leg), 0))
                       : t * r.c[legKey].reduce((s, leg, i) => s + w[i] * leg / t, 0);
    err += Math.abs(v - t) / t;
  }
  console.log(`  ${label.padEnd(28)} w=[${w.map((v) => v.toFixed(3)).join(' ')}] mean|err| ${(err / N * 100).toFixed(1)}% (n=${N})`);
}
console.log('\n=== FREE FITS (full-leg rows only) ===');
freeFit(pooledPanel, (r) => r.hisP, 'legsSma', false, 'linear SMA legs -> panel');
freeFit(pooledPanel, (r) => r.hisP, 'legsWil', false, 'linear Wilder legs -> panel');
freeFit(pooledPanel, (r) => r.hisP, 'legsEma', false, 'linear EMA legs -> panel');
freeFit(pooledPanel, (r) => r.hisP, 'legsSma', true, 'log SMA legs -> panel');
freeFit(pooledPanel, (r) => r.hisP, 'legsWil', true, 'log Wilder legs -> panel');
freeFit(pooledEng, (r) => r.hisE, 'legsSma', false, 'linear SMA legs -> eng');
freeFit(pooledEng, (r) => r.hisE, 'legsWil', false, 'linear Wilder legs -> eng');
freeFit(pooledEng, (r) => r.hisE, 'legsEma', false, 'linear EMA legs -> eng');
freeFit(pooledEng, (r) => r.hisE, 'legsSma', true, 'log SMA legs -> eng');

// ---- single-period search (anchored; panel pooled + eng per-TF) --------------
console.log('\n=== SINGLE-PERIOD SEARCH (anchored) ===');
{
  const rowsP = [], rowsE = [];
  for (const o of OBS) {
    for (const tf of Object.keys(o.panel || {})) {
      const S = getSeries(o.sym, tf);
      rowsP.push({ sym: o.sym, tf, his: o.panel[tf], S, a: S.lastClosed(o.t) });
    }
    for (const e of o.eng || []) {
      const S = getSeries(o.sym, e.tf);
      rowsE.push({ sym: o.sym, tf: e.tf, his: e.v, S, a: S.lastClosed(o.t) });
    }
  }
  const legAt = (r, fam, p) => {
    if (fam === 'sma') return r.S.smaLegAt(p, r.a);
    const arr = r.S.smoothSeriesAny(p, fam);
    return arr && !Number.isNaN(arr[r.a]) ? arr[r.a] : null;
  };
  const search = (rows, label, minK) => {
    console.log(`  -- ${label} (periods 1..400)`);
    for (const fam of ['sma', 'wil', 'ema']) {
      const scored = [];
      for (let p = 1; p <= 400; p++) {
        const es = [];
        for (const r of rows) {
          const v = legAt(r, fam, p); if (v === null || v <= 0) continue;
          es.push(Math.abs(v / r.S.pip - r.his) / r.his);
        }
        if (es.length >= minK) scored.push({ p, e: es.reduce((a, b) => a + b, 0) / es.length, n: es.length });
      }
      scored.sort((a, b) => a.e - b.e);
      console.log(`    ${fam}: ` + scored.slice(0, 6).map((s) => `n=${s.p} ${(s.e * 100).toFixed(1)}%(k=${s.n})`).join('  '));
    }
  };
  search(rowsP, 'panel pooled (all TF)', 20);
  for (const tf of ['M1', 'M5', 'M15', 'H1', 'H4', 'D1', 'W1', 'MN']) {
    const sub = rowsP.filter((r) => r.tf === tf);
    if (sub.length >= 2) search(sub, `panel ${tf}`, 2);
  }
  search(rowsE, 'eng-source pooled (all TF)', 12);
  for (const tf of ['M5', 'M15', 'H1', 'H4', 'D1', 'W1', 'MN']) {
    const sub = rowsE.filter((r) => r.tf === tf);
    if (sub.length >= 2) search(sub, `eng ${tf}`, 2);
  }
}

// ---- best anchor in ±72h (timing-error absorber; NOT pooled evidence)--------
console.log('\n=== BEST ANCHOR ±72h vs panel (absorbs screenshot clock error) ===');
for (const o of OBS) {
  for (const tf of Object.keys(o.panel || {})) {
    const S = getSeries(o.sym, tf); const his = o.panel[tf]; const a0 = S.lastClosed(o.t);
    const win = [];
    for (const k of ['smaQ', 'wil', 'ema', 'geom']) {
      let best = null;
      const span = Math.max(2, Math.floor(72 * 60 / MIN[tf]));
      for (let a = Math.max(0, a0 - span); a <= Math.min(S.n - 1, a0 + span); a++) {
        const v = S.at(S.compArr[k], a); if (v === null) continue;
        const e = Math.abs(v / S.pip - his) / his;
        if (!best || e < best.e) best = { e, off: (S.time[a] - o.t) / 3600 };
      }
      if (best) win.push(`${k}=${(best.e * 100).toFixed(1)}%@${best.off >= 0 ? '+' : ''}${best.off.toFixed(0)}h`);
    }
    console.log(`  ${o.id} ${tf.padEnd(3)} his=${his}  ` + win.join('  '));
  }
}
console.log('\ndone. (anchored numbers are the evidence; ±72h column only bounds clock error)');
