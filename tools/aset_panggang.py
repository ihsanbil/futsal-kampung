"""Barang yang rinciannya tidak bisa diringankan (anyaman, kisi pengeras suara): bentuknya diganti selubung sederhana, rinciannya dipanggang ke tekstur.

Pakai: python tools/aset_panggang.py ASAL KELUAR nama:cara:segitiga[:sisi] ...     cara: selubung | bakul
ASAL berisi hasil aset_simready.py. Bagian yang menonjol dari badannya (gagang) tetap memakai bentuk aslinya, diringankan.
"""
import bpy, bmesh, math, os, sys
import numpy as np

ASAL, KELUAR = sys.argv[1], sys.argv[2]

def titik(o):
    a = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)

def buat(nama, verts, muka, uv=None):
    m = bpy.data.meshes.new(nama); m.from_pydata(verts, [], muka)
    if uv:
        l = m.uv_layers.new(name="UVMap")
        for i, p in enumerate(m.polygons):
            for k, li in enumerate(p.loop_indices): l.data[li].uv = uv[i][k]
    m.polygons.foreach_set("use_smooth", np.ones(len(m.polygons), bool))
    o = bpy.data.objects.new(nama, m); bpy.context.collection.objects.link(o)
    return o

def putar(garis, n, v0, v1):
    """Permukaan putar dari daftar (jari, tinggi); peta teksturnya melingkar penuh di antara v0 dan v1."""
    panjang = [0.0]
    for a, b in zip(garis, garis[1:]): panjang.append(panjang[-1] + math.dist(a, b))
    V, F, U = [], [], []
    for r, z in garis:
        V += [(r * math.cos(i / n * math.tau), r * math.sin(i / n * math.tau), z) for i in range(n)]
    for j in range(len(garis) - 1):
        a, b = (v0 + (v1 - v0) * panjang[k] / panjang[-1] for k in (j, j + 1))
        for i in range(n):
            k = (i + 1) % n
            F.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
            U.append(((i / n, a), ((i + 1) / n, a), ((i + 1) / n, b), (i / n, b)))
    return V, F, U

def ambil(o, pilih, nama):
    b = o.copy(); b.data = o.data.copy(); b.name = nama; bpy.context.collection.objects.link(b)
    bm = bmesh.new(); bm.from_mesh(b.data); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not pilih[v.index]], context="VERTS")
    bm.to_mesh(b.data); bm.free()
    return b

def kurangi(o, segitiga):
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n <= segitiga: return
    bpy.context.view_layer.objects.active = o
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = segitiga / n; d.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")

