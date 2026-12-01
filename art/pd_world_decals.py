"""World decals that replace part-built surface detail (Roblox Build Conventions 2026-12-01: flat detail is a picture).
    camp_ring.png      the Camp 1 safe ring: 48 carved warm flagstones with amber runes (was 48 mint Neon bars)
    mural_1..3.png     the Lost Lamplighters shrine murals (was about 20 Neon dots each): pixel figures on transparent
    chronicle_runes.png one column of eight carved gold runes for the town Chronicle slab (was 16 Neon bars a side)
    python art/pd_world_decals.py     -> art/world_decals/*.png"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "world_decals")


def hx(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def camp_ring(size=1024, R=34.4, band=2.6):
    """R: ring radius in studs (CaveBuilder ringR = 8.6 * CELL); the image spans 2 * (R + band) studs."""
    S = size * 2; span = 2 * (R + band); k = S / span; c = S / 2
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    ro, ri = (R + band / 2) * k, (R - band / 2) * k
    rnd = random.Random(7)
    n = 48
    stone = [hx("#8a7a6a"), hx("#7d6e60"), hx("#958472"), hx("#857565")]
    for i in range(n):
        a0, a1 = i / n * math.tau + 0.004, (i + 1) / n * math.tau - 0.004
        pts = [(c + ro * math.cos(a0 + (a1 - a0) * t / 8), c + ro * math.sin(a0 + (a1 - a0) * t / 8)) for t in range(9)]
        pts += [(c + ri * math.cos(a1 - (a1 - a0) * t / 8), c + ri * math.sin(a1 - (a1 - a0) * t / 8)) for t in range(9)]
        d.polygon(pts, fill=(30, 22, 20, 255))  # the joint
        col = stone[rnd.randrange(4)]
        inset = 0.9 * k * 0.18
        a0i, a1i = a0 + inset / ro, a1 - inset / ro
        pts = [(c + (ro - inset) * math.cos(a0i + (a1i - a0i) * t / 8), c + (ro - inset) * math.sin(a0i + (a1i - a0i) * t / 8)) for t in range(9)]
        pts += [(c + (ri + inset) * math.cos(a1i - (a1i - a0i) * t / 8), c + (ri + inset) * math.sin(a1i - (a1i - a0i) * t / 8)) for t in range(9)]
        d.polygon(pts, fill=col + (255,))
        # a lit upper edge on each stone (light from the camp fire in the middle)
        rim = [(c + (ri + inset) * math.cos(a0i + (a1i - a0i) * t / 8), c + (ri + inset) * math.sin(a0i + (a1i - a0i) * t / 8)) for t in range(9)]
        d.line(rim, fill=tuple(min(255, v + 40) for v in col) + (255,), width=int(k * 0.22))
        if i % 4 == 0:  # an amber rune carved into every fourth stone
            am = (a0 + a1) / 2; rm = (ro + ri) / 2; cx, cy = c + rm * math.cos(am), c + rm * math.sin(am)
            s = band * k * 0.28; t = am + math.pi / 2
            ux, uy = math.cos(t), math.sin(t); vx, vy = math.cos(am), math.sin(am)
            P = lambda u, v: (cx + ux * u * s + vx * v * s, cy + uy * u * s + vy * v * s)
            glyph = [[P(0, -1), P(0, 1)], [P(0, -0.2), P(0.7, -0.8)], [P(0, 0.3), P(-0.6, 0.9)]] if (i // 4) % 2 else [[P(-0.6, -1), P(0.6, 1)], [P(0.6, -1), P(-0.6, 1)], [P(-0.7, 0), P(0.7, 0)]]
            for ln in glyph:
                d.line(ln, fill=(40, 22, 10, 255), width=int(k * 0.34))
                d.line(ln, fill=(255, 176, 74, 255), width=int(k * 0.18))
    img.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "camp_ring.png"))


def mural(which, W=512, H=372, sw=4.4, sh=3.2):
    """Same figures as CaveBuilder's dot() murals: x, y in studs from the slab centre."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    CREAM, WARM, GLOOM = hx("#f2e3c4"), hx("#ffb24a"), hx("#6a4a9a")
    def dot(x, y, w, h, col):
        x0 = (x - w / 2 + sw / 2) / sw * W; x1 = (x + w / 2 + sw / 2) / sw * W
        y0 = (sh / 2 - (y + h / 2)) / sh * H; y1 = (sh / 2 - (y - h / 2)) / sh * H
        d.rectangle((x0 - 3, y0 - 3, x1 + 3, y1 + 3), fill=(20, 12, 10, 200))
        d.rectangle((x0, y0, x1, y1), fill=col + (255,))
    def miner(x, y, lit):
        dot(x, y + 0.42, 0.24, 0.24, CREAM); dot(x, y, 0.3, 0.5, CREAM)
        if lit: dot(x + 0.34, y + 0.2, 0.16, 0.2, WARM)
    if which == 1:
        for k in range(4): miner(-1.5 + k, 0.8 - k * 0.5, True)
    elif which == 2:
        for k in range(3): miner(-1 + k, 0.8, True)
        dot(0, -0.9, 3.2, 0.7, GLOOM); dot(-0.5, -0.8, 0.2, 0.2, CREAM); dot(0.5, -0.8, 0.2, 0.2, CREAM)
    else:
        dot(0, 0.5, 0.7, 0.9, WARM)
        for r in ((-0.9, 0.5, 0.5, 0.12), (0.9, 0.5, 0.5, 0.12), (0, 1.25, 0.12, 0.4)): dot(*r, WARM)
        for k in (-1, 0, 1): miner(k * 1.2, -0.8, False)
    glow = img.split()[3].filter(ImageFilter.GaussianBlur(6))
    halo = Image.new("RGBA", (W, H), (255, 190, 110, 0)); halo.putalpha(glow.point(lambda v: v // 3))
    halo.alpha_composite(img)
    halo.save(os.path.join(OUT, f"mural_{which}.png"))


def chronicle_runes(W=64, H=512):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    GOLD, DARK = (232, 170, 74, 255), (30, 18, 8, 255)
    for k in range(8):
        y = H * (k + 0.5) / 8; cy = (0.2, -0.05, 0.12, -0.18)[k % 4] * 50
        stem = [(W / 2, y - 22), (W / 2, y + 22)]
        bar = [(W / 2 - 14, y - cy - (6 if k % 2 else -6)), (W / 2 + 14, y - cy + (6 if k % 2 else -6))]
        for ln in (stem, bar):
            d.line(ln, fill=DARK, width=9); d.line(ln, fill=GOLD, width=5)
    img.save(os.path.join(OUT, "chronicle_runes.png"))


def grate(S=256):
    """One tile = 2 studs of the lake grate along X: a 0.5-stud dark iron slat with a lit top edge, the rest open."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    w = S * 0.25; x0 = (S - w) / 2
    d.rectangle((x0 - 3, 0, x0 + w + 3, S), fill=(14, 10, 14, 255))
    d.rectangle((x0, 0, x0 + w, S), fill=(54, 46, 52, 255))
    d.rectangle((x0, 0, x0 + w * 0.3, S), fill=(84, 74, 80, 255))
    for y in range(0, S, 32):  # rivets down each slat
        d.ellipse((x0 + w / 2 - 5, y + 11, x0 + w / 2 + 5, y + 21), fill=(110, 98, 100, 255))
    img.save(os.path.join(OUT, "grate.png"))


def tent_stripes(S=256):
    """One tile per tent panel: two narrow cream canvas stripes at a quarter and three quarters of its depth (V)."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    for v in (0.25, 0.75):
        h = S * 0.143
        d.rectangle((0, v * S - h / 2, S, v * S + h / 2), fill=(214, 196, 178, 255))
        d.rectangle((0, v * S - h / 2, S, v * S - h / 2 + 3), fill=(120, 96, 104, 255))
        d.rectangle((0, v * S + h / 2 - 3, S, v * S + h / 2), fill=(120, 96, 104, 255))
    img.save(os.path.join(OUT, "tent_stripes.png"))


def banner_heart(W=128, H=256, bw=1.8, bh=3.6):
    """The town hall banners' cream pixel heart (was 8 little parts a banner), placed as HubBuilder had it."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    for px, py in ((-0.3, 0.3), (0.3, 0.3), (-0.55, 0.05), (0, 0.05), (0.55, 0.05), (-0.3, -0.2), (0.3, -0.2), (0, -0.45)):
        x, y, r = px * 0.85, 0.3 + py * 0.85, 0.135
        x0 = (x - r + bw / 2) / bw * W; x1 = (x + r + bw / 2) / bw * W
        y0 = (bh / 2 - (y + r)) / bh * H; y1 = (bh / 2 - (y - r)) / bh * H
        d.rectangle((x0, y0, x1, y1), fill=(255, 238, 220, 255))
        d.rectangle((x0, y1 - 3, x1, y1), fill=(200, 170, 160, 255))
    img.save(os.path.join(OUT, "banner_heart.png"))


def bulbs(W=128, H=32):
    """A string-light Beam texture: a dark wire along the middle with two warm bulbs per tile (TextureMode Wrap)."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = H / 2
    d.rectangle((0, c - 1, W, c + 1), fill=(40, 30, 26, 255))
    for x in (W * 0.25, W * 0.75):
        halo = Image.new("L", (W, H), 0); ImageDraw.Draw(halo).ellipse((x - 13, c - 13 + 3, x + 13, c + 13 + 3), fill=120)
        img.paste((255, 190, 110, 255), (0, 0), halo.filter(ImageFilter.GaussianBlur(4)))
        d.rectangle((x - 2, c, x + 2, c + 4), fill=(60, 46, 40, 255))
        d.ellipse((x - 6, c + 3, x + 6, c + 15), fill=(255, 196, 110, 255))
        d.ellipse((x - 3, c + 6, x + 2, c + 11), fill=(255, 250, 225, 255))
    img.save(os.path.join(OUT, "bulbs.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    camp_ring()
    for i in (1, 2, 3): mural(i)
    chronicle_runes()
    grate()
    tent_stripes()
    banner_heart()
    bulbs()
    print("wrote world decals to", OUT)
