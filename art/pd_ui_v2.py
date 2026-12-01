"""Explorer's Brass, Stone and Lantern kit (Master Design Overhaul v2, Phase 1, 2026-11-30; vault brief
Projects/Pixel-_/Briefs/Master Design Overhaul v2 ... (2026-11-30).md, section 2).
The look: riveted warm brass bezels (#D8A24A face, #7C5320 shadow) lit from the upper left, carved dark slate interiors
(#231D2D top to #17131E bottom) with a faint stone grain, chamfered corners, one near-black keyline (#0E0A14) round every edge.
Two outputs, both drawn at 4x and downsampled:
  art/ui_brass/<kind>.png  the HUD skin set: the same kinds, pixel sizes and 9-slice rects as the smoked/matte kits
                           (PixelClient SKIN/SLICE tables), so Config can swap it in without touching layout code
  art/ui_v2/<piece>.png    new pieces: astrolabe bezel, strike resonance ring and needle, lantern, flame, faceted heart,
                           badge ring, tintable rivet, wax seal, atlas page, glow
    python art/pd_ui_v2.py        -> both folders plus a _sheet.png contact sheet in each
"""
import math, os
from PIL import Image, ImageDraw, ImageFilter, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
SKIN_DIR, PIECE_DIR = os.path.join(HERE, "ui_brass"), os.path.join(HERE, "ui_v2")
X = 4  # supersample


