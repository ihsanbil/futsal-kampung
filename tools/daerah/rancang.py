#!/usr/bin/env python3
"""rancang.py : peta bawaan game, kecamatan karangan di sekeliling Gang 27.

    python rancang.py assets/daerah/00.00.27.f27

Tidak memakai data peta mana pun. Jalan besar, kali, rel, dan danau digambar tangan di bawah; gang tiap desa dan rumahnya disusun
dari aturan sederhana dengan benih tetap, jadi hasilnya selalu sama. Satuan meter, x ke timur, z ke selatan, titik nol lapangan Gang 27."""
import json, math, random, struct, sys, zlib
import numpy as np
from shapely import STRtree
from shapely.affinity import affine_transform
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

KELUAR = sys.argv[1]
R = random.Random(2727)
GANG = box(-92, -112, 80, 66)
BATAS = box(-1500, -1200, 1500, 1200)
RAYA, KOTA, DESA, KECIL, TANAH = (1, 9.0), (1, 7.0), (2, 5.0), (3, 3.8), (4, 2.6)

# --- jalan besar, dari barat ke timur dan dari utara ke selatan
JALAN = [
    (RAYA, 'Jalan Raya', [(-1500, -170), (-1310, -165), (-1120, -110), (-950, -20), (-820, 18), (-640, 46), (-520, 52), (-190, 52), (240, 52), (470, 52), (620, 20), (760, -45), (930, -92), (1090, -100), (1290, -62), (1500, -40)]),
    (KOTA, 'Jalan Stasiun', [(470, 52), (478, 180), (500, 320), (478, 480), (470, 640), (500, 770), (552, 900), (548, 1060), (530, 1200)]),
    (DESA, 'Jalan Kali Bening', [(-520, 52), (-535, -60), (-542, -210), (-505, -380), (-470, -520), (-520, -680), (-562, -830), (-530, -1010), (-500, -1200)]),
    (DESA, 'Jalan Lingkar Selatan', [(-820, 18), (-852, 150), (-858, 300), (-800, 450), (-690, 560), (-540, 640), (-360, 690), (-160, 668), (60, 640), (270, 630), (470, 640)]),
    (DESA, 'Jalan Lingkar Utara', [(-470, -520), (-330, -580), (-160, -604), (40, -590), (240, -560), (430, -585), (620, -640), (800, -600), (960, -520), (1052, -380), (1092, -230), (1090, -100)]),
    (DESA, 'Jalan Jembatan Merah', [(240, 52), (246, -40), (236, -160), (214, -330), (224, -460), (240, -560)]),
    (DESA, 'Jalan Situ', [(-360, 690), (-412, 800), (-420, 930), (-350, 1040), (-200, 1086), (-20, 1060), (90, 980), (110, 850), (60, 740), (60, 640)]),
    (DESA, 'Jalan Pelajar', [(500, 320), (640, 330), (790, 300), (930, 250), (1080, 240), (1240, 280), (1340, 400), (1330, 560), (1210, 690), (1040, 740), (860, 730), (690, 690), (470, 640)]),
    (DESA, 'Jalan Kebun Jati', [(-1120, -110), (-1180, -260), (-1170, -430), (-1060, -590), (-900, -680), (-720, -700), (-520, -680)]),
    (DESA, 'Jalan Lumbung', [(-858, 300), (-1010, 340), (-1160, 420), (-1230, 580), (-1190, 740), (-1050, 830), (-880, 820), (-740, 740), (-690, 560)]),
    (DESA, 'Jalan Bukit', [(620, -640), (650, -790), (760, -900), (930, -930), (1090, -860), (1130, -700), (1070, -570), (960, -520)]),
    (TANAH, 'Jalan Pematang', [(-190, 52), (-196, 160), (-180, 270)]),
    (TANAH, '', [(-1170, -430), (-1330, -470), (-1500, -455)]),
    (TANAH, '', [(1340, 400), (1500, 430)]),
    (TANAH, '', [(-1050, 830), (-1070, 1000), (-1040, 1200)]),
    (TANAH, '', [(1040, 740), (1060, 930), (1020, 1200)]),
    (TANAH, '', [(-160, -604), (-190, -760), (-150, -930), (-170, -1200)]),
    (TANAH, '', [(930, -930), (980, -1080), (960, -1200)]),
]
# desa: nama, tengah, putaran gang, banyaknya lajur dan baris, jarak lajur dan baris, jari-jari
DESA_ = [
    ('Gang 27', -8, 70, 0.0, 0, 0, 0, 0, 150),
    ('Cempaka', -330, 250, 0.05, 6, 6, 74, 54, 250),
    ('Karang Anyar', 215, 345, -0.06, 6, 6, 72, 52, 250),
    ('Kota Lama', 640, 170, -0.10, 5, 5, 70, 50, 230),
    ('Sukasari', -300, -330, 0.10, 6, 5, 72, 52, 240),
    ('Cibening', 60, -360, -0.04, 5, 5, 70, 56, 220),
    ('Rawa Indah', 620, -330, 0.12, 6, 5, 74, 54, 250),
    ('Tanjung Sari', -1090, 150, -0.14, 5, 6, 72, 54, 230),
    ('Griya Cemara', 1080, 490, 0.0, 7, 7, 58, 38, 230),
    ('Situ Asri', -640, 940, 0.16, 5, 5, 72, 54, 210),
    ('Mekar Jaya', 880, -740, 0.10, 5, 4, 74, 54, 190),
    ('Batu Kali', -830, -480, 0.08, 6, 5, 74, 54, 230),
    ('Pasir Wetan', 280, 900, -0.08, 6, 6, 72, 54, 230),
    ('Lumbung Padi', -960, 600, 0.10, 5, 5, 72, 54, 210),
]
KALI = [(12.0, [(-1500, -330), (-1330, -345), (-1050, -300), (-820, -230), (-660, -130), (-470, -84), (-300, -66), (-92, -62)]),
        (12.0, [(80, -62), (190, -58), (340, -66), (520, -110), (720, -200), (900, -260), (1180, -330), (1500, -350)]),
        (4.0, [(-820, -230), (-700, 180), (-640, 420), (-600, 760), (-700, 1010), (-760, 1200)]),
        (4.0, [(900, -260), (850, 90), (800, 480), (860, 900), (820, 1200)])]
