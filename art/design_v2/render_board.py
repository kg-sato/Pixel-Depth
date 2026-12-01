"""Render a design_v2 board (stacked 1914 x 741 frames) to PNGs with headless Edge.
    python art/design_v2/render_board.py ui_v2_board      -> art/design_v2/renders/ui_v2_board_<n>.png and _full.png"""
import os, subprocess, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
W, H = 1914, 741


def main(name, frames=4):
    src = os.path.join(HERE, name + ".html"); out = os.path.join(HERE, "renders"); os.makedirs(out, exist_ok=True)
    full = os.path.join(out, name + "_full.png")
    subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files",
                    "--virtual-time-budget=8000", f"--window-size={W},{H * frames}", f"--screenshot={full}",
                    "file:///" + src.replace("\\", "/")], check=True, timeout=120, capture_output=True)
    im = Image.open(full)
    for i in range(frames):
        im.crop((0, i * H, W, (i + 1) * H)).save(os.path.join(out, f"{name}_{i + 1}.png"))
    print("wrote", frames, "frames to", out)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 4)
