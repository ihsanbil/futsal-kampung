#!/usr/bin/env python3
"""Melukis sebelas corak bola, jahitannya (normal), dan gambar kecilnya untuk toko.
python3 tools/bikin_bola.py assets/bola   lalu impor ulang proyeknya."""
import sys
import numpy as np
from PIL import Image

W, H = 2048, 1024
t = (1 + 5 ** .5) / 2
ico = np.array([p for a in (-1, 1) for b in (-t, t) for p in ((0, a, b), (a, b, 0), (b, 0, a))], float)
ico /= np.linalg.norm(ico[0])
sisi = np.min([np.linalg.norm(ico[0] - v) for v in ico[1:]])
segi = [(a + b + c) for i, a in enumerate(ico) for j, b in enumerate(ico[i + 1:], i + 1) for c in ico[j + 1:]
        if max(np.linalg.norm(a - b), np.linalg.norm(b - c), np.linalg.norm(a - c)) < sisi * 1.05]
segi = np.array(segi) / np.linalg.norm(segi[0])


def lin(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def halus(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def campur(a, b, k):
    return a * (1 - k[..., None]) + b * k[..., None]


def pola(d):
    """d: arah (…,3). Mengembalikan: isi pentagon 0..1, jahitan 0..1, urutan panel terdekat."""
    p = d @ ico.T * 1.0
    s = d @ segi.T * 0.9882        # pentagon sedikit lebih kecil dari heksagon
    semua = np.concatenate([p * 1.0 - 0.0, s + 0.0225], -1)
    urut = np.sort(semua, -1)
    beda = urut[..., -1] - urut[..., -2]
    di = np.argmax(semua, -1)
    return (di < 12).astype(float), 1 - halus(0.0, 0.016, beda), di


def bintik(d, skala, benih):
    """Derau halus di permukaan bola."""
    r = np.random.default_rng(benih)
    out = np.zeros(d.shape[:-1])
    for o in range(5):
        f = r.normal(size=(6, 3)) * skala * 1.9 ** o
        out += np.sin(d @ f.T + r.uniform(0, 6.28, 6)).mean(-1) * 0.55 ** o
    return np.clip(out * 0.9 + 0.5, 0, 1)


def corak(n, d):
    pen, jahit, di = pola(d)
    putih = lin("f3f4f6")
    y = d[..., 1]
    lon = np.arctan2(d[..., 2], d[..., 0])
    dekat = np.max(d @ ico.T, -1)
    o = np.ones(d.shape)
    if n == 0:                                   # klasik
        c = campur(o * putih, o * lin("17181c"), pen)
    elif n == 1:                                 # merah putih
        c = campur(o * putih, o * lin("d01024"), np.maximum(pen, halus(0.02, 0.05, np.sin(y * 9 + d[..., 0] * 2) - 0.86) * (1 - pen)))
    elif n == 2:                                 # neon
        c = campur(o * lin("10151c"), o * lin("26f0c0"), np.maximum(pen * halus(0.955, 0.965, dekat), halus(0.0, 0.01, 0.012 - np.abs(dekat - 0.93))))
    elif n == 3:                                 # api
        k = np.clip(bintik(d, 2.4, 3) * 1.5 - 0.42, 0, 1)
        c = campur(o * lin("2a0d08"), o * lin("ff5a12"), halus(0.25, 0.6, k))
        c = campur(c, o * lin("ffd23a"), halus(0.62, 0.92, k))
    elif n == 4:                                 # emas
        c = campur(o * lin("e2ac34"), o * lin("7a4c0c"), pen) * (0.9 + 0.2 * bintik(d, 9, 4))[..., None]
    elif n == 5:                                 # batik kawung
        a = np.abs(np.sin(lon * 6)) * np.abs(np.cos(np.arcsin(np.clip(y, -1, 1)) * 6))
        c = campur(o * lin("4a2412"), o * lin("e8cf9c"), halus(0.42, 0.5, a))
        c = campur(c, o * lin("8a3d14"), halus(0.86, 0.92, a))
    elif n == 6:                                 # galaksi
        k = bintik(d, 2.0, 8)
        c = campur(o * lin("0c0a24"), o * lin("6b2fd0"), halus(0.4, 0.75, k))
        c = campur(c, o * lin("22b8ff"), halus(0.7, 0.98, k))
        r = np.random.default_rng(5).normal(size=(260, 3))
        r /= np.linalg.norm(r, axis=1, keepdims=True)
        c = campur(c, o, halus(0.99972, 0.99992, np.max(d @ r.T, -1)))
    elif n == 7:                                 # daun
        a = np.abs(np.sin(lon * 3 + y * 5)) * np.abs(np.sin(lon * 3 - y * 5))
        c = campur(o * putih, o * lin("1f9a4a"), halus(0.3, 0.4, a))
        c = campur(c, o * lin("0f5a2a"), pen)
    elif n == 8:                                 # karbon
        a = ((np.floor(lon / np.pi * 40) + np.floor(np.arcsin(np.clip(y, -1, 1)) / np.pi * 40)) % 2)
        c = campur(o * lin("23262c"), o * lin("33373f"), a)
        c = campur(c, o * lin("ff7a1a"), pen * halus(0.945, 0.955, dekat))
    elif n == 9:                                 # es
        k = bintik(d, 4.0, 12)
        c = campur(o * lin("eaf8ff"), o * lin("58c4f0"), halus(0.45, 0.8, k))
        c = campur(c, o * lin("1c6fb0"), pen * 0.8)
    else:                                        # panda: panel hitam putih, wajah panda empat sisi, digambar sendiri
        hitam = lin("1b1c20")
        c = campur(o * lin("f7f5ef"), o * hitam, pen)
        for lon0 in (0.0, np.pi / 2, np.pi, 3 * np.pi / 2):
            f = np.array([np.sin(lon0), 0.05, np.cos(lon0)])
            f = f / np.linalg.norm(f)
            kanan = np.cross(np.array([0.0, 1.0, 0.0]), f)
            kanan = kanan / np.linalg.norm(kanan)
            atas = np.cross(f, kanan)
            muka = d @ f
            x = (d @ kanan) / np.maximum(muka, 0.2)
            y = (d @ atas) / np.maximum(muka, 0.2)
            hidup = halus(0.45, 0.62, muka)
            def elips(cx, cy, rx, ry, putar=0.0):
                px, py = x - cx, y - cy
                qx = px * np.cos(putar) + py * np.sin(putar)
                qy = -px * np.sin(putar) + py * np.cos(putar)
                return halus(1.06, 0.88, np.sqrt((qx / rx) ** 2 + (qy / ry) ** 2)) * hidup
            for s in (-1.0, 1.0):
                c = campur(c, o * hitam, elips(s * 0.54, 0.48, 0.27, 0.27))                    # telinga
                c = campur(c, o * lin("f2b8c6"), elips(s * 0.48, -0.22, 0.15, 0.10) * 0.75)    # pipi
                c = campur(c, o * hitam, elips(s * 0.28, 0.08, 0.14, 0.23, s * 0.45))          # bercak mata
                c = campur(c, o * lin("ffffff"), elips(s * 0.28, 0.12, 0.062, 0.062))          # mata
                c = campur(c, o * hitam, elips(s * 0.28, 0.12, 0.032, 0.032))
            c = campur(c, o * hitam, elips(0.0, -0.18, 0.13, 0.085))                           # hidung
            c = campur(c, o * hitam, elips(0.0, -0.34, 0.16, 0.045) * 0.85)                    # mulut
    gelap = np.where((c @ np.array([.3, .6, .1])) > 0.25, 0.55, 1.6)
    return np.clip(campur(c, c * gelap[..., None], jahit * 0.75), 0, 1)


def arah():
    v, u = np.mgrid[0:H, 0:W]
    lat = np.pi * (0.5 - (v + .5) / H)
    lon = 2 * np.pi * (u + .5) / W
    # urutan titik SphereMesh Godot: u=0 di +Z, bertambah ke +X
    return np.stack([np.cos(lat) * np.sin(lon), np.sin(lat), np.cos(lat) * np.cos(lon)], -1)


def ikon(n, s=160):
    q = s * 2
    y, x = np.mgrid[0:q, 0:q]
    x = (x + .5) / q * 2.08 - 1.04
    y = 1.04 - (y + .5) / q * 2.08
    r = x * x + y * y
    z = np.sqrt(np.clip(1 - r, 0, 1))
    a, b = 0.5, 0.35
    N = np.stack([x, y, z], -1)
    R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]) @ np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    c = corak(n, N @ R.T)
    L = np.array([-0.45, 0.62, 0.64])
    k = 0.34 + 0.8 * np.clip(N @ L, 0, 1)
    hl = np.clip(N @ (np.array([-0.3, 0.42, 0.86])), 0, 1) ** 40 * 0.45
    tepi = np.clip(1 - z, 0, 1)[..., None] ** 3 * np.array([0.2, 0.55, 0.8]) * 0.7
    c = np.clip(c * k[..., None] + hl[..., None] + tepi, 0, 1)
    al = halus(1.0, 0.985, np.sqrt(r))
    im = Image.fromarray((np.dstack([c, al]) * 255).astype("uint8"), "RGBA")
    return im.resize((s, s), Image.LANCZOS)


out = sys.argv[1]
d = arah()
kecil = Image.new("RGBA", (160 * 5, 480))
for n in range(11):
    Image.fromarray((corak(n, d) * 255).astype("uint8")).save(f"{out}/bola{n}.png", optimize=True)
    kecil.paste(ikon(n), (160 * (n % 5), 160 * (n // 5)))
kecil.save(f"{out}/ikon.png", optimize=True)
_, j, _ = pola(d)
ti = -j
gx = (np.roll(ti, -1, 1) - np.roll(ti, 1, 1)) * 1.3 * W / 512 / np.maximum(0.25, np.cos(np.pi * (0.5 - (np.arange(H) + .5) / H)))[:, None]
gy = np.gradient(ti, axis=0) * 2.6 * H / 256
nm = np.stack([-gx, gy, np.ones_like(gx)], -1)
nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
Image.fromarray(((nm * .5 + .5) * 255).astype("uint8")).save(f"{out}/jahitan.png", optimize=True)
