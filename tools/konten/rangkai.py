"""Menyusun video tegak 1 menit dari klip olah.py dan naskah harian.
Pakai: rangkai.py FOLDER_KLIP NASKAH.txt FOLDER_HASIL [nomor video ...]
Naskah: "# hari|tanggal|lapangan|lawan|babak", lalu tiap video "@judul|hook[|musik]", baris adegan "tag[+tag][!suara]: teks / teks lanjutan", dan "? pertanyaan".
Tag klip: awal lari lawan gocek tembak gol rayakan tepis rebut. Tag papan: d Nama (dialog), papan (baris;baris), pilih (a;b;c), skor (KITA 2-1 HITAM;keterangan), hp gambar."""
import glob, json, os, random, subprocess, sys
import numpy as np
from numba import njit
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

W, H, F, SR = 1080, 1920, 30, 48000
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + '/'
KN = (242, 180, 36)
SLOT = ['06.07', '07.23', '08.11', '09.37', '10.19', '11.43', '12.08', '13.29', '14.53', '15.41', '16.17', '17.31', '18.09', '19.27', '20.47']
TEMPAT = {'gang': 'LAPANGAN KAMPUNG', 'gang_malam': 'LAPANGAN KAMPUNG', 'gor': 'GOR KECAMATAN', 'arena': 'ARENA NASIONAL'}
SUARA = {'awal': ['sapa_%s'], 'lari': ['maju', 'ramai', 'seru', 'maju'], 'lawan': ['tembak_lawan', 'saran_tekan', 'oper_rapi_lawan'], 'gocek': ['kecele', 'puji_gocek', 'kecele'], 'tembak': ['tembak', 'saran_tembak'],
         'gol': ['/gol', '/gol', 'gol_gocek', '/gol_umpan'], 'rayakan': ['ramai', 'gol_unggul', 'dua_gol'], 'tepis': ['/tepis', 'kiper', '/tepis'], 'rebut': ['rebut', 'sapu']}
TAG = '#futsal #gamefutsal #gamedev #indiegame #gameindonesia #futsalindonesia'
_f = {}


def huruf(n, b=800, j='badan'):
    if (n, b, j) not in _f:
        if j == 'badan':
            f = ImageFont.truetype(R + 'assets/font/PlusJakartaSans.ttf', n)
            f.set_variation_by_axes([b])
        elif j == 'judul':
            f = ImageFont.truetype(R + 'assets/font/BowlbyOne-Regular.ttf', n)
        else:
            f = ImageFont.truetype('/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Bold.ttf', n)
        _f[n, b, j] = f
    return _f[n, b, j]


@njit(cache=True)
def tempel(f, l, x0, y0, k):
    h, w = l.shape[:2]
    for y in range(max(0, -y0), min(h, f.shape[0] - y0)):
        for x in range(max(0, -x0), min(w, f.shape[1] - x0)):
            a = l[y, x, 3] * k
            if a > 0:
                a /= 255.
                for q in range(3):
                    f[y + y0, x + x0, q] = int(f[y + y0, x + x0, q] * (1 - a) + l[y, x, q] * a + .5)


@njit(cache=True)
def redup(f, k):
    for y in range(f.shape[0]):
        for x in range(f.shape[1]):
            for q in range(3):
                f[y, x, q] = int(f[y, x, q] * k)


def lipat(t, f, w):
    o, b = [], ''
    for k in t.split():
        if f.getlength((b + ' ' + k).strip()) <= w:
            b = (b + ' ' + k).strip()
        else:
            o.append(b)
            b = k
    return [x for x in o + [b] if x]


def lembar(w, h):
    i = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    return i, ImageDraw.Draw(i)


