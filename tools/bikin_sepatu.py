#!/usr/bin/env python3
"""Sepuluh bentuk sepatu rancangan sendiri (tanpa merek): assets/sepatu.glb, assets/pemain/sepatu_isi.png, assets/pemain/sepatu_lekuk.png.

    python tools/bikin_sepatu.py        (numpy, scipy, Pillow; perlu assets/pemain.glb dan assets/perlengkapan.glb)

Tiap sepatu dijahit seperti sepatu sungguhan: jejak kaki F(s) mengelilingi sol, lingkar kerah dan bukaan tali C(s) di atasnya,
dan kulitnya selembar kain (s, v) di antara keduanya. Panel, jahitan, dan lubangnya dilukis di lembar yang sama dalam satuan meter.
Sesudah ini jalankan tools/bake_jauh.tscn dan tools/bake_toko.tscn.

sepatu_isi:   r terangnya, g warna kedua, b warna tetap, a nada warna tetap (0 hitam, 1 putih); g dan b penuh = warna sol.
sepatu_lekuk: r dan g miringnya permukaan, b kasarnya.
"""
import json, os, struct, sys
import numpy as np
from scipy.interpolate import CubicSpline, LinearNDInterpolator, NearestNDInterpolator
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
from PIL import Image

A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets") + "/"
TW, TH, KOLOM, BARIS = 1024, 512, 2, 5          # satu petak per bentuk di gambar 2048 x 2560
N = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
hl = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

