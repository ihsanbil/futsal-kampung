"""Papan iklan menyala di tepi lapangan: assets/bahan/papan.png (enam papan berjajar) dan sosmed.png. python3 tools/bikin_papan.py"""
from PIL import Image, ImageDraw, ImageFont
W, H, N = 4920, 160, 6
F = 'assets/font/PlusJakartaSans.ttf'
def huruf(s, w=800):
    f = ImageFont.truetype(F, s)
    f.set_variation_by_axes([w])
    return f
im = Image.new('RGB', (W * 2, H * 2))
d = ImageDraw.Draw(im)
def lambang(k, x, y, r, a, b):
    if k == 'B':      # Bilhaqtech
        d.rounded_rectangle((x - r, y - r, x + r, y + r), r * .28, fill=a)
        f = huruf(int(r * 1.7)); w = d.textlength('B', font=f); d.text((x - w / 2, y - r * 1.12), 'B', font=f, fill=b)
        d.polygon([(x + r * .35, y + r), (x + r, y + r * .35), (x + r, y + r)], fill=b)
    elif k == 'bola':
        d.ellipse((x - r, y - r, x + r, y + r), fill=a)
        import math
        d.polygon([(x + r * .42 * math.sin(i * 1.2566), y - r * .42 * math.cos(i * 1.2566)) for i in range(5)], fill=b)
        for i in range(5):
            u, v = math.sin(i * 1.2566), -math.cos(i * 1.2566)
            d.line((x + r * .4 * u, y + r * .4 * v, x + r * .95 * u, y + r * .95 * v), fill=b, width=9)
    elif k == 'cangkir':
        d.rounded_rectangle((x - r * .8, y - r * .35, x + r * .5, y + r * .8), r * .3, fill=a)
        d.arc((x + r * .2, y - r * .2, x + r, y + r * .5), -90, 90, fill=a, width=16)
        for i in (-.5, 0): d.line((x + r * i, y - r * .9, x + r * (i + .12), y - r * .5), fill=a, width=12)
    elif k == 'perisai':
        d.polygon([(x - r * .8, y - r), (x + r * .8, y - r), (x + r * .8, y + r * .1), (x, y + r), (x - r * .8, y + r * .1)], fill=a)
        d.polygon([(x, y - r * .7), (x + r * .5, y + r * .3), (x - r * .5, y + r * .3)], fill=b)
def ikon(d, k, x, y, r, warna, latar):
    """Ikon TikTok, Instagram, YouTube digambar sendiri dari bentuk dasar."""
    if k == 'yt':
        d.rounded_rectangle((x - r * 1.18, y - r * .84, x + r * 1.18, y + r * .84), r * .34, fill='#ff0033')
        d.polygon([(x - r * .32, y - r * .42), (x + r * .46, y), (x - r * .32, y + r * .42)], fill='#ffffff')
    elif k == 'ig':
        n = int(r * 2)
        g = Image.new('RGB', (n, n)); q = g.load()
        for j in range(n):
            for i in range(n):
                t = min(1, (((i - n * .25) ** 2 + (j - n * 1.05) ** 2) ** .5) / (n * 1.15))
                a = [(255, 214, 92), (250, 120, 40), (221, 42, 123), (129, 52, 175), (81, 91, 212)]
                m = t * 3.999; e = int(m); m -= e
                q[i, j] = tuple(int(a[e][c] * (1 - m) + a[e + 1][c] * m) for c in range(3))
        tp = Image.new('L', (n, n)); ImageDraw.Draw(tp).rounded_rectangle((0, 0, n - 1, n - 1), n * .25, fill=255)
        d._image.paste(g, (int(x - r), int(y - r)), tp)
        t = int(r * .15)
        d.rounded_rectangle((x - r * .62, y - r * .62, x + r * .62, y + r * .62), r * .36, outline='#ffffff', width=t)
        d.ellipse((x - r * .32, y - r * .32, x + r * .32, y + r * .32), outline='#ffffff', width=t)
        d.ellipse((x + r * .28, y - r * .46, x + r * .46, y - r * .28), fill='#ffffff')
    else:
        d.rounded_rectangle((x - r, y - r, x + r, y + r), r * .5, fill='#050505')
        for dx, dy, w in ((-.055, -.045, '#25f4ee'), (.055, .045, '#fe2c55'), (0, 0, '#ffffff')):
            X, Y = x + dx * r, y + dy * r
            d.rectangle((X + r * .02, Y - r * .66, X + r * .24, Y + r * .28), fill=w)
            d.arc((X - r * .52, Y - r * .10, X + r * .24, Y + r * .66), 0, 270, fill=w, width=int(r * .21))
            d.pieslice((X + r * .02, Y - r * 1.12, X + r * .94, Y - r * .20), 90, 180, fill=w)
            d.pieslice((X + r * .24, Y - r * 1.12 , X + r * .74, Y - r * .42), 90, 180, fill='#050505')