class Sub:
    """Teks terketik di tengah bawah, huruf terakhir masih acak seperti sandi yang dibuka."""
    def __init__(s, t, n=54, w=900, warna=(255, 255, 255)):
        s.f = huruf(n)
        s.b = lipat(t, s.f, w)
        s.n, s.warna, s.L, s.k = n, warna, sum(map(len, s.b)), {}
        s.tb = int(n * 1.5)

    def ambil(s, t):
        n = min(s.L, int(t * 36))
        acak = int(t * 30) % 4 if n < s.L else 9
        if (n, acak) not in s.k:
            i, d = lembar(W, s.tb * len(s.b))
            sisa = n
            for q, b in enumerate(s.b):
                if sisa <= 0:
                    break
                x = b[:sisa] + ('' if sisa >= len(b) else '#/+%'[acak % 4])
                sisa -= len(b)
                l = s.f.getlength(x)
                d.rectangle([W / 2 - l / 2 - 22, q * s.tb, W / 2 + l / 2 + 22, (q + 1) * s.tb - 1], fill=(8, 10, 16, 222))
                d.text((W / 2, (q + .5) * s.tb), x, font=s.f, fill=s.warna, anchor='mm')
            s.k = {(n, acak): np.asarray(i)}
        return s.k[n, acak]


class Gudang:
    def __init__(s, d, catat):
        s.d, s.c = d, catat
        s.pakai = json.load(open(catat)) if os.path.exists(catat) else {}
        s.isi = {}
        for b in glob.glob(d + '/*.json'):
            n = os.path.basename(b)[:-5]
            if not os.path.exists(f'{d}/{n}-w.mp4') or n == 'pakai':
                continue
            j = json.load(open(b))
            j['lap'] = {'A': 'gang', 'B': 'gang_malam', 'C': 'gor', 'D': 'arena'}[n[0]]
            s.isi[n] = j
        s.lawan = json.load(open(d + '/lawan.json')) if os.path.exists(d + '/lawan.json') else {}

    def cari(s, tag, lap, lawan, hindari, rng, siapa=None):
        def nilai(n):
            j = s.isi[n]
            v = s.pakai.get(n, 0) * 10 + rng.random() * 6
            v += 0 if j['jenis'] == tag else 400
            v += 0 if j['lap'] == lap else (60 if {j['lap'], lap} == {'gang', 'gang_malam'} else 150)
            v += 0 if s.lawan.get(n.split('-')[0]) == lawan else 45
            v += 2000 if n in hindari else 0
            v += 0 if not siapa or j['siapa'] == siapa else 30
            return v
        n = min(s.isi, key=nilai)
        s.pakai[n] = s.pakai.get(n, 0) + 1
        hindari.add(n)
        return n

    def simpan(s):
        json.dump(s.pakai, open(s.c, 'w'))


def baca(berkas):
    p = subprocess.Popen(['ffmpeg', '-v', 'error', '-i', berkas, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], stdout=subprocess.PIPE, bufsize=W * H * 3)
    while True:
        b = p.stdout.read(W * H * 3)
        if len(b) < W * H * 3:
            break
        yield b
    p.stdout.close()
    p.wait()


def baca_naskah(p):
    hari, v = None, []
    for l in open(p, encoding='utf8'):
        l = l.strip()
        if not l:
            continue
        if l[0] == '#':
            h = [x.strip() for x in l[1:].split('|')]
            hari = {'hari': int(h[0]), 'tgl': h[1], 'lap': h[2], 'lawan': h[3], 'babak': h[4]}
        elif l[0] == '@':
            j = [x.strip() for x in l[1:].split('|')]
            v.append({**hari, 'no': sum(x['hari'] == hari['hari'] for x in v) + 1, 'judul': j[0], 'hook': j[1], 'musik': j[2] if len(j) > 2 else 'tabuh', 'baris': [], 'tanya': ''})
        elif l[0] == '?':
            v[-1]['tanya'] = l[1:].strip()
        else:
            a, b = l.split(':', 1)
            a, _, s = a.partition('!')
            v[-1]['baris'].append((a.strip(), s.strip(), b.strip()))
    return v


def rute(hari):
    return 0 if hari <= 14 else 1


