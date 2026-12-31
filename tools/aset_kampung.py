#!/usr/bin/env python3
"""Mengubah aset 3D Indonesia dari chalidade (github.com/chalidade/character-3d) ke bentuk yang ringan untuk Jelajah.

  aset_kampung.py REPO KELUAR [nama ...]      tanpa nama: semuanya, sekalian susunan teksturnya

Tiap model jadi satu .gltf berisi satu permukaan (ditambah satu untuk kacanya). Semua model memakai bahan yang sama: teksturnya
dikumpulkan ke susun.jpg, satu petak satu tekstur, dan nomor petaknya ditulis di UV2, jadi satu kampung cukup satu bahan.
Warna titik = cat x bayangan sudut yang sudah dipanggang pembuatnya (disimpan akar dari separuhnya), alpha = kekasaran.
Tembok yang tidak bisa ditembus ikut dibawa ke denah.json: [x0, x1, z0, z1, tinggi].
"""
import io, json, os, struct, sys
import numpy as np
import ctypes as ct
import meshoptimizer as mo
from meshoptimizer._loader import lib
from PIL import Image, ImageDraw, ImageFont

_f = lib.meshopt_simplifyWithAttributes; _u, _r = ct.POINTER(ct.c_uint), ct.POINTER(ct.c_float)
_f.restype = ct.c_size_t; _f.argtypes = [_u, _u, ct.c_size_t, _r, ct.c_size_t, ct.c_size_t, _r, ct.c_size_t, _r, ct.c_size_t, ct.POINTER(ct.c_ubyte), ct.c_size_t, ct.c_float, ct.c_uint, _r]

SISI, KOLOM = 512, 12
JENIS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
LEBAR = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

# nama di game -> (berkas, segitiga paling banyak, pilihan). buang: nama bahan atau simpul yang tidak dipakai
GEROBAK, KIOS = 6500, 13000
ASET = {
    'bakso': ('gerobak-bakso-mie', GEROBAK, {}), 'gorengan': ('gerobak-gorengan', GEROBAK, {}), 'es_teh': ('gerobak-es-teh', GEROBAK, {}),
    'martabak': ('gerobak-martabak', GEROBAK, {}), 'sate': ('gerobak-sate-madura', GEROBAK, {}),
    'angkringan': ('angkringan-jogja', 8000, {}), 'pecel_lele': ('tenda-pecel-lele', 9000, {}),
    'sepeda_kopi': ('sepeda-kopi', 5500, {}), 'lapak_sayur': ('lapak-sayur', 11000, {}),
    'lapak_ikan': ('lapak-ikan', 7000, {}), 
    'tambal_ban': ('gerobak-tambal-ban', 5500, {}), 'bensin': ('meja-bensin', 5000, {}), 
    'warung_kayu': ('warung-bu-tini', KIOS, {}), 'warung_madura': ('warung-madura-gubuk', KIOS, {}), 'warung_kelontong': ('warung-kelontong', KIOS, {}),
    'warteg': ('warteg-bahari', KIOS, {}), 
    'cukur': ('kios-pangkas-rambut', 9000, {}), 'bengkel_ban': ('bengkel-tambal-ban', KIOS, {}), 
    'halte': ('halte-bis', 6000, {}),
    'jemuran': ('jemuran-tali', 5000, {}), 'toren': ('toren-gang', 4000, {}), 'toren_menara': ('toren-menara', 5000, {}),
    'sumur': ('sumur-genteng', 6000, {}), 'sangkar': ('sangkar-burung', 2600, {}),
    'payung': ('payung-pelangi', 2500, {}), 'kursi_plastik': ('kursi-plastik', 1600, {}),
    'bugenvil': ('bougenville', 6000, {}), 'lidah_mertua': ('lidah-mertua', 2600, {}), 'paku': ('paku-hias', 3500, {}),
    'pohon_pisang': ('pohon-pisang', 6000, {}), 'pohon_pepaya': ('pohon-pepaya', 5000, {}), 'pohon_mangga': ('pohon-mangga', 11000, {}), 'pohon_nangka': ('pohon-nangka', 8000, {}),
}