REL = [(0, [(-1500, 1130), (-900, 1120), (-300, 1128), (120, 1112), (300, 1040), (430, 900), (560, 800), (760, 790), (1100, 850), (1500, 840)])]


def halus(t, n=6):
    """Lengkung Catmull-Rom lewat semua titik; ruas yang lurus tetap lurus."""
    p = [np.array(q, float) for q in t]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    o = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for k in range(n):
            u = k / n
            o.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    return [tuple(q) for q in o + [p[-2]]]


def danau():
    o = []
    for i in range(28):
        a = i / 28 * math.tau
        r = 1 + 0.16 * math.sin(2 * a + 0.6) + 0.09 * math.sin(3 * a + 2.1)
        o.append((-160 + 178 * r * math.cos(a), 872 + 112 * r * math.sin(a)))
    return Polygon(o)


air = [(l, LineString(halus(t))) for l, t in KALI]
rel = [(c, LineString(halus(t))) for c, t in REL]
kolam = [danau()]
basah = unary_union([g.buffer(l / 2 + 2.0) for l, g in air] + [k.buffer(4) for k in kolam])
relnya = unary_union([g.buffer(7) for _, g in rel])
jalan = [[k, nm, LineString(halus(t))] for k, nm, t in JALAN]
# Jalan Raya di sekitar kampung cerita harus lurus persis di z = 52
jalan[0][2] = LineString([(x, 52.0 if -521 < x < 471 else z) for x, z in jalan[0][2].coords])


def di(c, s, cx, cz, u, v):
    return (cx + c * u + s * v, cz - s * u + c * v)


