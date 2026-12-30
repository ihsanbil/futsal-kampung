"""Bangun assets/pemain.glb dan teksturnya dari bahan MakeHuman (CC0), tanpa Blender. Lipatan kainnya dari tools/kain_sim.py.
Pakai: python3 tools/bikin_pemain.py ARA3D/assets ANNY/data assets/pemain.glb
  ARA3D  isi paket npm ara3d-data (tubuh dasar, baju, sepatu, rambut, foto kulit)
  ANNY   isi paket pip anny (target bentuk badan dan ekspresi wajah MPFB)
Kerangka diambil dari GLB yang sudah ada, jadi semua gerakan di gerakan.res tetap pas."""
import sys, os, gzip, json, struct, functools
import numpy as np
import rambut
from scipy.spatial import cKDTree
ARA, ANNY, GLB = sys.argv[1].rstrip("/") + "/", sys.argv[2].rstrip("/") + "/", sys.argv[3]
TINGGI = 1.8225
N = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)

# ------------------------------------------------------------------ baca
def pak(f):
    b = gzip.decompress(open(ARA + f, "rb").read()); n = struct.unpack("<I", b[4:8])[0]; j = json.loads(b[8:8 + n]); o = 8 + n
    t = {"Uint32Array": "<u4", "Float32Array": "<f4", "Uint16Array": "<u2", "Int16Array": "<i2", "Uint8Array": "u1", "Int32Array": "<i4"}
    return j["meta"], {a["name"]: np.frombuffer(b, t[a["type"]], a["length"], o + a["offset"]) for a in j["arrays"]}
meta, dasar = pak("base.pack")
P0 = dasar["positions"].reshape(-1, 3).astype(float); UV0 = dasar["uvs"].reshape(-1, 2).astype(float)
FV = dasar["faceVerts"].reshape(-1, 4).astype(int); FU = dasar["faceUVs"].reshape(-1, 4).astype(int); DAERAH = dasar["regions"]

@functools.lru_cache(None)
def target(n, akar="mpfb2/targets/"):
    p = ANNY + akar + n + ".target"
    teks = (gzip.open(p + ".gz", "rt") if os.path.exists(p + ".gz") else open(p)).read()
    E = np.zeros_like(P0)
    for l in teks.split("\n"):
        if l.strip() and l[0] != "#":
            q = l.split(); E[int(q[0])] = [float(x) for x in q[1:4]]
    return E
muka = lambda *n: sum(target(x, "faceunits01/targets/faceunits/") for x in n)

# ------------------------------------------------------------------ bentuk badan: sama dengan model sebelumnya
def tiga(v): return {"min": (.5 - v) * 2, "average": v * 2} if v < .5 else {"average": (1 - v) * 2, "max": (v - .5) * 2}
V = P0.copy(); MD = "macrodetails/"
for m_, a in tiga(.68).items():
    for w_, c in tiga(.45).items():
        V += a * c * target(MD + "universal-male-young-%smuscle-%sweight" % (m_, w_))
V += .16 * target(MD + "height/male-young-averagemuscle-averageweight-maxheight") + target(MD + "proportions/male-young-averagemuscle-averageweight-idealproportions")
# otot pemain futsal: bahu, lengan, dada, punggung, paha, dan betis lebih berbentuk; pergelangan lebih ramping
for n_, a in (("arms/*-upperarm-muscle-incr", .7), ("arms/*-upperarm-shoulder-muscle-incr", .1), ("arms/*-lowerarm-muscle-incr", .85), ("legs/*-upperleg-muscle-incr", 1.0), ("legs/*-lowerleg-muscle-incr", .55)):
    for s_ in "lr": V += a * target(n_.replace("*", s_))
V += .35 * target("torso/torso-muscle-pectoral-incr") + .30 * target("torso/torso-muscle-dorsi-incr") + .35 * target("feet/measure-ankle-circ-decr") + .25 * target("hands/measure-wrist-circ-decr")
RAS = {r: target(MD + r + "-male-young") for r in ("asian", "caucasian", "african")}
V += .6 * RAS["asian"] + .25 * RAS["caucasian"] + .15 * RAS["african"]

# ------------------------------------------------------------------ kerangka lama
raw = open(GLB, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; G = json.loads(raw[20:20 + n]); OFF = 28 + n
def akses(i):
    a = G["accessors"][i]; v = G["bufferViews"][a["bufferView"]]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]
    c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    return np.frombuffer(raw, t, a["count"] * c, OFF + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
OTOT = ("otot_bahu_l", "otot_bahu_r", "otot_atas_l", "otot_atas_r", "otot_tengah_l", "otot_tengah_r")      # tulang bantu buatan skrip ini sendiri; tidak ikut dibaca ulang
SK = G["skins"][0]; SK["joints"] = [i for i in SK["joints"] if G["nodes"][i]["name"] not in OTOT]; TULANG = [G["nodes"][i]["name"] for i in SK["joints"]]; IX = {n: i for i, n in enumerate(TULANG)}
IBM = akses(SK["inverseBindMatrices"]).copy()
if "dasar" in SK.get("extras", {}): IBM = np.array(SK["extras"]["dasar"], float).reshape(-1, 16)      # GLB yang sudah diproporsikan menyimpan kerangka asalnya
# bahu kerangka lama selebar 59 cm dari ujung ke ujung; sendinya dirapatkan ke ukuran orang sungguhan, lengan ikut bergeser
BAHU = .200
for s_, sg_ in (("_l", 1), ("_r", -1)):
    ind = np.linalg.inv(IBM[IX["clavicle" + s_]].reshape(4, 4).T); d_ = np.array([sg_ * BAHU - np.linalg.inv(IBM[IX["upperarm" + s_]].reshape(4, 4).T)[0, 3], 0, 0])
    simpul_ = G["nodes"][SK["joints"][IX["upperarm" + s_]]]; simpul_["translation"] = [float(x) for x in np.array(simpul_["translation"]) + np.linalg.inv(ind[:3, :3]) @ d_]
    for n_, i_ in IX.items():
        if n_.endswith(s_) and n_.split("_")[0] in ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"):
            g_ = np.eye(4); g_[:3, 3] = -d_; IBM[i_] = (IBM[i_].reshape(4, 4).T @ g_).T.ravel()
REST = {n: np.linalg.inv(IBM[i].reshape(4, 4).T)[:3, 3] for n, i in IX.items()}
SEMPIT = target("torso/measure-shoulder-dist-decr"); jb_ = meta["joints"]["upperarm01.L____head"]; k_ = TINGGI / np.ptp(V[:13380, 1]); a_ = (V[jb_].mean(0)[0] * k_ - BAHU) / (-SEMPIT[jb_].mean(0)[0] * k_)
print("bahu dirapatkan", round(float(a_), 2), "dari", round(float(V[jb_].mean(0)[0] * k_), 3)); V += a_ * SEMPIT

def nama_q(n):
    s = "_l" if n.endswith(".L") else ("_r" if n.endswith(".R") else ""); b = n[:-2] if s else n
    tetap = {"root": "pelvis", "pelvis": "pelvis", "spine05": "pelvis", "spine04": "spine_01", "spine03": "spine_02", "spine02": "spine_03", "spine01": "spine_03", "breast": "spine_03"}
    if b in tetap: return tetap[b]
    for a, c in (("neck", "neck_01"), ("clavicle", "clavicle"), ("shoulder01", "clavicle"), ("upperarm", "upperarm"), ("lowerarm", "lowerarm"), ("wrist", "hand"), ("metacarpal", "hand"),
                 ("upperleg", "thigh"), ("lowerleg", "calf"), ("foot", "foot"), ("toe", "ball")):
        if b.startswith(a): return c + ("" if a == "neck" else s)
    if b.startswith("finger"):
        k, j = b[6:].split("-"); return "%s_%02d%s" % ({"1": "thumb", "2": "index", "3": "middle", "4": "ring", "5": "pinky"}[k], int(j), s)
    return "Head"
W = np.zeros((len(P0), len(TULANG))); peta = np.array([IX[nama_q(x["name"])] for x in meta["bones"]])
np.add.at(W, (np.repeat(np.arange(len(P0)), np.diff(dasar["wOff"])), peta[dasar["wBone"]]), dasar["wVal"]); W /= np.maximum(W.sum(1, keepdims=True), 1e-9)

# ------------------------------------------------------------------ dari sikap asli ke sikap T
sendi = lambda n: V[meta["joints"][n]].mean(0)
def putar(a, b):
    a, b = N(a), N(b); v = np.cross(a, b); c = a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)
M = {n: (np.eye(3), np.zeros(3)) for n in TULANG}
def rantai(daftar, anak):
    R, t = np.eye(3), np.zeros(3)
    for (tul, h, e, arah) in daftar:
        h2, e2 = R @ h + t, R @ e + t; Q = putar(e2 - h2, np.array(arah, float)); R, t = Q @ R, Q @ (t - h2) + h2; M[tul] = (R, t)
    for a in anak: M[a] = (R, t)
for S, s, x in ((".L", "_l", 1), (".R", "_r", -1)):
    rantai([("upperarm" + s, sendi("upperarm01%s____head" % S), sendi("lowerarm01%s____head" % S), (x, -.02, -.03)),
            ("lowerarm" + s, sendi("lowerarm01%s____head" % S), sendi("wrist%s____head" % S), (x, 0, .02)),
            ("hand" + s, sendi("wrist%s____head" % S), sendi("wrist%s____tail" % S), (x, -.02, .03))], [n for n in TULANG if n.endswith(s) and n.split("_")[0] in ("index", "middle", "ring", "pinky", "thumb")])
    rantai([("thigh" + s, sendi("upperleg01%s____head" % S), sendi("lowerleg01%s____head" % S), (.02 * x, -1, 0)),
            ("calf" + s, sendi("lowerleg01%s____head" % S), sendi("foot%s____head" % S), (0, -1, -.035))], [n for n in TULANG if n.endswith(s) and n.split("_")[0] in ("foot", "ball")])
def sikap(X, w):
    R = np.array([M[n][0] for n in TULANG]); t = np.array([M[n][1] for n in TULANG]); return np.einsum("vb,bij,vj->vi", w, R, X) + w @ t
nB = 13380; VT = sikap(V, W); lo, hi = VT[:nB, 1].min(), VT[:nB, 1].max(); K = TINGGI / (hi - lo)
geser = lambda X: (X - [0, lo, 0]) * K
B = geser(VT)
print("cek sendi (mm):", {n: round(1000 * float(np.linalg.norm(geser(sikap(sendi(j)[None], np.eye(len(TULANG))[[IX[n]]]))[0] - REST[n])), 1) for n, j in
      (("Head", "head____head"), ("lowerarm_l", "lowerarm01.L____head"), ("hand_l", "wrist.L____head"), ("calf_r", "lowerleg01.R____head"), ("foot_r", "foot.R____head"))})

# ------------------------------------------------------------------ ekspresi (geseran titik kepala, satuan meter)
MORF = {"kedip": muka("eyeBlinkLeft", "eyeBlinkRight"), "mulut": muka("jawOpen"),
        "senyum": muka("mouthSmileLeft", "mouthSmileRight") + .6 * muka("cheekSquintLeft", "cheekSquintRight") + .35 * muka("mouthUpperUpLeft", "mouthUpperUpRight", "mouthLowerDownLeft", "mouthLowerDownRight"),
        "garang": muka("browDownLeft", "browDownRight") + .5 * muka("noseSneerLeft", "noseSneerRight", "eyeSquintLeft", "eyeSquintRight") + .4 * muka("mouthStretchLeft", "mouthStretchRight"),
        "kaget": muka("browInnerUp", "browOuterUpLeft", "browOuterUpRight", "eyeWideLeft", "eyeWideRight")}
# muka berbeda tiap pemain: hanya hidung, pipi, mulut, rahang; mata dan tempurung tetap supaya bola mata dan rambut pas
eL, eR = (B[13380:].min(0) * 0 + geser(sendi("eye.L____head")), geser(sendi("eye.R____head")))
dm = np.minimum(np.linalg.norm(B - eL, axis=1), np.linalg.norm(B - eR, axis=1)); hl = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
topeng = hl(.019, .034, dm) * (1 - hl(eL[1] - .002, eL[1] + .02, B[:, 1])) * hl(eL[2] - .085, eL[2] - .05, B[:, 2]) * hl(eL[1] - .165, eL[1] - .13, B[:, 1])
rata = .6 * RAS["asian"] + .25 * RAS["caucasian"] + .15 * RAS["african"]
def wajah(D): D = D - D[[i for i in range(nB) if dm[i] < .03]].mean(0); return D * topeng[:, None]
MORF["wajah1"] = wajah(1.3 * (RAS["african"] - rata))
MORF["wajah2"] = wajah(1.2 * (RAS["asian"] - rata) + .7 * target("head/head-round"))
MORF["wajah3"] = wajah(.8 * (RAS["caucasian"] - rata) + .8 * target("head/head-rectangular") + .6 * target("chin/chin-width-incr"))
MORF["wajah4"] = wajah(target("nose/nose-scale-horiz-incr") * .7 + target("mouth/mouth-scale-horiz-incr") * .5 + target("head/head-triangular") * .7)
chubby = sum(a_ * (target(MD + "universal-male-young-%smuscle-maxweight" % m_) - target(MD + "universal-male-young-%smuscle-averageweight" % m_)) for m_, a_ in tiga(.68).items())
MORF["wajah5"] = wajah(.75 * chubby + .5 * target("head/head-round"))
# geseran yang bisa diatur sendiri di layar Ubah penampilan: satu arah bernilai +1, lawannya -1
def dua(*n): return sum(.5 * (target(a + "-" + b_) - target(a + "-" + c)) for a, b_, c in n)
lr = lambda n, b_, c: [(n.replace("*", s_), b_, c) for s_ in "lr"]
MORF["rahang"] = 1.5 * wajah(dua(("chin/chin-width", "incr", "decr"), ("chin/chin-bones", "incr", "decr")))
MORF["dagu"] = .75 * wajah(dua(("chin/chin-height", "incr", "decr"), ("chin/chin-prominent", "incr", "decr")))
MORF["pipi"] = 1.4 * wajah(dua(*lr("cheek/*-cheek-volume", "incr", "decr"), *lr("cheek/*-cheek-bones", "incr", "decr")))
MORF["hidung"] = 1.5 * wajah(dua(("nose/nose-scale-horiz", "incr", "decr"), ("nose/nose-volume", "incr", "decr")))
MORF["mancung"] = 1.15 * wajah(dua(("nose/nose-scale-depth", "incr", "decr"), ("nose/nose-hump", "incr", "decr")))
MORF["bibir"] = 1.4 * wajah(dua(("mouth/mouth-upperlip-volume", "incr", "decr"), ("mouth/mouth-lowerlip-volume", "incr", "decr"), ("mouth/mouth-scale-horiz", "incr", "decr")))
ta = hl(.012, .022, dm) * hl(eL[1] + .004, eL[1] + .014, B[:, 1]) * (1 - hl(eL[1] + .045, eL[1] + .07, B[:, 1])) * hl(eL[2] - .05, eL[2] - .02, B[:, 2])
MORF["alis"] = .8 * dua(("eyebrows/eyebrows-trans", "forward", "backward"), ("eyebrows/eyebrows-trans", "down", "up"), ("eyebrows/eyebrows-angle", "down", "up")) * ta[:, None]
# mata, telinga, dan panjang hidung: yang membuat orang langsung dikenali beda. Bola matanya tetap, hanya kelopaknya yang bergerak
kelopak = 1 - hl(.024, .040, dm)
MORF["mata"] = 1.25 * dua(*lr("eyes/*-eye-height1", "incr", "decr"), *lr("eyes/*-eye-height2", "incr", "decr"), *lr("eyes/*-eye-height3", "incr", "decr")) * kelopak[:, None]
MORF["sudut"] = 1.3 * dua(*lr("eyes/*-eye-corner2", "up", "down"), *lr("eyes/*-eye-corner1", "down", "up"), *lr("eyes/*-eye-eyefold-angle", "up", "down")) * kelopak[:, None]
MORF["lipat"] = 1.2 * dua(*lr("eyes/*-eye-eyefold", "concave", "convex"), *lr("eyes/*-eye-epicanthus", "out", "in"), *lr("eyes/*-eye-bag", "incr", "decr")) * kelopak[:, None]
MORF["panjang"] = .6 * wajah(dua(("nose/nose-scale-vert", "incr", "decr"), ("nose/nose-point", "down", "up"), ("nose/nose-base", "down", "up")))
MORF["telinga"] = 1.1 * dua(*lr("ears/*-ear-wing", "incr", "decr"), *lr("ears/*-ear-scale", "incr", "decr"))
# umur dan jenis kelamin: muka utuh dari badan MakeHuman lain, disamakan dulu letak dan jarak matanya
def orang(jenis, umur): return P0 + target(MD + "universal-%s-%s-averagemuscle-averageweight" % (jenis, umur)) + sum(a_ * target(MD + "%s-%s-%s" % (r, jenis, umur)) for r, a_ in (("asian", .6), ("caucasian", .25), ("african", .15)))
def tengah_mata(X): a_, b_ = (X[meta["joints"]["eye.%s____head" % q]].mean(0) for q in "LR"); return (a_ + b_) / 2, np.linalg.norm(a_ - b_)
muka_utuh = hl(.013, .028, dm) * (1 - hl(eL[1] + .035, eL[1] + .068, B[:, 1])) * hl(eL[2] - .085, eL[2] - .045, B[:, 2]) * hl(eL[1] - .165, eL[1] - .125, B[:, 1])
def lain(jenis, umur):
    A_, C_ = orang("male", "young"), orang(jenis, umur); (ca, ja_), (cc, jc) = tengah_mata(A_), tengah_mata(C_); return ((C_ - cc) * ja_ / jc + ca - A_) * muka_utuh[:, None]
