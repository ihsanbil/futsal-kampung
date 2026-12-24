"""Ikon FUTSAL 27: icon.png dan assets/ikon/{depan,belakang}.png untuk ikon Android. python3 tools/bikin_ikon.py (butuh Pillow dan numpy)"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
N = 1024
F = 'assets/font/barlow-semi-condensed-latin-800-italic.woff2'
BIRU, JINGGA = (46, 208, 255), (255, 112, 48)

def belakang():
    y, x = np.mgrid[0:N, 0:N] / N
    a = np.zeros((N, N, 3))
    a += np.array([8, 18, 32])
    for (cx, cy), w in (((.12, .1), BIRU), ((.9, .92), JINGGA)):
        g = np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / .16)[..., None]
        a += g * np.array(w) * .55
    im = Image.fromarray(a.clip(0, 255).astype('uint8')).convert('RGBA')
    l = Image.new('RGBA', (N, N))
    d = ImageDraw.Draw(l)
    for i in range(-2, 9):      # garis miring tipis
        d.line((i * 170, N, i * 170 + 420, 0), fill=(255, 255, 255, 10), width=34)
    return Image.alpha_composite(im, l)

def tulis(l, t, ukuran, xy, warna, tepi=0):
    ImageDraw.Draw(l).text(xy, t, font=ImageFont.truetype(F, ukuran), fill=warna, anchor='mm', stroke_width=tepi, stroke_fill=(6, 14, 26))

def depan():
    im = Image.new('RGBA', (N, N))
    garis = Image.new('RGBA', (N, N))
    d = ImageDraw.Draw(garis)
    d.line([(250, 712), (292, 300), (560, 300)], fill=BIRU + (255,), width=13, joint='curve')
    d.line([(774, 372), (738, 722), (470, 722)], fill=JINGGA + (255,), width=13, joint='curve')
    im = Image.alpha_composite(im, garis.filter(ImageFilter.GaussianBlur(20)))
    im = Image.alpha_composite(im, garis.filter(ImageFilter.GaussianBlur(7)))
    im = Image.alpha_composite(im, garis)
    pijar = Image.new('RGBA', (N, N))
    tulis(pijar, '27', 430, (506, 560), JINGGA + (255,))
    im = Image.alpha_composite(im, pijar.filter(ImageFilter.GaussianBlur(26)))
    tulis(im, '27', 430, (506, 560), JINGGA, 12)
    tulis(im, 'FUTSAL', 142, (478, 372), (255, 255, 255), 10)
    bola = Image.open('assets/bola/ikon.png').convert('RGBA').crop((0, 0, 160, 160)).resize((196, 196), Image.LANCZOS)
    im.alpha_composite(bola, (640, 208))
    return im

if __name__ == '__main__':
    os.makedirs('assets/ikon', exist_ok=True)
    b, f = belakang(), depan()
    b.resize((432, 432), Image.LANCZOS).convert('RGB').save('assets/ikon/belakang.png')
    kecil = Image.new('RGBA', (N, N))
    kecil.alpha_composite(f.resize((900, 900), Image.LANCZOS), (56, 66))      # aman dari potongan bulat
    kecil.resize((432, 432), Image.LANCZOS).save('assets/ikon/depan.png')
    # ikon persegi: isinya lebih besar, sudutnya bulat
    besar = f.crop((150, 150, 874, 874)).resize((N, N), Image.LANCZOS)
    im = Image.alpha_composite(b, besar)
    m = Image.new('L', (N, N))
    ImageDraw.Draw(m).rounded_rectangle((0, 0, N - 1, N - 1), 210, fill=255)
    im.putalpha(m)
    im.resize((512, 512), Image.LANCZOS).save('icon.png')
