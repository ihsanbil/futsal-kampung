"""Arena hasil bake_latar.gd dijadikan latar menu: redup, sedikit kabur, sorot biru di kiri dan jingga di kanan.
python3 tools/olah_latar.py arena.png assets/menu/latar.jpg"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
W, H = 2000, 960
im = Image.open(sys.argv[1]).convert("RGB").resize((W, H), Image.LANCZOS)
im = Image.composite(im.filter(ImageFilter.GaussianBlur(5)), im.filter(ImageFilter.GaussianBlur(2.2)),
                     Image.fromarray((np.clip(np.abs(np.linspace(-1, 1, H)) * 1.3, 0, 1) * 255).astype("uint8")[:, None].repeat(W, 1)))
a = np.asarray(im).astype("float32") / 255
lum = (a @ np.array([.3, .59, .11], "float32"))[..., None]
a = a * 0.34 + lum * np.array([.50, .68, .92], "float32") * 0.66          # sebagian besar jadi satu rona biru baja
y, x = np.mgrid[0:H, 0:W].astype("float32")
u, v = x / W, y / H
a *= (0.62 - 0.30 * np.abs(v - .5))[..., None]
a *= (1 - .45 * np.clip(np.hypot((u - .5) * 1.25, (v - .55) * 1.1), 0, 1) ** 1.5)[..., None]
biru, jingga = np.array([.10, .62, .95], "float32"), np.array([1., .38, .12], "float32")
a += (np.exp(-((u - .10) ** 2 / .06 + (v - .40) ** 2 / .16)) * .13)[..., None] * biru
a += (np.exp(-((u - .92) ** 2 / .05 + (v - .42) ** 2 / .16)) * .11)[..., None] * jingga
def sorot(cx, cy, arah, lebar, warna, kuat):          # corong cahaya dari rangka atap
    global a
    dx, dy = u - cx, (v - cy) * H / W
    t = dx * np.sin(arah) + dy * np.cos(arah)
    s = dx * np.cos(arah) - dy * np.sin(arah)
    k = np.where(t > 0, np.exp(-(s / (.008 + np.clip(t, 0, 9) * lebar)) ** 2) * np.exp(-t * 4.2), 0)
    a += (k * kuat)[..., None] * warna
putih = np.array([.62, .85, 1.], "float32")
for cx, ar in [(.290, .55), (.305, .25), (.320, -.02)]:
    sorot(cx, .10, ar, .16, putih, .20)
hangat = np.array([1., .72, .50], "float32")
for cx, ar in [(.710, -.55), (.695, -.25), (.680, .02)]:
    sorot(cx, .10, ar, .16, hangat, .17)
im = Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"))
lampu = Image.new("RGB", (W, H))
d = ImageDraw.Draw(lampu)
for cx, w in [(.305, (190, 230, 255)), (.695, (255, 215, 180))]:
    for i in range(3):
        for j in range(4):
            px, py = cx * W + (j - 1.5) * 17 + i * 5, .10 * H + i * 15 + (j - 1.5) * (4 if cx < .5 else -4)
            d.ellipse([px - 5, py - 5, px + 5, py + 5], fill=w)
b = np.asarray(im).astype("float32") + np.asarray(lampu.filter(ImageFilter.GaussianBlur(1.2))) + np.asarray(lampu.filter(ImageFilter.GaussianBlur(16))) * 1.6
# garis segitiga tipis di kedua sudut
g = Image.new("L", (W, H))
d = ImageDraw.Draw(g)
s = 74
for k in range(-14, 40):
    d.line([(k * s, 0), (k * s + H, H)], fill=60)
    d.line([(k * s + H, 0), (k * s, H)], fill=60)
for k in range(0, 40):
    d.line([(k * s, 0), (k * s, H)], fill=36)
m = np.clip((np.abs(u - .5) - .36) * 6, 0, 1) * np.clip(np.where(u < .5, v - .45, .62 - v) * 3, 0, 1)
gw = np.where((u < .5)[..., None], np.array([60, 170, 230.]), np.array([240, 130, 70.]))
b += (np.asarray(g) / 255. * m)[..., None] * gw * 1.1
rng = np.random.default_rng(3)
b += rng.normal(0, 1.6, (H, W, 1))          # butiran halus supaya gradasinya tidak bergaris
Image.fromarray(np.clip(b, 0, 255).astype("uint8")).save(sys.argv[2], quality=86)
