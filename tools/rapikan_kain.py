"""Luruskan tepi jersey, celana, dan kaos kaki (kelim, lengan, kerah) yang bergerigi mengikuti segitiga.
Usage: python3 tools/rapikan_kain.py masuk.glb keluar.glb"""
import sys, json, struct, collections
import numpy as np

d = bytearray(open(sys.argv[1], "rb").read()); n = struct.unpack("<I", d[12:16])[0]
j = json.loads(d[20:20 + n]); O = 28 + n

def acc(i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
    t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]; c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
    return np.frombuffer(d, t, a["count"] * c, O + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)

def tepi(P, T):
    _, inv = np.unique(P.round(5), axis=0, return_inverse=True); inv = inv.reshape(-1); T2 = inv[T]
    e = collections.Counter(tuple(sorted((t[a], t[(a + 1) % 3]))) for t in T2 for a in range(3))
    tet = collections.defaultdict(set)
    for (a, b), c in e.items():
        if c == 1: tet[a].add(b); tet[b].add(a)
    return inv, tet

for m in j["meshes"]:
    for p in m["primitives"]:
        A = p["attributes"]
        if "TEXCOORD_1" not in A: continue
        P = acc(A["POSITION"]); U1 = acc(A["TEXCOORD_0"]); U2 = acc(A["TEXCOORD_1"]); T = acc(p["indices"]).reshape(-1, 3).astype(int)
        inv, tet = tepi(P, T); k = inv.max() + 1
        Q = np.zeros((k, 3)); Q[inv] = P; Q0 = Q.copy(); B = np.array(sorted(tet)); y0, y1 = P[:, 1].min(), P[:, 1].max()
        jenis = "jersey" if y1 > 1.4 else ("celana" if y0 > 0.5 else "kaki")
        def halus(pilih, kali):
            for _ in range(kali):
                R = Q.copy()
                for i in pilih: R[i] = Q[i] * 0.4 + np.mean([Q[t] for t in tet[i]], 0) * 0.6
                Q[:] = R
        if jenis == "jersey":
            leher = [i for i in B if Q[i, 1] > 1.44 and abs(Q[i, 0]) < 0.16]; halus(leher, 14)
            bawah = [i for i in B if Q[i, 1] < 1.1]; halus(bawah, 4); Q[bawah, 1] = y0
            for s in (-1, 1):
                l = [i for i in B if Q[i, 0] * s > 0.28]; halus(l, 3); Q[l, 0] = s * abs(Q0[:, 0]).max()
        elif jenis == "celana":
            for s in (-1, 1):
                l = [i for i in B if Q[i, 1] < 0.87 and Q[i, 0] * s > 0]; halus(l, 3); Q[l, 1] = y0
        else:
            l = [i for i in B if Q[i, 1] > 0.36]; halus(l, 3); Q[l, 1] = 0.44
        g = np.linalg.norm(Q - Q0, axis=1); print(jenis, "tepi", len(B), "geser rata2 %.4f maks %.4f" % (g[g > 0].mean(), g.max()))
        P[:] = Q[inv]; U2[:, 0] = P[:, 0]; U2[:, 1] = P[:, 1]; U1[:, 0] = P[:, 2]
        a = j["accessors"][A["POSITION"]]; a["min"] = P.min(0).tolist(); a["max"] = P.max(0).tolist()
s = json.dumps(j, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4)
isi = bytes(d[O:]); out = struct.pack("<4sII", b"glTF", 2, 28 + len(s) + len(isi)) + struct.pack("<I4s", len(s), b"JSON") + s + struct.pack("<I4s", len(isi), b"BIN\0") + isi
open(sys.argv[2], "wb").write(out)
