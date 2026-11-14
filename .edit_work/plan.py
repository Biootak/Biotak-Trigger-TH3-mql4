"""Build the edit decision list from the motion analysis.

Model: every output clip is (src_in, src_out, speed). Gaps between clips are cuts.
Nothing is deleted except genuinely frozen screen time, which is trimmed to a
head+tail so the viewer still registers what appeared.
"""
import numpy as np, json, sys

d = np.genfromtxt("motion.csv", delimiter=",", names=True)
T, MAD, PCT, LMAX = d["t"], d["mad"], d["pct"], d["lmax"]
DUR = float(T[-1])

# --- classify each sample -------------------------------------------------
cls = np.zeros(len(T), dtype=int)   # 0 frozen, 1 low, 2 mid, 3 high, 4 event
for i in range(len(T)):
    if MAD[i] < 0.030 and LMAX[i] < 7:
        cls[i] = 0
    elif MAD[i] < 0.10:
        cls[i] = 1
    elif MAD[i] < 0.40:
        cls[i] = 2
    else:
        cls[i] = 3
    if PCT[i] > 0.055:              # a real UI transition
        cls[i] = 4

# --- runs -----------------------------------------------------------------
runs = []
s = 0
for i in range(1, len(T) + 1):
    if i == len(T) or cls[i] != cls[s]:
        runs.append([float(T[s]), float(T[min(i, len(T) - 1)]), int(cls[s])])
        s = i

# merge runs shorter than MIN_RUN into the neighbour class
MIN_RUN = 0.9
changed = True
while changed:
    changed = False
    out = []
    for r in runs:
        if r[1] - r[0] < MIN_RUN and len(runs) > 1:
            changed = True
            if out:
                out[-1][1] = r[1]
            else:
                runs[1][0] = r[0]
            continue
        out.append(r)
    runs = out
    # drop empties / re-merge same class
    merged = []
    for r in runs:
        if r[1] - r[0] <= 1e-6:
            continue
        if merged and merged[-1][2] == r[2]:
            merged[-1][1] = r[1]
        else:
            merged.append(r)
    runs = merged

# --- turn runs into clips -------------------------------------------------
SPEED = {0: None, 1: 3.2, 2: 1.7, 3: 1.0, 4: 1.0}
FROZEN_KEEP_HEAD = 0.45
FROZEN_KEEP_TAIL = 0.70

clips = []
for a, b, c in runs:
    if c == 0:
        ln = b - a
        if ln <= FROZEN_KEEP_HEAD + FROZEN_KEEP_TAIL + 0.25:
            clips.append([a, b, 1.0, 0])          # too short to trim, keep whole
        else:
            clips.append([a, a + FROZEN_KEEP_HEAD, 1.0, 0])
            clips.append([b - FROZEN_KEEP_TAIL, b, 1.0, 0])
    else:
        clips.append([a, b, SPEED[c], c])

# --- slow motion on the biggest reveals -----------------------------------
# An "event" run gets its first 0.9s stretched to 0.55x
for cl in clips:
    if cl[3] == 4 and (cl[1] - cl[0]) >= 0.5:
        a, b = cl[0], cl[1]
        cut = min(a + 0.85, b - 0.25)
        if cut > a + 0.3:
            cl[0], cl[1], cl[2] = a, cut, 0.6
            clips.append([cut, b, 1.0, 4])
            clips[-1][3] = 4

# --- order + de-duplicate overlaps ---------------------------------------
clips.sort(key=lambda x: (x[0], x[1]))
fixed = []
for cl in clips:
    if fixed and cl[0] < fixed[-1][1] - 1e-4:
        cl[0] = fixed[-1][1]
        if cl[1] - cl[0] < 0.15:
            continue
    fixed.append(cl)
clips = [c for c in fixed if c[1] - c[0] > 0.12]

# --- stats ----------------------------------------------------------------
out_dur = sum((c[1] - c[0]) / c[2] for c in clips)
src_used = sum(c[1] - c[0] for c in clips)
print("runs          %d" % len(runs))
print("clips         %d" % len(clips))
print("source used   %.1fs of %.1fs  (cut %.1fs)" % (src_used, DUR, DUR - src_used))
print("output        %.1fs  (%.2f min)" % (out_dur, out_dur / 60))
for c, name in [(0, "frozen"), (1, "low"), (2, "mid"), (3, "high"), (4, "event")]:
    n = sum(1 for x in clips if x[3] == c)
    dd = sum((x[1] - x[0]) / x[2] for x in clips if x[3] == c)
    print("  %-7s %3d clips  %6.1fs out" % (name, n, dd))

json.dump({"clips": clips, "out_dur": out_dur}, open("edl.json", "w"))
print("wrote edl.json")
