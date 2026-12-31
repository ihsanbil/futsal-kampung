#!/usr/bin/env python3
"""Rumah yang menutup badan jalan digeser, dipotong, atau dibuang, langsung di dalam paket .f27 yang sudah jadi.

Pakai: python minggir.py paket.f27 [paket.f27 ...]

Garis jalan dan denah rumah datang dari sumber berbeda, jadi sering meleset beberapa meter. bikin_paket.py hanya menjauhkan rumah
dari satu jalan terdekat; di sini semua jalan di sekitarnya dihitung, termasuk yang lewat samping dan belakang rumah.
Urutannya: digeser sedikit, dipotong sedikit, digeser lebih jauh, dipotong lebih banyak, lalu dibuang.
"""
import json, math, struct, sys, zlib
import numpy as np
from shapely import STRtree, box, prepare
from shapely.affinity import affine_transform
from shapely.geometry import LineString, Point
from shapely.ops import unary_union

S, PER = 0.25, 9
SELA = {4: 0.25, 5: 0.25}      # jarak tembok ke tepi jalan; jalan setapak boleh mepet
ARAH = [(math.cos(a), math.sin(a)) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)]


def kotak(x, z, w, d, s, masuk=0.0):
    c, n = math.cos(s), math.sin(s)      # sumbu lebar (cos, -sin), sumbu muka (sin, cos)
    return affine_transform(box(-w / 2 + masuk, -d / 2 + masuk, w / 2 - masuk, d / 2 - masuk), [c, n, -n, c, x, z])


def garis(b, o, n, kepala):
    isi = []
    for _ in range(n):
        k = b[o:o + kepala]
        m, = struct.unpack_from('<H', b, o + kepala)
        t = np.frombuffer(b, '<i2', m * 2, o + kepala + 2).reshape(-1, 2) * S
        isi.append((k, t))
        o += kepala + 2 + m * 4
    return isi


def di_batas(x, z):
    """Lebih jauh dari 8 km simpanan 16 bit tidak muat: titiknya menumpuk di garis tepi."""
    return max(x, z) >= 32767 or min(x, z) <= -32768


def pangkas(b, n, kepala):
    """Ruas yang menumpuk di garis tepi dibuang, sisanya utuh. Hasilnya [bita, banyaknya]."""
    isi, banyak, o = bytearray(), 0, 0
    for _ in range(n):
        k = b[o:o + kepala]
        m, = struct.unpack_from('<H', b, o + kepala)
        t = np.frombuffer(b, '<i2', m * 2, o + kepala + 2).reshape(-1, 2)
        o += kepala + 2 + m * 4
        lajur = []
        for p in [*t, None]:
            if p is None or di_batas(int(p[0]), int(p[1])):
                if len(lajur) > 1:
                    isi += k + struct.pack('<H', len(lajur)) + np.array(lajur, '<i2').tobytes()
                    banyak += 1
                lajur = []
            else:
                lajur.append(p)
    return bytes(isi), banyak


