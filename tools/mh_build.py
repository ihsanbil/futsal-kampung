"""Pemain manusia dari aset MakeHuman (CC0): base mesh hm08 + target makro pria muda atletis,
bobot default MakeHuman digabung ke nama tulang Quaternius, diputar ke T-pose, diekspor glTF.
Usage: python mh_build.py -- OUT.glb [muscle weight height seed]"""
import bpy, bmesh, json, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix

D = "/home/user/mh/data"
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
MUSCLE = float(args[1]) if len(args) > 1 else 0.68
WEIGHT = float(args[2]) if len(args) > 2 else 0.45
HEIGHT = float(args[3]) if len(args) > 3 else 0.58
SEED = int(args[4]) if len(args) > 4 else 1
TARGET_H = float(os.environ.get("TINGGI", "1.78"))

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

# ------------------------------------------------------------------ base mesh
V, VT, F = [], [], []          # F: (group, [(vi, ti)])
grp = None
for line in open(D + "/3dobjs/base.obj"):
    if line.startswith("v "):
        V.append([float(x) for x in line.split()[1:4]])
    elif line.startswith("vt "):
        VT.append([float(x) for x in line.split()[1:3]])
    elif line.startswith("g "):
        grp = line.split()[1]
    elif line.startswith("f "):
        F.append((grp, [tuple(int(x) - 1 for x in t.split("/")[:2]) for t in line.split()[1:]]))
V = np.array(V)

# ------------------------------------------------------------------ targets
def target(path, w):
    if w <= 0: return
    for line in open(path):
        if line[:1] in "#\n" or not line.strip(): continue
        p = line.split()
        V[int(p[0])] += w * np.array([float(p[1]), float(p[2]), float(p[3])])

def blend3(v):   # 0..1 -> (min, average, max) weights
    if v < 0.5: return {"min": (0.5 - v) * 2, "average": v * 2}
    return {"average": (1 - v) * 2, "max": (v - 0.5) * 2}
md = D + "/targets/macrodetails/"
for m, wm in blend3(MUSCLE).items():
    for w, ww in blend3(WEIGHT).items():
        target(md + "universal-male-young-%smuscle-%sweight.target" % (m, w), wm * ww)
if HEIGHT > 0.5:
    target(md + "height/male-young-averagemuscle-averageweight-maxheight.target", (HEIGHT - 0.5) * 2)
else:
    target(md + "height/male-young-averagemuscle-averageweight-minheight.target", (0.5 - HEIGHT) * 2)
target(md + "proportions/male-young-averagemuscle-averageweight-idealproportions.target", 1.0)
RACE = os.environ.get("RAS", "asian:0.6,caucasian:0.25,african:0.15")
for item in RACE.split(","):
    r_, w_ = item.split(":"); target(md + "%s-male-young.target" % r_, float(w_))
extra = os.environ.get("TARGETS", "")   # "path:w,path:w" (target wajah tambahan)
for item in filter(None, extra.split(",")):
    p, w = item.rsplit(":", 1); target(D + "/targets/" + p, float(w))

# ------------------------------------------------------------------ joints (MakeHuman space)
skel = json.load(open(D + "/rigs/default.mhskel"))
def jp(n):
    idx = skel["joints"][n]
    return V[idx].mean(axis=0)

# MakeHuman: y up, z ke depan, satuan desimeter -> Blender: z up, -y ke depan, meter
lowest = V[:, 1].min()
def to_b(p):
    return Vector((p[0] * 0.1, -p[2] * 0.1, (p[1] - lowest) * 0.1))

# ------------------------------------------------------------------ mesh objects
keep = {"body": "Pemain", "helper-l-eye": "Mata", "helper-r-eye": "Mata"}
def build(name, groups):
    faces = [f for f in F if f[0] in groups]
    used = sorted({vi for _, f in faces for vi, _ in f})
    remap = {vi: k for k, vi in enumerate(used)}
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_b(V[vi]) for vi in used], [], [[remap[vi] for vi, _ in f] for _, f in faces])
    uv = me.uv_layers.new(name="UV")
    li = 0
    for _, f in faces:
        for vi, ti in f:
            uv.data[li].uv = VT[ti] if ti >= 0 else (0, 0); li += 1
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o)
    return o, used