MORF["anak"] = lain("male", "child"); MORF["perempuan"] = lain("female", "young"); MORF["tua"] = lain("male", "old") + .8 * dua(("head/head-age", "incr", "decr")) * muka_utuh[:, None]
MORF = {k: v * K for k, v in MORF.items()}
IBM_DASAR = IBM.copy()

# ------------------------------------------------------------------ proporsi (tools/proporsi.json)
# Badan dan baju dibentuk dalam ukuran asal, lalu di akhir semuanya dipetakan ke ukuran di berkas itu bersama kerangkanya.
from scipy.interpolate import PchipInterpolator
UK = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "proporsi.json")))
def kurva(x, y):      # mulus dan tidak bergelombang; di luar ujungnya lurus mengikuti kemiringan terakhir
    f = PchipInterpolator(x, y); x, y = np.array(x, float), np.array(y, float); a, b_ = (y[1] - y[0]) / (x[1] - x[0]), (y[-1] - y[-2]) / (x[-1] - x[-2])
    return lambda v: np.where(v < x[0], y[0] + (v - x[0]) * a, np.where(v > x[-1], y[-1] + (v - x[-1]) * b_, f(np.clip(v, x[0], x[-1]))))
uB, uL, uK, uJ = UK["badan"], UK["lengan"], UK["kaki"], UK["baju"]; DAGU, PUNCAK = 1.588, TINGGI; SKEP = (UK["kepala"]["puncak_y"] - UK["kepala"]["dagu_y"]) / (PUNCAK - DAGU)
KY = kurva([0, .078, .385, .539, .876, .903, 1.15, 1.355, 1.456, 1.53, DAGU, PUNCAK], [0, uK["mata_kaki"][1], uK["betis_y"], uK["lutut"][1], uB["selangkangan_y"] - .010, uB["selangkangan_y"] + .002, uB["pusar_y"], uB["dada_y"], uL["bahu"][1], UK["leher"]["dasar_y"], UK["kepala"]["dagu_y"], UK["kepala"]["puncak_y"]])
def balik_y(v): y = np.linspace(0, TINGGI, 20001); return float(np.interp(v, KY(y), y))
CELANA_Y, KAUSKAKI_Y, KAUS_Y = (balik_y(uJ[k]) for k in ("ujung_celana_y", "ujung_kaus_kaki_y", "ujung_kaus_y")); print("dalam ukuran asal: ujung celana %.3f, ujung kaus kaki %.3f" % (CELANA_Y, KAUSKAKI_Y))
print("geseran muka (mm)", {k: round(1000 * float(np.linalg.norm(v, axis=1).max()), 1) for k, v in MORF.items()})

# ------------------------------------------------------------------ ukuran badan: geseran titik badan dasar, dipindah ke baju lewat titik terdekat
def badan_lain(D):
    X = geser(sikap(V + D, W)); d = X - B; d[:, 1] *= .25      # tinggi dan sendi tetap, supaya semua gerakan pas
    return d * ((1 - hl(1.40, 1.50, B[:, 1])) + (np.abs(B[:, 0]) > .15) * hl(1.40, 1.50, B[:, 1]))[:, None]
kurus = sum(a_ * (target(MD + "universal-male-young-%smuscle-minweight" % m_) - target(MD + "universal-male-young-%smuscle-averageweight" % m_)) for m_, a_ in tiga(.68).items())
otot = sum(c_ * (target(MD + "universal-male-young-minmuscle-%sweight" % w_) - target(MD + "universal-male-young-averagemuscle-%sweight" % w_)) for w_, c_ in tiga(.45).items())
UKURAN = {"gempal": badan_lain(1.05 * chubby), "ramping": badan_lain(.55 * kurus + .5 * otot)}

# ------------------------------------------------------------------ pakaian dan tempelan: tiap titik mengikuti tiga titik badan
def tempel(f, X=None, w=True):
    m_, a = pak("proxies/%s.pack" % f); r = a["refs"].reshape(-1, 3).astype(int); q = a["weights"].reshape(-1, 3).astype(float); o = a["offsets"].reshape(-1, 3).astype(float)
    sk = np.array([abs(V[i, k] - V[j, k]) / d for k, (i, j, d) in enumerate(m_["scale"])])
    return dict(X=np.einsum("vk,vkj->vj", q, V[r]) + o * sk, W=N1(np.einsum("vk,vkb->vb", q, W[r])), F=a["faceVerts"].reshape(-1, 4).astype(int), U=a["faceUVs"].reshape(-1, 4).astype(int), uv=a["uvs"].reshape(-1, 2).astype(float), r=r, q=q)
N1 = lambda w: np.maximum(w, 0) / np.maximum(np.maximum(w, 0).sum(1, keepdims=True), 1e-9)
def pasang(d): d["X"] = geser(sikap(d["X"], d["W"])); return d
def segitiga(F): return np.concatenate([F[:, [0, 1, 2]], F[:, [0, 2, 3]]])
def bersih(T): return T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
def normal(X, T):
    n_ = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]); o = np.zeros_like(X)
    for k in range(3): np.add.at(o, T[:, k], n_)
    return N(o)
def pulau(F, n):
    p = np.arange(n)
    def cari(i):
        while p[i] != i: p[i] = p[p[i]]; i = p[i]
        return i
    for f in F:
        for k in f[1:]: p[cari(k)] = cari(f[0])
    return np.array([cari(i) for i in range(n)])
def potong(d, pilih):   # sisakan muka tertentu
    d = dict(d); d["F"], d["U"] = d["F"][pilih], d["U"][pilih]; return d
def iris(d, nilai):
    """Potong rapi di nilai==0 (simpan yang positif): segitiga yang melintasi garis dibelah."""
    T, U = d["T"], d["TU"]; X, Wt, uv, S_ = list(d["X"]), list(d["W"]), list(d["uv"]), list(nilai); T2, U2, tv, tu = [], [], {}, {}
    def tengah(i, j, a, b):
        k = (min(i, j), max(i, j)); t = S_[i] / (S_[i] - S_[j])
        if k not in tv: tv[k] = len(X); X.append(X[i] + (X[j] - X[i]) * t); Wt.append(Wt[i] + (Wt[j] - Wt[i]) * t); S_.append(0.0)
        k2 = (min(a, b), max(a, b))
        if k2 not in tu: tu[k2] = len(uv); uv.append(uv[a] + (uv[b] - uv[a]) * t)
        return tv[k], tu[k2]
    for t, u in zip(T, U):
        p, q = [], []
        for k in range(3):
            i, j, a, b = t[k], t[(k + 1) % 3], u[k], u[(k + 1) % 3]
            if S_[i] >= 0: p.append(i); q.append(a)
            if (S_[i] > 0 > S_[j]) or (S_[i] < 0 < S_[j]): x, y = tengah(i, j, a, b); p.append(x); q.append(y)
        for k in range(1, len(p) - 1): T2.append((p[0], p[k], p[k + 1])); U2.append((q[0], q[k], q[k + 1]))
    return dict(d, X=np.array(X), W=np.array(Wt), uv=np.array(uv), T=np.array(T2), TU=np.array(U2))
def haluskan(d):
    """Satu kali pembagian Loop: tiap segitiga jadi empat dan lekuknya membulat; tepi terbuka tetap di garis tepinya."""
    T, U = d["T"], d["TU"]; ada = np.unique(T); ke = np.full(len(d["X"]), -1); ke[ada] = np.arange(len(ada)); T = ke[T]; A = np.c_[d["X"][ada], d["W"][ada]]; n_ = len(ada)
    s = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); e, inv, cn = np.unique(s, axis=0, return_inverse=True, return_counts=True); inv = inv.reshape(-1); m_ = len(T)
    lawan = np.zeros((len(e), A.shape[1])); np.add.at(lawan, inv, A[np.concatenate([T[:, 2], T[:, 0], T[:, 1]])]); buka = cn == 1
    tg = A[e].mean(1); E = np.where(buka[:, None], tg, .75 * tg + .125 * lawan)
    val = np.bincount(e.ravel(), minlength=n_); jml = np.zeros_like(A); np.add.at(jml, e[:, 0], A[e[:, 1]]); np.add.at(jml, e[:, 1], A[e[:, 0]])
    be = np.where(val == 3, 3 / 16, 3 / (8 * np.maximum(val, 1)))[:, None]; V2 = A * (1 - val[:, None] * be) + jml * be
    eb = e[buka]; jb_ = np.zeros_like(A); nb_ = np.bincount(eb.ravel(), minlength=n_); np.add.at(jb_, eb[:, 0], A[eb[:, 1]]); np.add.at(jb_, eb[:, 1], A[eb[:, 0]]); tp_ = nb_ == 2; V2[tp_] = .75 * A[tp_] + .125 * jb_[tp_]; V2[(nb_ > 0) & ~tp_] = A[(nb_ > 0) & ~tp_]
    a, b, c = T.T; ab, bc, ca = (inv[k * m_:(k + 1) * m_] + n_ for k in range(3)); T2 = np.concatenate([np.c_[a, ab, ca], np.c_[b, bc, ab], np.c_[c, ca, bc], np.c_[ab, bc, ca]])
    su = np.sort(np.concatenate([U[:, [0, 1]], U[:, [1, 2]], U[:, [2, 0]]]), 1); eu, iu = np.unique(su, axis=0, return_inverse=True); iu = iu.reshape(-1); nu = len(d["uv"]); a, b, c = U.T; ab, bc, ca = (iu[k * m_:(k + 1) * m_] + nu for k in range(3))
    U2 = np.concatenate([np.c_[a, ab, ca], np.c_[b, bc, ab], np.c_[c, ca, bc], np.c_[ab, bc, ca]]); H = np.concatenate([V2, E])
    return dict(X=H[:, :3], W=N1(H[:, 3:]), T=T2, uv=np.concatenate([d["uv"], d["uv"][eu].mean(1)]), TU=U2)
def tri(d): d["T"] = segitiga(d["F"]); d["TU"] = segitiga(d["U"]); ok = (d["T"][:, 0] != d["T"][:, 1]) & (d["T"][:, 1] != d["T"][:, 2]) & (d["T"][:, 0] != d["T"][:, 2]); d["T"], d["TU"] = d["T"][ok], d["TU"][ok]; return d

baju = pasang(tempel("outfit_male_casualsuit06")); pl = pulau(baju["F"], len(baju["X"])); bagian = {}
for r_ in np.unique(pl[baju["F"][:, 0]]):
    y = baju["X"][pl == r_]; print("pulau baju", len(y), y.min(0).round(3), y.max(0).round(3))
    bagian[r_] = "atas" if y[:, 1].max() > 1.3 else "bawah"
muka_atas = np.array([bagian[pl[f[0]]] == "atas" for f in baju["F"]])
jersey, celana = tri(potong(baju, muka_atas)), tri(potong(baju, ~muka_atas))
import trimesh
def setangkup(d):
    """Baju bawaannya melar sebelah sampai 3 cm. Tiap titik dirata-ratakan dengan permukaan cerminannya sampai kiri dan kanan sama."""
    tukar = np.array([IX[n[:-2] + {"_l": "_r", "_r": "_l"}[n[-2:]]] if n[-2:] in ("_l", "_r") else IX[n] for n in TULANG]); c_ = np.array([-1., 1, 1]); X = d["X"].copy(); W_ = d["W"].copy(); T = d["T"]; ada = np.unique(T)
    for _ in range(5):
        tm_ = trimesh.Trimesh(X, T, process=False); dk, _j, f_ = trimesh.proximity.closest_point(tm_, X[ada] * c_); bc = trimesh.triangles.points_to_barycentric(X[T[f_]], dk)
        W_[ada] = N1(.5 * (W_[ada] + np.einsum("vk,vkb->vb", np.clip(bc, 0, 1), W_[T[f_]])[:, tukar])); X[ada] = .5 * (X[ada] + dk * c_)
    return dict(d, X=X, W=W_)
jersey, celana = setangkup(jersey), setangkup(celana)
import scipy.ndimage as nd, scipy.sparse as sp
def bahu_landai(d):
    """Garis leher ke bahu: kain di atas sendi lebih ikut tulang selangka, dan ujung bahunya ditipiskan supaya tidak menggembung saat lengan turun."""
    # lipatan dalam di ujung lengan dibuang: tinggal satu lapis kain yang bersih
    d = iris(d, .333 - np.abs(d["X"][:, 0])); X = d["X"]; T = d["T"]; pt_ = X[T].mean(1); no_ = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])
    dlm = (np.abs(pt_[:, 0]) > .27) & ((no_[:, 1] * (pt_[:, 1] - 1.449) + no_[:, 2] * (pt_[:, 2] - .013)) < 0); print("lapis dalam lengan baju dibuang", int(dlm.sum()), "segitiga"); d = dict(d, T=T[~dlm], TU=d["TU"][~dlm])
    X = X.copy(); ax = np.abs(X[:, 0]); X[:, 0] = np.where(ax > .29, np.sign(X[:, 0]) * (.29 + (ax - .29) * 1.45), X[:, 0])
    W_ = d["W"].copy(); ax = np.abs(X[:, 0]); yj = REST["upperarm_l"][1]; naik_ = hl(yj - .03, yj + .03, X[:, 1])
    for s_, sg_ in (("_l", 1), ("_r", -1)):
        m_ = (X[:, 0] * sg_ > 0) * naik_; u, c = IX["upperarm" + s_], IX["clavicle" + s_]; ambil = W_[:, u] * m_ * .92 * (1 - hl(BAHU - .050, BAHU + .045, ax)); W_[:, u] -= ambil; W_[:, c] += ambil
    # tinggi garis bahu yang dituju di tiap jarak dari tengah (diukur dari gambar patokan): membulat dari kerah sampai ujung lengan
    kx = np.array([.080, .100, .120, .140, .160, .180, .200, .220, .245, .280, .320, .360]); ky = np.array([1.560, 1.551, 1.542, 1.532, 1.521, 1.509, 1.498, 1.491, 1.489, 1.494, 1.499, 1.500])
    pakai_ = np.unique(d["T"]); pt = np.arange(.07, .36, .005); at_ = [X[pakai_][(np.abs(ax[pakai_] - x_) < .009) & (X[pakai_][:, 1] > yj), 1] for x_ in pt]
    ada_ = np.array([len(a_) > 0 for a_ in at_]); at_ = np.interp(pt, pt[ada_], [a_.max() for a_ in at_ if len(a_)]); at_ = nd.gaussian_filter1d(at_, 1.5, mode="nearest")
    f_ = (np.interp(ax, kx, ky) - yj) / (np.interp(ax, pt, at_) - yj); f_ = 1 + (f_ - 1) * hl(.075, .095, ax); X[:, 1] = np.where(X[:, 1] > yj, yj + (X[:, 1] - yj) * f_, X[:, 1])
    # lengan baju dibulatkan di sekeliling tulang: sisi belakangnya aslinya 2 cm lebih tebal dan jadi benjolan di bahu saat lengan berputar
    cy, cz = 1.449, .013; dy, dz = X[:, 1] - cy, X[:, 2] - cz; r = np.maximum(np.hypot(dy, dz), 1e-6); bawah = np.clip(-dy / r, 0, 1); s_ = hl(.180 + .085 * bawah, .240 + .085 * bawah, ax) * (X[:, 1] > 1.33)
    ry, rz = .0400 + .0115 * hl(.22, .30, ax) + .0060 * hl(.27, .34, ax), .047 + .006 * hl(.22, .29, ax) + .0140 * hl(.26, .33, ax); tuju = 1 / np.sqrt((dy / r / ry) ** 2 + (dz / r / rz) ** 2); f = 1 + (np.minimum(tuju / r, 1.08) - 1) * s_ * .9; X[:, 1], X[:, 2] = cy + dy * f, cz + dz * f
    return dict(d, X=X, W=N1(W_))
