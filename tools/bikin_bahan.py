"""Tekstur bahan bangunan, daun, dan langit, semuanya dihitung (tidak ada foto dari luar).
Usage: python3 tools/bikin_bahan.py assets/bahan
Hasil: warna.png dan rupa.png (N lapis ditumpuk ke bawah), daun.png, pelepah.png, langit_*.jpg
rupa: rg = arah permukaan (normal), b = kekasaran."""
import sys, os
import numpy as np
from scipy import ndimage as nd
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
N = 1024
rng = np.random.default_rng(4)

def bising(beta=1.6, lo=1, hi=512, sx=1.0, sy=1.0):
    """Derau fraktal yang menyambung di tepi, 0..1."""
    f = np.fft.fft2(rng.standard_normal((N, N)))
    fy, fx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing="ij")
    r = np.hypot(fx * sx, fy * sy)
    a = np.where((r >= lo) & (r <= hi), np.maximum(r, 1.0) ** -beta, 0)
    x = np.fft.ifft2(f * a).real
    lo_, hi_ = np.percentile(x, [0.5, 99.5])
    return np.clip((x - lo_) / (hi_ - lo_), 0, 1)

def halus(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def arah(h, kuat):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * kuat
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * kuat
    n = np.sqrt(gx * gx + gy * gy + 1)
    return -gx / n * 0.5 + 0.5, -gy / n * 0.5 + 0.5

def lapis(warna, h, kuat, kasar):
    """warna dinormalkan: 0.5 abu = warna titik apa adanya."""
    if warna.ndim == 2:
        warna = np.stack([warna] * 3, -1)
    nx, ny = arah(h, kuat)
    return np.clip(warna, 0, 1), np.stack([nx, ny, np.clip(kasar * np.ones((N, N)), 0, 1)], -1)

def retak(n, tebal):
    """Garis retak rambut: batas sel Voronoi yang digoyang derau."""
    p = rng.random((n, 2)) * N
    p = np.concatenate([p + [i * N, j * N] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    from scipy.spatial import cKDTree
    y, x = np.mgrid[0:N, 0:N].astype(float)
    y += (bising(1.8, 2, 90) - 0.5) * 130; x += (bising(1.8, 2, 90) - 0.5) * 130
    d, _ = cKDTree(p).query(np.stack([y.ravel(), x.ravel()], 1), k=2, workers=-1)
    return 1 - halus(0, tebal, (d[:, 1] - d[:, 0]).reshape(N, N))

L = []
yy, xx = np.mgrid[0:N, 0:N] / N

# 0 plester bercat: sapuan rol, noda air turun, cat mengelupas
b1, b2, b3 = bising(1.9), bising(1.2, 6), bising(0.5, 60)
turun = bising(1.7, 2, 300, 1.0, 9.0)
kup = halus(0.70, 0.735, bising(1.75, 5) * 0.75 + b2 * 0.25)
tepi = np.clip(nd.gaussian_filter(kup, 3, mode="wrap") * 1.5 - kup * 1.5, 0, 1)
r = retak(7, 2.2) * halus(0.45, 0.7, bising(2, 1))
c = 0.5 + (b1 - 0.5) * 0.10 + (b2 - 0.5) * 0.08 + (b3 - 0.5) * 0.05 - halus(0.55, 1, turun) * 0.13
c = np.stack([c, c, c], -1)
semen = np.stack([0.46 + (b2 - 0.5) * 0.2] * 3, -1) * [1.0, 0.95, 0.88]
c = c * (1 - kup[..., None] * 0.8) + semen * kup[..., None] * 0.8 - (tepi * 0.12 + r * 0.2)[..., None]
L.append(lapis(c, b3 * 0.25 + b2 * 0.5 - kup * 0.55 - r * 0.5, 5.0, 0.86 + kup * 0.1))

# 1 semen/aspal lapangan: butir halus, bekas gesekan, retak rambut
b1, b2, b3 = bising(1.8), bising(1.1, 8), bising(0.15, 130)
r = retak(9, 2.0) * halus(0.4, 0.7, bising(2, 1))
gesek = halus(0.80, 0.97, bising(1.1, 3, 400, 7.0, 1.0)) * halus(0.4, 0.8, bising(1.8, 2))
c = 0.5 + (b1 - 0.5) * 0.16 + (b2 - 0.5) * 0.10 + (b3 - 0.5) * 0.16 - r * 0.22 - gesek * 0.09
L.append(lapis(c, b3 * 0.55 + b2 * 0.5 - r * 0.8, 3.6, 0.80 + (b2 - 0.5) * 0.25 - gesek * 0.12))

# 2 genteng tanah liat: 8 x 8 genteng tiap ulangan, bentuk S
k = 8
bar = np.floor(yy * k); gy_ = (yy * k) % 1.0
gx_ = (xx * k + 0.5 * (bar % 2)) % 1.0
kol = np.floor(xx * k + 0.5 * (bar % 2)) % k
acak = rng.random((k, k))[bar.astype(int), kol.astype(int)]
bentuk = np.sin(gx_ * 2 * np.pi) * 0.5 + 0.5
h = bentuk * 0.6 + gy_ * 0.7
b1, b2 = bising(1.7, 3), bising(0.7, 30)
lumut = halus(0.62, 0.85, bising(1.8, 3)) * (1 - gy_ * 0.6)
c = (0.42 + acak * 0.2 + (b1 - 0.5) * 0.18 + (b2 - 0.5) * 0.10) * (0.62 + 0.38 * halus(0.0, 0.22, gy_)) * (0.72 + 0.36 * bentuk)
c = np.stack([c, c, c], -1) * (1 - lumut[..., None] * 0.45) + np.array([0.25, 0.31, 0.2]) * lumut[..., None] * 0.45
L.append(lapis(c, h * 16 + b2 * 0.6, 1.0, 0.85))

# 3 papan kayu: papan tegak lurus v, serat sepanjang u
k = 6
pap = np.floor(yy * k).astype(int); gy_ = (yy * k) % 1.0
acak = rng.random(k)[pap]
serat = bising(1.15, 2, 512, 14.0, 1.0); b1 = bising(1.7)
sela = 1 - halus(0.0, 0.035, np.minimum(gy_, 1 - gy_))
c = 0.38 + acak * 0.2 + (serat - 0.5) * 0.34 + (b1 - 0.5) * 0.12 - sela * 0.3
L.append(lapis(np.stack([c * 1.03, c, c * 0.95], -1), serat * 0.8 - sela * 3, 3.0, 0.78))

# 4 seng gelombang berkarat
gel = np.sin(xx * 2 * np.pi * 14)
kar = halus(0.55, 0.75, bising(1.7, 2, 400, 2.5, 1.0) * 0.8 + bising(0.8, 30) * 0.2)
c = 0.5 + gel * 0.05 + (bising(1.5, 3, 300, 5, 1) - 0.5) * 0.14
c = np.stack([c, c, c], -1) * (1 - kar[..., None]) + np.array([0.42, 0.25, 0.15]) * (0.7 + 0.6 * bising(1, 10)[..., None]) * kar[..., None]
L.append(lapis(c, gel * 9 + kar * 0.5 * bising(0.8, 30), 1.0, 0.45 + kar * 0.45))

# 5 kain terpal: tenunan dan lipatan
b1 = bising(2.1, 1, 60)
ten = (np.sin(xx * 2 * np.pi * 170) * np.sin(yy * 2 * np.pi * 170)) * 0.5 + 0.5
c = 0.5 + (b1 - 0.5) * 0.18 + (ten - 0.5) * 0.05
L.append(lapis(c, b1 * 26 + ten * 0.3, 1.0, 0.85))

# 6 tanah dan kulit batang: kasar, bergurat
b1, b2 = bising(1.3, 3, 512, 4.0, 1.0), bising(0.9, 12)
c = 0.5 + (b1 - 0.5) * 0.36 + (b2 - 0.5) * 0.2
L.append(lapis(c, b1 * 2.2 + b2 * 0.7, 3.0, 0.95))

# 7 cat minyak di besi dan tiang: hampir rata
b1, b2 = bising(1.8), bising(0.9, 20)
c = 0.5 + (b1 - 0.5) * 0.08 + (b2 - 0.5) * 0.05
L.append(lapis(c, b2 * 0.3, 2.0, 0.42 + (b1 - 0.5) * 0.2))

u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
Image.fromarray(np.concatenate([u8(a) for a, _ in L])).save(OUT + "/warna.png")
Image.fromarray(np.concatenate([u8(b) for _, b in L])).save(OUT + "/rupa.png")
print("lapis", len(L), "rata warna", [round(float(a.mean()), 2) for a, _ in L])

# ------------------------------------------------------------------ daun
def daun(im, x, y, sudut, p, l, w):
    d = ImageDraw.Draw(im)
    t = np.linspace(0, 1, 14)
    lb = np.sin(np.pi * t ** 0.8) * l
    ca, sa = np.cos(sudut), np.sin(sudut)
    kiri = [(x + ca * p * a - sa * b, y + sa * p * a + ca * b) for a, b in zip(t, lb)]
    kanan = [(x + ca * p * a + sa * b, y + sa * p * a - ca * b) for a, b in zip(t, lb)]
    tua = tuple(int(v * 0.78) for v in w[:3]) + (255,)
    d.polygon(kiri + kiri[::-1][:1] + [(x + ca * p * a, y + sa * p * a) for a in t[::-1]], fill=w)
    d.polygon(kanan + [(x + ca * p * a, y + sa * p * a) for a in t[::-1]], fill=tua)
    d.line([(x, y), (x + ca * p * 0.95, y + sa * p * 0.95)], fill=tuple(min(255, int(v * 1.25)) for v in w[:3]) + (255,), width=3)

M = 1024
im = Image.new("RGBA", (M, M), (52, 78, 30, 0))
for lap in range(3):
    for i in range(150):
        a = rng.random() * 2 * np.pi; rr = np.sqrt(rng.random()) * M * 0.40
        x, y = M / 2 + np.cos(a) * rr, M / 2 + np.sin(a) * rr
        g = 0.42 + 0.24 * lap + rng.random() * 0.16
        w = (int((88 + rng.random() * 34) * g), int((128 + rng.random() * 26) * g), int((48 + rng.random() * 14) * g), 255)
        daun(im, x, y, a + rng.normal() * 0.8, 70 + rng.random() * 45, 15 + rng.random() * 8, w)
im.save(OUT + "/daun.png")

# pelepah kelapa: tulang tengah sepanjang u, anak daun menyirip
im = Image.new("RGBA", (1024, 512), (60, 82, 34, 0))
d = ImageDraw.Draw(im)
for i in range(74):
    t = i / 73
    x = 20 + t * 930
    pj = 236 * (np.sin(np.pi * (0.10 + 0.86 * t)) ** 0.6)
    for s in (-1, 1):
        g = 0.72 + rng.random() * 0.4
        w = (int(98 * g), int(128 * g), int(50 * g), 255)
        q = pj * (0.88 + rng.random() * 0.14); dx = q * (0.42 + 0.3 * t) + rng.normal() * 7
        d.polygon([(x - 5, 256), (x + 5, 256), (x + dx * 0.55 + 4, 256 + s * q * 0.6), (x + dx, 256 + s * q), (x + dx * 0.5 - 3, 256 + s * q * 0.6)], fill=w)
d.line([(0, 256), (1000, 256)], fill=(150, 140, 78, 255), width=9)
im.save(OUT + "/pelepah.png")

# ------------------------------------------------------------------ langit (panorama)
def langit(nama, puncak, tengah, ufuk, awan_terang, awan_gelap, banyak, sinar):
    H, W = 768, 1536
    el = (0.5 - (np.arange(H) + 0.5) / H) * np.pi           # +pi/2 atas
    az = (np.arange(W) + 0.5) / W * 2 * np.pi - np.pi
    E, A = np.meshgrid(el, az, indexing="ij")
    t = np.clip(np.sin(E), 0, 1)[..., None]
    c = np.array(ufuk) * (1 - halus(0, 0.22, t)) + np.array(tengah) * halus(0, 0.22, t)
    c = c * (1 - halus(0.15, 0.95, t)) + np.array(puncak) * halus(0.15, 0.95, t)
    arah_ = np.stack([np.cos(E) * np.sin(A), np.sin(E), -np.cos(E) * np.cos(A)], -1)
    s = np.clip((arah_ * sinar).sum(-1), 0, 1)
    c = c + (s ** 6)[..., None] * np.array([0.30, 0.17, 0.05]) + (s ** 60)[..., None] * np.array([0.5, 0.33, 0.15])
    # awan pada bidang datar di atas kepala
    k = 1.0 / np.maximum(np.sin(E), 0.05)
    px, py = arah_[..., 0] * k * 70, arah_[..., 2] * k * 70
    n = bising(1.75, 2, 512); n2 = bising(1.55, 5, 512)
    amb = lambda im_, dx=0.0: nd.map_coordinates(im_, [(py + dx) % N, (px * 0.7 + dx) % N], order=1, mode="grid-wrap")
    v = amb(n) * 0.7 + amb(n2) * 0.3
    v2 = amb(n, 14.0) * 0.7 + amb(n2, 14.0) * 0.3
    a = halus(1 - banyak, 1 - banyak + 0.22, v) * halus(0.03, 0.2, np.sin(E))
    terang = np.clip(0.55 + (v - v2) * 3.2 + s * 0.35, 0, 1)[..., None]
    aw = np.array(awan_gelap) * (1 - terang) + np.array(awan_terang) * terang
    c = c * (1 - a[..., None] * 0.86) + aw * a[..., None] * 0.86
    c = np.where((E < 0)[..., None], np.array(ufuk) * 0.62 * (1 - halus(0, 0.6, -E)[..., None] * 0.5), c)
    Image.fromarray(u8(c)).save(OUT + "/" + nama, quality=92)

# arah matahari = kebalikan arah sinar pada _lights: putar x -30, y -52
ex, ey = np.radians(30), np.radians(-52)
sinar = np.array([np.cos(ex) * np.sin(ey), np.sin(ex), np.cos(ex) * np.cos(ey)])
langit("langit_sore.jpg", (0.20, 0.36, 0.62), (0.55, 0.64, 0.74), (0.93, 0.74, 0.56), (1.0, 0.91, 0.80), (0.55, 0.52, 0.60), 0.52, sinar)
