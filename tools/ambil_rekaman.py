"""Ambil gerak orang asli dari basis data CMU dan siapkan untuk kerangka pemain.
Sumber: CMU Graphics Lab Motion Capture Database, versi olahan DeepMind (paket dm_control, cmu_2020_dfe3e9e0.h5).
Usage: python3 tools/ambil_rekaman.py cmu_2020_dfe3e9e0.h5 tools/rekaman.json
Hasil dipakai tools/bake_gerakan.gd. Ruang model: x kiri, y atas, z depan; panjang dalam ukuran tungkai pemain."""
import sys, json
import numpy as np, h5py
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation as Rt

H = h5py.File(sys.argv[1], "r")
KAKI = 0.4522 + 0.4609          # panjang tungkai pemain
ANK = 0.078
N = ['root','lfemur','ltibia','lfoot','ltoes','rhipjoint','rfemur','rtibia','rfoot','rtoes','lowerback','upperback','thorax','lowerneck','upperneck','head','muka','lclavicle','lhumerus','lradius','lwrist','lhand','lfingers','lthumb','rclavicle','rhumerus','rradius','rwrist','rhand','rfingers','rthumb']
I = {n: i for i, n in enumerate(N)}
PUTAR = ['root', 'lowerback', 'upperback', 'thorax', 'lowerneck', 'head', 'lclavicle', 'rclavicle']
FPS = 30

