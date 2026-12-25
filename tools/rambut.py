"""Mengolah rambut MakeHuman jadi rambut yang menipis ke pinggir (potongan fade) dan berlapis helai. Dipanggil bikin_pemain.py.

garis(P)   jarak bertanda ke garis rambut di kulit kepala: positif di dalam rambut
olah(...)  bentuk dan gambar tiap rambut; dua lapis helai di atas dasarnya digambar shader rambut.gdshader dari bentuk yang sama
Gambar: r terang helai, gb arah helai di peta UV (sudut dobel), a tinggi helai. Lapis dasar tampak di a > 0,30, lapis di atasnya
hanya di helai yang lebih tinggi; di pinggir rambut a turun, jadi tepinya habis per helai, bukan terpotong rata.
Warna titik: r = terbuka ke langit (0 di sela, 1 di puncak), g = tebal rambut (lapis helainya setinggi itu), b = jauh dari garis rambut."""
import numpy as np
from numba import njit
from scipy import ndimage as nd
from scipy.spatial import cKDTree

TH = np.radians([0, 20, 38, 52, 64, 74, 84, 96, 108, 125, 145, 180])      # keliling kepala: 0 dahi, 90 telinga, 180 tengkuk
TG = np.array([1.788, 1.788, 1.780, 1.752, 1.728, 1.698, 1.712, 1.722, 1.712, 1.672, 1.640, 1.632])
halus = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
satu = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def _y(p):
    return np.interp(np.arctan2(np.abs(p[:, 0]), p[:, 2] - .040), TH, TG)
def belakang(p):      # 0 di dahi, 1 di samping dan tengkuk
    return halus(np.radians(40), np.radians(70), np.arctan2(np.abs(p[:, 0]), p[:, 2] - .040))
class Kepala:
    def __init__(s, pos, ada):
        P = pos[ada]; P = P[(P[:, 1] > 1.58) & (np.abs(P[:, 0]) < .0785)][::3]; s.P = P; g = np.abs(P[:, 1] - _y(P)) < .0012; s.tepi = cKDTree(P[g]); s.t = cKDTree(P)
    def garis(s, p):
        return s.tepi.query(p)[0] * np.where(p[:, 1] > _y(p), 1, -1)
    def cukur(s, p):      # tebal cukuran rapat di kulit: langsung penuh di dahi, menipis panjang di samping dan tengkuk
        o = np.zeros(len(p), "f"); k = p[:, 1] > 1.60; q = p[k]; g = s.garis(q); b = belakang(q); telinga = halus(.0795, .0775, np.abs(q[:, 0])); o[k] = (halus(-.003, .010, g) * (1 - b) + halus(-.004, .036, g) ** .6 * b) * telinga; return o

# tebal: panjang tipisan dari garis rambut (dahi, samping); poni: rambut boleh turun sejauh ini di dahi; jambul: naiknya berkas helai
GAYA = {"short01": dict(tipis=(.020, .055), poni=.0, jambul=.0045, tegak=1.0), "short02": dict(tipis=(.014, .050), poni=.0, jambul=.0040, tegak=1.0),
        "short03": dict(tipis=(.010, .030), poni=.040, jambul=.0020, tegak=.95), "short04": dict(tipis=(.016, .040), poni=.0, jambul=.0025, tegak=1.0),
        "afro01": dict(tipis=(.012, .022), poni=.0, jambul=.0030, tegak=.9), "sisir01": dict(tipis=(.012, .030), poni=.0, jambul=.0015, tegak=1.0),
        "cepol01": dict(tipis=(.008, .012), poni=.0, jambul=.0, tegak=1.0), "kuncir01": dict(tipis=(.008, .012), poni=.0, jambul=.0, tegak=1.0)}

@njit(cache=True)
def _lic(der, ux, uy, m, n):      # derau diseret sepanjang arah helai
    h, w = der.shape; out = np.zeros((h, w), np.float32)
    for y in range(h):
        for x in range(w):
            if not m[y, x]: continue
            j = der[y, x]; c = 1.
            for sg in (-1., 1.):
                px, py = float(x), float(y); lx, ly = ux[y, x] * sg, uy[y, x] * sg
                for k in range(n):
                    px += lx; py += ly; a, b = int(py + .5), int(px + .5)
                    if a < 0 or b < 0 or a >= h or b >= w or not m[a, b]: break
                    j += der[a, b]; c += 1.; dx, dy = ux[a, b], uy[a, b]
                    if dx * lx + dy * ly < 0: dx, dy = -dx, -dy
                    lx, ly = dx, dy
            out[y, x] = j / c
    return out
def _rata(x, m):      # ranking 0..1: ambang apa pun langsung berarti luas tutupannya
    o = np.zeros_like(x); v = x[m]; o[m] = np.argsort(np.argsort(v)) / max(len(v) - 1, 1); return o
def arah(l, m):      # arah helai dari gambarnya sendiri
    g = nd.gaussian_filter(np.where(m, l, l[m].mean()), 1.0); gx, gy = nd.sobel(g, 1), nd.sobel(g, 0); t = nd.binary_erosion(m, iterations=3); gx, gy = gx * t, gy * t
    f = lambda a: nd.gaussian_filter(a, 7); xx, yy, xy = f(gx * gx), f(gy * gy), f(gx * gy); th = .5 * np.arctan2(2 * xy, xx - yy) + np.pi / 2; return th
