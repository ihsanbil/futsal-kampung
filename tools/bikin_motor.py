#!/usr/bin/env python3
"""bikin_motor.py skuter.usd keluar.gltf : pecah skuter SimReady jadi motor yang bisa jalan: Badan, Kemudi (setang, garpu,
spatbor depan), RodaDepan, RodaBelakang, masing-masing berporos di tempatnya. Bagian besar mendapat segitiga lebih banyak,
baut dan sekrup kecil dibuang. Gambarnya memakai berkas skuter yang sudah ada di assets/barang.
Dijalankan dengan Python yang punya bpy. Ruang hasilnya: x depan, y atas, z kanan, sama dengan sepeda.gd."""
import json, os, sys, bpy, numpy as np
import bmesh
from mathutils import Matrix, Vector

USD, KELUAR = sys.argv[-2:]
SK, JATAH = 1.1, 34000                       # dibesarkan ke ukuran motor sungguhan; jumlah segitiga yang dituju
ASLI = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/barang/vehicle_scooter_white_a01.gltf')
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.wm.usd_import(filepath=USD)
bahan = [bpy.data.materials.new(f'bahan{i}') for i in range(3)]
potong = []
class Bidang:
    """Satu mesh segitiga sebagai larik: titik yang sudah dilas, tiga sudut tiap muka, uv, dan jenis bahannya."""
    def __init__(s, o):
        m = o.data; m.calc_loop_triangles(); M = np.array(o.matrix_world); v = np.empty(len(m.vertices) * 3, np.float32); m.vertices.foreach_get('co', v); v = v.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
        s.v, w = np.unique(np.round(v, 5), axis=0, return_inverse=True); w = w.ravel()
        n = len(m.loop_triangles); t = np.empty(n * 3, np.int32); m.loop_triangles.foreach_get('vertices', t); s.t = w[t].reshape(-1, 3)
        l = np.empty(n * 3, np.int32); m.loop_triangles.foreach_get('loops', l); uv = np.empty(len(m.loops) * 2, np.float32); m.uv_layers.active.data.foreach_get('uv', uv); s.uv = uv.reshape(-1, 2)[l].reshape(-1, 3, 2)
        j = np.empty(n, np.int32); m.loop_triangles.foreach_get('material_index', j)
        s.j = np.array([2 if 'glass' in x.name else (0 if 'painted' in x.name else 1) for x in m.materials])[j]
        baik = (s.t[:, 0] != s.t[:, 1]) & (s.t[:, 1] != s.t[:, 2]) & (s.t[:, 0] != s.t[:, 2]); s.t, s.uv, s.j = s.t[baik], s.uv[baik], s.j[baik]
    def keping(s):
        """Kelompok muka yang bersambungan."""
        k = np.arange(len(s.v))
        while True:
            m = k[s.t].min(1); b = k.copy(); [np.minimum.at(b, s.t[:, i], m) for i in range(3)]; b = b[b]
            if (b == k).all(): break
            k = b
        akar = k[s.t[:, 0]]; u = np.argsort(akar, kind='stable'); return np.split(u, np.nonzero(np.diff(akar[u]))[0] + 1)
    def mesh(s, nama, f):
        t = s.t[f]; u, w = np.unique(t, return_inverse=True); me = bpy.data.meshes.new(nama); me.vertices.add(len(u)); me.vertices.foreach_set('co', s.v[u].astype(np.float32).ravel())
        me.loops.add(len(f) * 3); me.loops.foreach_set('vertex_index', w.ravel().astype(np.int32)); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start', np.arange(len(f), dtype=np.int32) * 3)
        me.uv_layers.new(name='UVMap').data.foreach_set('uv', s.uv[f].astype(np.float32).ravel()); [me.materials.append(b) for b in bahan]; me.polygons.foreach_set('material_index', s.j[f].astype(np.int32)); me.update(); me.validate(); return me
for o in [x for x in bpy.data.objects if x.type == 'MESH']:
    b = Bidang(o)
    for f in b.keping():
        v = b.v[b.t[f]]; luas = np.linalg.norm(np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]), axis=1).sum() / 2; v = v.reshape(-1, 3)
        potong.append(dict(b=b, isi=f, lo=v.min(0), hi=v.max(0), luas=luas, n=len(f)))
