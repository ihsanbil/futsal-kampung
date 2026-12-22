"""Merapikan assets/pemain.glb untuk permainan (bisa dijalankan berulang):
- simpan posisi istirahat titik jersey dan celana di UV (UV2 = x,y ; UV = z,0) supaya shader kain
  bisa menggambar motif, kerah, dan kelim, serta melonggarkan kain
- buang nomor punggung "10" yang menempel di badan (nomor sekarang dibuat per pemain)
- lukis ulang wajah (alis, mulut, pipi) menurut posisi titik kepala, bukan menurut UV
- buang gerakan lama; sisakan pose jari saja (gerakan ada di assets/gerakan.res)
Pakai: python3 tools/poles_glb.py assets/pemain.glb"""
import json, struct, sys

path = sys.argv[1]
raw = open(path, "rb").read()
n = struct.unpack("<I", raw[12:16])[0]
j = json.loads(raw[20:20 + n])
bin_ = raw[20 + n + 8:]
CT = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def data(ai):
    a = j["accessors"][ai]; bv = j["bufferViews"][a["bufferView"]]
    f, s = CT[a["componentType"]]; c = NC[a["type"]]
    st = bv.get("byteStride", s * c); o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    return [struct.unpack_from("<%d%s" % (c, f), bin_, o + i * st) for i in range(a["count"])]

chunks = []        # (bufferView index lama atau None, bytes)
extra = []
def tambah(rows, typ, comp=5126, target=34962, minmax=False):
    f, s = CT[comp]
    b = b"".join(struct.pack("<%d%s" % (len(r), f), *r) for r in rows)
    j["bufferViews"].append({"buffer": 0, "byteLength": len(b), "_data": b, **({"target": target} if target else {})})
    acc = {"bufferView": len(j["bufferViews"]) - 1, "componentType": comp, "count": len(rows), "type": typ}
    if minmax:
        acc["min"] = [min(r[k] for r in rows) for k in range(len(rows[0]))]
        acc["max"] = [max(r[k] for r in rows) for k in range(len(rows[0]))]
    j["accessors"].append(acc)
    return len(j["accessors"]) - 1

mats = [m["name"] for m in j["materials"]]
for m in j["meshes"]:
    m["primitives"] = [p for p in m["primitives"] if mats[p["material"]] != "Nomor"]
    for p in m["primitives"]:
        if mats[p["material"]] in ("Jersey", "Celana", "Kaos kaki"):
            pos = data(p["attributes"]["POSITION"])
            p["attributes"]["TEXCOORD_0"] = tambah([(q[2], 0.0) for q in pos], "VEC2")
            p["attributes"]["TEXCOORD_1"] = tambah([(q[0], q[1]) for q in pos], "VEC2")

JARI = ("index_", "middle_", "ring_", "pinky_", "thumb_")
anims = {a["name"]: a for a in j.get("animations", [])}
if "jari" not in anims:
    baru = []
    for lama, nama in (("diam", "jari"), ("sprint", "kepal")):
        a = anims[lama]; ch, sm = [], []
        for c in a["channels"]:
            if c["target"]["path"] != "rotation" or not j["nodes"][c["target"]["node"]]["name"].startswith(JARI):
                continue
            q = data(a["samplers"][c["sampler"]]["output"])[0]
            sm.append({"input": tambah([(0.0,)], "SCALAR", target=None, minmax=True), "output": tambah([q], "VEC4", target=None), "interpolation": "LINEAR"})
            ch.append({"sampler": len(sm) - 1, "target": c["target"]})
        baru.append({"name": nama, "channels": ch, "samplers": sm})
    j["animations"] = baru

# --- wajah: tiap texel kepala dicari posisi istirahatnya, lalu dilukis dari posisi itu
import io
import numpy as np
from PIL import Image

