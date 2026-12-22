"""Membuat tekstur arena (penonton, papan iklan fiktif, spanduk, lantai). python3 tools/arena_tex.py assets/arena"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/arena"
os.makedirs(OUT, exist_ok=True)
FB = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
FBI = "/usr/share/fonts/opentype/inter/Inter-BlackItalic.otf"

SKIN = [(198, 150, 112), (176, 128, 92), (150, 104, 72), (122, 84, 58), (210, 168, 132), (96, 66, 46)]
HAIR = [(18, 14, 12), (30, 22, 16), (44, 34, 26), (12, 10, 10), (70, 60, 52)]


def crowd(seed, home=(200, 16, 46), away=(31, 95, 209), w=1024, h=192, fans=0.55):
    """Satu baris penonton duduk/berdiri di kursi tribun. Lebar tekstur = 8 m."""
    rnd = random.Random(seed)
    im = Image.new("RGB", (w, h), (36, 38, 44))
    d = ImageDraw.Draw(im)
    # kursi
    for x in range(0, w, 64):
        d.rounded_rectangle([x + 6, h - 70, x + 58, h - 8], 8, fill=(150, 20, 30) if (x // 64) % 2 else (128, 16, 26))
    cols_other = [(235, 235, 235), (24, 24, 30), (242, 183, 5), (31, 163, 74), (120, 120, 128), (90, 60, 140), (230, 120, 20)]
    # baris belakang yang tertutup sebagian (supaya tribun terlihat penuh)
    x = rnd.randint(-30, 0)
    while x < w + 20:
        cx = x + 30; top = rnd.randint(4, 26)
        r = rnd.random()
        shirt = home if r < fans else ((235, 235, 235) if r < fans + 0.18 else rnd.choice(cols_other))
        shirt = tuple(int(c * 0.62) for c in shirt)
        d.rounded_rectangle([cx - 22, top + 26, cx + 22, h], 12, fill=shirt)
        sk = tuple(int(c * 0.7) for c in rnd.choice(SKIN))
        d.ellipse([cx - 12, top, cx + 12, top + 28], fill=sk)
        d.chord([cx - 12, top - 1, cx + 12, top + 24], 170, 370, fill=rnd.choice(HAIR))
        x += rnd.randint(40, 56)
    x = rnd.randint(-10, 10)
    while x < w + 20:
        if rnd.random() < 0.03:          # kursi kosong
            x += 64; continue
        cx = x + 32 + rnd.randint(-6, 6)
        stand = rnd.random() < 0.35
        top = (h - 150 if stand else h - 118) + rnd.randint(-6, 6)
        r = rnd.random()
        shirt = home if r < fans else ((245, 245, 245) if r < fans + 0.18 else rnd.choice(cols_other + [away]))
        shirt = tuple(max(0, min(255, int(c * rnd.uniform(0.82, 1.08)))) for c in shirt)
        sk = rnd.choice(SKIN)
        # badan
        bw = rnd.randint(40, 50)
        d.rounded_rectangle([cx - bw // 2, top + 34, cx + bw // 2, h - (6 if stand else 26)], 14, fill=shirt)
        # lengan terangkat atau di samping
        if rnd.random() < 0.28:
            for sx in (-1, 1):
                if rnd.random() < 0.7:
                    ax = cx + sx * (bw // 2 - 4)
                    d.line([ax, top + 44, ax + sx * rnd.randint(4, 14), top - rnd.randint(14, 34)], fill=shirt, width=11)
                    d.ellipse([ax + sx * 10 - 7, top - 40, ax + sx * 10 + 7, top - 24], fill=sk)
        # syal / bendera kecil
        if rnd.random() < 0.12:
            fx = cx + rnd.choice((-1, 1)) * 18
            d.line([fx, top + 30, fx, top - 46], fill=(60, 60, 60), width=3)
            d.rectangle([fx, top - 46, fx + 34, top - 34], fill=(200, 16, 46))
            d.rectangle([fx, top - 34, fx + 34, top - 22], fill=(245, 245, 245))
        # kepala dan rambut
        hr = rnd.randint(13, 16)
        d.ellipse([cx - hr, top + 2, cx + hr, top + 2 + hr * 2 + 4], fill=sk)
        if rnd.random() < 0.15:
            d.chord([cx - hr - 2, top - 2, cx + hr + 2, top + hr * 2], 180, 360, fill=rnd.choice([(200, 16, 46), (240, 240, 240), (24, 24, 30)]))
        else:
            d.chord([cx - hr, top, cx + hr, top + hr * 2 + 2], 170, 370, fill=rnd.choice(HAIR))
        x += rnd.randint(46, 60)
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    # gelap ke bawah (bayangan baris di depan)
    g = Image.linear_gradient("L").resize((w, h))
    dark = Image.new("RGB", (w, h), (10, 10, 14))
    im = Image.composite(dark, im, g.point(lambda v: int(v * 0.35)))
    return im


def boards():
    """Papan iklan fiktif, 6 panel x 512 px. Satu panel = 4 m."""
    items = [
        ("LIGA ANTAR-RT", (200, 16, 46), (255, 255, 255)),
        ("TEH MANIS SEGAR", (20, 120, 64), (255, 240, 200)),
        ("BAKSO JAYA", (230, 110, 20), (255, 255, 255)),
        ("FUTSAL KAMPUNG", (16, 34, 80), (255, 214, 64)),
        ("SEPATU KILAT", (245, 245, 245), (31, 95, 209)),
        ("INDONESIA JUARA", (255, 255, 255), (200, 16, 46)),
    ]
    W, H = 512, 96
    im = Image.new("RGB", (W * len(items), H))
    d = ImageDraw.Draw(im)
    for i, (t, bg, fg) in enumerate(items):
        x0 = i * W
        d.rectangle([x0, 0, x0 + W, H], fill=bg)
        if i == 5:
            d.rectangle([x0, 0, x0 + W, H // 2], fill=(200, 16, 46)); d.rectangle([x0, H // 2, x0 + W, H], fill=(255, 255, 255))
            fg = (16, 34, 80)
        d.rectangle([x0, 0, x0 + 6, H], fill=tuple(int(c * 0.6) for c in bg))
        size = 54
        f = ImageFont.truetype(FBI, size)
        while d.textlength(t, font=f) > W - 50:
            size -= 2; f = ImageFont.truetype(FBI, size)
        tw = d.textlength(t, font=f)
        d.text((x0 + (W - tw) / 2, H / 2), t, font=f, fill=fg, anchor="lm", stroke_width=2 if i == 5 else 0, stroke_fill=(255, 255, 255))
    return im


def banners():
    """Spanduk dukungan di pagar tribun."""
    texts = ["AYO KAMPUNG!", "GARUDA DI DADAKU", "JUARA!", "SATU NUSA", "KAMI BANGGA"]
    W, H = 400, 100
    im = Image.new("RGB", (W * len(texts), H))
    d = ImageDraw.Draw(im)
    for i, t in enumerate(texts):
        x0 = i * W
        red = i % 2 == 0
        d.rectangle([x0, 0, x0 + W, H], fill=(200, 16, 46) if red else (245, 245, 245))
        d.rectangle([x0, 0, x0 + W, 10], fill=(245, 245, 245) if red else (200, 16, 46))
        f = ImageFont.truetype(FB, 44)
        while d.textlength(t, font=f) > W - 30:
            f = ImageFont.truetype(FB, f.size - 2)
        d.text((x0 + W / 2, H / 2 + 4), t, font=f, fill=(255, 255, 255) if red else (200, 16, 46), anchor="mm")
    return im


def floor(base, seed=3, n=512):
    rnd = random.Random(seed)
    im = Image.new("RGB", (n, n), base)
    px = im.load()
    for y in range(n):
        for x in range(n):
            v = 1 + 0.035 * math.sin(x * 0.07 + math.sin(y * 0.031) * 2) + rnd.uniform(-0.025, 0.025)
            px[x, y] = tuple(max(0, min(255, int(c * v))) for c in base)
    return im.filter(ImageFilter.GaussianBlur(0.6))


for k in range(3):
    crowd(11 + k).save(f"{OUT}/penonton_{k}.png")
crowd(41, fans=0.35).save(f"{OUT}/penonton_3.png")
boards().save(f"{OUT}/papan_iklan.png")
banners().save(f"{OUT}/spanduk.png")
floor((40, 98, 184)).save(f"{OUT}/lantai_biru.png")
floor((40, 140, 78), seed=5, n=256).save(f"{OUT}/lantai_hijau.png")
print("OK", sorted(os.listdir(OUT)))
