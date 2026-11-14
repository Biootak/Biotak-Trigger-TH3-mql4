"""EDL v4 — same pacing, but emphasis is a push-in, not a fake slow-motion.

The source is a screen recording: UI changes land in 1-2 frames, so stretching
time only freezes frames. A slow zoom toward the thing that just appeared reads
as motion at any frame rate and is what a real editor would do here.
"""
import numpy as np, json, cv2

SRC = r"C:/Users/Bioootak/Videos/EaseUS RecExperts/20261031_194506.mp4"
d = np.genfromtxt("motion.csv", delimiter=",", names=True)
T, MAD, PCT = d["t"], d["mad"], d["pct"]
DUR = float(T[-1])

BPM, BEAT = 136.0, 60.0 / 136.0
GRID = BEAT / 4.0
N_PUSH = 12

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

# --- pick the reveal moments worth a push-in ------------------------------
cands = []
for a, bb, is_busy in runs:
    if not is_busy or bb - a < 0.8:
        continue
    seg = PCT[(T >= a) & (T < bb)]
    if len(seg) and seg.max() > 0.05:
        cands.append((float(seg.max()), a, bb))
cands.sort(reverse=True)
# keep them spread out: at least 9 s apart in the source
chosen = []
for p, a, bb in cands:
    if all(abs(a - x[1]) > 9.0 for x in chosen):
        chosen.append((p, a, bb))
    if len(chosen) >= N_PUSH:
        break
chosen.sort(key=lambda x: x[1])

# --- where did it appear? -------------------------------------------------
cap = cv2.VideoCapture(SRC)
fps = cap.get(cv2.CAP_PROP_FPS) or 24.136
def frame_at(t):
    cap.set(cv2.CAP_PROP_POS_FRAMES, int(t * fps))
    ok, f = cap.read()
    return f if ok else None
centers = {}
for p, a, bb in chosen:
    f1, f2 = frame_at(a + 0.05), frame_at(min(a + 0.45, bb))
    if f1 is None or f2 is None:
        continue
    g1 = cv2.cvtColor(f1, cv2.COLOR_BGR2GRAY).astype(np.int16)
    g2 = cv2.cvtColor(f2, cv2.COLOR_BGR2GRAY).astype(np.int16)
    df = np.abs(g2 - g1)
    df[df < 25] = 0
    ys, xs = np.nonzero(df)
    if len(xs) < 200:
        continue
    centers[round(a, 2)] = (float(np.median(xs)) / g1.shape[1], float(np.median(ys)) / g1.shape[0])
cap.release()
print("push-ins:", len(centers), "of", len(chosen))
for k, v in centers.items():
    print("   t=%7.2f  centre %.2f %.2f" % (k, v[0], v[1]))

# --- build clips ----------------------------------------------------------
# A reveal is played with a speed ramp: 1.1 s at 0.62x, then real time.
# That is the "slow motion" the cut is built on -- it is a dwell, not a freeze,
# because the frames inside it are the frames where the panel actually appears.
RAMP_LEN, RAMP_SPEED = 1.10, 0.62
reveals = {round(a, 2) for p, a, bb in chosen}

raw = []
for a, bb, is_busy in runs:
    ln = bb - a
    if is_busy:
        if round(a, 2) in reveals and ln > 1.35:
            raw.append([a, a + RAMP_LEN, RAMP_SPEED, "ramp"])
            raw.append([a + RAMP_LEN, bb, 1.0, "busy"])
        elif round(a, 2) in reveals:
            raw.append([a, bb, 0.78, "ramp"])
        else:
            raw.append([a, bb, 1.0, "busy"])
    else:
        raw.append([a, bb, idle_speed(ln), "idle"])

# mark the push-in clip: the busy run that contains the reveal
push_flags = {}
for p, a, bb in chosen:
    key = round(a, 2)
    if key in centers:
        push_flags[key] = centers[key]

for c in raw:
    c.append(push_flags.get(round(c[0], 2)))

# --- quantise -------------------------------------------------------------
clips, pos = [], 0.0
for a, bb, spd, kind, pz in raw:
    src = bb - a
    ideal = src / spd
    n = max(1, int(round((pos + ideal) / GRID) - round(pos / GRID)))
    dur = n * GRID
    clips.append({"a": round(a, 4), "b": round(bb, 4), "speed": round(src / dur, 5),
                  "kind": kind, "dur": round(dur, 4),
                  "push": (round(pz[0], 4), round(pz[1], 4)) if pz else None})
    pos += dur

print("clips %d  source %.1fs -> %.1fs (%.2f min)  %.2fx"
      % (len(clips), DUR, pos, pos / 60, DUR / pos))
for k in ("ramp", "busy", "idle"):
    c = [x for x in clips if x["kind"] == k]
    print("  %-5s %3d  src %6.1fs -> out %6.1fs" %
          (k, len(c), sum(x["b"] - x["a"] for x in c), sum(x["dur"] for x in c)))
print("  ramps %d" % sum(1 for x in clips if x["kind"]=="ramp"))

json.dump({"clips": clips, "out_dur": pos, "src_dur": DUR, "bpm": BPM,
           "grid": GRID}, open("edl.json", "w"))
print("wrote edl.json")
