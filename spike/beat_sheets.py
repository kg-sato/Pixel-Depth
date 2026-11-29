"""Contact sheets from a recording's own frames, one per beat of its log (the "  123 s  what" lines a tour prints), so each item
is seen in the real window capture (MCP stills draw the look-around panels blank). Crops the Studio chrome to the game view and
labels each cell with its time and beat.
    Hunyuan3D/.venv/Scripts/python.exe -I spike/beat_sheets.py <video.mp4> <log> <out prefix> [offset s=3] [per sheet=12]
writes <out prefix>_beats_<n>.jpg (3 across, 960 px cells)."""
import re, subprocess, sys, tempfile, os
from PIL import Image, ImageDraw, ImageFont
video, log, out = sys.argv[1], sys.argv[2], sys.argv[3]
off = float(sys.argv[4]) if len(sys.argv) > 4 else 3.0
per = int(sys.argv[5]) if len(sys.argv) > 5 else 12
beats = [(float(m.group(1)), m.group(2).strip()) for m in (re.match(r"^\s*(\d+) s  (.+)$", l) for l in open(log, encoding="utf-8", errors="replace")) if m]
assert beats, "no beat lines in the log"
tmp = tempfile.mkdtemp()
cells = []
for i, (t, what) in enumerate(beats):
    f = os.path.join(tmp, f"b{i:03d}.png")
    subprocess.run(["ffmpeg", "-v", "error", "-ss", str(t + off), "-i", video, "-frames:v", "1", "-y", f])
    if os.path.exists(f): cells.append((f, t, what))
W, H = 960, 372
try: font = ImageFont.truetype("arialbd.ttf", 22)
except OSError: font = ImageFont.load_default()
for k in range(0, len(cells), per):
    g = cells[k:k + per]
    s = Image.new("RGB", (W * 3, (H + 34) * ((len(g) + 2) // 3)), (16, 12, 24))
    for j, (f, t, what) in enumerate(g):
        im = Image.open(f).convert("RGB")
        w, h = im.size
        im = im.crop((10, int(h * 0.22), w - 10, int(h * 0.925)))  # the game view inside Studio's chrome
        x, y = (j % 3) * W, (j // 3) * (H + 34)
        s.paste(im.resize((W, H)), (x, y + 34))
        ImageDraw.Draw(s).text((x + 8, y + 6), f"{t + off:4.0f} s  {what}"[:78], fill=(255, 230, 160), font=font)
    p = f"{out}_beats_{k // per + 1}.jpg"
    s.save(p, quality=90); print("wrote", p)
