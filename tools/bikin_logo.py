"""Logo menu (assets/menu/logo.png, latar tembus), gambar pertama saat game dibuka (assets/menu/pembuka.png), dan latar
bilah pemuatan (assets/menu/muat.jpg) dari gambar pemilik, tools/logo_asli.jpg dan tools/muat_asli.jpg.
python3 tools/bikin_logo.py (butuh Pillow dan numpy)"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
asli = Image.open('tools/logo_asli.jpg').convert('RGB')
B = np.array([13, 24, 34], 'float32')      # sama dengan boot_splash/bg_color, supaya tepinya menyatu
g = np.asarray(asli).astype('float32')
t = np.minimum(np.linspace(0, 1, 1000), np.linspace(1, 0, 1000))[None, :, None] / .12
u = np.minimum(np.linspace(0, 1, g.shape[0]), np.linspace(1, 0, g.shape[0]))[:, None, None] / .16
k = np.clip(np.minimum(t, u), 0, 1); k = k * k * (3 - 2 * k)
Image.fromarray((g * k + B * (1 - k)).astype('uint8')).save('assets/menu/pembuka.png', optimize=True)
x0, y0, x1, y1 = 104, 150, 900, 368      # tanpa baris tulisan di bawah logo
im = asli.crop((x0, y0, x1, y1)).resize(((x1 - x0) * 2, (y1 - y0) * 2), Image.LANCZOS)
a = np.asarray(im).astype('float32') / 255
w, h = im.size
# papan dan bola pekat, di luarnya hanya pijarnya
m = Image.new('L', (w, h)); d = ImageDraw.Draw(m)
def P(*t): return [((x - x0) * 2, (y - y0) * 2) for x, y in t]
d.polygon(P((163, 224), (864, 224), (856, 285), (806, 347), (190, 347), (136, 366)), fill=235)
d.polygon(P((522, 236), (560, 203), (600, 185), (636, 177), (640, 226)), fill=235)
d.ellipse(P((630, 173), (704, 247)), fill=255)
pekat = np.asarray(m.filter(ImageFilter.GaussianBlur(2.5))).astype('float32') / 255
latar = np.array([20, 36, 50], 'float32') / 255
pijar = np.clip((a - latar).max(2) / .62, 0, 1)
pijar[(357 - y0) * 2:, (190 - x0) * 2:] = 0
tepi = np.minimum.reduce([np.linspace(0, w / 60, w)[None].repeat(h, 0), np.linspace(w / 60, 0, w)[None].repeat(h, 0),
                          np.linspace(0, h / 40, h)[:, None].repeat(w, 1), np.linspace(h / 24, 0, h)[:, None].repeat(w, 1)])
al = np.maximum(pekat, pijar * np.clip(tepi, 0, 1))
warna = np.where((pekat > .5)[..., None], a, np.clip((a - latar * (1 - al[..., None])) / np.maximum(al[..., None], .02), 0, 1))
Image.fromarray((np.dstack([warna, al]) * 255).astype('uint8')).resize((w * 3 // 4, h * 3 // 4), Image.LANCZOS).save('assets/menu/logo.png', optimize=True)

# latar layar muat: bilah dan tulisan bawaannya dihapus, karena yang asli digambar scripts/pembuka.gd
b = np.asarray(Image.open('tools/muat_asli.jpg').convert('RGB')).astype('float32').copy()
def hapus(x0, x1, y0, y1):
    atas, bawah = b[y0 - 8:y0 - 1, x0:x1].mean(0), b[y1 + 1:y1 + 7, x0:x1].mean(0)
    def halus(v):      # kolomnya dibaurkan supaya tidak bergaris, kecuali garis tengah lapangan
        r = np.pad(v, ((30, 30), (0, 0)), mode='edge')
        r = np.stack([np.convolve(r[:, c], np.ones(61) / 61, 'valid') for c in range(3)], 1)
        x = np.arange(x0, x1); tg = np.clip(3 - np.abs(x - 672) / 14, 0, 1)[:, None]
        return r * (1 - tg) + v * tg
    atas, bawah = halus(atas), halus(bawah)
    t = np.linspace(0, 1, y1 - y0)[:, None, None]
    isi = atas * (1 - t) + bawah * t
    b[y0:y1, x0:x1] = isi + np.random.default_rng(1).normal(0, 1.6, isi.shape[:2])[..., None]
# serat lantainya dicerminkan dari kiri dan kanan bilah
serat = b[616:716] - np.asarray(Image.fromarray(b[616:716].clip(0, 255).astype('uint8')).filter(ImageFilter.GaussianBlur(9))).astype('float32')
hapus(374, 970, 616, 716)
b[616:716, 374:656] += serat[:, 92:374][:, ::-1]
b[616:716, 688:970] += serat[:, 970:1252][:, ::-1]
hapus(8, 1336, 720, 747)
Image.fromarray(b.clip(0, 255).astype('uint8')).save('assets/menu/muat.jpg', quality=93)
