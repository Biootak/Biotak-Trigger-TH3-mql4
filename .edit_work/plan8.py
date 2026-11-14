"""EDL v8 — the idle split is the whole point.

v7 still looked frozen in places because "idle" lumped two different things
together:
  * the cursor travelling to the next control  -> worth seeing, it IS the flow
  * the screen sitting still while he reads    -> this is what reads as "stuck"

So an idle run is split on `mad` (is anything moving at all):
  moving  -> 1.6x .. 2.6x, the travel reads as travel
  still   -> 0.45 s and gone. No frozen screen anywhere in the cut.

Everything else as v7: real time on interaction, hard cuts through dead air,
1.6 s dwell + a 1.00 -> 1.22 push-in on the reveals, real slow motion on the
8 windows that actually move.
"""
import numpy as np, json

d = np.genfromtxt("motion.csv", delimiter=",", names=True)
T, MAD, PCT = d["t"], d["mad"], d["pct"]
DUR = float(T[-1])
DT = 0.2

BPM = 92.3
GRID = 60.0 / BPM / 4.0
DWELL_LEN, DWELL_SPD = 1.60, 0.62
SLOW_SPD = 0.55
N_ZOOM, ZOOM_END = 14, 1.16
STILL = 0.020          # mad below this = nothing is moving
KEEP_STILL = 0.45

busy = (PCT > 0.0022) | (MAD > 0.55)
b = busy.astype(int)
sm = b.copy()
for i in range(1, len(b) - 1):
    sm[i] = 1 if b[i - 1] + b[i] + b[i + 1] >= 2 else 0
busy = sm.astype(bool)
moving = (MAD >= STILL).astype(int)
_m = moving.copy()
for i in range(2, len(moving) - 2):
    _m[i] = 1 if moving[i - 2:i + 3].sum() >= 3 else 0
moving = _m.astype(bool)

def runs_of(mask, lo, hi):
    """runs of `mask` restricted to samples inside [lo,hi), as time ranges"""
    idx = np.where((T >= lo) & (T < hi))[0]
    if len(idx) == 0:
        return [(lo, hi, False)]
    out, s = [], None
    for k in idx:
        v = mask[k]
        if s is None:
            s = (T[k], v)
        elif v != s[1]:
            out.append((s[0], T[k], s[1])); s = (T[k], v)
    if s:
        out.append((s[0], hi, s[1]))
    return out

runs, s = [], 0
for i in range(1, len(T) + 1):
    if i == len(T) or busy[i] != busy[s]:
        end = DUR if i >= len(T) else float(T[i])
        runs.append([float(T[s]), end, bool(busy[s])])
        s = i
runs[0][0] = 0.0
runs[-1][1] = DUR

merged = []
for r in runs:
    if merged and (r[1] - r[0]) < 0.6:
        merged[-1][1] = r[1]
    elif merged and merged[-1][2] == r[2]:
        merged[-1][1] = r[1]
    else:
        merged.append(r)
runs = merged

raw = []
for a, bb, is_busy in runs:
    if is_busy:
        raw.append([a, bb, 1.0, "busy", None])
        continue
    m = (T >= a) & (T < bb)
    frac = float(moving[m].mean()) if m.any() else 0.0
    ln = bb - a
    if frac > 0.45:                      # the cursor is travelling: show it
        spd = 1.7 if ln < 3.0 else (1.9 if ln < 8.0 else 2.1)
        raw.append([a, bb, spd, "idle", None])
    elif ln > 7.0:                       # a long dead stare: cut it out
        raw.append([a, a + 1.0, 1.0, "idle", None])
    elif ln > 2.5:                       # a pause: still there, just quicker
        raw.append([a, bb, 2.4, "idle", None])
    else:
        raw.append([a, bb, 1.5, "idle", None])

# --- real slow motion where the frames move smoothly ---------------------
smooth = [tuple(x[:2]) for x in json.load(open("slowcand.json"))]
def carve(clips, a0, a1, spd, kind):
    out = []
    for a, bb, sp, k, z in clips:
        if a1 <= a + 1e-6 or a0 >= bb - 1e-6 or bb - a < 0.2:
            out.append([a, bb, sp, k, z]); continue
        lo, hi = max(a, a0), min(bb, a1)
        if lo - a > 0.08: out.append([a, lo, sp, k, None])
        out.append([lo, hi, spd, kind, None])
        if bb - hi > 0.08: out.append([hi, bb, sp, k, None])
    return out

