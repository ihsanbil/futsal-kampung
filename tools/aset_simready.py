"""Aset NVIDIA SimReady (CC BY 4.0) -> model ringan untuk HP.

Pakai: python tools/aset_simready.py MENTAH KELUAR nama:segitiga[:tekstur[:tinggi]] ...
Perlu bpy dan pillow. MENTAH berisi folder aset apa adanya dari huggingface.co/datasets/nvidia/simready-assets.
Hasilnya .gltf + .bin + tekstur .jpg yang terpisah supaya Godot bisa memampatkan teksturnya. Mesh digabung jadi satu, segitiganya dikurangi, arah permukaan disalin dari model aslinya, dan tekstur 4K dikecilkan.
"""
import bpy, glob, os, re, sys, tempfile
from PIL import Image
Image.MAX_IMAGE_PIXELS = None

MENTAH, KELUAR = sys.argv[1], sys.argv[2]
KERJA = tempfile.mkdtemp()

def kecil(asal, tujuan, sisi, mutu):
    im = Image.open(asal)
    if im.mode in ("I", "I;16", "F"):
        im = im.point(lambda v: v / 256).convert("L")
    im = im.convert("RGB")
    r = sisi / max(im.size)
    if r < 1:
        im = im.resize((max(4, round(im.width * r / 4) * 4), max(4, round(im.height * r / 4) * 4)), Image.LANCZOS)
    im.save(tujuan, quality=mutu)
    return tujuan

def tekstur_bahan(m):
    """Peta warna, arah permukaan, dan kasar/logam yang dirujuk bahan ini."""
    ada = {}
    if m and m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                f = os.path.basename(bpy.path.abspath(n.image.filepath)).lower()
                p = bpy.path.abspath(n.image.filepath)
                for k, c in {"alb": "alb|basecolor|diff|_col|_bc", "nor": "nor|_nrm|_n\\.", "orm": "orm", "rou": "rou"}.items():
                    if re.search("_?(%s)" % c, f.rsplit("_", 1)[-1] if "_" in f else f):
                        ada[k] = p
    return ada

