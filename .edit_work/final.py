"""Assemble: concat -> crop taskbar, scale, letterbox, grade -> mux the bed track."""
import json, subprocess, re, sys

FF = r"C:/Users/Bioootak/AppData/Roaming/Python/Python313/site-packages/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v7.1.exe"
MUSIC = "music/Vibing Over Venus.mp3"
DUR = json.load(open("edl.json"))["out_dur"]
OUT = sys.argv[1] if len(sys.argv) > 1 else "TH3-edit-v2.mp4"
MUSIC_IN = 0.07                      # start on the first beat
A_LEN = DUR

print("duration %.2fs" % DUR)

# --- pass 1: measure loudness so the bed sits at a fixed level -------------
probe = [FF, "-hide_banner", "-nostats", "-ss", "%.2f" % MUSIC_IN,
         "-t", "%.2f" % A_LEN, "-i", MUSIC,
         "-af", "loudnorm=I=-14:TP=-2:LRA=9:print_format=json",
         "-f", "null", "-"]
p = subprocess.run(probe, capture_output=True, text=True)
m = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", p.stderr, re.S)
if not m:
    print(p.stderr[-800:]); sys.exit(1)
j = json.loads(m.group(0))
print("measured  I=%s  TP=%s  LRA=%s" % (j["input_i"], j["input_tp"], j["input_lra"]))

ln = ("loudnorm=I=-14:TP=-2:LRA=9:linear=true"
      ":measured_I=%s:measured_TP=%s:measured_LRA=%s:measured_thresh=%s"
      % (j["input_i"], j["input_tp"], j["input_lra"], j["input_thresh"]))

grade = ("crop=1918:936:0:0,scale=1920:937:flags=lanczos,"
         "pad=1920:1080:0:71:color=black,"
         "eq=contrast=1.04:saturation=1.05:brightness=-0.006,"
         "vignette=angle=PI/20,setsar=1,"
         "fade=t=in:st=0:d=0.6,"
         "fade=t=out:st=%.2f:d=0.8,format=yuv420p" % (DUR - 0.85))

audio = ("atrim=%.3f:%.3f,asetpts=N/SR/TB,"
         "afade=t=in:st=0:d=1.0,afade=t=out:st=%.2f:d=2.6,"
         "%s,aresample=48000" % (MUSIC_IN, MUSIC_IN + A_LEN, DUR - 2.7, ln))

cmd = [FF, "-hide_banner", "-loglevel", "error", "-y",
       "-f", "concat", "-safe", "0", "-i", "concat.txt",
       "-i", MUSIC,
       "-filter_complex",
       "[0:v]%s[v];[1:a]%s[a]" % (grade, audio),
       "-map", "[v]", "-map", "[a]",
       "-t", "%.3f" % DUR, "-r", "24",
       "-c:v", "libx264", "-preset", "slow", "-crf", "17",
       "-profile:v", "high", "-pix_fmt", "yuv420p",
       "-c:a", "aac", "-b:a", "256k", "-ar", "48000",
       "-movflags", "+faststart", OUT]
print("encoding...")
r = subprocess.run(cmd, capture_output=True, text=True)
if r.returncode != 0:
    print(r.stderr[-1500:]); sys.exit(1)
print("wrote", OUT)
