"""Pemain Quaternius + kit futsal + 5 animasi. Usage: python kit.py -- GLTF OUTDIR [all|export|stills|render]"""
import bpy, bmesh, math, json, sys, os
from mathutils import Vector, Matrix, Quaternion
sys.path.insert(0, "/home/user/scripts")
import anim_lib as A
A.PEL_H, A.HIPDZ, A.THIGH, A.SHIN = 0.971, 0.02, 0.452, 0.461
A.NEUTRAL["spread"] = 0.111
ANK_H = 0.078
_skel0 = A.skeleton
def _skel_mh(P):
    P = dict(A.NEUTRAL, **P)
    P["ab"] = tuple(a * 0.62 if a < 0.8 else a - 0.3 for a in P["ab"])   # lengan manusia biasa lebih rapat ke badan
    return _skel0(P)
A.skeleton = _skel_mh
import tricks as TR
if os.environ.get("TRIK", "1") == "1":
    A.ANIMS = A.ANIMS + TR.anims()

args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = args[0], args[1]
JOB = args[2] if len(args) > 2 else "all"
HAIR = os.environ.get("HAIR", "/mnt/project-files/futsal-kampung/quaternius/ubc-standard/Hair_SimpleParted.gltf")
TEAM = dict(jersey="#b00b22", shorts="#f4f4f4", socks="#c8102e", shoes="#16161a", num="#ffffff")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene; scn.render.fps = 30
bpy.ops.import_scene.gltf(filepath=SRC)
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.parent is None:
        bpy.data.objects.remove(o)
rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
rig.name = "Rig"
body = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))

def srgb(h):
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)
def mat(name, hexcol, rough=0.6, sheen=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*srgb(hexcol), 1); b.inputs["Roughness"].default_value = rough
    if sheen: b.inputs["Sheen Weight"].default_value = sheen
    return m

# ------------------------------------------------------------- kit regions
M_J = mat("Jersey", TEAM["jersey"], 0.62, 0.12); M_S = mat("Celana", TEAM["shorts"], 0.6, 0.3)
M_K = mat("Kaos kaki", TEAM["socks"], 0.7, 0.2); M_H = mat("Sepatu", TEAM["shoes"], 0.35)
M_N = mat("Nomor", TEAM["num"], 0.5); M_R = mat("Rambut", "#15100c", 0.8)
me = body.data
_bm = bmesh.new(); _bm.from_mesh(me)
for co, no in [((0, 0, z), (0, 0, 1)) for z in (1.02, 0.765, 0.43, 0.105, 1.50, 1.52, 1.54, 1.785, 1.745, 1.67, 1.63)] + [((x, 0, 0), (1, 0, 0)) for x in (0.335, -0.335)]:
    bmesh.ops.bisect_plane(_bm, geom=_bm.verts[:] + _bm.edges[:] + _bm.faces[:], plane_co=co, plane_no=no)
_bm.to_mesh(me); _bm.free()
for m in (M_J, M_S, M_K, M_H, M_N, M_R): me.materials.append(m)
idx = {m.name: i for i, m in enumerate(me.materials)}
gname = {g.index: g.name for g in body.vertex_groups}
bones = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in rig.data.bones}
def along(p, bn):
    h, t = bones[bn]; d = t - h
    return max(0.0, min(1.0, (p - h).dot(d) / d.length_squared))