# --- gang tiap desa: kisi yang digoyang, sebagian ruasnya hilang, tetap tersambung ke jalan besar
besar = unary_union([g.buffer(24) for _, _, g in jalan])
for nama, cx, cz, a, nx, nz, dx, dz, jari in DESA_:
    if nx == 0:
        continue
    c, s = math.cos(a), math.sin(a)
    kota = nama == 'Griya Cemara'
    goyang = 1.0 if kota else 8.0
    titik = {(i, j): di(c, s, cx, cz, (i - (nx - 1) / 2) * dx + R.uniform(-goyang, goyang), (j - (nz - 1) / 2) * dz + R.uniform(-goyang, goyang)) for i in range(nx) for j in range(nz)}
    ruas = [((i, j), (i + 1, j)) for i in range(nx - 1) for j in range(nz)] + [((i, j), (i, j + 1)) for i in range(nx) for j in range(nz - 1)]
    pakai = []
    for p, q in ruas:
        g = LineString([titik[p], titik[q]])
        if g.intersects(besar) or g.intersects(basah) or g.intersects(relnya) or g.distance(GANG) < 22:
            continue
        # baris (sejajar u) selalu ada, lajur penghubungnya jarang: rumahnya jadi berderet di gang panjang seperti kampung sungguhan
        if p[0] == q[0] and R.random() < (0.35 if kota else 0.45):
            continue
        if R.random() < 0.05:
            continue
        pakai.append((p, q))
    # satukan yang segaris jadi gang panjang
    nomor = 1
    for j in range(nz):
        lajur = []
        for i in range(nx - 1):
            if ((i, j), (i + 1, j)) in pakai:
                lajur = lajur or [titik[i, j]]
                lajur.append(titik[i + 1, j])
            if lajur and (((i, j), (i + 1, j)) not in pakai or i == nx - 2):
                jalan.append([KECIL, f'Gang {nama.split()[0]} {nomor}', LineString(lajur if kota else halus(lajur, 3))])
                nomor += 1
                lajur = []
    for p, q in pakai:
        if p[0] == q[0]:
            jalan.append([KECIL, '', LineString([titik[p], titik[q]])])


def sambung():
    """Tiap gugus gang yang belum tersambung ditarik satu ruas lurus ke jalan terdekat di luar gugusnya."""
    while True:
        gugus, sisa = [], list(range(len(jalan)))
        ph = STRtree([g for *_, g in jalan])
        while sisa:
            tumpuk, isi = [sisa[0]], {sisa[0]}
            while tumpuk:
                n = tumpuk.pop()
                for m in ph.query(jalan[n][2].buffer(0.05), 'intersects'):
                    if m not in isi:
                        isi.add(int(m))
                        tumpuk.append(int(m))
            gugus.append(isi)
            sisa = [n for n in sisa if n not in isi]
        gugus.sort(key=len)
        if len(gugus) == 1:
            return
        inti = max(gugus, key=lambda q: 0 in q)
        for isi in gugus:
            if isi is inti:
                continue
            luar = [jalan[n][2] for n in range(len(jalan)) if n not in isi]
            calon = []
            for n in isi:
                for p in (jalan[n][2].coords[0], jalan[n][2].coords[-1], *jalan[n][2].coords[1:-1:2]):
                    for g in luar:
                        q = g.interpolate(g.project(Point(p))).coords[0]
                        r = LineString([p, q])
                        calon.append((r.length + (400 if r.intersects(relnya) or r.intersects(kolam[0]) or r.distance(GANG) < 6 else 0) + (60 if r.intersects(basah) else 0), r))
            calon.sort(key=lambda v: v[0])
            jalan.append([KECIL, '', calon[0][1]])
            break


sambung()
# tiap desa punya beberapa pintu ke jalan besar, tidak cuma satu
for nama, cx, cz, a, nx, nz, dx, dz, jari in DESA_:
    if nx == 0:
        continue
    ujung = [(p, i) for i, (k, _, g) in enumerate(jalan) if k == KECIL for p in (g.coords[0], g.coords[-1]) if math.hypot(p[0] - cx, p[1] - cz) < jari * 1.2]
    utama = [g for k, _, g in jalan if k[0] in (1, 2)]
    calon = []
    for p, i in ujung:
        g = min(utama, key=lambda h: h.distance(Point(p)))
        r = LineString([p, g.interpolate(g.project(Point(p))).coords[0]])
        if 6 < r.length < 170 and not r.intersects(basah) and not r.intersects(relnya) and r.distance(GANG) > 8 and not any(h.crosses(r) for *_, h in jalan):
            calon.append((r.length, r))
    calon.sort(key=lambda v: v[0])
    ambil = []
    for _, r in calon:
        if len(ambil) < 5 and all(Point(r.coords[1]).distance(Point(q.coords[1])) > 90 for q in ambil):
            ambil.append(r)
            jalan.append([KECIL, '', r])

