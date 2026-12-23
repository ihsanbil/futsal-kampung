"""Tekstur lapangan semen kampung, semuanya dihitung (tidak ada foto dari luar). python3 tools/bikin_retak.py
assets/semen/
  halus_a.jpg   2048, berulang tiap 2,6 m : warna semen berpori (abu 0.5 = netral)
  halus_n.png   2048, berulang tiap 2,6 m : rg normal, b kekasaran, a rongga
  retak.png     2048, berulang tiap 11 m  : r retakan, g terkelupas, b noda, a cat yang aus
  retak_n.png   2048, berulang tiap 11 m  : rg normal retakan dan kelupasan
  peta.png      3072x1792, sekali untuk 48x28 m (pengganti vertex painting) : r cekungan air, g lumut, b karet ban, a tambalan"""
import os
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw
os.makedirs('assets/semen', exist_ok=True)
N = 2048
rng = np.random.default_rng(9)
hl = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def bising(beta, lo=1, hi=1024, h=N, w=N):
    f = np.fft.fft2(rng.standard_normal((h, w))); r = np.hypot(*np.meshgrid(np.fft.fftfreq(w) * w, np.fft.fftfreq(h) * w))
    x = np.fft.ifft2(f * np.where((r >= lo) & (r <= hi), np.maximum(r, 1) ** -beta, 0)).real
    a, b = np.percentile(x, [.5, 99.5]); return np.clip((x - a) / (b - a), 0, 1)
