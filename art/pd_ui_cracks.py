"""Death-screen glass cracks as four edge sprites (Roblox Build Conventions 2026-12-01: a crack is a picture, not 500 Frames).
Same look as the old DeathScreen.placeCracks: sixteen jagged cracks, four from each edge, chains of chunky square shards on a
2 px grid, white-hot cores in crimson rims, thin pink side branches. One transparent 1024 x 576 image per edge, so the game
reveals each from its edge inward with a UIGradient.
    python art/pd_ui_cracks.py      -> art/ui_v2/crack_left.png, crack_right.png, crack_top.png, crack_bottom.png"""
import math, os, random
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "ui_v2")
W, H, X = 1024, 576, 2  # drawn at 2x, downsampled with NEAREST to keep hard pixel steps
CORE, BRANCH, RIM = (255, 238, 244, 255), (255, 186, 206, 255), (200, 22, 70, 255)


def cracks(side, rnd):
    segs = []
    for e in range(4):
        t = rnd.uniform(0.08, 0.92) if side in ("left", "right") else rnd.uniform(0.06, 0.94)
        p = {"left": (0, t), "right": (1, t), "top": (t, 0), "bottom": (t, 1)}[side]
        d = (0.5 - p[0], 0.5 - p[1]); m = math.hypot(*d); d = (d[0] / m, d[1] / m)
        steps = rnd.randint(4, 6)
        for k in range(1, steps + 1):
            ang = math.atan2(d[1], d[0]) + rnd.uniform(-0.65, 0.65)
            ln = rnd.uniform(0.025, 0.05)
            q = (p[0] + math.cos(ang) * ln * H / W * 1.6, p[1] + math.sin(ang) * ln * 1.6)
            segs.append((p, q, max(2, 5.5 - k * 0.7), False))
            if k in (2, 3) and rnd.random() < 0.7:
                b0, ba = q, ang + rnd.choice((-1, 1)) * rnd.uniform(0.8, 1.3)
                for _ in range(2):
                    bl = rnd.uniform(0.018, 0.032)
                    b1 = (b0[0] + math.cos(ba) * bl * H / W * 1.6, b0[1] + math.sin(ba) * bl * 1.6)
                    segs.append((b0, b1, 1.6, True))
                    b0, ba = b1, ba + rnd.uniform(-0.5, 0.5)
            p = q
    return segs


def draw(side, seed):
    img = Image.new("RGBA", (W * X, H * X), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    for a, b, w, branch in cracks(side, random.Random(seed)):
        px = max(4, round(w * (1.4 if branch else 2))) * X * 0.62
        ax, ay, bx, by = a[0] * W * X, a[1] * H * X, b[0] * W * X, b[1] * H * X
        n = max(1, math.ceil(math.hypot(bx - ax, by - ay) / (px * 0.85)))
        for i in range(n):
            t = (i + 0.5) / n
            cx = round((ax + (bx - ax) * t) / (2 * X)) * 2 * X; cy = round((ay + (by - ay) * t) / (2 * X)) * 2 * X
            r = px / 2
            d.rectangle((cx - r - 2 * X, cy - r - 2 * X, cx + r + 2 * X, cy + r + 2 * X), fill=RIM)
    for a, b, w, branch in cracks(side, random.Random(seed)):  # cores over every rim, so joints read as one line
        px = max(4, round(w * (1.4 if branch else 2))) * X * 0.62
        ax, ay, bx, by = a[0] * W * X, a[1] * H * X, b[0] * W * X, b[1] * H * X
        n = max(1, math.ceil(math.hypot(bx - ax, by - ay) / (px * 0.85)))
        for i in range(n):
            t = (i + 0.5) / n
            cx = round((ax + (bx - ax) * t) / (2 * X)) * 2 * X; cy = round((ay + (by - ay) * t) / (2 * X)) * 2 * X
            r = px / 2
            d.rectangle((cx - r, cy - r, cx + r, cy + r), fill=BRANCH if branch else CORE)
    img.resize((W, H), Image.NEAREST).save(os.path.join(OUT, f"crack_{side}.png"))


def glint(S=128):
    """The ore glint star (was 7 Frames an ore in PixelClient.starburst): a soft disc, four rays (the level one longest) and a
    diamond core, white so ImageColor3 tints it with the ore's colour. art/ui_v2/glint.png"""
    from PIL import ImageFilter
    X = 4; img = Image.new("RGBA", (S * X, S * X), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = S * X / 2
    disc = Image.new("L", img.size, 0); ImageDraw.Draw(disc).ellipse((c - S * X * 0.3, c - S * X * 0.3, c + S * X * 0.3, c + S * X * 0.3), fill=120)
    disc = disc.filter(ImageFilter.GaussianBlur(S * X * 0.08))
    img.paste((255, 255, 255, 255), (0, 0), disc)
    for w, h, a in ((0.5, 0.02, 0), (0.02, 0.33, 0), (0.17, 0.015, 45), (0.17, 0.015, -45)):
        ray = Image.new("L", img.size, 0); rd = ImageDraw.Draw(ray)
        rd.polygon([(c - w * S * X, c), (c, c - h * S * X), (c + w * S * X, c), (c, c + h * S * X)], fill=255)
        ray = ray.rotate(a, center=(c, c))
        img.paste((255, 255, 255, 255), (0, 0), ray)
    d = ImageDraw.Draw(img); k = S * X * 0.06
    d.polygon([(c, c - k), (c + k, c), (c, c + k), (c - k, c)], fill=(255, 255, 255, 255))
    img.resize((S, S), Image.LANCZOS).save(os.path.join(OUT, "glint.png"))


def starfield(W=1024, H=576):
    """The Soul Tree's full-viewport sky for a star's ignition: deep navy, a violet nebula band, three sizes of stars with a
    few four-point glints. art/ui_v2/starfield.png"""
    import random
    from PIL import ImageFilter
    rnd = random.Random(9)
    img = Image.new("RGBA", (W, H), (10, 10, 28, 255))
    neb = Image.new("RGBA", (W, H), (0, 0, 0, 0)); nd = ImageDraw.Draw(neb)
    for k in range(9):
        x, y, r = rnd.uniform(0, W), H * 0.5 + rnd.uniform(-90, 90) + (rnd.uniform(0, W) - W / 2) * 0.2, rnd.uniform(90, 200)
        nd.ellipse((x - r, y - r * 0.5, x + r, y + r * 0.5), fill=(rnd.randint(70, 120), 40, rnd.randint(120, 170), 70))
    img.alpha_composite(neb.filter(ImageFilter.GaussianBlur(60)))
    d = ImageDraw.Draw(img)
    for _ in range(420):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H); b = rnd.choice((120, 160, 200, 255)); s = rnd.choice((1, 1, 1, 2))
        d.rectangle((x, y, x + s, y + s), fill=(b, b, min(255, b + 30), 255))
    for _ in range(14):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H); r = rnd.uniform(5, 10)
        d.line((x - r, y, x + r, y), fill=(220, 230, 255, 255), width=1); d.line((x, y - r, x, y + r), fill=(220, 230, 255, 255), width=1)
        d.rectangle((x - 1, y - 1, x + 1, y + 1), fill=(255, 255, 255, 255))
    img.save(os.path.join(OUT, "starfield.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i, s in enumerate(("left", "right", "top", "bottom")):
        draw(s, 23 + i)
    glint()
    starfield()
    print("wrote 4 crack sprites to", OUT)
