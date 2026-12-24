"""Ikon FUTSAL 27 dari gambar pemilik, tools/ikon_asli.jpg: icon.png dan assets/ikon/ untuk ikon Android.
python3 tools/bikin_ikon.py (butuh Pillow dan numpy)"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
N = 1024
a = Image.open('tools/ikon_asli.jpg').convert('RGB').resize((N, N), Image.LANCZOS)
os.makedirs('assets/ikon', exist_ok=True)
# ikon biasa: sudut di luar bingkai dibuat tembus
m = Image.new('L', (N * 2, N * 2))
ImageDraw.Draw(m).rounded_rectangle((8, 8, N * 2 - 9, N * 2 - 9), 400, fill=255)
i = a.copy(); i.putalpha(m.resize((N, N), Image.LANCZOS))
i.resize((512, 512), Image.LANCZOS).save('icon.png')
# ikon Android boleh dipotong bulat: perisai muat di lingkaran tengah, tepinya diteruskan
P, L = 72, 1310
isi = np.asarray(a.crop((P, P, N - P, N - P)))
t = (L - isi.shape[0]) // 2
lebar = Image.fromarray(np.pad(isi, ((t, t), (t, t), (0, 0)), mode='reflect'))
kabur = lebar.filter(ImageFilter.GaussianBlur(26))
mk = Image.new('L', (L, L)); ImageDraw.Draw(mk).rectangle((t + 24, t + 24, L - t - 24, L - t - 24), fill=255)
lebar = Image.composite(lebar, kabur, mk.filter(ImageFilter.GaussianBlur(12))).resize((432, 432), Image.LANCZOS)
lebar.save('assets/ikon/depan.png')
Image.new('RGB', (432, 432), (13, 26, 40)).save('assets/ikon/belakang.png')
# ikon satu warna (tema Android 13): hanya bagian terang di tengah
x = np.asarray(lebar).astype('float32').max(2) / 255
y, z = np.mgrid[0:432, 0:432]
al = np.clip((x - .62) / .2, 0, 1) * (np.hypot(y - 216, z - 216) < 150)
o = np.full((432, 432, 4), 255, 'uint8'); o[..., 3] = (al * 255).astype('uint8')
Image.fromarray(o).save('assets/ikon/satu_warna.png')
