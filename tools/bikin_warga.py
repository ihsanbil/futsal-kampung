"""Warga penonton dari tubuh pemain (MakeHuman, CC0): lengan diturunkan, disederhanakan, dibagi bagian.
Usage: python3 tools/bikin_warga.py assets/pemain.glb assets/warga.glb [segitiga]
UV.x = bobot lengan 0..1, UV.y = bagian: 0.1 baju, 0.3 kulit, 0.5 celana, 0.7 rambut, 0.9 kerudung"""
import sys, json, struct
import numpy as np
import fast_simplification as fs
from scipy.spatial import cKDTree

SRC, OUT = sys.argv[1:3]
SASARAN = int(sys.argv[3]) if len(sys.argv) > 3 else 460
b = open(SRC, "rb").read()
n = struct.unpack("<I", b[12:16])[0]
J = json.loads(b[20:20 + n]); B = b[20 + n + 8:]
T = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
K = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def acc(i):
    a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; k = K[a["type"]]; d = np.dtype(T[a["componentType"]])
    o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", d.itemsize * k)
    r = np.frombuffer(B, "u1")[o:o + st * (a["count"] - 1) + d.itemsize * k]
    r = np.lib.stride_tricks.as_strided(r, (a["count"], d.itemsize * k), (st, 1)).copy().view(d).reshape(a["count"], k)
    if a.get("normalized"): r = r / np.iinfo(d).max
    return r

def trs(nd):
    if "matrix" in nd: return np.array(nd["matrix"]).reshape(4, 4).T
    x, y, z, w = nd.get("rotation", [0, 0, 0, 1])
    R = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
    M = np.eye(4); M[:3, :3] = R * np.array(nd.get("scale", [1, 1, 1])); M[:3, 3] = nd.get("translation", [0, 0, 0])
    return M
induk = {c: i for i, nd in enumerate(J["nodes"]) for c in nd.get("children", [])}
def dunia(i, ubah):
    M = trs(J["nodes"][i])
    W = dunia(induk[i], ubah) @ M if i in induk else M
    nm = J["nodes"][i].get("name")
    if nm in ubah:
        o = W[:3, 3].copy(); R = np.eye(4); R[:3, :3] = ubah[nm]; A = np.eye(4); A[:3, 3] = -o; C = np.eye(4); C[:3, 3] = o
        W = C @ R @ A @ W
    return W
def rz(d): c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def rx(d): c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])