def sosmed(d, x, w, h, latar=(16, 17, 24)):
    d.rectangle((x, 0, x + w, h), fill=latar)
    r = h * .26
    nama = 'HAQSTUDIOID'
    f1, f2 = huruf(int(h * .47)), huruf(int(h * .26), 800)
    tw = max(d.textlength(nama, font=f1), d.textlength('SUBSCRIBE', font=f2))
    pj = r * 7.4 + r * .5 + tw
    if pj > w - h * .2:  # nama akun lebih panjang, huruf dikecilkan sampai muat
        f1 = huruf(int(h * .47 * (w - h * .2 - r * 7.9) / tw))
        tw = max(d.textlength(nama, font=f1), d.textlength('SUBSCRIBE', font=f2))
        pj = r * 7.4 + r * .5 + tw
    a = x + (w - pj) / 2
    for i, k in enumerate(('tt', 'ig', 'yt')):
        ikon(d, k, a + r * (1 + i * 2.45 + (.12 if k == 'yt' else 0)), h / 2, r, '#fff', latar)
    d.text((a + pj - tw, h * .54), nama, font=f1, fill='#ffffff', anchor='ls')
    d.text((a + pj - tw + 4, h * .85), 'SUBSCRIBE', font=f2, fill='#ffc83a', anchor='ls')
P = [((13, 42, 104), '#ffffff', 'B', '#ff7a1a', '#ffffff', 'BILHAQTECH', 'PEMBUAT GAME FUTSAL 27'),
     ((196, 26, 40), '#ffffff', 'perisai', '#ffffff', '#c41a28', 'PIALA NASIONAL', 'DARI GANG KE ARENA'),
     None,
     ((244, 245, 247), '#16233f', 'bola', '#16233f', '#f4f5f7', 'FUTSAL 27', 'DARI GANG SAMPAI ARENA'),
     ((236, 122, 24), '#ffffff', 'cangkir', '#ffffff', '#ec7a18', 'KOPI TETANGGA', 'SERUPUT DULU BARU MAIN'),
     ((240, 241, 244), '#c41a28', 'perisai', '#c41a28', '#ffffff', 'AYO INDONESIA', 'MAIN BERSIH MENANG TERHORMAT')]
w = W * 2 / N
for i, it in enumerate(P):
    x = i * w
    if it is None:
        sosmed(d, x, w, H * 2)
        d.rectangle((x, 0, x + 8, H * 2), fill=(12, 14, 20))
        continue
    bg, tx, l, a, b, t1, t2 = it
    d.rectangle((x, 0, x + w, H * 2), fill=bg)
    f1, f2 = huruf(150), huruf(52, 600)
    tw = max(d.textlength(t1, font=f1), d.textlength(t2, font=f2))
    s = min(1, (w - 330) / tw)
    f1, f2 = huruf(int(150 * s)), huruf(int(52 * s), 600)
    tw = max(d.textlength(t1, font=f1), d.textlength(t2, font=f2))
    x0 = x + (w - tw - 230) / 2
    lambang(l, x0 + 90, H, 88, a, b)
    d.text((x0 + 230, H + 38), t1, font=f1, fill=tx, anchor='ls')
    d.text((x0 + 234, H + 108), t2, font=f2, fill=tx, anchor='ls')
    d.rectangle((x, 0, x + 8, H * 2), fill=(12, 14, 20))
im.resize((W, H), Image.LANCZOS).save('assets/bahan/papan.png')
# spanduk yang sama untuk kampung, dan ikon lepas untuk layar beranda
sp = Image.new('RGB', (2048, 400)); sosmed(ImageDraw.Draw(sp), 0, 2048, 400, (150, 20, 32))
sp.resize((1024, 200), Image.LANCZOS).save('assets/bahan/sosmed.png')
ik = Image.new('RGBA', (1200, 400), (0, 0, 0, 0)); di = ImageDraw.Draw(ik)
for i, k in enumerate(('tt', 'ig', 'yt')): ikon(di, k, 200 + i * 400, 200, 150, '#fff', None)
ik.resize((300, 100), Image.LANCZOS).save('assets/ikon_sosmed.png')
