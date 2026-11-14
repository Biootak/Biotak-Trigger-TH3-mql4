import cv2, numpy as np, json, sys

SRC = r"C:/Users/Bioootak/Videos/EaseUS RecExperts/20261031_194506.mp4"
FPS = 5.0
W = 480

cap = cv2.VideoCapture(SRC)
src_fps = cap.get(cv2.CAP_PROP_FPS) or 24.14
total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
print("src_fps", src_fps, "frames", total, "dur", total/src_fps, flush=True)

step = src_fps / FPS
rows = []
prev = None
idx = 0
next_t = 0.0
i = 0
while True:
    ok, frame = cap.read()
    if not ok:
        break
    t = i / src_fps
    i += 1
    if t + 1e-9 < next_t:
        continue
    next_t += 1.0 / FPS
    h = int(round(W * frame.shape[0] / frame.shape[1]))
    g = cv2.cvtColor(cv2.resize(frame, (W, h), interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2GRAY)
    g = g.astype(np.int16)
    if prev is not None:
        d = np.abs(g - prev)
        mad = float(d.mean())
        pct = float((d > 10).mean())
        # local block max (16x16)
        bh, bw = h // 16, W // 16
        blk = d[:bh*16, :bw*16].reshape(bh, 16, bw, 16).mean(axis=(1, 3))
        lmax = float(blk.max())
        rows.append((round(t, 3), round(mad, 4), round(pct, 5), round(lmax, 3)))
    prev = g
cap.release()

with open("motion.csv", "w") as f:
    f.write("t,mad,pct,lmax\n")
    for r in rows:
        f.write("%.3f,%.4f,%.5f,%.3f\n" % r)
print("rows", len(rows), flush=True)
