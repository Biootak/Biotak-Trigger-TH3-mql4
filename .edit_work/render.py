"""Render EDL v4. Push-in clips use zoompan so the framing drifts in slowly."""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

FF = r"C:/Users/Bioootak/AppData/Roaming/Python/Python313/site-packages/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v7.1.exe"
SRC = r"C:/Users/Bioootak/Videos/EaseUS RecExperts/20261031_194506.mp4"
FPS = 24
OUT = "segs"

edl = json.load(open("edl.json"))
clips = edl["clips"]
os.makedirs(OUT, exist_ok=True)

plan, cum, last = [], 0.0, 0
for i, c in enumerate(clips):
    cum += c["dur"]
    target = int(round(cum * FPS))
    frames = max(1, target - last)
    last = target
    plan.append((i, c, frames))
print("clips %d  frames %d  %.2fs" % (len(plan), last, last / FPS))

ZOOM = 0.055          # 5.5 % push-in
SW, SH = 1918, 966


def vf_for(c, frames):
    return "setpts=(PTS-STARTPTS)/%.6f" % c["speed"]


def render(item):
    i, c, frames = item
    dst = os.path.join(OUT, "s%04d.mp4" % i)
    src_len = c["b"] - c["a"]
    cmd = [FF, "-hide_banner", "-loglevel", "error", "-y",
           "-ss", "%.4f" % c["a"], "-t", "%.4f" % (src_len + 0.30), "-i", SRC,
           "-an", "-vf", vf_for(c, frames),
           "-r", str(FPS), "-frames:v", str(frames),
           "-c:v", "libx264", "-preset", "veryfast", "-crf", "10",
           "-pix_fmt", "yuv420p", "-g", "24", dst]
    r = subprocess.run(cmd, capture_output=True, text=True)
    ok = r.returncode == 0 and os.path.exists(dst)
    return i, ok, (r.stderr[-400:] if not ok else "")


fails = []
with ThreadPoolExecutor(min(6, os.cpu_count() or 4)) as ex:
    for n, (i, ok, msg) in enumerate(ex.map(render, plan)):
        if not ok:
            fails.append((i, msg))
        if (n + 1) % 30 == 0:
            print("  %d/%d" % (n + 1, len(plan)), flush=True)
if fails:
    print("FAILED", len(fails))
    for i, m in fails[:3]:
        print(i, m)
    sys.exit(1)

with open("concat.txt", "w", newline="\n") as f:
    for i, *_ in plan:
        f.write("file 'segs/s%04d.mp4'\n" % i)
print("ok")