region = {}
for poly in me.polygons:
    acc = {}
    for vi in poly.vertices:
        for g in me.vertices[vi].groups:
            acc[gname[g.group]] = acc.get(gname[g.group], 0) + g.weight
    if not acc: continue
    bn = max(acc, key=acc.get); c = poly.center; r = None
    armish = any(bn.startswith(k) for k in ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"))
    if armish:
        r = "J" if bn.startswith("upperarm") and along(c, bn) < 0.42 else None
    elif bn in ("Head", "neck_01") or (c.z > 1.46 and math.hypot(c.x, c.y + 0.01) < 0.09):
        if bn == "Head" and ((HAIR and c.z > 1.785 and c.y > -0.075) or (not HAIR and (c.z > 1.785 or (c.z > 1.745 and c.y > -0.06) or (c.z > 1.67 and c.y > 0.02) or (c.z > 1.63 and c.y > 0.045 and abs(c.x) < 0.07)))):
            r = "R"
        elif c.z < 1.50 + 0.04 * max(0.0, min(1.0, (c.y + 0.03) / 0.08)) and math.hypot(c.x, c.y + 0.01) > 0.035:
            r = "J"
    elif c.z > 1.02:
        r = "J"
    elif c.z > 0.765:
        r = "S"
    elif c.z > 0.105 and c.z < 0.43:
        r = "K"
    elif c.z <= 0.105 and (bn.startswith("foot") or bn.startswith("ball") or bn.startswith("calf")):
        r = "H"
    if r:
        poly.material_index = idx[{"J": "Jersey", "S": "Celana", "K": "Kaos kaki", "H": "Sepatu", "R": "Rambut"}[r]]
        region[poly.index] = r
# kerah lebih rapi: filter mayoritas tetangga di sekitar leher (2 putaran)
_bm = bmesh.new(); _bm.from_mesh(me); _bm.faces.ensure_lookup_table()
for _ in range(2):
    chg = {}
    for f in _bm.faces:
        c = f.calc_center_median()
        if not (1.44 < c.z < 1.6 and math.hypot(c.x, c.y + 0.01) < 0.13): continue
        nb = {g.index for e in f.edges for g in e.link_faces if g.index != f.index}
        nj = sum(1 for g in nb if region.get(g) == "J")
        if region.get(f.index) == "J" and nj <= 1: chg[f.index] = None
        elif region.get(f.index) is None and nj >= len(nb) - 1 and nb: chg[f.index] = "J"
    for pi, r in chg.items():
        if r: region[pi] = r; me.polygons[pi].material_index = idx["Jersey"]
        else: region.pop(pi, None); me.polygons[pi].material_index = 0
_bm.free()
# push kit outward a little so it reads as cloth
push = {"J": 0.012, "S": 0.024, "K": 0.005, "H": 0.016, "R": 0.006}
vreg = {}
for pi, r in region.items():
    for vi in me.polygons[pi].vertices: vreg.setdefault(vi, set()).add(r)
vall = {}
for poly in me.polygons:
    for vi in poly.vertices: vall[vi] = vall.get(vi, 0) + 1
vkit = {}
for pi in region:
    for vi in me.polygons[pi].vertices: vkit[vi] = vkit.get(vi, 0) + 1
for vi, rs in vreg.items():
    full = vkit[vi] == vall[vi]
    v = me.vertices[vi]
    amt = max((0.02 if (r == "J" and v.co.z < 1.07) else push[r]) for r in rs) * (1.0 if full else 0.35); v.co += v.normal * amt
# smooth the shoes so toes don't show
_bm = bmesh.new(); _bm.from_mesh(me); _bm.verts.ensure_lookup_table()
def _sm(rr, it, fac, box=None):
    vv = [_bm.verts[vi] for vi, rs in vreg.items() if rs == {rr} and vkit[vi] == vall[vi]]
    if box: vv = [v for v in vv if box(v.co)]
    for _ in range(it):
        bmesh.ops.smooth_vert(_bm, verts=vv, factor=fac, use_axis_x=True, use_axis_y=True, use_axis_z=True)
_sm("J", 10, 0.5, lambda c: c.y < -0.04 and 1.22 < c.z < 1.46 and abs(c.x) < 0.17); _sm("S", 3, 0.45); _sm("K", 2, 0.4)
_bm.to_mesh(me); _bm.free()
# sepatu: selubung cembung tiap kaki menggantikan jari kaki yang dicat
_bm = bmesh.new(); _bm.from_mesh(me); _bm.verts.ensure_lookup_table(); _bm.faces.ensure_lookup_table()
_dl = _bm.verts.layers.deform.verify()
shoe_faces = [_bm.faces[pi] for pi, r in region.items() if r == "H"]
for sx in (1, -1):
    fs = [f for f in shoe_faces if f.calc_center_median().x * sx > 0]
    pts = list({v for f in fs for v in f.verts})
    if not pts: continue
    src = [(v.co.copy(), dict(v[_dl])) for v in pts]
    cen = sum((p for p, _ in src), Vector()) / len(src)
    hull_pts = [cen + (p - cen) * 1.0 + Vector((0, 0, 0)) for p, _ in src]
    nb = bmesh.new()
    nv = [nb.verts.new(p) for p in hull_pts]
    res = bmesh.ops.convex_hull(nb, input=nv)
    for v in [v for v in nb.verts if not v.link_faces]: nb.verts.remove(v)
    bmesh.ops.subdivide_edges(nb, edges=nb.edges[:], cuts=1, use_grid_fill=True)
    for _ in range(3):
        bmesh.ops.smooth_vert(nb, verts=nb.verts[:], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in nb.verts:
        if v.co.z < 0.004: v.co.z = 0.004
    vmap = {}
    for v in nb.verts:
        nvv = _bm.verts.new(v.co + (v.co - cen).normalized() * 0.004)
        best = min(src, key=lambda s_: (s_[0] - v.co).length_squared)
        for gi, w in best[1].items(): nvv[_dl][gi] = w
        vmap[v] = nvv
    for f in nb.faces:
        nf = _bm.faces.new([vmap[v] for v in f.verts]); nf.material_index = idx["Sepatu"]; nf.smooth = True
    nb.free()

bmesh.ops.delete(_bm, geom=shoe_faces, context="FACES")
_bm.to_mesh(me); _bm.free()
region = {}
for poly in me.polygons:
    if poly.material_index == idx["Sepatu"]: region[poly.index] = "H"
print("REGIONS", {k: sum(1 for r in region.values() if r == k) for k in "JSKHR"})
# real Quaternius hair (static mesh in rest space) -> skinned to Head
HAIR = os.environ.get("HAIR", "/mnt/project-files/futsal-kampung/quaternius/ubc-standard/Hair_SimpleParted.gltf")
for _hair in [h for h in HAIR.split(",") if h]:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=_hair)
    for o in set(bpy.data.objects) - before:
        if o.type != "MESH":
            continue
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); o.select_set(False)
        for v in o.data.vertices: v.co = Vector((v.co.x * 1.01, v.co.y * 1.02 - 0.049, (v.co.z - 1.81) * 1.02 + 1.822))
        sw = o.modifiers.new("sw", "SHRINKWRAP"); sw.target = body; sw.wrap_mode = "OUTSIDE_SURFACE"; sw.offset = 0.004
        bpy.ops.object.modifier_apply(modifier="sw")
        g = o.vertex_groups.new(name="Head"); g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        md = o.modifiers.new("rig", "ARMATURE"); md.object = rig
        o.parent = rig; o.matrix_parent_inverse = rig.matrix_world.inverted()
        o.name = "Rambut_" + os.path.basename(_hair).split(".")[0]
    for o in list(bpy.data.objects):
        if o.type == "EMPTY": bpy.data.objects.remove(o)
