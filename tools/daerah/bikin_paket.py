#!/usr/bin/env python3
"""bikin_paket.py : ubah data peta terbuka (Overture) jadi paket daerah untuk Jelajah Kampung.

    python bikin_paket.py FOLDER_DATA "Nama Kecamatan" "Kabupaten" keluar.f27 [xmin ymin xmax ymax [desa.json]]

FOLDER_DATA berisi building, segment, water, land_use, place (.parquet) hasil ambil_data.py. desa.json: [[nama, lintang, bujur], ...] untuk nama desa di peta.
Satuan di dalam paket: meter, x ke timur dan z ke selatan, titik nolnya lapangan Gang 27.
Letak dan putaran Gang 27 dicari sendiri: Jalan Raya di denah.gd harus jatuh tepat di jalan sungguhan yang lurus."""
import json, math, struct, sys, zlib
import numpy as np, pyarrow.parquet as pq, shapely
import shapely.ops
from shapely import STRtree
from shapely.geometry import LineString, Point, box
from shapely.affinity import affine_transform

DATA, NAMA, KAB, KELUAR = sys.argv[1:5]
KELAS = {'motorway': (0, 14.0), 'trunk': (0, 12.0), 'primary': (0, 10.0), 'secondary': (1, 9.0), 'tertiary': (1, 7.0), 'unclassified': (2, 5.0), 'residential': (3, 3.8),
         'living_street': (3, 3.4), 'service': (3, 3.2), 'pedestrian': (3, 3.0), 'track': (4, 2.6), 'path': (4, 1.6), 'footway': (4, 1.6), 'unknown': (3, 3.2)}
AIR = {'river': 12.0, 'canal': 9.0, 'stream': 4.0, 'ditch': 2.0, 'drain': 2.0}
# denah.gd: Jalan Raya di z = 52; yang dibangun tangan dari kali sampai belakang deretan rumah selatan
SUMBU_Z, GANG = 52.0, box(-92, -112, 80, 66)
UMUM = [('masjid', 'musholla'), ('mesjid', 'musholla'), ('musholla', 'musholla'), ('mushola', 'musholla'), ('kantor kecamatan', 'balai'), ('kantor camat', 'balai'), ('kantor desa', 'balai'), ('balai desa', 'balai'),
        ('puskesmas', 'puskesmas'), ('stasiun', 'stasiun'), ('pasar ', 'pasar'), ('lapang', 'lapangan'), ('stadion', 'lapangan'), ('mini soccer', 'lapangan'), ('futsal', 'lapangan'),
        ('sd negeri', 'sekolah'), ('sdn', 'sekolah'), ('smp', 'sekolah'), ('sma', 'sekolah'), ('smk', 'sekolah'), ('madrasah', 'sekolah'), ('mts', 'sekolah')]

def baca(n, *kolom):
    t = pq.read_table(f'{DATA}/{n}.parquet'); t = t.select([k for k in kolom if k in t.schema.names]).to_pylist()
    for r in t: r['g'] = shapely.from_wkb(r.pop('geometry'))
    return t
gedung, ruas, air, lahan, tempat = baca('building', 'geometry'), baca('segment', 'geometry', 'class', 'subtype', 'names'), baca('water', 'geometry', 'class', 'subtype', 'names'), baca('land_use', 'geometry', 'subtype', 'class'), baca('place', 'geometry', 'names', 'confidence')
semua = shapely.total_bounds([r['g'] for r in gedung]) if len(sys.argv) < 9 else tuple(map(float, sys.argv[5:9]))
lon0, lat0 = (semua[0] + semua[2]) / 2, (semua[1] + semua[3]) / 2; mx, my = 111320 * math.cos(math.radians(lat0)), 110574
KE_M = [mx, 0, 0, -my, -lon0 * mx, lat0 * my]                                   # derajat -> meter, z ke selatan
batas = affine_transform(box(*semua), KE_M)
for d in (gedung, ruas, air, lahan, tempat):
    for r in d: r['g'] = affine_transform(r['g'], KE_M)
def garis(g): return [g] if g.geom_type == 'LineString' else [x for x in getattr(g, 'geoms', []) if x.geom_type == 'LineString']
def luas(g): return [g] if g.geom_type == 'Polygon' else [x for x in getattr(g, 'geoms', []) if x.geom_type == 'Polygon']

