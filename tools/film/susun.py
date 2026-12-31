"""Menyusun cuplikan 60 detik untuk web dari potongan yang direkam babak.gd.
Pakai: python susun.py FOLDER_POTONGAN KELUAR.mp4 [POSTER.jpg]      (butuh numpy, scipy, Pillow, ffmpeg)
Potongannya jatuh tepat di ketukan musik menu (108 ketuk semenit, satu birama 2,222 detik)."""
import subprocess, glob, sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from scipy.io import wavfile

KL, KE = sys.argv[1], sys.argv[2]
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + '/'
W, H, F = 1280, 720, 30
BIRAMA = 4 * 60 / 108
KN = (234, 168, 28)
SEMUA = '--cepat' not in sys.argv
BO = lambda n: ImageFont.truetype(R + 'assets/font/BowlbyOne-Regular.ttf', n)
def JK(n, b=700):
    f = ImageFont.truetype(R + 'assets/font/PlusJakartaSans.ttf', n)
    f.set_variation_by_axes([b])
    return f

yy, xx = np.mgrid[0:H, 0:W]
jr = np.hypot(xx - W / 2, yy - H * .55)
vig = (1 - .22 * np.clip((np.hypot(xx - W / 2, yy - H / 2) / 735) ** 2.6, 0, 1))[..., None].astype(np.float32)

def garis(a):
    g = nd.gaussian_filter(a.astype(np.float32) @ np.array([.3, .59, .11], np.float32), .9)
    e = np.hypot(nd.sobel(g, 0), nd.sobel(g, 1)); e = np.clip((e - 26) / 120, 0, 1)
    e = np.clip(e + .5 * nd.gaussian_filter(e, 3), 0, 1)[..., None]
    return np.array([9, 14, 24], np.float32) + e * np.array([205, 225, 240], np.float32)

def cincin(dari, ke, u):
    """u 0 gambar lama, 1 gambar baru; cincin kuning membuka dari tengah."""
    if u <= 0: return dari
    if u >= 1: return ke
    r = u ** 1.7 * 860; m = np.clip((r - jr) / 5, 0, 1)[..., None]; c = np.exp(-((jr - r) / 12) ** 2)[..., None]
    return dari * (1 - m) + ke * m + c * np.array(KN, np.float32) * 1.1

class Potongan:
    def __init__(s, nama):
        s.f = sorted(glob.glob(f'{KL}/{nama}/*.jpg')); s.ingat = {}
        assert s.f, 'tidak ada ' + nama
    def __len__(s): return len(s.f)
    def __call__(s, i):
        i = max(0, min(int(i), len(s.f) - 1))
        if i not in s.ingat:
            s.ingat = {i: np.asarray(Image.open(s.f[i]).convert('RGB').resize((W, H), Image.LANCZOS))}
        return s.ingat[i]

def judul(im, teks, t, sisa, atas=0, gelap=150):
    """Tulisan besar di kiri bawah: naik sebentar, lalu diam."""
    if not teks: return im
    u = np.clip(t / .28, 0, 1); u = 1 - (1 - u) ** 3; a = u * np.clip(sisa / .18, 0, 1)
    if a <= 0: return im
    f = BO(50); L = Image.new('RGBA', (W, 180), (0, 0, 0, 0)); d = ImageDraw.Draw(L)
    y = 70 + int((1 - u) * 34)
    d.text((57, y + 4), teks, font=f, fill=(0, 0, 0, 150)); d.text((54, y), teks, font=f, fill=(255, 255, 255, 255))
    d.rectangle([56, y + 72, 56 + int(96 * u), y + 78], fill=KN + (255,))
    g = np.zeros((190, W, 4), np.uint8); g[..., 3] = (np.linspace(0, 1, 190) ** 1.4 * gelap * a).astype(np.uint8)[:, None]
    if gelap > 200: g[..., 3] = (np.clip(np.linspace(0, 2.6, 190), 0, 1) * gelap * a).astype(np.uint8)[:, None]      # layar berisi tulisan: alasnya hampir pekat
    if atas: g = np.zeros((190, W, 4), np.uint8); g[..., 3] = (np.sin(np.linspace(0, np.pi, 190)) * 120 * a)[:, None] * np.clip(np.linspace(1.6, 0, W), 0, 1)
    dasar = atas or H - 180
    im.paste(Image.fromarray(g[..., :3]), (0, dasar - 10), Image.fromarray(g[..., 3]))
    m = L.getchannel('A').point(lambda v: int(v * a)); im.paste(L.convert('RGB'), (0, dasar), m)
    return im