sk = J["skins"][0]; nama = [J["nodes"][j]["name"] for j in sk["joints"]]
ib = acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
diam = np.stack([dunia(j, {}) @ ib[k] for k, j in enumerate(sk["joints"])])
kiri = 1.0 if diam is not None and (dunia(sk["joints"][nama.index("hand_l")], {})[0, 3] > 0) else -1.0
ubah = {"upperarm_l": rz(-74 * kiri), "upperarm_r": rz(74 * kiri), "lowerarm_l": rx(-24), "lowerarm_r": rx(-24)}
pose = np.stack([dunia(j, ubah) @ ib[k] for k, j in enumerate(sk["joints"])])
lengan = np.array([any(x in m for x in ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb")) for m in nama])

P, D, W, M, F, off = [], [], [], [], [], 0
for nd in J["nodes"]:
    if "mesh" not in nd or nd.get("skin") is None: continue
    me = J["meshes"][nd["mesh"]]
    if me.get("name") == "Mata": continue
    for pr in me["primitives"]:
        mt = J["materials"][pr["material"]]["name"]
        A = pr["attributes"]; p = acc(A["POSITION"]).astype(float); jo = acc(A["JOINTS_0"]).astype(int); w = acc(A["WEIGHTS_0"]).astype(float)
        w /= w.sum(1, keepdims=True); h = np.c_[p, np.ones(len(p))]
        P.append(np.einsum("vk,vkij,vj->vi", w, pose[jo], h)[:, :3]); D.append(np.einsum("vk,vkij,vj->vi", w, diam[jo], h)[:, :3])
        W.append((w * lengan[jo]).sum(1)); f = acc(pr["indices"]).reshape(-1, 3).astype(int) + off
        F.append(f); M += [mt] * len(f); off += len(p)
P, D, W, F, M = np.concatenate(P), np.concatenate(D), np.concatenate(W), np.concatenate(F), np.array(M)
print("bahan", sorted(set(M)), "tinggi", P[:, 1].min().round(3), P[:, 1].max().round(3), "lebar", np.ptp(P[:, 0]).round(2), "sumbu hadap z", P[P[:, 1] < 0.06][:, 2].max().round(3), P[P[:, 1] < 0.06][:, 2].min().round(3))
# satukan titik kembar supaya permukaan utuh
_, ia, inv = np.unique(np.round(P, 4), axis=0, return_index=True, return_inverse=True)
P, D, W, F = P[ia], D[ia], W[ia], inv.ravel()[F]
ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); F, M = F[ok], M[ok]
P[:, 1] -= P[:, 1].min()
hadap = 1.0 if P[P[:, 1] < 0.05][:, 2].max() > -P[P[:, 1] < 0.05][:, 2].min() else -1.0
if hadap < 0: P[:, [0, 2]] *= -1

def bagian(perempuan):
    c = P[F].mean(1); g = np.zeros(len(F))
    kepala = c[:, 1] > 1.50
    for i, m in enumerate(M):
        y = c[i, 1]
        g[i] = {"Jersey": .1, "Celana": .5, "Kaos kaki": .5, "Sepatu": .5, "Kulit": .3, "Rambut": .7, "MI_Hair_1": .7}.get(m, .3)
        if m == "Kulit" and y < 0.8 and abs(c[i, 0]) < 0.3 and W[F[i]].mean() < 0.3: g[i] = .5
    if perempuan:
        muka = (c[:, 2] > 0.055) & (np.abs(c[:, 0]) < 0.062) & (c[:, 1] > 1.555) & (c[:, 1] < 1.70)
        tangan = W[F].mean(1) > 0.3
        g[kepala | ((g == .3) & ~tangan)] = .9
        g[(c[:, 1] > 1.36) & ~tangan & (np.abs(c[:, 0]) < 0.17)] = .9
        g[muka] = .3
        g[tangan & (c[:, 1] > 0.86)] = .1
    return g

def buat(perempuan):
    Q = P.copy(); g = bagian(perempuan)
    # baju longgar
    e = Q[F]; fn = np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]); vn = np.zeros_like(Q)
    for k in range(3): np.add.at(vn, F[:, k], fn)
    vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-9)
    longgar = np.zeros(len(Q))
    for k in range(3): np.maximum.at(longgar, F[:, k], np.select([g == .1, g == .5, g == .9], [0.022, 0.016, 0.022], 0.0))
    Q += vn * longgar[:, None]
    if perempuan:     # kerudung menutup leher sampai dada
        y = Q[:, 1]; t = np.clip((1.60 - y) / 0.16, 0, 1) * np.clip((y - 1.36) / 0.06, 0, 1) * (W < 0.3) * (np.abs(Q[:, 0]) < 0.16)
        r = np.hypot(Q[:, 0], Q[:, 2]) + 1e-6; mau = np.maximum(r, 0.115)
        Q[:, 0] *= 1 + t * (mau / r - 1); Q[:, 2] *= 1 + t * (mau / r - 1)
    v, f = fs.simplify(Q.astype("f4"), F.astype("i4"), target_reduction=1 - SASARAN / len(F), agg=4)
    pusat = cKDTree(Q[F].mean(1)); _, dekat = pusat.query(v[f].mean(1), k=5)
    gg = np.array([np.bincount((g[d] * 10).astype(int), minlength=10).argmax() / 10 for d in dekat])
    vt = cKDTree(Q); _, dv = vt.query(v)
    # titik dipisah per bagian supaya warna tidak bocor, arah permukaan tetap halus
    kunci, inv = np.unique(np.c_[f.ravel(), np.repeat((gg * 10).astype(int), 3)], axis=0, return_inverse=True)
    pos = v[kunci[:, 0]]; nor = vn[dv[kunci[:, 0]]]; uv = np.c_[W[dv[kunci[:, 0]]], kunci[:, 1] / 10]
    print("perempuan" if perempuan else "laki", len(f), "segitiga", len(pos), "titik", "tinggi %.2f" % pos[:, 1].max())
    return pos.astype("<f4"), nor.astype("<f4"), uv.astype("<f4"), inv.ravel().astype("<u2")

buf, bv, ac, meshes = b"", [], [], []
def tambah(a, tipe, ct):
    global buf
    bv.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes}); buf += a.tobytes(); buf += b"\0" * (-len(buf) % 4)
    d = {"bufferView": len(bv) - 1, "componentType": ct, "count": len(a), "type": tipe}
    if tipe == "VEC3": d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
    ac.append(d); return len(ac) - 1
for nm, pr in (("Laki", False), ("Perempuan", True)):
    p, q, u, i = buat(pr)
    meshes.append({"name": nm, "primitives": [{"attributes": {"POSITION": tambah(p, "VEC3", 5126), "NORMAL": tambah(q, "VEC3", 5126), "TEXCOORD_0": tambah(u, "VEC2", 5126)}, "indices": tambah(i, "SCALAR", 5123)}]})
g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0, 1]}], "nodes": [{"name": m["name"], "mesh": i} for i, m in enumerate(meshes)], "meshes": meshes, "accessors": ac, "bufferViews": bv, "buffers": [{"byteLength": len(buf)}]}
js = json.dumps(g).encode(); js += b" " * (-len(js) % 4)
open(OUT, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(buf)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(buf)) + b"BIN\0" + buf)