def kepala(v):
    i, d = lembar(W, 300)
    m, k = huruf(34, j='mono'), huruf(23, j='mono')
    for x, y, a, b in ((44, 60, 1, 1), (W - 44, 60, -1, 1)):
        d.line([(x + 30 * a, y), (x, y), (x, y + 30 * b)], fill=(255, 255, 255, 230), width=3)
    q = dict(stroke_width=3, stroke_fill=(0, 0, 0, 150))
    d.text((70, 82), TEMPAT[v['lap']], font=m, fill='white', **q)
    d.text((70, 126), v['babak'].upper(), font=k, fill=KN, **q)
    d.text((W - 70, 82), f"HARI {v['hari']}", font=m, fill='white', anchor='ra', **q)
    d.text((W - 70, 126), v['tgl'].upper(), font=k, fill=KN, anchor='ra', **q)
    x = 74
    for n, t in enumerate(['GANG', 'KECAMATAN', 'KOTA', 'NASIONAL']):
        kini = n == rute(v['hari'])
        w = KN if kini else ((255, 255, 255, 235) if n < rute(v['hari']) else (255, 255, 255, 130))
        d.ellipse([x, 180, x + 14, 194], fill=w if n <= rute(v['hari']) else None, outline=w, width=3)
        d.text((x + 24, 187), t, font=huruf(21, j='mono'), fill=w, anchor='lm', **q)
        x += 24 + int(huruf(21, j='mono').getlength(t)) + 14
        if n < 3:
            d.line([(x, 187), (x + 34, 187)], fill=(255, 255, 255, 120), width=2)
            x += 46
    return np.asarray(i)


def kail(v):
    f = huruf(92, j='judul')
    b = lipat(v['hook'].upper(), f, 960)
    n = 92
    while len(b) > 4 or max(f.getlength(x) for x in b) > 990:
        n -= 6
        f = huruf(n, j='judul')
        b = lipat(v['hook'].upper(), f, 960)
    i, d = lembar(W, int(len(b) * n * 1.22) + 40)
    for q, x in enumerate(b):
        d.text((W / 2, 20 + (q + .5) * n * 1.22), x, font=f, fill='white' if q % 2 == 0 or len(b) == 1 else KN, anchor='mm', stroke_width=9, stroke_fill=(8, 10, 16, 235))
    return np.asarray(i)


NOMOR = {'Ardi': 'ARDI 7', 'Yuda': 'YUDA 10', 'Dodi': 'DODI, KIPER', 'Galih': 'GALIH 5'}