def hx(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


T = {k: hx(v) for k, v in {
    "key": "#0E0A14", "brass_hi": "#FFE6A8", "brass_lt": "#F2C46A", "brass": "#D8A24A", "brass_md": "#B07A30",
    "brass_lo": "#7C5320", "brass_dk": "#4A2F12", "slate0": "#17131E", "slate1": "#231D2D", "slate2": "#2F2740",
    "slate_ln": "#3D3350", "ruby": "#E0385A", "ruby_lt": "#FF8098", "ruby_dk": "#8E1636", "ruby_xd": "#4A0A1E",
    "garnet": "#3A1824", "leather": "#6E3B22", "leather_lt": "#9A5A34", "leather_dk": "#3E1E10", "wax": "#B4243A",
    "wax_lt": "#E25060", "wax_dk": "#6A0E20", "cyan": "#7FE8FF", "amethyst": "#B07CFF", "cream": "#F6E7C8",
    "jade": "#2F7A62", "sapphire": "#2A5A9A", "crimson": "#9E2F48", "iron": "#4A4752",
}.items()}


# ------------------------------------------------------------------ helpers (all coordinates in supersampled px)
def oct_pts(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def mask_of(size, pts=None, ellipse=None):
    m = Image.new("L", size, 0); d = ImageDraw.Draw(m)
    if pts: d.polygon(pts, fill=255)
    if ellipse: d.ellipse(ellipse, fill=255)
    return m


def grad(size, c0, c1, horiz=False):
    strip = Image.new("RGB", (2, 1) if horiz else (1, 2))
    strip.putpixel((0, 0), c0); strip.putpixel((1, 0) if horiz else (0, 1), c1)
    return strip.resize(size, Image.BILINEAR)


def paint(img, mask, fill):
    src = Image.new("RGBA", img.size, fill + (255,)) if isinstance(fill, tuple) else fill.convert("RGBA")
    img.paste(src, (0, 0), mask)


def grain(size, amp=10, blur=1.2):
    n = Image.effect_noise(size, 40).filter(ImageFilter.GaussianBlur(blur))
    return n.point(lambda v: max(0, min(255, 128 + (v - 128) * amp // 40)))


def shift(m, dx, dy):
    out = Image.new("L", m.size, 0); out.paste(m, (int(dx), int(dy))); return out


def erode(m, px):
    px = int(px); return m.filter(ImageFilter.MinFilter(px * 2 + 1)) if px > 0 else m


def dilate(m, px):
    px = int(px); return m.filter(ImageFilter.MaxFilter(px * 2 + 1)) if px > 0 else m


def mul(a, b): return ImageChops.multiply(a, b)


def bevel(img, mask, hi, lo, w):
    """Upper-left light: highlight band on the top-left edges, shadow band on the bottom-right. Returns the face mask."""
    paint(img, mask, lo)
    paint(img, mul(mask, shift(mask, w, w)), hi)
    return mul(mul(mask, shift(mask, w, w)), shift(mask, -w, -w))


def metal(size, top, bottom, spec=True):
    g = grad(size, top, bottom)
    if spec:
        w, h = size; sp = Image.new("L", size, 0)
        ImageDraw.Draw(sp).rectangle((0, int(h * 0.16), w, int(h * 0.30)), fill=80)
        g = Image.composite(Image.new("RGB", size, T["brass_hi"]), g, sp.filter(ImageFilter.GaussianBlur(max(2, h * 0.05))))
    return g


def slate(size, top=None, bottom=None, amp=8):
    g = grad(size, top or T["slate1"], bottom or T["slate0"])
    return ImageChops.add(g, Image.merge("RGB", [grain(size, amp)] * 3), scale=1, offset=-128)


def brass_band(img, mask, w=None):
    w = w or max(X, int(min(img.size) * 0.012))
    face = bevel(img, mask, T["brass_lt"], T["brass_lo"], w)
    paint(img, face, metal(img.size, T["brass_lt"], T["brass_md"]))
    return face


def rivet(img, cx, cy, r, base=None):
    d = ImageDraw.Draw(img); base = base or T["brass"]
    d.ellipse((cx - r - X, cy - r - X, cx + r + X, cy + r + X), fill=T["key"] + (255,))
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=mix(base, T["brass_dk"], 0.55) + (255,))
    d.ellipse((cx - r, cy - r, cx + r * 0.72, cy + r * 0.72), fill=base + (255,))
    d.ellipse((cx - r * 0.6, cy - r * 0.6, cx - r * 0.08, cy - r * 0.08), fill=mix(base, (255, 255, 255), 0.62) + (255,))


def inner_shadow(img, inn, depth):
    sh = ImageChops.subtract(inn, shift(inn, depth * 0.4, depth)).filter(ImageFilter.GaussianBlur(depth * 0.6))
    paint(img, sh.point(lambda v: int(v * 0.75)), T["key"])


def plate(w, h, chamfer, rim, *, interior=None, rivets=True, inlay=None, keyw=2.5, rivet_r=None):
    """Chamfered brass-rimmed plate (sizes in output px). interior: (top, bottom) colours, default slate.
    inlay: a thin coloured enamel line just inside the rim (colour-codes a pill without changing its value)."""
    W, H, C, R, K = w * X, h * X, chamfer * X, rim * X, keyw * X
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paint(img, mask_of((W, H), oct_pts(0, 0, W - 1, H - 1, C)), T["key"])
    brass_band(img, mask_of((W, H), oct_pts(K, K, W - 1 - K, H - 1 - K, C - K * 0.42)), int(max(X, R * 0.24)))
    ic = max(X * 2, C - R * 0.42)
    paint(img, mask_of((W, H), oct_pts(K + R, K + R, W - 1 - K - R, H - 1 - K - R, ic)), T["brass_dk"])
    g = X * 1.2
    inn = mask_of((W, H), oct_pts(K + R + g, K + R + g, W - 1 - K - R - g, H - 1 - K - R - g, ic - g * 0.4))
    top, bot = interior or (T["slate1"], T["slate0"])
    paint(img, inn, slate((W, H), top, bot))
    if inlay:
        paint(img, ImageChops.subtract(inn, erode(inn, X * 1.6)), inlay)
    inner_shadow(img, inn, max(X * 2, R * 0.5))
    if rivets:
        rr = rivet_r * X if rivet_r else max(1.6 * X, R * 0.30)
        o = K + R * 0.5 + C * 0.29
        for cx, cy in ((o, o), (W - o, o), (o, H - o), (W - o, H - o)):
            rivet(img, cx, cy, rr)
    return img


def save(folder, name, img, size):
    out = img.resize(size, Image.LANCZOS); out.save(os.path.join(folder, name + ".png")); return out


# ------------------------------------------------------------------ HUD skin set (same sizes and slices as art/ui_smoked)
def skins():
    S = {}
    S["panel"] = plate(200, 200, 30, 14, rivet_r=4.2)                       # slice 64,64,136,126
    S["dark"] = plate(112, 112, 16, 6, rivets=False)                         # slice 36,36,76,64
    for k, inl in (("pill", None), ("pillButter", T["brass_lt"]), ("pillPink", T["ruby"]), ("pillLilac", None), ("pillMint", T["jade"])):
        S[k] = plate(176, 76 if k == "pill" else 80, 16, 8, rivets=False, inlay=inl)
    for k, face in (("mint", T["jade"]), ("pink", T["crimson"]), ("lilac", T["slate2"]), ("sky", T["sapphire"]), ("off", T["iron"])):
        S[k] = plate(160, 100, 26, 9, rivets=False, interior=(mix(face, T["cream"], 0.12), mix(face, T["key"], 0.35)))
    S["butter"] = plate(160, 100, 26, 9, rivets=False, interior=(T["brass_lt"], T["brass_md"]))  # primary action: lit brass face
    S["slot"] = plate(104, 104, 18, 9, rivet_r=2.6)                         # slice 32,32,72,72
    S["card"] = stone_card(176, 136)                                         # slice 50,50,126,78
    S["keycap"], S["keycapDown"] = keycap(False), keycap(True)               # slice 24,24,48,44 | 24,24,48,50
    S["tab"], S["tabOn"] = tab(False), tab(True)                             # slice 38,36,98,46
    S["ribbonPink"], S["ribbonLilac"] = ribbon(T["crimson"]), ribbon(T["slate2"])  # slice 100,30,252,50
    S["hex"], S["hexOn"] = belt_slot(False), belt_slot(True)                 # 128 x 128 tool belt slots (not sliced)
    S["close"] = close_btn()
    sizes = {"panel": (200, 200), "dark": (112, 112), "pill": (176, 76), "slot": (104, 104), "card": (176, 136),
             "keycap": (72, 76), "keycapDown": (72, 76), "tab": (136, 84), "tabOn": (136, 84), "ribbonPink": (352, 104),
             "ribbonLilac": (352, 104), "hex": (128, 128), "hexOn": (128, 128), "close": (96, 100)}
    out = {}
    for k, im in S.items():
        size = sizes.get(k) or ((176, 80) if k.startswith("pill") else (160, 100))
        out[k] = save(SKIN_DIR, k, im, size)
    return out


def stone_card(w, h):
    W, H, C = w * X, h * X, 18 * X
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paint(img, mask_of((W, H), oct_pts(0, 0, W - 1, H - 1, C)), T["key"])
    st = mask_of((W, H), oct_pts(2.5 * X, 2.5 * X, W - 1 - 2.5 * X, H - 1 - 2.5 * X, C - X))
    face = bevel(img, st, mix(T["slate_ln"], T["cream"], 0.22), T["slate0"], 3 * X)
    paint(img, face, slate((W, H), mix(T["slate2"], T["slate_ln"], 0.4), T["slate1"], amp=12))
    inn = mask_of((W, H), oct_pts(10 * X, 10 * X, W - 1 - 10 * X, H - 1 - 10 * X, C - 6 * X))
    paint(img, dilate(inn, 2 * X), mix(T["slate0"], T["key"], 0.6))
    paint(img, ImageChops.subtract(dilate(inn, 2 * X), shift(dilate(inn, 2 * X), -2 * X, -2 * X)), mix(T["slate_ln"], T["cream"], 0.2))
    paint(img, inn, slate((W, H), T["slate1"], T["slate0"], amp=10))
    inner_shadow(img, inn, 4 * X)
    return img


def keycap(down):
    W, H = 72 * X, 76 * X; img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); lift = 4 * X if down else 0
    paint(img, mask_of((W, H), oct_pts(0, lift, W - 1, H - 1, 10 * X)), T["key"])
    lip = mask_of((W, H), oct_pts(2.5 * X, 10 * X + lift, W - 1 - 2.5 * X, H - 1 - 2.5 * X, 9 * X))
    paint(img, lip, metal((W, H), T["brass"], T["brass_lo"], spec=False))
    capb = H - 1 - (8 if down else 12) * X
    cap = mask_of((W, H), oct_pts(2.5 * X, 2.5 * X + lift, W - 1 - 2.5 * X, capb, 9 * X))
    face = bevel(img, cap, mix(T["slate_ln"], T["cream"], 0.25), T["slate0"], 2 * X)
    paint(img, face, grad((W, H), mix(T["slate2"], T["slate_ln"], 0.7), T["slate1"]))
    return img


def tab(active):
    W, H = 136 * X, 84 * X; img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pts = [(12 * X, 0), (W - 12 * X, 0), (W - 1, 12 * X), (W - 1, H - 1), (0, H - 1), (0, 12 * X)]
    paint(img, mask_of((W, H), pts), T["key"])
    body = erode(mask_of((W, H), pts), 2.5 * X)
    lea = (T["leather_lt"], T["leather"]) if active else (mix(T["leather"], T["slate1"], 0.55), mix(T["leather_dk"], T["slate0"], 0.6))
    paint(img, body, ImageChops.add(grad((W, H), *lea), Image.merge("RGB", [grain((W, H), 10, 2)] * 3), offset=-128))
    cap = mul(body, mask_of((W, H), [(0, 0), (W, 0), (W, 16 * X), (0, 16 * X)]))
    paint(img, cap, metal((W, H), T["brass_lt"] if active else T["brass_md"], T["brass_lo"] if active else T["brass_dk"], spec=False))
    d = ImageDraw.Draw(img)
    d.line(((10 * X, 17 * X), (W - 10 * X, 17 * X)), fill=T["key"] + (255,), width=int(1.5 * X))
    for x in range(int(16 * X), int(W - 14 * X), int(10 * X)):
        d.line(((x, H - 9 * X), (x + 5 * X, H - 9 * X)), fill=(214, 170, 120, 170 if active else 90), width=int(1.4 * X))
    if active:
        for cx in (14 * X, W - 14 * X): rivet(img, cx, 8 * X, 2.6 * X)
    return img


def ribbon(enamel):
    W, H = 352 * X, 104 * X; img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); t = 34 * X
    pts = [(0, 6 * X), (W - 1, 6 * X), (W - 1 - t, H / 2), (W - 1, H - 6 * X), (0, H - 6 * X), (t, H / 2)]
    paint(img, mask_of((W, H), pts), T["key"])
    brass_band(img, erode(mask_of((W, H), pts), 3 * X), int(2.5 * X))
    inn = mask_of((W, H), [(t + 12 * X, 18 * X), (W - t - 12 * X, 18 * X), (W - t - 12 * X, H - 18 * X), (t + 12 * X, H - 18 * X)])
    paint(img, dilate(inn, 1.5 * X), T["brass_dk"])
    paint(img, inn, slate((W, H), mix(enamel, T["cream"], 0.1), mix(enamel, T["key"], 0.4)))
    inner_shadow(img, inn, 4 * X)
    for cx in (t + 2 * X, W - t - 2 * X):
        rivet(img, cx, H / 2, 6 * X)
    for cx in (t + 22 * X, W - t - 22 * X):
        for cy in (12 * X, H - 12 * X):
            rivet(img, cx, cy, 3.2 * X)
    return img


def belt_slot(on):
    """Tool belt slot: a thick chamfered brass frame round a dark slate well; on = the ember-lit hover/ready state."""
    W = 128 * X; img = plate(128, 128, 24, 13, rivet_r=3.0)
    inn = mask_of((W, W), oct_pts(17 * X, 17 * X, W - 1 - 17 * X, W - 1 - 17 * X, 14 * X))
    if on:
        ring = ImageChops.subtract(dilate(inn, 1.5 * X), erode(inn, 3 * X)).filter(ImageFilter.GaussianBlur(2 * X))
        paint(img, ring, (255, 168, 72))
        glow = mul(inn, mask_of((W, W), ellipse=(W * 0.2, W * 0.3, W * 0.8, W * 1.05)).filter(ImageFilter.GaussianBlur(W * 0.1)))
        paint(img, glow.point(lambda v: int(v * 0.45)), (255, 140, 60))
    else:
        well = mul(inn, mask_of((W, W), ellipse=(W * 0.22, W * 0.22, W * 0.78, W * 0.78)).filter(ImageFilter.GaussianBlur(W * 0.1)))
        paint(img, well.point(lambda v: int(v * 0.5)), T["key"])
    return img


def close_btn():
    W, H = 96 * X, 100 * X; img = plate(96, 96, 22, 9, rivets=False, interior=(T["crimson"], mix(T["crimson"], T["key"], 0.45)))
    full = Image.new("RGBA", (W, H), (0, 0, 0, 0)); full.paste(img, (0, 0))
    d = ImageDraw.Draw(full); c = 96 * X / 2; r = 16 * X
    for s in (1, -1):
        d.line(((c - r, c - r * s), (c + r, c + r * s)), fill=T["key"] + (255,), width=int(11 * X))
    for s in (1, -1):
        d.line(((c - r, c - r * s), (c + r, c + r * s)), fill=T["cream"] + (255,), width=int(6 * X))
    return full


# ------------------------------------------------------------------ new pieces
def ring(size, band, ticks, major_every, notch=False, studs=(), track=None):
    S = size * X; c = S / 2; k = 2.5 * X
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    ro, ri = c - 1, c - band * X
    disc = lambda r: mask_of((S, S), ellipse=(c - r, c - r, c + r, c + r))
    paint(img, ImageChops.subtract(disc(ro), disc(ri - k)), T["key"])
    brass_band(img, ImageChops.subtract(disc(ro - k), disc(ri)), int(2.5 * X))
    d = ImageDraw.Draw(img)
    for i in range(ticks):
        a = math.radians(i * 360 / ticks - 90); major = i % major_every == 0
        r1 = ro - k - 2 * X; r0 = r1 - (band * (0.5 if major else 0.26)) * X
        w = (3.4 if major else 1.8) * X
        p0 = (c + r0 * math.cos(a), c + r0 * math.sin(a)); p1 = (c + r1 * math.cos(a), c + r1 * math.sin(a))
        d.line((p0, p1), fill=T["brass_dk"] + (255,), width=int(w))
        d.line(((p0[0] - X, p0[1] - X), (p1[0] - X, p1[1] - X)), fill=T["brass_hi"] + (170,), width=max(1, int(w * 0.35)))
    rmid = ro - k - band * X * 0.72
    for ang, col in studs:
        a = math.radians(ang - 90); sx, sy = c + rmid * math.cos(a), c + rmid * math.sin(a); r = band * X * 0.32
        sr = r * 1.18  # a carved slate socket in the brass band
        d.ellipse((sx - sr - X * 1.5, sy - sr - X * 1.5, sx + sr + X * 1.5, sy + sr + X * 1.5), fill=T["key"] + (255,))
        d.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=T["slate1"] + (255,))
        d.arc((sx - sr, sy - sr, sx + sr, sy + sr), 200, 340, fill=T["slate0"] + (255,), width=int(X * 2.5))
        d.arc((sx - sr, sy - sr, sx + sr, sy + sr), 20, 160, fill=T["brass_hi"] + (200,), width=int(X * 1.5))
        gem = [(sx, sy - r), (sx + r * 0.8, sy), (sx, sy + r), (sx - r * 0.8, sy)]
        d.polygon(gem, fill=T["key"] + (255,))
        g2 = [(sx, sy - r + X * 2), (sx + r * 0.8 - X * 2, sy), (sx, sy + r - X * 2), (sx - r * 0.8 + X * 2, sy)]
        d.polygon(g2, fill=mix(col, T["slate0"], 0.4) + (255,))
        d.polygon([g2[0], g2[1], (sx, sy)], fill=col + (255,))
        d.polygon([g2[0], g2[3], (sx, sy)], fill=mix(col, (255, 255, 255), 0.6) + (255,))
    if notch:
        tw = band * X * 0.9; y0 = X * 0.5
        d.polygon([(c, y0 + tw * 1.05), (c + tw * 0.62, y0), (c - tw * 0.62, y0)], fill=T["key"] + (255,))
        d.polygon([(c, y0 + tw * 0.86), (c + tw * 0.42, y0 + X * 2.5), (c - tw * 0.42, y0 + X * 2.5)], fill=T["ruby"] + (255,))
        d.polygon([(c, y0 + tw * 0.86), (c - tw * 0.42, y0 + X * 2.5), (c, y0 + X * 2.5)], fill=T["ruby_lt"] + (255,))
    if track:
        r0, r1 = ri - k, ri - k - track * X
        paint(img, ImageChops.subtract(disc(r0), disc(r1)), slate((S, S), T["slate0"], T["slate1"]))
        d = ImageDraw.Draw(img)
        d.ellipse((c - r1, c - r1, c + r1, c + r1), outline=T["brass_lo"] + (255,), width=int(X * 2.5))
        d.ellipse((c - r1 - X, c - r1 - X, c + r1 + X, c + r1 + X), outline=T["key"] + (255,), width=int(X * 1.2))
    return img


def pieces():
    P = {}
    P["astrolabe"] = ring(512, 46, 72, 6, notch=True, studs=((90, T["cyan"]), (180, T["amethyst"]), (270, T["cyan"])))
    P["strike_ring"] = ring(512, 40, 48, 4, track=38)
    P["badge"] = ring(192, 22, 24, 6)
    P["needle"], P["lantern"], P["flame"] = needle(), lantern(), flame()
    P["heart_full"] = heart((T["ruby_dk"], T["ruby"], mix(T["ruby"], T["ruby_lt"], 0.55), (255, 232, 238)))
    P["heart_empty"] = heart((T["ruby_xd"], T["garnet"], mix(T["garnet"], T["ruby_dk"], 0.45), mix(T["ruby_dk"], T["ruby_lt"], 0.25)))
    P["heart_rim"] = heart_rim()
    P["rivet"], P["seal"], P["glow"], P["page"] = rivet_white(), seal(), glow(), page()
    P["hub"] = hub()
    P["atlas_page"] = page()  # the same page drawn for the skin's 200 px panel slot (slice 64,64,136,126)
    sizes = {"astrolabe": (512, 512), "strike_ring": (512, 512), "badge": (192, 192), "needle": (48, 256), "lantern": (160, 224),
             "flame": (96, 160), "heart_full": (192, 192), "heart_empty": (192, 192), "heart_rim": (192, 192), "rivet": (48, 48),
             "seal": (112, 112), "glow": (128, 128), "page": (256, 256), "hub": (96, 96), "atlas_page": (200, 200)}
    return {k: save(PIECE_DIR, k, im, sizes[k]) for k, im in P.items()}


def needle():
    W, H = 48 * X, 256 * X; img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = W / 2
    shaft = [(c - 6 * X, H - 18 * X), (c - 3.5 * X, 64 * X), (c + 3.5 * X, 64 * X), (c + 6 * X, H - 18 * X)]
    d.polygon([(c - 8 * X, H - 16 * X), (c - 5.5 * X, 62 * X), (c + 5.5 * X, 62 * X), (c + 8 * X, H - 16 * X)], fill=T["key"] + (255,))
    d.polygon(shaft, fill=T["brass_md"] + (255,)); d.polygon([shaft[0], shaft[1], (c, 64 * X), (c, H - 18 * X)], fill=T["brass_lt"] + (255,))
    tip = [(c, 4 * X), (c + 15 * X, 44 * X), (c, 74 * X), (c - 15 * X, 44 * X)]
    d.polygon([(c, 1 * X), (c + 18 * X, 44 * X), (c, 78 * X), (c - 18 * X, 44 * X)], fill=T["key"] + (255,))
    d.polygon(tip, fill=(232, 96, 30, 255)); d.polygon([tip[0], tip[3], (c, 44 * X)], fill=(255, 222, 150, 255))
    d.polygon([tip[0], tip[1], (c, 44 * X)], fill=(255, 160, 60, 255)); d.polygon([tip[2], tip[3], (c, 44 * X)], fill=(190, 70, 24, 255))
    d.ellipse((c - 15 * X, H - 32 * X, c + 15 * X, H - 2 * X), fill=T["key"] + (255,))
    d.ellipse((c - 12 * X, H - 29 * X, c + 12 * X, H - 5 * X), fill=T["brass"] + (255,))
    d.ellipse((c - 8 * X, H - 25 * X, c + 1 * X, H - 16 * X), fill=T["brass_hi"] + (255,))
    return img


def lantern():
    W, H = 160 * X, 224 * X; img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = W / 2
    def part(pts):
        m = mask_of((W, H), pts); paint(img, m, T["key"])
        f = erode(m, 2.5 * X); paint(img, f, T["brass_lo"])
        face = mul(f, shift(f, 2 * X, 2 * X)); paint(img, face, metal((W, H), T["brass_lt"], T["brass_md"]))
    d.ellipse((c - 26 * X, 2 * X, c + 26 * X, 46 * X), outline=T["key"] + (255,), width=int(12 * X))
    d.ellipse((c - 23 * X, 5 * X, c + 23 * X, 43 * X), outline=T["brass_md"] + (255,), width=int(6 * X))
    d.arc((c - 23 * X, 5 * X, c + 23 * X, 43 * X), 180, 290, fill=T["brass_lt"] + (255,), width=int(3 * X))
    part([(c - 34 * X, 34 * X), (c + 34 * X, 34 * X), (c + 60 * X, 64 * X), (c - 60 * X, 64 * X)])
    part(oct_pts(c - 66 * X, 58 * X, c + 66 * X, 76 * X, 5 * X))
    part(oct_pts(c - 66 * X, 174 * X, c + 66 * X, 194 * X, 5 * X))
    part([(c - 56 * X, 192 * X), (c + 56 * X, 192 * X), (c + 46 * X, 221 * X), (c - 46 * X, 221 * X)])
    for x0 in (-62, 50):
        part(oct_pts(c + x0 * X, 72 * X, c + (x0 + 12) * X, 178 * X, 2 * X))
    d = ImageDraw.Draw(img)
    for x0 in (-22, 18):
        d.rectangle((c + x0 * X - X, 76 * X, c + (x0 + 4) * X + X, 174 * X), fill=T["key"] + (255,))
        d.rectangle((c + x0 * X, 76 * X, c + (x0 + 2) * X, 174 * X), fill=T["brass_md"] + (255,))
    for cx, cy in ((c - 50 * X, 67 * X), (c + 50 * X, 67 * X), (c - 50 * X, 184 * X), (c + 50 * X, 184 * X)):
        rivet(img, cx, cy, 3.4 * X)
    return img


def flame():
    W, H = 96 * X, 160 * X; m = Image.new("L", (W, H), 0); d = ImageDraw.Draw(m); c = W / 2
    pts = []
    for i in range(61):
        t = i / 60; y = H - 10 * X - t * (H - 22 * X)
        r = 34 * X * (math.sin(math.pi * min(1, t * 1.35)) ** 0.8) * (1 - t) ** 0.55
        pts.append((c + r, y))
    d.polygon(pts + [(c - (x - c), y) for x, y in reversed(pts)], fill=255)
    img = Image.new("RGBA", (W, H), (255, 255, 255, 0)); img.putalpha(m.filter(ImageFilter.GaussianBlur(3 * X)))
    return img


def heart_pts(W):
    s = W / 256; P = lambda x, y: (x * s, y * s)
    outline = [P(128, 230), P(30, 122), P(26, 80), P(54, 44), P(96, 38), P(128, 70), P(160, 38), P(202, 44), P(230, 80), P(226, 122)]
    facets = [([P(128, 70), P(96, 38), P(54, 44), P(82, 98)], 3), ([P(54, 44), P(26, 80), P(82, 98)], 2), ([P(26, 80), P(30, 122), P(82, 98)], 1),
              ([P(30, 122), P(128, 230), P(82, 98)], 1), ([P(82, 98), P(128, 230), P(128, 122)], 2), ([P(82, 98), P(128, 70), P(128, 122)], 3),
              ([P(128, 70), P(160, 38), P(176, 98), P(128, 122)], 2), ([P(160, 38), P(202, 44), P(176, 98)], 2), ([P(202, 44), P(230, 80), P(176, 98)], 1),
              ([P(230, 80), P(226, 122), P(176, 98)], 0), ([P(226, 122), P(128, 230), P(176, 98)], 0), ([P(176, 98), P(128, 230), P(128, 122)], 1)]
    return outline, facets


def heart(cols):
    W = 192 * X; img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    outline, facets = heart_pts(W)
    paint(img, mask_of((W, W), outline), T["key"])
    body = Image.new("RGBA", (W, W), (0, 0, 0, 0)); bd = ImageDraw.Draw(body)
    for pts, sh in facets: bd.polygon(pts, fill=cols[sh] + (255,))
    img.paste(body, (0, 0), erode(mask_of((W, W), outline), 3 * X))
    ImageDraw.Draw(img).polygon([(W * 0.32, W * 0.23), (W * 0.42, W * 0.2), (W * 0.27, W * 0.37)], fill=cols[3] + (235,))
    return img


def heart_rim():
    W = 192 * X; img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    outline, _ = heart_pts(W); hm = mask_of((W, W), outline)
    big = dilate(hm, 8 * X); hole = erode(hm, 3 * X)
    paint(img, dilate(big, 2.5 * X), T["key"])
    brass_band(img, ImageChops.subtract(big, hole), int(2.5 * X))
    paint(img, ImageChops.subtract(hm, hole), T["key"])
    img.paste((0, 0, 0, 0), (0, 0), hole)
    s = W / 256
    for x, y in ((128, 30), (16, 96), (240, 96), (128, 242)):
        rivet(img, x * s, y * s, 3.2 * X)
    return img


def hub():
    """Faceted brass cap for the strike needle's pivot: an octagon of eight lit facets round a ruby pin."""
    W = 96 * X; img = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = W / 2
    ro, ri = 44 * X, 20 * X
    oc = lambda r: [(c + r * math.cos(math.radians(22.5 + 45 * i)), c + r * math.sin(math.radians(22.5 + 45 * i))) for i in range(8)]
    d.polygon(oc(ro), fill=T["key"] + (255,))
    o2, inn = oc(ro - 3 * X), oc(ri)
    for i in range(8):  # light from the upper left: the facet facing -135 degrees is brightest
        a = math.radians(45 * i + 45); lit = (math.cos(a + math.radians(135)) + 1) / 2
        d.polygon([o2[i], o2[(i + 1) % 8], inn[(i + 1) % 8], inn[i]], fill=mix(T["brass_lo"], T["brass_hi"], lit ** 1.4) + (255,))
    d.polygon(inn, fill=T["key"] + (255,))
    i2 = oc(ri - 3 * X)
    d.polygon(i2, fill=T["ruby_dk"] + (255,))
    d.polygon([i2[4], i2[5], i2[6], (c, c)], fill=T["ruby"] + (255,))
    d.ellipse((c - 8 * X, c - 9 * X, c - 2 * X, c - 3 * X), fill=(255, 220, 228, 255))
    return img


def rivet_white():
    W = 48 * X; img = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = W / 2; r = 18 * X
    d.ellipse((c - r - 3 * X, c - r - 3 * X, c + r + 3 * X, c + r + 3 * X), fill=T["key"] + (255,))
    d.ellipse((c - r, c - r, c + r, c + r), fill=(120, 120, 120, 255))
    d.ellipse((c - r, c - r, c + r * 0.7, c + r * 0.7), fill=(215, 215, 215, 255))
    d.ellipse((c - r * 0.62, c - r * 0.62, c - r * 0.05, c - r * 0.05), fill=(255, 255, 255, 255))
    return img


def seal():
    W = 112 * X; img = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(img); c = W / 2
    rr = lambda i: (46 + 4 * math.sin(i * 2.7) + 3 * math.cos(i * 5.1)) * X
    pts = [(c + rr(i) * math.cos(i / 40 * math.tau), c + rr(i) * math.sin(i / 40 * math.tau)) for i in range(40)]
    d.polygon([(x + 2 * X, y + 3 * X) for x, y in pts], fill=T["key"] + (255,))
    d.polygon(pts, fill=T["wax_dk"] + (255,))
    d.ellipse((c - 38 * X, c - 38 * X, c + 36 * X, c + 36 * X), fill=T["wax"] + (255,))
    d.ellipse((c - 30 * X, c - 30 * X, c + 30 * X, c + 30 * X), outline=T["wax_dk"] + (255,), width=int(3 * X))
    for s in (1, -1):
        d.line(((c - 17 * X * s, c - 17 * X), (c + 17 * X * s, c + 17 * X)), fill=T["wax_dk"] + (255,), width=int(6 * X))
        hx0 = c - 17 * X * s
        d.line(((hx0 - 9 * X, c - 13 * X - (10 * X if s < 0 else 0)), (hx0 + 9 * X, c - 23 * X + (10 * X if s < 0 else 0))), fill=T["wax_dk"] + (255,), width=int(6 * X))
    d.arc((c - 40 * X, c - 40 * X, c + 30 * X, c + 30 * X), 190, 260, fill=T["wax_lt"] + (255,), width=int(4 * X))
    return img


def glow():
    W = 128 * X; m = Image.new("L", (W, W), 0); ImageDraw.Draw(m).ellipse((W * 0.2, W * 0.2, W * 0.8, W * 0.8), fill=255)
    img = Image.new("RGBA", (W, W), (255, 255, 255, 0)); img.putalpha(m.filter(ImageFilter.GaussianBlur(W * 0.12)))
    return img


def page():
    W = 256 * X; img = Image.new("RGBA", (W, W), (0, 0, 0, 0)); C = 10 * X
    paint(img, mask_of((W, W), oct_pts(0, 0, W - 1, W - 1, C)), T["key"])
    lea = mask_of((W, W), oct_pts(3 * X, 3 * X, W - 1 - 3 * X, W - 1 - 3 * X, C))
    paint(img, lea, ImageChops.add(grad((W, W), T["leather"], T["leather_dk"]), Image.merge("RGB", [grain((W, W), 14, 2)] * 3), offset=-128))
    d = ImageDraw.Draw(img); st = 13 * X
    for i in range(0, int(W - 2 * st), int(9 * X)):
        for a, b in (((st + i, st), (st + i + 5 * X, st)), ((st + i, W - st), (st + i + 5 * X, W - st)),
                     ((st, st + i), (st, st + i + 5 * X)), ((W - st, st + i), (W - st, st + i + 5 * X))):
            d.line((a, b), fill=(214, 170, 120, 200), width=int(1.6 * X))
    inn = mask_of((W, W), oct_pts(20 * X, 20 * X, W - 1 - 20 * X, W - 1 - 20 * X, 6 * X))
    paint(img, dilate(inn, 3 * X), T["key"]); paint(img, inn, slate((W, W))); inner_shadow(img, inn, 5 * X)
    g = 52 * X
    for fx, fy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        tri = [((W - 1 - x) if fx else x, (W - 1 - y) if fy else y) for x, y in ((0, 0), (g, 0), (0, g))]
        m = mask_of((W, W), tri); paint(img, m, T["key"])
        mi = erode(m, 2.5 * X); paint(img, mi, metal((W, W), T["brass_lt"], T["brass_lo"]))
        rivet(img, (W - 1 - 15 * X) if fx else 15 * X, (W - 1 - 15 * X) if fy else 15 * X, 3.6 * X)
    return img


def sheet(folder, items, bg=(52, 40, 70, 255)):
    pad, cols, cell = 16, 6, 220
    rows = math.ceil(len(items) / cols)
    sh = Image.new("RGBA", (cols * cell + pad, rows * cell + pad), bg)
    for i, (k, p) in enumerate(items.items()):
        q = p.copy(); q.thumbnail((cell - pad, cell - pad - 14))
        sh.alpha_composite(q, (pad + (i % cols) * cell, pad + (i // cols) * cell))
        ImageDraw.Draw(sh).text((pad + (i % cols) * cell, pad + (i // cols) * cell + cell - pad - 12), k, fill=(240, 230, 210, 255))
    sh.save(os.path.join(folder, "_sheet.png"))


def main():
    os.makedirs(SKIN_DIR, exist_ok=True); os.makedirs(PIECE_DIR, exist_ok=True)
    a = skins(); sheet(SKIN_DIR, a)
    b = pieces(); sheet(PIECE_DIR, b)
    print("skins", len(a), "pieces", len(b))


if __name__ == "__main__":
    main()