def satuan(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

def muat(c):
    w = H[c]["walkers/walker_0"]; dt = float(H[c].attrs["dt"])
    p = w["body_positions"][:].T.reshape(-1, 31, 3).astype(float)
    q = w["body_quaternions"][:].T.reshape(-1, 31, 4).astype(float)
    R = Rt.from_quat(q.reshape(-1, 4)[:, [1, 2, 3, 0]]).as_matrix().reshape(-1, 31, 3, 3)
    return p, R, dt

def saluran(p, R, arah):
    """Semua yang dibutuhkan tiap bingkai, dalam ruang model. arah: arah depan (T,2) di dunia."""
    f = np.c_[satuan(arah), np.zeros(len(p))]; u = np.array([0, 0, 1.0]); k = np.cross(u, f)
    M = np.stack([k, np.repeat(u[None], len(p), 0), f], 1)
    s = KAKI / np.median(np.linalg.norm(p[:, I['lfemur']] - p[:, I['ltibia']], axis=1) + np.linalg.norm(p[:, I['ltibia']] - p[:, I['lfoot']], axis=1))
    P = p * s; V = lambda a: np.einsum("tij,tj->ti", M, a)
    o = {}
    for n in PUTAR: o["R_" + n] = np.einsum("tij,tjk->tik", M, R[:, I[n]])
    root = (P[:, I["lfemur"]] + P[:, I["rfemur"]]) / 2; o["y"] = root[:, 2:3]; o["xz"] = V(root * [1, 1, 0])[:, [0, 2]]
    dasar = root * [1, 1, 0]
    for a in "lr":
        hip, lut, ank, ujung = (P[:, I[a + x]] for x in ("femur", "tibia", "foot", "toes"))
        o[a + "ank"] = V(ank - dasar); o[a + "lutut"] = V(satuan(R[:, I[a + "tibia"], :, 2] + R[:, I[a + "femur"], :, 2]))
        o[a + "tapak"] = V(satuan(ujung - ank))
        bahu, siku, prg = (P[:, I[a + x]] for x in ("humerus", "radius", "wrist"))
        d1, d2 = satuan(siku - bahu), satuan(prg - siku)
        x = R[:, I[a + "radius"], :, 0]; pol = np.cross(x, d1); tek = d2 - d1 * (d1 * d2).sum(1, keepdims=True)
        if np.sign((pol * tek).sum(1).mean()) < 0: pol = -pol
        b = np.clip(np.linalg.norm(tek, axis=1, keepdims=True) / 0.35, 0, 1)
        o[a + "d1"] = V(d1); o[a + "d2"] = V(d2); o[a + "pol"] = V(satuan(satuan(pol) * (1 - b) + satuan(tek) * b))
    # rapikan lantai: pergelangan kaki terendah pas di tinggi telapak rata, sudut telapak nol saat menapak
    rendah = min(np.percentile(o[a + "ank"][:, 1], 6) for a in "lr")
    for a in "lr":
        o[a + "ank"][:, 1] += ANK - rendah
        t = o[a + "tapak"]; el = np.degrees(np.arcsin(np.clip(t[:, 1], -1, 1))); tj = o[a + "ank"][:, 1] < ANK + 0.03
        # putaran telapak: saat menapak rata harus benar-benar datar, menghadap ujung kaki
        if tj.sum() > 2: tj &= np.abs(el - np.median(el[tj])) < 6
        else: tj = np.arange(len(el)) == np.argmin(o[a + "ank"][:, 1])
        Rk = np.einsum("tij,tjk->tik", M, R[:, I[a + "foot"]]); z = satuan(t * [1, 0, 1]); up = np.array([0, 1.0, 0])
        B = np.stack([np.cross(up, z), np.repeat(up[None], len(z), 0), z], 2)
        U, _, W = np.linalg.svd(np.einsum("tji,tjk->ik", Rk[tj], B[tj])); o["R_" + a + "foot"] = Rk @ (U @ W)
        del o[a + "tapak"]
    o["y"] = o["y"] + ANK - rendah
    return o, s

def di(o, t, dt):
    """Nilai semua saluran pada waktu t (detik) dengan spline."""
    out = {}
    for k, v in o.items():
        g = np.arange(len(v)) * dt
        x = CubicSpline(g, v, axis=0)(t)
        if k.startswith("R_"): U, _, W = np.linalg.svd(x); x = U @ W
        elif k[1:] in ("d1", "d2", "pol", "lutut"): x = satuan(x)
        out[k] = x
    return out

def tutup(o):
    """Buat berulang mulus: selisih ujung dan pangkal diratakan ke seluruh siklus."""
    n = len(o["y"]); u = np.linspace(-0.5, 0.5, n)
    for k, v in o.items():
        if k.startswith("R_"):
            d = Rt.from_matrix(v[-1].T @ v[0]).as_rotvec()
            o[k] = np.stack([v[i] @ Rt.from_rotvec(d * u[i]).as_matrix() for i in range(n)])
        else:
            x = v - (v[-1] - v[0]) * u.reshape(-1, *[1] * (v.ndim - 1))
            o[k] = satuan(x) if k[1:] in ("d1", "d2", "pol", "lutut") else x
    return o

def kontak(p, dt, a, laju):
    """Waktu telapak mulai menapak."""
    q = (p[:, I[a + 'foot']] + p[:, I[a + 'toes']]) / 2
    v = np.linalg.norm(np.gradient(q[:, :2], dt, axis=0), axis=1)
    m = v < max(0.45 * laju, 0.35)
    k = [i for i in range(2, len(m) - 1) if m[i] and not m[i - 1] and m[i + 1]]
    out = []
    for i in k:                       # satu tumpuan bisa terputus derau: ambil awalnya saja
        if not out or (i - out[-1]) * dt > 0.3: out.append(i)
    return out

def cermin(q, siklus=True):
    """Tukar kiri dan kanan. Untuk siklus langkah, fase tetap mulai dari kaki kiri."""
    n = len(q["y"]) - 1; o = {}
    X = np.diag([-1.0, 1, 1])
    for k, v in q.items():
        if siklus: v = np.concatenate([v[n // 2:-1], v[:n // 2 + 1]])
        if k.startswith("R_"):
            k2 = (k[:2] + {"l": "r", "r": "l"}[k[2]] + k[3:]) if k[2:] in ("lclavicle", "rclavicle", "lfoot", "rfoot") else k; o[k2] = X @ v @ X
        elif k == "y": o[k] = v
        elif k == "xz": o[k] = v * [-1, 1]
        else:
            o[("r" if k[0] == "l" else "l") + k[1:]] = v * [-1, 1, 1]
    return o

def siklus(c, a=0.0, b=99.0, hadap="maju", n=24, lambat=1.0, batas=0.3):
    p, R, dt = muat(c); dt *= lambat; i0, i1 = int(a / dt), min(len(p), int(b / dt) + 1); p, R = p[i0:i1], R[i0:i1]
    t = np.arange(len(p)) * dt; v = np.gradient(p[:, 0, :2], dt, axis=0); laju = np.median(np.linalg.norm(v, axis=1)[3:-3])
    L, K = kontak(p, dt, "l", laju), kontak(p, dt, "r", laju)
    pil = []
    for x, y, B, kiri in [(x, y, K, True) for x, y in zip(L, L[1:])] + [(x, y, L, False) for x, y in zip(K, K[1:])]:
        r = [k for k in B if x < k < y]
        if len(r) == 1 and batas < (r[0] - x) / (y - x) < 1 - batas:
            e = np.linalg.norm((p[x] - p[x, 0]) - (p[y] - p[y, 0])) + 0.5 * abs(np.linalg.norm(v[x]) - np.linalg.norm(v[y])); pil.append((e, x, r[0], y, kiri))
    if not pil: raise SystemExit("%s: tidak ada siklus utuh, kontak kiri %s kanan %s" % (c, L, K))
    e, x, r, y, kiri = min(pil)
    # arah: jalur lurus dari pangkal ke ujung siklus (belokan kecil diluruskan)
    jalur = p[y, 0, :2] - p[x, 0, :2]
    if hadap == "maju": f0 = satuan(jalur)
    else:
        f = R[x:y, 0, :2, 2].mean(0); f0 = satuan(f)
    o, s = saluran(p, R, np.repeat(f0[None], len(p), 0))
    tt = np.r_[np.linspace(t[x], t[r], n // 2 + 1)[:-1], np.linspace(t[r], t[y], n // 2 + 1)]
    q = tutup(di(o, tt, dt))
    if not kiri: q = {k: np.concatenate([w[n // 2:-1], w[:n // 2 + 1]]) for k, w in q.items()}     # fase 0 = kaki kiri menapak
    q["xz"] -= q["xz"].mean(0)
    print("%-11s siklus %.2f d  laju %.2f m/s  langkah %.2f m  galat %.2f" % (c, t[y] - t[x], np.linalg.norm(jalur) * s / (t[y] - t[x]), np.linalg.norm(jalur) * s, e))
    return q, dict(alami=float(np.linalg.norm(jalur) * s / 0.8), laju=float(np.linalg.norm(jalur) * s / (t[y] - t[x])))

def potong(c, a, b, hadap="akhir", ulang=False, skala=1.0, lambat=1.0):
    """Potongan utuh, menghadap arah badan di awal, akhir, atau arah jalurnya."""
    p, R, dt = muat(c); dt *= lambat; t = np.arange(len(p)) * dt
    n = int(round((b - a) / skala * FPS)); tt = np.linspace(a, b, n + 1)
    i = {"awal": int(a / dt), "akhir": min(len(p) - 1, int(b / dt))}[hadap] if hadap in ("awal", "akhir") else None
    v = p[min(len(p) - 1, int(b / dt)), 0, :2] - p[int(a / dt), 0, :2]
    f0 = satuan(v) if hadap == "jalur" else satuan(R[max(0, i - 3):i + 4, 0, :2, 2].mean(0))
    o, s = saluran(p, R, np.repeat(f0[None], len(p), 0))
    q = di(o, tt, dt)
    if not ulang: q["xz"] *= 0      # permainan yang memindahkan badan; kaki dihitung terhadap panggul
    if ulang:      # lebur ekor ke kepala
        k = max(4, n // 5); q2 = di(o, np.linspace(a - k / FPS * skala, a, k + 1), dt)
        for kk in q:
            for j in range(k + 1):
                w = j / k; w = w * w * (3 - 2 * w); m = n - k + j
                q[kk][m] = q[kk][m] * (1 - w) + q2[kk][j] * w
            if kk.startswith("R_"): U, _, W = np.linalg.svd(q[kk]); q[kk] = U @ W
            elif kk[1:] in ("d1", "d2", "pol", "lutut"): q[kk] = satuan(q[kk])
        q["xz"] -= q["xz"].mean(0)
    print("%-11s potong %.2f-%.2f  geser %.2f m" % (c, a, b, np.linalg.norm(v) * s))
    return q, {}

def simpan(q, info, ulang):
    r = lambda a: [round(float(x), 4) for x in np.ravel(a)]
    b = []
    for i in range(len(q["y"])):
        d = {k: r(v[i]) for k, v in q.items() if not k.startswith("R_")}
        for k, v in q.items():
            if k.startswith("R_"): d[k] = r(Rt.from_matrix(v[i]).as_quat())
        b.append(d)
    return dict(info, ulang=ulang, bingkai=b)

# subjek 143 direkam 60 fps tetapi dibaca 120: harus diperlambat dua kali
if __name__ == "__main__":
    K = {}
    coba = sys.argv[3:]
    if coba:
        for c in coba:
            try: siklus("CMU_" + c.rstrip("bk"), hadap="badan" if c.endswith("b") else "maju", lambat=2.0 if c.startswith("143") else 1.0)
            except (SystemExit, KeyError) as e: print("-", c, e)
        sys.exit()
    for nm, c, kw in [("jalan", "CMU_002_01", {}), ("joging", "CMU_016_35", {}), ("lari", "CMU_009_01", {}), ("sprint", "CMU_127_08", {}), ("cepat", "CMU_016_46", {}),
                      ("giring", "CMU_016_36", {}), ("mundur", "CMU_143_39", dict(a=6.1, b=8.8, hadap="badan", lambat=1.0)),
                      ("geser_ka", "CMU_078_29", dict(hadap="badan", batas=0.12))]:
        try:
            q, info = siklus(c, **kw); K[nm] = simpan(q, info, True)
            if nm == "geser_ka": K["geser_ki"] = simpan(cermin(q), info, True)
        except SystemExit as e: print("GAGAL", nm, e)
    for nm, c, a, b, h, u, kw in [("diam", "CMU_015_05", 2.0, 8.0, "awal", True, {}), ("rem", "CMU_128_05", 0.0, 0.93, "jalur", False, dict(skala=1.35))]:
        q, info = potong(c, a, b, h, u, **kw); K[nm] = simpan(q, info, u)
        if nm == "rem": K["rem_ki"] = simpan(cermin(q, False), info, u)
    json.dump(K, open(sys.argv[2], "w"), separators=(",", ":")); print({k: (round(v.get("alami", 0), 2), len(v["bingkai"])) for k, v in K.items()})
