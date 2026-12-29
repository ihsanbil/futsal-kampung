"""Merangkai bahan dari potret.gd jadi klip tegak 1080x1920.
Waktu berhenti: gambar antar titik kamera dibuat dari warna dan kedalaman, jadi kameranya bergerak mulus. Dunia mulai sebagai garis,
lalu cincin menyapu dari bola dan semuanya jadi asli. Sesudah itu waktu jalan lagi.
Pakai: olah.py FOLDER_BAHAN FOLDER_KLIP NAMA ..."""
import json, os, subprocess, sys
import numpy as np
from numba import njit, prange
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial.transform import Rotation, Slerp

W, H, FPS = 1080, 1920, 30
LANGIT = 79.5


@njit(cache=True)
def sebar(z, M, d, f, out):
    out[:] = 1e9
    h, w = z.shape
    cx, cy = w * .5, h * .5
    for y in range(h):
        b = -(y + .5 - cy) / f
        for x in range(w):
            q = z[y, x]
            a = (x + .5 - cx) / f
            X, Y, Z = a * q, b * q, -q
            u = M[0, 0] * X + M[0, 1] * Y + M[0, 2] * Z + d[0]
            v = M[1, 0] * X + M[1, 1] * Y + M[1, 2] * Z + d[1]
            t = -(M[2, 0] * X + M[2, 1] * Y + M[2, 2] * Z + d[2])
            if t < .1:
                continue
            px, py = int(cx + f * u / t), int(cy - f * v / t)
            if 0 <= px < w and 0 <= py < h and t < out[py, px]:
                out[py, px] = t


@njit(cache=True, parallel=True)
def rapat(z, o):
    h, w = z.shape
    for y in prange(h):
        for x in range(w):
            c = z[y, x]
            lo, n, dekat = 1e9, 0, 0
            for j in range(-1, 2):
                for i in range(-1, 2):
                    if (i or j) and 0 <= y + j < h and 0 <= x + i < w:
                        q = z[y + j, x + i]
                        if q < 1e8:
                            n += 1
                            lo = min(lo, q)
                            dekat += q < c * .94
            o[y, x] = lo if (c > 1e8 and n >= 3) or dekat >= 5 else c


