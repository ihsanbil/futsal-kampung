#!/usr/bin/env python3
"""Mengubah model Asia 3D Assets (Pandhu Wibowo, CC BY 4.0, github.com/PandhuWibowo/asia-3d-assets) ke bentuk yang ringan.

  aset_asia.py kendaraan REPO KELUAR        kendaraan jadi .gltf: semua bahan polos digabung ke satu papan warna, sisanya
                                            tinggal bahan yang memang bergambar (cat bodi, pelat nomor)
  aset_asia.py bangunan REPO berkas.bin     bangunan jadi cetakan untuk scripts/bentuk_daerah.gd: titik, arah, nomor bahan
                                            shader bangunan, dan warnanya, sehingga satu petak kota tetap satu gambar
  aset_asia.py lihat REPO kategori/nama     daftar bahan sebuah model
"""
import json, os, struct, sys, zlib, io
import numpy as np
from PIL import Image

JENIS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
LEBAR = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

class Glb:
    def __init__(s, berkas):
        b = open(berkas, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; s.j = json.loads(b[20:20 + n]); s.b = b[28 + n:]; s._rata = {}
    def larik(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; t = JENIS[a['componentType']]; w = LEBAR[a['type']]
        o = v.get('byteOffset', 0) + a.get('byteOffset', 0); L = v.get('byteStride', 0)
        if L and L != w * t().itemsize:
            r = np.frombuffer(s.b, np.uint8, L * (a['count'] - 1) + w * t().itemsize, o); x = np.stack([r[k * L:k * L + w * t().itemsize] for k in range(a['count'])]); x = np.frombuffer(x.tobytes(), t)
        else: x = np.frombuffer(s.b, t, a['count'] * w, o)
        x = x.reshape(-1, w) if w > 1 else x
        return x.astype(np.float32) / np.iinfo(t).max if a.get('normalized') else x
    def gambar(s, tekstur):
        i = s.j['images'][s.j['textures'][tekstur]['source']]; v = s.j['bufferViews'][i['bufferView']]; o = v.get('byteOffset', 0); return i['name'], i['mimeType'], s.b[o:o + v['byteLength']]
    def bahan(s, i):
        """[nama, warna linear, kasar, logam, nomor gambar warna atau None]"""
        m = s.j['materials'][i]; p = m.get('pbrMetallicRoughness', {}); w = np.array(p.get('baseColorFactor', [1, 1, 1, 1])[:3], float); t = p.get('baseColorTexture')
        return m['name'], w, p.get('roughnessFactor', 1.0), p.get('metallicFactor', 1.0), None if t is None else t['index']
    def warna(s, i):
        """Warna rata-rata satu bahan, dalam linear."""
        n, w, _, _, t = s.bahan(i)
        if t is None: return w
        if t not in s._rata:
            g = np.asarray(Image.open(io.BytesIO(s.gambar(t)[2])).convert('RGB'), float) / 255; s._rata[t] = np.where(g <= 0.04045, g / 12.92, ((g + 0.055) / 1.055) ** 2.4).mean((0, 1))
        return w * s._rata[t]
    def bagian(s):
        """(nama simpul, letaknya, [(titik, arah, uv, segitiga, bahan)])"""
        for n in s.j['nodes']:
            if 'mesh' not in n: continue
            isi = []
            for p in s.j['meshes'][n['mesh']]['primitives']:
                a = p['attributes']; v = s.larik(a['POSITION']); uv = s.larik(a['TEXCOORD_0']) if 'TEXCOORD_0' in a else np.zeros((len(v), 2), np.float32)
                isi.append((v, s.larik(a['NORMAL']), uv, s.larik(p['indices']).astype(np.uint32).reshape(-1, 3), p['material']))
            yield n['name'], np.array(n.get('translation', [0, 0, 0]), np.float32), isi

def gabung(g, peta):
    """Simpul bertingkat dan berputar diratakan, lalu digabung menurut GABUNG. Putaran simpul porosnya dibuang."""
    induk = {a: i for i, n in enumerate(g.j['nodes']) for a in n.get('children', [])}; no = {n['name']: i for i, n in enumerate(g.j['nodes'])}; isi = {n: x for n, _, x in g.bagian()}
    def dunia(i):
        n = g.j['nodes'][i]; x, y, z, w = n.get('rotation', [0, 0, 0, 1]); M = np.eye(4)
        M[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        M[:3, 3] = n.get('translation', [0, 0, 0]); return dunia(induk[i]) @ M if i in induk else M
    for baru, (poros, dari) in peta.items():
        o = np.zeros(3) if poros is None else dunia(no[poros])[:3, 3]; q = []
        for n in dari:
            M = dunia(no[n])
            for v, nr, uv, t, m in (bulatkan(n, isi[n], g) if n in BULAT else isi[n]): q.append(((v @ M[:3, :3].T + M[:3, 3] - o).astype(np.float32), (nr @ M[:3, :3].T).astype(np.float32), uv, t, m))
        yield baru, o.astype(np.float32), q

class Gltf:
    def __init__(s, nama): s.nama = nama; s.b = bytearray(); s.j = {'asset': {'version': '2.0', 'copyright': 'Asia 3D Assets, Pandhu Wibowo, CC BY 4.0'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'materials': [], 'textures': [], 'images': [], 'accessors': [], 'bufferViews': []}
    def taruh(s, x, target):
        while len(s.b) % 4: s.b.append(0)
        s.j['bufferViews'].append({'buffer': 0, 'byteOffset': len(s.b), 'byteLength': x.nbytes, 'target': target}); s.b += x.tobytes()
        a = {'bufferView': len(s.j['bufferViews']) - 1, 'componentType': {np.float32: 5126, np.uint32: 5125, np.uint16: 5123}[x.dtype.type], 'count': len(x), 'type': {1: 'SCALAR', 2: 'VEC2', 3: 'VEC3'}[1 if x.ndim == 1 else x.shape[1]]}
        if target == 34962 and x.shape[1] == 3: a['min'] = x.min(0).tolist(); a['max'] = x.max(0).tolist()
        s.j['accessors'].append(a); return len(s.j['accessors']) - 1
    def gambar(s, berkas): s.j['images'].append({'uri': berkas}); s.j['textures'].append({'source': len(s.j['images']) - 1}); return len(s.j['textures']) - 1
    def tulis(s, map_):
        s.j['buffers'] = [{'uri': s.nama + '.bin', 'byteLength': len(s.b)}]; open(f'{map_}/{s.nama}.bin', 'wb').write(s.b); json.dump(s.j, open(f'{map_}/{s.nama}.gltf', 'w'), separators=(',', ':'))

def srgb(w): w = np.clip(w, 0, 1); return np.where(w <= 0.0031308, w * 12.92, 1.055 * w ** (1 / 2.4) - 0.055)

# nama keluaran, sumber, putar gambar bodinya (derajat rona, atau None)
KENDARAAN = [('angkot', 'vehicles/angkot/angkot', None), ('angkot_b', 'vehicles/angkot/angkot', 22), ('pikap', 'vehicles/pickup_truck/pickup_truck', None), ('bebek', 'vehicles/underbone_motorcycle/underbone_motorcycle_lod1', None),
             ('skuter_besar', 'vehicles/maxi_scooter_sport/maxi_scooter_sport_lod1', None), ('skuter_mewah', 'vehicles/maxi_scooter_elegant/maxi_scooter_elegant_lod1', None),
             ('gunung', 'vehicles/downhill_bike/downhill_bike_lod2', None),
             ('mobil', 'vehicles/luxury_mpv/luxury_mpv_lod2', None), ('bus', 'vehicles/intercity_bus/intercity_bus_lod1', None), ('becak', 'vehicles/becak/becak', None), ('gerobak', 'vehicles/bakso_cart/bakso_cart_lod1', None), ('helm', 'gear/ojol_helmet/ojol_helmet_lod1', None), ('tas_antar', 'gear/delivery_bag/delivery_bag_lod1', None)]
# bagian yang bergerak bersama jadi satu simpul: {nama: {simpul baru: (poros, [simpul asal])}}
GABUNG = {'gunung': {'bodywork': (None, ['frame', 'link', 'shock', 'swingarm', 'chain']), 'steering': ('steering', ['steering', 'lowers']), 'wheel_front': ('wheel_front', ['wheel_front', 'rim_front', 'tyre_front']),
                     'wheel_rear': ('wheel_rear', ['wheel_rear', 'rim_rear', 'tyre_rear']), 'cranks': ('cranks', ['cranks']), 'pedal': ('pedal_left', ['pedal_left'])},}
# ban dan pelek yang aslinya bersegi 8 dibuat bulat: {bagian: (jari-jari tengah, setengah tinggi, setengah lebar)}
BULAT = {'tyre_front': (0.322, 0.0245, 0.030), 'tyre_rear': (0.322, 0.0245, 0.030), 'rim_front': (0.287, 0.0125, 0.0175), 'rim_rear': (0.287, 0.0125, 0.0175)}
def bulatkan(nama, isi, g):
    """Badan ban atau pelek (potongan yang besar) diganti cincin 44 segi; kembangan dan pentilnya tetap dari modelnya."""
    R, tr, tx = BULAT[nama]; keluar = []; badan = None
    for v, nr, uv, t, m in isi:
        nm = g.bahan(m)[0]
        if nm in ('rim_label', 'tyre_print'): continue
        _, satu = np.unique(np.round(v, 5), axis=0, return_inverse=True); ku = np.arange(satu.max() + 1)
        while True:      # potongan yang bersambung
            k = ku[satu[t]]; kecil = k.min(1); baru = ku.copy()
            for i in range(3): np.minimum.at(baru, satu[t[:, i]], kecil)
            baru = baru[baru]
            if (baru == ku).all(): break
            ku = baru
        k = ku[satu[t[:, 0]]]; besar = [c for c in np.unique(k) if np.ptp(v[t[k == c].ravel()], axis=0).max() > 0.4]
        if besar: badan = m
        t = t[~np.isin(k, besar)]
        if len(t): keluar.append((v, nr, uv, t, m))
    N = 44; P = 10 if 'tyre' in nama else 8; a = np.linspace(0, 2 * np.pi, N, endpoint=False); b = np.linspace(0, 2 * np.pi, P, endpoint=False) + np.pi / P
    e = 0.55 if 'rim' in nama else 1.0; cb, sb = [np.sign(x) * np.abs(x) ** e for x in (np.cos(b), np.sin(b))]
    A, r, x = np.repeat(a, P), np.tile(R + tr * cb, N), np.tile(tx * sb, N); v = np.stack([x, r * np.sin(A), r * np.cos(A)], 1)
    nr = np.stack([np.tile(np.sin(b) / tx, N), np.tile(np.cos(b) / tr, N) * np.sin(A), np.tile(np.cos(b) / tr, N) * np.cos(A)], 1); nr /= np.linalg.norm(nr, axis=1)[:, None]
    i, j = np.meshgrid(np.arange(N), np.arange(P), indexing='ij'); q = [((i + da) % N) * P + (j + db) % P for da, db in ((0, 0), (1, 0), (1, 1), (0, 1))]
    t = np.concatenate([np.stack([q[0], q[1], q[2]], -1).reshape(-1, 3), np.stack([q[0], q[2], q[3]], -1).reshape(-1, 3)])
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); balik = (f * nr[t[:, 0]]).sum(1) < 0; t[balik] = t[balik][:, ::-1]
    return keluar + [(v.astype(np.float32), nr.astype(np.float32), np.zeros((len(v), 2), np.float32), t.astype(np.uint32), badan)]

LABEL_KECIL = ('caliper_label', 'crank_label', 'derailleur_label', 'lever_label', 'shifter_label', 'shock_label', 'stanchion_label')      # terlalu kecil untuk terbaca: jadi warna polos
TANPA_KABIN = ('mobil', 'bus')      # kacanya gelap, isinya tidak pernah terlihat
# cat lain untuk model yang sama: papan warna kedua, (nama keluaran, dari, {bahan: warna})
CAT_LAIN = [('skuter_besar_hitam', 'skuter_besar', {'paint': '15171a', 'orange': 'c9a227'}), ('skuter_besar_merah', 'skuter_besar', {'paint': '9c1418'}), ('skuter_besar_hijau', 'skuter_besar', {'paint': '1f6b4a'}),
            ('skuter_mewah_biru', 'skuter_mewah', {'paint': '20344f'}), ('skuter_mewah_marun', 'skuter_mewah', {'paint': '5a1a22'}),
            ('mobil_taksi', 'mobil', {'paint': 'e3a51c'}), ('mobil_hitam', 'mobil', {'paint': '16181b'}), ('mobil_perak', 'mobil', {'paint': '9ea4a8'}), ('mobil_merah', 'mobil', {'paint': '7a1318'}),
            ('helm', 'helm', {'paint': '9c1f24'}), ('helm_hitam', 'helm', {'paint': '17181b'}), ('helm_putih', 'helm', {'paint': 'dcdad2', 'reflective': '3a3d42'}), ('helm_biru', 'helm', {'paint': '23538f'}), ('helm_ojol', 'helm', {'paint': '0f7f86', 'reflective': 'f0c02a'}),
            ('tas_antar', 'tas_antar', {'fabric_colored': '0f7f86', 'reflective': 'f0c02a'}), ('bebek_hitam', 'bebek', {'paint': '1a1c1f', 'paint2': '8d1a1e'}), ('bebek_biru', 'bebek', {'paint': '1d4f91'}), ('angkot_b', 'angkot_b', {'bus_roof': 'e8e4da'}), ('bebek_perak', 'bebek', {'paint': 'a9aeb2'})]
def kendaraan(repo, keluar):
    os.makedirs(keluar, exist_ok=True)
    for nama, asal, rona in KENDARAAN:
        g = Glb(f'{repo}/assets/{asal}.glb'); o = Gltf(nama); polos = []; bergambar = {}; papan = None
        bagian = list(g.bagian()) if nama not in GABUNG else gabung(g, GABUNG[nama])
        if nama == 'helm': bagian = [('helm', np.zeros(3, np.float32), [(v + l, *sisa) for _, l, isi in bagian for v, *sisa in isi])]
        for n, letak, isi in bagian:
            if n == 'cabin' and nama in TANPA_KABIN: continue
            kumpul = {}
            for v, nr, uv, t, m in isi:
                b = g.bahan(m); nm = b[0]
                if nm == 'glass_clear': kunci = 'bening'
                elif b[4] is None or nm in LABEL_KECIL:
                    if m not in polos: polos.append(m)
                    k = polos.index(m); uv = np.tile(np.float32([(k % 8 + 0.5) / 8, (k // 8 + 0.5) / 8]), (len(v), 1)); kunci = 'papan'
                else: kunci = m
                kumpul.setdefault(kunci, []).append((v, nr, uv, t))
            prim = []
            for kunci, L in kumpul.items():
                if kunci == 'papan':
                    if papan is None: papan = len(o.j['materials']); o.j['materials'].append({'name': 'papan'})
                    mat = papan
                elif kunci == 'bening':
                    mat = len(o.j['materials']); o.j['materials'].append({'name': 'bening', 'alphaMode': 'BLEND', 'pbrMetallicRoughness': {'baseColorFactor': [0.75, 0.82, 0.88, 0.16], 'roughnessFactor': 0.05, 'metallicFactor': 0.0}})
                else:
                    if kunci not in bergambar:
                        nm, w, ks, lg, tx = g.bahan(kunci); im = Image.open(io.BytesIO(g.gambar(tx)[2])).convert('RGB'); im.thumbnail((1024, 1024)); gb = g.gambar(tx)[0]
                        if 'livery' in nm or 'sign' in nm: gb = nama + '_' + gb      # tiap kendaraan punya gambar bodi sendiri
                        if rona is not None and 'livery' in nm:      # hijau jadi warna baru, kuning jadi putih, tulisan tetap
                            h = np.asarray(im.convert('HSV')).astype(int).copy(); hijau = (h[..., 0] > 60) & (h[..., 0] < 160) & (h[..., 1] > 70); kuning = (h[..., 0] > 20) & (h[..., 0] <= 60) & (h[..., 1] > 70)
                            h[..., 0][hijau] = int(rona * 255 / 360); h[..., 1][hijau] = 215; h[..., 2][hijau] = np.clip(h[..., 2][hijau] * 1.75, 0, 235); h[..., 1][kuning] = 14; im = Image.fromarray(h.astype(np.uint8), 'HSV').convert('RGB')
                        im.save(f'{keluar}/k_{gb}.jpg', quality=90); bergambar[kunci] = len(o.j['materials'])
                        o.j['materials'].append({'name': nm, 'pbrMetallicRoughness': {'baseColorFactor': [*map(float, w), 1.0], 'baseColorTexture': {'index': o.gambar(f'k_{gb}.jpg')}, 'roughnessFactor': ks, 'metallicFactor': lg}})
                    mat = bergambar[kunci]
                geser = np.cumsum([0] + [len(x[0]) for x in L[:-1]]); v, nr, uv = [np.concatenate([x[i] for x in L]) for i in range(3)]; t = np.concatenate([x[3] + q for x, q in zip(L, geser)]).astype(np.uint32)
                prim.append({'attributes': {'POSITION': o.taruh(v, 34962), 'NORMAL': o.taruh(nr, 34962), 'TEXCOORD_0': o.taruh(uv.astype(np.float32), 34962)}, 'indices': o.taruh(t.ravel(), 34963), 'material': mat})
            o.j['meshes'].append({'name': n, 'primitives': prim}); o.j['nodes'].append({'name': n, 'mesh': len(o.j['meshes']) - 1, 'translation': letak.tolist()}); o.j['scenes'][0]['nodes'].append(len(o.j['nodes']) - 1)
        w, r = Image.new('RGB', (64, 64)), Image.new('RGB', (64, 64)); assert len(polos) <= 64
        for k, m in enumerate(polos):
            nm, _, ks, lg, _ = g.bahan(m); c = g.warna(m)
            if 'glass' in nm and 'lamp' not in nm: c, ks, lg = np.array([0.012, 0.017, 0.02]), 0.06, 0.0
            kotak = (k % 8 * 8, k // 8 * 8, k % 8 * 8 + 8, k // 8 * 8 + 8); w.paste(tuple(int(x * 255 + 0.5) for x in srgb(c)), kotak); r.paste((255, int(max(ks, 0.05) * 255), int(lg * 255)), kotak)
        for lain, dari, cat in CAT_LAIN:
            if dari == nama:
                x = w.copy()
                for k, m in enumerate(polos):
                    if g.bahan(m)[0] in cat: x.paste('#' + cat[g.bahan(m)[0]], (k % 8 * 8, k // 8 * 8, k % 8 * 8 + 8, k // 8 * 8 + 8))
                x.save(f'{keluar}/k_{lain}_warna.png')
        if not any(l == nama == d for l, d, _ in CAT_LAIN): w.save(f'{keluar}/k_{nama}_warna.png')
        r.save(f'{keluar}/k_{nama}_rupa.png')
        a, b = o.gambar(f'k_{nama}_warna.png'), o.gambar(f'k_{nama}_rupa.png')
        o.j['materials'][papan].update({'pbrMetallicRoughness': {'baseColorTexture': {'index': a}, 'metallicRoughnessTexture': {'index': b}}})
        o.tulis(keluar); print(nama, [(n['name'], [round(x, 3) for x in n['translation']], len(o.j['meshes'][n['mesh']]['primitives'])) for n in o.j['nodes']], len(o.b) // 1024, 'KB')

# ---------------------------------------------------------------- bangunan
PLESTER, SEMEN, GENTENG, KAYU, SENG, KAIN, TANAH, BESI = range(8)      # urutan bahan di scripts/field.gd
TETAP, TEMBOK, BAWAH, ATAP = range(4)                                  # bagian yang catnya diganti tiap rumah
BAHAN = {'concrete': SEMEN, 'floor_tiles': SEMEN, 'paving_grey': SEMEN, 'stone_dark': SEMEN, 'plaster_worn': PLESTER, 'roof_tiles': GENTENG, 'tiles_grey': GENTENG, 'timber': KAYU, 'frame': KAYU, 'planks_old': KAYU, 'planks_warm': KAYU,
         'wood_warm': KAYU, 'bamboo': KAYU, 'thatch': KAIN, 'tarp_blue': KAIN, 'cloth_red': KAIN, 'roof_rusty': SENG, 'roof_metal': SENG, 'shutter': SENG, 'window_glass': BESI, 'glass_blue': BESI, 'shop_glass': BESI, 'metal': BESI,
         'metal_dark': BESI, 'steel_dark': BESI, 'gold_dome': BESI, 'grass_pitch': TANAH, 'hedge': KAIN, 'leaf_grass': KAIN}
# permukaan yang rapi (cat minyak, keramik, plastik, papan nama): tidak ikut kusam seperti tembok kampung
RAPI = {'dome_green': 1.0, 'gold_dome': 1.0, 'white_plastic': 1.0, 'sign_board': 1.0, 'sign_text': 1.0, 'tank_orange': 0.8, 'kilato_teal': 0.9, 'kilato_coral': 0.9, 'kilato_sign': 1.0, 'kilato_pole': 1.0, 'shop_wall': 0.8, 'shop_floor': 0.8, 'light_panel': 1.0,
        'terracotta': 0.6, 'cream': 0.7, 'larung_sign': 1.0, 'violet': 0.9, 'amber': 0.9, 'baranaga_sign': 1.0, 'baranaga_totem': 1.0, 'paint_white': 0.5, 'frame_white': 0.7, 'cap_red': 1.0, 'cap_white': 1.0, 'gas_green': 0.9, 'water_blue': 1.0, 'tea': 1.0, 'pump_face': 1.0, 'bulb': 1.0}
CAT = {'wall': TEMBOK, 'wall_cream': TEMBOK, 'wall_b': BAWAH, 'roof_tiles': ATAP, 'tiles_grey': ATAP}
# nama, sumber badan, sumber rinci (hanya terlihat dari dekat), bahan yang pindah ke rinci, bahan yang dibuang, perubahan cat
BANGUNAN = [
    ('rumah', 'kampung_house_lod2', 'kampung_house', 'frame timber metal bulb', '', {}),
    ('perumahan', 'cluster_house_lod1', 'cluster_house_lod1', 'steel_dark', '', {}),
    ('ruko', 'shophouse_lod2', 'shophouse_lod1', 'metal_dark frame_white white_plastic', 'sign_text', {'wall_b': TEMBOK}),
    ('masjid', 'small_mosque_lod2', 'small_mosque_lod1', 'frame_white metal', '', {'wall_b': BAWAH}),
    ('warung', 'warung_lod2', 'warung_lod1', 'frame white_plastic tank_orange leaf_grass window_glass tarp_blue metal_dark bulb sign_text', '', {}),
    ('kios_tutup', 'closed_kiosk_lod2', 'closed_kiosk_lod1', 'metal_dark notice chrome_leg gold_dome', '', {}),
    ('kios_kopi', 'coffee_kiosk_lod2', 'coffee_kiosk_lod1', 'timber metal metal_dark cap_white shelf_white bulb', 'coffee_label larung_menu', {}),
    ('swalayan', 'minimarket_lod1', 'minimarket_lod1', 'shelf_white cap_red gas_green amber tea gas_label brass rubber_black water_blue water_label cap_white poster_a poster_b poster_c metal metal_dark kilato_coral', '', {}),
    ('pos_ronda', 'guard_post_lod2', 'guard_post_lod1', 'metal_dark sign_text bulb', '', {}),
    ('saung', 'paddy_hut_lod2', 'paddy_hut_lod1', 'bamboo', '', {}),
    ('lapak', 'market_stall_lod2', 'market_stall_lod1', '', '', {}),
    ('joglo', 'joglo_lod2', 'joglo_lod1', 'gold_dome bulb metal_dark', '', {}),
    ('pom', 'fuel_station_lod2', 'fuel_station_lod1', 'rubber_black cap_green cap_red tarp_blue pump_face metal', '', {})]
def ambil(g, pilih, cat, rapi=0.0):
    """Empat bagian [titik, arah, warna, nomor bahan, segitiga] dari bahan yang lolos pilih()."""
    out = [[] for _ in range(4)]
    for _, letak, isi in g.bagian():
        for v, n, uv, t, m in isi:
            nm = g.bahan(m)[0]
            if not pilih(nm): continue
            b = cat.get(nm, CAT.get(nm, TETAP)); w = g.warna(m)
            if 'glass' in nm: w = np.array([0.02, 0.032, 0.042])
            out[b].append((v + letak, n, np.tile(np.float32([*np.clip(w, 0, 1), 1]), (len(v), 1)), np.tile(np.float32([BAHAN.get(nm, PLESTER), max(RAPI.get(nm, 0.0), rapi if nm.startswith('wall') else 0.0)]), (len(v), 1)), t))
    hasil = []
    for L in out:
        if not L: hasil.append(None); continue
        geser = np.cumsum([0] + [len(x[0]) for x in L[:-1]]); v, n, w, b = [np.concatenate([x[i] for x in L]) for i in range(4)]; t = np.concatenate([x[4] + q for x, q in zip(L, geser)])
        kunci = np.concatenate([np.round(v * 500), np.round(n * 50), np.round(w[:, :3] * 255), np.round(b * 10)], 1).astype(np.int32); _, satu, balik = np.unique(kunci, axis=0, return_index=True, return_inverse=True); balik = balik.reshape(-1)
        t = balik[t]; t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]; hasil.append([v[satu], n[satu], w[satu], b[satu], t[:, [0, 2, 1]].astype(np.int32)])      # Godot: muka depan searah jarum jam
    return hasil
def bangunan(repo, berkas):
    kepala, isi = {'hak': 'Asia 3D Assets, Pandhu Wibowo, CC BY 4.0', 'isi': []}, bytearray()
    def taruh(q):
        if q is None: return None
        v, n, w, b, t = q; o = len(isi)
        for x in (v.astype('<f4'), n.astype('<f4'), w.astype('<f4'), b.astype('<f4'), t.astype('<i4')): isi.extend(x.tobytes())
        return [o, len(v), len(t) * 3]
    for nama, badan, rinci, pindah, buang, cat in BANGUNAN:
        map_ = badan.split('_lod')[0]; a, r = (Glb(f'{repo}/assets/buildings/{map_}/{x}.glb') for x in (badan, rinci)); pindah, buang = set(pindah.split()), set(buang.split())
        B = ambil(a, lambda m: m not in pindah and m not in buang, cat, 0.6 if nama == 'masjid' else 0.0); R = ambil(r, lambda m: m in pindah and m not in buang, {k: TETAP for k in [*CAT, *cat]})[0]
        semua = np.concatenate([q[0] for q in B if q]); lo, hi = semua.min(0), semua.max(0); tengah = np.float32([(lo[0] + hi[0]) / 2, 0, (lo[2] + hi[2]) / 2])
        for q in [*B, R]:
            if q: q[0] = q[0] - tengah
        kepala['isi'].append({'nama': nama, 'lebar': round(float(hi[0] - lo[0]), 3), 'dalam': round(float(hi[2] - lo[2]), 3), 'tinggi': round(float(hi[1]), 3), 'geser': round(float(tengah[2]), 3), 'badan': [taruh(q) for q in B], 'rinci': taruh(R)})
        print(nama, 'ukuran', (hi - lo).round(2), 'segitiga', [len(q[4]) if q else 0 for q in B], 'rinci', len(R[4]) if R else 0)
    k = json.dumps(kepala, separators=(',', ':')).encode(); mentah = struct.pack('<I', len(k)) + k; mentah += bytes(-len(mentah) % 4) + bytes(isi); z = zlib.compress(mentah, 9)
    open(berkas, 'wb').write(b'F27B' + struct.pack('<I', len(mentah)) + z); print(berkas, len(mentah) // 1024, 'KB mentah,', len(z) // 1024, 'KB')

def lihat(repo, nama):
    g = Glb(f'{repo}/assets/{nama}.glb'); h = {}
    for n, l, isi in g.bagian():
        for v, nr, uv, t, m in isi:
            q = h.setdefault(m, [0, v.min(0) + l, v.max(0) + l]); q[0] += len(t); q[1] = np.minimum(q[1], v.min(0) + l); q[2] = np.maximum(q[2], v.max(0) + l)
    for m, q in sorted(h.items()): b = g.bahan(m); print(' ', b[0], q[0], 'warna', '#%02x%02x%02x' % tuple(int(x * 255) for x in srgb(g.warna(m))), 'gambar' if b[4] is not None else '', q[1].round(2), q[2].round(2))

if __name__ == '__main__':
    if sys.argv[1] == 'lihat': [(print(n), lihat(sys.argv[2], n)) for n in sys.argv[3:]]
    elif sys.argv[1] == 'kendaraan': kendaraan(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == 'bangunan': bangunan(sys.argv[2], sys.argv[3])