def tanda(im, teks, t):
    """Tulisan di bawah laptop atau HP, muncul sesudah bingkainya mengecil."""
    u = np.clip((t - 1.15) / .3, 0, 1); u = 1 - (1 - u) ** 3
    if u > 0:
        L = Image.new('L', (W, 90), 0); ImageDraw.Draw(L).text((W / 2, 45), teks, font=BO(40), fill=int(255 * u), anchor='mm')
        im.paste(Image.new('RGB', (W, 90), (22, 23, 28)), (0, int(H - 97 + 20 * (1 - u))), L)
    return im

LATAR = None
def alas():
    global LATAR
    if LATAR is None:      # warna kuning web, garis lapangan tipis
        im = Image.new('RGB', (W, H), KN); d = ImageDraw.Draw(im); g = (222, 156, 18)
        d.line([(W / 2, 0), (W / 2, H)], fill=g, width=5); d.ellipse([W / 2 - 300, H / 2 - 300, W / 2 + 300, H / 2 + 300], outline=g, width=5)
        LATAR = im
    return LATAR.copy()
HALUS = lambda z: z * z * (3 - 2 * z)

def laptop(isi, z):      # z 1 layar penuh, 0 laptop utuh
    z = HALUS(z); w = int(850 + (W - 850) * z); h = w * 9 // 16; x = (W - w) // 2; y = int(50 * (1 - z)); im = alas(); b = int(15 * (1 - z)); d = ImageDraw.Draw(im)
    if z < 1:
        yb = y + h + b; d.ellipse([x - 90, yb + 6, x + w + 90, yb + 74], fill=(206, 142, 14))
        d.rounded_rectangle([x - b, y - b, x + w + b, yb], 14, fill=(22, 23, 28))
        d.polygon([(x - b - 4, yb), (x + w + b + 4, yb), (x + w + b + 62, yb + 34), (x - b - 62, yb + 34)], fill=(196, 199, 206))
        d.polygon([(x - b - 62, yb + 34), (x + w + b + 62, yb + 34), (x + w + b + 50, yb + 44), (x - b - 50, yb + 44)], fill=(150, 153, 161))
        d.rounded_rectangle([W / 2 - 80, yb + 1, W / 2 + 80, yb + 9], 4, fill=(168, 171, 178))
    im.paste(Image.fromarray(isi).resize((w, h), Image.LANCZOS), (x, y)); return im

def ponsel(isi, z):
    z = HALUS(z); w = int(940 + (W - 940) * z); h = w * 9 // 16; x = (W - w) // 2; y = int((H - h) / 2 - 42 * (1 - z)); b = int(17 * (1 - z)); im = alas(); d = ImageDraw.Draw(im)
    if z < 1:
        d.rounded_rectangle([x - b * 2 + 12, y - b + 16, x + w + b * 2 + 12, y + h + b + 16], 50, fill=(206, 142, 14))
        d.rounded_rectangle([x - b * 2, y - b, x + w + b * 2, y + h + b], 50, fill=(20, 21, 26))
    m = Image.new('L', (w, h), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], int(30 * (1 - z)), fill=255)
    im.paste(Image.fromarray(isi).resize((w, h), Image.LANCZOS), (x, y), m); return im