# jalan dipotong di tiap persimpangan (titik yang dipakai lebih dari satu ruas), supaya paketnya sekaligus jaringan untuk penunjuk jalan
def pecah(garis_jalan):
    hitung = {}
    for *_, a in garis_jalan:
        for q in set(a.coords): hitung[q] = hitung.get(q, 0) + 1
    hasil = []
    for k, nm, a in garis_jalan:
        t = list(a.coords); awal = 0
        for i in range(1, len(t)):
            if i == len(t) - 1 or hitung[t[i]] > 1:
                if i > awal: hasil.append((k, nm, LineString(t[awal:i + 1])))
                awal = i
    return hasil
jalan = [(KELAS.get(r['class'], (3, 3.2)), (r['names'] or {}).get('primary') or '', a) for r in ruas if r['subtype'] == 'road' for a in garis(r['g']) if a.intersects(batas)]
rel = [((r['names'] or {}).get('primary') or '', a) for r in ruas if r['subtype'] == 'rail' and r['class'] != 'unknown' for a in garis(r['g']) if a.intersects(batas)]
pusat = np.array([[r['g'].centroid.x, r['g'].centroid.y] for r in gedung]); pohon = STRtree([Point(p) for p in pusat])

# --- letak Gang 27: potongan jalan yang lurus 190 meter, tidak menggusur rumah, di pinggir permukiman, dekat pusat kecamatan
def putar(sudut, p, balik):
    """Ruang gang (x sepanjang jalan, z menjauh dari kampung) ke meter peta."""
    a = sudut + (math.pi if balik else 0); c, s = math.cos(a), math.sin(a)
    return [c, -s, s, c, p[0] + s * SUMBU_Z, p[1] - c * SUMBU_Z]
pohon_jl = STRtree([a for *_, a in jalan]); airnya = [r['g'] for r in air if r['subtype'] != 'ocean']; pohon_ar = STRtree(airnya); calon = []
for (k, l), nm, a in jalan:
    if k not in (1, 2, 3) or a.length < 200: continue
    d = np.arange(100, a.length - 100, 40.0); s = np.array([shapely.get_coordinates(shapely.line_interpolate_point(a, d + g)) for g in (-95, -60, -30, 0, 30, 60, 95)])
    ar = s[6] - s[0]; n = np.hypot(*ar.T); lurus = np.max([np.abs((s[i] - s[0])[:, 0] * ar[:, 1] - (s[i] - s[0])[:, 1] * ar[:, 0]) for i in range(1, 6)], 0) / np.maximum(n, 1)
    calon += [(0.012 * math.hypot(*s[3][i]) + (12 if k == 3 else 0), tuple(s[3][i]), math.atan2(ar[i][1], ar[i][0]), nm, a) for i in np.nonzero((n > 189) & (lurus < 1.3))[0]]
calon.sort(key=lambda c: c[0]); terbaik = None
for nilai, p, sudut, nm, a in calon:
    if terbaik and nilai >= terbaik[0]: break
    dekat = len(pohon.query(Point(p).buffer(400), 'intersects')); nilai += abs(min(dekat, 260) - 260) * 0.12
    for balik in (False, True):
        T = putar(sudut, p, balik); daerah = affine_transform(GANG, T)
        if not batas.contains(daerah): continue
        gusur = len(pohon.query(daerah, 'intersects')); silang = len(pohon_jl.query(daerah.buffer(-12), 'intersects')) - 1
        n = nilai + gusur + silang * 6 + len(pohon_ar.query(daerah, 'intersects')) * 60
        if not terbaik or n < terbaik[0]: terbaik = (n, gusur, dekat, T, nm)
if not terbaik: sys.exit('tidak ada jalan lurus yang cocok untuk Gang 27')
_, gusur, dekat, T, dijalan = terbaik
a, b, c, d, e, f = T; BALIK = [a, c, b, d, -(a * e + c * f), -(b * e + d * f)]         # putaran murni: kebalikannya tinggal ditukar
print(f'Gang 27 di {"jalan " + dijalan if dijalan else "jalan tanpa nama"}: {gusur} rumah tergusur, {dekat} rumah di sekitarnya')
def pindah(g): return affine_transform(g, BALIK)
batas = pindah(batas); gang = GANG