# dark hair + eyebrows: point every hair base-colour node at a pre-tinted dark copy
_dark_cache = {}
for m in bpy.data.materials:
    if not m.use_nodes: continue
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image and "T_Hair_" in n.image.filepath and "BaseColor" in n.image.filepath:
            base = bpy.path.abspath(n.image.filepath)
            dark = base.replace("_BaseColor_png.png", "_BaseColor.png").replace(".png", "_Gelap.png")
            if os.path.exists(dark):
                if dark not in _dark_cache: _dark_cache[dark] = bpy.data.images.load(dark)
                n.image = _dark_cache[dark]
            print("HAIRTEX", m.name, os.path.basename(dark), os.path.exists(dark))

# ------------------------------------------------------------- numbers on the shirt
FONT = bpy.data.fonts.load("/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf")
def surface_y(z, side):  # side=+1 back (+Y), -1 front
    ys = [v.co.y for v in me.vertices if abs(v.co.z - z) < 0.03 and abs(v.co.x) < 0.05]
    return (max(ys) if side > 0 else min(ys)) + side * 0.004
def add_num(text, size, z, side, x=0.0, ex=0.004):
    cu = bpy.data.curves.new("n", "FONT"); cu.body = text; cu.font = FONT; cu.size = size
    cu.align_x = "CENTER"; cu.align_y = "CENTER"; cu.extrude = ex
    o = bpy.data.objects.new("n", cu); scn.collection.objects.link(o); o.data.materials.append(M_N)
    o.location = (x, surface_y(z, side), z); o.rotation_euler = (math.pi / 2, 0, math.pi if side > 0 else 0)
    return o
nums = [add_num("10", 0.2, 1.35, 1), add_num("10", 0.07, 1.40, -1, x=0.085, ex=0.003)]
bpy.ops.object.select_all(action="DESELECT")
for o in nums: o.select_set(True)
bpy.context.view_layer.objects.active = nums[0]
bpy.ops.object.convert(target="MESH")
for o in nums:
    g = o.vertex_groups.new(name="spine_03"); g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
bpy.ops.object.select_all(action="DESELECT")
for o in nums: o.select_set(True)
body.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.name = "Pemain"

# ------------------------------------------------------------- retarget FK poses onto the rig
FK_MAP = {  # bone: (head joint, tail joint, ref, use_rig_rest_frame)
    "pelvis": ("pel", "waist", "_lat_lo", False), "spine_01": ("waist", "chest", "_lat_up", False),
    "spine_02": ("waist", "chest", "_lat_up", False), "spine_03": ("chest", "neck", "_lat_up", False),
    "neck_01": ("neck", "head", "_lat_up", False), "Head": ("head", "crown", "_lat_up", False),
}
for i, s in ((0, "l"), (1, "r")):
    FK_MAP.update({
        "thigh_%s" % s: ("hip%d" % i, "knee%d" % i, "_lat_lo", False), "calf_%s" % s: ("knee%d" % i, "ank%d" % i, "_lat_lo", False),
        "foot_%s" % s: ("ank%d" % i, "toe%d" % i, "_lat_lo", False),
        "upperarm_%s" % s: ("sh%d" % i, "el%d" % i, "_hinge%d" % i, True), "lowerarm_%s" % s: ("el%d" % i, "wr%d" % i, "_hinge%d" % i, True),
        "hand_%s" % s: ("wr%d" % i, "hand%d" % i, "_hinge%d" % i, True)})

