"""Lipatan kaus dan celana dari simulasi kain: kain yang sedikit lebih lebar dari badan digantung di badan sampai diam, lalu
lekuk besarnya disimpan sebagai geseran titik model dan lekuk kecilnya sebagai peta normal.
Pakai: BENTUK=bentuk.npz python3 tools/bikin_pemain.py ... ; python3 tools/kain_sim.py bentuk.npz ; python3 tools/bikin_pemain.py ...
Menulis tools/kain_lipat.npz dan assets/pemain/kain_n.png"""
import sys, os
import numpy as np, scipy.sparse as sp
from numba import njit
from scipy.spatial import cKDTree
from scipy import ndimage as nd
from PIL import Image
SINI = os.path.dirname(os.path.abspath(__file__)); L_ = 2048
N = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)
def hl(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def normal(X, T):
    n = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]); r = np.zeros_like(X)
    for k in range(3): np.add.at(r, T[:, k], n)
    return N(r)
def sisi(T): return np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0)

def belah(T, n):      # tiap segitiga jadi empat; titik baru = tengah sisi
    e = sisi(T); no = {(a, b): n + i for i, (a, b) in enumerate(e.tolist())}; m = lambda a, b: no[(a, b) if a < b else (b, a)]; r = []
    for a, b, c in T.tolist(): x, y, z = m(a, b), m(b, c), m(c, a); r += [(a, x, z), (x, b, y), (z, y, c), (x, y, z)]
    return np.array(r), e

@njit(fastmath=True)
def jalan(X, V, bebas, E, L0, lentur, G, o, h, tebal, langkah, dt, berat, redam, gesek):
    X0 = X.copy(); r = np.zeros(4); nx, ny, nz = G.shape[0] - 1, G.shape[1] - 1, G.shape[2] - 1
    for s in range(langkah):
        for i in range(len(X)):
            for k in range(3): X0[i, k] = X[i, k]
            if bebas[i] > 0:
                V[i, 1] -= berat * dt
                for k in range(3): V[i, k] *= redam; X[i, k] += V[i, k] * dt
        for q in range(len(E)):
            a, b = E[q, 0], E[q, 1]; w = bebas[a] + bebas[b]
            if w == 0: continue
            x, y, z = X[a, 0] - X[b, 0], X[a, 1] - X[b, 1], X[a, 2] - X[b, 2]; l = np.sqrt(x * x + y * y + z * z) + 1e-9; c = l - L0[q]; k = lentur[q]
            g = c / (w * l) * ((1.0 if c > 0 else 0.55) if k < 0 else k)      # benang menahan tarikan sekuatnya dan sedikit mengalah kalau ditekan; k: kekakuan tekuk
            ga, gb = g * bebas[a], g * bebas[b]
            X[a, 0] -= x * ga; X[a, 1] -= y * ga; X[a, 2] -= z * ga; X[b, 0] += x * gb; X[b, 1] += y * gb; X[b, 2] += z * gb
        for i in range(len(X)):
            if bebas[i] == 0: continue
            p0, p1, p2 = (X[i, 0] - o[0]) / h, (X[i, 1] - o[1]) / h, (X[i, 2] - o[2]) / h; a, b, c = int(p0), int(p1), int(p2)
            if a < 0 or b < 0 or c < 0 or a >= nx or b >= ny or c >= nz: continue
            f, g, l = p0 - a, p1 - b, p2 - c
            if G[a, b, c, 0] > tebal + 3 * h: continue
            for k in range(4):
                r[k] = ((G[a, b, c, k] * (1 - l) + G[a, b, c + 1, k] * l) * (1 - g) + (G[a, b + 1, c, k] * (1 - l) + G[a, b + 1, c + 1, k] * l) * g) * (1 - f) + ((G[a + 1, b, c, k] * (1 - l) + G[a + 1, b, c + 1, k] * l) * (1 - g) + (G[a + 1, b + 1, c, k] * (1 - l) + G[a + 1, b + 1, c + 1, k] * l) * g) * f
            if r[0] < tebal:
                dl = tebal - r[0]; t0 = 0.0
                for k in range(3): X[i, k] += r[k + 1] * dl; t0 += (X[i, k] - X0[i, k]) * r[k + 1]
                for k in range(3): X[i, k] -= ((X[i, k] - X0[i, k]) - r[k + 1] * t0) * gesek
        for i in range(len(X)):
            for k in range(3): V[i, k] = (X[i, k] - X0[i, k]) / dt