def panggang(tinggi, rendah, nama, w, h, jauh, gelap):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.samples = 4; sc.cycles.device = "CPU"
    m = bpy.data.materials.new(nama + "_0"); m.use_nodes = True
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    rendah.data.materials.clear(); rendah.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT"); tinggi.select_set(True); rendah.select_set(True); bpy.context.view_layer.objects.active = rendah
    hasil = {}
    for k, jenis in (("alb", "DIFFUSE"), ("nor", "NORMAL"), ("ao", "AO")):
        g = bpy.data.images.new("%s_%s" % (nama, k), w, h); g.colorspace_settings.name = "sRGB" if k == "alb" else "Non-Color"
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = g; nt.nodes.active = n
        sc.cycles.samples = 24 if k == "ao" else 4
        bpy.ops.object.bake(type=jenis, pass_filter={"COLOR"} if k == "alb" else set(), use_selected_to_active=True, cage_extrusion=jauh, max_ray_distance=jauh * 4.0, margin=8, use_clear=True)
        hasil[k] = (g, n)
    a = np.array(hasil["alb"][0].pixels[:], np.float32).reshape(-1, 4); o = np.array(hasil["ao"][0].pixels[:], np.float32).reshape(-1, 4)
    a[:, :3] *= 1.0 - gelap * (1.0 - o[:, :1])      # sela anyaman ikut gelap
    a[:, 3] = 1.0
    hasil["alb"][0].pixels.foreach_set(a.ravel())
    nt.nodes.remove(hasil["ao"][1])
    from PIL import Image
    for k in ("alb", "nor"):
        g, n = hasil[k]
        x = np.array(g.pixels[:], np.float32).reshape(h, w, 4)[::-1, :, :3]
        f = "%s/%s_0_%s.jpg" % (os.path.join(KELUAR, "kerja"), nama, k); os.makedirs(os.path.dirname(f), exist_ok=True)
        Image.fromarray((np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f, quality=90)
        n.image = bpy.data.images.load(f); n.image.colorspace_settings.name = "sRGB" if k == "alb" else "Non-Color"
    nt.links.new(hasil["alb"][1].outputs["Color"], b.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(hasil["nor"][1].outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return b

def ubah(nama, cara, segitiga, sisi):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath="%s/%s.gltf" % (ASAL, nama))
    o = next(x for x in bpy.data.objects if x.type == "MESH")
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    asal = sum(len(p.vertices) - 2 for p in o.data.polygons)
    p = titik(o)
    tinggi_ = p[:, 2].max()
    for m in o.data.materials:      # logam memantulkan, bukan berwarna: dimatikan dulu supaya warnanya ikut terpanggang
        for n in m.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                for l in list(n.inputs["Metallic"].links): m.node_tree.links.remove(l)
                n.inputs["Metallic"].default_value = 0.0
    gagang = None
    if cara == "bakul":
        # bibir anyaman: ketinggian yang masih penuh sekeliling
        sudut = np.arctan2(p[:, 1], p[:, 0])
        bibir = 0.0
        for z in np.linspace(0.02, tinggi_, 80):
            if len(np.unique((sudut[np.abs(p[:, 2] - z) < 0.006] * 24 / math.tau).round())) < 22: break
            bibir = float(z)
        atas = p[:, 2] > bibir + 0.004
        # tali gagang turun sampai ke badan, jangan putus di bibirnya
        petak = (sudut * 60 / math.tau).round(); tali = np.unique(petak[(p[:, 2] > bibir + 0.04) & (p[:, 2] < bibir + 0.12)])
        r = np.hypot(p[:, 0], p[:, 1])
        atas |= (p[:, 2] > bibir - 0.06) & np.isin(petak, tali) & (r > np.percentile(r[np.abs(p[:, 2] - bibir) < 0.01], 93))
        gagang = ambil(o, atas, "gagang"); badan = ambil(o, ~atas, "badan")
        q = titik(badan); r = np.hypot(q[:, 0], q[:, 1])
        luar, dalam = [], []
        for z in np.linspace(0.004, bibir, 9):
            s = r[np.abs(q[:, 2] - z) < 0.014]
            luar.append((float(np.percentile(s, 97)), float(z)))
            t = s[s > luar[-1][0] * 0.72]
            dalam.append((float(np.percentile(t, 4)), float(z)))
        dalam = [(max(0.01, a), b) for a, b in dalam[2:]]
        alas = float(np.percentile(q[(r < 0.05), 2], 96)) if (r < 0.05).any() else 0.02
        V, F, U = putar([(0.001, 0.002)] + luar + [((luar[-1][0] + dalam[-1][0]) / 2, bibir + 0.006)], 28, 0.0, 0.5)
        V2, F2, U2 = putar([((luar[-1][0] + dalam[-1][0]) / 2, bibir + 0.006)] + [x for x in dalam[::-1] if x[1] > alas + 0.01] + [(dalam[0][0] * 0.92, alas), (0.001, alas)], 28, 0.5, 1.0)
        n = len(V)
        rendah = buat(nama, V + V2, F + [tuple(i + n for i in f) for f in F2], U + U2)
        w, h, jauh = sisi * 2, sisi * 2, 0.012
    else:
        badan = o
        bm = bmesh.new(); bm.from_mesh(o.data)
        ada = bmesh.ops.convex_hull(bm, input=bm.verts)
        buang = set(ada["geom_interior"]) | set(ada["geom_unused"])
        muka = [f for f in ada["geom"] if isinstance(f, bmesh.types.BMFace)]
        simpan = set(muka)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in simpan], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        m = bpy.data.meshes.new(nama); bm.to_mesh(m); bm.free(); m.materials.clear()
        rendah = bpy.data.objects.new(nama, m); bpy.context.collection.objects.link(rendah)
        while rendah.data.uv_layers: rendah.data.uv_layers.remove(rendah.data.uv_layers[0])
        kurangi(rendah, segitiga)
        bpy.ops.object.select_all(action="DESELECT"); rendah.select_set(True); bpy.context.view_layer.objects.active = rendah
        rendah.data.uv_layers.new(name="UVMap")
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
        for md in list(rendah.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.01)
        bpy.ops.object.mode_set(mode="OBJECT")
        w, h, jauh = sisi * 2, sisi * 2, 0.02
    b = panggang(badan, rendah, nama, w, h, jauh, 0.3 if cara == "bakul" else 0.65)
    b.inputs["Roughness"].default_value = 0.8 if "willow" in nama else 0.45; b.inputs["Metallic"].default_value = 0.0
    for x in [x for x in bpy.data.objects if x not in (rendah, gagang)]: bpy.data.objects.remove(x)
    if gagang:
        kurangi(gagang, segitiga)
        bpy.ops.object.select_all(action="DESELECT"); gagang.select_set(True); rendah.select_set(True); bpy.context.view_layer.objects.active = rendah
        bpy.ops.object.join()
    rendah.name = nama; rendah.data.name = nama
    bpy.ops.export_scene.gltf(filepath=os.path.join(KELUAR, nama + ".gltf"), export_format="GLTF_SEPARATE", export_image_format="AUTO", export_animations=False, export_yup=True, export_tangents=False)
    print("PANGGANG %s segitiga %d -> %d" % (nama, asal, sum(len(p.vertices) - 2 for p in rendah.data.polygons)))
    # foto periksa
    sc = bpy.context.scene; c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
    from mathutils import Vector
    co.location = Vector((0.75, -0.75, 0.75)); co.rotation_euler = (Vector((0, 0, tinggi_ * 0.45)) - co.location).to_track_quat("-Z", "Y").to_euler()
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); l.data.energy = 3; l.rotation_euler = (0.6, 0.3, 0.2); sc.collection.objects.link(l)
    w_ = bpy.data.worlds.new("w"); sc.world = w_; w_.use_nodes = True; w_.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.55, 1)
    sc.render.resolution_x = sc.render.resolution_y = 420; sc.cycles.samples = 12; sc.render.filepath = os.path.join(KELUAR, "kerja", nama + ".png")
    bpy.ops.render.render(write_still=True)

for a in sys.argv[3:]:
    x = a.split(":")
    ubah(x[0], x[1], int(x[2]), int(x[3]) if len(x) > 3 else 512)