def add_hinges(J):
    """Elbow hinge axis per arm: normal of the upper/fore-arm plane, with a twist-free fallback when the arm is straight.
    Using it as the roll reference keeps palms facing the thigh and stops the wrist flipping when the forearm points forward."""
    fwd = J["_fwd_up"]
    for i in (0, 1):
        d1 = (J["el%d" % i] - J["sh%d" % i]).normalized(); d2 = (J["wr%d" % i] - J["el%d" % i]).normalized()
        J["_hinge%d" % i] = (d1.cross(d2) + 0.3 * d1.cross(fwd)).normalized()
    return J

def ground_rig(J, P=None):
    low = min(J["ank0"].z - ANK_H, J["toe0"].z - 0.012, J["ank1"].z - ANK_H, J["toe1"].z - 0.012)
    if P is not None and P.get("ik") and P.get("_gait"):
        low = min(low, 0.0)   # langkah IK: tinggi kaki sudah benar, jangan tarik badan turun saat melayang
    off = Vector((0, 0, -low))
    return {k: (v + off if not k.startswith("_") else v) for k, v in J.items()}

J0 = ground_rig(A.skeleton(A.NEUTRAL))
R = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
O = {}
for bn, (a, b, ref, real) in FK_MAP.items():
    if real:
        bb = rig.data.bones[bn]
        rref = (bb.tail_local - bb.head_local).normalized().cross(J0["_fwd_up"]) if ref.startswith("_hinge") else J0[ref]
        F = A.frame(bb.head_local, bb.tail_local, rref).to_3x3()
    else:
        F = A.frame(J0[a], J0[b], J0[ref]).to_3x3()
    O[bn] = F.inverted() @ R[bn]
order = [b.name for b in rig.data.bones]  # parents first
pel_rest = rig.data.bones["pelvis"].head_local.copy()

# ---- fingers: curl toward the palm about each finger's own rest axis (palm faces -Z in the T-pose)
FINGERS = {"index": 0.85, "middle": 0.95, "ring": 1.02, "pinky": 1.1}
SEG = (1.25, 1.6, 1.05)       # full-fist angle per joint
SPLAY = {"index": 0.06, "middle": 0.0, "ring": -0.05, "pinky": -0.1}   # pull fingers together a little
CURL = {}
PALM = {}
for side in ("l", "r"):
    hb = rig.data.bones["hand_" + side]
    _d = (hb.tail_local - hb.head_local).normalized()
    _ip = (rig.data.bones["index_01_" + side].head_local - rig.data.bones["pinky_01_" + side].head_local)
    palm_n = (_d.cross(_ip) * (1 if side == "l" else -1)).normalized()
    PALM[side] = palm_n
    for fn_, k in FINGERS.items():
        for j in (1, 2, 3):
            bn = "%s_%02d_%s" % (fn_, j, side)
            b = rig.data.bones[bn]
            d = (b.tail_local - b.head_local).normalized()
            ax_w = d.cross(palm_n).normalized()
            ax_l = R[bn].inverted() @ ax_w
            CURL[bn] = (ax_l, SEG[j - 1] * k, R[bn].inverted() @ palm_n, SPLAY[fn_] * (1 if side == "r" else -1) if j == 1 else 0.0)
    # thumb: first joint swings toward the palm, the others bend over the fingers
    t1 = rig.data.bones["thumb_01_" + side]
    _pi = -_ip.normalized()
    tgt = t1.head_local + _d * 0.06 + _pi * 0.026 + palm_n * 0.023
    d0 = (t1.tail_local - t1.head_local).normalized(); dg = (tgt - t1.head_local).normalized()
    q = d0.rotation_difference(dg)
    CURL["thumb_01_" + side] = ("swing", R["thumb_01_" + side].inverted() @ q.axis, q.angle)
    idx = rig.data.bones["index_01_" + side]
    for j in (2, 3):
        bn = "thumb_%02d_%s" % (j, side); b = rig.data.bones[bn]
        d = (b.tail_local - b.head_local).normalized()
        ax_w = d.cross((idx.head_local - b.head_local).normalized().cross(d)).normalized()   # bend toward the index finger
        ax_w = d.cross(palm_n).normalized()
        CURL[bn] = (R[bn].inverted() @ ax_w, (0.55, 0.7)[j - 2], None, 0.0)
FINGER_BONES = list(CURL)

def finger_quats(f):
    out = {}
    for bn, c in CURL.items():
        if c[0] == "swing":
            out[bn] = Quaternion(c[1], c[2] * min(1.0, 0.25 + 0.75 * f))
        else:
            ax, full, nrm, splay = c
            q = Quaternion(ax, full * f)
            if splay and nrm is not None: q = Quaternion(nrm, splay) @ q
            out[bn] = q
    return out

CLAV = {"clavicle_l": 0, "clavicle_r": 1}