def belah(o):      # tiap segitiga jadi empat
    T = o["T"]; E = np.sort(np.r_[T[:, :2], T[:, 1:], T[:, [2, 0]]], 1); e, inv = np.unique(E, axis=0, return_inverse=True); inv = inv.reshape(-1); n = len(o["P"]); k = len(T); a, b, c = inv[:k] + n, inv[k:2 * k] + n, inv[2 * k:] + n
    q = {x: np.r_[o[x], (o[x][e[:, 0]] + o[x][e[:, 1]]) / 2] for x in ("P", "N", "UV")}; q["N"] = satu(q["N"])
    j = np.linalg.norm(o["P"][e[:, 0]] - o["P"][e[:, 1]], axis=1)[:, None]; d = o["P"][e[:, 1]] - o["P"][e[:, 0]]; n0, n1 = o["N"][e[:, 0]], o["N"][e[:, 1]]      # titik tengah ikut lengkung permukaannya
    q["P"][n:] += (((d * n1).sum(1) - (d * n0).sum(1)) / 8)[:, None] * q["N"][n:] * (j < .03)
    q["T"] = np.concatenate([np.c_[T[:, 0], a, c], np.c_[T[:, 1], b, a], np.c_[T[:, 2], c, b], np.c_[a, b, c]]); return q
def ambil(img, uv):
    h, w = img.shape[:2]; return nd.map_coordinates(img, [np.clip(uv[:, 1] * h - .5, 0, h - 1), np.clip(uv[:, 0] * w - .5, 0, w - 1)], order=1)

def olah(nama, o, kep, l, a0, raster):
    G = GAYA[nama]; m = a0 > .05; L = l.shape[0]; rng = np.random.default_rng(3)
    th = arah(l, m); ux, uy = np.cos(th).astype("f4"), np.sin(th).astype("f4")
    lic = _lic(nd.gaussian_filter(rng.normal(size=(L, L)), .6).astype("f4"), ux, uy, m, 16); tajam = l - nd.gaussian_filter(np.where(m, l, l[m].mean()), 9)
    tinggi = _rata(_rata(tajam, m) * .55 + _rata(lic, m) * .75, m)
    if len(o["T"]) < 3400: o = belah(o)
    P, N = o["P"], satu(o["N"]); _, i = kep.t.query(P); q = kep.P[i]; s = kep.garis(q); b = belakang(q); jauh = np.linalg.norm(P - q, axis=1)
    lebar = G["tipis"][0] * (1 - b) + G["tipis"][1] * b; w = halus(-.002, 1, s / lebar) if nama not in ("cepol01", "kuncir01") else halus(-.004, .010, s) * .7 + .3
    if G["poni"]: w = np.maximum(w, (1 - b) * .85)
    w = np.where(jauh > .045, 1, w)      # cepol dan ekor kuda tidak ikut ditipiskan
    lump = ambil(nd.gaussian_filter(np.where(m, l, l[m].mean()), 5), o["UV"]); lump = np.clip((lump - .5) * 2, -1, 1)
    P2 = q + (P - q) * (w * G["tegak"])[:, None] + N * (.0012 + lump * G["jambul"] * np.minimum(w, 1) * (jauh < .045))[:, None]
    # peta: jarak ke garis rambut di tiap texel
    r, ada = raster(dict(P=P2, UV=o["UV"], T=o["T"]), np.c_[s, b, np.minimum(jauh, .1), q].astype("f4"), L); ix = nd.distance_transform_edt(~ada, return_distances=False, return_indices=True); r = r[ix[0], ix[1]]; s_, b_, j_, y_ = r[..., 0], r[..., 1], r[..., 2], r[..., 4]
    s_ = s_ + .0035 * (nd.gaussian_filter(rng.normal(size=(L, L)), 7) * 7 * 3.5449)      # garis rambut tidak lurus rata
    c = halus(-.0035, .0075, s_) * (1 - b_) + halus(-.001, .024, s_) * b_
    if G["poni"]: c = np.maximum(c, (1 - b_) * halus(1.788 - G["poni"], 1.788 - G["poni"] + .016, y_))
    c = np.where(j_ > .045, 1, c) * halus(.12, .80, a0)
    A = np.clip(.34 + .66 * (tinggi + 1.2 * (c - 1)), 0, 1) * m
    ll = np.clip(l * .30 + .35 * _rata(tajam, m) + .35 * _rata(lic, m), 0, 1)      # terang helai; belang besar di foto aslinya dikurangi
    dalam = nd.distance_transform_edt(~m, return_distances=False, return_indices=True)
    gmb = np.dstack([ll, .5 + .5 * np.cos(2 * th), .5 + .5 * np.sin(2 * th)])[dalam[0], dalam[1]]; gmb = (np.clip(np.dstack([gmb, A]), 0, 1) * 255 + .5).astype("u1")
    buka = np.clip(.35 + .65 * np.minimum(w, 1), 0, 1)
    return dict(P=P2, N=N, UV=o["UV"], T=o["T"], C=np.c_[buka * .7, np.where(jauh > .045, .25, np.clip(w, 0, 1)), np.clip(s / .03, 0, 1), np.ones(len(P))]), gmb
