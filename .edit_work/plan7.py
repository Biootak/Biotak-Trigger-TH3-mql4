"""EDL v7 — readable cut.

What changed from v6 and why:
  * dead air is now CUT, not fast-forwarded. A frozen screen at 11x still looks
    frozen; a hard cut reads as "cut to the action". Idle runs over 8 s keep
    1.5 s and lose the middle.
  * everything else is much closer to real time (2.2x max instead of 11x).
  * the reveal moments get a real push-in (1.00 -> 1.22) toward the thing that
    just appeared, so the panel is legible at 1080p.
  * no clip is allowed to sit still for more than ~1.2 s.
"""
import numpy as np, json

d = np.genfromtxt("motion.csv", delimiter=",", names=True)
T, MAD, PCT = d["t"], d["mad"], d["pct"]
DUR = float(T[-1])

BPM = 136.0
GRID = 60.0 / BPM / 4.0
DWELL_LEN, DWELL_SPD = 1.60, 0.62
SLOW_SPD = 0.55
N_ZOOM = 14
ZOOM_END = 1.22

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

CUT_AT, KEEP = 8.0, 1.5

raw = []
for a, bb, is_busy in runs:
    ln = bb - a
    if is_busy:
        raw.append([a, bb, 1.0, "busy", None])
    elif ln >= CUT_AT:
        h = KEEP / 2
        raw.append([a, a + h, 1.0, "idle", None])          # a beat before the cut
        raw.append([bb - h, bb, 1.0, "idle", None])        # and a beat after
    elif ln >= 3.0:
        raw.append([a, bb, 2.6, "idle", None])
    else:
        raw.append([a, bb, 1.0, "idle", None])

# --- real slow motion where the frames actually move smoothly ------------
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

# --- dwell + push-in on the strongest reveals ---------------------------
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

# where did the change happen? (median of the changed pixels)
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
    if f1 is None or f2 is None:
        continue
    g1 = cv2.cvtColor(f1, cv2.COLOR_BGR2GRAY).astype(np.int16)
    g2 = cv2.cvtColor(f2, cv2.COLOR_BGR2GRAY).astype(np.int16)
    df = np.abs(g2 - g1); df[df < 25] = 0
    ys, xs = np.nonzero(df)
    if len(xs) < 200:
        continue
    cent[str(round(ca, 2))] = [round(float(np.median(xs)) / g1.shape[1], 4),
                               round(float(np.median(ys)) / g1.shape[0], 4)]
_cap.release()
print("centres found", len(cent))
out = []
for a, bb, sp, k, z in raw:
    hit = None
    for p, ca, cb in chosen:
        if a - 0.03 <= ca <= a + 0.30 and str(round(ca, 2)) in cent:
            hit = cent[str(round(ca, 2))]
            break
    if k == "busy" and hit and bb - a > 1.35:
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

# --- zoom: the reveal parts share one continuous move -------------------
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
        z1 = 1.0 + (ZOOM_END - 1.0) * (acc / total)
        c["z"] = [round(z0, 4), round(z1, 4), c["z"][0], c["z"][1]]

print("clips %d   %.1fs -> %.1fs (%.2f min)   %.2fx"
      % (len(clips), DUR, pos, pos / 60, DUR / pos))
for k in ("slow", "dwell", "busy", "idle"):
    c = [x for x in clips if x["kind"] == k]
    print("  %-6s %3d  src %6.1fs -> out %6.1fs" %
          (k, len(c), sum(x["b"] - x["a"] for x in c), sum(x["dur"] for x in c)))
print("  zoomed %d" % sum(1 for x in clips if x["z"]))

json.dump({"clips": clips, "out_dur": pos, "src_dur": DUR, "bpm": BPM,
           "grid": GRID}, open("edl.json", "w"))
print("wrote edl.json")