def pose_frame(P):
    P = dict(A.NEUTRAL, **P)
    J = ground_rig(A.skeleton(P), P)
    air = J["_air"]
    J = {k: (v + air if not k.startswith("_") else v) for k, v in J.items()}
    add_hinges(J)
    M = {}
    out = {}
    fq = finger_quats(P["fist"])
    up = Vector((0, 0, 1))
    for bn in order:
        b = rig.data.bones[bn]
        par = b.parent.name if b.parent else None
        if bn in FK_MAP:
            a, t, ref, _ = FK_MAP[bn]
            M[bn] = A.frame(J[a], J[t], J[ref]).to_3x3() @ O[bn]
        elif bn in fq:
            M[bn] = M[par] @ (R[par].inverted() @ R[bn]) @ fq[bn].to_matrix()
        else:
            M[bn] = (M[par] @ (R[par].inverted() @ R[bn])) if par else R[bn]
            if bn in CLAV:
                i = CLAV[bn]
                d1 = (J["el%d" % i] - J["sh%d" % i]).normalized()
                elev = d1.angle(Vector((0, 0, -1)))
                lift = 0.22 * max(0.0, elev - 1.2)
                fwdk = 0.12 * max(0.0, d1.dot(J["_fwd_up"]))
                cd = (M[bn] @ Vector((0, 1, 0))).normalized()
                ax = cd.cross(up)
                if ax.length > 1e-4:
                    M[bn] = Matrix.Rotation(lift, 3, ax.normalized()) @ M[bn]
                if fwdk:
                    cd = (M[bn] @ Vector((0, 1, 0))).normalized(); ax2 = cd.cross(J["_fwd_up"])
                    if ax2.length > 1e-4: M[bn] = Matrix.Rotation(fwdk, 3, ax2.normalized()) @ M[bn]
        if par:
            basis = (R[par].inverted() @ R[bn]).inverted() @ M[par].inverted() @ M[bn]
        else:
            basis = R[bn].inverted() @ M[bn]
        out[bn] = basis.to_quaternion()
    want = Vector((0, pel_rest.y, J["pel"].z))
    loc = R["pelvis"].inverted() @ (want - pel_rest)
    return out, loc

rig.animation_data_create()
actions = {}
for name, fn, n, loop in A.ANIMS:
    act = bpy.data.actions.new(name); act.use_fake_user = True
    rig.animation_data.action = act
    frames = list(range(n)) if loop else list(range(n + 1))
    for f in frames:
        t = (f % n) / n if loop else f / n
        q, loc = pose_frame(fn(t))
        for bn in list(FK_MAP) + list(CLAV) + FINGER_BONES:
            pb = rig.pose.bones[bn]; pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = q[bn]; pb.keyframe_insert("rotation_quaternion", frame=f + 1)
        pb = rig.pose.bones["pelvis"]; pb.location = loc; pb.keyframe_insert("location", frame=f + 1)
    actions[name] = (act, n)

tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
json.dump({"tris": tris, "anims": {k: v[1] for k, v in actions.items()}}, open(OUT + "/info.json", "w"))
json.dump(TR.export_paths(), open(OUT + "/trik.json", "w"))
print("TRIS", tris)

if JOB in ("all", "export"):
    _dm = body.modifiers.new("dec", "DECIMATE"); _dm.ratio = float(os.environ.get("DECIMATE", "0.5")); _dm.use_symmetry = True; _dm.symmetry_axis = "X"
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_move_to_index(modifier="dec", index=0)
    bpy.ops.object.modifier_apply(modifier="dec")
    print("TRIS_EXPORT", sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons))
    for img in bpy.data.images:
        if img.size[0] > 1024: img.scale(1024, 1024)
    rig.animation_data.action = None
    for pb in rig.pose.bones: pb.rotation_quaternion = Quaternion(); pb.location = (0, 0, 0)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OUT + "/pemain.glb", export_format="GLB", use_selection=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_image_format="JPEG", export_jpeg_quality=85)
    bpy.ops.wm.save_as_mainfile(filepath=OUT + "/pemain.blend")
    print("EXPORTED")

