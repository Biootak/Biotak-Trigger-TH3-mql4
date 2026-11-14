"""EDL v2 — event-driven.

busy  = the UI is actually changing (a real area of the frame moved)
idle  = cursor drift / waiting / reading

Rule: busy plays near real time, idle is compressed with a speed that grows
with the length of the wait (short pause stays natural, long wait flies by).
Nothing is deleted: every second of the source appears in the output.
"""
import numpy as np, json

d = np.genfromtxt("motion.csv", delimiter=",", names=True)
T, MAD, PCT, LMAX = d["t"], d["mad"], d["pct"], d["lmax"]
DUR = float(T[-1])
DT = 0.2

# --- busy signal, median-smoothed over 3 samples --------------------------
busy = (PCT > 0.0022) | (MAD > 0.55)
b = busy.astype(int)
sm = b.copy()
for i in range(1, len(b) - 1):
    sm[i] = 1 if b[i - 1] + b[i] + b[i + 1] >= 2 else 0
busy = sm.astype(bool)

# --- runs -----------------------------------------------------------------
runs = []
s = 0
for i in range(1, len(T) + 1):
    if i == len(T) or busy[i] != busy[s]:
        runs.append([float(T[s]), float(T[min(i, len(T) - 1)] + DT), bool(busy[s])])
        s = i
runs[0][0] = 0.0
runs[-1][1] = DUR

# absorb very short runs (< 0.6 s) into the previous run
out = []
for r in runs:
    if out and (r[1] - r[0]) < 0.6:
        out[-1][1] = r[1]
    elif out and out[-1][2] == r[2]:
        out[-1][1] = r[1]
    else:
        out.append(r)
runs = out

# --- speed assignment -----------------------------------------------------
def idle_speed(ln):
    if ln < 1.2:  return 1.6
    if ln < 2.5:  return 2.6
    if ln < 5.0:  return 4.0
    if ln < 9.0:  return 6.0
    if ln < 16.0: return 8.0
    return 11.0

clips = []
for a, b_, is_busy in runs:
    ln = b_ - a
    if is_busy:
        # slow motion on the heaviest UI transitions
        seg = PCT[(T >= a) & (T < b_)]
        peak = float(seg.max()) if len(seg) else 0.0
        if peak > 0.05 and ln > 0.8:
            cut = a + min(0.9, ln * 0.6)
            clips.append([a, cut, 0.62, "slow"])
            clips.append([cut, b_, 1.0, "busy"])
        else:
            clips.append([a, b_, 1.0, "busy"])
    else:
        clips.append([a, b_, idle_speed(ln), "idle"])

# --- stats ----------------------------------------------------------------
out_dur = sum((c[1] - c[0]) / c[2] for c in clips)
print("runs   %d   clips %d" % (len(runs), len(clips)))
print("source %.1fs -> output %.1fs (%.2f min), compression %.2fx"
      % (DUR, out_dur, out_dur / 60, DUR / out_dur))
for k in ("busy", "slow", "idle"):
    n = sum(1 for c in clips if c[3] == k)
    src = sum(c[1] - c[0] for c in clips if c[3] == k)
    o = sum((c[1] - c[0]) / c[2] for c in clips if c[3] == k)
    print("  %-5s %3d clips  src %6.1fs -> out %6.1fs" % (k, n, src, o))

json.dump({"clips": [[round(x[0], 3), round(x[1], 3), x[2], x[3]] for x in clips],
           "out_dur": out_dur, "src_dur": DUR}, open("edl.json", "w"))
print("wrote edl.json")