def lukis_wajah():
    prim = [p for m in j["meshes"] for p in m["primitives"] if mats[p["material"]] == "Kulit"][0]
    pos = np.array(data(prim["attributes"]["POSITION"])); uv = np.array(data(prim["attributes"]["TEXCOORD_0"]))
    ix = np.array(data(prim["indices"])).reshape(-1, 3)
    N = 1024
    R = np.zeros((N, N, 3)); ada = np.zeros((N, N), bool)
    for t in ix:
        p = pos[t]
        if p[:, 1].min() < 1.45: continue
        q = uv[t] * N - 0.5
        lo = np.floor(q.min(0)).astype(int) - 1; hi = np.ceil(q.max(0)).astype(int) + 1
        if (hi - lo).max() > 300: continue
        xs, ys = np.meshgrid(range(lo[0], hi[0] + 1), range(lo[1], hi[1] + 1))
        T = np.array([q[1] - q[0], q[2] - q[0]]).T
        if abs(np.linalg.det(T)) < 1e-6: continue
        w = np.linalg.solve(T, np.stack([xs.ravel() - q[0, 0], ys.ravel() - q[0, 1]]))
        m = (w[0] > -0.12) & (w[1] > -0.12) & (w.sum(0) < 1.12)
        X, Y = xs.ravel()[m] % N, ys.ravel()[m] % N
        R[Y, X] = p[0] + w[0][m][:, None] * (p[1] - p[0]) + w[1][m][:, None] * (p[2] - p[0]); ada[Y, X] = True
    im = np.empty((N, N, 3)); im[:] = (184, 122, 84)
    x = np.abs(R[..., 0]); y = R[..., 1]; depan = ada & (R[..., 2] > 0.08)
    def cat(kuat, warna):
        k = (np.clip(kuat, 0, 1) * depan)[..., None]
        im[:] = im * (1 - k) + np.array(warna) * k
    def halus(d, a): return np.clip(0.5 - d / a, 0, 1)
    cat(0.4 * np.exp(-(((x - 0.05) / 0.017) ** 2 + ((y - 1.664) / 0.013) ** 2)), (205, 96, 70))      # pipi
    cat(0.3 * np.exp(-((x / 0.012) ** 2 + ((y - 1.667) / 0.012) ** 2)), (205, 100, 72))              # ujung hidung
    cat(0.35 * np.exp(-(((x - 0.031) / 0.02) ** 2 + ((y - 1.717) / 0.009) ** 2)), (138, 82, 55))     # kelopak
    u = np.clip((x - 0.013) / 0.041, 0, 1)                                                            # alis tebal
    alis = 1.7315 + 0.0095 * np.sin(u * 2.2)
    tebal = 0.0044 * (1 - 0.65 * u ** 2)
    luar = np.maximum(0.013 - x, x - 0.054)
    cat(halus(np.maximum(np.abs(y - alis) - tebal, luar), 0.0014), (34, 22, 18))
    s = 1.6265 + 0.0065 * (x / 0.027) ** 2                                                           # senyum tipis
    bawah = s - 0.0085 * np.sqrt(np.clip(1 - (x / 0.022) ** 2, 0, 1))
    cat(0.6 * halus(np.maximum(y - s, bawah - y), 0.002), (176, 84, 66))
    cat(halus(np.maximum(np.abs(y - s) - 0.0011, x - 0.027), 0.0012), (84, 36, 30))
    b = io.BytesIO(); Image.fromarray(im.clip(0, 255).astype("uint8")).save(b, "JPEG", quality=93, subsampling=0)
    i = [i for i in j["images"] if i["name"] == "mh4_kulit"][0]
    j["bufferViews"].append({"buffer": 0, "byteLength": len(b.getvalue()), "_data": b.getvalue()})
    i["bufferView"] = len(j["bufferViews"]) - 1; i["mimeType"] = "image/jpeg"

lukis_wajah()

# susun ulang buffer: hanya data yang masih dipakai
used = set()
for m in j["meshes"]:
    for p in m["primitives"]:
        used.update(p["attributes"].values()); used.add(p["indices"])
for s in j["skins"]: used.add(s["inverseBindMatrices"])
for a in j["animations"]:
    for s in a["samplers"]: used.update((s["input"], s["output"]))
amap = {o: i for i, o in enumerate(sorted(used))}
for m in j["meshes"]:
    for p in m["primitives"]:
        p["attributes"] = {k: amap[v] for k, v in p["attributes"].items()}; p["indices"] = amap[p["indices"]]
for s in j["skins"]: s["inverseBindMatrices"] = amap[s["inverseBindMatrices"]]
for a in j["animations"]:
    for s in a["samplers"]: s["input"], s["output"] = amap[s["input"]], amap[s["output"]]
j["accessors"] = [j["accessors"][o] for o in sorted(used)]
bvu = sorted({a["bufferView"] for a in j["accessors"]} | {i["bufferView"] for i in j["images"]})
bmap = {o: i for i, o in enumerate(bvu)}
out = bytearray(); views = []
for o in bvu:
    v = dict(j["bufferViews"][o])
    b = v.pop("_data", None)
    if b is None: b = bin_[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
    while len(out) % 4: out.append(0)
    v["byteOffset"] = len(out); v["byteLength"] = len(b); out += b; views.append(v)
while len(out) % 4: out.append(0)
for a in j["accessors"]: a["bufferView"] = bmap[a["bufferView"]]
for i in j["images"]: i["bufferView"] = bmap[i["bufferView"]]
j["bufferViews"] = views; j["buffers"] = [{"byteLength": len(out)}]
js = json.dumps(j, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
with open(path, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(out)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
    f.write(struct.pack("<II", len(out), 0x004E4942) + out)
print("GLB", len(raw), "->", 28 + len(js) + len(out))