jersey = bahu_landai(jersey)
def anatomi(X, W_):
    """Bentuk yang hilang di model dasar: ujung tulang siku dan lipatan dalamnya, tempurung lutut, betis yang tidak berlebihan. Bobot sendi ikut dirapikan
    supaya siku dan lutut benar-benar menyudut saat ditekuk, bukan melengkung seperti selang."""
    X, W_ = X.copy(), W_.copy(); gs = lambda *q: np.exp(-sum(((a - b) / c) ** 2 for a, b, c in q))
    for s_, sg_ in (("_l", 1), ("_r", -1)):
        e = REST["lowerarm" + s_]; u, l = IX["upperarm" + s_], IX["lowerarm" + s_]; m = (X[:, 0] * sg_ > .30) & (X[:, 1] > 1.2)
        t = X[:, 0] * sg_ - abs(e[0]); r = X[:, 1:] - e[1:]; bl = np.clip(-r[:, 1] / .034, -1, 1)      # +1 sisi luar (tulang siku), -1 sisi dalam (lipatan)
        pus = np.interp(bl, [-1, 0, 1], [.004, -.006, -.026]); leb = np.interp(bl, [-1, 0, 1], [.013, .022, .022]); jm = W_[:, u] + W_[:, l]; k = hl(pus - leb, pus + leb, t)
        W_[m, l] = (jm * k)[m]; W_[m, u] = (jm * (1 - k))[m]
        q = m & (np.abs(t) < .16); d = np.zeros_like(X)
        d[:, 2] -= .011 * gs((t, -.010, .017), (r[:, 0], -.002, .017)) * hl(.0, .02, -r[:, 1])      # tulang siku
        d[:, 2] += .0035 * gs((t, .030, .016), (r[:, 0], 0, .022)) * hl(.0, .02, -r[:, 1]) + .003 * gs((t, -.045, .016), (r[:, 0], 0, .022)) * hl(.0, .02, -r[:, 1])      # cekung di kedua sisinya
        d[:, 2] -= .004 * gs((t, .002, .010)) * hl(.0, .02, r[:, 1])      # lipatan dalam
        X[q] += d[q]
        # kaki: betis dirampingkan terhadap sumbu tulangnya, tempurung lutut dan cekungan di bawahnya
        kn, an = REST["calf" + s_], REST["foot" + s_]; m = (X[:, 0] * sg_ > .02) & (X[:, 1] < .62) & (X[:, 1] > .09); f = np.clip((kn[1] - X[:, 1]) / (kn[1] - an[1]), 0, 1); c = kn[None] + (an - kn)[None] * f[:, None]
        g_ = hl(.60, .47, X[:, 1]) * hl(.13, .27, X[:, 1]); o = X - c; o[:, 0] *= 1 - BETIS[0] * g_; o[:, 2] *= 1 - np.where(o[:, 2] < 0, BETIS[1], BETIS[2]) * g_; Y = c + o
        X[m, 0], X[m, 2] = Y[m, 0], Y[m, 2]; dx = X[:, 0] - kn[0]; dp = hl(.0, .02, X[:, 2] - kn[2]); z = np.zeros(len(X))
        z += .0065 * gs((X[:, 1], kn[1] + .014, .024), (dx, 0, .024)) * dp - .0035 * gs((X[:, 1], kn[1] - .030, .013), (dx, 0, .030)) * dp + .0035 * gs((X[:, 1], kn[1] - .062, .015), (dx, 0, .018)) * dp
        q = (X[:, 0] * sg_ > .02) & (np.abs(X[:, 1] - kn[1]) < .14); X[q, 2] += z[q]
        # tungkai bawah model dasar melengkung ke belakang: digeser supaya paha, lutut, dan mata kaki segaris dari samping
        q = (X[:, 0] * sg_ > .0) & (np.abs(X[:, 0]) < .30) & (X[:, 1] < .92); X[q, 2] += np.interp(X[q, 1], [.075, .16, .30, .44, .52, .60, .70, .82, .92], [0, .004, .012, .017, .013, .003, -.005, -.004, 0])
    return X, W_
BETIS = (.05, .10, .03)
B, W = anatomi(B, W)
badan = dict(X=B, W=W, uv=UV0, F=FV, U=FU); normB = normal(B, segitiga(FV[:]))


# ------------------------------------------------------------------ pola futsal
def longgar(d, f): d["X"] = d["X"] + normal(d["X"], d["T"]) * f(d["X"])[:, None]; return d
celana = iris(celana, celana["X"][:, 1] - CELANA_Y)
def lebar(X):     # celana futsal melebar ke bawah, tapi tidak menembus paha sebelah
    Y = X.copy(); s = np.sign(X[:, 0]); r = X - np.c_[s * .098, X[:, 1], np.full(len(X), .002)]; t = 1 - hl(.62, .98, X[:, 1])
    luar = np.where(r[:, 0] * s > 0, .32, .06); Y[:, 0] += r[:, 0] * luar * t; Y[:, 2] += r[:, 2] * .26 * t; return Y
celana["X"] = lebar(celana["X"])
# pinggul celana selonggar ujung jersey, jadi keduanya menyambung; yang tertutup jersey tetap rapat
celana = longgar(celana, lambda X: .004 * hl(.985, .93, X[:, 1]) * hl(.70, .84, X[:, 1])); celana["X"][:, 0] *= 1 - .025 * hl(.84, .91, celana["X"][:, 1])
jersey = longgar(jersey, lambda X: .004 + .007 * (1 - hl(1.0, 1.32, X[:, 1])) * (np.abs(X[:, 0]) < .215) + .004 * hl(.27, .34, np.abs(X[:, 0])))
kaki = tri(potong(badan, (np.abs(B[FV][:, :, 0]) < .3).all(1) & (B[FV][:, :, 1] < .5).all(1)))
kaus = iris(dict(kaki, X=B + normB * (-.004 + .0075 * hl(.078, .112, B[:, 1]))[:, None]), KAUSKAKI_Y - B[:, 1])      # di dalam sepatu dikecilkan supaya tidak menembus
kaus = haluskan(kaus); kaus = iris(kaus, kaus["X"][:, 1] - .082 - .040 * hl(.012, .035, kaus["X"][:, 2]))      # telapaknya tertutup sepatu
nk_ = normB[cKDTree(B[:nB]).query(kaus["X"])[1]]; kaus["X"] = kaus["X"] + nk_ * (.0025 * hl(KAUSKAKI_Y - .041, KAUSKAKI_Y - .035, kaus["X"][:, 1]))[:, None]      # karet di ujung atas lebih tebal
def jahit(d):      # potongan kain yang bertemu di jahitan disatukan titiknya, jadi tidak ada celah dan bayangannya menyambung
    ada = np.unique(d["T"]); ps = cKDTree(d["X"][ada]).query_pairs(.0012, output_type="ndarray"); ke = np.arange(len(d["X"]))
    for a_, b_ in np.sort(ada[ps], 1)[np.argsort(np.sort(ada[ps], 1)[:, 0])]: ke[b_] = min(ke[b_], ke[a_])
    T = ke[d["T"]]; ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2]); print("jahit", len(ps), "pasang,", int((~ok).sum()), "segitiga hilang"); return dict(d, T=T[ok], TU=d["TU"][ok])
def jatuh(d):
    """Ujung bawah kaus aslinya berkaret dan menggembung. Dipotong di atas lipatannya, lalu kainnya dijatuhkan lurus sampai sedikit di luar celana."""
    dalam = 1.15; X = d["X"]; sd = lambda X: np.arctan2(X[:, 0], X[:, 2] - .012); jr = lambda X: np.hypot(X[:, 0], X[:, 2] - .012)
    ujung = lambda a: .966 - .016 * np.cos(a); d = iris(d, X[:, 1] - ujung(sd(X)) - .020); X = d["X"].copy(); a, r = sd(X), jr(X); bn = np.linspace(-np.pi, np.pi, 73)
    def keliling(P, y0, y1, luar):      # jari-jari per sudut, dibuat setangkup dan mulus
        q = (P[:, 1] > y0) & (P[:, 1] < y1); a_, r_ = sd(P[q]), jr(P[q]); v = np.array([np.percentile(r_[np.abs((a_ - b_ + np.pi) % (2 * np.pi) - np.pi) < .22], luar) for b_ in bn]); v = .5 * (v + v[::-1]); v = nd.gaussian_filter1d(v[:-1], 2.0, mode="wrap"); return np.r_[v, v[0]]
    pa = np.unique(d["T"]); atas = keliling(X[pa], dalam - .03, dalam + .03, 60); bawah = np.maximum(keliling(celana["X"][np.unique(celana["T"])], min(.930, KAUS_Y - .02), .995, 95) + .012 + .012 * np.clip(-np.cos(bn), 0, 1), atas * .935)
    y0 = ujung(a) + .020; t = np.clip((dalam - X[:, 1]) / (dalam - y0), 0, 1); yb = KAUS_Y; X[:, 1] = np.where(X[:, 1] < dalam, dalam - t * (dalam - yb), X[:, 1]); tuju = np.interp(a, bn, atas) * (1 - t ** 1.2) + np.interp(a, bn, bawah) * t ** 1.2
    r2 = r + (tuju - r) * hl(0, .45, t); X[:, 0], X[:, 2] = r2 * np.sin(a), .012 + r2 * np.cos(a)
    global KELILING; KELILING = (bn, atas, bawah, dalam, yb); return dict(d, X=X)
jersey = jatuh(jersey)
jersey, celana = haluskan(jahit(jersey)), haluskan(jahit(celana))
def ratakan(d, kuat, kali, titik=False):
    """Bobot sendi (dan letak titik bila diminta) dirata-ratakan dengan tetangganya di permukaan kain, sebesar `kuat` per titik."""
    T = d["T"]; e = np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0); n_ = len(d["X"]); A_ = sp.coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n_, n_)).tocsr()
    A_ = sp.diags(1 / np.maximum(np.asarray(A_.sum(1)).ravel(), 1)) @ A_; X, W_ = d["X"].copy(), d["W"].copy(); ada = np.zeros(n_, bool); ada[T] = True; k = (kuat * ada)[:, None]
    for _ in range(kali):
        W_ += (A_ @ W_ - W_) * k
        if titik: X += (A_ @ X - X) * k * .5
    return dict(d, X=X, W=N1(W_))
def urai(d):
    """Lipatan lama yang tertindih di perut diurai sampai titiknya tersebar rata, tetap menempel di bentuk kaus yang jatuh lurus; lalu ujungnya bergerak bersama celana."""
    bn, atas, bawah, dalam, yb = KELILING; T = d["T"]; e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); es, cn = np.unique(np.sort(e, 1), axis=0, return_counts=True); n_ = len(d["X"])
    tepi_ = np.zeros(n_, bool); tepi_[es[cn == 1]] = True; A_ = sp.coo_matrix((np.ones(2 * len(es)), (np.r_[es[:, 0], es[:, 1]], np.r_[es[:, 1], es[:, 0]])), (n_, n_)).tocsr(); A_ = sp.diags(1 / np.maximum(np.asarray(A_.sum(1)).ravel(), 1)) @ A_
    X = d["X"].copy(); ada = np.zeros(n_, bool); ada[T] = True; k = (.7 * hl(1.17, 1.09, X[:, 1]) * ada * ~tepi_)[:, None]; bebas = k[:, 0] > 0
    for _ in range(400):
        X += (A_ @ X - X) * k; a, r = np.arctan2(X[:, 0], X[:, 2] - .012), np.hypot(X[:, 0], X[:, 2] - .012); t = np.clip((dalam - X[:, 1]) / (dalam - yb), 0, 1)
        r2 = r + (np.interp(a, bn, atas) * (1 - t ** 1.2) + np.interp(a, bn, bawah) * t ** 1.2 - r) * hl(0, .45, t); X[bebas, 0], X[bebas, 2] = (r2 * np.sin(a))[bebas], (.012 + r2 * np.cos(a))[bebas]
    a, t = np.arctan2(X[:, 0], X[:, 2] - .012), np.clip((dalam - X[:, 1]) / (dalam - yb), 0, 1); l_ = 1 + .028 * np.sin(5 * np.abs(a) + .6) * np.sin(np.abs(a)) * hl(.35, 1, t); X[:, 0] *= l_; X[:, 2] = .012 + (X[:, 2] - .012) * l_      # lipatan lembut, sama kiri dan kanan
    ax = np.abs(X[:, 0]); X[:, 0] *= 1 - .050 * hl(1.30, 1.14, X[:, 1]) * hl(.96, 1.10, X[:, 1]) + .035 * hl(1.22, 1.32, X[:, 1]) * hl(1.45, 1.38, X[:, 1]) * (1 - hl(.185, .215, ax)); dp_ = X[:, 2] > .012; X[:, 2] = .012 + (X[:, 2] - .012) * (1 - np.where(dp_, .17, .05) * hl(1.34, 1.14, X[:, 1]) * hl(.93, 1.06, X[:, 1]))      # dada lebar, pinggang ramping
    pc = np.unique(celana["T"]); k = hl(1.10, .98, X[:, 1])[:, None]; dk = cKDTree(celana["X"][pc]).query(X, k=90); bt = np.exp(-(dk[0] ** 2 - dk[0][:, :1] ** 2) / .032 ** 2); wc = np.einsum("vk,vkb->vb", bt / bt.sum(1, keepdims=True), celana["W"][pc][dk[1]])
    return dict(d, X=X, W=N1(d["W"] * (1 - k) + wc * k))
