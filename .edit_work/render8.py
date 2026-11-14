"""Render EDL v8. Clips carrying a "z" get a zoompan push-in."""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

FF = r"C:/Users/Bioootak/AppData/Roaming/Python/Python313/site-packages/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v7.1.exe"
SRC = r"C:/Users/Bioootak/Videos/EaseUS RecExperts/20261031_194506.mp4"
FPS = 24
OUT = "segs"
SW, SH = 1918, 966

edl = json.load(open("edl.json"))
clips = edl["clips"]
os.makedirs(OUT, exist_ok=True)

plan, cum, last = [], 0.0, 0
for i, c in enumerate(clips):
    cum += c["dur"]
    t = int(round(cum * FPS))
    plan.append((i, c, max(1, t - last)))
    last = t
print("clips %d  frames %d  %.2fs" % (len(plan), last, last / FPS))


def vf_for(c, frames):
    base = "setpts=(PTS-STARTPTS)/%.6f" % c["speed"]
    z = c.get("z")
    if not z:
        return base
    z0, z1, cx, cy = z
    expr_z = "%.4f+%.4f*on/%d" % (z0, z1 - z0, max(1, frames - 1))
    # never cut the price scale (x>1852) or the radial menu (x<195)
    x = "max(195,min(1852-iw/zoom,%.1f-iw/zoom/2))" % (cx * SW)
    y = "max(0,min(ih-ih/zoom,%.1f-ih/zoom/2))" % (cy * SH)
    return (base + ",fps=%d,zoompan=" % FPS + "z='%s':x='%s':y='%s':d=1:s=%dx%d:fps=%d"
            % (expr_z, x, y, SW, SH, FPS))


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
    return i, r.returncode == 0 and os.path.exists(dst), r.stderr[-400:]


fails = []
with ThreadPoolExecutor(min(6, os.cpu_count() or 4)) as ex:
    for n, (i, ok, msg) in enumerate(ex.map(render, plan)):
        if not ok:
            fails.append((i, msg))
        if (n + 1) % 30 == 0:
            print("  %d/%d" % (n + 1, len(plan)), flush=True)
if fails:
    print("FAILED", len(fails))
    for i, m in fails[:2]:
        print(i, m)
    sys.exit(1)
with open("concat.txt", "w", newline="\n") as f:
    for i, *_ in plan:
        f.write("file 'segs/s%04d.mp4'\n" % i)
print("ok")