def kotak(j, siapa, t):
    """Kotak pelacak untuk satu gambar: (lembar, x, y)"""
    o = next((p for p in j['orang'] if p[6]), None)
    if o:
        x, a, b, laju = o[2], o[3], o[4], o[5]
        w = max(60, int((b - a) * .3))
        r = [x - w, a - 24, x + w, b + 26]
        n = [NOMOR.get(o[0], 'TIM MERAH' if o[1] == 0 else 'LAWAN'), f'{laju * 3.6:.0f} KM/J', 'DILACAK']
    elif j['bola']:
        x, y = j['bola']
        r = [x - 58, y - 58, x + 58, y + 58]
        n = ['BOLA', 'DILACAK']
    else:
        return None
    k = max(0, 1 - t * 3)
    r = [int(r[0] - 160 * k), int(r[1] - 160 * k), int(r[2] + 160 * k), int(r[3] + 160 * k)]
    lw, lh = r[2] - r[0], r[3] - r[1]
    if lw > 1000 or lh > 1500 or lw < 20:
        return None
    kanan = r[2] < W - 260
    i, d = lembar(lw + 250, max(lh, 110) + 4)
    ox = 0 if kanan else 250
    s = min(44, lw // 3)
    for x, y, a, b in ((ox, 0, 1, 1), (ox + lw - 1, 0, -1, 1), (ox, lh - 1, 1, -1), (ox + lw - 1, lh - 1, -1, -1)):
        d.line([(x + s * a, y), (x, y), (x, y + s * b)], fill=KN + (255,), width=5)
    for q, x in enumerate(n):
        d.text((ox + lw + 16 if kanan else ox - 16, 2 + q * 32), x, font=huruf(27 if q == 0 else 22, j='mono'), fill='white' if q == 0 else KN, anchor='la' if kanan else 'ra', stroke_width=3, stroke_fill=(0, 0, 0, 170))
    return np.asarray(i), r[0] - ox, r[1]


def papan(jenis, isi, v):
    """Papan diam di atas dunia garis: dialog, klasemen, pilihan, skor, atau layar HP."""
    i, d = lembar(W, 1000)
    a = jenis.split()
    if a[0] == 'd':
        f = huruf(74)
        b = lipat('\u201c' + isi + '\u201d', f, 860)
        y = 500 - len(b) * 47
        nama = ' '.join(a[1:]).upper()
        d.rectangle([110, y - 92, 110 + huruf(36, j='mono').getlength(nama) + 40, y - 30], fill=KN)
        d.text((130, y - 61), nama, font=huruf(36, j='mono'), fill=(12, 14, 20), anchor='lm')
        for q, x in enumerate(b):
            d.text((110, y + q * 94), x, font=f, fill='white', stroke_width=5, stroke_fill=(9, 14, 24, 255))
    elif a[0] in ('papan', 'pilih'):
        b = [x.strip() for x in isi.split(';')]
        judul, b = b[0], b[1:]
        fj = huruf(56, j='judul')
        jj = lipat(judul.upper(), fj, 900)
        t = 108 if a[0] == 'papan' else 146
        y = 500 - (len(b) * t + len(jj) * 72) // 2
        for x in jj:
            d.text((90, y), x, font=fj, fill=KN, stroke_width=5, stroke_fill=(9, 14, 24, 255))
            y += 72
        y += 24
        for q, x in enumerate(b):
            d.rectangle([90, y, W - 90, y + t - 16], fill=(14, 20, 32, 235), outline=(255, 255, 255, 90) if a[0] == 'papan' else KN, width=3)
            k, _, r = x.partition('=')
            if a[0] == 'pilih':
                d.rectangle([90, y, 90 + t - 16, y + t - 16], fill=KN)
                d.text((90 + (t - 16) / 2, y + (t - 16) / 2), 'ABC'[q], font=huruf(64, j='judul'), fill=(12, 14, 20), anchor='mm')
            n = 50
            while huruf(n).getlength(k + r) > (820 if a[0] == 'papan' else 720):
                n -= 3
            d.text((120 if a[0] == 'papan' else 250, y + (t - 16) / 2), k.strip(), font=huruf(n), fill='white', anchor='lm')
            if r:
                d.text((W - 120, y + (t - 16) / 2), r.strip(), font=huruf(n), fill=KN, anchor='rm')
            y += t
    elif a[0] == 'skor':
        s, _, k = isi.partition(';')
        p = s.split()
        kiri, sk, kanan = p[0], p[1], ' '.join(p[2:])
        d.text((W / 2, 420), sk, font=huruf(230, j='judul'), fill='white', anchor='mm', stroke_width=10, stroke_fill=(9, 14, 24, 255))
        for x, n, w in ((60, 'TIM MERAH' if kiri == 'KITA' else kiri, (200, 16, 46)), (W / 2 + 15, kanan, (40, 44, 56))):
            d.rectangle([x, 580, x + W / 2 - 75, 670], fill=w)
            d.text((x + W / 4 - 37, 625), n, font=huruf(46), fill='white', anchor='mm')
        for q, x in enumerate(lipat(k.strip(), huruf(46), 900)):
            d.text((W / 2, 740 + q * 60), x, font=huruf(46), fill=KN, anchor='mm', stroke_width=4, stroke_fill=(9, 14, 24, 255))
    elif a[0] == 'hp':
        g = Image.open(next(p for p in (R + f'web/aset/{a[1]}.jpg', R + f'docs/foto/{a[1]}.jpg') if os.path.exists(p))).convert('RGB')
        w = 1000
        h = int(w * g.height / g.width)
        y = 480 - h // 2
        d.rounded_rectangle([14, y - 26, W - 14, y + h + 26], 60, fill=(16, 18, 22), outline=(150, 160, 175), width=4)
        m = Image.new('L', (w, h), 0)
        ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], 34, fill=255)
        i.paste(g.resize((w, h), Image.LANCZOS), (40, y), m)
    return np.asarray(i)


_s = {}


def bunyi(p):
    if p not in _s:
        b = subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True).stdout
        _s[p] = np.frombuffer(b, np.float32)
    return _s[p]