# --- simpul bersama di tiap pertemuan, lalu dipecah di sana
S = 4.0
kunci = lambda p: (round(p[0] * S) / S, round(p[1] * S) / S)
garis = [[k, nm, LineString([kunci(p) for p in g.simplify(0.3).coords])] for k, nm, g in jalan]
ph = STRtree([g for *_, g in garis])
sisip = [set() for _ in garis]
for i, (_, _, g) in enumerate(garis):
    for j in ph.query(g.buffer(0.6), 'intersects'):
        if j == i:
            continue
        h = garis[j][2]
        x = g.intersection(h)
        for q in getattr(x, 'geoms', [x]):
            if q.geom_type == 'Point' and not q.is_empty:
                sisip[i].add(kunci(q.coords[0]))
        for p in (h.coords[0], h.coords[-1]):
            if g.distance(Point(p)) < 0.6:
                sisip[i].add(p)
baru = []
hitung = {}
for (k, nm, g), t in zip(garis, sisip):
    s = sorted([(g.project(Point(p)), 1, p) for p in t] + [(g.project(Point(p)) if 0 < n < len(g.coords) - 1 else (0.0 if n == 0 else g.length), 0, p) for n, p in enumerate(g.coords)])
    o = []
    for d, _, p in s:
        if not o or p != o[-1]:
            if o and math.hypot(p[0] - o[-1][0], p[1] - o[-1][1]) < 0.4 and p not in t:
                continue
            o.append(p)
    if len(o) > 1:
        baru.append((k, nm, o))
        for p in set(o):
            hitung[p] = hitung.get(p, 0) + 1
isi_jalan = []
for k, nm, o in baru:
    awal = 0
    for i in range(1, len(o)):
        if i == len(o) - 1 or hitung[o[i]] > 1:
            g = LineString(o[awal:i + 1])
            awal = i
            for q in getattr(g.difference(GANG), 'geoms', [g.difference(GANG)]):
                if q.geom_type == 'LineString' and q.length > 1.0:
                    isi_jalan.append((k, nm, q))
jalannya = [g.buffer(k[1] / 2) for k, _, g in isi_jalan]
pj = STRtree(jalannya)

# --- tempat umum dan lapangan: dipesan dulu, rumah mengisi sisanya
rumah, bentuk, tempat, lapang = [], [], [], []


def kotak(x, z, w, d, s, m=0.0):
    c, n = math.cos(s), math.sin(s)
    return affine_transform(box(-w / 2 - m, -d / 2 - m, w / 2 + m, d / 2 + m), [c, n, -n, c, x, z])


def bebas(g, sela):
    if not BATAS.buffer(-20).contains(g) or g.intersects(GANG.buffer(3)) or g.intersects(basah) or g.intersects(relnya):
        return False
    b = g.buffer(sela)
    return not len(pj.query(b, 'intersects')) and not any(b.intersects(h) for h in bentuk[-4000:] if abs(h.centroid.x - g.centroid.x) < 70 and abs(h.centroid.y - g.centroid.y) < 70)


def di_tepi(nama_jalan, dekat, w, d, mundur, kelas=None):
    """Tempat kosong di tepi jalan itu yang paling dekat dengan titik `dekat`: (x, z, putaran), mukanya ke jalan."""
    calon = []
    for k, nm, g in isi_jalan:
        if (nama_jalan and nm != nama_jalan) or (kelas and k[0] not in kelas) or g.distance(Point(dekat)) > 260:
            continue
        L = g.length
        for n in range(int(L / 6) + 1):
            a, b = g.interpolate(max(0, n * 6 - 1)), g.interpolate(min(L, n * 6 + 1))
            u = np.array([b.x - a.x, b.y - a.y])
            if not u.any():
                continue
            u /= np.linalg.norm(u)
            for sisi in (1, -1):
                m = np.array([u[1], -u[0]]) * sisi
                p = np.array([(a.x + b.x) / 2, (a.y + b.y) / 2]) + m * (k[1] / 2 + mundur + d / 2)
                calon.append((math.hypot(p[0] - dekat[0], p[1] - dekat[1]), p[0], p[1], math.atan2(-m[0], -m[1])))
    for _, x, z, s in sorted(calon):
        if bebas(kotak(x, z, w, d, s), 1.2):
            return x, z, s
    return None