@njit(cache=True, parallel=True)
def campur(z1, z2, c1, c2, s1, s2, M1, d1, M2, d2, f, w2, out, zo):
    h, w = z1.shape
    cx, cy = w * .5, h * .5
    for y in prange(h):
        b = -(y + .5 - cy) / f
        for x in range(w):
            a = (x + .5 - cx) / f
            r0 = r1 = r2 = 0.
            jum = 0.
            zz = min(z1[y, x], z2[y, x])
            for k in range(2):
                q = z1[y, x] if k == 0 else z2[y, x]
                bobot = max((1 - w2) if k == 0 else w2, .012)
                if q > 1e8:
                    continue
                if q > zz * 1.04 + .04:
                    continue
                M, d, c, sz = (M1, d1, c1, s1) if k == 0 else (M2, d2, c2, s2)
                X, Y, Z = a * q, b * q, -q
                u = M[0, 0] * X + M[0, 1] * Y + M[0, 2] * Z + d[0]
                v = M[1, 0] * X + M[1, 1] * Y + M[1, 2] * Z + d[1]
                t = -(M[2, 0] * X + M[2, 1] * Y + M[2, 2] * Z + d[2])
                if t < .1:
                    continue
                px, py = cx + f * u / t - .5, cy - f * v / t - .5
                if px < 0 or py < 0 or px >= w - 1 or py >= h - 1:
                    continue
                ix, iy = int(px), int(py)
                if sz[iy, ix] < t * .965 - .04:      # di titik asalnya tertutup benda lain
                    continue
                fx, fy = px - ix, py - iy
                a00, a01, a10, a11 = (1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy
                r0 += bobot * (c[iy, ix, 0] * a00 + c[iy, ix + 1, 0] * a01 + c[iy + 1, ix, 0] * a10 + c[iy + 1, ix + 1, 0] * a11)
                r1 += bobot * (c[iy, ix, 1] * a00 + c[iy, ix + 1, 1] * a01 + c[iy + 1, ix, 1] * a10 + c[iy + 1, ix + 1, 1] * a11)
                r2 += bobot * (c[iy, ix, 2] * a00 + c[iy, ix + 1, 2] * a01 + c[iy + 1, ix, 2] * a10 + c[iy + 1, ix + 1, 2] * a11)
                jum += bobot
            zo[y, x] = zz if zz < 1e8 else 0.
            if jum > 0:
                out[y, x, 0], out[y, x, 1], out[y, x, 2] = r0 / jum, r1 / jum, r2 / jum
            else:
                out[y, x, 0] = -1.


@njit(cache=True, parallel=True)
def tambal(o, z):
    h, w = z.shape
    for y in prange(h):
        kiri = -1
        for x in range(w):
            if o[y, x, 0] >= 0:
                kiri = x
            else:
                k = x + 1
                while k < w and o[y, k, 0] < 0:
                    k += 1
                p = kiri
                if p < 0 or (k < w and z[y, k] > z[y, p]):
                    p = k if k < w else p
                if p >= 0:
                    o[y, x, 0], o[y, x, 1], o[y, x, 2] = o[y, p, 0], o[y, p, 1], o[y, p, 2]
                    z[y, x] = z[y, p]
                    kiri = x


@njit(cache=True, parallel=True)
def sapu(c, z, tepi, B, o, bola, f, r, out):
    """r jari-jari cincin di dunia. Di luar cincin: garis."""
    h, w = z.shape
    cx, cy = w * .5, h * .5
    for y in prange(h):
        b = -(y + .5 - cy) / f
        for x in range(w):
            q = z[y, x]
            a = (x + .5 - cx) / f
            X, Y, Z = a * q, b * q, -q
            px = B[0, 0] * X + B[1, 0] * Y + B[2, 0] * Z + o[0]
            py = B[0, 1] * X + B[1, 1] * Y + B[2, 1] * Z + o[1]
            pz = B[0, 2] * X + B[1, 2] * Y + B[2, 2] * Z + o[2]
            jr = ((px - bola[0]) ** 2 + (py - bola[1]) ** 2 + (pz - bola[2]) ** 2) ** .5
            m = min(max((r - jr) / .12, 0.), 1.)
            # lingkaran halus di tanah tiap 2 meter seperti hasil pindai
            e = tepi[y, x]
            if py < .06 and q < 60.:
                g = abs((jr * .5) % 1. - .5)
                e = max(e, .16 * max(0., 1. - (.5 - g) * 60. / (1 + q * .25)))
            tebal = .05 + jr * .02
            cc = np.exp(-((jr - r) / tebal) ** 2) if r > 0 else 0.
            kilau = max(0., 1. - abs(jr - r) / (tebal * 9)) * .35 if jr < r else 0.
            g0, g1, g2 = 9. + e * 205., 14. + e * 222., 24. + e * 236.
            out[y, x, 0] = g0 * (1 - m) + c[y, x, 0] * m + (cc + kilau) * 240.
            out[y, x, 1] = g1 * (1 - m) + c[y, x, 1] * m + (cc + kilau) * 172.
            out[y, x, 2] = g2 * (1 - m) + c[y, x, 2] * m + (cc + kilau) * 34.


def garis(c, z):
    iz = 1. / np.maximum(z, .3)
    l = np.abs(4 * iz[1:-1, 1:-1] - iz[:-2, 1:-1] - iz[2:, 1:-1] - iz[1:-1, :-2] - iz[1:-1, 2:]) * z[1:-1, 1:-1]
    e = np.zeros(z.shape, np.float32)
    e[1:-1, 1:-1] = np.clip((l - .012) * 9, 0, 1)
    g = nd.uniform_filter(c[..., 0] * .3 + c[..., 1] * .59 + c[..., 2] * .11, 3)
    d = np.zeros_like(e)
    d[1:-1, 1:-1] = np.hypot(g[1:-1, 2:] - g[1:-1, :-2], g[2:, 1:-1] - g[:-2, 1:-1])
    e = np.maximum(e, np.clip((d - 13) / 70, 0, .8) * (z < LANGIT))
    e = nd.maximum_filter(e, 2)
    return np.clip(e + .5 * nd.uniform_filter(e, 7), 0, 1).astype(np.float32)


def titik(f, k, P):
    """dunia -> layar"""
    B, o = np.array(k['b'][:3]), np.array(k['b'][3])
    v = B @ (np.asarray(P, float) - o)
    return (W * .5 + f * v[0] / -v[2], H * .5 - f * v[1] / -v[2]) if v[2] < -.2 else None


def jejak(k):
    f = H * .5 / np.tan(np.radians(k['fov'] / 2))
    r = {'bola': titik(f, k, k['bola']), 'orang': []}
    for p in k['orang']:
        a, b = titik(f, k, p[:3]), titik(f, k, [p[0], p[1] + 1.8, p[2]])
        if a and b and -80 < a[0] < W + 80 and b[1] < H and a[1] > 0 and a[1] - b[1] > 60:
            r['orang'].append([p[3], p[4], round(a[0]), round(b[1]), round(a[1]), round(p[5], 1), p[6]])
    if r['bola']:
        r['bola'] = [round(v) for v in r['bola']]
    return r


def pena(berkas, crf=17):
    return subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast',
                             '-crf', str(crf), '-pix_fmt', 'yuv420p', '-g', '15', berkas], stdin=subprocess.PIPE)