celana = ratakan(celana, .9 * hl(.075, .03, np.abs(celana["X"][:, 0])) * hl(.80, .85, celana["X"][:, 1]), 25, True)
def kaki_celana(d):
    """Pipa celana mengikuti bentuk paha: rapat di depan (kain menempel di paha yang terangkat), longgar di belakang dan sisi luar (menjuntai)."""
    X = d["X"].copy(); bn = np.linspace(-np.pi, np.pi, 49); yy = np.arange(.60, .94, .02); kulit_ = B[:nB]
    for sg_ in (1, -1):
        pus = lambda y: np.c_[sg_ * np.interp(y, [.60, .90], [.110, .098]), np.interp(y, [.60, .90], [.004, -.004])]
        q = (kulit_[:, 0] * sg_ > .0) & (np.abs(kulit_[:, 0]) < .27) & (kulit_[:, 1] > .55) & (kulit_[:, 1] < .95); P = kulit_[q]; o = P[:, [0, 2]] - pus(P[:, 1]); a_, r_ = np.arctan2(o[:, 0] * sg_, o[:, 1]), np.hypot(o[:, 0], o[:, 1]); tb = np.zeros((len(yy), len(bn)))
        for i, y in enumerate(yy):
            w = np.exp(-((P[:, 1] - y) / .016) ** 2)[None] * np.exp(-((((a_[None] - bn[:, None]) + np.pi) % (2 * np.pi) - np.pi) / .20) ** 2); tb[i] = (w * r_[None]).sum(1) / np.maximum(w.sum(1), 1e-9)
        m = (X[:, 0] * sg_ > 1e-4) & (X[:, 1] < .94); Y = X[m]; c = pus(Y[:, 1]); o = Y[:, [0, 2]] - c; a, r = np.arctan2(o[:, 0] * sg_, o[:, 1]), np.hypot(o[:, 0], o[:, 1]); t = hl(.87, CELANA_Y - .015, Y[:, 1])
        dasar_ = nd.map_coordinates(tb, [np.clip((Y[:, 1] - yy[0]) / .02, 0, len(yy) - 1), (a + np.pi) / (2 * np.pi) * 48], order=1, mode="nearest")      # a: 0 depan, +90 sisi luar, 180 belakang, -90 sisi dalam
        longgar_ = .008 + .018 * t * np.clip(-np.cos(a), 0, 1) + .010 * t * np.clip(np.sin(a), 0, 1) ** 1.5 + .004 * t * np.clip(-np.sin(a), 0, 1); lipit = .0030 * t * np.sin(6 * a + .9 + 2.5 * t) * np.clip(1.15 - np.cos(a), 0, 1)
        dasar_ = dasar_ - .013 * np.clip(np.sin(a), 0, 1) * hl(CELANA_Y + .02, CELANA_Y + .09, Y[:, 1]); tuju = dasar_ + longgar_ + lipit; k = hl(.93, .80, Y[:, 1])      # sisi luar pinggul diratakan, kulitnya tidak ada di sini; r2 = r + (tuju - r) * k; Y[:, 0] = c[:, 0] + sg_ * r2 * np.sin(a); Y[:, 2] = c[:, 1] + r2 * np.cos(a)
        Y[:, 0] = sg_ * np.maximum(Y[:, 0] * sg_, np.minimum(.003, np.abs(X[m, 0]))); X[m] = Y
    return dict(d, X=X)
def lipat(d, pilih, masuk=.0032, naik_=.011):
    """Ujung kain dilipat ke dalam, jadi kelihatan tebal seperti jahitan sungguhan, bukan kertas."""
    T, U, X = d["T"], d["TU"], d["X"]; es = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); eu = np.concatenate([U[:, [0, 1]], U[:, [1, 2]], U[:, [2, 0]]]); _, iv, cn = np.unique(np.sort(es, 1), axis=0, return_inverse=True, return_counts=True)
    b = (cn[iv.reshape(-1)] == 1) & pilih(X[es].mean(1)); es, eu = es[b], eu[b]; v = np.unique(es); ke = np.full(len(X), -1); ke[v] = np.arange(len(v)); n_ = normal(X, T)[v]; arah_ = np.zeros((len(X), 3)); cn_ = np.zeros(len(X))
    ps = X[T[b.nonzero()[0] % len(T)]].mean(1) - X[es].mean(1)
    for k in (0, 1): np.add.at(arah_, es[:, k], ps); np.add.at(cn_, es[:, k], 1)
    ar = N(arah_[v]); R1 = X[v] - n_ * masuk; R2 = R1 + ar * naik_; n0 = len(X); m_ = len(v); i, j_ = es.T; a1, b1 = n0 + ke[i], n0 + ke[j_]; a2, b2 = a1 + m_, b1 + m_; ui, uj = eu.T
    T2 = np.concatenate([T, np.c_[j_, i, a1], np.c_[j_, a1, b1], np.c_[b1, a1, a2], np.c_[b1, a2, b2]]); U2 = np.concatenate([U, np.c_[uj, ui, ui], np.c_[uj, ui, uj], np.c_[uj, ui, ui], np.c_[uj, ui, uj]])
    return dict(d, X=np.concatenate([X, R1, R2]), W=np.concatenate([d["W"], d["W"][v], d["W"][v]]), T=T2, TU=U2, induk=np.r_[np.arange(n0), v, v])      # induk: titik luar yang diikuti lipatannya
asal_ = np.sign(celana["X"][:, 0]) * (np.abs(celana["X"][:, 0]) > .002); celana = kaki_celana(celana)
for _ in range(4):      # sisi dalam paha dihaluskan; kiri dan kanan tidak boleh melewati garis tengah
    celana = ratakan(celana, .8 * hl(.065, .035, np.abs(celana["X"][:, 0])) * hl(CELANA_Y + .005, CELANA_Y + .045, celana["X"][:, 1]) * hl(.95, .90, celana["X"][:, 1]), 6, True); q = (asal_ != 0) & (celana["X"][:, 1] < .87); celana["X"][q, 0] = asal_[q] * np.maximum(celana["X"][q, 0] * asal_[q], .003)
jersey = urai(jersey); jersey = ratakan(jersey, .9 * hl(1.20, 1.10, jersey["X"][:, 1]), 40)
def empat(d):
    """GLB hanya menyimpan 4 tulang per titik. Di perut ada 6, dan yang terbuang membuat garis patah: tulang punggung atas dilebur ke bawah sebelum tulang paha mulai ikut."""
    W_ = d["W"].copy(); y = d["X"][:, 1]; a = hl(1.24, 1.10, y); b = 1 - hl(1.10, .945, y); p_, s1 = IX["pelvis"], IX["spine_01"]
    for n_ in ("spine_02", "spine_03"): v = W_[:, IX[n_]] * a; W_[:, IX[n_]] -= v; W_[:, s1] += v
    for n_ in ("thigh_l", "thigh_r", "calf_l", "calf_r"): v = W_[:, IX[n_]] * b * (y < 1.25); W_[:, IX[n_]] -= v; W_[:, p_] += v
    q = np.sort(W_[y < 1.25], 1)[:, :-4].sum(1); print("bobot kelima dst di perut: terbesar", q.max().round(4)); return dict(d, W=N1(W_))
jersey = empat(jersey)
celana = lipat(celana, lambda P: P[:, 1] < CELANA_Y + .045)      # ujung kaus tidak dilipat: bagian dalamnya tidak pernah kelihatan
sepatu = pasang(tempel("shoes_shoes05")); pl = pulau(sepatu["F"], len(sepatu["X"]))
for r_ in np.unique(pl[sepatu["F"][:, 0]]): print("pulau sepatu", (pl == r_).sum(), sepatu["X"][pl == r_].min(0).round(3), sepatu["X"][pl == r_].max(0).round(3))
rajut = np.array([sepatu["X"][pl == pl[f_[0]]][:, 1].max() > .15 for f_ in sepatu["F"]]); sepatu = tri(potong(sepatu, ~rajut)); y = sepatu["X"][:, 1]; y0 = y.min(); print("sepatu dasar", y0.round(4), "atas", y.max().round(3))
sepatu["X"][:, 1] = np.where(y < .1, .002 + (y - y0) * (.1 - .002) / (.1 - y0), y)
kepala = iris(tri(potong(badan, (B[FV][:, :, 1] > 1.30).all(1) & (np.abs(B[FV][:, :, 0]) < .22).all(1))), B[:, 1] - 1.40)
kepala = iris(kepala, np.maximum(.090 - np.abs(kepala["X"][:, 0]), kepala["X"][:, 1] - 1.60)); kepala["X"][:, 1] -= .016 * hl(.060, .085, np.abs(kepala["X"][:, 0])) * (1 - hl(1.56, 1.59, kepala["X"][:, 1]))      # bahu di balik kaus tidak perlu kulit
lengan = iris(tri(potong(badan, (np.abs(B[FV][:, :, 0]) > .18).all(1) & (B[FV][:, :, 1] > 1.2).all(1))), np.abs(B[:, 0]) - .285)
nl_ = normB[cKDTree(B[:nB]).query(lengan["X"])[1]]; lengan["X"] = lengan["X"] - nl_ * (.006 * (1 - hl(.335, .352, np.abs(lengan["X"][:, 0]))))[:, None]      # di dalam lubang lengan baju kulitnya dirampingkan sedikit supaya tidak menembus
paha = iris(tri(potong(badan, (np.abs(B[FV][:, :, 0]) < .3).all(1) & (B[FV][:, :, 1] < .9).all(1))), CELANA_Y + .075 - B[:, 1])
paha = iris(paha, paha["X"][:, 1] - KAUSKAKI_Y + .025)
paha["X"] = paha["X"] - normal(paha["X"], paha["T"]) * (.016 * hl(CELANA_Y + .006, CELANA_Y + .050, paha["X"][:, 1]))[:, None]      # di balik celana dikecilkan supaya tidak menembus
def haluskan_sebagian(d, pilih):
    """Seperti haluskan, tapi hanya sisi yang dipilih; muka di perbatasan dibelah menyesuaikan, jadi tidak ada celah. Tangan sudah rapat segitiganya."""
    T, U = d["T"], d["TU"]; ada = np.unique(T); ke = np.full(len(d["X"]), -1); ke[ada] = np.arange(len(ada)); T = ke[T]; d0 = dict(d, X=d["X"][ada], W=d["W"][ada], T=T); H = haluskan(d0); n_, m_, nu = len(ada), len(T), len(d["uv"])
    tg = H["T"][3 * m_:]; tu = H["TU"][3 * m_:]; s = [T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]; tanda = np.stack([pilih(d0["X"][q].mean(1)) for q in s], 1); X, W_ = H["X"].copy(), H["W"].copy(); kena = np.zeros(n_, bool)
    for k in range(3): kena[s[k][tanda[:, k]]] = True
    X[:n_][~kena] = d0["X"][~kena]; W_[:n_][~kena] = d0["W"][~kena]; T2, U2 = [], []
    for t, u, a, b, q in zip(T, U, tg, tu, tanda):      # a, b: titik tengah sisi 01, 12, 20
        k = int(q.sum())
        if k == 3: r = [((t[0], a[0], a[2]), (u[0], b[0], b[2])), ((t[1], a[1], a[0]), (u[1], b[1], b[0])), ((t[2], a[2], a[1]), (u[2], b[2], b[1])), (tuple(a), tuple(b))]
        elif k == 0: r = [(tuple(t), tuple(u))]
        else:
            z = int(np.argmax(q)) if k == 1 else (int(np.argmin(q)) + 1) % 3; t, u, a, b = (np.roll(v, -z) for v in (t, u, a, b))
            r = [((t[0], a[0], t[2]), (u[0], b[0], u[2])), ((a[0], t[1], t[2]), (b[0], u[1], u[2]))] if k == 1 else [((a[0], t[1], a[1]), (b[0], u[1], b[1])), ((t[0], a[0], a[1]), (u[0], b[0], b[1])), ((t[0], a[1], t[2]), (u[0], b[1], u[2]))]
        for x, y in r: T2.append(x); U2.append(y)
    print("lengan dihaluskan di siku:", m_, "->", len(T2), "segitiga"); return dict(d, X=X, W=W_, T=np.array(T2), TU=np.array(U2), uv=H["uv"])
lengan = haluskan_sebagian(lengan, lambda P: np.abs(P[:, 0]) < .575)
def ringan(d, sisa):
    """Kurangi segitiga; tiap sudut baru mengambil uv dan bobot dari titik lama terdekat di pulau uv yang sama."""
    import fast_simplification as fs
    pakai = np.unique(d["T"]); ke = np.full(len(d["X"]), -1); ke[pakai] = np.arange(len(pakai)); X, T = d["X"][pakai], ke[d["T"]]
    X2, T2 = fs.simplify(X.astype("f"), T.astype("i4"), 1 - sisa); X2 = X2.astype(float)
    pu = pulau(d["TU"], len(d["uv"])); pt = pu[d["TU"][:, 0]]; dekat = cKDTree(d["X"][d["T"]].mean(1)).query(X2[T2].mean(1))[1]; pl2 = pt[dekat]
    TU2 = np.zeros_like(T2, dtype=int)
    for p_ in np.unique(pl2):
        q = pt == p_; tv, tu = d["T"][q].ravel(), d["TU"][q].ravel(); m_ = pl2 == p_; TU2[m_] = tu[cKDTree(d["X"][tv]).query(X2[T2[m_]].reshape(-1, 3))[1]].reshape(-1, 3)
    return dict(d, X=X2, W=d["W"][pakai][cKDTree(X).query(X2)[1]], T=T2.astype(int), TU=TU2)
lengan["X"] = lengan["X"] - normal(lengan["X"], lengan["T"]) * (.020 * (1 - hl(.300, .337, np.abs(lengan["X"][:, 0]))))[:, None]      # di dalam lengan baju dikecilkan
# ------------------------------------------------------------------ perlengkapan, semuanya dari permukaan badan sendiri supaya ikut bergerak
def lapis(pilih, tebal, *batas):      # selubung tipis di atas kulit
    d = tri(potong(badan, pilih(B[FV]).all(1))); t = tebal(B) if callable(tebal) else tebal
    d["X"] = B + normB * (t[:, None] if np.ndim(t) else t); d["W"] = W
    for f in batas: d = iris(d, f(d["X"]))
    return d
KAKI = lambda F: (np.abs(F[..., 0]) < .3) & (F[..., 1] < .62)
betis = lapis(KAKI, 0, lambda X: KAUSKAKI_Y - .015 - X[:, 1], lambda X: X[:, 1] - .12)
telapak = lapis(KAKI, 0, lambda X: .12 - X[:, 1])
naik = .013
telapak_sandal = dict(telapak); tx = telapak["X"]; dipakai = np.unique(telapak["T"]); ph = cKDTree(tx[dipakai][:, [0, 2]])
rongga = np.zeros(len(tx)); rongga[dipakai] = [min(tx[dipakai][q, 1].min(), .02) for q in ph.query_ball_point(tx[dipakai][:, [0, 2]], .014)]      # telapak dipijakkan rata di sol
telapak_sandal["X"] = tx - np.c_[0 * tx[:, :1], rongga * (1 - hl(.0, .06, tx[:, 1])), 0 * tx[:, :1]] + np.c_[0 * telapak["X"][:, :1], naik * (1 - hl(.05, .12, telapak["X"][:, 1])), 0 * telapak["X"][:, :1]]
kaus_pendek = lapis(KAKI, .0035, lambda X: .185 - X[:, 1], lambda X: X[:, 1] - .05)
perban = lapis(KAKI, .0030, lambda X: .165 - X[:, 1], lambda X: X[:, 2] * 1.0 + .62 * X[:, 1] + .01, lambda X: .10 - X[:, 2])
lutut = lapis(KAKI, .0055, lambda X: .575 - X[:, 1], lambda X: X[:, 1] - .425)
gelang = lapis(lambda F: F[..., 0] > .525, .0045, lambda X: X[:, 0] - .665, lambda X: .727 - X[:, 0])
sarung = lapis(lambda F: np.abs(F[..., 0]) > .575, lambda X: .0045 - .001 * hl(.835, .875, np.abs(X[:, 0])), lambda X: np.abs(X[:, 0]) - .675)
lengan_panjang = lapis(lambda F: (np.abs(F[..., 0]) > .275) & (F[..., 1] > 1.2), lambda X: .0030 + .0040 * hl(.345, .400, np.abs(X[:, 0])), lambda X: np.abs(X[:, 0]) - .290, lambda X: .710 - np.abs(X[:, 0]))
alis_y = eL[1]
bandana = lapis(lambda F: (F[..., 1] > alis_y) & (np.abs(F[..., 0]) < .2), .0060, lambda X: X[:, 1] - (alis_y + .030 - .10 * np.maximum(-(X[:, 2] - .02), 0)), lambda X: alis_y + .084 - .10 * np.maximum(-(X[:, 2] - .02), 0) - X[:, 1])
def pita(titik, arah, lebar, tebal, W_, tutup=True):
    """Selempeng kain atau karet: titik tengah, arah lebar, dan arah tebal per ruas; penampang gepeng delapan sudut."""
    n_, m_ = len(titik), 8; a_ = np.linspace(0, 2 * np.pi, m_, endpoint=False); X = []
    for i in range(n_):
        for c, s_ in zip(np.cos(a_), np.sin(a_)): X.append(titik[i] + arah[i] * lebar[i] * .5 * np.sign(c) * abs(c) ** .5 + tebal[i] * np.sign(s_) * abs(s_) ** .8)
    T = [];
    for i in range(n_ - 1):
        for k in range(m_): a, b_, c, d_ = i * m_ + k, i * m_ + (k + 1) % m_, (i + 1) * m_ + (k + 1) % m_, (i + 1) * m_ + k; T += [(a, b_, c), (a, c, d_)]
    for i, r in ((0, 1), (n_ - 1, -1)):
        for k in range(1, m_ - 1): t = (i * m_, i * m_ + k + 1, i * m_ + k); T.append(t if r > 0 else t[::-1])
    X = np.array(X); T = np.array(T)
    if np.einsum("ij,ij->i", X[T].mean(1) - np.repeat(titik.mean(0)[None], len(T), 0), np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])).sum() < 0: T = T[:, ::-1]
    return dict(X=X, W=np.repeat(W_, m_, 0) if len(W_) == n_ else W_, T=T, TU=np.zeros_like(T), uv=np.zeros((1, 2)))