# tanpa sekrup kecil dan tanpa standar tengahnya
potong = [p for p in potong if np.linalg.norm(p['hi'] - p['lo']) > 0.016 and not (p['lo'][2] < 0.12 and p['lo'][0] > -0.1 and p['hi'][0] < 0.1)]
roda = sorted([p for p in potong if p['lo'][2] < 0.02 and p['hi'][2] > 0.3 and p['hi'][2] < 0.45], key=lambda p: p['lo'][0]); print('roda', [(p['lo'].round(3), p['hi'].round(3)) for p in roda])
rb, rd = [(p['lo'] + p['hi']) / 2 for p in (roda[0], roda[-1])]; tengah = rb[1]; jari = (roda[0]['hi'][2] - roda[0]['lo'][2]) / 2
# aslinya diparkir dengan setang terbelok: porosnya dihitung dari letak gandar depannya, lalu diluruskan
b = roda[-1]['b']; v = np.unique(b.t[roda[-1]['isi']]); v = b.v[v]; gandar = np.linalg.svd(v - rd, full_matrices=False)[2][2]
gandar *= np.sign(gandar[1]); sumbu = Vector((-gandar[2], 0, gandar[0])).normalized(); sumbu = sumbu if sumbu.z > 0 else -sumbu
belok = Vector((0, 1, 0)).cross(Vector(gandar)).dot(sumbu); belok = np.arctan2(belok, gandar[1]); balik = Matrix.Rotation(-belok, 3, sumbu)
y = lambda x: (Vector((x, tengah, 0)) + balik @ (Vector(rd) - Vector((x, tengah, 0)))).y - tengah
px = 0.0 - y(0.0) / (y(1.0) - y(0.0)); pusat = Vector((px, tengah, 0)); print('setang terbelok', round(np.degrees(belok), 1), 'derajat, sumbu', [round(q, 3) for q in sumbu], 'di x', round(px, 3))
LURUS = Matrix.Translation(pusat) @ balik.to_4x4() @ Matrix.Translation(-pusat); rl = LURUS @ Vector(rd)
def bagian(p):
    lo, hi, c = p['lo'], p['hi'], (p['lo'] + p['hi']) / 2
    for n, r in (('RodaDepan', rd), ('RodaBelakang', rb)):      # yang seporos dengan rodanya dan di dalam bannya
        if np.linalg.norm(c - r) < 0.03 and max(hi[0] - lo[0], hi[2] - lo[2]) < jari * 2.05: return n
    if c[0] > 0.05 and lo[2] > 0.765 or lo[0] > 0.41 and hi[2] < 0.5: return 'Kemudi'
    return 'Badan'
# segitiga dibagi menurut akar luasnya, lalu yang rasionya mirip diringankan bersama
bobot = np.array([p['luas'] ** 0.62 for p in potong]); jatah = np.array([p['n'] for p in potong], float); k = JATAH / bobot.sum()
for _ in range(30): k *= JATAH / np.minimum(jatah, np.maximum(12, bobot * k)).sum()
tuju = np.minimum(jatah, np.maximum(12, bobot * k)); print(len(potong), 'potong', int(tuju.sum()), 'segitiga')
poros = {'Badan': (0, tengah, 0), 'Kemudi': tuple(pusat + sumbu * (0.80 / sumbu.z)), 'RodaDepan': tuple(rl), 'RodaBelakang': tuple(rb)}
for n, t in poros.items():
    ember = {}
    for p, j in zip(potong, tuju):
        if bagian(p) == n: ember.setdefault((id(p['b']), int(round(np.log2(p['n'] / j) * 2))), []).append((p, j))
    obyek = []
    for isi in ember.values():
        me = isi[0][0]['b'].mesh(n, np.concatenate([p['isi'] for p, _ in isi])); me.shade_smooth()
        o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active = o
        r = sum(j for _, j in isi) / sum(p['n'] for p, _ in isi)
        if r < 0.98:
            d = o.modifiers.new('ringan', 'DECIMATE'); d.ratio = r; d.use_collapse_triangulate = True
        obyek.append(o)
    dg = bpy.context.evaluated_depsgraph_get(); satu = bmesh.new()
    for o in obyek:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); satu.from_mesh(me)
    me = bpy.data.meshes.new(n); g = Vector(t); satu.transform(Matrix.Scale(SK, 4) @ Matrix.Translation(-g) @ (LURUS if n in ('Kemudi', 'RodaDepan') else Matrix())); satu.to_mesh(me); satu.free(); [me.materials.append(b) for b in bahan]
    me.set_sharp_from_angle(angle=0.70)
    for o in obyek: bpy.data.objects.remove(o)
    o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); o.location = (g - Vector((0, tengah, 0))) * SK
    print(n, sum(len(p.vertices) - 2 for p in me.polygons), [round(x, 3) for x in o.location])
for o in list(bpy.data.objects):
    if o.name.split('.')[0] not in poros: bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=KELUAR, export_format='GLTF_SEPARATE', export_yup=True, export_animations=False)
g, a = json.load(open(KELUAR)), json.load(open(ASLI)); urut = [int(m['name'][5:6]) for m in g['materials']]
for m in g['meshes']:
    for p in m['primitives']: p['material'] = urut[p['material']]
for n in ('materials', 'textures', 'images', 'samplers', 'extensionsUsed'):
    if n in a: g[n] = a[n]
json.dump(g, open(KELUAR, 'w'), separators=(',', ':'))