# papan yang tulisannya diganti nama di game sendiri: bahan -> (tulisan besar, tulisan kecil)
PAPAN = {('warung_kayu', 'Banner'): ('WARUNG MAK YATI', 'Sedia: nasi rames, soto, gorengan, es teh'), ('bensin', 'Papan'): ('BENSIN', 'ECERAN'),
    ('es_teh', 'Gambar Papan es teh'): ('ES TEH MANIS', 'Segar, manisnya pas'), ('warteg', 'Gambar Papan warteg bahari'): ('WARTEG 27', 'Sedia masakan rumahan')}

def papan(g, besar, kecil):
    """Papan kosong dari warna dan serat papan aslinya, lalu ditulisi lagi."""
    g = g.convert('RGB'); w, h = g.size; a = np.asarray(g, float); polos = np.median(a.reshape(-1, 3), 0); d = a - polos; d[np.abs(d).max(2) > 34] = 0
    o = Image.fromarray(np.clip(polos + d, 0, 255).astype(np.uint8)); p = ImageDraw.Draw(o); huruf = os.path.dirname(os.path.abspath(__file__)) + '/../assets/font/BowlbyOne-Regular.ttf'
    p.rectangle([w * 0.008, h * 0.03, w * 0.992, h * 0.97], outline=(96, 48, 26), width=max(3, h // 60)); sama = len(kecil) < 10
    for t, y, u in ((besar, 0.30 if sama else 0.38, 0.42), (kecil, 0.70 if sama else 0.78, 0.42 if sama else 0.17)):
        f = ImageFont.truetype(huruf, int(h * u))
        while p.textlength(t, font=f) > w * 0.92: f = ImageFont.truetype(huruf, f.size - 2)
        p.text((w / 2, h * y), t, font=f, fill=(140, 34, 24), anchor='mm')
    return o

LENTUR = {'Zinc': 0.1, 'Seng': 0.1, 'Tarp': 0.3, 'Terpal': 0.3, 'Kain': 0.3}

# daun dan sayur yang tersusun dari ribuan helai lepas: disisakan satu dari sekian, sisanya dibesarkan supaya tetap rimbun
JARANG = {'Herb': 3, 'Greens': 3, 'LeafMid': 2, 'LeafTop': 2, 'LeafDark': 2, 'Banana': 2}
POHON = ('pohon_', 'bambu')

def jarangkan(v, t, k):
    _, p = np.unique(np.round(v / 0.0005).astype(np.int64), axis=0, return_inverse=True); p = p.ravel(); q = p[t]; akar = np.arange(p.max() + 1)
    while True:
        m = akar[q].min(1); baru = akar.copy()
        for i in range(3): np.minimum.at(baru, q[:, i], m)
        baru = baru[baru]
        if (baru == akar).all(): break
        akar = baru
    g = np.unique(akar[p], return_inverse=True)[1].ravel(); n = np.bincount(g); c = np.stack([np.bincount(g, v[:, i]) / n for i in range(3)], 1); pakai = (np.arange(len(n)) * 7919 % 104729) % k == 0
    return (c[g] + (v - c[g]) * k ** 0.5 * 0.96).astype(np.float32), t[pakai[g[t[:, 0]]]]

class Glb:
    def __init__(s, berkas):
        b = open(berkas, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; s.j = json.loads(b[20:20 + n]); s.b = b[28 + n:]
    def larik(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; t = JENIS[a['componentType']]; w = LEBAR[a['type']]; u = w * t().itemsize
        o = v.get('byteOffset', 0) + a.get('byteOffset', 0); L = v.get('byteStride', 0) or u
        x = np.lib.stride_tricks.as_strided(np.frombuffer(s.b, np.uint8, L * (a['count'] - 1) + u, o), (a['count'], u), (L, 1)).copy()
        x = np.frombuffer(x.tobytes(), t).reshape(-1, w)
        return np.maximum(x.astype(np.float32) / np.iinfo(t).max, -1.0) if a.get('normalized') else x
    def gambar(s, tekstur):
        v = s.j['bufferViews'][s.j['images'][s.j['textures'][tekstur]['source']]['bufferView']]; o = v.get('byteOffset', 0); return Image.open(io.BytesIO(s.b[o:o + v['byteLength']]))
    def bagian(s, buang):
        """(bahan, titik, arah, uv, warna, segitiga) dengan letak simpulnya sudah masuk."""
        def letak(n):
            m = np.eye(4); x, y, z, w = n.get('rotation', (0, 0, 0, 1))
            m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(n.get('scale', (1, 1, 1)))
            m[:3, 3] = n.get('translation', (0, 0, 0)); return m
        o = []
        def jalan(i, m):
            n = s.j['nodes'][i]; m = m @ letak(n)
            if n.get('name') in buang: return
            if 'mesh' in n:
                for p in s.j['meshes'][n['mesh']]['primitives']:
                    a = p['attributes']; v = s.larik(a['POSITION']).astype(np.float32) @ m[:3, :3].T + m[:3, 3]; b = s.j['materials'][p['material']]
                    if b['name'] in buang or np.abs(v).max() > 45.0: continue
                    k = s.larik(a['NORMAL']).astype(np.float32) @ np.linalg.inv(m[:3, :3]); k /= np.maximum(np.linalg.norm(k, axis=1, keepdims=True), 1e-6)
                    u = s.larik(a['TEXCOORD_0']).astype(np.float32) if 'TEXCOORD_0' in a else np.zeros((len(v), 2), np.float32); T = b.get('pbrMetallicRoughness', {}).get('baseColorTexture', {}).get('extensions', {}).get('KHR_texture_transform')
                    if T: u = u * np.array(T.get('scale', (1, 1)), np.float32) + np.array(T.get('offset', (0, 0)), np.float32)
                    c = s.larik(a['COLOR_0'])[:, :3].astype(np.float32) if 'COLOR_0' in a else np.ones((len(v), 3), np.float32)
                    t = s.larik(p['indices']).astype(np.uint32).reshape(-1, 3)
                    if np.linalg.det(m[:3, :3]) < 0: t = t[:, ::-1]
                    o.append((p['material'], v.astype(np.float32), k.astype(np.float32), u, c, t))
            for k in n.get('children', []): jalan(k, m)
        for i in s.j['scenes'][0]['nodes']: jalan(i, np.eye(4))
        return o

def lurus(c): return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

class Susun:
    """Tekstur yang sama atau sepola (kayu, seng, plester dari model lain) cukup satu petak; beda terangnya masuk ke warna titik."""
    def __init__(s): s.isi = [np.full((SISI, SISI, 3), 255, np.uint8)]; s.nama = ['polos']; s.rata = [np.ones(3)]; s.pola = [None]; s.daun = []
    def petak(s, nama, g, luas):
        """Nomor petak dan pengali warnanya. Bahan yang luasnya cuma sejengkal cukup warna rata-ratanya."""
        g = g.convert('RGB'); papan = g.size[0] != g.size[1]
        a = np.asarray(g.resize((SISI, SISI), Image.LANCZOS)); r = np.maximum(lurus(a / 255.0).mean((0, 1)), 0.004); c = np.asarray(g.resize((24, 24), Image.BOX), float); c = (c / np.maximum(c.mean((0, 1)), 1.0)).ravel()
        for i in range(1, len(s.isi)):
            k = r / s.rata[i]
            if np.abs(s.pola[i] - c).mean() < (0.01 if papan else 0.045) and k.max() < 1.9 and (not papan or np.abs(k - 1).max() < 0.05): return i, k
        if not papan and (luas < 0.35 or (c.std() < 0.03 and luas < 1.5)): return 0, r
        s.isi.append(a); s.nama.append(nama); s.rata.append(r); s.pola.append(c); return len(s.isi) - 1, np.ones(3)
    def lembar(s, g):
        """Tekstur daun yang berlubang punya susunan sendiri (daun.png). Warna di luar daunnya diisi rata-rata supaya tepinya tidak hitam."""
        a = np.asarray(g.convert('RGBA').resize((SISI, SISI), Image.LANCZOS)).copy(); h = a[..., 3] > 127; a[~h, :3] = a[h, :3].mean(0)
        for i, b in enumerate(s.daun):
            if np.abs(a.astype(int) - b).mean() < 2.0: return i
        s.daun.append(a); return len(s.daun) - 1
    def simpan(s, folder):
        if s.daun: Image.fromarray(np.concatenate(s.daun)).save(folder + '/daun.png')
        n = len(s.isi); b = -(-n // KOLOM); L = Image.new('RGB', (KOLOM * SISI, b * SISI), (255, 255, 255))
        for i, a in enumerate(s.isi): L.paste(Image.fromarray(a), (i % KOLOM * SISI, i // KOLOM * SISI))
        L.save(folder + '/susun.jpg', quality=90, subsampling=0); return KOLOM, b

def sisi_satu(v, t):
    """Lembaran bermuka dua (seng, terpal, daun) punya kembaran terbalik di tempat yang sama. Bahannya sudah tampak dari dua sisi, dan kembaran itu
    membuat penyederhana mengira lembarannya setebal nol lalu menghapusnya. Yang disisakan sisi atasnya."""
    p = np.unique(np.round(v / 0.0004).astype(np.int64), axis=0, return_inverse=True)[1].ravel()[t]; atas = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1]
    urut = np.argsort(-atas, kind='stable'); _, satu = np.unique(np.sort(p[urut], 1), axis=0, return_index=True); return t[np.sort(urut[satu])]

def rapatkan(v, sifat, t, galat, kaku=1.0):
    """Titik kembar disatukan, lalu segitiga dikurangi selama meleset paling banyak `galat` meter. kaku kecil: lekuknya boleh hilang (seng, terpal)."""
    t = sisi_satu(v, t)
    if kaku < 1.0:
        n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); _, _, k = np.unique(np.concatenate([np.round(v / 0.0004), np.round(sifat[:, 3:5] * 300)], 1).astype(np.int64), axis=0, return_index=True, return_inverse=True); k = k.ravel(); m = np.zeros((k.max() + 1, 6)); b = np.bincount(k)
        for i in range(3): np.add.at(m, k[t[:, i]], np.concatenate([n, np.zeros_like(n)], 1))
        np.add.at(m, k, np.concatenate([np.zeros((len(v), 3)), sifat[:, 5:] / b[k][:, None]], 1)); p = np.linalg.norm(m[:, :3], axis=1, keepdims=True); sifat = sifat.copy(); sifat[:, 5:] = m[k, 3:]; h = (p > 1e-9)[k].ravel(); sifat[h, :3] = (m[:, :3] / np.maximum(p, 1e-9))[k][h]
    kunci = np.concatenate([np.round(v / 0.0004), np.round(sifat * np.array([24, 24, 24, 400, 400, 16, 16, 16]))], 1).astype(np.int64)
    _, satu, balik = np.unique(kunci, axis=0, return_index=True, return_inverse=True); balik = balik.ravel()
    v = np.ascontiguousarray(v[satu]); sifat = np.ascontiguousarray(sifat[satu]); t = balik[t.ravel()].reshape(-1, 3); t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    idx = np.ascontiguousarray(t.ravel().astype(np.uint32))
    if galat > 0 and len(idx) > 36:
        hasil = np.empty_like(idx)
        m = mo.simplify_with_attributes(hasil, idx, v, sifat, np.float32([0.03 * kaku] * 3 + [0.4] * 2 + [0.04 * kaku] * 3), target_index_count=0, target_error=galat, options=mo.SIMPLIFY_PRUNE | mo.SIMPLIFY_ERROR_ABSOLUTE)
        idx = hasil[:m].copy()
    p, idx = np.unique(idx, return_inverse=True)
    return v[p], sifat[p], idx.ravel().reshape(-1, 3).astype(np.uint32)

def satukan(kel, maks):
    """Galatnya sama untuk semua bahan, dicari yang paling kecil yang muat di batas segitiga."""
    def coba(e): return [(b,) + rapatkan(v, s, t, e * (1.0 if b[3] == 1.0 else 1.6), b[3]) for b, v, s, t in kel]
    h = coba(0.0); n = sum(len(x[3]) for x in h)
    if n <= maks: return h, 0.0
    a, z = 0.0, 0.03; baik = coba(z)
    for _ in range(7):
        e = (a + z) * 0.5; h = coba(e)
        if sum(len(x[3]) for x in h) > maks: a = e
        else: z = e; baik = h
    return baik, z

def olah(repo, nama, susun):
    berkas, maks, pilihan = ASET[nama]; f = '%s/assets/%s.glb' % (repo, berkas); g = Glb(f); kel = {}; kaca = []; daun = []
    semua = g.bagian(set(pilihan.get('buang', ()))); luas = {}
    for b, v, _, _, _, t in semua: luas[b] = luas.get(b, 0.0) + float(np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1).sum()) * 0.5
    for b, v, k, u, c, t in semua:
        m = g.j['materials'][b]; p = m.get('pbrMetallicRoughness', {}); w = np.array(p.get('baseColorFactor', (1, 1, 1, 1)), float); tek = p.get('baseColorTexture')
        if m['name'] in JARANG: v, t = jarangkan(v, t, JARANG[m['name']])
        if m.get('alphaMode') == 'MASK' and tek is not None:
            daun.append((v, np.concatenate([k, u, c * w[:3]], 1).astype(np.float32), sisi_satu(v, t), susun.lembar(g.gambar(tek['index'])))); continue
        lapis, beda = (0, np.ones(3))
        if tek is not None: gb = g.gambar(tek['index']); q = PAPAN.get((nama, m['name'])); lapis, beda = susun.petak(m['name'] + (nama if q else ''), papan(gb, *q) if q else gb, luas[b])
        warna = np.clip(c * w[:3] * beda, 0, 2); s = np.concatenate([k, u, warna], 1).astype(np.float32)
        if m.get('alphaMode') == 'BLEND' and w[3] < 0.5: kaca.append((v, s, t, w[3])); continue
        kunci = (lapis, round(float(np.clip(p.get('roughnessFactor', 1), 0.04, 1)) * 255), int(p.get('metallicFactor', 1) > 0.4), next((k for a, k in LENTUR.items() if m['name'].startswith(a)), 1.0))
        x = kel.setdefault(kunci, [[], [], [], 0]); x[0].append(v); x[1].append(s); x[2].append(t + x[3]); x[3] += len(v)
    asal = sum(len(t) for x in kel.values() for t in x[2])
    isi, galat = satukan([(b, np.concatenate(x[0]), np.concatenate(x[1]), np.concatenate(x[2])) for b, x in kel.items()], maks)
    V, N, U, L, C, I, n = [], [], [], [], [], [], 0
    for (lapis, kasar, logam, _), v, s, t in isi:
        if len(t) == 0: continue
        V.append(v); N.append(s[:, :3]); u = s[:, 3:5].copy()
        if lapis: u -= np.floor(u.min(0))
        else: u[:] = 0
        U.append(u); L.append(np.tile(np.float32([lapis + (0.5 if logam else 0.0), 0]), (len(v), 1))); C.append(np.concatenate([np.sqrt(np.clip(s[:, 5:], 0, 2) * 0.5) * 255, np.full((len(v), 1), kasar)], 1).round().astype(np.uint8)); I.append(t + n); n += len(v)
    muka = [tuple(map(np.concatenate, (V, N, U, L, C, I))) + ('pohon' if nama.startswith(POHON) else 'warga',)]
    if daun:
        n = 0; V, N, U, L, C, I = [], [], [], [], [], []
        for v, s, t, lapis in daun:
            V.append(v); N.append(s[:, :3]); U.append(s[:, 3:5]); L.append(np.tile(np.float32([lapis, 0]), (len(v), 1))); C.append(np.concatenate([np.sqrt(np.clip(s[:, 5:], 0, 2) * 0.5) * 255, np.full((len(v), 1), 200)], 1).round().astype(np.uint8)); I.append(t + n); n += len(v)
        muka.append(tuple(map(np.concatenate, (V, N, U, L, C, I))) + ('daun',))
    if kaca:
        e = max(galat, 0.004); x = [rapatkan(v, s, t, e) + (a,) for v, s, t, a in kaca]; n = 0; V, N, C, I = [], [], [], []
        for v, s, t, a in x:
            if len(t) == 0: continue
            V.append(v); N.append(s[:, :3]); C.append(np.concatenate([np.sqrt(np.clip(s[:, 5:], 0, 2) * 0.5) * 255, np.full((len(v), 1), a * 255)], 1).round().astype(np.uint8)); I.append(t + n); n += len(v)
        if I: V, N, C, I = map(np.concatenate, (V, N, C, I)); muka.append((V, N, None, None, C, I, 'kaca'))
    e = next((n['extras'] for n in g.j['nodes'] if 'blocks' in n.get('extras', {})), {}); q = np.concatenate([m[0] for m in muka])
    print('%-18s %6d -> %5d (+%d daun dan kaca)  meleset %.0f mm  %s' % (nama, asal, len(muka[0][5]), sum(len(m[5]) for m in muka[1:]), galat * 1000, np.round(np.ptp(q, 0), 1)), flush=True)
    return muka, dict(batas=[round(float(x), 2) for x in (q[:, 0].min(), q[:, 0].max(), q[:, 2].min(), q[:, 2].max(), q[:, 1].max())], kotak=angka(e.get('blocks', [])), lantai=angka(e.get('floors', [])))

def angka(isi): return [[round(float(x), 2) for x in b[:5]] for b in isi if len(b) >= 5 and not any(isinstance(x, str) for x in b[:5])]

def tulis(folder, nama, muka):
    j = dict(asset=dict(version='2.0', generator='tools/aset_kampung.py', copyright='Aset 3D oleh chalidade, https://github.com/chalidade/character-3d (diubah)'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=nama)], meshes=[dict(name=nama, primitives=[])], materials=[dict(name=m[6]) for m in muka], accessors=[], bufferViews=[], buffers=[]); B = bytearray()
    def simpan(a, tipe, sasaran, norma=False):
        while len(B) % 4: B.append(0)
        j['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes, target=sasaran)); B.extend(a.tobytes())
        x = dict(bufferView=len(j['bufferViews']) - 1, componentType={np.dtype(np.float32): 5126, np.dtype(np.uint8): 5121, np.dtype(np.uint16): 5123, np.dtype(np.uint32): 5125}[a.dtype], count=len(a) if a.ndim > 1 else a.size, type=tipe)
        if norma: x['normalized'] = True
        if tipe == 'VEC3' and sasaran == 34962 and a.dtype == np.float32: x['min'] = a.min(0).tolist(); x['max'] = a.max(0).tolist()
        j['accessors'].append(x); return len(j['accessors']) - 1
    for i, (v, n, u, l, c, t, _) in enumerate(muka):
        t = np.ascontiguousarray(t.ravel().astype(np.uint32)); o = np.empty_like(t); mo.optimize_vertex_cache(o, t, len(t), len(v)); urut = np.full(len(v), -1, np.int64); _, awal = np.unique(o, return_index=True); p = o[np.sort(awal)]; urut[p] = np.arange(len(p)); o = urut[o]
        a = dict(POSITION=simpan(np.ascontiguousarray(v[p], np.float32), 'VEC3', 34962), NORMAL=simpan(np.ascontiguousarray(n[p], np.float32), 'VEC3', 34962))
        if u is not None: a['TEXCOORD_0'] = simpan(np.ascontiguousarray(u[p], np.float32), 'VEC2', 34962); a['TEXCOORD_1'] = simpan(np.ascontiguousarray(l[p], np.float32), 'VEC2', 34962)
        a['COLOR_0'] = simpan(np.ascontiguousarray(c[p]), 'VEC4', 34962, True)
        j['meshes'][0]['primitives'].append(dict(attributes=a, indices=simpan(o.astype(np.uint16 if len(p) < 65536 else np.uint32), 'SCALAR', 34963), material=i))
    j['buffers'] = [dict(uri=nama + '.bin', byteLength=len(B))]
    open('%s/%s.bin' % (folder, nama), 'wb').write(B); json.dump(j, open('%s/%s.gltf' % (folder, nama), 'w'), separators=(',', ':'))

if __name__ == '__main__':
    repo, keluar = sys.argv[1:3]; os.makedirs(keluar, exist_ok=True); susun = Susun(); denah = {}; semua = sys.argv[3:] or list(ASET)
    for n in semua:
        muka, d = olah(repo, n, susun); tulis(keluar, n, muka)
        denah[n] = d
    print('petak tekstur:', len(susun.isi), susun.simpan(keluar)); json.dump(denah, open(keluar + '/denah.json', 'w'), separators=(',', ':'))
