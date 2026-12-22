"""Pratinjau trik dengan model asli (Workbench, cepat). python trick_render.py BLEND TRIKJSON OUTDIR [nama,...]"""
import bpy, json, sys, math, os, bmesh
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
BLEND, TJ, OUT = args[0], args[1], args[2]
ONLY = args[3].split(",") if len(args) > 3 else None
bpy.ops.wm.open_mainfile(filepath=BLEND)
scn = bpy.context.scene
rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
tops = [o for o in bpy.data.objects if o.parent is None and o.type in ("ARMATURE", "MESH")]
data = json.load(open(TJ))
scn.render.engine = "CYCLES"; scn.cycles.device = "CPU"; scn.cycles.samples = int(os.environ.get("SAMP", "8"))
scn.cycles.use_denoising = True; scn.cycles.max_bounces = 2
scn.view_settings.view_transform = "AgX"
world = bpy.data.worlds.new("w"); scn.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
sun = bpy.data.lights.new("s", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("s", sun); scn.collection.objects.link(so)
so.rotation_euler = (0.7, 0.3, 0.6)
scn.render.resolution_x, scn.render.resolution_y = 300, 420
bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.11); me = bpy.data.meshes.new("bola"); bm.to_mesh(me); bm.free()
ball = bpy.data.objects.new("bola", me); scn.collection.objects.link(ball)
def _m(name, rgb):
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*rgb, 1); return m
ball.data.materials.append(_m("b", (1, 0.75, 0.05)))
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=20, y_segments=20, size=6); me2 = bpy.data.meshes.new("lantai"); bm.to_mesh(me2); bm.free()
fl = bpy.data.objects.new("lantai", me2); scn.collection.objects.link(fl)
fl.data.materials.append(_m("f", (0.12, 0.25, 0.55)))
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); scn.collection.objects.link(co); scn.camera = co; cam.lens = 40
def W(f, l, z): return Vector((l, -f, z))
from PIL import Image
for o in tops: o.rotation_mode = "XYZ"
for name, d in data.items():
    if ONLY and name not in ONLY: continue
    act = bpy.data.actions.get(name)
    rig.animation_data.action = act
    n = len(d["root"]) - 1
    tiles = []
    for f in range(0, n + 1, 2):
        rx, ry, ryaw = d["root"][f]
        for o in tops:
            o.location = W(rx, ry, 0); o.rotation_euler = (0, 0, ryaw)
        bx, by, bz = d["ball"][f]; ball.location = W(bx, by, bz)
        scn.frame_set(f + 1)
        # kamera serong depan-kanan, mengikuti titik tengah awal trik
        tgt = W(0.5 * (rx + bx), 0.5 * (ry + by), 0.55)
        co.location = tgt + Vector((-1.75, -1.5, 0.75))
        co.rotation_euler = (tgt - co.location).to_track_quat("-Z", "Y").to_euler()
        fp = "/tmp/_tr_%03d.png" % f
        scn.render.filepath = fp; bpy.ops.render.render(write_still=True)
        tiles.append(fp)
    ims = [Image.open(p) for p in tiles]
    cols = min(len(ims), 9); rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * 300, rows * 420), (255, 255, 255))
    for i, im in enumerate(ims): sheet.paste(im, ((i % cols) * 300, (i // cols) * 420))
    sheet.save(os.path.join(OUT, name + ".png")); print("SHEET", name)