def klip(dari, ke, nama, buang=True):
    d = json.load(open(f'{dari}/{nama}.json'))
    lama = 3.6 if d['gerak'] else 5.2
    tera = np.fromfile(f"{dari}/tera-{nama.split('-')[0]}.dep", np.uint8).reshape(H, W, 3)[900].astype(float)
    lut = [np.interp(np.arange(256), tera[:, q], (np.arange(W) + .5) / W).astype(np.float32) for q in range(3)]
    warna, dalam = [], []
    n = len(d['diam'])
    for i in range(n):
        a = np.fromfile(f'{dari}/{nama}-d{i}.dep', np.uint8).reshape(H, W, 3)
        r, g, b = [lut[q][a[..., q]] for q in range(3)]
        j = (np.round(r * 16 - g) + g) / 16
        j = (np.round(j * 256 - b) + b) / 256
        dalam.append(np.clip(j * 80, .3, 80).astype(np.float32))
        warna.append(np.asarray(Image.open(f'{dari}/{nama}-d{i}.jpg').convert('RGB')).astype(np.float32))
    kk = d['diam']
    f = H * .5 / np.tan(np.radians(kk[0]['fov'] / 2))
    BB = np.array([np.array(k['b'][:3]) for k in kk])      # baris = sumbu kamera di dunia
    oo = np.array([k['b'][3] for k in kk])
    putar = Slerp(np.arange(n), Rotation.from_matrix(BB.transpose(0, 2, 1)))
    from scipy.interpolate import CubicSpline
    jalan = CubicSpline(np.arange(n), oo)
    gerak = d['gerak']
    N = int(lama * FPS)
    p = pena(f'{ke}/{nama}.mp4')
    pw = pena(f'{ke}/{nama}-w.mp4', 23)      # versi garis, untuk latar dialog dan papan
    buf = np.empty((H, W, 3), np.float32)
    tr = []
    zt = [np.empty((H, W), np.float32) for _ in range(4)]
    tutup = [nd.minimum_filter(z, 5) for z in dalam]
    camp, out, zo = np.empty((H, W, 3), np.float32), np.empty((H, W, 3), np.float32), np.empty((H, W), np.float32)
    bola = np.array(kk[0]['bola'])
    for i in range(N):
        v = i / (N - 1)
        v = v if gerak else v * v * (3 - 2 * v) * .5 + v * .5
        u = min(v * (n - 1), n - 1 - 1e-4)
        k = int(u)
        Bt = putar(u).as_matrix().T
        ot = jalan(u)
        z12 = []
        for q, s in enumerate((k, k + 1)):
            M = Bt @ BB[s].T
            sebar(dalam[s], M, Bt @ (oo[s] - ot), f, zt[q * 2])
            rapat(zt[q * 2], zt[q * 2 + 1])
            z12.append((BB[s] @ Bt.T, BB[s] @ (ot - oo[s])))
        w2 = u - k
        w2 = float(np.clip((w2 - .5) * 1.6 + .5, 0, 1))
        campur(zt[1], zt[3], warna[k], warna[k + 1], tutup[k], tutup[k + 1], z12[0][0], z12[0][1], z12[1][0], z12[1][1], f, w2, camp, zo)
        tambal(camp, zo)
        t = i / FPS
        r = -1. if t < .35 else ((t - .35) / 1.25) ** 2.2 * 34.
        tepi = garis(camp, zo)
        sapu(camp, zo, tepi, Bt, ot, bola, f, -1., buf)
        pw.stdin.write(np.clip(buf, 0, 255).astype(np.uint8).tobytes())
        if t < 2.4:
            sapu(camp, zo, tepi, Bt, ot, bola, f, r, out)
        else:
            out[:] = camp
        p.stdin.write(np.clip(out, 0, 255).astype(np.uint8).tobytes())
        tr.append(jejak({'b': [*Bt.tolist(), ot.tolist()], 'fov': kk[0]['fov'], 'bola': kk[0]['bola'], 'orang': kk[0]['orang']}))
    for i, k in enumerate(gerak):
        a = np.asarray(Image.open(f'{dari}/{nama}-g{i:03d}.jpg').convert('RGB'))
        p.stdin.write(a.tobytes())
        tr.append(jejak(k))
    for q in (p, pw):
        q.stdin.close()
        q.wait()
    json.dump({'jenis': d['jenis'], 'siapa': d['siapa'], 'tim': d['tim'], 'diam': N, 'jejak': tr}, open(f'{ke}/{nama}.json', 'w'))
    if buang:
        for b in [f'{dari}/{nama}-d{i}.{e}' for i in range(n) for e in ('jpg', 'dep')] + [f'{dari}/{nama}-g{i:03d}.jpg' for i in range(len(gerak))]:
            os.remove(b)


if __name__ == '__main__':
    os.makedirs(sys.argv[2], exist_ok=True)
    for x in sys.argv[3:]:
        klip(sys.argv[1], sys.argv[2], x, buang=os.environ.get('SIMPAN') is None)
        print('klip', x, flush=True)