def ubah(nama, segitiga, sisi, tinggi):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    akar = glob.glob("%s/%s/simready_usd/*.usd*" % (MENTAH, nama))
    bpy.ops.wm.usd_import(filepath=sorted(akar)[0], import_materials=True, import_textures_mode="IMPORT_NONE", import_lights=False, import_cameras=False,
                          support_scene_instancing=False)      # tanpa ini tiap bagian jatuh ke titik nol
    mesh = [o for o in bpy.data.objects if o.type == "MESH" and len(o.data.polygons)]
    # bentuk tabrakan tidak ikut
    mesh = [o for o in mesh if not re.search("colli", o.name.lower())]
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh:
        o.data = o.data.copy()
        w = o.matrix_world.copy(); o.parent = None; o.matrix_world = w
        # satu nama UV supaya tidak hilang saat digabung
        if o.data.uv_layers:
            o.data.uv_layers[0].name = "UVMap"
            for u in list(o.data.uv_layers)[1:][::-1]:
                o.data.uv_layers.remove(u)
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh[0]
    if len(mesh) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for x in [x for x in bpy.data.objects if x != o]:
        bpy.data.objects.remove(x)
    d = o.data
    asal = sum(len(p.vertices) - 2 for p in d.polygons)
    lo = [min(v.co[i] for v in d.vertices) for i in range(3)]; hi = [max(v.co[i] for v in d.vertices) for i in range(3)]
    sk = tinggi / (hi[2] - lo[2]) if tinggi else 1.0
    for v in d.vertices:      # kaki di lantai, tengah di titik asal
        v.co = ((v.co[0] - (lo[0] + hi[0]) / 2) * sk, (v.co[1] - (lo[1] + hi[1]) / 2) * sk, (v.co[2] - lo[2]) * sk)
    acuan = o.copy(); acuan.data = d.copy(); bpy.context.collection.objects.link(acuan)
    if asal > segitiga:
        las = o.modifiers.new("las", "WELD"); las.merge_threshold = 0.0002
        r = o.modifiers.new("ringan", "DECIMATE"); r.ratio = segitiga / asal; r.use_collapse_triangulate = True
        n = o.modifiers.new("arah", "DATA_TRANSFER"); n.object = acuan; n.use_loop_data = True
        n.data_types_loops = {"CUSTOM_NORMAL"}; n.loop_mapping = "POLYINTERP_NEAREST"
        for md in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.data.objects.remove(acuan)
    d = o.data
    semua = glob.glob("%s/%s/simready_usd/Textures/*" % (MENTAH, nama))
    # bahan yang memakai tekstur yang sama dijadikan satu supaya sekali gambar
    baru, urut, ke = [], {}, []
    for s in o.material_slots:
        t = tekstur_bahan(s.material)
        if "alb" not in t and len(o.material_slots) == 1:
            for f in semua:
                for k in ("alb", "nor", "orm", "rou"):
                    if re.search("_%s\\." % k, f.lower()): t[k] = f
        lama = next((n for n in s.material.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if s.material and s.material.use_nodes else None
        kaca = bool(s.material and re.search("glass|trans", s.material.name.lower()))
        kunci = (t["alb"], kaca) if "alb" in t else (s.material.name if s.material else "", kaca)
        print("BAHAN", nama, s.material.name if s.material else None, {k: os.path.basename(v) for k, v in t.items()})
        if kunci not in urut:
            urut[kunci] = len(baru)
            baru.append((t, lama, kaca))
        ke.append(urut[kunci])
    jadi = []
    for i, (t, lama, kaca) in enumerate(baru):
        m = bpy.data.materials.new("%s_%d" % (nama, i)); m.use_nodes = True
        nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        if lama:
            for k in ("Base Color", "Roughness", "Metallic", "Alpha"):
                b.inputs[k].default_value = lama.inputs[k].default_value
        if kaca:
            b.inputs["Alpha"].default_value = 0.35
            m.surface_render_method = "BLENDED"
        def gambar(k, warna):
            f = kecil(t[k], "%s/%s_%d_%s.jpg" % (KERJA, nama, i, k), sisi if k in ("alb", "nor") else sisi // 2, 90)
            n = nt.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(f)
            n.image.colorspace_settings.name = "sRGB" if warna else "Non-Color"
            return n
        if "alb" in t:
            nt.links.new(gambar("alb", True).outputs["Color"], b.inputs["Base Color"])
        if "nor" in t and not kaca:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(gambar("nor", False).outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        if "orm" in t:
            sp = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(gambar("orm", False).outputs["Color"], sp.inputs["Color"])
            nt.links.new(sp.outputs["Green"], b.inputs["Roughness"]); nt.links.new(sp.outputs["Blue"], b.inputs["Metallic"])
        jadi.append(m)
    milik = [ke[p.material_index] if ke else 0 for p in d.polygons]
    d.materials.clear()
    for m in jadi: d.materials.append(m)
    for p, k in zip(d.polygons, milik): p.material_index = k
    o.name = nama; d.name = nama
    f = os.path.join(KELUAR, nama + ".gltf")
    bpy.ops.export_scene.gltf(filepath=f, export_format="GLTF_SEPARATE", export_image_format="AUTO", export_animations=False, export_yup=True, export_tangents=False)
    berat = sum(os.path.getsize(x) for x in glob.glob(os.path.join(KELUAR, nama + "*")))
    print("ASET %s segitiga %d -> %d, lebar %.2f tinggi %.2f dalam %.2f m, bahan %d, %.0f KB" % (nama, asal, sum(len(p.vertices) - 2 for p in d.polygons),
        (hi[0] - lo[0]) * sk, (hi[2] - lo[2]) * sk, (hi[1] - lo[1]) * sk, len(jadi), berat / 1024))

for a in sys.argv[3:]:
    p = a.split(":")
    try:
        ubah(p[0], int(p[1]), int(p[2]) if len(p) > 2 and p[2] else 512, float(p[3]) if len(p) > 3 else 0.0)
    except Exception as e:
        print("GAGAL", p[0], repr(e))