body, body_v = build("Pemain", {"body"})
_b = bmesh.new(); _b.from_mesh(body.data)
_dbl = bmesh.ops.find_doubles(_b, verts=_b.verts, dist=1e-5)["targetmap"]
print("DOUBLES", len(_dbl))
_b.free()
eyes, eye_v = build("Mata", {"helper-l-eye", "helper-r-eye"})

# ------------------------------------------------------------------ armature with Quaternius names
def side_of(n): return "_l" if n.endswith(".L") else ("_r" if n.endswith(".R") else "")
def qname(n):
    s = side_of(n); b = n[:-2] if s else n
    if b in ("root", "pelvis", "spine05"): return "pelvis"
    if b == "spine04": return "spine_01"
    if b == "spine03": return "spine_02"
    if b in ("spine02", "spine01", "breast"): return "spine_03"
    if b.startswith("neck"): return "neck_01"
    if b in ("clavicle", "shoulder01"): return "clavicle" + s
    if b.startswith("upperarm"): return "upperarm" + s
    if b.startswith("lowerarm"): return "lowerarm" + s
    if b in ("wrist",) or b.startswith("metacarpal"): return "hand" + s
    if b.startswith("finger"):
        k, j = b[6:].split("-")
        return "%s_%02d%s" % ({"1": "thumb", "2": "index", "3": "middle", "4": "ring", "5": "pinky"}[k], int(j), s)
    if b.startswith("upperleg"): return "thigh" + s
    if b.startswith("lowerleg"): return "calf" + s
    if b == "foot": return "foot" + s
    if b.startswith("toe"): return "ball" + s
    return "Head"

def H(n): return to_b(jp(n + "____head"))
def T(n): return to_b(jp(n + "____tail"))
bones = {}   # name: (head, tail, parent)
hipL, hipR = H("upperleg01.L"), H("upperleg01.R")
pel_h = (hipL + hipR) / 2 + Vector((0, 0, -0.02))
bones["root"] = (Vector((0, 0, 0)), Vector((0, 0.3, 0)), None)
bones["pelvis"] = (pel_h, H("spine04"), "root")
bones["spine_01"] = (H("spine04"), H("spine03"), "pelvis")
bones["spine_02"] = (H("spine03"), H("spine02"), "spine_01")
bones["spine_03"] = (H("spine02"), H("neck01"), "spine_02")
bones["neck_01"] = (H("neck01"), H("head"), "spine_03")
bones["Head"] = (H("head"), T("head"), "neck_01")
for S, s in ((".L", "_l"), (".R", "_r")):
    bones["clavicle" + s] = (H("clavicle" + S), H("upperarm01" + S), "spine_03")
    bones["upperarm" + s] = (H("upperarm01" + S), H("lowerarm01" + S), "clavicle" + s)
    bones["lowerarm" + s] = (H("lowerarm01" + S), H("wrist" + S), "upperarm" + s)
    bones["hand" + s] = (H("wrist" + S), T("wrist" + S), "lowerarm" + s)
    for k, fn in (("1", "thumb"), ("2", "index"), ("3", "middle"), ("4", "ring"), ("5", "pinky")):
        par = "hand" + s
        for j in (1, 2, 3):
            mh = "finger%s-%d%s" % (k, j, S)
            bn = "%s_%02d%s" % (fn, j, s)
            bones[bn] = (H(mh), T(mh), par); par = bn
        h3, t3 = bones[par][0], bones[par][1]
        bones["%s_04_leaf%s" % (fn, s)] = (t3, t3 + (t3 - h3) * 0.8, par)
    bones["thigh" + s] = (H("upperleg01" + S), H("lowerleg01" + S), "pelvis")
    bones["calf" + s] = (H("lowerleg01" + S), H("foot" + S), "thigh" + s)
    bones["foot" + s] = (H("foot" + S), H("toe1-1" + S) * 0.0 + T("foot" + S), "calf" + s)
    toe = to_b(jp("toe3-3" + S + "____tail")) if ("toe3-3" + S + "____tail") in skel["joints"] else T("foot" + S)
    ball_h = T("foot" + S)
    bones["ball" + s] = (ball_h, Vector((ball_h.x, toe.y, ball_h.z)), "foot" + s)
    bh, bt = bones["ball" + s][:2]
    bones["ball_leaf" + s] = (bt, bt + (bt - bh), "ball" + s)