# --- jalan: dipotong di Gang 27, disederhanakan, namanya didaftar
nama_jalan, isi_jalan = [''], []
def potong_gang(g): return [x for x in garis(g.difference(gang)) if x.length > 1.5]
for (k, l), nm, a in jalan:
    isi_jalan += [(k, l, nm, g) for g in potong_gang(pindah(a).intersection(batas))] if batas.intersects(pindah(a)) else []
isi_jalan = [((k, l), nm, g) for k, l, nm, g in isi_jalan]; nama_jalan += sorted({nm for _, nm, _ in isi_jalan if nm})
isi_jalan = [(k, l, nama_jalan.index(nm), g.simplify(0.35)) for (k, l), nm, g in pecah(isi_jalan)]
# yang masuk Jalan Raya disambung sampai garis tengahnya, selebihnya (gang buntu di tepi) dibiarkan
isi_air = [(AIR.get(r['class'], 4.0), g.simplify(0.5)) for r in air if r['subtype'] in ('river', 'canal', 'stream') for g in potong_gang(pindah(r['g']))]
kolam = [g.simplify(0.5) for r in air if r['subtype'] not in ('ocean',) for g in luas(pindah(r['g'])) if g.area > 40 and not g.intersects(gang)]
isi_rel = [(1 if 'epat' in nm else 0, g.simplify(0.3)) for nm, a in rel for g in potong_gang(pindah(a))]

# --- rumah: kotak miring terkecil, menghadap jalan terdekat, tidak menindih jalan, air, atau tetangganya
pohon_jalan = STRtree([g for *_, g in isi_jalan]); pohon_air = STRtree([g for _, g in isi_air]) if isi_air else None
rumah = []
for r in gedung:
    g = pindah(r['g'])
    if g.area < 14 or not batas.contains(g.centroid) or g.intersects(gang): continue
    m = g.minimum_rotated_rectangle
    if m.geom_type != 'Polygon': continue
    q = np.array(m.exterior.coords)[:4]; s1, s2 = q[1] - q[0], q[2] - q[1]; l1, l2 = np.linalg.norm(s1), np.linalg.norm(s2)
    if min(l1, l2) < 2.6 or max(l1, l2) > 150: continue
    t = q.mean(0); n = pohon_jalan.nearest(Point(t)); jl = isi_jalan[n]; dk = np.array(jl[3].interpolate(jl[3].project(Point(t))).coords[0]) - t
    pilih = max(((s1 / l1, l1, l2), (-s1 / l1, l1, l2), (s2 / l2, l2, l1), (-s2 / l2, l2, l1)), key=lambda c: float(np.dot(c[0], dk)))
    depan, dalam, lebar = pilih                                                     # sumbu muka menunjuk ke jalan
    jarak, perlu = float(np.linalg.norm(dk)), jl[1] / 2 + 0.5
    muka = jarak - dalam / 2 * abs(float(np.dot(depan, dk / max(jarak, 1e-6))))
    if jarak < perlu: continue
    if muka < perlu:                                                               # jalan di peta sering sedikit meleset: rumahnya yang mundur
        geser = perlu - muka
        if geser > 3.5: continue
        t = t - dk / jarak * geser
    if pohon_air is not None and len(pohon_air.query(Point(t).buffer(3), 'intersects')): continue
    rumah.append((t[0], t[1], lebar, dalam, math.atan2(depan[0], depan[1])))
kotak = [affine_transform(box(-w / 2 + .15, -h / 2 + .15, w / 2 - .15, h / 2 - .15), [math.cos(s), math.sin(s), -math.sin(s), math.cos(s), x, z]) for x, z, w, h, s in rumah]
ph = STRtree(kotak); buang = set()
for i, j in ph.query(kotak, 'intersects').T:
    if i < j and i not in buang and j not in buang and kotak[i].intersection(kotak[j]).area > 0.18 * min(kotak[i].area, kotak[j].area): buang.add(j if kotak[i].area >= kotak[j].area else i)
rumah = [r for i, r in enumerate(rumah) if i not in buang]

# --- petak 16 meter: 0 sawah, 1 pekarangan, 2 kawasan industri
P = 16.0; x0, z0, x1, z1 = batas.bounds; gx, gz = int((x1 - x0) / P) + 1, int((z1 - z0) / P) + 1; petak = np.zeros((gz, gx), np.uint8)
for x, z, w, h, _ in rumah:
    i, j = int((x - x0) / P), int((z - z0) / P); n = 1 + int(max(w, h) > 40); petak[max(0, j - n):j + n + 1, max(0, i - n):i + n + 1] = 1

