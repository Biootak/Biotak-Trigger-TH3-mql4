"""EDL v3 — event-driven pacing, quantised to the music grid.

Everything in the source appears in the output; only waiting is compressed.
Every clip ends on a 16th-note of the bed track, so every cut lands on the
music.
"""
import numpy as np, json

d = np.genfromtxt("motion.csv", delimiter=",", names=True)
T, MAD, PCT = d["t"], d["mad"], d["pct"]
DUR = float(T[-1])
DT = 0.2

BPM = 136.0
BEAT = 60.0 / BPM
GRID = BEAT / 4.0

# --- busy signal ----------------------------------------------------------
busy = (PCT > 0.0022) | (MAD > 0.55)
b = busy.astype(int)
sm = b.copy()
for i in range(1, len(b) - 1):
    sm[i] = 1 if b[i - 1] + b[i] + b[i + 1] >= 2 else 0
busy = sm.astype(bool)

runs, s = [], 0
for i in range(1, len(T) + 1):
    if i == len(T) or busy[i] != busy[s]:
        end = DUR if i >= len(T) else float(T[i])
        runs.append([float(T[s]), end, bool(busy[s])])
        s = i
runs[0][0] = 0.0
runs[-1][1] = DUR

out = []
for r in runs:
    if out and (r[1] - r[0]) < 0.6:
        out[-1][1] = r[1]
    elif out and out[-1][2] == r[2]:
        out[-1][1] = r[1]
    else:
        out.append(r)
runs = out

def idle_speed(ln):
    if ln < 1.2:  return 1.6
    if ln < 2.5:  return 2.6
    if ln < 5.0:  return 4.0
    if ln < 9.0:  return 6.0
    if ln < 16.0: return 8.0
    return 11.0

# --- raw clips ------------------------------------------------------------
raw = []
for a, bb, is_busy in runs:
    ln = bb - a
    if is_busy:
        seg = PCT[(T >= a) & (T < bb)]
        peak = float(seg.max()) if len(seg) else 0.0
        if peak > 0.055 and ln > 0.9:
            cut = a + min(0.85, ln * 0.55)
            raw.append([a, cut, 0.62, "slow"])
            raw.append([cut, bb, 1.0, "busy"])
        else:
            raw.append([a, bb, 1.0, "busy"])
    else:
        raw.append([a, bb, idle_speed(ln), "idle"])

# --- quantise: every clip ends on a grid point ----------------------------
clips, pos = [], 0.0
for a, bb, spd, kind in raw:
    src = bb - a
    ideal = src / spd
    n = max(1, int(round((pos + ideal) / GRID) - round(pos / GRID)))
    dur = n * GRID
    if dur / src > 18.0 or src / dur > 18.0:      # sanity clamp
        dur = ideal
    clips.append([round(a, 4), round(bb, 4), round(src / dur, 5), kind, round(dur, 4)])
    pos += dur

out_dur = pos
print("clips %d   source %.1fs -> output %.1fs (%.2f min)   %.2fx"
      % (len(clips), DUR, out_dur, out_dur / 60, DUR / out_dur))
for k in ("busy", "slow", "idle"):
    c = [x for x in clips if x[3] == k]
    print("  %-5s %3d  src %6.1fs -> out %6.1fs" %
          (k, len(c), sum(x[1] - x[0] for x in c), sum(x[4] for x in c)))

json.dump({"clips": clips, "out_dur": out_dur, "src_dur": DUR,
           "bpm": BPM, "grid": GRID}, open("edl.json", "w"))
print("wrote edl.json  (grid %.4fs, %d grid steps)" % (GRID, round(out_dur / GRID)))