def medan(P, T, h=.005):      # jarak bertanda ke permukaan badan, di kisi
    n = normal(P, T); u = np.linspace(0, 1, 4)[:-1]; ps, ns = [P], [n]
    for a in (0, .25, .5):
        for b in (0, .25, .5):
            if 0 < a + b <= 1: ps.append(P[T[:, 0]] * (1 - a - b) + P[T[:, 1]] * a + P[T[:, 2]] * b); ns.append(N(n[T[:, 0]] * (1 - a - b) + n[T[:, 1]] * a + n[T[:, 2]] * b))
    P, n = np.concatenate(ps), np.concatenate(ns); q_ = (P[:, 1] > .55) & (np.abs(P[:, 0]) < .50); P, n = P[q_], n[q_]; o = np.array([-.48, .60, -.24]); u = np.array([.48, 1.62, .26]); s = np.ceil((u - o) / h).astype(int)
    G = np.zeros((*s, 4)); G[..., 0] = 1; dekat = np.zeros(s, bool); i = np.clip(((P - o) / h).round().astype(int), 0, s - 1); dekat[tuple(i.T)] = True; dekat = nd.binary_dilation(dekat, iterations=5); q = o + h * np.argwhere(dekat)      # hanya di sekitar kulit
    d, i = cKDTree(P).query(q, k=4, workers=-1); a = ((q[:, None] - P[i]) * n[i]).sum(-1).mean(1); G[dekat] = np.c_[a, N(n[i].mean(1))]
    return G, o, h

def gantung(nama, P, N0, T, bw, pegang, skala, G, detik, benih, tebal=.0035, kaku=.10):
    """Mengembalikan geseran per titik P dan kain halusnya."""
    kn, inv = np.unique(P.round(6), axis=0, return_inverse=True); inv = inv.reshape(-1); T1 = inv[T]; ok = (T1[:, 0] != T1[:, 1]) & (T1[:, 1] != T1[:, 2]) & (T1[:, 0] != T1[:, 2]); T1 = T1[ok]
    n0 = len(kn); T2, e = belah(T1, n0); X = np.concatenate([kn, kn[e].mean(1)]); asal = X.copy()
    E = sisi(T2); s = np.sort(np.concatenate([T2[:, [0, 1]], T2[:, [1, 2]], T2[:, [2, 0]]]), 1); lw = np.concatenate([T2[:, 2], T2[:, 0], T2[:, 1]]); u = np.lexsort((s[:, 1], s[:, 0])); s, lw = s[u], lw[u]; sm = (s[1:] == s[:-1]).all(1); B = np.c_[lw[1:][sm], lw[:-1][sm]]; B = B[B[:, 0] != B[:, 1]]
    A = np.concatenate([E, B]); d = X[A[:, 0]] - X[A[:, 1]]; m = X[A].mean(1); sk = skala(m); L0 = np.sqrt(((d * sk) ** 2).sum(1)); le = np.r_[-np.ones(len(E)), np.full(len(B), kaku)]
    rng = np.random.default_rng(benih); ac = rng.permutation(len(A)); A, L0, le = A[ac], L0[ac], le[ac]
    bebas = 1 - pegang(X); bebas[bebas < .02] = 0; V = np.zeros_like(X); X = X + normal(X, T2) * (rng.normal(size=(len(X), 1)) * .0004 * (bebas > 0)[:, None])
    jalan(X, V, bebas, A.astype(np.int64), L0, le, *G, tebal, int(detik * 1200), 1 / 1200, 3.3, .997, .25)
    print(nama, "titik", len(X), "geser rata2 %.4f terbesar %.4f laju sisa %.3f" % (np.linalg.norm(X - asal, axis=1).mean(), np.linalg.norm(X - asal, axis=1).max(), np.linalg.norm(V, axis=1).mean()))
    return dict(X=X, T=T2, asal=asal, n0=n0, inv=inv, T1=T1, e=e, bebas=bebas)

def rata(X, T, kali):      # haluskan tanpa menyusut banyak
    n = len(X); a_ = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); e, cn = np.unique(a_, axis=0, return_counts=True); tepi = np.zeros(n, bool); tepi[e[cn == 1]] = True; e = e[(cn == 1) | ~(tepi[e].any(1))| (tepi[e].sum(1) == 1)]
    A = sp.coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr(); pj = sp.coo_matrix((np.ones(2 * (cn == 1).sum()), (np.r_[np.unique(a_, axis=0)[cn == 1][:, 0], np.unique(a_, axis=0)[cn == 1][:, 1]], np.r_[np.unique(a_, axis=0)[cn == 1][:, 1], np.unique(a_, axis=0)[cn == 1][:, 0]])), (n, n)).tocsr()
    A = sp.diags((~tepi).astype(float)) @ A + pj      # titik di ujung kain hanya dirata-ratakan sepanjang ujungnya
    A = sp.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A; Y = X.copy()
    for _ in range(kali):
        for l in (.6, -.61): Y = Y + l * (A @ Y - Y)
    return Y

