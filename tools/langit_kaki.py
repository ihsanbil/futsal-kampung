# Kaki langit langit_sore.jpg: python3 tools/langit_kaki.py masuk.jpg keluar.jpg
# Di bawah cakrawala warnanya mulai dari warna langit terbawah lalu pelan-pelan jadi tanah, supaya celah antara ujung
# tanah yang digambar dan cakrawala tidak tampak sebagai garis cokelat.
import numpy as np, sys
from PIL import Image
a = np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(float)
H, W, _ = a.shape
h = H // 2
kaki = a[h - 6:h - 2].mean(0)                       # satu warna tiap kolom
g = np.exp(-(np.arange(-40, 41) / 16.0) ** 2); g /= g.sum()
kaki = np.stack([np.convolve(np.pad(kaki[:, c], 40, 'wrap'), g, 'valid') for c in range(3)], 1)
der = (np.arange(h, H) + 0.5 - h) * 180.0 / H        # derajat di bawah cakrawala
t = np.clip((der - 2.0) / 12.0, 0, 1); t = (t * t * (3 - 2 * t))[:, None, None]
a[h - 2:h] = kaki
a[h:] = kaki[None] * (1 - t) + a[h:] * t
Image.fromarray((np.clip(a, 0, 255) + 0.5).astype('uint8')).save(sys.argv[2], quality=95, subsampling=0)