def rapikan(berkas):
    b = open(berkas, 'rb').read()
    assert b[:4] == b'F27D', berkas
    m = zlib.decompress(b[8:])
    pj, = struct.unpack_from('<I', m, 0)
    j = json.loads(m[4:4 + pj])
    bagian, o = [], 4 + pj
    for n in j['bagian']:
        bagian.append(m[o:o + n])
        o += n
    r = np.frombuffer(bagian[0], np.dtype([('x', '<i2'), ('z', '<i2'), ('w', '<u2'), ('d', '<u2'), ('s', 'u1')]))
    bagian[1], j['jumlah'][1] = pangkas(bagian[1], j['jumlah'][1], 4)
    bagian[2], j['jumlah'][2] = pangkas(bagian[2], j['jumlah'][2], 2)
    rumah = [[q['x'] * S, q['z'] * S, q['w'] * S, q['d'] * S, q['s'] * math.tau / 256] for q in r]
    jalan = []
    for k, t in garis(bagian[1], 0, j['jumlah'][1], 4):
        if k[0] <= 5 and len(t) > 1:
            jalan.append(LineString(t).buffer(k[1] * 0.05 + SELA.get(k[0], 0.5), cap_style='round', quad_segs=3))
    pj_ = STRtree(jalan)
    bentuk = [kotak(*q) for q in rumah]
    prh = STRtree(bentuk)
    kena = sorted(set(pj_.query(bentuk, 'intersects')[0].tolist()))
    hitung = {'geser': 0, 'potong': 0, 'buang': 0}
    baru, buang = {}, {i for i, q in enumerate(r) if di_batas(int(q['x']), int(q['z']))}
    hitung['buang'] += len(buang)

    def lapang(g, i):
        """Tidak menindih rumah lain lebih dari yang sudah terjadi sebelumnya."""
        for n in prh.query(g, 'intersects'):
            if n == i or n in buang:
                continue
            h = kotak(*baru[n], 0.1) if n in baru else bentuk[n]
            if g.intersection(h).area > max(0.4, bentuk[i].intersection(bentuk[n]).area + 0.3):
                return False
        return True

    for i in kena:
        if i in buang:
            continue
        x, z, w, d, s = rumah[i]
        dekat = [jalan[n] for n in pj_.query(bentuk[i].buffer(7), 'intersects')]
        B = unary_union(dekat)
        prepare(B)
        if B.intersection(bentuk[i]).area < 0.05:
            continue
        jawab = None

        def geser(jauh0, jauh1):
            for n in range(int(jauh0 / S), int(jauh1 / S) + 1):
                for a in ARAH:
                    q = [x + a[0] * n * S, z + a[1] * n * S, w, d, s]
                    g = kotak(*q, 0.06)
                    if not B.intersects(g) and lapang(g, i):
                        return q
            return None

        def potong(sisa):
            c, sn = math.cos(s), math.sin(s)
            pilih, luas = None, 0.0
            lw, ld = max(3.0, w * sisa), max(3.0, d * sisa)
            for kiri in np.arange(0, max(w - lw, 0) + 0.01, max(S, w / 24)):
                for kanan in np.arange(0, max(w - lw - kiri, 0) + 0.01, max(S, w / 24)):
                    for muka in np.arange(0, max(d - ld, 0) + 0.01, max(S, d / 24)):
                        for blk in np.arange(0, max(d - ld - muka, 0) + 0.01, max(S, d / 24)):
                            w1, d1 = w - kiri - kanan, d - muka - blk
                            if w1 * d1 <= luas or w1 / d1 > 6 or d1 / w1 > 6:
                                continue
                            u, v = (kiri - kanan) / 2, (blk - muka) / 2
                            q = [x + c * u + sn * v, z - sn * u + c * v, w1, d1, s]
                            if not B.intersects(kotak(*q, 0.06)):
                                pilih, luas = q, w1 * d1
            return pilih

        for cara, f in (('geser', lambda: geser(S, 2.0)), ('potong', lambda: potong(0.72)), ('geser', lambda: geser(2.0, 5.0)), ('potong', lambda: potong(0.45))):
            jawab = f()
            if jawab:
                hitung[cara] += 1
                break
        if jawab:
            baru[i] = jawab
        else:
            buang.add(i)
            hitung['buang'] += 1

    # urutan dan selnya tetap: rumah yang tergeser melewati batas sel tetap dicatat di sel asalnya
    banyak = np.frombuffer(bagian[6], '<u2').copy()
    awal = np.concatenate([[0], np.cumsum(banyak.astype(int))])
    sel = np.searchsorted(awal, np.arange(len(rumah)), 'right') - 1
    isi = bytearray()
    for i, q in enumerate(rumah):
        if i in buang:
            banyak[sel[i]] -= 1
            continue
        if i in baru:
            x, z, w, d, _ = baru[i]
            isi += struct.pack('<hhHHB', *(max(-32768, min(32767, round(v / S))) for v in (x, z)), int(w / S + 0.01), int(d / S + 0.01), int(r[i]['s']))
        else:
            isi += r[i].tobytes()
    bagian[0], bagian[6] = bytes(isi), banyak.tobytes()
    j['jumlah'][0] = len(isi) // PER
    j['bagian'] = [len(q) for q in bagian]
    j['rapi'] = 1
    kepala = json.dumps(j, ensure_ascii=False, separators=(',', ':')).encode()
    mentah = struct.pack('<I', len(kepala)) + kepala + b''.join(bagian)
    open(berkas, 'wb').write(b'F27D' + struct.pack('<I', len(mentah)) + zlib.compress(mentah, 9))
    print(berkas.split('/')[-1], j['nama'], len(rumah), 'rumah;', ', '.join(f'{k} {v}' for k, v in hitung.items()), flush=True)


if __name__ == '__main__':
    for f in sys.argv[1:]:
        rapikan(f)
