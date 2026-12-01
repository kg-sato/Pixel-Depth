"""Phase 2 loading diorama layers (Master Design Overhaul v2, 2026-12-01; reference Delve_title.jpg): a hollow-mountain cross
section drawn as stacked image layers, so the Roblox loading screen is a handful of ImageLabels, not hundreds of Frames
(Roblox Build Conventions 2026-12-01). Chunky pixel steps on an 8 px grid at 1024 x 576.
    ld_back.png      the cavern: dark back wall, stepped side ledges, stalactites along the top
    ld_roots.png     World Tree roots arching across the top (transparent)
    ld_strata.png    the 4-band ground (1024 x 200): timber rail bed, soil with fossils and lost pick heads, the crystal seam, the
                     molten glow along the bottom
    ld_crystal_mint.png / _cyan.png / _amethyst.png   crystal clusters for the ledges (96 px)
    ld_cart.png      the ore cart heaped with glowing ore (192 x 144)
    ld_chain.png     a lantern chain link strip (16 x 128, tiles vertically)
    python art/pd_loading.py     -> art/loading/*.png"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "loading")
W, H, G = 1024, 576, 8


def hx(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def snap(v): return int(v // G * G)


def back():
    img = Image.new("RGBA", (W, H), hx("#1a1412") + (255,)); d = ImageDraw.Draw(img); rnd = random.Random(3)
    # a soft warm pool in the middle (where the logo sits) and darker corners
    glow = Image.new("L", (W, H), 0); ImageDraw.Draw(glow).ellipse((W * 0.18, H * 0.05, W * 0.82, H * 0.85), fill=90)
    glow = glow.filter(ImageFilter.GaussianBlur(120))
    img.paste(Image.new("RGBA", (W, H), hx("#3a2a22") + (255,)), (0, 0), glow)
    # faint back-wall blocks
    for _ in range(260):
        x, y = snap(rnd.uniform(0, W)), snap(rnd.uniform(40, H - 160)); w, h = G * rnd.randint(2, 6), G * rnd.randint(1, 3)
        c = rnd.choice(((38, 28, 26), (44, 32, 28), (30, 22, 22)))
        d.rectangle((x, y, x + w, y + h), fill=c + (255,))
    # stepped side walls with ledges
    for side in (0, 1):
        x = 0
        for y in range(0, H - 150, G * 3):
            depth = G * (6 + int(5 * abs(math.sin(y * 0.013 + side * 2))) + rnd.randint(0, 2))
            x0, x1 = (0, depth) if side == 0 else (W - depth, W)
            d.rectangle((x0, y, x1, y + G * 3), fill=(16, 12, 14, 255))
            edge = (x1 - G, y, x1, y + G * 3) if side == 0 else (x0, y, x0 + G, y + G * 3)
            d.rectangle(edge, fill=(40, 30, 30, 255))
        for ly in (H * 0.38, H * 0.62):  # two ledges a side for crystals
            lw = G * 14
            x0, x1 = (0, lw) if side == 0 else (W - lw, W)
            d.rectangle((x0, snap(ly), x1, snap(ly) + G * 2), fill=(28, 22, 22, 255))
            d.rectangle((x0, snap(ly), x1, snap(ly) + G // 2), fill=(70, 54, 48, 255))
    # stalactites
    x = 0
    while x < W:
        w = G * rnd.randint(2, 5); h = G * rnd.randint(2, 9)
        for k in range(0, h, G):
            inset = int(k / h * w / 2) // G * G
            d.rectangle((x + inset, k, x + w - inset, k + G), fill=(14, 10, 12, 255))
        x += w + G * rnd.randint(0, 3)
    img.save(os.path.join(OUT, "ld_back.png"))


def roots():
    img = Image.new("RGBA", (W, 200), (0, 0, 0, 0)); d = ImageDraw.Draw(img); rnd = random.Random(11)
    for r in range(5):
        x0 = rnd.uniform(-100, W * 0.4); x1 = rnd.uniform(W * 0.6, W + 100); sag = rnd.uniform(60, 150); th = rnd.uniform(10, 22)
        pts = []
        for i in range(41):
            t = i / 40; x = x0 + (x1 - x0) * t; y = 6 + sag * math.sin(math.pi * t) + 10 * math.sin(t * 9 + r)
            pts.append((snap(x), snap(y)))
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            d.line((ax, ay, bx, by), fill=(26, 16, 12, 255), width=int(th + 6))
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            d.line((ax, ay, bx, by), fill=(62, 40, 26, 255), width=int(th))
            d.line((ax, ay - th * 0.3, bx, by - th * 0.3), fill=(94, 64, 40, 255), width=max(2, int(th * 0.25)))
        for i in range(4, 40, 7):  # hanging root tips with a faint glow bead
            x, y = pts[i]
            ln = G * rnd.randint(2, 6)
            d.line((x, y, x, y + ln), fill=(50, 34, 22, 255), width=4)
            d.rectangle((x - 3, y + ln, x + 3, y + ln + 6), fill=(150, 240, 200, 255))
    img.save(os.path.join(OUT, "ld_roots.png"))


def strata():
    SH = 200
    img = Image.new("RGBA", (W, SH), (0, 0, 0, 0)); d = ImageDraw.Draw(img); rnd = random.Random(5)
    bands = [(0, 26, (58, 40, 30)), (26, 92, (54, 44, 38)), (92, 152, (40, 26, 58)), (152, SH, (120, 40, 14))]
    for y0, y1, c in bands:
        d.rectangle((0, y0, W, y1), fill=c + (255,))
    # 1 track bed: a timber rail with bolts on top of a dark sleeper bed
    d.rectangle((0, 0, W, 6), fill=(196, 188, 176, 255)); d.rectangle((0, 6, W, 10), fill=(110, 100, 96, 255))
    for x in range(0, W, 48):
        d.rectangle((x, 10, x + 30, 22), fill=(92, 60, 36, 255)); d.rectangle((x + 4, 13, x + 8, 17), fill=(60, 58, 60, 255)); d.rectangle((x + 22, 13, x + 26, 17), fill=(60, 58, 60, 255))
    # 2 soil: speckled grit, a fossil rib cage and a lost pick head
    for _ in range(300):
        x, y = snap(rnd.uniform(0, W)) + rnd.randint(0, 7), rnd.randint(30, 88)
        d.rectangle((x, y, x + 3, y + 3), fill=rnd.choice(((80, 66, 56), (40, 32, 28), (96, 80, 66))) + (255,))
    fx, fy = 220, 52
    d.rectangle((fx, fy + 8, fx + 64, fy + 12), fill=(208, 200, 180, 255))
    for k in range(6): d.rectangle((fx + 6 + k * 10, fy, fx + 9 + k * 10, fy + 22), fill=(208, 200, 180, 255))
    px, py = 700, 50
    d.polygon([(px, py + 10), (px + 40, py), (px + 46, py + 4), (px + 8, py + 16)], fill=(150, 150, 160, 255)); d.rectangle((px + 18, py + 6, px + 22, py + 34), fill=(120, 80, 50, 255))
    # 3 crystal seam: plum rock studded with cyan and amethyst ore
    for _ in range(70):
        x, y = rnd.randint(0, W), rnd.randint(98, 146)
        c = rnd.choice(((127, 232, 255), (176, 124, 255), (150, 240, 200)))
        s = rnd.choice((4, 4, 6, 8))
        d.rectangle((x, y, x + s, y + s), fill=c + (255,))
    # 4 molten mantle: a breathing glow line and embers
    for y in range(152, SH, 4):
        t = (y - 152) / (SH - 152)
        c = (int(150 + 100 * t), int(50 + 90 * t), int(14 + 20 * t))
        d.rectangle((0, y, W, y + 4), fill=c + (255,))
    for x in range(0, W, 16):
        if rnd.random() < 0.5:
            yy = 156 + rnd.randint(0, 6)
            d.rectangle((x, yy, x + rnd.choice((8, 16, 24)), yy + 4), fill=(255, 200, 90, 255))
    for y0 in (26, 92, 152):  # dark band seams
        d.rectangle((0, y0 - 2, W, y0 + 2), fill=(20, 14, 16, 255))
    img.save(os.path.join(OUT, "ld_strata.png"))


def crystal(name, col):
    S = 96; img = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = hx(col)
    dark = tuple(int(v * 0.55) for v in c); light = tuple(min(255, int(v + (255 - v) * 0.6)) for v in c)
    for x, w, h in ((28, 16, 56), (46, 18, 76), (66, 14, 44), (16, 12, 32)):
        top = S - 6 - h
        d.rectangle((x - 2, top - 2, x + w + 2, S - 4), fill=(14, 10, 14, 255))
        d.rectangle((x, top + 6, x + w, S - 6), fill=c + (255,)); d.rectangle((x + w // 2, top + 6, x + w, S - 6), fill=dark + (255,))
        d.polygon([(x, top + 6), (x + w // 2, top), (x + w, top + 6)], fill=light + (255,))
        d.rectangle((x + 2, top + 10, x + 4, top + 22), fill=(255, 255, 255, 230))
    img.save(os.path.join(OUT, f"ld_crystal_{name}.png"))


def cart():
    Wc, Hc = 192, 144; img = Image.new("RGBA", (Wc, Hc), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    for x, c in ((60, (127, 232, 255)), (88, (255, 196, 80)), (112, (176, 124, 255)), (74, (150, 240, 200)), (100, (255, 140, 60))):
        d.rectangle((x - 2, 24, x + 26, 54), fill=(14, 10, 14, 255)); d.rectangle((x, 26, x + 24, 52), fill=c + (255,)); d.rectangle((x + 2, 28, x + 8, 34), fill=(255, 255, 255, 220))
    d.polygon([(22, 48), (170, 48), (154, 112), (38, 112)], fill=(14, 10, 14, 255))
    d.polygon([(28, 54), (164, 54), (150, 106), (42, 106)], fill=(110, 72, 42, 255))
    for y in (66, 84): d.rectangle((34, y, 158, y + 4), fill=(70, 46, 28, 255))
    d.rectangle((22, 48, 170, 56), fill=(200, 160, 84, 255))
    for x in (54, 138):
        d.ellipse((x - 18, 98, x + 18, 134), fill=(14, 10, 14, 255)); d.ellipse((x - 13, 103, x + 13, 129), fill=(90, 86, 96, 255)); d.ellipse((x - 4, 112, x + 4, 120), fill=(200, 160, 84, 255))
    img.save(os.path.join(OUT, "ld_cart.png"))


def chain():
    img = Image.new("RGBA", (16, 128), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    for y in range(0, 128, 16):
        d.rectangle((4, y, 12, y + 12), outline=(80, 60, 40, 255), width=3)
    img.save(os.path.join(OUT, "ld_chain.png"))


def actors():
    """The pusher pair from our own renders: the dwarf miner (art/out) and the lead pet (design3d render, its flat plum
    backdrop keyed out), cropped to their silhouettes."""
    pet = Image.open(os.path.join(HERE, "..", "design3d", "pets", "out", "renders", "Kobold.png")).convert("RGBA")
    bg = pet.getpixel((2, 2))[:3]
    px = pet.load()
    for y in range(pet.height):
        for x in range(pet.width):
            r, g, b, a = px[x, y]
            if abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) < 40: px[x, y] = (0, 0, 0, 0)
    pet.crop(pet.getbbox()).save(os.path.join(OUT, "ld_pet.png"))
    miner = Image.open(os.path.join(HERE, "out", "char_dwarf_front.png")).convert("RGBA")
    miner.crop(miner.getbbox()).save(os.path.join(OUT, "ld_miner.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    back(); roots(); strata(); cart(); chain(); actors()
    for n, c in (("mint", "#7ae0b0"), ("cyan", "#7fe8ff"), ("amethyst", "#b07cff")): crystal(n, c)
    print("wrote loading layers to", OUT)