tutup = [0]; sfx = []
GOL_GANG, KIPER, GOL_PC, GOL_HP, MALAM = 133, 10, 3.42, 3.5, ((0, 22.5), (36, 23), (75, 24))      # gambar pertama tiap potongan di foldernya
ff = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(F), '-i', '-', '-c:v', 'libx264', '-preset', 'slow' if SEMUA else 'veryfast', '-crf', '14', '-pix_fmt', 'yuv420p', KE + '.diam.mp4'], stdin=subprocess.PIPE)
contoh = []
def tulis(im):
    a = np.asarray(im).astype(np.float32) if isinstance(im, Image.Image) else im
    a = np.clip(a, 0, 255).astype(np.uint8); ff.stdin.write(a.tobytes())
    if tutup[0] % 40 == 20: contoh.append(Image.fromarray(a).resize((400, 225), Image.LANCZOS))
    tutup[0] += 1
def sampai(birama):      # banyak gambar dari sekarang sampai birama itu habis
    return int(round(birama * BIRAMA * F)) - tutup[0]
def jam(): return tutup[0] / F
def biasa(x): return x.astype(np.float32) * vig

def adegan(isi, akhir, teks='', dari=None, buka=20, tunda=0, bingkai=None, atas=0, gelap=150):
    """isi: daftar (potongan, gambar pertama, laju, birama akhir). dari: 'garis' atau fungsi gambar lama untuk cincin."""
    n = sampai(akhir); mulai = jam(); lama = n / F; k = 0
    if dari == 'garis': tunda = 8
    if dari is not None: sfx.append(('sapu', mulai + tunda / F))
    for p, a, laju, b in isi:
        for i in range(sampai(b)):
            asli = p(a + i * laju)
            if bingkai is not None: x = np.asarray(bingkai(asli, k / F)).astype(np.float32)
            else:
                x = biasa(asli)
                if dari is not None and k < buka + tunda:
                    x = cincin(garis(asli) if dari == 'garis' else biasa(dari(k)), x, (k - tunda) / buka)
                    if mulai < .1 and k < 6: x = x * (k / 6)
            t = jam() - mulai; x = Image.fromarray(np.clip(x, 0, 255).astype(np.uint8))
            tulis(tanda(x, teks, t) if bingkai else judul(x, teks, t - .15, lama - t, atas, gelap)); k += 1

def suara(nama, t, keras=1., mulai=0., lama=None):
    sfx.append((nama, t, keras, mulai, lama))

P = {n: Potongan(n) for n in sorted(os.listdir(KL)) if glob.glob(f'{KL}/{n}/*.jpg')}
B = lambda n: n * BIRAMA