arm = bpy.data.armatures.new("Rig"); rig = bpy.data.objects.new("Rig", arm); scn.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
for n, (h, t, p) in bones.items():
    eb = arm.edit_bones.new(n); eb.head = h; eb.tail = t if (t - h).length > 1e-4 else h + Vector((0, 0, 0.02))
for n, (h, t, p) in bones.items():
    if p: arm.edit_bones[n].parent = arm.edit_bones[p]
for n in ("spine_01", "spine_02", "spine_03", "neck_01", "Head"):
    arm.edit_bones[n].use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")

# ------------------------------------------------------------------ weights
W = json.load(open(D + "/rigs/default_weights.mhw"))["weights"]
def add_weights(o, used):
    remap = {vi: k for k, vi in enumerate(used)}
    acc = {}
    for mhb, lst in W.items():
        q = qname(mhb)
        for vi, w in lst:
            if vi in remap:
                acc.setdefault(q, {}).setdefault(remap[vi], 0.0)
                acc[q][remap[vi]] += w
    for q, d in acc.items():
        g = o.vertex_groups.new(name=q)
        for k, w in d.items(): g.add([k], w, "REPLACE")
    mdf = o.modifiers.new("rig", "ARMATURE"); mdf.object = rig
    o.parent = rig
add_weights(body, body_v)
eg = eyes.vertex_groups.new(name="Head"); eg.add(list(range(len(eyes.data.vertices))), 1.0, "REPLACE")
eyes.modifiers.new("rig", "ARMATURE").object = rig; eyes.parent = rig

# ------------------------------------------------------------------ pose to T-pose, then apply as rest
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="POSE")
def aim(bn, want):
    bpy.context.view_layer.update()
    pb = rig.pose.bones[bn]
    cur = (pb.tail - pb.head).normalized()
    q = cur.rotation_difference(want.normalized())
    M = pb.matrix.copy(); hd = M.translation.copy()
    pb.matrix = Matrix.Translation(hd) @ q.to_matrix().to_4x4() @ Matrix.Translation(-hd) @ M
    bpy.context.view_layer.update()
for s, sx in (("_l", 1), ("_r", -1)):
    aim("upperarm" + s, Vector((sx, 0.03, -0.02)))
    aim("lowerarm" + s, Vector((sx, -0.02, 0.0)))
    aim("hand" + s, Vector((sx, -0.03, -0.02)))
    aim("thigh" + s, Vector((0.02 * sx, 0.0, -1)))
    aim("calf" + s, Vector((0.0, 0.035, -1)))
bpy.ops.object.mode_set(mode="OBJECT")
for o in (body, eyes):
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="rig")
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="POSE")
bpy.ops.pose.armature_apply(selected=False)
bpy.ops.object.mode_set(mode="OBJECT")
for o in (body, eyes):
    o.modifiers.new("rig", "ARMATURE").object = rig

# feet back on the floor, uniform scale to target height
zs = [v.co.z for v in body.data.vertices]
lo, hi = min(zs), max(zs)
k = TARGET_H / (hi - lo)
for o in (body, eyes):
    for v in o.data.vertices: v.co = Vector((v.co.x * k, v.co.y * k, (v.co.z - lo) * k))
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
for eb in arm.edit_bones:
    eb.head = Vector((eb.head.x * k, eb.head.y * k, (eb.head.z - lo) * k)); eb.tail = Vector((eb.tail.x * k, eb.tail.y * k, (eb.tail.z - lo) * k))
