// trex_gbpusd_h1.js — the professor's GBPUSD H1 card (screenshot 2026-09-02
// 15:00, SD.TRex Th3) solved back to his ATR source, vs ours at the last
// closed H1 bar before that minute.
// His card: TRex 3.4  Trigger 9  Pricicle 17  Classic 41
//   Eng = TRex            -> 3.4
//   Eng = Pricicle / 5    -> 3.4
//   Eng = Classic / 12    -> 3.4166..
//   Eng = Trigger * 3 / 8 -> 3.375   (Trigger alone is the least precise)
//   ATR source = Eng * 4.266666
// Run: node tools/research/trex_gbpusd_h1.js
'use strict';
const fs = require('fs');
const path = require('path');
const HIST = String.raw`C:\Users\Bioootak\AppData\Roaming\MetaQuotes\Terminal\A1660DA4CB596E740BE3B3233E577E1B\history\AMarkets-Demo`;
const PERIODS = [5, 10, 21, 66, 132, 264];
const WEIGHTS = [1, 1, 2, 3, 5, 8];
const PIP = 0.0001;
const DIV = 4.266666;
const MOMENT = Date.UTC(2026, 8, 2, 15, 0) / 1000;   // the screenshot minute (terminal clock)

const cards = [['TRex', 3.4], ['Pricicle', 17], ['Classic', 41], ['Trigger', 9]];
const engOf = { TRex: (v) => v, Pricicle: (v) => v / 5, Classic: (v) => v / 12, Trigger: (v) => v * 3 / 8 };
console.log('his card -> Eng -> ATR source (pips):');
for (const [k, v] of cards) console.log(`  ${k.padEnd(8)} ${v}  ->  Eng ${engOf[k](v).toFixed(4)}  ->  ATR ${(engOf[k](v) * DIV).toFixed(2)}`);

const buf = fs.readFileSync(path.join(HIST, 'GBPUSD60.hst'));
const n = Math.floor((buf.length - 148) / 60);
const time = new Int32Array(n), hi = new Float64Array(n), lo = new Float64Array(n), cl = new Float64Array(n);
for (let i = 0; i < n; i++) {
  const o = i * 60 + 148;
  time[i] = buf.readUInt32LE(o); hi[i] = buf.readDoubleLE(o + 16);
  lo[i] = buf.readDoubleLE(o + 24); cl[i] = buf.readDoubleLE(o + 32);
}
console.log(`\nGBPUSD60.hst: n=${n} span ${new Date(time[0] * 1000).toISOString().slice(0, 16)} .. ${new Date(time[n - 1] * 1000).toISOString().slice(0, 16)}`);
if (MOMENT < time[0] || MOMENT > time[n - 1] + 3600) { console.log('moment not covered by this .hst'); process.exit(0); }
let a = -1;
for (let i = 0; i < n; i++) if (time[i] + 3600 <= MOMENT) a = i;
console.log(`anchor: last CLOSED H1 bar = ${new Date(time[a] * 1000).toISOString().slice(0, 16)} (shift 1 while the 15:00 bar forms)`);

const tr = new Float64Array(n), trQ = new Float64Array(n);
for (let i = 1; i < n; i++) {
  tr[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i - 1]), Math.abs(lo[i] - cl[i - 1]));
  trQ[i] = Math.max(hi[i] - lo[i], Math.abs(hi[i] - cl[i]), Math.abs(lo[i] - cl[i]));
}
const pref = new Float64Array(n + 1);
for (let i = 0; i < n; i++) pref[i + 1] = pref[i] + tr[i];
const smaLeg = (p) => (a - p + 1 >= 1 ? (pref[a + 1] - pref[a - p + 1]) / p : null);
const smaQLeg = (p) => { const v = smaLeg(p); return v === null ? null : v + (trQ[a] - tr[a]) / p; };
const smoothAt = (p, alpha) => {
  if (a < p) return null;
  let s = 0; for (let i = 1; i <= p; i++) s += tr[i];
  let v = s / p;
  for (let i = p + 1; i <= a; i++) v += alpha * (tr[i] - v);
  return v;
};
const blend = (legs) => {
  let s = 0, w = 0;
  legs.forEach((v, i) => { if (v !== null && v > 0) { s += v * WEIGHTS[i]; w += WEIGHTS[i]; } });
  return w ? s / w / PIP : null;
};
const ours = { smaQ: blend(PERIODS.map(smaQLeg)), sma: blend(PERIODS.map(smaLeg)),
  wil: blend(PERIODS.map((p) => smoothAt(p, 1 / p))), ema: blend(PERIODS.map((p) => smoothAt(p, 2 / (p + 1)))) };
const legs = PERIODS.map((p) => smaLeg(p) / PIP);
console.log('  legsSMA=' + legs.map((v) => (v === null ? '-' : v.toFixed(1))).join('/'));
const pct = (v, t) => (((v - t) / t) * 100).toFixed(1) + '%';
for (const tgt of [3.4 * DIV, (17 / 5) * DIV, (41 / 12) * DIV]) {
  console.log(`  target ${tgt.toFixed(2)} | smaQ ${ours.smaQ.toFixed(2)} (${pct(ours.smaQ, tgt)}) | sma ${ours.sma.toFixed(2)} (${pct(ours.sma, tgt)}) | wil ${ours.wil.toFixed(2)} (${pct(ours.wil, tgt)}) | ema ${ours.ema.toFixed(2)} (${pct(ours.ema, tgt)})`);
}