@njit
def lukis(gb, ada, uv, nilai):      # uv: segitiga x 3 x 2, nilai: segitiga x 3 x 3
    L = gb.shape[0]
    for t in range(len(uv)):
        ax, ay, bx, by, cx, cy = uv[t, 0, 0] * L - .5, uv[t, 0, 1] * L - .5, uv[t, 1, 0] * L - .5, uv[t, 1, 1] * L - .5, uv[t, 2, 0] * L - .5, uv[t, 2, 1] * L - .5
        det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(det) < 1e-12: continue
        for y in range(max(int(min(ay, by, cy)), 0), min(int(max(ay, by, cy)) + 1, L - 1) + 1):
            for x in range(max(int(min(ax, bx, cx)), 0), min(int(max(ax, bx, cx)) + 1, L - 1) + 1):
                l1 = ((by - cy) * (x - cx) + (cx - bx) * (y - cy)) / det; l2 = ((cy - ay) * (x - cx) + (ax - cx) * (y - cy)) / det; l3 = 1 - l1 - l2
                if l1 > -.02 and l2 > -.02 and l3 > -.02:
                    ada[y, x] = True
                    for k in range(3): gb[y, x, k] = l1 * nilai[t, 0, k] + l2 * nilai[t, 1, k] + l3 * nilai[t, 2, k]

def luar(X, G, tebal):      # titik yang jatuh di dalam badan atau celana dikeluarkan
    G, o, h = G; q = ((X - o) / h).T; g = np.stack([nd.map_coordinates(G[..., k], q, order=1, mode="nearest") for k in range(4)], 1); return X + g[:, 1:] * np.maximum(tebal - g[:, :1], 0)

def simpan(d, P, N0, T, UV, k, gb, ada, bulat, G, tebal):
    """Lekuk besar jadi geseran titik (dibatasi), sisanya jadi peta normal terhadap model yang sudah digeser."""
    halus = rata(d["X"], d["T"], bulat)
    for _ in range(4): halus = rata(luar(halus, G, tebal), d["T"], 2)
    halus = luar(halus, G, tebal); g = halus - d["asal"]; g1 = g[:d["n0"]]; Q = d["asal"][:d["n0"]] + g1; D = g1[d["inv"]]
    kn, inv = np.unique(P.round(6), axis=0, return_inverse=True); inv = inv.reshape(-1); n1 = N(N0 + normal(Q, d["T1"])[inv] - normal(kn, d["T1"])[inv])      # arah permukaan model yang akan dipakai permainan
    nh = normal(d["X"], d["T"]); n0 = d["n0"]; I = inv[T]; ok = (I[:, 0] != I[:, 1]) & (I[:, 1] != I[:, 2]) & (I[:, 0] != I[:, 2]); T, I = T[ok], I[ok]; ke = d["e"][:, 0].astype(np.int64) * n0 + d["e"][:, 1]
    mid = [n0 + np.searchsorted(ke, np.minimum(I[:, x], I[:, y]).astype(np.int64) * n0 + np.maximum(I[:, x], I[:, y])) for x, y in ((0, 1), (1, 2), (2, 0))]
    a, b, c = (P[T[:, q]] + D[T[:, q]] for q in range(3)); ua, ub, uc = (UV[T[:, q]] for q in range(3)); s1, s2, t1, t2 = b - a, c - a, ub - ua, uc - ua; det = t1[:, 0] * t2[:, 1] - t2[:, 0] * t1[:, 1]; det = np.where(np.abs(det) < 1e-14, 1e-14, det)[:, None]
    Ju, Jv = (s1 * t2[:, 1:] - s2 * t1[:, 1:]) / det, (s2 * t1[:, :1] - s1 * t2[:, :1]) / det      # bidang singgung menurut arah gambarnya; gambar menghadap ke bawah
    vi = np.stack([I[:, 0], I[:, 1], I[:, 2]] + mid, 1); m = [n1[T[:, q]] for q in range(3)]; nn = N(np.stack(m + [m[0] + m[1], m[1] + m[2], m[2] + m[0]], 1)); uu = np.stack([ua, ub, uc, (ua + ub) / 2, (ub + uc) / 2, (uc + ua) / 2], 1); h = nh[vi]; dot = lambda x, y: (x * y).sum(-1, keepdims=True)
    tx, ty = N(Ju[:, None] - nn * dot(Ju[:, None], nn)), N(-Jv[:, None] - nn * dot(-Jv[:, None], nn)); v = np.concatenate([dot(h, tx) * k, dot(h, ty) * k, np.maximum(dot(h, nn), .15)], -1); q = np.array([[0, 3, 5], [3, 1, 4], [5, 4, 2], [3, 4, 5]])
    lukis(gb, ada, uu[:, q].reshape(-1, 3, 2), v[:, q].reshape(-1, 3, 3))      # bidang singgungnya sama dengan yang dihitung Godot dari uv
    return D

