"""Pratinjau garis (stick figure) trik: tampak samping per bingkai + tampak atas. python trick_preview.py OUTDIR"""
import sys, math
sys.path.insert(0, "/home/user/scripts")
import bpy
import anim_lib as A
A.PEL_H, A.HIPDZ, A.THIGH, A.SHIN = 0.971, 0.02, 0.452, 0.461
A.NEUTRAL["spread"] = 0.111
import tricks as T
from PIL import Image, ImageDraw
OUT = sys.argv[1]
LINKS = [("pel", "waist"), ("waist", "chest"), ("chest", "neck"), ("neck", "head"), ("head", "crown"),
         ("pel", "hip0"), ("hip0", "knee0"), ("knee0", "ank0"), ("ank0", "toe0"), ("pel", "hip1"), ("hip1", "knee1"), ("knee1", "ank1"), ("ank1", "toe1"),
         ("chest", "sh0"), ("sh0", "el0"), ("el0", "wr0"), ("chest", "sh1"), ("sh1", "el1"), ("el1", "wr1")]

def joints(tr, t):
    P = T.pose(tr, t)
    J = A.skeleton(P)
    rx, ry, ryaw = T.channel(tr["keys"], "root", t)
    c, s = math.cos(ryaw), math.sin(ryaw)
    out = {}
    for k, v in J.items():
        if k.startswith("_"): continue
        f, l, z = -v.y, v.x, v.z
        out[k] = (rx + c * f - s * l, ry + s * f + c * l, z + J["_air"].z)
    return out

def col(i):  # kiri biru, kanan merah
    return (40, 110, 230) if i == "0" else (220, 50, 40)

for tr in T.TRICKS:
    n = int(round(tr["dur"] * T.FPS))
    step = 3
    fr = list(range(0, n + 1, step))
    W, H, S = max(130 * len(fr), 900), 1000, 240
    im = Image.new("RGB", (W, H), (245, 245, 240)); d = ImageDraw.Draw(im)
    for idx, f in enumerate(fr):
        t = f / T.FPS
        J = joints(tr, t); b = T.ball_at(tr["ball"], t)
        ox = 65 + idx * 130
        rr = T.channel(tr["keys"], "root", t)
        def sp(p):  # tampak serong 3/4 dari depan-kanan, dipusatkan di pinggul
            x, y, z = p[0] - rr[0], p[1] - rr[1], p[2]
            a = math.radians(-55)
            u = x * math.sin(-a) + y * math.cos(-a) * -1.0
            dep = x * math.cos(-a) - y * math.sin(-a) * -1.0
            return (ox + u * S * 0.6, 470 - z * S * 0.95 + dep * S * 0.12)
        def fp(p):  # depan (dari depan pemain): kiri dunia ke kanan gambar
            return (ox - p[1] * S * 0.55, 740 - p[2] * S * 0.95 * 0.0 - 0)
        d.line([(ox - 60, 470), (ox + 60, 470)], fill=(150, 150, 150))
        for a, bb in LINKS:
            c = col(a[-1]) if a[-1] in "01" else (col(bb[-1]) if bb[-1] in "01" else (30, 30, 30))
            d.line([sp(J[a]), sp(J[bb])], fill=c, width=3)
        bx, by = sp(b); r = T.R_B * S * 0.95
        d.ellipse([bx - r, by - r, bx + r, by + r], outline=(0, 0, 0), width=2)
        d.text((ox - 20, 480), "%.2f" % t, fill=(0, 0, 0))
    # tampak atas di bawah
    S2 = 300; cx, cy = 120, 760
    def tp(p): return (cx + p[0] * S2, cy - p[1] * S2)
    for f in range(0, n + 1):
        t = f / T.FPS; J = joints(tr, t); b = T.ball_at(tr["ball"], t)
        k = f / n
        for i in "01":
            x, y = tp(J["ank" + i]); c = col(i)
            c = tuple(int(cc * (0.4 + 0.6 * k) + 245 * (0.6 - 0.6 * k)) for cc in c)
            d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=c)
        x, y = tp(b); d.ellipse([x - 4, y - 4, x + 4, y + 4], outline=(0, 0, 0))
        x, y = tp(J["pel"]); d.point((x, y), fill=(0, 150, 0))
        if f % 3 == 0:
            x2, y2 = tp((J["pel"][0] + 0.15 * math.cos(T.channel(tr["keys"], "root", t)[2]), J["pel"][1] + 0.15 * math.sin(T.channel(tr["keys"], "root", t)[2]), 0))
            d.line([(x, y), (x2, y2)], fill=(0, 150, 0))
    d.text((10, 10), tr["name"], fill=(0, 0, 0))
    im.save("%s/%s.png" % (OUT, tr["name"]))
    print("ok", tr["name"], n)