# 1. dari gang
adegan([(P['gang'], 0, 1, 2), (P['gang'], GOL_GANG, 1, 3)], 3, 'Berawal dari gang', dari='garis', buka=26)
suara('komentar/rekan/sapa_gang_1', .35); suara('komentar/gila_1', B(2) + 1.3); suara('suara/tendang_3', B(2) + .55, .5); suara('suara/jaring_1', B(2) + 1.29, .6); suara('suara/sorak_2', B(2) + 1.3, .5, 0, 3)
# 2. GOR
adegan([(P['gor'], KIPER, 1, 4)], 4, 'Naik ke GOR'); suara('komentar/tepis_2', B(3) + 1.0); suara('suara/tepis_2', B(3) + .95, .7)
# 3. arena
adegan([(P['arena'], 0, 1, 5), (P['arena'], 67, 1, 6)], 6, 'Sampai arena nasional')
suara('komentar/kecele_2', B(4) + 1.1); suara('komentar/gol_1', B(5) + 1.35); suara('suara/jaring_2', B(5) + 1.29, .6); suara('suara/sorak_4', B(5) + 1.3, .6, 0, 4)
# 4. kampung
adegan([(P['kampung'], 0, 1, 8)], 8, 'Kampungnya bebas dijelajahi', dari='garis'); suara('suara/latar_1', B(6), .8, 3, 4.4); suara('suara/ayam_1', B(6) + 1.2, .25)
adegan([(P['motor'], 0, 1, 10)], 10, 'Naik motor sendiri'); suara('suara/mesin_motor_1', B(8), .35, 0, 4.4); suara('suara/klakson_1', B(8) + 2.2, .3)
adegan([(P['toko'], 0, 1, 12)], 12, 'Toko olahraga komplit')
for i in range(8): suara('suara/klik_%d' % (i % 2 + 1), B(10 + i / 4) + .02, .5)
# 5. karier
adegan([(P['cari'], 0, 1, 13), (P['peta'], 0, 1, 14)], 14, 'Tantang tiap kecamatan', gelap=250)
adegan([(P['pelatih'], 0, 1, 16)], 16, 'Jadi pelatih', atas=78); suara('suara/peluit_1', B(14) + .05, .35); suara('komentar/rekan/saran_ganti_1', B(14) + 1.2)
adegan([(P['klub1'], 0, 1, 18)], 18, 'Bangun klub sendiri', dari=P['klub0'], buka=24, tunda=52); suara('suara/tepuk_1', B(16) + 2, .5, 0, 2.5); suara('komentar/rekan/ramai_1', B(16) + 2.2)
# 6. PC dan HP
turun = lambda awal, lama: (lambda t: 1 - np.clip((t - awal) / lama, 0, 1))
z = turun(.55, .7)
adegan([(P['pc'], 0, 1, 20)], 20, 'Main di PC, bisa pakai stik', bingkai=lambda f, t: laptop(f, z(t))); sfx.append(('sapu', B(18) + .55))
adegan([(P['hp'], 0, 1, 22)], 22, 'Main di HP, cukup jempol', bingkai=lambda f, t: ponsel(f, z(t))); sfx.append(('sapu', B(20) + .55)); suara('suara/sorak_3', B(20) + GOL_HP, .5, 0, 3); suara('komentar/gol_3', B(20) + GOL_HP + .1); suara('komentar/rekan/gol_gocek_1', B(18) + GOL_PC + .15); suara('suara/sorak_1', B(18) + GOL_PC, .45, 0, 2.5)
# 7. gang malam
adegan([(P['malam'], a, 1, b) for a, b in MALAM], 24, 'Main sampai malam'); suara('komentar/gol_4', B(23) + 1.35); suara('suara/jaring_3', B(23) + 1.29, .6); suara('suara/sorak_5', B(23) + 1.3, .6, 0, 4)
# 8. penutup
akhir_l = biasa(P['malam'](len(P['malam']) - 1)); n = sampai(27); mulai = jam(); sfx.append(('sapu', mulai + .05))
logo = Image.open(R + 'assets/menu/logo.png').convert('RGBA')
for i in range(n):
    t = i / F; im = Image.new('RGB', (W, H), (12, 17, 28)); d = ImageDraw.Draw(im); g = (24, 32, 49)
    d.line([(W / 2, 0), (W / 2, H)], fill=g, width=5); d.ellipse([W / 2 - 300, H / 2 - 300, W / 2 + 300, H / 2 + 300], outline=g, width=5)
    u = 1 - (1 - np.clip((t - .25) / .45, 0, 1)) ** 3
    if u > 0:
        w = int(720 * (1.12 - .12 * u) + t * 4); l = logo.resize((w, int(w * logo.height / logo.width)), Image.LANCZOS); l.putalpha(l.getchannel('A').point(lambda v: int(v * u)))
        im.paste(l, ((W - w) // 2, 272 - l.height // 2), l)
    for y, teks, f, warna, m in ((468, 'haqstudio.my.id', BO(50), KN, .9), (536, 'Gratis di Android dan PC', JK(29, 700), (255, 255, 255), 1.15)):
        q = 1 - (1 - np.clip((t - m) / .35, 0, 1)) ** 3
        if q > 0:
            L = Image.new('L', (W, 90), 0); ImageDraw.Draw(L).text((W / 2, 45), teks, font=f, fill=int(255 * q), anchor='mm'); im.paste(Image.new('RGB', (W, 90), warna), (0, int(y - 45 + 18 * (1 - q))), L)
    x = np.asarray(im).astype(np.float32)
    if i < 20: x = cincin(akhir_l, x, i / 20)
    tulis(x * np.clip((n - 1 - i) / 10, 0, 1))
ff.stdin.close(); ff.wait()

# suara
D = tutup[0] / F; sr = 48000; N = int(round(D * sr)); print('lama', D)
def baca(f, mulai=0., lama=None):
    c = ['ffmpeg', '-v', 'error', '-ss', str(mulai), '-i', f] + (['-t', str(lama)] if lama else []) + ['-ac', '2', '-ar', str(sr), '-f', 'f32le', '-']
    return np.frombuffer(subprocess.run(c, capture_output=True).stdout, np.float32).reshape(-1, 2).copy()
def pudar(x, a=.02, b=.35):
    a, b = int(a * sr), min(int(b * sr), len(x) // 2); x[:a] *= np.linspace(0, 1, a)[:, None][:len(x)]; x[-b:] *= np.linspace(1, 0, b)[:, None]; return x
musik = baca(R + 'assets/musik/menu.ogg', 0, D)[:N]; musik = np.pad(musik, ((0, N - len(musik)), (0, 0)))
bicara = np.zeros((N, 2), np.float32); efek = np.zeros((N, 2), np.float32); rg = np.random.default_rng(2)
for e in sfx:
    if e[0] == 'sapu':
        n = int(sr * .7); x = np.linspace(0, 1, n); q = nd.gaussian_filter1d(rg.normal(size=n), 6) * np.sin(np.pi * x ** .6) ** 2 * .75; x = np.repeat(q[:, None], 2, 1).astype(np.float32); k = int((e[1] - .15) * sr); ke = efek
    else:
        nama, t, keras, m, lama = e; f = glob.glob(R + 'assets/' + nama + '.*'); f = [g for g in f if not g.endswith('.import')][0]
        x = baca(f, m, lama); k = int(t * sr); ke = bicara if nama.startswith('komentar') else efek
        if lama: x = pudar(x)
        x = x * keras
    k = max(0, k); x = x[:N - k]; ke[k:k + len(x)] += x
bicara *= 1.5
p = np.abs(bicara).max(1); p = nd.maximum_filter1d(p, int(.18 * sr)); p = nd.uniform_filter1d(p, int(.12 * sr)); tekan = 1 - .62 * np.clip(p / .12, 0, 1)
x = musik * .85 * tekan[:, None] + efek * .8 + bicara; x[-int(.6 * sr):] *= np.linspace(1, 0, int(.6 * sr))[:, None]
x = np.tanh(x * 1.05) * .93; wavfile.write(KE + '.wav', sr, (x * 32767).astype(np.int16))
for putaran in (1, 2):      # dua putaran supaya adegan ramai dapat jatah lebih; hasilnya di bawah batas 25 MB per berkas Cloudflare
    c = ['ffmpeg', '-v', 'error', '-y', '-i', KE + '.diam.mp4', '-i', KE + '.wav', '-c:v', 'libx264', '-preset', 'slow', '-b:v', '2600k', '-maxrate', '5000k', '-bufsize', '9000k', '-aq-mode', '3', '-pix_fmt', 'yuv420p', '-g', '90', '-pass', str(putaran), '-passlogfile', KE + '.catat']
    subprocess.run(c + (['-an', '-f', 'null', '-'] if putaran == 1 else ['-c:a', 'aac', '-b:a', '128k', '-movflags', '+faststart', KE]), check=True)
L = Image.new('RGB', (2000, 225 * ((len(contoh) - 1) // 5 + 1)))
for i, g in enumerate(contoh): L.paste(g, (i % 5 * 400, i // 5 * 225))
L.save(KE + '.jpg', quality=86)
if len([a for a in sys.argv[3:] if not a.startswith('--')]):
    Image.fromarray(np.clip(biasa(P['gang'](30)), 0, 255).astype(np.uint8)).save(sys.argv[3], quality=84)