for a0, a1 in smooth:
    raw = carve(raw, a0, a1, SLOW_SPD, "slow")

# --- dwell + push-in on the strongest reveals ----------------------------
cands = []
for a, bb, is_busy in runs:
    if not is_busy or bb - a < 0.8: continue
    seg = PCT[(T >= a) & (T < bb)]
    if len(seg) and seg.max() > 0.05:
        cands.append((float(seg.max()), a, bb))
cands.sort(reverse=True)
chosen = []
for p, a, bb in cands:
    if all(abs(a - x[1]) > 9.0 for x in chosen):
        chosen.append((p, a, bb))
    if len(chosen) >= N_ZOOM: break

import cv2
_cap = cv2.VideoCapture(r"C:/Users/Bioootak/Videos/EaseUS RecExperts/20261031_194506.mp4")
_fps = _cap.get(cv2.CAP_PROP_FPS) or 24.136
def _frame(t):
    _cap.set(cv2.CAP_PROP_POS_FRAMES, int(t * _fps))
    ok, f = _cap.read()
    return f if ok else None
cent = {}
for p, ca, cb in chosen:
    f1, f2 = _frame(ca + 0.05), _frame(min(ca + 0.45, cb))
    if f1 is None or f2 is None: continue
    g1 = cv2.cvtColor(f1, cv2.COLOR_BGR2GRAY).astype(np.int16)
    g2 = cv2.cvtColor(f2, cv2.COLOR_BGR2GRAY).astype(np.int16)
    df = np.abs(g2 - g1); df[df < 25] = 0
    ys, xs = np.nonzero(df)
    if len(xs) < 200: continue
    cent[str(round(ca, 2))] = [round(float(np.median(xs)) / g1.shape[1], 4),
                               round(float(np.median(ys)) / g1.shape[0], 4)]
_cap.release()

out = []
for a, bb, sp, k, z in raw:
    hit = None
    for p, ca, cb in chosen:
        if a - 0.03 <= ca <= a + 0.30 and str(round(ca, 2)) in cent:
            hit = cent[str(round(ca, 2))]; break
    if k == "busy" and hit and bb - a > 1.9:
        out.append([a, a + DWELL_LEN, DWELL_SPD, "dwell", hit])
        out.append([a + DWELL_LEN, bb, sp, k, hit])
    elif k == "busy" and hit:
        out.append([a, bb, 0.85, "dwell", hit])
    else:
        out.append([a, bb, sp, k, None])
raw = out

# --- quantise ------------------------------------------------------------
clips, pos = [], 0.0
for a, bb, spd, kind, z in raw:
    src = bb - a
    if src < 0.06: continue
    ideal = src / spd
    n = max(1, int(round((pos + ideal) / GRID) - round(pos / GRID)))
    dur = n * GRID
    clips.append({"a": round(a, 4), "b": round(bb, 4),
                  "speed": round(src / dur, 5), "kind": kind, "dur": round(dur, 4),
                  "z": z})
    pos += dur

by_run = {}
for i, c in enumerate(clips):
    if c["z"]:
        by_run.setdefault(tuple(c["z"]), []).append(i)
for _, idxs in by_run.items():
    total = sum(clips[i]["dur"] for i in idxs)
    acc = 0.0
    for i in idxs:
        c = clips[i]
        z0 = 1.0 + (ZOOM_END - 1.0) * (acc / total)
        acc += c["dur"]
        c["z"] = [round(z0, 4), round(1.0 + (ZOOM_END - 1.0) * (acc / total), 4),
                  c["z"][0], c["z"][1]]

print("clips %d   %.1fs -> %.1fs (%.2f min)   %.2fx"
      % (len(clips), DUR, pos, pos / 60, DUR / pos))
for k in ("slow", "dwell", "busy", "idle"):
    c = [x for x in clips if x["kind"] == k]
    print("  %-6s %3d  src %6.1fs -> out %6.1fs" %
          (k, len(c), sum(x["b"] - x["a"] for x in c), sum(x["dur"] for x in c)))
print("  zoomed %d   source used %.1fs (cut %.1fs)"
      % (sum(1 for x in clips if x["z"]),
         sum(x["b"] - x["a"] for x in clips), DUR - sum(x["b"] - x["a"] for x in clips)))

json.dump({"clips": clips, "out_dur": pos, "src_dur": DUR, "bpm": BPM,
           "grid": GRID}, open("edl.json", "w"))
print("wrote edl.json")