# --- tempat umum, tanpa nama toko dan orang
titik = []
for r in tempat:
    nm = ((r['names'] or {}).get('primary') or '').strip(); kecil = nm.lower()
    jenis = next((j for k, j in UMUM if kecil.startswith(k) or f' {k}' in kecil[:14]), None)
    if not jenis or (r['confidence'] or 0) < 0.3 or len(nm) > 44 or not nm.isascii(): continue
    g = pindah(r['g'])
    if batas.contains(g) and not any(t[1] == nm or math.hypot(t[2] - g.x, t[3] - g.y) < 25 for t in titik): titik.append([jenis, nm, round(g.x, 1), round(g.y, 1)])

# --- tulis: kepala JSON, lalu larik biner; satuannya seperempat meter supaya muat 16 bit sampai 8 km
S = 4.0; bulat = lambda v: max(-32768, min(32767, int(round(v * S))))
def tulis_garis(isi, kepala):
    b = bytearray()
    for r in isi:
        t = list(r[-1].coords); b += kepala(r) + struct.pack('<H', len(t))
        for x, z, *_ in t: b += struct.pack('<hh', bulat(x), bulat(z))
    return bytes(b)
SEL = 64.0; rumah.sort(key=lambda r: (math.floor(r[1] / SEL), math.floor(r[0] / SEL)))
kol = lambda r: (math.floor(r[0] / SEL), math.floor(r[1] / SEL))
si0, sj0, si1, sj1 = math.floor(x0 / SEL), math.floor(z0 / SEL), math.floor(x1 / SEL), math.floor(z1 / SEL); banyak = np.zeros((sj1 - sj0 + 1, si1 - si0 + 1), np.uint16)
for r in rumah: i, j = kol(r); banyak[j - sj0, i - si0] += 1
brumah = b''.join(struct.pack('<hhHHB', bulat(x), bulat(z), bulat(w), bulat(h), int(s % (2 * math.pi) / (2 * math.pi) * 256) % 256) for x, z, w, h, s in rumah)
bjalan = tulis_garis(isi_jalan, lambda r: struct.pack('<BBH', r[0], int(r[1] * 10), r[2])); bair = tulis_garis(isi_air, lambda r: struct.pack('<H', int(r[0] * 10)))
brel = tulis_garis(isi_rel, lambda r: struct.pack('<H', r[0])); bkolam = tulis_garis([(g.exterior,) for g in kolam], lambda r: b'')
desa = []
if len(sys.argv) > 9:
    for n, la, lo in json.load(open(sys.argv[9])):
        t = pindah(affine_transform(Point(lo, la), KE_M))
        if batas.contains(t): desa.append([n, round(t.x, 1), round(t.y, 1)])
kepala = {'versi': 1, 'nama': NAMA, 'kabupaten': KAB, 'data': 'Overture Maps 2026-12-16.0', 'hak': 'Data peta (c) kontributor OpenStreetMap (ODbL), Microsoft, dan Google (CC BY 4.0), lewat Overture Maps Foundation',
          'batas': [round(v, 1) for v in batas.bounds], 'sudut': [[round(v, 1) for v in p] for p in batas.exterior.coords[:4]], 'utara': [round(BALIK[1] * -1, 5), round(BALIK[3] * -1, 5)],
          'jalan': nama_jalan, 'tempat': titik, 'desa': desa, 'petak': [P, round(x0, 1), round(z0, 1), gx, gz], 'sel': [SEL, si0, sj0, si1 - si0 + 1, sj1 - sj0 + 1], 'jumlah': [len(rumah), len(isi_jalan), len(isi_air), len(isi_rel), len(kolam)],
          'bagian': [len(brumah), len(bjalan), len(bair), len(brel), len(bkolam), petak.size, banyak.size * 2]}
j = json.dumps(kepala, ensure_ascii=False, separators=(',', ':')).encode(); mentah = struct.pack('<I', len(j)) + j + brumah + bjalan + bair + brel + bkolam + petak.tobytes() + banyak.tobytes()
isi = zlib.compress(mentah, 9); open(KELUAR, 'wb').write(b'F27D' + struct.pack('<I', len(mentah)) + isi)
print(f'{NAMA}: {len(rumah)} rumah, {len(isi_jalan)} ruas jalan, {len(titik)} tempat umum, {len(isi) // 1024} KB (mentah {len(mentah) // 1024} KB)')