def arah(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.sqrt(gx * gx + gy * gy + 1); return -gx / n * .5 + .5, -gy / n * .5 + .5
def simpan(nama, *k): Image.fromarray((np.clip(np.stack(k, -1), 0, 1) * 255 + .5).astype('u1')).save('assets/semen/' + nama)
# ---- semen berpori: kerikil, pori, sapuan
butir = bising(.35, 90, 700); besar = bising(1.3, 3, 60); pasir = bising(0, 300, 1024)
pori = np.zeros((N, N))
for n, r0, r1 in ((2600, 1.2, 3.0), (420, 3, 6.5)):
    t = Image.new('L', (N, N)); d = ImageDraw.Draw(t)
    for px, py, r in zip(rng.random(n) * N, rng.random(n) * N, rng.uniform(r0, r1, n)):
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -9 < px + ox < N + 9 and -9 < py + oy < N + 9: d.ellipse((px + ox - r, py + oy - r * .8, px + ox + r, py + oy + r * .8), fill=255)
    pori = np.maximum(pori, nd.gaussian_filter(np.asarray(t) / 255., .7, mode='wrap'))
kerikil = hl(.62, .8, bising(.9, 40, 260))
sapu = nd.gaussian_filter1d(bising(0, 200, 1024), 22, axis=1, mode='wrap'); sapu = (sapu - sapu.mean()) / sapu.std()
t = .5 * butir + .5 * besar + .16 * kerikil - 1.0 * pori + .035 * sapu + .12 * pasir
a = .5 + .16 * (butir - .5) + .22 * (besar - .5) + .07 * kerikil - .26 * pori + .10 * (pasir - .5)
w = np.stack([a * 1.02, a, a * .965], -1) + (bising(1.5, 2, 40)[..., None] - .5) * np.array([.05, .015, -.03])
Image.fromarray((np.clip(w, 0, 1) * 255).astype('u1')).save('assets/semen/halus_a.jpg', quality=93)
nx, ny = arah(nd.gaussian_filter(t, .6, mode='wrap'), 2.6)
simpan('halus_n.png', nx, ny, .80 + .14 * (butir - .5) - .16 * kerikil + .15 * pori, 1 - .8 * pori)
# ---- retakan
y, x = np.mgrid[0:N, 0:N] / N
gx = (bising(1.9) - .5) * .11 + (bising(1.15, 14) - .5) * .022; gy = (bising(1.9) - .5) * .11 + (bising(1.15, 14) - .5) * .022
Q = np.stack([(x + gx).ravel(), (y + gy).ravel()], -1)
def tepi(n):      # jarak ke batas sel terdekat, menyambung di tepi gambar
    p = rng.random((n, 2)); q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    _, i = cKDTree(q).query(Q, k=2, workers=-1); a, b = q[i[:, 0]], q[i[:, 1]]; u = (b - a) / np.linalg.norm(b - a, axis=1)[:, None]
    return np.abs(((Q - (a + b) / 2) * u).sum(1)).reshape(N, N)
tebal = .5 + bising(1.4, 3, 60)
b = (1 - hl(.0002, .0016, tepi(13) / tebal)) * hl(.44, .56, bising(1.7, 1, 24))
k = (1 - hl(.0001, .0008, tepi(70) / tebal)) * hl(.56, .66, bising(1.6, 2, 30)) * .8
retak = np.clip(nd.gaussian_filter(np.maximum(b, k), .55, mode='wrap') * 1.3, 0, 1)
kupas = hl(.70, .725, bising(1.55, 2) * .8 + bising(.9, 30) * .2)
aus = bising(.95, 8, 700) * .55 + bising(1.7, 2, 40) * .45
simpan('retak.png', retak, kupas, bising(1.7), aus)
nx, ny = arah(nd.gaussian_filter(-1.0 * retak - .55 * nd.gaussian_filter(kupas, 1.2, mode='wrap') + .25 * kupas * bising(.4, 60), .8, mode='wrap'), 2.2)
Image.fromarray((np.stack([nx, ny, np.full((N, N), .5)], -1) * 255).astype('u1')).save('assets/semen/retak_n.png')
# ---- peta sekali pakai untuk seluruh lapangan, 64 titik per meter
W, H = 3072, 1792; M = 64.
X, Y = np.meshgrid((np.arange(W) + .5) / M - 24, (np.arange(H) + .5) / M - 14)
g1, g2, g3 = bising(1.8, 2, 80, H, W), bising(1.3, 6, 500, H, W), bising(.9, 30, 900, H, W)
air = np.zeros((H, W))
for cx, cy, rx, ry, a_ in ((-12.5, -8.2, 3.0, 1.1, .1), (7.2, 8.6, 3.6, 1.0, -.06), (15.8, -6.4, 1.6, 1.0, .5), (-4.6, 4.3, 1.5, .75, .3), (-18.3, 5.2, 1.3, 2.0, 0), (2.4, -10.9, 2.6, .8, 0), (20.8, 9.4, 1.8, 1.2, .3), (10.2, .6, .95, .5, -.4)):
    u, v = X - cx, Y - cy; u, v = u * np.cos(a_) + v * np.sin(a_), v * np.cos(a_) - u * np.sin(a_)
    air = np.maximum(air, 1 - np.hypot(u / rx, v / ry) * .62)
air = np.clip(air + (g1 - .5) * .55 + (g2 - .5) * .22 - .12, 0, 1)
pinggir = np.minimum(20.5 - np.abs(X), 10.5 - np.abs(Y))      # jarak dari tepi semen
lumut = hl(1.6, -.2, pinggir + (g1 - .5) * 3.2) * hl(.38, .62, g2 * .7 + g3 * .3) * .95 + hl(.72, .8, g2) * hl(3.6, 1, pinggir) * .4
karet = Image.new('L', (W, H)); d = ImageDraw.Draw(karet)
def jejak(titik, lebar, isi):      # satu alur ban motor: dua garis kembang ban
    p = np.array(titik, float); s = np.linspace(0, len(p) - 1, 400); c = np.stack([nd.map_coordinates(p[:, i], [s], order=2, mode='nearest') for i in (0, 1)], 1)
    q = (c + [24, 14]) * M; u = np.gradient(q, axis=0); u = np.stack([-u[:, 1], u[:, 0]], 1) / (np.linalg.norm(u, axis=1)[:, None] + 1e-6)
    for o in (-lebar * .3, lebar * .3): d.line([tuple(z) for z in q + u * o * M], fill=isi, width=max(2, int(lebar * .28 * M)))
jejak([(-24, -9.5), (-17, -8.4), (-9, -4.5), (-2, -5.6), (5, -11), (7, -14)], .09, 150); jejak([(24, 3.5), (18, 4.6), (12, 8.2), (4, 9.6), (-6, 12)], .09, 120)
jejak([(13, -14), (13.6, -9), (17.5, -5), (24, -4)], .085, 110)
for _ in range(240):      # gesekan sol sepatu, paling ramai di depan gawang dan tengah
    c = [(-16.5, 0), (16.5, 0), (0, 0)][rng.integers(3)] + rng.normal(size=2) * [3.2, 3.4]; an, l = rng.random() * 6.28, rng.uniform(.12, .55); q = (c + [24, 14]) * M
    e = [np.cos(an) * l * M, np.sin(an) * l * M]; m_ = rng.uniform(-9, 9); d.line([tuple(q), (q[0] + e[0] * .5 + m_, q[1] + e[1] * .5 - m_), (q[0] + e[0], q[1] + e[1])], fill=int(rng.uniform(50, 150)), width=int(rng.uniform(2, 5)))
karet = nd.gaussian_filter(np.asarray(karet) / 255., .9) * (.35 + .65 * hl(.3, .6, g3 * .6 + g2 * .4))
tambal = np.zeros((H, W))
for cx, cy, rx, ry, a_, v_ in ((-7.5, 6.6, 1.5, .8, .15, 1), (4.8, -5.2, 1.1, 1.3, -.2, .75), (13.4, 4.8, 1.9, .7, .35, 1), (-15.2, -2.8, .9, .9, .6, .8), (-1.6, -8.4, 2.1, .55, 0, .9), (18.2, 1.9, .7, 1.2, .1, 1)):
    u, v = X - cx, Y - cy; u, v = u * np.cos(a_) + v * np.sin(a_), v * np.cos(a_) - u * np.sin(a_)
    tambal = np.maximum(tambal, v_ * hl(1.05, .98, ((np.abs(u) / rx) ** 5 + (np.abs(v) / ry) ** 5) ** .2 + (g2 - .5) * .22 + (g3 - .5) * .08))
simpan('peta.png', air, lumut, karet, tambal)