def satu(*D):
    X, W_, T, o = [], [], [], 0
    for d in D: X.append(d["X"]); W_.append(d["W"]); T.append(d["T"] + o); o += len(d["X"])
    T = np.concatenate(T); return dict(X=np.concatenate(X), W=np.concatenate(W_), T=T, TU=np.zeros_like(T), uv=np.zeros((1, 2)))
import trimesh
from scipy.spatial import ConvexHull
def sandal_satu(s):
    pk = telapak_sandal["X"][np.unique(telapak_sandal["T"])]; pk = pk[(pk[:, 0] * s > 0) & (pk[:, 1] < .05)]; h = pk[:, [0, 2]][ConvexHull(pk[:, [0, 2]]).vertices]
    c = h.mean(0); sd = np.linspace(-np.pi, np.pi, 41)[:-1]; ar = np.c_[np.cos(sd), np.sin(sd)]; r = np.array([(h - c) @ a for a in ar]).max(1) * .0      # jari-jari tepi telapak per sudut
    H2 = np.r_[h, h[:1]] - c
    for i, a in enumerate(ar):
        for p, q in zip(H2[:-1], H2[1:]):
            d = q - p; dt = a[0] * -d[1] + d[0] * a[1]
            if abs(dt) < 1e-12: continue
            t = (p[0] * -d[1] + d[0] * p[1]) / dt; u = (a[0] * p[1] - a[1] * p[0]) / dt
            if t > 0 and -1e-6 <= u <= 1 + 1e-6: r[i] = max(r[i], t)
    r = nd1(r) + .006; tepi = c + ar * r[:, None]; X, T = [], []; n_ = len(tepi)
    for y, k in ((.001, .96), (.004, 1.0), (.0115, 1.0), (naik + .001, .965)): X += [(c[0] + (q[0] - c[0]) * k, y, c[1] + (q[1] - c[1]) * k) for q in tepi]
    for l_ in range(3):
        for i in range(n_): a, b_ = l_ * n_ + i, l_ * n_ + (i + 1) % n_; T += [(a, a + n_, b_ + n_), (a, b_ + n_, b_)]
    X += [(c[0], .001, c[1]), (c[0], naik + .001, c[1])]
    for i in range(n_): T += [(4 * n_, i, (i + 1) % n_), (4 * n_ + 1, 3 * n_ + (i + 1) % n_, 3 * n_ + i)]
    X = np.array(X); T = np.array(T); wz = hl(.075, .11, X[:, 2])[:, None]; e = np.eye(len(TULANG)); sf = "_l" if s > 0 else "_r"
    dasar_ = dict(X=X, W=e[IX["foot" + sf]] * (1 - wz) + e[IX["ball" + sf]] * wz, T=T, TU=np.zeros_like(T), uv=np.zeros((1, 2)))
    tm = trimesh.Trimesh(telapak_sandal["X"], telapak_sandal["T"], process=False); z1, z0 = h[:, 1].max(), h[:, 1].min(); pj = z1 - z0; hasil_ = [dasar_]
    jepit = np.array([c[0] - s * .016, z1 - .20 * pj])
    for sisi in (-1, 1):
        zz = z1 - .52 * pj; tp = tepi[(np.abs(tepi[:, 1] - zz) < .03) & ((tepi[:, 0] - c[0]) * sisi > 0)]; ujung = np.array([tp[:, 0].mean() - sisi * .006, zz]); tt = np.linspace(0, 1, 9); jl = jepit + (ujung - jepit) * tt[:, None]; jl[:, 0] += sisi * .010 * np.sin(np.pi * tt)
        y = np.full(9, naik + .004); lo_, ir, _ = tm.ray.intersects_location(np.c_[jl[:, 0], np.full(9, .3), jl[:, 1]], np.repeat([[0, -1., 0]], 9, 0), multiple_hits=False)
        for a, i in zip(lo_, ir): y[i] = a[1] + .004
        y[0] = max(y[0], naik + .020); y[-1] = naik + .003; y = np.maximum(y, naik + .003); Q = np.c_[jl[:, 0], y, jl[:, 1]]; tg = N(np.gradient(Q, axis=0)); n2 = N(np.c_[(Q[:, 0] - c[0]) * 9, np.ones(9), 0 * tt]); ar2 = N(np.cross(tg, n2)); wz = hl(.075, .11, Q[:, 2])[:, None]
        hasil_.append(pita(Q, ar2, np.linspace(.009, .014, 9), n2 * .0025, e[IX["foot" + sf]] * (1 - wz) + e[IX["ball" + sf]] * wz))
    Q = np.array([[jepit[0], naik, jepit[1]], [jepit[0], naik + .012, jepit[1]], [jepit[0], hasil_[1]["X"][:8, 1].mean() + .001, jepit[1]]]); hasil_.append(pita(Q, np.repeat([[1., 0, 0]], 3, 0), [.007] * 3, np.repeat([[0, 0, .0035]], 3, 0), np.repeat(e[IX["ball" + sf]][None], 3, 0)))
    o = satu(*hasil_); o["pola"] = np.r_[np.zeros(len(X)), np.ones(len(o["X"]) - len(X))]; return o
def nd1(r): return (np.roll(r, 1) + 2 * r + np.roll(r, -1)) / 4
def handuk():
    n_ = 61; u = np.linspace(-1, 1, n_); a = np.abs(u); s = np.sign(u); kulit_ = trimesh.Trimesh(np.concatenate([jersey["X"], B[:nB]]), np.concatenate([jersey["T"], segitiga(FV[(FV < nB).all(1)])[:] + len(jersey["X"])]), process=False)
    th = np.clip(a / .45, 0, 1); X0 = np.c_[s * (.085 * np.sin(th * np.pi / 2) + .012 * np.clip((a - .45) / .55, 0, 1)), 1.535 - .035 * th - .36 * np.clip((a - .45) / .55, 0, 1), -.075 * np.cos(th * np.pi / 2) + .02 + .11 * np.clip((a - .40) / .25, 0, 1)]
    tg = N(np.gradient(X0, axis=0)); grid = []; m_ = 9; luar = np.c_[X0[:, 0] * .4, np.full(n_, .35) * (a < .6), X0[:, 2] - .0 + .001]; luar[:, 2] = np.where(a > .45, 1.0, luar[:, 2] * 3); luar = N(luar); samping = N(np.cross(tg, luar))
    for i in range(n_): grid.append(X0[i] + samping[i] * np.linspace(-.042, .042, m_)[:, None])
    G_ = np.array(grid).reshape(-1, 3); dk, jr, tr_ = trimesh.proximity.closest_point(kulit_, G_); nf = kulit_.face_normals[tr_]; dalam = np.einsum("ij,ij->i", G_ - dk, nf) < 0; X = dk + N(np.where(dalam[:, None], nf, N(G_ - dk) * .5 + nf)) * .040
    Xg = X.reshape(n_, m_, 3)
    for _ in range(3): Y = Xg.copy(); Y[1:-1] = (Xg[:-2] + 2 * Xg[1:-1] + Xg[2:]) / 4; Y[:, 1:-1] = (Y[:, :-2] + 2 * Y[:, 1:-1] + Y[:, 2:]) / 4; Xg = Y
    X = Xg.reshape(-1, 3); T = []
    for i in range(n_ - 1):
        for k in range(m_ - 1): p = i * m_ + k; T += [(p, p + 1, p + m_ + 1), (p, p + m_ + 1, p + m_)]
    T = np.array(T); nr_ = normal(X, T); T = T if (nr_ * nf).sum() > 0 else T[:, ::-1]; nr_ = normal(X, T); X = X + nr_ * .004; n1 = len(X); X2 = X - nr_ * .007; T2 = T[:, ::-1] + n1; tp_ = [i * m_ for i in range(n_)] + [(n_ - 1) * m_ + k for k in range(1, m_)] + [i * m_ + m_ - 1 for i in range(n_ - 2, -1, -1)] + list(range(m_ - 2, 0, -1)); T3 = []
    for a_, b_ in zip(tp_, tp_[1:] + tp_[:1]): T3 += [(a_, b_, b_ + n1), (a_, b_ + n1, a_ + n1)]
    wj = np.concatenate([jersey["W"], W[:nB]]); Wh = wj[cKDTree(np.concatenate([jersey["X"], B[:nB]])).query(X, k=6)[1]].mean(1); e = np.eye(len(TULANG)); Wh[:, [i for i, t in enumerate(TULANG) if t.startswith(("upperarm", "lowerarm", "Head"))]] = 0; Wh = N1(Wh)
    ujung = np.repeat((np.abs(a - .90) < .02) | (np.abs(a - .80) < .018), m_).astype(float); X = np.concatenate([X, X2]); T = np.concatenate([T, T2, np.array(T3)])
    return dict(X=X, W=np.concatenate([Wh, Wh]), T=T, TU=np.zeros_like(T), uv=np.zeros((1, 2)), pola=np.r_[ujung, ujung])
def ekor():      # simpul bandana di belakang kepala
    e = np.eye(len(TULANG))[IX["Head"]]; bk = bandana["X"][np.unique(bandana["T"])]; z = bk[:, 2].min(); y = bk[np.abs(bk[:, 0]) < .02][:, 1]; y = y[bk[np.abs(bk[:, 0]) < .02][:, 2] < 0].mean(); o = []
    for s, pj in ((-1, .11), (1, .09)):
        t = np.linspace(0, 1, 6); Q = np.c_[s * (.004 + .045 * t), y - pj * t ** 1.2, z - .004 - .018 * np.sin(np.pi * t * .8)]; o.append(pita(Q, N(np.c_[np.ones(6) * .8, .3 * s * np.ones(6), .5 * t]), .014 + .022 * t, np.repeat([[0, .0, .0016]], 6, 0), np.repeat(e[None], 6, 0)))
    t = np.linspace(-1, 1, 5); o.append(pita(np.c_[t * .013, y + 0 * t, z - .006 - .004 * (1 - t ** 2)], np.repeat([[0, 1., 0]], 5, 0), .026 - .008 * np.abs(t), np.repeat([[0, 0, .006]], 5, 0), np.repeat(e[None], 5, 0))); return satu(*o)
bandana = satu(bandana, ekor()); sandal = satu(sandal_satu(1), sandal_satu(-1)); sandal["pola"] = np.concatenate([sandal_satu(s)["pola"] for s in (1, -1)]); handuk_ = handuk()
mata = tri(pasang(tempel("eyes_low-poly"))); bulu = tri(pasang(tempel("eyelashes_eyelashes01"))); gigi = tri(pasang(tempel("teeth_teeth_base"))); alis = tri(pasang(tempel("eyebrows_eyebrow008")))
RAMBUT = {k: tri(pasang(tempel("hair_" + k))) for k in ("short01", "short02", "short03", "short04", "afro01", "culturalibre_hair_02", "rehmanpolanski_hair_bun_brown", "ponytail01")}
NAMA_RAMBUT = {"culturalibre_hair_02": "sisir01", "rehmanpolanski_hair_bun_brown": "cepol01", "ponytail01": "kuncir01"}

# ------------------------------------------------------------------ satukan titik per (posisi, uv) lalu hitung normal, bayangan sudut, dan tipisnya daging
def jadi(d, morf=None, halus=None):
    X, T, U = d["X"], d["T"], d["TU"]; nr = normal(X, T) if halus is None else halus
    kunci, inv = np.unique(np.c_[T.ravel(), U.ravel()], axis=0, return_inverse=True); inv = inv.reshape(-1)
    o = dict(P=X[kunci[:, 0]], N=nr[kunci[:, 0]], UV=np.c_[d["uv"][kunci[:, 1], 0], 1 - d["uv"][kunci[:, 1], 1]], W=d["W"][kunci[:, 0]], T=inv.reshape(-1, 3), asal=kunci[:, 0])
    if morf is not None:
        o["M"] = {}
        for n_, D in morf.items(): o["M"][n_] = (D[kunci[:, 0]], normal(X + D, T)[kunci[:, 0]] - nr[kunci[:, 0]])
    return o
import trimesh
def jarak(P, D):   # jarak sampai sinar membentur sesuatu
    L = np.full(len(P), np.inf); titik, ir, _ = ADEGAN.ray.intersects_location(P, D, multiple_hits=False); np.minimum.at(L, ir, np.linalg.norm(titik - P[ir], axis=1)); return L
def sudut(P, Nr, n=40, jauh=.22):
    rng = np.random.default_rng(1); a = rng.normal(size=(n, 3)); a = N(a); o = np.zeros(len(P))
    for k in range(n):
        D = N(Nr * 1.02 + a[k]); L = jarak(P + Nr * .0015, D); o += np.clip(L / jauh, 0, 1) ** .5
    return o / n
def tipis(P, Nr): L = jarak(P - Nr * .0008, -Nr); return np.clip(1 - (L - .003) / .016, 0, 1)
def kepala_penuh(D):  # geseran untuk titik hasil irisan ikut nol di leher bawah
    return np.r_[D, np.zeros((len(kepala["X"]) - len(D), 3))]
MK = {k: kepala_penuh(v) for k, v in MORF.items()}
nk = normal(kepala["X"], kepala["T"]); nk[:len(normB)] = np.where((B[:, 1] > 1.42)[:, None], normB, nk[:len(normB)])
paha = haluskan(paha); npaha = normal(paha["X"], paha["T"]); b_ = paha["X"][:, 1] < KAUSKAKI_Y + .015; npaha[b_] = N(normB[cKDTree(B[:nB]).query(paha["X"][b_])[1]])      # sambungan ke betis tidak terlihat
hasil = {"kepala": jadi(kepala, MK), "lengan": jadi(lengan), "paha": jadi(paha, None, npaha), "Jersey": jadi(jersey), "Celana": jadi(celana), "Kaos kaki": jadi(kaus), "Sepatu": jadi(sepatu), "Mata": jadi(mata),
         "Bulu": jadi(bulu, {k: np.einsum("vk,vkj->vj", bulu["q"], v[bulu["r"]]) for k, v in MORF.items()}), "Gigi": jadi(gigi, {k: np.einsum("vk,vkj->vj", gigi["q"], v[gigi["r"]]) for k, v in MORF.items()})}