if __name__ == "__main__":
    import time; t0 = time.time(); W_ = lambda n: print("%5.1f dtk" % (time.time() - t0), n, flush=True)
    b = dict(np.load(sys.argv[1])); gb = np.zeros((L_, L_, 3), "f"); gb[..., 2] = 1; ada = np.zeros((L_, L_), bool)
    G = medan(b["badan_P"], b["badan_T"]); P, T = b["Celana_P"], b["Celana_T"]; cy = P[:, 1].min()
    W_("medan")
    ik = b["Celana_induk"]; semua_, T = T, T[(ik[T] < 0).all(1)]      # lipatan di ujung celana tidak disimulasikan, hanya mengikuti titik di luarnya
    c = gantung("celana", P, b["Celana_N"], T, None, lambda X: hl(.90, .94, X[:, 1]), lambda m: np.c_[1 + .05 * hl(.95, .85, m[:, 1]), 1 + .03 * hl(.95, .85, m[:, 1]), 1 + .05 * hl(.95, .85, m[:, 1])], G, 1.0, 5, .005)
    DC = simpan(c, P, b["Celana_N"], T, b["Celana_UV"], 1, gb, ada, 14, G, .005); Q = P + DC; q = ik >= 0; tinggi = (P[q] - P[ik[q]])[:, 1] > .005      # lipatannya ditaruh ulang tepat di balik ujungnya
    kn, inv = np.unique(Q.round(6), axis=0, return_inverse=True); nq = normal(kn, inv.reshape(-1)[T])[inv.reshape(-1)][ik[q]]; DC[q] = Q[ik[q]] - nq * .0035 + np.c_[0 * tinggi, .010 * tinggi, 0 * tinggi] - P[q]
    W_("celana")
    P, T = b["Jersey_P"], b["Jersey_T"]; G2 = medan(np.concatenate([b["badan_P"], b["Celana_P"] + DC]), np.concatenate([b["badan_T"], b["Celana_T"] + len(b["badan_P"])]))
    leher = lambda X: hl(.115, .085, np.hypot(X[:, 0], X[:, 2] + .01)) * hl(1.38, 1.44, X[:, 1])
    def lebih(m): a = .015 + .06 * hl(1.40, 1.15, m[:, 1]); l = hl(.20, .26, np.abs(m[:, 0])); a = a * (1 - l) * (1 - .45 * hl(.02, -.03, m[:, 2])) + .05 * l; return np.c_[1 + a, 1 + .035 * hl(1.42, 1.25, m[:, 1]) + .02 * l, 1 + a]
    j = gantung("kaus", P, b["Jersey_N"], T, None, leher, lebih, G2, float(os.environ.get("DETIK", "1.2")), 11, kaku=.2); W_("kaus diam")
    DJ = simpan(j, P, b["Jersey_N"], T, b["Jersey_UV"], 1, gb, ada, 10, G2, .005)
    W_("kaus")
    ix = nd.distance_transform_edt(~ada, return_distances=False, return_indices=True); d_ = nd.distance_transform_edt(~ada); q = gb[ix[0], ix[1]]; gb = np.where((d_ < 12)[..., None], q, [0, 0, 1]); gb = N(np.dstack([nd.gaussian_filter(gb[..., k], .8) for k in range(3)]))
    np.savez_compressed(os.path.join(SINI, "kain_lipat.npz"), Jersey=DJ.astype("f"), Celana=DC.astype("f"))
    Image.fromarray(((gb * .5 + .5) * 255 + .5).astype("u1")).save(os.path.join(SINI, "..", "assets", "pemain", "kain_n.png"))
    if len(sys.argv) > 2: np.savez(sys.argv[2], jX=j["X"], jT=j["T"], cX=c["X"], cT=c["T"], j0=j["asal"], DJ=DJ, DC=DC)
    print("geser model: kaus %.4f/%.4f celana %.4f/%.4f" % (np.linalg.norm(DJ, axis=1).mean(), np.linalg.norm(DJ, axis=1).max(), np.linalg.norm(DC, axis=1).mean(), np.linalg.norm(DC, axis=1).max()))