# roll: palms down for hands/fingers (same convention as Quaternius rest, roll is not used by the retarget)
bpy.ops.object.mode_set(mode="OBJECT")

# ------------------------------------------------------------------ materials: skin texture painted in UV space, eyes
def srgb(h):
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c]
SKIN = os.environ.get("KULIT", "#c58c64")
rng = np.random.default_rng(SEED)
S = 1024
img = np.zeros((S, S, 3), np.float32)
base = np.array([int(SKIN[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)
img[:] = base
noise = rng.normal(0, 1, (S // 8, S // 8)).astype(np.float32)
noise = np.kron(noise, np.ones((8, 8), np.float32))
img *= (1 + 0.025 * noise[..., None])
# per-face tint by 3D region (eyebrows, lips, eyelids), rasterised into the UV map
me = body.data
hd = rig.data.bones["Head"]
head_c = hd.head_local
eyeL = Vector(eyes.data.vertices[0].co)  # placeholder
ev = [v.co for v in eyes.data.vertices]
eL = sum((c for c in ev if c.x > 0), Vector()) / max(1, sum(1 for c in ev if c.x > 0))
eR = sum((c for c in ev if c.x < 0), Vector()) / max(1, sum(1 for c in ev if c.x < 0))
eye_r = max((c - eL).length for c in ev if c.x > 0)
front_y = min(v.co.y for v in me.vertices if v.co.z > eL.z - 0.12)
JANGGUT = float(os.environ.get("JANGGUT", "0"))
def paint_val(c):
    out = {}
    if c.y > eL.y + 0.03 or c.z < eL.z - 0.13:
        return out
    for e in (eL, eR):
        u = (abs(c.x) - abs(e.x)) / eye_r          # + ke luar
        v = (c.z - e.z) / eye_r
        if -1.45 < u < 1.95 and c.y < e.y + 0.012:
            v0 = 1.62 + 0.22 * math.cos(max(-1.4, min(1.9, u)) * 1.1) - 0.1 * max(0.0, u - 1.0)
            th = 0.26 - 0.07 * max(0.0, u)
            a = max(0.0, 1 - abs(v - v0) / th)
            env = min(1.0, (u + 1.45) / 0.35, (1.95 - u) / 0.6)
            out["alis"] = max(out.get("alis", 0.0), min(1.0, a * 1.6) * env)
        if abs(u) < 1.1 and 0.62 < v < 1.15 and c.y < e.y:
            out["kelopak"] = max(out.get("kelopak", 0.0), 0.5 * (1 - abs(v - 0.88) / 0.27))
    mid = (eL + eR) / 2
    mz = mid.z - 0.085
    if JANGGUT > 0 and c.y < mid.y + 0.035:
        # janggut tipis: rahang, dagu dan atas bibir
        dz = c.z - mz
        jaw = (-0.075 < dz < 0.03 and abs(c.x) < 0.07 and not (abs(c.x) < 0.03 and abs(dz) < 0.012)) or (0.009 < dz < 0.022 and abs(c.x) < 0.028)
        if jaw:
            out["janggut"] = JANGGUT * min(1.0, (0.075 - abs(c.x)) / 0.02)
    q = (c.x / 0.026) ** 2 + ((c.z - mz) / 0.011) ** 2
    if q < 1 and c.y < mid.y:
        out["bibir"] = min(1.0, (1 - q) * 1.8)
    return out
TINT = {"janggut": np.array(srgb("#2a211c"), np.float32), "alis": np.array(srgb("#24180f"), np.float32), "kelopak": base * 0.8, "bibir": np.array([0.6, 0.34, 0.31], np.float32) * (base / base.max())}
PV = [paint_val(v.co) for v in me.vertices]
uvl = me.uv_layers[0].data
def raster(tri_uv, vals, col, amax):
    p = np.array(tri_uv) * (S - 1)
    p[:, 1] = (S - 1) - p[:, 1]
    x0, y0 = np.floor(p.min(0)).astype(int); x1, y1 = np.ceil(p.max(0)).astype(int)
    x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, S - 1), min(y1, S - 1)
    if x1 < x0 or y1 < y0: return
    ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1]
    (ax, ay), (bx, by), (cx, cy) = p
    det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(det) < 1e-9: return
    l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / det
    l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / det
    l3 = 1 - l1 - l2
    m = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
    a = (l1 * vals[0] + l2 * vals[1] + l3 * vals[2])[m][:, None] * amax
    img[ys[m], xs[m]] = img[ys[m], xs[m]] * (1 - a) + col * a
tinted = {}
for poly in me.polygons:
    vs = list(poly.vertices)
    keys = set().union(*(PV[v].keys() for v in vs))
    if not keys: continue
    lis = list(poly.loop_indices)
    for key in keys:
        tinted[key] = tinted.get(key, 0) + 1
        for k2 in range(1, len(vs) - 1):
            tri = (0, k2, k2 + 1)
            raster([tuple(uvl[lis[t]].uv) for t in tri], [PV[vs[t]].get(key, 0.0) for t in tri], TINT[key],
                   {"alis": 0.85, "kelopak": 0.5, "bibir": 0.55, "janggut": 1.0}[key])
print("TINT", tinted)
# soften
from PIL import Image, ImageFilter
pim = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
skin_png = os.path.splitext(OUT)[0] + "_kulit.png"
pim.save(skin_png)
m = bpy.data.materials.new("Kulit"); m.use_nodes = True
bs = m.node_tree.nodes["Principled BSDF"]
tex = m.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = bpy.data.images.load(skin_png)
m.node_tree.links.new(tex.outputs["Color"], bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value = 0.55
bs.inputs["Subsurface Weight"].default_value = 0.08
body.data.materials.append(m)

# eyes: planar UV from the front + small iris texture
E = 128; ei = np.ones((E, E, 3), np.float32) * np.array(srgb("#efe9e2"), np.float32)
yy, xx = np.mgrid[0:E, 0:E]; r = np.hypot(xx - E / 2, yy - E / 2) / (E / 2)
iris = np.array(srgb("#4a2e1a"), np.float32)
ei[r < 0.3] = iris; ei[r < 0.13] = np.array([0.01, 0.01, 0.01], np.float32)
eye_png = os.path.splitext(OUT)[0] + "_mata.png"
Image.fromarray((ei * 255).astype(np.uint8)).save(eye_png)
uv = eyes.data.uv_layers[0].data
for poly in eyes.data.polygons:
    for li in poly.loop_indices:
        c = eyes.data.vertices[eyes.data.loops[li].vertex_index].co
        e = eL if c.x > 0 else eR
        uv[li].uv = (0.5 + (c.x - e.x) / (eye_r * 2.0), 0.5 + (c.z - e.z) / (eye_r * 2.0))
me2 = bpy.data.materials.new("Mata"); me2.use_nodes = True
b2 = me2.node_tree.nodes["Principled BSDF"]; t2 = me2.node_tree.nodes.new("ShaderNodeTexImage"); t2.image = bpy.data.images.load(eye_png)
me2.node_tree.links.new(t2.outputs["Color"], b2.inputs["Base Color"]); b2.inputs["Roughness"].default_value = 0.15
eyes.data.materials.append(me2)

info = {"height": TARGET_H, "pelvis": list(rig.data.bones["pelvis"].head_local),
        "thigh": rig.data.bones["thigh_l"].length, "calf": rig.data.bones["calf_l"].length,
        "hip": list(rig.data.bones["thigh_l"].head_local), "verts": len(body.data.vertices),
        "eye": list(eL), "eye_r": eye_r, "front_y": front_y}
print("INFO", json.dumps(info))
json.dump(info, open(os.path.splitext(OUT)[0] + "_info.json", "w"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLTF_SEPARATE" if OUT.endswith(".gltf") else "GLB", use_selection=True, export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(OUT)[0] + ".blend")
print("DONE")