hasil.update({"betis": jadi(betis), "telapak": jadi(telapak), "telapak_sandal": jadi(telapak_sandal)})
ALAT = {"Kaus pendek": kaus_pendek, "Perban": perban, "Lutut": lutut, "Gelang": gelang, "Sarung": sarung, "Lengan": lengan_panjang, "Bandana": bandana, "Sandal": sandal, "Handuk": handuk_}
hasil.update({k: jadi(v) for k, v in ALAT.items()})
tk = hasil["kepala"]["T"]; print({k: (len(v["P"]), len(v["T"])) for k, v in hasil.items()}, {k: len(v["T"]) for k, v in RAMBUT.items()})
semua, off = [], 0
for k in ("kepala", "lengan", "paha", "Jersey", "Celana", "Kaos kaki", "Sepatu"): semua.append(trimesh.Trimesh(hasil[k]["P"], hasil[k]["T"], process=False))
ADEGAN0 = trimesh.util.concatenate(semua); ADEGAN1 = trimesh.util.concatenate(semua[:5] + [trimesh.Trimesh(hasil[k]["P"], hasil[k]["T"], process=False) for k in ("betis", "telapak")])
KULIT_ = ("kepala", "lengan", "paha", "betis", "telapak", "telapak_sandal")
for k, o in hasil.items():
    ADEGAN = ADEGAN1 if k in ("paha", "betis", "telapak", "telapak_sandal") or k in ALAT else ADEGAN0
    P, Nr = o["P"], o["N"]; ao = sudut(P, Nr) if k not in ("Bulu", "Gigi", "Mata") else np.ones(len(P)); C = np.ones((len(P), 4))
    if k in KULIT_:
        tp = tipis(P, Nr); tepi_ = (P[:, 1] < 1.44) if k == "kepala" else np.zeros(len(P), bool); tp[tepi_] = 0
        # di kepala hanya telinga yang tembus cahaya; bibir dan kelopak juga tipis, tapi di belakangnya masih kepala
        if k == "kepala": tp *= hl(.062, .070, np.abs(P[:, 0])) * hl(.05, .02, P[:, 2])
        if k != "kepala": tp *= np.abs(P[:, 0]) > .72 if k == "lengan" else 0
        minyak = np.exp(-(P[:, 0] / .022) ** 2) * hl(1.60, 1.66, P[:, 1]) * hl(.06, .10, P[:, 2]) + .6 * np.exp(-((np.abs(P[:, 0]) - .042) / .015) ** 2 - ((P[:, 1] - eL[1] + .03) / .018) ** 2) * (P[:, 2] > .05) if k == "kepala" else np.zeros(len(P))
        C[:, 0], C[:, 1], C[:, 2] = ao, tp, np.clip(minyak, 0, 1)
    elif k in ("Jersey", "Celana", "Kaos kaki"):
        C[:, 0] = np.clip(P[:, 2] * 2.5 + .5, 0, 1); C[:, 1] = ao; y = P[:, 1]
        C[:, 2] = {"Jersey": np.maximum(1 - hl(.95, 1.28, y), .8 * hl(.215, .355, np.abs(P[:, 0]))), "Celana": 1 - hl(CELANA_Y - .02, .92, y), "Kaos kaki": 0 * y}[k]
        if k == "Jersey":      # jarak dari tepi leher, untuk kerah
            e_ = np.sort(np.concatenate([jersey["T"][:, [0, 1]], jersey["T"][:, [1, 2]], jersey["T"][:, [2, 0]]]), 1); e_, n_ = np.unique(e_, axis=0, return_counts=True); q_ = jersey["X"][np.unique(e_[n_ == 1])]; q_ = q_[(q_[:, 1] > 1.4) & (np.abs(q_[:, 0]) < .16)]
            C[:, 3] = 1 - np.clip(cKDTree(q_).query(P)[0] / .05, 0, 1); print("tepi leher", len(q_), q_.min(0).round(3), q_.max(0).round(3), "punggung z", P[(np.abs(P[:, 0]) < .1) & (np.abs(P[:, 1] - 1.3) < .05), 2].min().round(3))
    elif k in ALAT:
        o["UV"] = P[:, [2, 1]] * 0; C[:, 0] = np.clip(P[:, 2] * 2.5 + .5, 0, 1); C[:, 1] = ao; C[:, 2] = 0; C[:, 3] = 0
        if k == "Lutut": C[:, 3] = np.hypot((np.abs(P[:, 0]) - np.abs(P[(P[:, 2] > .02) & (np.abs(P[:, 1] - .5) < .02), 0]).mean()) / .030, (P[:, 1] - .508) / .034) * .5 * (P[:, 2] > -.01) + (P[:, 2] <= -.01)
        elif k == "Sarung": C[:, 3] = np.clip(-Nr[:, 1] * 1.2, 0, 1) * hl(.74, .77, np.abs(P[:, 0]))
        elif k in ("Sandal", "Handuk"): C[:, 3] = ALAT[k]["pola"][o["asal"]]
    else: C[:, 0] = ao
    o["C"] = C