if JOB in ("all", "stills", "render", "hands"):
    def box(name, size, m, loc):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); me2 = bpy.data.meshes.new(name); bm.to_mesh(me2); bm.free()
        o = bpy.data.objects.new(name, me2); scn.collection.objects.link(o); o.data.materials.append(m); o.scale = size; o.location = loc; return o
    box("lantai", (30, 30, 0.1), mat("Lantai", "#2b5fb4", 0.3), (0, 0, -0.05))
    box("garis", (30, 0.08, 0.005), mat("Garis", "#f4f4f4", 0.4), (0, 1.2, 0.002))
    box("garis2", (0.08, 30, 0.005), mat("Garis", "#f4f4f4", 0.4), (-2.6, 0, 0.002))
    world = bpy.data.worlds.new("w"); scn.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (*srgb("#1a2233"), 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    def area(loc, energy, size, col=(1, 0.97, 0.92)):
        L = bpy.data.lights.new("a", "AREA"); L.energy = energy; L.size = size; L.color = col
        o = bpy.data.objects.new("a", L); scn.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector((0, 0, 1.0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    area((-3.0, -4.0, 4.5), 900, 3.0); area((3.5, -1.5, 2.5), 300, 2.0, (0.8, 0.88, 1.0)); area((1.0, 4.0, 3.5), 700, 2.5, (1.0, 0.85, 0.7))
    cam = bpy.data.cameras.new("cam"); co = bpy.data.objects.new("cam", cam); scn.collection.objects.link(co); scn.camera = co
    def look(target, loc, lens):
        co.location = loc; co.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); cam.lens = lens
    scn.render.engine = "CYCLES"; scn.cycles.device = "CPU"; scn.cycles.use_denoising = True; scn.cycles.max_bounces = 4
    scn.view_settings.view_transform = "AgX"; scn.view_settings.look = "AgX - Medium High Contrast"
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.2); bme = bpy.data.meshes.new("bola"); bm.to_mesh(bme); bm.free()
    for p in bme.polygons: p.use_smooth = True
    ball = bpy.data.objects.new("bola", bme); scn.collection.objects.link(ball); ball.data.materials.append(mat("Bola", "#f7f7f7", 0.35))
    pm = mat("Panel", "#1b1b1f", 0.4)
    for k in range(12):
        a = k * 2.399; z = 1 - 2 * (k + 0.5) / 12; rr = math.sqrt(1 - z * z)
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.065); pme = bpy.data.meshes.new("p"); bm.to_mesh(pme); bm.free()
        pc = bpy.data.objects.new("p", pme); scn.collection.objects.link(pc); pc.data.materials.append(pm)
        pc.location = (0.19 * rr * math.cos(a), 0.19 * rr * math.sin(a), 0.19 * z); pc.scale = (1, 1, 0.35)
        pc.rotation_mode = "QUATERNION"; pc.rotation_quaternion = Vector((rr * math.cos(a), rr * math.sin(a), z)).to_track_quat("Z", "Y")
        pc.parent = ball
    def show_ball(v):
        ball.hide_render = not v
        for c in ball.children: c.hide_render = not v
    show_ball(False)
    if JOB in ("all", "stills"):
        scn.render.resolution_x, scn.render.resolution_y = 1100, 1400
        scn.cycles.samples = int(os.environ.get("SSAMP", "96"))
        rig.animation_data.action = actions["diam"][0]; scn.frame_set(1)
        for nm, loc in (("depan", (1.6, -3.6, 1.3)), ("samping", (3.9, -0.3, 1.2)), ("belakang", (-1.6, 3.6, 1.35))):
            look((0, 0, 0.95), loc, 50); scn.render.filepath = OUT + "/still_%s.png" % nm
            bpy.ops.render.render(write_still=True)
        look((0, -0.05, 1.6), (0.5, -1.4, 1.62), 70); scn.render.resolution_x, scn.render.resolution_y = 900, 900
        scn.render.filepath = OUT + "/still_wajah.png"; bpy.ops.render.render(write_still=True)
        print("STILLS")
    if JOB in ("all", "hands"):
        scn.render.resolution_x, scn.render.resolution_y = 640, 640
        scn.cycles.samples = int(os.environ.get("HSAMP", "24"))
        os.makedirs(OUT + "/tangan", exist_ok=True)
        shots = [("diam", 0.25), ("lari", 0.25), ("lari", 0.75), ("giring", 0.5), ("tendang", 0.32), ("tendang", 0.55), ("selebrasi", 0.32), ("selebrasi", 0.7)]
        for name, t in shots:
            act, n = actions[name]; rig.animation_data.action = act
            scn.frame_set(int(round(t * n)) + 1)
            dg = bpy.context.evaluated_depsgraph_get()
            for side, view in (("r", (-1.0, -1.0)), ("l", (1.0, -1.0))):
                pb = rig.pose.bones["hand_" + side]
                hp = rig.matrix_world @ ((pb.head + pb.tail) * 0.5)
                tgt = hp + Vector((0, 0, -0.01))
                d = Vector((view[0], view[1], 0.35)).normalized()
                look(tuple(tgt), tuple(tgt + d * 0.75), 50)
                scn.render.filepath = OUT + "/tangan/%s_%02d_%s.png" % (name, int(t * 100), side)
                bpy.ops.render.render(write_still=True)
            pb = rig.pose.bones["spine_03"]; cp = rig.matrix_world @ pb.head
            look(tuple(cp), tuple(cp + Vector((1.3, -2.2, 0.35))), 50)
            scn.render.filepath = OUT + "/tangan/%s_%02d_badan.png" % (name, int(t * 100))
            bpy.ops.render.render(write_still=True)
        print("HANDS")
    if JOB in ("all", "render"):
        scn.render.resolution_x, scn.render.resolution_y = 960, 720; scn.render.resolution_percentage = int(os.environ.get("PCT", "100"))
        scn.cycles.samples = int(os.environ.get("SAMP", "14"))
        look((0, -0.2, 0.9), (2.6, -3.9, 1.35), 42)
        os.makedirs(OUT + "/frames", exist_ok=True)

        # ---------------- effects (preview of the Godot particle presets)
        import random as _r
        _r.seed(11)
        def fxmat(name, hexcol, emit=0.0):
            m = bpy.data.materials.new(name); m.use_nodes = True
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Base Color"].default_value = (*srgb(hexcol), 1); b.inputs["Roughness"].default_value = 1.0
            if emit:
                b.inputs["Emission Color"].default_value = (*srgb(hexcol), 1); b.inputs["Emission Strength"].default_value = emit
            m.blend_method = "BLEND" if hasattr(m, "blend_method") else None
            return m
        def fxobj(name, m, sub=1, r=1.0):
            bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r); me2 = bpy.data.meshes.new(name); bm.to_mesh(me2); bm.free()
            for p in me2.polygons: p.use_smooth = True
            o = bpy.data.objects.new(name, me2); scn.collection.objects.link(o); o.data.materials.append(m); o.hide_render = True
            return o
        def set_alpha(o, a):
            o.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = max(0.0, min(1.0, a))
        puffs = [fxobj("debu", fxmat("Debu%d" % k, "#dfe3ea"), 2) for k in range(18)]
        trail = [fxobj("jejak", fxmat("Jejak%d" % k, "#fff6c8", 6.0), 1) for k in range(8)]
        btrail = [fxobj("jejakbola", fxmat("JejakBola%d" % k, "#dfefff", 1.2), 2) for k in range(8)]
        flash = fxobj("kilat", fxmat("Kilat", "#fff2a0", 9.0), 2)
        bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=False, segments=48, radius=1.0)
        rme = bpy.data.meshes.new("ring"); bm.to_mesh(rme); bm.free()
        ring = bpy.data.objects.new("cincin", rme); scn.collection.objects.link(ring); ring.data.materials.append(fxmat("Cincin", "#ffffff", 8.0))
        ring.modifiers.new("w", "WIREFRAME").thickness = 0.04; ring.hide_render = True
        conf_cols = ["#c8102e", "#ffffff", "#ffd640", "#c8102e", "#ffffff"]
        confetti = []
        for k in range(70):
            bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.025); cme = bpy.data.meshes.new("c"); bm.to_mesh(cme); bm.free()
            o = bpy.data.objects.new("confetti", cme); scn.collection.objects.link(o)
            o.data.materials.append(fxmat("Konfeti%d" % k, conf_cols[k % 5], 0.6)); o.hide_render = True
            confetti.append((o, _r.uniform(-1.4, 1.4), _r.uniform(-1.6, 0.8), _r.uniform(2.6, 3.4), _r.uniform(0, 6.28), _r.uniform(0.3, 0.55)))
        def hide_all():
            for o in puffs + trail + btrail + [flash, ring]: o.hide_render = True
            for c in confetti: c[0].hide_render = True
        def toe_at(fn, t, i):
            Pt = fn(t); J = ground_rig(A.skeleton(Pt), Pt); air = J["_air"]
            return J["toe%d" % i] + air, J["ank%d" % i] + air
        hist = []
        def fx_update(name, fn, f, n, loop, t):
            hide_all()
            if name in ("lari", "sprint", "giring"):
                events = []
                for rep in range(-1, 4):
                    for ct, i in ((0.02, 0), (0.52, 1)):
                        events.append(((rep + ct) * n, i, ct))
                k = 0
                for f0, i, ct in events:
                    age = (f - f0) / 13.0
                    if 0 <= age <= 1 and k + 3 <= len(puffs):
                        toe, ank = toe_at(fn, ct, i)
                        for j in range(3):
                            o = puffs[k]; k += 1
                            off = Vector(((j - 1) * 0.07, 0.05 + 0.04 * j, 0))
                            o.location = Vector((toe.x, toe.y, 0.03)) + off * (0.6 + age) + Vector((0, 0.12 * age, 0.07 * age))
                            sc = 0.035 + 0.09 * age ** 0.7; o.scale = (sc, sc, sc * 0.75)
                            set_alpha(o, 0.6 * (1 - age) ** 1.5); o.hide_render = False
            if name == "tendang":
                # plant-foot dust
                age = (t - 0.33) * n / 13.0
                if 0 <= age <= 1:
                    toe, _ = toe_at(fn, 0.33, 0)
                    for j in range(4):
                        o = puffs[j]; o.location = Vector((toe.x + (j - 1.5) * 0.08, toe.y + 0.05, 0.03 + 0.06 * age))
                        sc = 0.04 + 0.1 * age ** 0.7; o.scale = (sc, sc, sc * 0.7); set_alpha(o, 0.55 * (1 - age) ** 1.5); o.hide_render = False
                # swoosh trail of the kicking foot
                if 0.33 <= t <= 0.6:
                    for j, o in enumerate(trail):
                        tj = t - j * 0.012
                        if tj < 0.33: continue
                        toe, _ = toe_at(fn, tj, 1)
                        o.location = toe; sc = 0.05 * (1 - j / len(trail)); o.scale = (sc, sc, sc)
                        set_alpha(o, 0.8 * (1 - j / len(trail)) * (1 - max(0, t - 0.5) / 0.1)); o.hide_render = False
                # impact flash + ring
                age = (t - 0.42) * n / 7.0
                if 0 <= age <= 1:
                    flash.location = ball.location.copy() + Vector((0.0, 0.12, 0.0)); sc = 0.06 + 0.16 * age; flash.scale = (sc, sc, sc)
                    set_alpha(flash, 0.7 * (1 - age) ** 2); flash.hide_render = False
                    ring.location = ball.location.copy(); ring.rotation_euler = (math.pi / 2, 0, 0); rs = 0.15 + 0.6 * age
                    ring.scale = (rs, rs, rs); set_alpha(ring, 1 - age); ring.hide_render = False
                # ball trail
                if t > 0.42:
                    hist.append(ball.location.copy())
                    for j, o in enumerate(btrail):
                        if len(hist) > j + 2:
                            o.location = hist[-(j + 3)]; sc = 0.12 * (1 - j / len(btrail)); o.scale = (sc, sc, sc)
                            set_alpha(o, 0.3 * (1 - j / len(btrail))); o.hide_render = False
                else:
                    hist.clear()
            if name == "selebrasi":
                if t >= 0.28:
                    dt = (t - 0.28) * n / 30.0
                    for o, x, y, z0, rot, fall in confetti:
                        o.location = (x + 0.15 * math.sin(dt * 3 + rot), y, z0 - fall * dt * 1.6)
                        o.rotation_euler = (rot + dt * 4, rot * 0.5 + dt * 3, rot)
                        o.hide_render = o.location[2] < 0.02
                age = (t - 0.28) * n / 10.0
                if 0 <= age <= 1:
                    ring.location = (0, 0, 0.05); ring.rotation_euler = (0, 0, 0); rs = 0.3 + 1.3 * age
                    ring.scale = (rs, rs, rs); set_alpha(ring, 1 - age); ring.hide_render = False
        TEST = os.environ.get("TEST")
        ONLY = os.environ.get("ONLY", "")
        for name, fn, n, loop in A.ANIMS:
            if ONLY and name not in ONLY.split(","): continue
            act, n = actions[name]; rig.animation_data.action = act
            reps = {"diam": 1, "jalan": 2, "lari": 3, "sprint": 3, "giring": 3, "tendang": 1, "selebrasi": 1}[name]
            total = n * reps if loop else n + 12
            show_ball(name in ("giring", "tendang"))
            if name == "selebrasi": look((0, -0.2, 1.05), (2.9, -4.4, 1.5), 40)
            elif os.environ.get("SIDE"): look((0, 0, 0.85), (5.2, 0.0, 1.0), 42)
            else: look((0, -0.2, 0.9), (2.6, -3.9, 1.35), 42)
            fr = range(total) if not TEST else [int(total * k / int(TEST)) for k in range(int(TEST))]
            for f in fr:
                scn.frame_set((f % n) + 1 if loop else min(f, n) + 1)
                t = (f % n) / n if loop else min(f / n, 1.0)
                if name == "giring":
                    Jt = ground_rig(A.skeleton(A.pose_dribble(A.TOUCH_T)))
                    base = -Jt["toe1"].y + 0.13; bx = Jt["toe1"].x - 0.02
                    u = (t - A.TOUCH_T) % 1.0; fwd = base + 0.33 * math.sin(math.pi * u) ** 0.8
                    ball.location = (bx, -fwd, 0.2); ball.rotation_euler = (-(f / n) * 2 * math.pi * 1.3, 0, 0)
                elif name == "tendang":
                    Jt = ground_rig(A.skeleton(A.pose_kick(0.42)))
                    bx, by = Jt["toe1"].x + 0.02, Jt["toe1"].y - 0.1
                    if t < 0.42: ball.location = (bx, by, 0.2); ball.rotation_euler = (0, 0, 0)
                    else:
                        s = (t - 0.42) * n / 30
                        ball.location = (bx - 0.4 * s, by - 14 * s, 0.2 + 4 * s - 4.9 * s * s); ball.rotation_euler = (-s * 40, 0, 0)
                fx_update(name, fn, f, n, loop, t)
                scn.render.filepath = OUT + "/frames/%s_%03d.png" % (name, f)
                bpy.ops.render.render(write_still=True)
            print("ANIM", name, total)
print("DONE")