def desir(n=.6, seed=1):
    r = np.random.default_rng(seed)
    x = np.linspace(0, 1, int(SR * n))
    q = nd.gaussian_filter1d(r.normal(size=len(x)).astype(np.float32), 5) * np.sin(np.pi * x ** .6) ** 2 * .9
    return q + np.sin(2 * np.pi * np.cumsum(120 - 85 * x) / SR) * np.exp(-x * 5) * .3


def buat(v, g, hasil):
    rng = random.Random(v['hari'] * 100 + v['no'])
    sudah = set()
    # 1. susun adegan
    A = []      # jenis, klip, mulai gambar, lama, teks, suara, papan
    bagian = [('kail', None, None)]
    tag0 = next((b[0].split('+')[0] for b in v['baris'] if b[0].split()[0] in SUARA), 'lari')
    BIASA = lambda t: t.split()[0] in SUARA
    urut = [('klip', tag0, '', '', True)]
    for t, s, x in v['baris']:
        if BIASA(t):
            for q, y in enumerate(t.split('+')):
                urut.append(('klip', y, s if q == 0 else '', x if q == 0 else None, q == 0))
        else:
            urut.append(('papan', t, s, x, True))
    urut.append(('papan', 'tanya', '', v['tanya'], True))
    n_klip = lambda: sum(u[0] == 'klip' for u in urut)
    n_papan = lambda: sum(u[0] == 'papan' for u in urut)
    sisa = lambda: 60 - 4.6 - n_papan() * 5.4
    while sisa() / max(n_klip(), 1) > 5.1:      # kurang gambar: tambah klip sesudah baris yang teksnya terpanjang
        k = max((i for i, u in enumerate(urut) if u[0] == 'klip'), key=lambda i: (len(urut[i][3] or '') if urut[i][3] is not None else 0) - 60 * sum(1 for u in urut[i + 1:i + 3] if u[0] == 'klip' and u[3] is None) + rng.random())
        urut.insert(k + 1, ('klip', rng.choice([urut[k][1], 'lari', urut[k][1]]), '', None, False))
    lk = sisa() / max(n_klip(), 1)
    for u in urut:
        if u[0] == 'klip':
            n = g.cari(u[1], v['lap'], v['lawan'], sudah, rng)
            N = len(g.isi[n]['jejak'])
            mulai = 0 if u[4] else min(48, max(0, N - int(lk * F)))
            A.append({'j': 'klip', 'n': n, 'a': mulai, 'l': lk, 't': u[3], 's': u[2], 'tag': u[1], 'z': 1.0 + .13 * rng.random() * min(1, g.pakai[n] - 1)})
        else:
            n = g.cari(tag0, v['lap'], v['lawan'], sudah, rng)
            A.append({'j': 'papan', 'n': n, 'a': 0, 'l': 5.4, 't': u[3], 'p': u[1], 's': u[2], 'tag': 'papan'})
    A.append({'j': 'akhir', 'n': A[0]['n'], 'a': 0, 'l': 4.6, 't': None, 's': '', 'tag': ''})
    # 2. gambar
    nama = f"{hasil}/hari-{v['hari']:02d}/{v['no']:02d}-{SLOT[v['no'] - 1].replace('.', '')}"
    os.makedirs(os.path.dirname(nama), exist_ok=True)
    kp, kl = kepala(v), kail(v)
    pr = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(F), '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '24', '-maxrate', '6M', '-bufsize', '12M', '-pix_fmt', 'yuv420p', nama + '.v.mp4'], stdin=subprocess.PIPE)
    logo = Image.open(R + 'web/aset/logo.webp').convert('RGBA')
    logo = np.asarray(logo.resize((880, int(880 * logo.height / logo.width)), Image.LANCZOS))
    promo = v['no'] % 3 == 0
    total, T, EV, sampul = 1800, 0, [], None
    teks_t0, sub = 0, None
    for ia, a in enumerate(A):
        L = round(sum(x['l'] for x in A[:ia + 1]) * F) - T
        j = g.isi[a['n']]['jejak']
        EV.append((T / F, a, L / F))
        if a['t'] is not None or a['j'] == 'akhir':
            sub = None
            if a['j'] == 'klip' and a['t']:
                sub = [Sub(x.strip()) for x in a['t'].split('/')]
                lanjut = next((k for k in range(ia + 1, len(A)) if A[k]['t'] is not None or A[k]['j'] == 'akhir'), ia + 1)
                panjang = sum(x['l'] for x in A[ia:lanjut])
                teks_t0 = T / F
            elif a['j'] == 'papan':
                if a['p'] == 'tanya':
                    pp = papan('d Nisa', a['t'], v)
                    a['s'] = a['s'] or 'tanya'
                else:
                    pp = papan(a['p'], a['t'].split('//')[0], v)
        if a['j'] == 'papan' and '//' in (a['t'] or ''):
            sub, teks_t0, panjang = [Sub(a['t'].split('//')[1].strip())], T / F, a['l']
        gb = baca(g.d + '/' + a['n'] + ('.mp4' if a['j'] == 'klip' else '-w.mp4'))
        for _ in range(a['a']):
            next(gb, None)
        akhir_f = None
        antre = []
        for i in range(L):
            if a['j'] == 'klip':
                b = next(gb, None)
                b = akhir_f if b is None else b
            else:      # dunia garis berjalan setengah laju
                if i % 2 == 0 or akhir_f is None:
                    b = next(gb, None)
                    b = akhir_f if b is None else b
                else:
                    b = akhir_f
            akhir_f = b
            f = np.frombuffer(b, np.uint8).reshape(H, W, 3)
            q = min(a['a'] + i, len(j) - 1)
            if a['j'] == 'klip' and a['z'] > 1.01:
                z = a['z']
                x0, y0 = W * (1 - 1 / z) / 2, H * (1 - 1 / z) * .42
                f = np.asarray(Image.fromarray(f).resize((W, H), Image.BILINEAR, box=(x0, y0, x0 + W / z, y0 + H / z)))
                jj = {'bola': j[q]['bola'] and [(j[q]['bola'][0] - x0) * z, (j[q]['bola'][1] - y0) * z], 'orang': [[p[0], p[1], (p[2] - x0) * z, (p[3] - y0) * z, (p[4] - y0) * z, p[5], p[6]] for p in j[q]['orang']]}
                f = f.copy()
            else:
                jj = j[q]
                f = f.copy()
            t = i / F
            if a['j'] == 'klip':
                if ia == 0:
                    if t < 3.4:
                        k = min(1, t * 6) * min(1, (3.4 - t) * 5)
                        tempel(f, kl, 0, 330 - int(30 * max(0, 1 - t * 6)), k)
                if ia > 0 or t > 3.4:
                    kk = kotak(jj, None, t if ia else t - 3.4)
                    if kk:
                        tempel(f, kk[0], kk[1], kk[2], 1.)
            elif a['j'] == 'papan':
                redup(f, .5)
                k = min(1, t * 5) * min(1, (a['l'] - t) * 6)
                tempel(f, pp, 0, 390 + int(40 * max(0, 1 - t * 5)), k)
            else:
                redup(f, .42)
                k = min(1, t * 3)
                tempel(f, logo, 100, 560, k)
                if i == 0:
                    ak, d = lembar(W, 620)
                    for q2, x in enumerate(lipat('Besok kita lanjutkan perjalanan dari gang ke arena nasional.', huruf(52), 860)):
                        d.text((W / 2, 40 + q2 * 70), x, font=huruf(52), fill='white', anchor='mm')
                    if promo:
                        d.text((W / 2, 330), 'haqstudio.my.id', font=huruf(66, j='judul'), fill=KN, anchor='mm')
                        d.text((W / 2, 410), 'Gratis untuk Android dan PC', font=huruf(42), fill='white', anchor='mm')
                    d.text((W / 2, 330 if not promo else 510), '@haqstudioid', font=huruf(38, j='mono'), fill=(255, 255, 255, 190), anchor='mm')
                    ak = np.asarray(ak)
                tempel(f, ak, 0, 1010, max(0, min(1, (t - .5) * 3)))
            if sub and T / F - teks_t0 < panjang:
                tt = T / F - teks_t0
                n = min(len(sub) - 1, int(tt / (panjang / len(sub))))
                s = sub[n].ambil(tt - n * panjang / len(sub))
                tempel(f, s, 0, 1470 - s.shape[0], 1.)
            tempel(f, kp, 0, 0, 1.)
            if T == 66:
                sampul = Image.fromarray(f)
            pr.stdin.write(f.tobytes())
            T += 1
    pr.stdin.close()
    pr.wait()
    sampul.save(nama + '.jpg', quality=88)
    # 3. suara
    D = T / F
    n = int(D * SR)
    mus = np.tile(bunyi(R + f"assets/musik/{v['musik']}.ogg"), 8)[:n].copy()
    lat = np.tile(bunyi(R + 'assets/suara/latar_1.ogg'), 4)[:n]
    sfx, vo = np.zeros(n, np.float32), np.zeros(n, np.float32)

    def taruh(k, a, t, b):
        i = max(0, int(t * SR))
        m = min(len(a), n - i)
        if m > 0:
            k[i:i + m] += a[:m] * b
    bebas = 0.4
    terpakai = set()
    for t, a, l in EV:
        taruh(sfx, desir(seed=int(t * 7) + 1), t + (.25 if a['a'] == 0 and a['j'] == 'klip' else -.1), .55)
        if a['tag'] == 'gol':
            taruh(sfx, bunyi(R + f"assets/suara/sorak_{rng.randint(1, 5)}.ogg"), t + .8, .5)
        if a['tag'] == 'tembak' and g.isi[a['n']]['diam'] - a['a'] > 0:
            taruh(sfx, bunyi(sorted(glob.glob(R + 'assets/suara/tendang*.ogg'))[rng.randint(0, 9)]), t + (g.isi[a['n']]['diam'] - a['a']) / F, .7)
        kunci = [a['s']] if a['s'] else ([rng.choice(SUARA[a['tag']])] if a['tag'] in SUARA else [])
        if not kunci or t + .5 < bebas:
            continue
        k = kunci[0] % ('gang' if v['lap'] == 'gang' else v['lap']) if '%s' in kunci[0] else kunci[0]
        c = glob.glob(R + (f'assets/komentar/{k[1:]}_[0-9].ogg' if k[0] == '/' else f'assets/komentar/rekan/{k}_[0-9].ogg'))
        c = [x for x in sorted(c) if x not in terpakai] or c
        if not c:
            print('suara tidak ada', k)
            continue
        c = rng.choice(c)
        terpakai.add(c)
        s = bunyi(c)
        taruh(vo, s, t + .5, 1.0)
        bebas = t + .5 + len(s) / SR + .6
    e = nd.uniform_filter1d((np.abs(vo) > .01).astype(np.float32), int(SR * .5))
    turun = 1 - .68 * np.clip(e * 3, 0, 1)
    x = mus * .42 * turun + lat * .16 * turun + sfx * .6 + vo * 1.15
    x[-int(SR * 1.2):] *= np.linspace(1, 0, int(SR * 1.2))
    x = np.tanh(x * 1.1) * .93
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', nama + '.v.mp4', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '128k', '-ac', '2', '-movflags', '+faststart', nama + '.mp4'], input=x.astype(np.float32).tobytes())
    os.remove(nama + '.v.mp4')
    isi = next((b[2] for b in v['baris'] if BIASA(b[0])), '').replace(' / ', ' ')
    cap = f"{v['hook'].capitalize().rstrip('.')}. {isi} {v['tanya']}" + (' Main gratis di haqstudio.my.id.' if promo else '')
    open(nama + '.txt', 'w', encoding='utf8').write(f"Jam tayang: {SLOT[v['no'] - 1]} WIB (YouTube Shorts 10-20 menit sesudahnya)\nJudul: {v['judul']}\n\n{cap}\n\n{TAG}{' #androidgames' if promo else ''}\n")
    g.simpan()
    print('jadi', nama, round(D, 1), 'detik', os.path.getsize(nama + '.mp4') // 1024, 'KB', flush=True)


if __name__ == '__main__':
    V = baca_naskah(sys.argv[2])
    pilih = [int(x) for x in sys.argv[4:]]
    g = Gudang(sys.argv[1], os.environ.get('PAKAI', sys.argv[1] + '/pakai.json'))
    for v in V:
        if not pilih or v['no'] in pilih:
            buat(v, g, sys.argv[3])