# ------------------------------------------------------------------ petakan ke proporsi: letak titik, arah permukaan, dan kerangka
KEL = {"lengan": ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"), "kaki": ("thigh", "calf", "foot", "ball"), "kepala": ("Head",)}
kol = lambda k, s_=None: [i for n_, i in IX.items() if n_.split("_")[0] in KEL[k] and (s_ is None or n_.endswith(s_))]
bh, sk_, pg_ = (np.array(uL[k]) for k in ("bahu", "siku", "pergelangan")); LA, LB = np.linalg.norm(sk_ - bh), np.linalg.norm(pg_ - sk_)
# tubuh: skala lebar, tengah dan tebal menurut tinggi (kolom kiri = ukuran asal)
bx_ = kurva([.80, .95, 1.15, 1.33, 1.40, 1.456, 1.53, 1.58], [.88, uB["pinggul_lebar"] / .353, uB["pinggang_lebar"] / .287, uB["dada_lebar"] / .365, .985, bh[0] / BAHU, 1.0, UK["leher"]["lebar"] / .118])
bz0 = kurva([.85, .985, 1.15, 1.355, 1.456, 1.53, 1.57], [.014, .011, .035, .0285, .011, .016, .030]); bz1 = kurva([.85, .985, 1.15, 1.355, 1.456, 1.53, 1.57], [.010, .004, .010, 0, -.0195, -.012, .003])
bzk = kurva([.85, .985, 1.15, 1.355, 1.456, 1.53, 1.57], [1.0, uB["pinggul_tebal"] / .2175, uB["pinggang_tebal"] / .187, uB["dada_tebal"] / .243, .95, .96, UK["leher"]["tebal"] / .122])
def peta_badan(X): y = X[:, 1]; return np.c_[X[:, 0] * bx_(y), KY(y), bz1(y) + bzk(y) * (X[:, 2] - bz0(y))]
def peta_kepala(X): return np.c_[X[:, 0] * SKEP, UK["kepala"]["dagu_y"] + SKEP * (X[:, 1] - DAGU), UK["kepala"]["pusat_z"] + SKEP * (X[:, 2] - .049)]
Yk = [.04, .15, .34, .42, .54, .66, .74, .90]; hx, lx, mx = uK["pinggul"], uK["lutut"], uK["mata_kaki"]
kx0, kz0 = kurva(Yk, [.1175, .1295, .1300, .1310, .1200, .1000, .1055, .0980]), kurva(Yk, [-.026, -.029, -.028, -.0265, -.005, .005, .009, .014])
kx1, kz1 = kurva(Yk, [mx[0], mx[0], mx[0] + .002, mx[0] + .003, lx[0], lx[0] - .003, hx[0] - .002, hx[0] - .003]), kurva(Yk, [mx[2], mx[2] - .001, -.002, .002, lx[2] + .004, .027, .024, .010])
kxk, kzk = kurva(Yk, [uK["telapak_lebar"] / .1, uK["mata_kaki_tebal"] / .053, uK["betis"] / .118, uK["betis"] / .130, uK["lutut_tebal"] / .108, .98, uK["paha_tengah"] / .172, uK["paha_atas"] / .185]), kurva(Yk, [.951, uK["mata_kaki_tebal"] / .077, uK["betis"] / .134, uK["betis"] / .137, uK["lutut_tebal"] / .122, .94, uK["paha_tengah"] / .180, .97])
def peta_kaki(X, sg):
    x, y, z = X[:, 0] * sg, X[:, 1], X[:, 2]; a, b_ = kx0(y), kx1(y); dalam = np.minimum(kxk(y), b_ / a); r = x - a; t = hl(-.02, .02, r); Q = np.c_[sg * (b_ + r * (dalam * (1 - t) + kxk(y) * t)), KY(y), kz1(y) + kzk(y) * (z - kz0(y))]
    f = hl(.16, .09, y); Q[:, 2] = Q[:, 2] * (1 - f) + f * (uK["tumit_z"] + (uK["ujung_z"] - uK["tumit_z"]) / .2787 * (z + .0938)); return Q
ax1 = kurva([BAHU, .463, .737, .9445], [bh[0], bh[0] + LA, bh[0] + LA + LB, bh[0] + LA + LB + uL["tangan_panjang"]]); ay0, az0 = kurva([BAHU, .463, .737], [1.456, 1.451, 1.451]), kurva([BAHU, .463, .737], [.016, .009, .014])
XL = [.16, .22, .325, .46, .535, .715, .80]; aky, akz = kurva(XL, [1.0, .97, uL["bisep"] / .118, uL["siku_tebal"] / .0925, uL["lengan_bawah"] / .096, uL["pergelangan_tebal"][0] / .041, .93]), kurva(XL, [.97, .94, uL["bisep"] / .122, uL["siku_tebal"] / .0925, uL["lengan_bawah"] / .088, uL["pergelangan_tebal"][1] / .0535, .93])
def peta_lengan(X, sg): x = X[:, 0] * sg; ke = np.where(x < BAHU, bh[0] + (x - BAHU), ax1(x)); g_ = np.where(x > .737, .737, x); return np.c_[sg * ke, bh[1] + aky(x) * (X[:, 1] - ay0(g_)), bh[2] + akz(x) * (X[:, 2] - az0(g_))]
def proporsi(X, W_):
    """Ukuran asal -> ukuran proporsi.json, lengan masih terentang."""
    lg, kp = {s_: W_[:, kol("lengan", s_)].sum(1) for s_ in ("_l", "_r")}, W_[:, kol("kepala")].sum(1); kk = {s_: W_[:, kol("kaki", s_)].sum(1) for s_ in ("_l", "_r")}
    P = peta_badan(X) * (1 - kp - sum(lg.values()) - sum(kk.values()))[:, None] + peta_kepala(X) * kp[:, None]
    for s_, sg in (("_l", 1), ("_r", -1)): P += peta_lengan(X, sg) * lg[s_][:, None] + peta_kaki(X, sg) * kk[s_][:, None]
    return P
# sikap A: lengan diturunkan dari bahu, siku sedikit menekuk. Memakai kuaternion ganda supaya bahu tidak kempis.
def ku(a, b_): a, b_ = N(np.array(a, float)), N(np.array(b_, float)); return N(np.r_[1 + a @ b_, np.cross(a, b_)])
def kali(p, q): w, v, w2, v2 = p[..., :1], p[..., 1:], q[..., :1], q[..., 1:]; return np.concatenate([w * w2 - (v * v2).sum(-1, keepdims=True), w * v2 + w2 * v + np.cross(v, v2)], -1)
def putar_ku(q, v): return v + 2 * np.cross(q[..., 1:], np.cross(q[..., 1:], v) + q[..., :1] * v)
def dua_ku(q, pusat, ke): t = np.r_[0, np.array(ke) - putar_ku(q, np.array(pusat))]; return q, .5 * kali(t, q)
SIKAP = {}
for s_, sg in (("_l", 1), ("_r", -1)):
    m_ = np.array([sg, 1, 1]); a, b_, c = bh * m_, sk_ * m_, pg_ * m_; T1 = a + [sg * LA, 0, 0]
    SIKAP["upperarm" + s_] = dua_ku(ku([sg, 0, 0], b_ - a), a, a); SIKAP["lowerarm" + s_] = dua_ku(ku([sg, 0, 0], c - b_), T1, b_)
def sikap_a(P, W_):
    r, d = np.zeros((len(P), 4)), np.zeros((len(P), 4)); sisa = np.ones(len(P))
    for n_, (q, e) in SIKAP.items():
        w = W_[:, IX[n_]] if n_[:5] == "upper" else W_[:, [i for i in kol("lengan", n_[-2:]) if i != IX["upperarm" + n_[-2:]]]].sum(1); r += w[:, None] * q; d += w[:, None] * e; sisa -= w
    r[:, 0] += sisa; l_ = np.linalg.norm(r, axis=1, keepdims=True); r, d = r / l_, d / l_; k = r * [1, -1, -1, -1]; return putar_ku(r, P) + 2 * kali(d, k)[:, 1:], r
def pindah(o, kulit=True):
    P = o["P"]; h = dict(o); h.setdefault("P0", P)
    if not kulit: h["P"] = peta_kepala(P); return h
    f = lambda X: sikap_a(proporsi(X, o["W"]), o["W"]); h["P"], q = f(P)
    kn, inv = np.unique(P.round(6), axis=0, return_inverse=True); inv = inv.reshape(-1); T = inv[o["T"]]; Q = np.zeros((len(kn), 3)); Q[inv] = h["P"]
    n0, n1 = normal(kn, T)[inv], normal(Q, T)[inv]; h["N"] = N(putar_ku(q, o["N"]) + n1 - putar_ku(q, n0))
    if "M" in o: h["M"] = {k: (f(P + a)[0] - h["P"], b_) for k, (a, b_) in o["M"].items()}
    # engsel pinggul di proporsi ini lebih rendah: kain dan kulit di atasnya ikut panggul, bukan paha
    y = h["P"][:, 1]; W2 = o["W"].copy(); b_ = 1 - hl(uK["pinggul"][1] + .015, uK["pinggul"][1] + .115, y)
    for n_ in ("thigh_l", "thigh_r"): v = W2[:, IX[n_]] * (1 - b_); W2[:, IX[n_]] -= v; W2[:, IX["pelvis"]] += v
    # otot bahu: kulit di antara badan dan lengan atas ikut tulang yang berputar setengahnya, jadi isinya tidak kempis saat lengan diangkat
    O2 = np.zeros((len(W2), 6))
    for k, s_ in enumerate(("_l", "_r")):
        ln = np.array([n.endswith(s_) and n.split("_")[0] in ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky") for n in TULANG]); t0 = W2[:, ln].sum(1); X = h["P0"]
        # porsi lengan di sekitar sendi dari satu rumus halus untuk kulit, kaus, dan lengan panjang: tidak ada lapisan yang saling menembus
        x, y, z = X[:, 0] * (1 if k == 0 else -1), X[:, 1], X[:, 2]; c_ = .206 + .034 * hl(1.43, 1.36, y) + .055 * hl(1.37, 1.28, y); d_ = .080 + .030 * hl(.02, .07, z) * hl(1.50, 1.44, y); e_ = .080 + .030 * hl(1.43, 1.38, y)
        t = np.where(x < c_, .5 * np.clip((x - c_ + d_) / d_, 0, 1) ** 2, 1 - .5 * np.clip((c_ + e_ - x) / e_, 0, 1) ** 2); dekat = (x > .04) & (x < .34) & (y > 1.2); t = np.where(dekat, t, t0)
        kos = (t0 < 1e-6) & (t > 0); W2[kos, IX["upperarm" + s_]] = 1; pen = (t0 > 1 - 1e-6) & (t < 1); W2[pen, IX["clavicle" + s_]] = 1
        W2[:, ln] *= (t / np.where(kos, 1, np.maximum(t0, 1e-9)))[:, None]; W2[:, ~ln] *= ((1 - t) / np.where(pen, 1, np.maximum(1 - t0, 1e-9)))[:, None]
        O2[:, k] = 2 * t * (1 - t); W2[:, ln] *= t[:, None]
        b_ = t > 0; W2[np.ix_(b_, ~ln)] *= (1 - t[b_])[:, None]
        # sepanjang lengan atas puntirannya bertahap: di dekat bahu dibatasi, di dekat siku penuh
        v = np.clip((x - .300) / .145, 0, 1); i = IX["upperarm" + s_]; u = W2[:, i].copy(); W2[:, i] = u * v * v; O2[:, 4 + k] = u * 2 * v * (1 - v); O2[:, 2 + k] = u * (1 - v) ** 2
    h["W"] = np.concatenate([W2, O2], 1); return h
IND = {n: np.linalg.inv(IBM_DASAR[i].reshape(4, 4).T) for n, i in IX.items()}; BARU = {}
for n_, i in IX.items():
    M_ = IND[n_].copy(); p = M_[None, :3, 3].copy(); w = np.eye(len(TULANG))[[i]]; b_, s_ = n_.split("_")[0], n_[-2:]; sg = -1 if s_ == "_r" else 1; tepat = {"thigh": "pinggul", "calf": "lutut", "foot": "mata_kaki"}
    if n_ == "root": BARU[n_] = M_; continue
    if b_ in KEL["lengan"]: P_, q = sikap_a(peta_lengan(p, sg), w); M_[:3, :3] = np.stack([putar_ku(q[0], M_[:3, k]) for k in range(3)], 1); M_[:3, 3] = P_[0]
    elif b_ in tepat: M_[:3, 3] = np.array(uK[tepat[b_]]) * [sg, 1, 1]
    elif b_ in KEL["kaki"]: M_[:3, 3] = peta_kaki(p, sg)[0]; M_[1, 3] = p[0, 1]      # tinggi sendi jari tetap: telapaknya tetap di lantai
    elif b_ in KEL["kepala"]: M_[:3, 3] = peta_kepala(p)[0]
    else:
        M_[:3, 3] = peta_badan(p)[0]
        if b_ == "pelvis": M_[1, 3] = uB["panggul_y"]; M_[2, 3] = 0
        elif b_ == "clavicle": M_[1, 3] = uB["bahu_dalam_y"]
        elif b_ == "neck": M_[1, 3] = UK["leher"]["dasar_y"] + .01
    BARU[n_] = M_
IBM = np.array([np.linalg.inv(BARU[n]).T.ravel() for n in TULANG])
print("SENDI", {n: BARU[n][:3, 3].round(3).tolist() for n in ("pelvis", "spine_01", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "middle_04_leaf_l", "thigh_l", "calf_l", "foot_l", "ball_l")})

# ------------------------------------------------------------------ lipatan kain hasil simulasi (tools/kain_sim.py)
LIPAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "kain_lipat.npz")
if os.environ.get("BENTUK"):      # hanya simpan bentuk badan, kaus, dan celana untuk disimulasikan
    q_ = FV[(FV < nB).all(1)]; bd_ = pindah(dict(P=B[:nB], N=normB[:nB], W=W[:nB], T=segitiga(q_))); isi_ = {"badan_P": bd_["P"], "badan_T": bd_["T"]}
    for k in ("Jersey", "Celana"): h_ = pindah(hasil[k]); isi_.update({k + "_P": h_["P"], k + "_N": h_["N"], k + "_T": h_["T"], k + "_UV": h_["UV"], k + "_W": h_["W"], k + "_P0": h_["P0"]})
    ik_, as_ = celana["induk"], hasil["Celana"]["asal"]; ke_ = np.full(len(ik_), -1); ke_[as_] = np.arange(len(as_)); isi_["Celana_induk"] = np.where(as_ == ik_[as_], -1, ke_[ik_[as_]])
    np.savez(os.environ["BENTUK"], **isi_); print("bentuk disimpan"); sys.exit()
LIPATAN = dict(np.load(LIPAT)) if os.path.exists(LIPAT) else {}
def berlipat(o, mat):
    D = LIPATAN.get(mat)
    if D is None: return o
    assert len(D) == len(o["P"]), "bentuk kain berubah: jalankan lagi tools/kain_sim.py"
    kn, inv = np.unique(o["P"].round(6), axis=0, return_inverse=True); inv = inv.reshape(-1); Q = np.zeros((len(kn), 3)); Q[inv] = o["P"] + D; T = inv[o["T"]]
    return dict(o, P=Q[inv], N=N(o["N"] + normal(Q, T)[inv] - normal(kn, T)[inv]))
# ------------------------------------------------------------------ tulis GLB
class Tulis:
    def __init__(s): s.b = bytearray(); s.acc, s.bv, s.mesh, s.mat, s.nm = [], [], [], [], {}
    def a(s, x, jenis, minmax=False, norm=False):
        x = np.ascontiguousarray(x); s.b += b"\0" * (-len(s.b) % 4); s.bv.append({"buffer": 0, "byteOffset": len(s.b), "byteLength": x.nbytes}); s.b += x.tobytes()
        d = {"bufferView": len(s.bv) - 1, "componentType": {"f": 5126, "H": 5123, "I": 5125, "B": 5121}[x.dtype.char], "count": len(x), "type": jenis}
        if minmax: d["min"], d["max"] = x.min(0).tolist(), x.max(0).tolist()
        if norm: d["normalized"] = True
        s.acc.append(d); return len(s.acc) - 1
    def material(s, n):
        if n not in s.nm: s.nm[n] = len(s.mat); s.mat.append({"name": n, "pbrMetallicRoughness": {"metallicFactor": 0}})
        return s.nm[n]
    def prim(s, o, mat, kulit=True):
        o = berlipat(pindah(o, kulit), mat)
        if mat == "Jersey":      # ujung kaus menggantung dari pinggang; paha yang terangkat mendorongnya lewat shader (kain.gdshaderinc dorong_paha)
            W2 = o["W"].copy()
            for n_ in ("thigh_l", "thigh_r"): v = W2[:, IX[n_]] * .75; W2[:, IX[n_]] -= v; W2[:, IX["pelvis"]] += v
            o["W"] = W2
        if mat == "Jersey":      # arah permukaan di dekat ujung kaus diratakan: rompi digembungkan menurut arah ini, tepinya tidak boleh bergerigi
            y = o["P"][:, 1]; kn, inv = np.unique(o["P"].round(6), axis=0, return_inverse=True); inv = inv.reshape(-1); n_ = np.zeros_like(kn); np.add.at(n_, inv, o["N"]); n_ = N(n_)
            for _ in range(3): j_, ix = cKDTree(kn).query(kn, k=14); n_ = N((n_[ix] * np.exp(-(j_ / .014) ** 2)[..., None]).sum(1))
            b_ = (1 - hl(y.min() + .015, y.min() + .060, y))[:, None]; o["N"] = N(o["N"] * (1 - b_) + n_[inv] * b_)
        A = {"POSITION": s.a(o["P"].astype("f"), "VEC3", True), "NORMAL": s.a(N(o["N"]).astype("f"), "VEC3"), "TEXCOORD_0": s.a(o["UV"].astype("f"), "VEC2")}
        if mat in ("Jersey", "Celana", "Kaos kaki") or mat in ALAT: A["TEXCOORD_1"] = s.a(o.get("P0", o["P"])[:, :2].astype("f"), "VEC2")
        if mat in ("Jersey", "Celana"):      # letak kain sebenarnya saat diam; jadi CUSTOM0 di Godot, dipakai dorong_paha
            A["TEXCOORD_2"] = s.a(o["P"][:, :2].astype("f"), "VEC2"); A["TEXCOORD_3"] = s.a((o["P"][:, 2:] * [[1, 0]]).astype("f"), "VEC2")
        if "C" in o: A["COLOR_0"] = s.a((np.clip(o["C"], 0, 1) * 255 + .5).astype("B"), "VEC4", norm=True)
        if kulit:
            i4 = np.argsort(-o["W"], 1)[:, :4]; w4 = np.take_along_axis(o["W"], i4, 1); w4 /= w4.sum(1, keepdims=True); i4[w4 == 0] = 0
            A["JOINTS_0"] = s.a(i4.astype("H"), "VEC4"); A["WEIGHTS_0"] = s.a(w4.astype("f"), "VEC4")
        p = {"attributes": A, "indices": s.a(o["T"].ravel().astype("H" if len(o["P"]) < 65535 else "I"), "SCALAR"), "material": s.material(mat)}
        if "M" in o: p["targets"] = [{"POSITION": s.a(a.astype("f"), "VEC3", True), "NORMAL": s.a(b_.astype("f"), "VEC3")} for a, b_ in o["M"].values()]
        return p
    def simpan(s, path, nodes, scene, skins=None, anim=None):
        s.b += b"\0" * (-len(s.b) % 4)
        j = {"asset": {"version": "2.0", "generator": "bikin_pemain.py"}, "scene": 0, "scenes": [{"name": "Scene", "nodes": scene}], "nodes": nodes, "meshes": s.mesh, "materials": s.mat, "accessors": s.acc, "bufferViews": s.bv, "buffers": [{"byteLength": len(s.b)}]}
        if skins: j["skins"] = skins
        if anim: j["animations"] = anim
        t = json.dumps(j, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
        open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(s.b)) + struct.pack("<I4s", len(t), b"JSON") + t + struct.pack("<I4s", len(s.b), b"BIN\0") + bytes(s.b))
        print(path, len(s.b) // 1024, "KB")
def gabung(a, b_):
    o = {k: np.concatenate([a[k], b_[k]]) for k in ("P", "N", "UV", "W", "C")}; o["T"] = np.concatenate([a["T"], b_["T"] + len(a["P"])]); return o
def ubah(o, D):      # ukuran badan lain: geser titik menurut titik badan terdekat, normal dihitung ulang
    j_, ix = cKDTree(B[:nB]).query(o["P"], k=8); b_ = 1 / (j_ + .004) ** 2; b_ /= b_.sum(1, keepdims=True); g_ = np.einsum("vk,vkj->vj", b_, D[ix]); kn, inv = np.unique(o["P"].round(6), axis=0, return_inverse=True); inv = inv.reshape(-1)
    P2 = o["P"] + g_; Q = np.zeros((len(kn), 3)); Q[inv] = P2; T = inv[o["T"]]; n0 = normal(kn, T)[inv]; n1 = normal(Q, T)[inv]
    return dict(o, P=P2, N=N(o["N"] + n1 - n0), P0=o["P"])
G2 = Tulis(); nodes = [dict(n_) for n_ in G["nodes"]]
lama = [i for i, n_ in enumerate(nodes) if "mesh" in n_]; rig = next(i for i, n_ in enumerate(nodes) if n_["name"] == "Rig")
buang = set(lama) | {i for i, n_ in enumerate(nodes) if n_["name"] in OTOT}; ganti = {}; baru = []
for i, n_ in enumerate(nodes):
    if i not in buang: ganti[i] = len(baru); baru.append(n_)
from scipy.spatial.transform import Rotation
ortu = {c: i for i, n_ in enumerate(nodes) for c in n_.get("children", [])}
for i_ in SK["joints"]:      # letak tulang di simpul mengikuti kerangka baru
    n_ = nodes[i_]; o_ = nodes[ortu[i_]]["name"] if i_ in ortu else ""
    if o_ in BARU: L4 = np.linalg.inv(BARU[o_]) @ BARU[n_["name"]]; n_["translation"] = [float(x) for x in L4[:3, 3]]; n_["rotation"] = [float(x) for x in Rotation.from_matrix(L4[:3, :3]).as_quat()]; n_.pop("scale", None)
for n_ in baru:
    if "children" in n_: n_["children"] = [ganti[c] for c in n_["children"] if c in ganti]
sendi_otot = []
for o_, s_ in zip(OTOT, ("_l", "_r") * 3):      # letaknya sama dengan lengan atas, induknya selangka; diputar oleh scripts/otot.gd
    a_ = next(n_ for n_ in baru if n_["name"] == "upperarm" + s_); c_ = next(n_ for n_ in baru if n_["name"] == "clavicle" + s_)
    baru.append({"name": o_, "translation": a_["translation"], "rotation": a_["rotation"]}); c_["children"].append(len(baru) - 1); sendi_otot.append(len(baru) - 1)
IBM = np.concatenate([IBM, IBM[[IX["upperarm_l"], IX["upperarm_r"]] * 3]])
def simpul(nama, prims, morf=None):
    m_ = {"name": nama, "primitives": prims}
    if morf: m_["extras"] = {"targetNames": morf}; m_["weights"] = [0.0] * len(morf)
    G2.mesh.append(m_); baru.append({"name": nama, "mesh": len(G2.mesh) - 1, "skin": 0}); baru[ganti[rig]]["children"].append(len(baru) - 1)
simpul("Kepala", [G2.prim(hasil["kepala"], "Kulit")], list(MORF))
simpul("Badan", [G2.prim(gabung(hasil["lengan"], hasil["paha"]), "Kulit")] + [G2.prim(hasil[k], k) for k in ("Jersey", "Celana")])
simpul("Kaus", [G2.prim(hasil["Kaos kaki"], "Kaos kaki")])
simpul("Sepatu", [G2.prim(hasil["Sepatu"], "Sepatu")])
simpul("Mata", [G2.prim(hasil["Mata"], "Mata")])
simpul("Rinci", [G2.prim(hasil["Bulu"], "Bulu"), G2.prim(hasil["Gigi"], "Gigi")], list(MORF))
skin = {"name": SK.get("name", "Rig"), "joints": [ganti[i] for i in SK["joints"]] + sendi_otot, "inverseBindMatrices": G2.a(IBM.astype("f"), "MAT4"), "extras": {"dasar": [round(float(x), 7) for x in IBM_DASAR.ravel()]}}
anim = []       # klip yang tersimpan di GLB (kepalan tangan) ikut dibawa
for an in G.get("animations", []):
    sm = [{"input": G2.a(akses(x["input"]).ravel().copy(), "SCALAR"), "output": G2.a(akses(x["output"]).copy(), G["accessors"][x["output"]]["type"]), "interpolation": x.get("interpolation", "LINEAR")} for x in an["samplers"]]
    for x in sm: t_ = np.frombuffer(bytes(G2.b), "<f4", G2.acc[x["input"]]["count"], G2.bv[G2.acc[x["input"]]["bufferView"]]["byteOffset"]); G2.acc[x["input"]].update(min=[float(t_.min())], max=[float(t_.max())])
    anim.append({"name": an["name"], "samplers": sm, "channels": [{"sampler": c["sampler"], "target": {"node": ganti[c["target"]["node"]], "path": c["target"]["path"]}} for c in an["channels"] if c["target"]["node"] in ganti]})
print("klip:", [x["name"] for x in anim])
G2.simpan(GLB, baru, [ganti[i] for i in G["scenes"][0]["nodes"]], [skin], anim)
# perlengkapan dan ukuran badan lain: berkas sendiri, hanya bentuknya yang diambil permainan dan dipasang di kerangka pemain
utama = (G2, baru, ganti); G2 = Tulis(); baru = [dict(n_) for n_ in baru if "mesh" not in n_]; rg = baru[ganti[rig]]; rg["children"] = [c for c in rg["children"] if c < len(baru)]; gab3 = lambda *o: functools.reduce(gabung, o)
for u, D in [("", None)] + list(UKURAN.items()):
    q = (lambda o: o) if D is None else (lambda o: ubah(o, D)); u_ = "_" + u if u else ""
    if u: simpul("Badan" + u_, [G2.prim(q(gabung(hasil["lengan"], hasil["paha"])), "Kulit")] + [G2.prim(q(hasil[k]), k) for k in ("Jersey", "Celana")]); simpul("Kaus" + u_, [G2.prim(q(hasil["Kaos kaki"]), "Kaos kaki")])
    simpul("Betis" + u_, [G2.prim(q(hasil["betis"]), "Kulit")])
    for k in ("Lutut", "Gelang", "Lengan", "Handuk"): simpul(k + u_, [G2.prim(q(hasil[k]), k)])
simpul("Telapak", [G2.prim(hasil["telapak"], "Kulit")]); simpul("Telapak_sandal", [G2.prim(hasil["telapak_sandal"], "Kulit")])
for k in ("Kaus pendek", "Perban", "Sarung", "Bandana", "Sandal"): simpul(k.replace(" ", "_"), [G2.prim(hasil[k], k)])
skin2 = dict(skin, inverseBindMatrices=G2.a(IBM.astype("f"), "MAT4")); G2.simpan(os.path.join(os.path.dirname(GLB), "perlengkapan.glb"), baru, [ganti[i] for i in G["scenes"][0]["nodes"]], [skin2])

# ------------------------------------------------------------------ tekstur
from PIL import Image, ImageFilter
from scipy import ndimage as nd
T_ = os.path.join(os.path.dirname(GLB), "pemain") + "/"; os.makedirs(T_, exist_ok=True); L_ = 2048
def gambar(f, mode="RGB", l=None):
    i = Image.open(ARA + "textures/" + f).convert(mode); return i if l is None else i.resize((l, l), Image.LANCZOS)
def raster(o, nilai, l=L_):   # lukis nilai titik ke peta UV
    out = np.zeros((l, l, nilai.shape[1]), "f"); ada = np.zeros((l, l), bool); uv = o["UV"] * l - .5
    for t in o["T"]:
        a, b_, c = uv[t]; x0, y0 = np.floor(np.minimum(np.minimum(a, b_), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b_), c)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, l - 1), min(y1, l - 1)
        if x1 < x0 or y1 < y0: continue
        yy, xx = np.mgrid[y0:y1 + 1, x0:x1 + 1]; det = (b_[1] - c[1]) * (a[0] - c[0]) + (c[0] - b_[0]) * (a[1] - c[1])
        if abs(det) < 1e-12: continue
        l1 = ((b_[1] - c[1]) * (xx - c[0]) + (c[0] - b_[0]) * (yy - c[1])) / det; l2 = ((c[1] - a[1]) * (xx - c[0]) + (a[0] - c[0]) * (yy - c[1])) / det; l3 = 1 - l1 - l2
        m_ = (l1 > -.01) & (l2 > -.01) & (l3 > -.01); out[yy[m_], xx[m_]] = l1[m_][:, None] * nilai[t[0]] + l2[m_][:, None] * nilai[t[1]] + l3[m_][:, None] * nilai[t[2]]; ada[yy[m_], xx[m_]] = True
    return out, ada
ada = np.zeros((L_, L_), bool); pos = np.zeros((L_, L_, 3), "f")
for k in ("betis", "telapak", "kepala", "lengan", "paha"):
    r_, a_ = raster(hasil[k], hasil[k]["P"]); pos[a_] = r_[a_]; ada |= a_
# alis: helai alis diproyeksikan dari depan ke kulit
ga = np.asarray(gambar(pak("proxies/eyebrows_eyebrow008.pack")[0]["material"]["diffuse"], "RGBA"), "f") / 255; ja = jadi(alis); lapis = np.zeros((L_, L_, 4), "f")
ys, xs = np.nonzero(ada & (pos[..., 2] > .06) & (np.abs(pos[..., 1] - eL[1] - .02) < .03)); Q = pos[ys, xs]
for t in ja["T"]:
    a, b_, c = ja["P"][t][:, :2]; det = (b_[1] - c[1]) * (a[0] - c[0]) + (c[0] - b_[0]) * (a[1] - c[1])
    if abs(det) < 1e-12: continue
    l1 = ((b_[1] - c[1]) * (Q[:, 0] - c[0]) + (c[0] - b_[0]) * (Q[:, 1] - c[1])) / det; l2 = ((c[1] - a[1]) * (Q[:, 0] - c[0]) + (a[0] - c[0]) * (Q[:, 1] - c[1])) / det; l3 = 1 - l1 - l2
    m_ = (l1 > -.001) & (l2 > -.001) & (l3 > -.001)
    if not m_.any(): continue
    u = l1[m_][:, None] * ja["UV"][t[0]] + l2[m_][:, None] * ja["UV"][t[1]] + l3[m_][:, None] * ja["UV"][t[2]]; H_, W_ = ga.shape[:2]
    g_ = ga[np.clip((u[:, 1] * H_).astype(int), 0, H_ - 1), np.clip((u[:, 0] * W_).astype(int), 0, W_ - 1)]; lama_ = lapis[ys[m_], xs[m_]]; lapis[ys[m_], xs[m_]] = np.where((g_[:, 3] > lama_[:, 3])[:, None], g_, lama_)
aa = nd.gaussian_filter(lapis[..., 3], .7)[..., None]; print("alis texel", int((aa > .3).sum()))
pakai = nd.binary_dilation(ada, iterations=10)
# jambang.png: r kumis, g jenggot, b cambang sepanjang rahang; letaknya dihitung dari bibir, hidung, dan telinga
bobot = lambda *n: sum(np.linalg.norm(target(x), axis=1) for x in n)
ba, bb = bobot("mouth/mouth-upperlip-volume-incr"), bobot("mouth/mouth-lowerlip-volume-incr"); ba[nB:] = bb[nB:] = 0
ya, yb = B[ba > .5 * ba.max()], B[bb > .5 * bb.max()]; yh = B[(np.abs(B[:, 0]) < .004) & (B[:, 1] < eL[1]) & (B[:, 1] > ya[:, 1].max())]; pucuk = yh[yh[:, 2].argmax()]
atas, bawah, sudutm = ya[:, 1].max(), yb[:, 1].min(), np.abs(ya[:, 0]).max(); print("bibir atas", atas.round(4), "bawah", bawah.round(4), "sudut", sudutm.round(4), "pucuk hidung", pucuk.round(4), "mata", eL.round(4))
bib = np.zeros((len(kepala["X"]), 1)); bib[:len(ba), 0] = np.clip((ba / ba.max() + bb / bb.max()) * 1.6, 0, 1); bib = raster(hasil["kepala"], bib[hasil["kepala"]["asal"]])[0][..., 0]
hidung_b = pucuk[1] - .010; ax, y, z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]; muka_ = ada & (y > 1.40) & (z > -.02)
kumis = hl(atas - .008 - .50 * ax, atas - .002 - .50 * ax, y) * (1 - hl(hidung_b - .003 - .25 * ax, hidung_b + .003 - .25 * ax, y)) * (1 - hl(sudutm * 1.35, sudutm * 1.75, ax)) * hl(.05, .07, z)
garis = bawah + .002 + np.clip(1 - (z - .030) / .062, 0, 1) ** 1.5 * (eL[1] - .004 - bawah)          # tepi atas cambang: rendah di dagu, naik ke telinga
bwh = hl(1.560, 1.582, y - .28 * np.clip(.11 - z, 0, .12)) * (nd.label(muka_)[0] == nd.label(muka_)[0][tuple(np.argwhere(muka_ & (ax < .003) & (np.abs(y - bawah + .01) < .003) & (z > .12))[0])])          # berhenti di bawah rahang, hanya di kulit luar
samping = (1 - hl(garis - .006, garis + .006, y)) * bwh * hl(-.02, .0, z)
dagu_ = (1 - hl(bawah - .009, bawah - .002, y)) * (1 - hl(.020, .034, ax)) * bwh * hl(.02, .05, z)
jb = np.dstack([kumis, dagu_, samping * hl(.022, .036, ax)]) * (muka_ * (1 - bib))[..., None]
rg = np.random.default_rng(7).normal(size=(L_, L_)); helai_ = nd.gaussian_filter(rg, (2.6, .55)); helai_ = np.clip(.5 + .30 * helai_ / helai_.std(), 0, 1); jb = np.stack([nd.gaussian_filter(jb[..., i], 1.6) for i in range(3)], -1)
jb = np.clip(jb * (.62 + .62 * helai_[..., None]), 0, 1); Image.fromarray((jb * 255).astype("u1")).resize((1024, 1024), Image.LANCZOS).save(T_ + "jambang.png")
# alis.png: alis yang lebih lebat, ditebalkan di atas alis pada foto kulitnya
al = nd.gaussian_filter(np.maximum(nd.grey_dilation(aa[..., 0], size=(9, 5)) * (.35 + .9 * helai_), aa[..., 0]), 1.2); Image.fromarray((np.clip(al, 0, 1) * 255).astype("u1")).resize((1024, 1024), Image.LANCZOS).save(T_ + "alis.png")
# foto kulit aslinya bertungkai lebih gelap daripada lengan; disamakan supaya paha tidak tampak seperti memakai stoking
def daerah(k): return raster(hasil[k], hasil[k]["P"][:, :1])[1]
d_lengan = daerah("lengan"); d_kaki = daerah("paha") | daerah("betis") | daerah("telapak")
ak = raster(hasil["kepala"], hasil["kepala"]["P"])[1]; KEP = rambut.Kepala(pos, ak); kl = np.zeros((L_, L_), "f"); q_ = pos[ak]; kl[ak] = KEP.cukur(q_); ix = nd.distance_transform_edt(~ak, return_distances=False, return_indices=True)
bintik = np.random.default_rng(9).normal(size=(L_, L_)); bintik = nd.gaussian_filter(bintik, (1.1, .6)); kl = kl[ix[0], ix[1]] * nd.binary_dilation(ak, iterations=10); kl = np.clip(kl * (1 + .45 * (1 - kl) * np.clip(bintik / bintik.std(), -1.8, 1.8)), 0, 1)
for f, n_ in (("skin_young_asian_male.jpg", "kulit_a"), ("skin_young_african_male.jpg", "kulit_b")):
    c = np.asarray(gambar(f), "f") / 255; rt = np.median(c[ada], 0)
    # kulit kepala: cukuran rapat berwarna hitam yang menipis ke pinggir, mengikuti garis rambut yang sama dengan rambutnya
    serat = c.mean(-1, keepdims=True) / nd.gaussian_filter(c.mean(-1), 6)[..., None]; c = c * (1 - .84 * kl[..., None]) + .84 * kl[..., None] * np.array([.115, .095, .085]) * serat ** 2
    c = c * (1 - aa * .85) + np.array([.07, .05, .04]) * aa * .85; c = np.where(pakai[..., None], c, rt)
    kf = np.median(c[d_lengan], 0) / np.median(c[d_kaki], 0); tk_ = nd.gaussian_filter(nd.binary_dilation(d_kaki, iterations=10).astype("f"), 2)[..., None]; print("kaki dicerahkan", kf.round(2)); c = np.clip(c * (1 + (kf - 1) * tk_), 0, 1)
    Image.fromarray((c * 255).astype("u1")).save(T_ + n_ + ".jpg", quality=93, subsampling=0); print(n_, rt.round(3))
    if n_ == "kulit_a": lum = c @ np.array([.3, .6, .1], "f")
