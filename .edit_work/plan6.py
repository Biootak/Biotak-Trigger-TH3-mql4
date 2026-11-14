"""EDL v6 — final.

Two different "slow" moves, each used only where it actually reads:
  * dwell  (0.62x for 1.1 s) on a reveal -- the panel is on screen, the viewer
    gets time to see it. Static content, so this is a hold, not a freeze.
  * slow-mo (0.55x) on the 8 windows where the frames change smoothly
    (chart scroll / drag). Those are the only places slow motion is visible.

Everything else: real time on interaction, compressed on waiting.
All cuts land on a 16th note of the bed track.
"""
import numpy as np, json

d = np.genfromtxt("motion.csv", delimiter=",", names=True)
T, MAD, PCT = d["t"], d["mad"], d["pct"]
DUR = float(T[-1])

BPM = 136.0
GRID = 60.0 / BPM / 4.0
DWELL_LEN, DWELL_SPD = 1.10, 0.62
SLOW_SPD = 0.55
N_DWELL = 12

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

merged = []
for r in runs:
    if merged and (r[1] - r[0]) < 0.6:
        merged[-1][1] = r[1]
    elif merged and merged[-1][2] == r[2]:
        merged[-1][1] = r[1]
    else:
        merged.append(r)
runs = merged

def idle_speed(ln):
    if ln < 1.2:  return 1.6
    if ln < 2.5:  return 2.6
    if ln < 5.0:  return 4.0
    if ln < 9.0:  return 6.0
    if ln < 16.0: return 8.0
    return 11.0

raw = [[a, bb, (1.0 if is_busy else idle_speed(bb - a)),
        ("busy" if is_busy else "idle")] for a, bb, is_busy in runs]

# --- 1. carve out the windows with real continuous motion ----------------
smooth = [tuple(x[:2]) for x in json.load(open("slowcand.json"))]
def carve(clips, a0, a1, spd, kind):
    out = []
    for a, bb, sp, k in clips:
        if a1 <= a + 1e-6 or a0 >= bb - 1e-6 or bb - a < 0.2:
            out.append([a, bb, sp, k]); continue
        lo, hi = max(a, a0), min(bb, a1)
        if lo - a > 0.08: out.append([a, lo, sp, k])
        out.append([lo, hi, spd, kind])
        if bb - hi > 0.08: out.append([hi, bb, sp, k])
    return out

for a0, a1 in smooth:
    raw = carve(raw, a0, a1, SLOW_SPD, "slow")

# --- 2. dwell on the strongest reveals -----------------------------------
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
    if len(chosen) >= N_DWELL: break

dwelled = []
for a, bb, sp, k in raw:
    if k == "busy" and any(a - 0.03 <= c[1] <= a + 0.30 for c in chosen) and bb - a > 1.35:
        dwelled.append([a, a + DWELL_LEN, DWELL_SPD, "dwell"])
        dwelled.append([a + DWELL_LEN, bb, sp, k])
    else:
        dwelled.append([a, bb, sp, k])
raw = dwelled

# --- 3. quantise to the grid ---------------------------------------------
clips, pos = [], 0.0
for a, bb, spd, kind in raw:
    src = bb - a
    if src < 0.06: continue
    ideal = src / spd
    n = max(1, int(round((pos + ideal) / GRID) - round(pos / GRID)))
    dur = n * GRID
    clips.append({"a": round(a, 4), "b": round(bb, 4),
                  "speed": round(src / dur, 5), "kind": kind, "dur": round(dur, 4)})
    pos += dur

print("clips %d   %.1fs -> %.1fs (%.2f min)   %.2fx"
      % (len(clips), DUR, pos, pos / 60, DUR / pos))
for k in ("slow", "dwell", "busy", "idle"):
    c = [x for x in clips if x["kind"] == k]
    print("  %-6s %3d  src %6.1fs -> out %6.1fs" %
          (k, len(c), sum(x["b"] - x["a"] for x in c), sum(x["dur"] for x in c)))

json.dump({"clips": clips, "out_dur": pos, "src_dur": DUR, "bpm": BPM,
           "grid": GRID}, open("edl.json", "w"))
print("wrote edl.json")