# ------------------------------------------------------------------ kaki dan kaus kaki yang sudah ada
def buka(f):
    b = open(f, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; return json.loads(b[20:20 + n]), b[28 + n:]
def akses(j, bn, i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(bn, {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]], a["count"] * (k := {"VEC2": 2, "SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]), o).reshape(-1, k)
def bagian(f, n):
    j, b = buka(A + f); p = next(m for m in j["meshes"] if m["name"] == n)["primitives"][0]["attributes"]
    P = akses(j, b, p["POSITION"]).astype(float); J = akses(j, b, p["JOINTS_0"]).astype(int); w = akses(j, b, p["WEIGHTS_0"]).astype(float); W = np.zeros((len(P), 80)); np.put_along_axis(W, J, w, 1)
    k = P[:, 0] > 0; return P[k], W[k]
SEP, W_SEP = bagian("pemain.glb", "Sepatu"); KAUS, W_KAUS = bagian("pemain.glb", "Kaus"); KAKI, _ = bagian("perlengkapan.glb", "Telapak_sandal")
CX, CZ = .1075, -.003
def _jari():
    P = np.r_[KAUS[KAUS[:, 1] < .24], KAKI[(KAKI[:, 1] > .07) & (KAKI[:, 1] < .095)]]
    a = np.arctan2(P[:, 0] - CX, P[:, 2] - CZ); r = np.hypot(P[:, 0] - CX, P[:, 2] - CZ); q = np.c_[np.r_[a - 2 * np.pi, a, a + 2 * np.pi] * .04, np.tile(P[:, 1], 3)]
    return LinearNDInterpolator(q, np.tile(r, 3)), NearestNDInterpolator(q, np.tile(r, 3))
R1, R2 = _jari()
def betis(y, a, pad):      # titik di luar kaus kaki pada tinggi y dan arah a
    y = np.broadcast_to(np.asarray(y, float), np.shape(a)); q = np.c_[np.ravel(a) * .04, np.ravel(np.maximum(y, .088))]; r = R1(q); r = np.where(np.isnan(r), R2(q), r).reshape(np.shape(a)) + pad
    return np.stack([CX + r * np.sin(a), y, CZ + r * np.cos(a)], -1)
def bobot(P):      # ikut tulang yang sama dengan sepatu lama di bawah dan kaus kaki di atas
    def dekat(Q, W): d, i = cKDTree(Q).query(P, k=10); w = 1 / (d + .003) ** 2; return (W[i] * w[..., None]).sum(1) / w.sum(1, keepdims=True)
    k = hl(.078, .104, P[:, 1])[:, None]; return dekat(SEP, W_SEP) * (1 - k) + dekat(KAUS, W_KAUS) * k

# ------------------------------------------------------------------ garis rancangan, kaki kiri (x membesar ke luar)
ST = np.array([0, .06, .12, .18, .23, .30, .37, .43, .47, .5, .53, .57, .63, .70, .77, .82, .88, .94])
JEJAK = np.array([(.104, -.066), (.131, -.053), (.1395, -.018), (.141, .018), (.144, .045), (.151, .078), (.1555, .108), (.151, .142), (.136, .175), (.110, .1960), (.083, .192), (.061, .165), (.0535, .128), (.0585, .085), (.067, .048), (.071, .018), (.0725, -.018), (.081, -.053)])
ARAH = np.array([(0, -.030, -.005), (.003, -.030, -.003), (.004, -.028, 0), (.005, -.026, 0), (.014, -.022, .003), (.022, -.014, .006), (.026, -.010, .012), (.022, -.011, .028), (.012, -.013, .042), (.002, -.014, .046), (-.008, -.014, .042), (-.018, -.012, .030), (-.018, -.013, .014), (-.015, -.018, .006), (-.008, -.024, .003), (-.003, -.028, 0), (-.003, -.030, 0), (-.003, -.030, -.003)])
SUDUT = np.radians([180, 138, 97, 62, 42, 30, 20, 11, 4.5, 0, -4.5, -11, -20, -30, -42, -62, -97, -138])
def per(tab): return CubicSpline(np.r_[ST, 1], np.vstack([tab, tab[:1]]), bc_type="periodic")
# punggung kaki dari ujung bukaan ke atas tulang kering: (y, z)
PUNGGUNG = np.array([(.0770, .1010), (.0835, .0850), (.0925, .0680), (.1020, .0545), (.1140, .0470), (.1290, .0425), (.1500, .0385), (.1720, .0385)])
def punggung(f_y):      # f_y tinggi puncak bukaan -> fungsi bagian 0..1 ke (y, z)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(PUNGGUNG, axis=0), axis=1))]; sp = CubicSpline(d, PUNGGUNG); u = np.linspace(0, d[-1], 400); L = np.interp(f_y, sp(u)[:, 0], u)
    return lambda f: sp(np.asarray(f) * L), L

class Model:
    """kerah: tinggi di (tumit, luar, dalam, depan); tali: berapa baris; sol: tebal (tumit, tengah, depan), melebar atas dan bawah."""
    def __init__(s, kerah=(.100, .088, .090), puncak=.103, tali=6, buka=(.012, .023), pad=.0055, sol=(.024, .021, .018), lebar=(.0030, .0010), jari=.036, lidah=.016, angkat=0., tutup=False, tebal_tali=(.0066, .0018), ujung=0., lebih=.0075):
        s.__dict__.update(locals()); s.F = per(JEJAK); s.T = per(ARAH)
        C = np.zeros((len(ST), 3)); h = CubicSpline(np.radians([-180, -97, -42, 0, 42, 97, 180]), [kerah[0], kerah[2], puncak - .002, puncak, puncak - .002, kerah[1], kerah[0]], bc_type="periodic")
        s.pungg, s.pj = punggung(puncak)
        for i, a in enumerate(SUDUT):
            if tutup or i <= 3 or i >= 15: C[i] = betis(h(a), np.array([a]), pad)[0]
            else:
                f = [1, .66, .36, .10, .015, 0, .015, .10, .36, .66, 1][i - 4]; y, z = s.pungg(f + ujung * (1 - f)); w = buka[0] + (buka[1] - buka[0]) * f ** .7; w *= [1, 1, 1, .92, .55, 0, .55, .92, 1, 1, 1][i - 4]
                sisi = 1 if i < 9 else -1; cx = .0975 + (.1070 - .0975) * f ** .8
                C[i] = (cx + sisi * w, y - .0045 * (w / .022) ** 2 * (1.0 if sisi > 0 else .75), z - .0015 * (w / .022) ** 2)
        s.C = per(C)
    def dasar(s, z): return .002 + s.angkat + .0095 * hl(.138, .2, z) ** 1.3 + .0035 * hl(-.045, -.068, z)
    def tinggi(s, z): return s.dasar(z) + s.sol[2] + (s.sol[1] - s.sol[2]) * hl(.115, .055, z) + (s.sol[0] - s.sol[1]) * hl(.03, -.04, z) + .003 * hl(.165, .195, z)
    def luar(s, u): d = s.F(u, 1); return N(np.stack([d[..., 1], -d[..., 0]], -1))      # arah keluar dari jejak
    def lembar(s, u, v):      # permukaan kulit sepatu; v menurut panjang dari sol ke kerah
        F = s.F(u); n = s.luar(u); C = s.C(u); T = s.T(u); depan = hl(.16, .19, F[:, 1]); P0 = np.stack([F[:, 0], s.tinggi(F[:, 1]) - .003, F[:, 1]], -1)
        k = .030 + (s.jari - .030) * depan; k = np.where(C[:, 1] > .11, k + (C[:, 1] - .11) * .5, k); P1 = P0 + np.stack([n[:, 0] * .004, k, n[:, 1] * .004], -1); jauh = np.linalg.norm(C - P0, axis=1); T = T * np.clip(jauh / .075, .8, 1.9 if s.tutup else 1.25)[:, None]; P2 = C + T
        t = np.linspace(0, 1, 60)[None, :, None]; B = (1 - t) ** 3 * P0[:, None] + 3 * (1 - t) ** 2 * t * P1[:, None] + 3 * (1 - t) * t ** 2 * P2[:, None] + t ** 3 * C[:, None]
        L = np.concatenate([np.zeros((len(u), 1)), np.cumsum(np.linalg.norm(np.diff(B, axis=1), axis=2), 1)], 1); o = np.zeros((len(u), len(v), 3))
        for i in range(len(u)):
            for k_ in range(3): o[i, :, k_] = np.interp(v * L[i, -1], L[i], B[i, :, k_])
        return o, L[:, -1]

# ------------------------------------------------------------------ jaring
class Jaring:
    def __init__(s): s.P, s.N, s.UV, s.C, s.T = [], [], [], [], []; s.n = 0
    def tambah(s, P, Nr, UV, C, T): s.P.append(P); s.N.append(Nr); s.UV.append(UV); s.C.append(np.broadcast_to(np.asarray(C, float), (len(P),))); s.T.append(np.asarray(T) + s.n); s.n += len(P)
    def kisi(s, G, UV, C=1., balik=False, tutup_u=False):      # G: (a, b, 3)
        a, b = G.shape[:2]; i = np.arange(a * b).reshape(a, b); q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); T = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
        if balik: T = T[:, ::-1]
        P = G.reshape(-1, 3); n = np.zeros_like(P); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        for k in range(3): np.add.at(n, T[:, k], f)
        kunci, inv = np.unique(P.round(5), axis=0, return_inverse=True); inv = inv.reshape(-1); m = np.zeros_like(kunci); np.add.at(m, inv, n); n = N(m[inv])
        ok = np.linalg.norm(f, axis=1) > 1e-12; s.tambah(P, n, UV.reshape(-1, 2), np.broadcast_to(np.asarray(C, float), (a, b)).reshape(-1) if np.ndim(C) else C, T[ok]); return n.reshape(a, b, 3)
    def jadi(s): return {"P": np.concatenate(s.P), "N": np.concatenate(s.N), "UV": np.concatenate(s.UV), "C": np.concatenate(s.C), "T": np.concatenate(s.T)}

# daerah di petak (x0, y0, x1, y1) dalam titik gambar, sudah dikurangi pinggir
D_KULIT, D_SOL, D_BAWAH, D_LIDAH, D_LUKIS = (4, 4, 1020, 250), (4, 262, 1020, 316), (6, 328, 420, 506), (434, 328, 620, 506), (634, 328, 806, 506)
D_TALI, D_DALAM, D_BIBIR, D_ISI = (822, 330, 868, 504), (886, 330, 920, 504), (938, 330, 972, 504), (990, 330, 1018, 504)
def uv(m, d, x, y): x, y = np.broadcast_arrays(x, y); return np.stack([((m % KOLOM) * TW + d[0] + np.clip(x, 0, 1) * (d[2] - d[0])) / (TW * KOLOM), ((m // KOLOM) * TH + d[1] + np.clip(y, 0, 1) * (d[3] - d[1])) / (TH * BARIS)], -1)

def pita(J, m, jalur, arah, lb, tb, D=D_TALI, sisi=6, v0=0., v1=1., C=1.):      # tali pipih mengikuti jalur; arah: permukaan di bawahnya
    t = N(np.gradient(jalur, axis=0)); b = N(np.cross(t, arah)); n = N(np.cross(b, t)); a = np.linspace(0, 2 * np.pi, sisi + 1); ca, sa = np.cos(a), np.sin(a); ca = np.sign(ca) * np.abs(ca) ** .7
    i_ = np.r_[0, np.arange(len(jalur)), len(jalur) - 1]; jalur, t, b, n = jalur[i_], t[i_], b[i_], n[i_]; tutup = np.ones(len(i_)); tutup[[0, -1]] = .05
    G = jalur[:, None] + (b[:, None] * (ca * lb / 2)[None, :, None] + n[:, None] * (sa * tb / 2)[None, :, None]) * tutup[:, None, None]; J.kisi(G, uv(m, D, a[None, :] / (2 * np.pi), np.linspace(v0, v1, len(jalur))[:, None]), C)

def sepatu(m, M, halus):      # halus 2 dekat, 1 tengah, 0 jauh
    J = Jaring(); S = (80, 40, 20)[2 - halus]; V = (12, 7, 4)[2 - halus]; u = np.linspace(0, 1, S + 1); v = np.linspace(0, 1, V + 1) ** .9; K, _ = M.lembar(u, v)
    ao = np.interp(v, [0, .12, .85, 1], [.55, 1, 1, .85]); nk = J.kisi(K, uv(m, D_KULIT, u[:, None], v[None, :]), np.broadcast_to(ao, (S + 1, V + 1)), balik=True)
    n = nk[:, -1]; d = N(K[:, -1] - K[:, -2]); C = K[:, -1]      # bibir menggulung ke dalam
    if halus: gul = [C, C + d * .0014 - n * .0010, C + d * .0008 - n * .0032, C - d * .0022 - n * .0044, C - d * .014 - n * .0058]; J.kisi(np.stack(gul[:4], 1), uv(m, D_BIBIR, .5, np.linspace(0, 1, 4)[None, :] + u[:, None] * 0), 1., balik=True); J.kisi(np.stack(gul[3:], 1), uv(m, D_DALAM, .5, np.array([0, 1.])[None, :] + u[:, None] * 0), np.array([[.8, .25]]) + u[:, None] * 0, balik=True)
    else: J.kisi(np.stack([C, C - n * .004 + d * .0008, C - d * .012 - n * .0055], 1), uv(m, D_DALAM, .5, np.array([0, .1, 1.])[None, :] + u[:, None] * 0), np.array([[1, .8, .25]]) + u[:, None] * 0, balik=True)
    # sol
    F = M.F(u); o = M.luar(u); y1 = M.tinggi(F[:, 1]); y0 = M.dasar(F[:, 1]); a, b = M.lebar; H = [(-.0022, 1.0, .0010), (a * .75, 1.0, .0006), (a, 1.0, -.0022), (a + b * .5, .5, 0), (a + b, 0, .0032), (a + b - .0028, 0, 0)] if halus else [(-.001, 1., .0005), (a, 1., -.001), (a + b, 0., 0.)]
    q = np.stack([np.stack([F[:, 0] + o[:, 0] * k, y0 + (y1 - y0) * h + e, F[:, 1] + o[:, 1] * k], -1) for k, h, e in H], 1); hh = np.clip((q[..., 1] - y0[:, None]) / (y1 - y0)[:, None], 0, 1)
    J.kisi(q[:, ::-1], uv(m, D_SOL, u[:, None], hh[:, ::-1]), np.interp(hh[:, ::-1], [0, .15, 1], [.6, 1, 1]), balik=True)
    B = q[:, -1]; h = S // 2; w = np.linspace(0, 1, 5 if halus else 2)[None, :, None]; G = B[:h + 1, None] * (1 - w) + B[::-1][:h + 1, None] * w; G[..., 1] += .0008 * np.sin(np.pi * w[..., 0]); J.kisi(G, uv(m, D_BAWAH, (G[..., 2] + .072) / .275, (G[..., 0] - .048) / .114), .75)
    if M.angkat > 0 and halus == 2:      # paku karet sepatu rumput sintetis
        for x, z in [(x, z) for z in np.arange(-.050, .185, .0185) for x in np.arange(.066, .150, .0145)]:
            if min(np.hypot(*(B[:, [0, 2]] - (x, z)).T)) < .0085 or not _dalam(B[:, [0, 2]], x, z) or .012 < z < .045 and .085 < x < .125: continue
            a_ = np.linspace(0, 2 * np.pi, 7); r = np.array([.0046, .0038, 0]); y = M.dasar(z) + np.array([.001, -M.angkat, -M.angkat]); G = np.stack([x + r[None] * np.sin(a_)[:, None], np.broadcast_to(y, (7, 3)), z + r[None] * np.cos(a_)[:, None]], -1); J.kisi(G, uv(m, D_SOL, .3 + G[..., 0] * 0, .2 + G[..., 0] * 0), .8, balik=True)
    if M.tutup: return J.jadi()
    # lidah: di bawah bukaan, menyembul di atas kerah
    f = np.linspace(-.12, 1, (15, 9, 5)[2 - halus]); yz = M.pungg(np.maximum(f, 0)) + np.minimum(f, 0)[:, None] * np.array([.030, -.110])
    atas = N((yz[-1] - yz[-3])[None])[0]; e = np.linspace(0, 1, (6, 4, 3)[2 - halus])[1:]; tg = np.r_[yz, yz[-1] + e[:, None] * atas * M.lidah + (e ** 2)[:, None] * np.array([-.001, .006])]; fa = np.r_[f, 1 + e * M.lidah / M.pj]
    arah = N(np.gradient(tg, axis=0)); nn = np.stack([arah[:, 1], -arah[:, 0]], -1); nn = np.where(nn[:, :1] + nn[:, 1:] < 0, -nn, nn); g = np.clip(fa, 0, 1); lb = (M.buka[0] + (M.buka[1] - M.buka[0]) * g ** .7) + M.lebih + .004 * np.clip(fa - 1, 0, 1); cx = .0975 + .0095 * g ** .8
    p = np.linspace(-1, 1, (11, 7, 5)[2 - halus]); turun = .0052 * (lb / .022)[:, None] ** 2 * p[None, :] ** 2 + .0012 - .0018 * hl(1.0, 1.05, fa)[:, None]; angkat_ = 0. if halus else .0028
    G = np.stack([cx[:, None] + lb[:, None] * p[None, :], tg[:, :1] - nn[:, :1] * (turun - angkat_), tg[:, 1:] - nn[:, 1:] * (turun - angkat_)], -1); D = D_LIDAH if halus else D_LUKIS
    lid = J.kisi(G, uv(m, D, (p[None, :] + 1) / 2, np.clip((fa[:, None] + .12) / (1.12 + M.lidah / M.pj), 0, 1)), np.interp(np.abs(p), [0, .7, 1], [1, .92, .55])[None, :] + fa[:, None] * 0, balik=True)
    if lid[len(f) // 2, len(p) // 2, 1] < 0: raise SystemExit("lidah terbalik")
    if halus:      # sisi dalam lidah
        k_ = fa > .70; B_ = G[k_] - np.stack([nn[k_, 0] * 0, nn[k_, 0], nn[k_, 1]], -1)[:, None] * .0030; J.kisi(B_, uv(m, D_DALAM, .5, np.zeros(B_.shape[:2]) + .5), .6)
    if halus:      # tebalnya lidah di ujung atas dan punggungnya
        n_ = np.stack([nn[-1, 0] * 0, nn[-1, 0], nn[-1, 1]]); r = G[-1]; t_ = np.array([0, *arah[-1]]); J.kisi(np.stack([r, r + t_ * .0012 - n_ * .0012, r - n_ * .0034, r - n_ * .0042 - t_ * .010], 0), uv(m, D_BIBIR, .5, np.linspace(0, 1, 4)[:, None] + p[None, :] * 0), 1., balik=True)
    if not halus or not M.tali: return J.jadi()
    # tali
    uh = lambda f, sisi: np.interp(f, [0, .10, .36, .66, 1], [.455, .43, .37, .30, .235]) if sisi > 0 else np.interp(f, [0, .10, .36, .66, 1], [.545, .57, .63, .70, .765])
    baris = np.linspace(.07, .95, M.tali); mata = {}
    for sisi in (1, -1):
        us = np.array([uh(f, sisi) for f in baris]); K2, L = M.lembar(us, np.linspace(0, 1, 41)); K3, _ = M.lembar(us + 1e-3, np.linspace(0, 1, 41)); iv = np.clip(1 - .0065 / L, 0, 1); q = np.stack([[np.interp(x, np.linspace(0, 1, 41), K2[i, :, k]) for k in range(3)] for i, x in enumerate(iv)])
        n3 = N(np.cross(K3 - K2, np.gradient(K2, axis=1))); mata[sisi] = (q, np.stack([n3[i, int(x * 40)] for i, x in enumerate(iv)]))
    lebar, tebal = M.tebal_tali; badan = np.concatenate([K.reshape(-1, 3), G.reshape(-1, 3)]); nb = np.concatenate([nk.reshape(-1, 3), lid.reshape(-1, 3)]); pohon = cKDTree(badan)
    def naik(X, jr):
        for _ in range(3): d_, i_ = pohon.query(X, k=2); s_ = ((X - badan[i_[:, 0]]) * nb[i_[:, 0]]).sum(1); X = X + nb[i_[:, 0]] * np.maximum(jr - s_, 0)[:, None]
        return X
    sg = 9 if halus == 2 else 5; sd = 6 if halus == 2 else 4; t = np.linspace(0, 1, sg)[:, None]
    def silang(P, nP, Q, nQ, tambah):
        n_ = N(nP * (1 - t) + nQ * t); X = P * (1 - t) + Q * t + n_ * (.0052 + tambah) * (4 * t * (1 - t)) ** .7; X = naik(X, tebal * .6 + tambah * .6 * np.sin(np.pi * t[:, 0])); X[0] = P - nP * .001; X[-1] = Q - nQ * .001; pita(J, m, X, n_, lebar, tebal, sisi=sd)
    (L_, nL), (M_, nM) = mata[1], mata[-1]; silang(L_[0], nL[0], M_[0], nM[0], 0.)
    for i in range(M.tali - 1): silang(L_[i], nL[i], M_[i + 1], nM[i + 1], .0); silang(M_[i], nM[i], L_[i + 1], nL[i + 1], tebal * 1.05)
    silang(L_[-1], nL[-1], M_[-1], nM[-1], tebal * .5)
    c = naik(((L_[-1] + M_[-1]) / 2)[None], .0045)[0]; n_ = N((nL[-1] + nM[-1])[None])[0]; turun_ = N((L_[0] + M_[0] - L_[-1] - M_[-1])[None])[0]; sb = N(np.cross(turun_, n_)[None])[0]; sb = sb * np.sign(sb[0])
    if halus == 2:
        a_ = np.linspace(0, 2 * np.pi, 7); e_ = np.linspace(0, np.pi, 5); G2 = c + (np.sin(e_)[None, :, None] * (np.cos(a_)[:, None, None] * sb * .0050 + np.sin(a_)[:, None, None] * n_ * .0032)) + np.cos(e_)[None, :, None] * turun_ * .0042; J.kisi(G2, uv(m, D_TALI, .5 + G2[..., 0] * 0, np.linspace(0, .1, 5)[None, :] + a_[:, None] * 0), 1.)
    for sisi in (1, -1):
        t = np.linspace(0, 1, 13 if halus == 2 else 8)[:, None]; r = np.sin(np.pi * t); X = c + sb * sisi * .034 * r ** .8 + turun_ * (.015 * np.sin(2 * np.pi * t) + .016 * r) + n_ * (.0055 * r); X = naik(X, tebal); pita(J, m, X, n_[None] + 0 * X, lebar * .82, tebal, sisi=sd)
        t = np.linspace(0, 1, 9 if halus == 2 else 5)[:, None]; X = c + sb * sisi * (.026 * t ** .8) + turun_ * (.036 * t) + n_ * .002; X = naik(X, tebal * .7); pita(J, m, X, n_[None] + 0 * X, lebar * .82, tebal, sisi=sd)
    return J.jadi()
def _dalam(Q, x, z):
    a, b = Q, np.roll(Q, -1, 0); k = (a[:, 1] > z) != (b[:, 1] > z); return bool((k & (x < (b[:, 0] - a[:, 0]) * (z - a[:, 1]) / (b[:, 1] - a[:, 1] + 1e-12) + a[:, 0])).sum() % 2)

# ------------------------------------------------------------------ lukisan
from PIL import ImageDraw, ImageFont
RNG = np.random.default_rng(27)
def derau(b, a, s): x = gaussian_filter(RNG.normal(size=(b, a)), s, mode="wrap"); return x / x.std()
DASAR, AKSEN, HITAM, PUTIH, ABU, SOL = (0, 0, 0), (1, 0, 0), (0, 1, .06), (0, 1, .93), (0, 1, .45), (1, 1, 1)      # (g, b, a) di sepatu_isi

class Lembar:
    """Satu daerah gambar yang tahu letak dan ukurannya di sepatu; semua jarak dalam meter."""
    def __init__(s, b, a, lx, ly, bahan=(.45, 1.)):
        s.b, s.a = b, a; s.lx, s.ly = np.broadcast_to(lx, (b, a)), np.broadcast_to(ly, (b, a)); s.kasar = np.full((b, a), bahan[0]); s.terang = np.full((b, a), bahan[1]); s.kelas = np.zeros((b, a, 3)); s.h = np.zeros((b, a))
    def jarak(s, f): gy, gx = np.gradient(f); return np.clip(f / np.maximum(np.hypot(gx / s.lx, gy / s.ly), 1e-3), -.05, .05)
    def warnai(s, m, kelas=None, terang=None, kasar=None, h=0.):
        if kelas is not None: s.kelas = s.kelas * (1 - m[..., None]) + np.array(kelas, float) * m[..., None]
        if terang is not None: s.terang = s.terang * (1 - m) + terang * m
        if kasar is not None: s.kasar = s.kasar * (1 - m) + kasar * m
        s.h = s.h + h * m
    def panel(s, f, kelas=None, tebal=.0009, jahit=.0022, kasar=None, terang=None, tekstur=None, ganda=False, rata=False):
        d = s.jarak(f); m = hl(-.0004, .0004, d); s.terang = s.terang * (1 - (.42 if tebal > 0 else .25) * np.exp(-((d + .0007) / .0008) ** 2)); s.warnai(m, kelas, terang, kasar); s.h = s.h + tebal * hl(-.0006, .0007, d)
        if tekstur: s.terang = s.terang * (1 - m) + (terang or 1.) * m; s.h = s.h * (1 - m) + tebal * m; s.tekstur(tekstur, m)
        for j in ([jahit, jahit + .0022] if ganda else [jahit]) if jahit else []:
            g = np.exp(-((d - j) / .00042) ** 2) * hl(.30, .42, np.abs((s.pa + s.pb) / .0034 % 1 - .5) * 2 * -1 + 1); s.terang = s.terang * (1 - .30 * np.exp(-((d - j) / .0009) ** 2) * hl(.0, .0004, d)) + .22 * g; s.h = s.h + .0005 * g - .0003 * np.exp(-((d - j) / .0009) ** 2) * hl(0, .0004, d)
        return d
    def garis(s, f, lebar, kelas=None, terang=None, h=0., m0=1.):
        d = s.jarak(f); m = hl(lebar / 2 + .0004, lebar / 2 - .0004, np.abs(d)) * m0; s.warnai(m, kelas, terang, None, h)
    def lubang(s, jarak, r, m0):      # tusukan bulat berbaris
        x, y = s.pa / jarak, s.pb / (jarak * .866); x = x + .5 * (np.floor(y) % 2); d = np.hypot((x % 1 - .5) * jarak, (y % 1 - .5) * jarak * .866); m = hl(r + .0003, r - .0003, d) * m0; s.terang = s.terang * (1 - .80 * m); s.h = s.h - .0009 * m
    def tekstur(s, n, m=1.):
        a, b = s.pa, s.pb; sh = (s.b, s.a)
        if n == "kulit": x = derau(*sh, 1.3) * .6 + derau(*sh, 3) * .4; h, t, k = .000045 * x, 1 + .018 * x, .43
        elif n == "sintetis": x = derau(*sh, 2.2); h, t, k = .00002 * x, 1 + .010 * x, .30
        elif n == "suede": x = derau(*sh, .8) * .5 + derau(*sh, 5) * .5; h, t, k = .000040 * x, .93 + .045 * x, .95
        elif n == "kanvas": q = np.sin(np.pi * a / .0011) * np.sin(np.pi * b / .0011); x = derau(*sh, 1); h, t, k = .00022 * q + .00005 * x, .95 + .07 * q + .02 * x, .92
        elif n == "rajut": x = a / .0030; y = b / .0024 + np.abs(x % 1 - .5) * 1.3; q = (.5 + .5 * np.cos(2 * np.pi * y)) * (.45 + .55 * np.sin(np.pi * ((x * 2) % 1))); h, t, k = .00055 * q, .80 + .26 * q, .88
        elif n == "jala": x, y = a / .0036, b / .0031; x = x + .5 * (np.floor(y) % 2); q = hl(.36, .20, np.hypot(x % 1 - .5, y % 1 - .5)); h, t, k = -.0008 * q, 1.0 - .52 * q, .82
        elif n == "karet": x = derau(*sh, 1.5); h, t, k = .00002 * x, .98 + .012 * x, .60
        s.terang = s.terang * (1 - m) + s.terang * t * m; s.h = s.h + h * m; s.kasar = s.kasar * (1 - m) + k * m
    def tulisan(s, t, x, y, tinggi, kelas, h=.0004):      # x, y dan tinggi dalam titik gambar; sebelum diputar
        f = ImageFont.truetype(A + HURUF, 120); q = f.getbbox(t); i = Image.new("L", (q[2] - q[0] + 20, q[3] - q[1] + 20)); ImageDraw.Draw(i).text((10 - q[0], 10 - q[1]), t, 255, font=f)
        lx, ly = s.lx[int(np.clip(y, 0, s.b - 1)), int(np.clip(x, 0, s.a - 1))], s.ly[int(np.clip(y, 0, s.b - 1)), int(np.clip(x, 0, s.a - 1))]; i = i.resize((max(3, int(tinggi * i.width / i.height * ly / lx)), int(tinggi)), Image.LANCZOS)
        i = i.transpose(Image.FLIP_TOP_BOTTOM)      # atasnya lidah ada di bawah gambar
        m = np.zeros((s.b, s.a)); g = np.asarray(i) / 255.; x0, y0 = int(x - g.shape[1] / 2), int(y - g.shape[0] / 2); x1, y1 = max(x0, 0), max(y0, 0); g = g[y1 - y0:, x1 - x0:][:s.b - y1, :s.a - x1]; m[y1:y1 + g.shape[0], x1:x1 + g.shape[1]] = g; s.warnai(m, kelas, None, None, h)
    def hasil(s):
        gy, gx = np.gradient(gaussian_filter(s.h, .5)); g = np.stack([gx / s.lx, gy / s.ly], -1) * .9; g = g / np.maximum(1, np.linalg.norm(g, axis=-1, keepdims=True) / .85)
        return np.concatenate([np.clip(s.terang, 0, 1.33)[..., None] / 1.33, s.kelas], -1), np.concatenate([.5 - .5 * g[..., :1], .5 + .5 * g[..., 1:], s.kasar[..., None]], -1)

HURUF = "font/BowlbyOne-Regular.ttf"
def kulit(M):
    b, a = D_KULIT[3] - D_KULIT[1], D_KULIT[2] - D_KULIT[0]; u = (np.arange(a) + .5) / a; v = (np.arange(b) + .5) / b; P, L = M.lembar(u, v); P = P.transpose(1, 0, 2)
    lx = np.maximum(np.linalg.norm(np.gradient(P, axis=1), axis=2), 5e-5); ly = np.maximum(np.linalg.norm(np.gradient(P, axis=0), axis=2), 5e-5); s = Lembar(b, a, lx, ly)
    s.u = np.broadcast_to(u, (b, a)); s.X, s.Y, s.Z = P[..., 0], P[..., 1], P[..., 2]; s.b_ = v[:, None] * L[None]; s.dt = L[None] - s.b_; jl = np.cumsum(lx, 1); s.pa = jl[int(b * .3)][None] + s.b_ * 0; s.pb = s.b_; s.uh = np.minimum(s.u, 1 - s.u); s.up = np.abs(s.u - .5); s.luar = s.u < .5
    q = np.hypot(s.X - .105, 0); s.terang = s.terang * (1 - .10 * np.exp(-((s.Z - .118) / .004) ** 2) * hl(.03, .05, s.b_)); s.h = s.h - .0005 * np.exp(-((s.Z - .118 + .004 * np.sin(s.X * 160)) / .0016) ** 2) * hl(.025, .045, s.b_) * hl(.16, .12, s.uh * 0 + s.up); return s
def bidang(D, px, py): b, a = D[3] - D[1], D[2] - D[0]; s = Lembar(b, a, px / a, py / b); s.x, s.y = np.meshgrid((np.arange(a) + .5) / a, (np.arange(b) + .5) / b); s.pa, s.pb = s.x * px, s.y * py; return s

def lukis(m, M, gaya):
    isi = np.zeros((TH, TW, 4)); isi[..., 0] = .75; lk = np.zeros((TH, TW, 3)); lk[..., :2] = .5; lk[..., 2] = .5
    def taruh(s, D):
        i, l = s.hasil(); p = 4; y0, x0 = max(D[1] - p, 0), max(D[0] - p, 0); y1, x1 = min(D[3] + p, TH), min(D[2] + p, TW); q = ((D[1] - y0, y1 - D[3]), (D[0] - x0, x1 - D[2]), (0, 0)); isi[y0:y1, x0:x1] = np.pad(i, q, mode="edge"); lk[y0:y1, x0:x1] = np.pad(l, q, mode="edge")
    k = kulit(M); so = bidang(D_SOL, .56, .028); so.kelas[:] = SOL; so.tekstur("karet"); li = bidang(D_LIDAH, .052, .11); pilih = {"sol": so, "lidah": li, "tali": PUTIH, "dalam": HITAM, "bibir": DASAR, "tapak": 0, **{}}; gaya(k, pilih, M)
    taruh(k, D_KULIT); taruh(so, D_SOL); y = li.y      # lidah: jahitan tepi
    d = np.minimum(li.x, 1 - li.x) * .052; g = np.exp(-((d - .004) / .0005) ** 2); li.h += -.0004 * g; li.terang = li.terang * (1 - .2 * g); taruh(li, D_LIDAH)
    lu = bidang(D_LUKIS, .052, .11); lu.kelas = li.kelas.copy()[:, np.linspace(0, li.a - 1, lu.a).astype(int)]; lu.terang = li.terang[:, np.linspace(0, li.a - 1, lu.a).astype(int)] * .8
    if M.tali:      # tali yang dilukis untuk sepatu di kejauhan
        for i in range(M.tali):
            yk = .16 + .62 * i / (M.tali - 1); st = .62 / (M.tali - 1)
            for sg in (1, -1): f = lu.y - (yk + sg * (lu.x - .5) * st); d = np.abs(f) * .11; lu.terang = lu.terang * (1 - .5 * hl(.0052, .003, d)); lu.warnai(hl(.0034, .0026, d), pilih["tali"], 1.0, .85, .001)
    taruh(lu, D_LUKIS); t = bidang(D_TALI, .016, .06); t.kelas[:] = pilih["tali"]; q = np.sin(2 * np.pi * (t.pa / .0024 + t.pb / .0030)) * np.sin(2 * np.pi * (t.pa / .0024 - t.pb / .0030)); t.terang += .10 * q - .04; t.h += .0002 * q; t.kasar[:] = .9; taruh(t, D_TALI)
    for D, n in ((D_DALAM, "dalam"), (D_BIBIR, "bibir"), (D_ISI, "bibir")): t = bidang(D, .02, .02); t.kelas[:] = pilih[n]; t.tekstur("suede" if n == "dalam" else "kulit"); taruh(t, D)
    t = bidang(D_BAWAH, .275, .114); z, x = t.pa - .072, t.pb + .048; t.kelas[:] = SOL; p = pilih["tapak"]; t.kasar[:] = .7      # telapak
    if p == 0: r = np.hypot(z - .125, x - .106); g = hl(.35, .5, np.abs(r / .0085 % 1 - .5) * 2) * (r < .034) + hl(.4, .6, np.abs((z + x * .3) / .0075 % 1 - .5) * 2) * (r >= .034)
    elif p == 1: q = np.abs((x - .1055) / .013 % 1 - .5) * .013 * 1.4; g = hl(.3, .5, np.abs((z + q) / .0070 % 1 - .5) * 2)
    else: y_ = z / .0095; x_ = x / .011 + .5 * (np.floor(y_) % 2); g = hl(.42, .30, np.hypot(x_ % 1 - .5, y_ % 1 - .5))
    t.terang *= .72 + .30 * g; t.h += .0016 * g; taruh(t, D_BAWAH); return isi, lk

# ------------------------------------------------------------------ sepuluh rancangan
def tali_kancing(k, M, kelas, r=.0022, n=None):      # lubang tali berbingkai
    for f in np.linspace(.07, .95, M.tali):
        for us in ([.455, .43, .37, .30, .235], [.545, .57, .63, .70, .765]): u0 = np.interp(f, [0, .10, .36, .66, 1], us); d = np.hypot((k.u - u0) * k.a * k.lx, k.dt - .0065); k.warnai(hl(r + .0003, r - .0003, d), kelas, 1., .3, .0006); k.warnai(hl(.0014, .0008, d), HITAM, .5, .8, -.0008)
def mata_tali(k, lebar, kelas=None, **o): return k.panel(np.minimum(lebar - k.dt, (.292 - k.up) * .45), kelas, **o)
def sisi(k, z0, z1, y0, y1): return (k.Z - z0) / (z1 - z0), (k.Y - y0) / (y1 - y0)
def ujung_depan(k, z, lengkung=.012): return (k.Z - z) + lengkung * ((k.X - .105) / .045) ** 2

def klasik(k, p, M):
    k.tekstur("kulit"); f = ujung_depan(k, .128, .020) ; k.lubang(.0058, .0009, hl(.004, .008, k.jarak(ujung_depan(k, .118, -.004))) * hl(.022, .030, k.b_) * hl(.004, .010, k.dt) * hl(.044, .036, np.abs(k.X - .104)))
    k.panel(np.minimum(.020 + .010 * hl(.10, .19, k.Z) - k.b_, k.Z - .070 - .4 * k.b_), None, tekstur="suede", ganda=True)
    for z in (.030, .049): t = (k.Y - .030) / .055; k.panel(np.minimum(.0052 - np.abs(k.Z - z - .020 * (t - .5)) , np.minimum(k.b_ - .006, k.dt - .0150)), AKSEN, .0007, .0014)
    mata_tali(k, .0145, None, tekstur="kulit", ganda=True); k.panel(np.minimum((.115 - k.uh) * .5 - (k.b_ - .015) * .32, .052 - k.b_), None, tekstur="kulit"); k.panel(np.minimum(.0105 - k.uh * .54, k.b_ - .044), AKSEN, .0008); tali_kancing(k, M, DASAR)
    so = p["sol"]; so.warnai(hl(.30, .26, so.y), None, .82); so.garis(so.y - .80, .0010, None, .55, -.0006); d = (so.pa / .0044) % 1; so.warnai(hl(.18, .1, np.abs(d - .5)) * hl(.0013, .0007, np.abs(so.y - .80) * .028), PUTIH, 1.05, None, .0005); so.lubang(.004, .0008, hl(.62, .5, so.y) * hl(.2, .3, so.y) * (np.abs(so.x - .5) < .12))
    l = p["lidah"]; l.tekstur("kulit"); l.warnai(hl(.80, .81, l.y) * hl(.10, .12, l.x) * hl(.90, .88, l.x) * hl(.965, .96, l.y), AKSEN, None, None, .0007); l.tulisan("27", l.a / 2, l.b * .885, 22, DASAR)

def rajut(k, p, M):
    k.tekstur("rajut"); g = np.sin(k.Z * 210 + 5 * k.Y / .05); m = hl(.0, .35, g) * hl(.060, .10, k.Z) * hl(.185, .16, k.Z) * hl(.006, .012, k.b_); k.warnai(m * hl(.35, .42, np.abs((k.pa / .006 + np.floor(k.pb / .0024) * .5) % 1 - .5) * 2), AKSEN, None, None, .0002)
    r = hl(.040, .034, k.dt) * hl(.20, .18, k.up * -1 + .5); q = .5 + .5 * np.cos(2 * np.pi * k.pa / .0042); k.terang = k.terang * (1 - r * .30 * (1 - q)); k.h += .0010 * q * r; k.warnai(hl(.010, .009, k.dt), AKSEN)
    k.panel(np.minimum((.120 - k.uh) * .5 - (k.b_ - .010) * .45, .046 - k.b_ + .012 * np.cos(k.uh * 26)), AKSEN, .0016, 0, .30, 1., "sintetis"); k.panel(.0075 + .010 * hl(.15, .195, k.Z) - k.b_, None, .0009, 0, .35, .92, "sintetis")
    for i in range(M.tali - 1): f = np.linspace(.20, .90, M.tali - 1)[i]; ul = np.interp(f, [0, .10, .36, .66, 1], [.455, .43, .37, .30, .235]); ur = 1 - ul; k.panel(np.minimum(.0026 - np.minimum(np.abs(k.u - ul - (k.dt - .006) * -1.1), np.abs(k.u - ur - (k.dt - .006) * 1.1)) * .45, np.minimum(.030 - k.dt, k.b_ - .004)), None, .0008, 0, .35, .85)
    so = p["sol"]; w = .52 + .12 * np.sin(so.x * 2 * np.pi * 9); so.warnai(hl(-.02, .02, so.y - w), PUTIH, 1.); so.garis(so.y - w, .0008, None, .6, -.0005); p.update(tali=AKSEN, dalam=DASAR, bibir=AKSEN, tapak=1); l = p["lidah"]; l.tekstur("rajut")

def gesit(k, p, M):
    k.tekstur("sintetis"); q = k.b_ + np.abs(k.X - .102) * .9; m = hl(.105, .125, k.Z) * hl(.030, .036, k.b_); k.h += .0011 * (.5 + .5 * np.cos(2 * np.pi * (k.Z + np.abs(k.X - .100) * .75) / .0068)) * m; k.terang = k.terang * (1 - .22 * m * (.5 - .5 * np.cos(2 * np.pi * (k.Z + np.abs(k.X - .100) * .75) / .0068)))
    z, y = k.Z, k.Y; f = np.minimum((.074 - z) * .7 + (.062 - y) * .55, np.minimum(z + .062 + (y - .02) * .7, k.dt - .0125)); k.panel(f, AKSEN, .0006, 0, .28, None); k.panel(np.minimum(f - .010, .0022 - np.abs((z * .8 + y * .55) % .0125 - .00625)), DASAR, .0004, 0); k.lubang(.0046, .0008, hl(.085, .095, z) * hl(.125, .118, z) * hl(.008, .012, k.b_) * hl(.036, .030, k.b_))
    mata_tali(k, .0115, HITAM, tebal=.0008, jahit=.0018, terang=1.6, kasar=.35); k.panel(.0085 + .012 * hl(.16, .195, z) - k.b_, HITAM, .0009, 0, .4, 1.5); k.panel(np.minimum(.0085 - k.uh * .54, k.b_ - .040), HITAM, .0008, terang=1.5); tali_kancing(k, M, AKSEN, .0018)
    so = p["sol"]; so.warnai(hl(.45, .5, so.y + .25 * (np.abs(so.x - .5) * 2) - .1), AKSEN, None, .35); so.garis(so.y + .25 * (np.abs(so.x - .5) * 2) - .58, .0009, None, .5, -.0006); p.update(tali=AKSEN, tapak=1); l = p["lidah"]; l.tekstur("jala"); l.kelas[:] = HITAM; l.terang *= 1.5; l.warnai(hl(.84, .85, l.y), AKSEN, 1., .3, .0005)

def _kanvas(k, p, M, tinggi):
    k.tekstur("kanvas"); k.panel(np.minimum((k.Z - .052 + (k.Y - .05) * .28) * -1, k.b_), None, .0008, .0022, tekstur="kanvas", ganda=True); mata_tali(k, .0150, None, tebal=.0008, tekstur="kanvas", ganda=True)
    k.panel(ujung_depan(k, .150, -.018) * 1.0, PUTIH, .0014, 0, .5, 1., "karet"); k.garis(ujung_depan(k, .150, -.018) - .006, .0016, AKSEN, 1.); k.panel(.0068 - k.b_, PUTIH, .0010, 0, .6, .98)
    if tinggi: k.panel(np.minimum(.0085 - k.uh * .54, k.b_), AKSEN, .0008, .0018, tekstur="kanvas")
    else: k.panel(np.minimum(.016 - k.uh * .54, .040 - k.b_), AKSEN, .0010, .0020)
    if tinggi:      # lencana bundar di mata kaki sebelah dalam
        d = np.hypot((k.u - .855) * k.a * k.lx, k.Y - .112); k.panel(.0215 - d, PUTIH, .0010, .0018, .5, 1., "karet"); k.garis(.0170 - d, .0016, AKSEN); k.warnai(hl(.0082, .0076, d), AKSEN, 1., None, .0004)
    tali_kancing(k, M, ABU, .0027); so = p["sol"]; so.warnai(hl(-.02, .02, .17 - np.abs(so.y - .70)), AKSEN, 1.); so.garis(np.abs(so.y - .70) - .17, .0006, None, .75, -.0003); so.h += .0006 * (.5 + .5 * np.cos(so.pa * 2 * np.pi / .0030)) * hl(.42, .36, so.y) * hl(.06, .12, so.y); so.terang *= 1 - .10 * (.5 - .5 * np.cos(so.pa * 2 * np.pi / .0030)) * hl(.42, .36, so.y)
    p.update(tapak=2, dalam=PUTIH, bibir=DASAR); l = p["lidah"]; l.tekstur("kanvas"); l.warnai(hl(.86, .87, l.y) * hl(.22, .24, l.x) * hl(.78, .76, l.x) * hl(.96, .95, l.y), AKSEN, 1.)
def kanvas(k, p, M): _kanvas(k, p, M, False)
def kanvas_tinggi(k, p, M): _kanvas(k, p, M, True)

def lari(k, p, M):
    k.tekstur("jala"); k.panel(np.minimum(.017 + .018 * hl(.13, .19, k.Z) + .006 * np.cos(k.Z * 60) - k.b_, k.b_ + 1), AKSEN, .0010, tekstur="suede"); y = k.Y - (.040 + .030 * hl(.075, -.02, k.Z)); k.panel(np.minimum((.112 - k.uh) * .5 - (k.b_ - .02) * .28, .060 - k.b_), AKSEN, .0010, tekstur="suede")
    for i, z0 in enumerate((.012, .030, .048, .066)): k.panel(np.minimum(.0024 - np.abs(k.Z - z0 - (k.Y - .05) * .55), np.minimum(k.dt - .008, k.b_ - .010)), DASAR, .0010, 0, .40, 1.02, "sintetis")
    mata_tali(k, .0135, AKSEN, tekstur="suede"); k.panel(np.minimum(.0095 - k.uh * .54, k.b_ - .040), DASAR, .0008, tekstur="kulit"); tali_kancing(k, M, DASAR); k.garis(ujung_depan(k, .150, .016), .0022, DASAR, .9, .0006)
    so = p["sol"]; w = .34 + .10 * np.sin(so.x * 2 * np.pi * 2 + .6); so.warnai(hl(-.015, .015, so.y - w), PUTIH, 1., .75); so.garis(so.y - w, .0009, None, .55, -.0007); so.garis(so.y - w - .22 - .08 * np.cos(so.x * 4 * np.pi), .0030, AKSEN, 1.); so.h += -.0014 * hl(.5, .2, np.abs((so.pa / .0085) % 1 - .5) * 2) * hl(w, w - .1, so.y); so.garis(so.y - .84, .0010, None, .8, -.0008); p.update(tapak=1)
    l = p["lidah"]; l.tekstur("jala"); l.panel(np.minimum(np.minimum(l.x - .15, .85 - l.x) * .052, np.minimum(l.y - .80, .965 - l.y) * .11), AKSEN, .0010, .0016, tekstur="kulit"); l.tulisan("27", l.a / 2, l.b * .885, 20, DASAR)

def basket(k, p, M):
    k.tekstur("kulit"); m = hl(.120, .130, k.Z) * hl(.030, .036, k.b_) * hl(.012, .018, k.dt); k.lubang(.0062, .0011, m); k.panel(np.minimum(.026 + .012 * hl(.12, .19, k.Z) - k.b_, k.b_ + 1), AKSEN, .0012, tekstur="kulit", ganda=True); k.panel(np.minimum((.128 - k.uh) * .5 - (k.b_ - .03) * .10, .078 - k.b_), AKSEN, .0011, tekstur="kulit", ganda=True)
    k.panel(np.minimum(np.minimum(k.Z + .012 - .15 * (k.Y - .06), .052 - k.Z + .25 * (k.Y - .06)), np.minimum(k.b_ - .030, k.dt - .055)), None, .0010, tekstur="kulit"); k.lubang(.0062, .0011, hl(.0, .006, k.Z - .002) * hl(.038, .032, k.Z) * hl(.044, .050, k.b_) * hl(.062, .068, k.dt))
    mata_tali(k, .0155, None, tebal=.0011, tekstur="kulit", ganda=True); d = np.abs(k.Y - .124 - .05 * (k.Z + .003)); k.panel(np.minimum(.0125 - d, (.5 - .235) - k.uh + 1), AKSEN, .0024, .0025, .40, 1., "kulit"); k.panel(np.minimum(.0060 - np.hypot(d, (k.u - .165) * .45), 1.), DASAR, .0010, 0); r = hl(.020, .014, k.dt) * hl(.235, .21, k.uh); k.h += .0024 * r * np.sin(np.pi * np.clip(k.dt / .02, 0, 1)); tali_kancing(k, M, DASAR)
    so = p["sol"]; so.garis(so.y - .84, .0010, None, .55, -.0006); so.warnai(hl(.16, .1, np.abs((so.pa / .0044) % 1 - .5)) * hl(.0012, .0007, np.abs(so.y - .84) * .028), PUTIH, 1.05, None, .0005); so.warnai(hl(.36, .33, so.y)* 1., AKSEN, 1.); so.h += .0008 * hl(.3, .5, np.abs((so.pa / .012) % 1 - .5) * 2) * hl(.62, .58, so.y) * hl(.42, .46, so.y); p.update(tapak=0, bibir=DASAR)
    l = p["lidah"]; l.tekstur("kulit"); l.panel(np.minimum(np.minimum(l.x - .14, .86 - l.x) * .052, np.minimum(l.y - .80, .97 - l.y) * .11), AKSEN, .0010, .0016); l.tulisan("27", l.a / 2, l.b * .885, 26, DASAR)

def selop(k, p, M):
    k.tekstur("kanvas"); z = .062 + .35 * (.095 - k.Y); g = np.minimum(.013 - np.abs(k.Z - .048 + .5 * (k.Y - .075)), np.minimum(k.b_ - .030, k.dt + 1)); d = k.panel(g, HITAM, -.0006, 0, .9, 1.4); q = .5 + .5 * np.cos(2 * np.pi * k.Z / .0022); k.h += .0006 * q * hl(0, .001, d); k.terang *= 1 - .35 * (1 - q) * hl(0, .001, d)
    k.panel(np.minimum((k.Z - .026 + .5 * (k.Y - .075)) * -1, k.b_), None, .0008, .0020, tekstur="kanvas", ganda=True); k.panel(np.minimum(.0085 - k.uh * .54, k.b_), AKSEN, .0008); k.panel(.0050 - k.b_, PUTIH, .0009, 0, .6, .98); k.warnai(hl(.0065, .0060, k.dt), AKSEN, None, .6, .0008); so = p["sol"]; so.warnai(hl(-.02, .02, .09 - np.abs(so.y - .72)), AKSEN, 1.); so.garis(np.abs(so.y - .72) - .09, .0006, None, .75, -.0003); so.h += .0005 * hl(.4, .6, np.abs((so.pa / .0036) % 1 - .5) * 2) * hl(.35, .3, so.y); p.update(tapak=2, bibir=AKSEN, dalam=HITAM)

def kawung(k, p, M):
    k.tekstur("kulit"); m = hl(.092, .100, k.Z) * hl(.020, .026, k.b_); x = (k.X - .102); k.h -= .0011 * np.exp(-((((np.abs(x) * .55 + k.Z) / .0125) % 1 - .5) * .0125 / .0009) ** 2) * m; k.terang *= 1 - .24 * np.exp(-((((np.abs(x) * .55 + k.Z) / .0125) % 1 - .5) * .0125 / .0009) ** 2) * m
    # motif kawung: empat kelopak lonjong menyilang mengitari satu titik, dua baris
    u, v = (k.Z + .003) / .0225, (k.Y - .0315) / .0225; fu, fv = u % 1 - .5, v % 1 - .5; daun = np.full_like(fu, -1.)
    for a, b in ((1, 1), (1, -1), (-1, 1), (-1, -1)): p1, p2 = (fu * a + fv * b) * .7071 - .335, (fu * -b + fv * a) * .7071; daun = np.maximum(daun, 1 - np.sqrt((p1 / .265) ** 2 + (p2 / .135) ** 2))
    k.panel(np.minimum(np.maximum(daun * .0030, .0014 - np.hypot(fu, fv) * .0225), np.minimum(np.minimum(u, 3 - u) * .02, np.minimum(np.minimum(v, 2 - v) * .02, k.dt - .010))), AKSEN, .0007)
    k.panel(np.minimum((.075 - k.uh) * .5 - (k.b_ - .01) * .22, .048 - k.b_), AKSEN, .0010, 0, .3, 1., "sintetis"); k.panel(.0080 + .012 * hl(.15, .19, k.Z) - k.b_, None, .0009, .0018, terang=.92)
    mata_tali(k, .0125, None, tekstur="kulit"); tali_kancing(k, M, AKSEN, .0019); so = p["sol"]; so.h += .0009 * hl(.35, .55, np.abs((so.pa / .0105) % 1 - .5) * 2) * hl(.55, .45, so.y); so.garis(so.y - .72, .0014, PUTIH, 1.); p.update(tapak=1); l = p["lidah"]; l.tekstur("kulit"); l.warnai(hl(.84, .85, l.y), AKSEN, None, None, .0008); l.tulisan("27", l.a / 2, l.b * .915, 18, DASAR)

def skate(k, p, M):
    k.tekstur("suede"); k.panel(ujung_depan(k, .124, .016), None, .0010, tekstur="suede", ganda=True); zt = k.Z; t = np.clip((zt + .030) / .105, 0, 1); c = .046 + .010 * np.where((t * 3) % 2 < 1, (t * 3) % 1, 1 - (t * 3) % 1) * 2 - .006; k.panel(np.minimum(.0046 - np.abs(k.Y - c) * .82, np.minimum(np.minimum(zt + .034, .078 - zt), k.dt - .010)), AKSEN, .0008, .0013, .5, 1., "kulit")
    k.panel(np.minimum((.100 - k.uh) * .5 - (k.b_ - .015) * .30, .056 - k.b_), None, .0010, tekstur="suede", ganda=True); mata_tali(k, .0155, None, tekstur="suede", ganda=True); r = hl(.026, .020, k.dt) * hl(.225, .20, k.uh); k.h += .0030 * r * np.sin(np.pi * np.clip(k.dt / .026, 0, 1)); k.warnai(hl(.024, .023, k.dt) * hl(.215, .21, k.uh), AKSEN, None, .7); k.garis(k.dt - .0238 + hl(.21, .22, k.uh) * .05, .0012, None, .5, -.0006); k.panel(np.minimum(.0105 - k.uh * .54, k.b_ - .040), AKSEN, .0008); tali_kancing(k, M, DASAR, .0020)
    so = p["sol"]; so.garis(so.y - .60, .0016, AKSEN, 1.); so.h += .0008 * hl(.45, .6, np.abs((so.pa / .0050 + np.floor(so.pb / .0030) * .5) % 1 - .5) * 2) * hl(.42, .38, so.y) * hl(.08, .12, so.y); p.update(tapak=2, bibir=AKSEN); l = p["lidah"]; l.tekstur("jala"); l.panel(np.minimum(np.minimum(l.x - .18, .82 - l.x) * .052, np.minimum(l.y - .79, .95 - l.y) * .11), AKSEN, .0010, .0016, tekstur="kulit"); l.tulisan("27", l.a / 2, l.b * .87, 22, DASAR)

MODEL = [("Klasik", Model(), klasik), ("Rajut", Model((.142, .136, .137), .146, 5, (.012, .020), .0036, (.022, .020, .017), (.0026, .0014), lidah=.003, lebih=.0025), rajut), ("Gesit", Model((.099, .086, .088), .101, 6, (.010, .019), .0048, (.019, .018, .015), (.0024, .0012), .034, .010), gesit),
    ("Kanvas", Model((.099, .087, .089), .103, 6, (.014, .023), .0050, (.024, .022, .021), (.0022, 0.), .031, .012), kanvas), ("Kanvas tinggi", Model((.150, .148, .148), .155, 8, (.014, .022), .0050, (.024, .022, .021), (.0022, 0.), .031, .014), kanvas_tinggi),
    ("Lari", Model((.107, .088, .090), .106, 6, (.012, .022), .0062, (.036, .031, .023), (.0046, .0030), .033, .020), lari), ("Basket", Model((.148, .140, .142), .158, 7, (.014, .024), .0085, (.034, .032, .028), (.0040, .0004), .038, .022), basket),
    ("Selop", Model((.095, .087, .088), .101, 0, pad=.0045, sol=(.025, .025, .024), lebar=(.0020, 0.), jari=.032, tutup=True), selop), ("Kawung", Model((.099, .087, .089), .102, 6, (.011, .020), .0050, (.018, .016, .014), (.0026, .0008), .034, .012, angkat=.0046), kawung), ("Skate", Model((.105, .091, .093), .109, 6, (.015, .026), .0092, (.029, .027, .025), (.0026, 0.), .037, .024, tebal_tali=(.0085, .0028)), skate)]

# ------------------------------------------------------------------ simpan
def simpan(daftar):
    j, b = buka(A + "perlengkapan.glb"); baru = [dict(n) for n in j["nodes"] if "mesh" not in n]; idx = {}; k = 0
    for i, n in enumerate(j["nodes"]):
        if "mesh" not in n: idx[i] = k; k += 1
    for n in baru:
        if "children" in n: n["children"] = [idx[c] for c in n["children"] if c in idx]
    rig = next(n for n in baru if n.get("name") == "Rig"); buf = bytearray(); bv, acc, mesh = [], [], []
    def a(x, t, mm=False, norm=False):
        buf.extend(b"\0" * (-len(buf) % 4)); bv.append({"buffer": 0, "byteOffset": len(buf), "byteLength": x.nbytes}); buf.extend(x.tobytes()); q = {"bufferView": len(bv) - 1, "componentType": {"f": 5126, "H": 5123, "I": 5125, "B": 5121}[x.dtype.char], "count": len(x), "type": t}
        if mm: q["min"] = [float(v) for v in x.min(0)]; q["max"] = [float(v) for v in x.max(0)]
        if norm: q["normalized"] = True
        acc.append(q); return len(acc) - 1
    nama = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]; kanan = np.array([nama.index(n[:-2] + "_r") if n.endswith("_l") and n[:-2] + "_r" in nama else i for i, n in enumerate(nama)])
    for nm, o in daftar:
        W = bobot(o["P"])[:, :len(nama)]; W2 = np.zeros_like(W); W2[:, kanan] += W * 0; np.add.at(W2.T, kanan, W.T)
        P = np.r_[o["P"], o["P"] * [-1, 1, 1]]; Nr = np.r_[o["N"], o["N"] * [-1, 1, 1]]; U2 = o["UV"].copy(); q = (U2 * [KOLOM, BARIS]) % 1 * [TW, TH]; li = (q[:, 0] > D_LIDAH[0] - 1) & (q[:, 0] < D_LIDAH[2] + 1) & (q[:, 1] > D_LIDAH[1] - 1); U2[li, 0] += (D_LIDAH[0] + D_LIDAH[2] - 2 * q[li, 0]) / (TW * KOLOM); UV = np.r_[o["UV"], U2]; C = np.r_[o["C"], o["C"]]; T = np.r_[o["T"], o["T"][:, ::-1] + len(o["P"])]; W = np.r_[W, W2]
        i4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, i4, 1); w4 /= w4.sum(1, keepdims=True); i4[w4 == 0] = 0; c4 = np.stack([C, C * 0 + 1, C * 0 + 1, C * 0 + 1], -1)
        at = {"POSITION": a(P.astype("f"), "VEC3", True), "NORMAL": a(Nr.astype("f"), "VEC3"), "TEXCOORD_0": a(UV.astype("f"), "VEC2"), "COLOR_0": a((np.clip(c4, 0, 1) * 255 + .5).astype("B"), "VEC4", norm=True), "JOINTS_0": a(i4.astype("H"), "VEC4"), "WEIGHTS_0": a(w4.astype("f"), "VEC4")}
        mesh.append({"name": nm, "primitives": [{"attributes": at, "indices": a(T.ravel().astype("H"), "SCALAR"), "material": 0}]}); baru.append({"name": nm, "mesh": len(mesh) - 1, "skin": 0}); rig["children"].append(len(baru) - 1); print(nm, len(P), "titik", len(T), "segitiga", P.min(0).round(3), P.max(0).round(3))
    sk = dict(j["skins"][0]); ibm = akses(j, b, sk["inverseBindMatrices"]).astype("f"); sk["joints"] = [idx[i] for i in sk["joints"]]; sk["inverseBindMatrices"] = a(ibm, "MAT4")
    if "skeleton" in sk: sk["skeleton"] = idx[sk["skeleton"]]
    d = {"asset": {"version": "2.0", "generator": "bikin_sepatu.py"}, "scene": 0, "scenes": [{"name": "Scene", "nodes": [idx[i] for i in j["scenes"][0]["nodes"]]}], "nodes": baru, "meshes": mesh, "skins": [sk], "materials": [{"name": "Sepatu", "pbrMetallicRoughness": {"metallicFactor": 0}}], "accessors": acc, "bufferViews": bv, "buffers": [{"byteLength": len(buf)}]}
    q = json.dumps(d, separators=(",", ":")).encode(); q += b" " * (-len(q) % 4); buf.extend(b"\0" * (-len(buf) % 4)); open(A + "sepatu.glb", "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(q) + len(buf)) + struct.pack("<I4s", len(q), b"JSON") + q + struct.pack("<I4s", len(buf), b"BIN\0") + buf)

if __name__ == "__main__":
    isi = np.zeros((TH * BARIS, TW * KOLOM, 4), "f"); lekuk = np.zeros((TH * BARIS, TW * KOLOM, 3), "f"); lekuk[..., :2] = .5; daftar = []
    for m, (nm, M, L) in enumerate(MODEL):
        a_, b_ = lukis(m, M, L); y, x = (m // KOLOM) * TH, (m % KOLOM) * TW; isi[y:y + TH, x:x + TW] = a_; lekuk[y:y + TH, x:x + TW] = b_
        for h, ek in ((2, ""), (1, "_sedang"), (0, "_jauh")): daftar.append(("Sepatu%d%s" % (m, ek), sepatu(m, M, h)))
        print("==", m, nm)
    Image.fromarray((np.clip(isi, 0, 1) * 255 + .5).astype("u1"), "RGBA").save(A + "pemain/sepatu_isi.png", compress_level=9); Image.fromarray((np.clip(lekuk, 0, 1) * 255 + .5).astype("u1"), "RGB").save(A + "pemain/sepatu_lekuk.png", compress_level=9); simpan(daftar)