# relief: pori dan kerutan dari terang-gelap foto, ditambah pori halus acak
rng = np.random.default_rng(4); pori = nd.gaussian_filter(rng.normal(size=(L_, L_)), .9, mode="wrap"); pori = -np.clip(pori / pori.std() - .6, 0, 2.5)
h = (nd.gaussian_filter(lum, .8) - nd.gaussian_filter(lum, 9)) * 15 + pori * .17; h = nd.gaussian_filter(h, .5) * (1 - .7 * nd.gaussian_filter(nd.binary_dilation(d_kaki, iterations=10).astype("f"), 3)) * nd.gaussian_filter(pakai.astype("f"), 3)
gx, gy = nd.sobel(h, 1) / 8, nd.sobel(h, 0) / 8; nn = N(np.dstack([-gx, gy, np.ones_like(h)])); Image.fromarray(((nn * .5 + .5) * 255 + .5).astype("u1")).save(T_ + "kulit_n.png")
# sepatu futsal rancangan sendiri, dilukis menurut letak titiknya di sepatu (bukan foto merek). Yang terang ikut warna pilihan pemain, yang gelap tetap karet.
hs = hasil["Sepatu"]; ks = hs["P"][:, 0] > 0; Pk = hs["P"].copy(); Pk[:, 0] = np.abs(Pk[:, 0]); zb = np.linspace(Pk[:, 2].min(), Pk[:, 2].max(), 24)
xt = np.array([(lambda q: (q.min() + q.max()) / 2)(Pk[np.abs(Pk[:, 2] - z_) < .012][:, 0]) for z_ in zb]); Pk[:, 0] -= np.interp(Pk[:, 2], zb, xt)
rs, ads = raster(hs, np.c_[Pk, N(hs["N"])], L_); ax, y, z, ny = rs[..., 0], rs[..., 1], rs[..., 2], rs[..., 4]; halus_ = lambda a, b, x: hl(a, b, x)
rng2 = np.random.default_rng(9); serat = nd.gaussian_filter(rng2.normal(size=(L_, L_)), 1.1); serat /= serat.std(); anyam = .5 + .5 * np.sin(z * 2600) * np.sin((y + ax) * 2600)
c_ = .80 + .035 * serat + .05 * anyam * halus_(.035, .055, y)
ujung_ = halus_(.128, .134, z - .35 * np.clip(y - .03, 0, 1)); tumit_ = 1 - halus_(-.052, -.046, z + .30 * (y - .05)); c_ = c_ * (1 - .16 * ujung_) * (1 - .30 * tumit_)      # pelindung ujung dan tumit
for g_ in (z - .35 * np.clip(y - .03, 0, 1) - .131, z + .30 * (y - .05) + .049): c_ = c_ * (1 - .45 * np.exp(-(g_ / .0011) ** 2)) * (1 - .22 * np.exp(-((np.abs(g_) - .0042) / .0006) ** 2) * (np.sin(y * 3200 + ax * 3200) > -.2))      # sambungan dan jahitan
sg_ = (y - .026) / .058; lb_ = .017 * (1 - .75 * np.clip(sg_, 0, 1)); gs_ = np.abs(z - (.004 + .050 * sg_ + .010 * np.where(sg_ > .5, 1, -1) * (1 - 2 * np.abs(np.mod(sg_, 1) - .5)))) - lb_; kilat_ = (1 - halus_(-.0006, .0006, gs_)) * (np.abs(ax) > .020) * halus_(.024, .026, y) * (1 - halus_(.082, .085, y))
c_ = c_ * (1 - kilat_) + .085 * kilat_
lidah = (1 - halus_(.0165, .0185, np.abs(ax))) * halus_(.030, .036, z) * (1 - halus_(.108, .114, z)) * (ny > .2); tali_ = np.clip(np.cos((z - .037) * 2 * np.pi / .0135) * 1.6, 0, 1) * (np.abs(ax) < .0165); c_ = c_ * (1 - lidah) + lidah * (.10 + tali_ * (.86 + .06 * np.sin((ax + z) * 5200)))
kerah_ = halus_(.088, .092, y) * (z < .055); c_ = c_ * (1 - kerah_) + kerah_ * (.105 + .012 * serat)
sol = 1 - halus_(.0205, .0220, y); garis_ = np.exp(-((y - .0245) / .0011) ** 2); alur = (np.abs(np.mod(z * 95 + 1.6 * np.abs(ax) * 40, 1) - .5) < .16) * (ny < -.5); c_ = c_ * (1 - sol) + sol * (.095 + .015 * serat * .5 - .05 * alur); c_ = c_ * (1 - .5 * garis_)
c_ = np.clip(c_ * (.86 + .14 * halus_(.02, .06, y)), .02, 1); _, tdk = nd.distance_transform_edt(~ads, return_indices=True); c_ = c_[tdk[0], tdk[1]]
Image.fromarray((np.clip(np.dstack([c_, c_, c_]), 0, 1) ** (1 / 2.2) * 255).astype("u1")).save(T_ + "sepatu.jpg", quality=93); 
# mata: iris cokelat tua (aslinya merah), bagian bawahnya lebih terang seperti cahaya yang masuk lewat kornea, dan bayangan kelopak di atas
e_ = np.asarray(gambar("eyes_brown.png", "RGB", 1024), "f") / 255; yy, xx = np.mgrid[:1024, :1024] / 1024
for cx, cy in ((.7083, .298), (.2917, .709)):
    d_ = np.hypot(xx - cx, yy - cy); m_ = (1 - hl(.112, .119, d_))[..., None]; l_ = (e_ @ np.array([.55, .35, .10], "f"))[..., None]; b_ = np.clip((yy - cy) / .11, -1, 1)[..., None]
    e_ = e_ * (1 - m_) + m_ * np.clip(l_ * (1.35 + .55 * b_) + .02, 0, 1) * np.array([1.05, .66, .40]); e_ = e_ * (1 - .5 * (hl(.02, .15, cy - yy) * (d_ < .25))[..., None])
Image.fromarray((np.clip(e_, 0, 1) * 255).astype("u1")).save(T_ + "mata.jpg", quality=95)
gambar("eyelashes_eyelashes01.png", "RGBA", 512).save(T_ + "bulu.png"); gambar("teeth_teeth_base.png", "RGB", 512).save(T_ + "gigi.jpg", quality=92)
# rambut: menipis ke garis rambut dan berlapis helai (tools/rambut.py); warnanya diatur di permainan
def satu_rambut(k):
    g_ = np.asarray(gambar("hair_%s.%s" % (k, "png" if os.path.exists(ARA + "textures/hair_%s.png" % k) else "jpg"), "RGBA", 1024), "f") / 255; l_ = g_[..., :3].mean(-1); m_ = g_[..., 3] > .5; a_, b_ = np.percentile(l_[m_], [2, 98]); l_ = np.clip((l_ - a_) / (b_ - a_), 0, 1) * .85 + .15
    ix = nd.distance_transform_edt(~m_, return_distances=False, return_indices=True); return rambut.olah(NAMA_RAMBUT.get(k, k), jadi(RAMBUT[k]), KEP, l_[ix[0], ix[1]], g_[..., 3], raster)
R2 = Tulis(); rn = []
for k in RAMBUT:
    o, g_ = satu_rambut(k); k = NAMA_RAMBUT.get(k, k); Image.fromarray(g_).save(T_ + "rambut_%s.png" % k)
    R2.mesh.append({"name": k, "primitives": [R2.prim(o, "Rambut", False)]}); rn.append({"name": k, "mesh": len(R2.mesh) - 1})
R2.simpan(os.path.join(os.path.dirname(GLB), "rambut.glb"), rn, list(range(len(rn))))
print({f: os.path.getsize(T_ + f) // 1024 for f in sorted(os.listdir(T_)) if not f.endswith(".import")})