UMUM = [
    ('pasar', 'Pasar Kota Lama', 'Jalan Raya', (560, 60), 40, 26, 5), ('balai', 'Kantor Kecamatan', 'Jalan Raya', (760, -20), 15, 13, 9), ('stasiun', 'Stasiun Kampung 27', 'Jalan Stasiun', (505, 740), 36, 11, 7),
    ('puskesmas', 'Puskesmas Kota Lama', 'Jalan Stasiun', (480, 230), 20, 11, 9), ('sekolah', 'SMP 1 Kota Lama', 'Jalan Pelajar', (650, 330), 44, 30, 5), ('sekolah', 'SMA 1 Kampung 27', 'Jalan Pelajar', (1000, 240), 50, 32, 5),
    ('sekolah', 'SDN Cempaka', 'Jalan Lingkar Selatan', (-360, 690), 34, 24, 5), ('sekolah', 'SDN Sukasari', 'Jalan Kali Bening', (-520, -330), 34, 24, 5), ('sekolah', 'SDN Batu Kali', 'Jalan Kebun Jati', (-1000, -640), 34, 24, 5),
    ('sekolah', 'SDN Lumbung Padi', 'Jalan Lumbung', (-1100, 380), 34, 24, 5), ('sekolah', 'SDN Mekar Jaya', 'Jalan Lingkar Utara', (700, -620), 34, 24, 5), ('musholla', 'Masjid Raya Kota Lama', 'Jalan Raya', (420, 52), 20, 18, 6),
    ('musholla', 'Musholla An-Nur', None, (-330, 250), 9, 8, 3), ('musholla', 'Musholla Al-Hikmah', None, (215, 345), 9, 8, 3), ('musholla', 'Masjid Sukasari', None, (-300, -330), 14, 13, 4), ('musholla', 'Musholla Ar-Rahman', None, (60, -360), 9, 8, 3),
    ('musholla', 'Masjid Rawa Indah', None, (620, -330), 14, 13, 4), ('musholla', 'Musholla Nurul Huda', None, (-1090, 150), 9, 8, 3), ('musholla', 'Masjid Griya Cemara', None, (1080, 490), 14, 13, 4),
    ('musholla', 'Musholla Al-Falah', None, (-640, 940), 9, 8, 3), ('musholla', 'Musholla As-Salam', None, (-830, -480), 9, 8, 3), ('musholla', 'Musholla At-Taqwa', None, (280, 900), 9, 8, 3), ('musholla', 'Musholla Al-Amin', None, (-960, 600), 9, 8, 3),
    ('balai', 'Balai Desa Cempaka', 'Jalan Raya', (-330, 52), 13, 11, 8), ('balai', 'Balai Desa Karang Anyar', None, (230, 250), 13, 11, 5), ('balai', 'Balai Desa Rawa Indah', None, (620, -260), 13, 11, 5), ('balai', 'Balai Desa Batu Kali', None, (-830, -400), 13, 11, 5),
    ('balai', 'Balai Desa Lumbung Padi', 'Jalan Lumbung', (-960, 330), 13, 11, 7), ('puskesmas', 'Puskesmas Batu Kali', 'Jalan Kebun Jati', (-760, -700), 18, 10, 8), ('pasar', 'Pasar Lumbung', 'Jalan Lumbung', (-1200, 620), 30, 20, 5),
]
for jenis, nama, jl, dekat, w, d, mundur in UMUM:
    q = di_tepi(jl, dekat, w, d, mundur, (2, 3))if jl is None else di_tepi(jl, dekat, w, d, mundur)
    if q is None:
        print('tidak dapat tempat:', nama)
        continue
    x, z, s = q
    rumah.append((x, z, w, d, s))
    bentuk.append(kotak(x, z, w, d, s))
    halaman = 9 if jenis in ('sekolah', 'puskesmas') and min(w, d) < 17 else 3
    bentuk.append(kotak(x + math.sin(s) * (d / 2 + halaman / 2), z + math.cos(s) * (d / 2 + halaman / 2), w, halaman, s))
    tempat.append([jenis, nama, round(x, 1), round(z, 1)])
for nama, cx, cz, a, nx, *_ in DESA_:
    if nx == 0:
        continue
    q = di_tepi(None, (cx + 60, cz + 20), 28, 18, 2.5, (2, 3))
    if q is None:
        print('tidak ada lapangan di', nama)
        continue
    bentuk.append(kotak(q[0], q[1], 30, 20, q[2]))
    tempat.append(['lapangan', f'Lapangan {nama}', round(q[0], 1), round(q[1], 1)])
    lapang.append([round(q[0], 2), round(q[1], 2), round(q[2], 4)])

# --- rumah berderet di kedua sisi jalan desa, ruko di kota
UKURAN = [(5.4, 5.6), (6.8, 6.4), (8.4, 7.2), (6.6, 9.4), (10.4, 8.6), (7.0, 8.0)]
pusat = [(cx, cz, jari) for _, cx, cz, _, _, _, _, _, jari in DESA_]
ph_b = None
sel = {}


def catat(g):
    x0, z0, x1, z1 = g.bounds
    for i in range(int(x0 // 40), int(x1 // 40) + 1):
        for j in range(int(z0 // 40), int(z1 // 40) + 1):
            sel.setdefault((i, j), []).append(g)


def lowong(g, sela):
    x0, z0, x1, z1 = g.bounds
    if not BATAS.buffer(-12).contains(g) or g.distance(GANG) < 4 or g.intersects(basah) or g.intersects(relnya):
        return False
    if len(pj.query(g.buffer(1.0), 'intersects')):
        return False
    return not any(h.distance(g) < sela for i in range(int((x0 - 3) // 40), int((x1 + 3) // 40) + 1) for j in range(int((z0 - 3) // 40), int((z1 + 3) // 40) + 1) for h in sel.get((i, j), []))


for g in bentuk:
    catat(g)
for k, nm, g in sorted(isi_jalan, key=lambda q: q[0][0]):
    if k[0] == 4:
        continue
    L = g.length
    for sisi in (1, -1):
        s0 = R.uniform(2, 8)
        while s0 < L - 2:
            a, b = g.interpolate(max(0, s0 - 1)), g.interpolate(min(L, s0 + 1))
            dekat = min(math.hypot(a.x - cx, a.y - cz) / jari for cx, cz, jari in pusat)
            kota = math.hypot(a.x - 640, a.y - 130) < 260
            cemara = math.hypot(a.x - 1080, a.y - 490) < 215
            peluang = (0.93 if dekat < 0.8 else 0.72 if dekat < 1.05 else 0.10) if k[0] == 3 else (0.95 if kota else 0.80 if dekat < 1.0 else 0.30 if dekat < 1.5 else 0.10)
            if R.random() > peluang:
                s0 += R.uniform(8, 14)
                continue
            u = np.array([b.x - a.x, b.y - a.y])
            u /= max(np.linalg.norm(u), 1e-6)
            m = np.array([u[1], -u[0]]) * sisi
            if kota and k[0] <= 2:
                w, d, mundur, sela = R.choice([5.0, 5.4, 6.0, 9.0]), R.choice([10.0, 12.0, 9.0]), 2.6, 0.25
            elif cemara and k[0] == 3:
                w, d, mundur, sela = 7.6, 9.0, 3.2, 1.2
            elif R.random() < 0.10:
                w, d, mundur, sela = R.uniform(3.0, 3.6), R.uniform(2.8, 3.4), 1.6, 0.8
            else:
                w, d = R.choice(UKURAN)
                w, d, mundur, sela = w * R.uniform(0.94, 1.08), d * R.uniform(0.94, 1.08), R.uniform(2.4, 5.6), 1.0
            p = np.array([(a.x + b.x) / 2, (a.y + b.y) / 2]) + m * (k[1] / 2 + mundur + d / 2) + u * w / 2
            s = math.atan2(-m[0], -m[1]) + (0 if cemara or kota else R.uniform(-0.04, 0.04))
            q = kotak(p[0], p[1], w, d, s)
            if lowong(q, sela):
                rumah.append((p[0], p[1], w, d, s))
                catat(q)
                s0 += w + (R.uniform(0.3, 0.6) if kota and k[0] <= 2 else 2.4 if cemara else R.uniform(1.6, 6.5))
            else:
                s0 += 3.0

# --- petak 16 meter: 0 sawah, 1 pekarangan
P = 16.0
x0, z0, x1, z1 = BATAS.bounds
gx, gz = int((x1 - x0) / P) + 1, int((z1 - z0) / P) + 1
petak = np.zeros((gz, gx), np.uint8)
for x, z, w, d, _ in [*rumah, *[(q[0], q[1], 28, 18, 0) for q in lapang]]:
    i, j, n = int((x - x0) / P), int((z - z0) / P), 1 + int(max(w, d) > 25)
    petak[max(0, j - n):j + n + 1, max(0, i - n):i + n + 1] = 1
for q in kolam:
    x0_, z0_, x1_, z1_ = q.buffer(22).bounds
    petak[int((z0_ - z0) / P):int((z1_ - z0) / P) + 1, int((x0_ - x0) / P):int((x1_ - x0) / P) + 1] = 1

# --- tulis, bentuknya sama dengan bikin_paket.py
bulat = lambda v: max(-32768, min(32767, int(round(v * S))))


def tulis(isi):
    b = bytearray()
    for kepala, g in isi:
        t = list(g.coords)
        b += kepala + struct.pack('<H', len(t))
        for x, z, *_ in t:
            b += struct.pack('<hh', bulat(x), bulat(z))
    return bytes(b)


SEL = 64.0
kol = lambda r: (math.floor(r[0] / SEL), math.floor(r[1] / SEL))
rumah.sort(key=lambda r: kol(r)[::-1])
si0, sj0, si1, sj1 = (math.floor(v / SEL) for v in (x0, z0, x1, z1))
banyak = np.zeros((sj1 - sj0 + 1, si1 - si0 + 1), np.uint16)
for r in rumah:
    i, j = kol(r)
    banyak[j - sj0, i - si0] += 1
nama_jalan = [''] + sorted({nm for _, nm, _ in isi_jalan if nm})
bagian = [b''.join(struct.pack('<hhHHB', bulat(x), bulat(z), bulat(w), bulat(d), int(s % math.tau / math.tau * 256) % 256) for x, z, w, d, s in rumah),
          tulis([(struct.pack('<BBH', k[0], int(k[1] * 10), nama_jalan.index(nm)), g) for k, nm, g in isi_jalan]), tulis([(struct.pack('<H', int(l * 10)), g) for l, g in air]),
          tulis([(struct.pack('<H', c), g) for c, g in rel]), tulis([(b'', g.exterior) for g in kolam]), petak.tobytes(), banyak.tobytes()]
kepala = {'versi': 1, 'nama': 'Kampung 27', 'kabupaten': 'Peta bawaan', 'data': '', 'hak': '', 'batas': [x0, z0, x1, z1], 'sudut': [[x0, z0], [x0, z1], [x1, z1], [x1, z0]], 'utara': [0, -1],
          'jalan': nama_jalan, 'tempat': tempat, 'desa': [[n, x, z] for n, x, z, *_ in DESA_], 'lapang': lapang, 'petak': [P, x0, z0, gx, gz], 'sel': [SEL, si0, sj0, si1 - si0 + 1, sj1 - sj0 + 1],
          'jumlah': [len(rumah), len(isi_jalan), len(air), len(rel), len(kolam)], 'bagian': [len(q) for q in bagian]}
j = json.dumps(kepala, ensure_ascii=False, separators=(',', ':')).encode()
mentah = struct.pack('<I', len(j)) + j + b''.join(bagian)
open(KELUAR, 'wb').write(b'F27D' + struct.pack('<I', len(mentah)) + zlib.compress(mentah, 9))
print(f'{len(rumah)} rumah, {len(isi_jalan)} ruas jalan ({sum(g.length for *_, g in isi_jalan) / 1000:.1f} km), {len(tempat)} tempat')
