"""Menyusun musik permainan dari rekaman alat musik asli berlisensi CC0:
    git clone https://github.com/sgossner/VCSL ; git clone https://github.com/sgossner/VSCO-2-CE
    python3 tools/bikin_musik.py folder_vcsl folder_vsco [nama ...]
Hasilnya assets/musik/*.ogg. Perlu numpy, scipy, dan ffmpeg."""
import os, re, subprocess, sys
import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

R = 44100
AKAR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VC, VS = (sys.argv + ["", ""])[1:3]
rng = np.random.default_rng(27)
NADA = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}
NADA.update({"Bb": 10, "Eb": 3, "Ab": 8, "Db": 1, "Gb": 6})


def midi(s):
    m = re.fullmatch(r"([A-G][#b]?)(-?\d)", s)
    return NADA[m[1]] + 12 * (int(m[2]) + 1)


# ------------------------------------------------------------------ rekaman
_isi = {}


def baca(p):
    if p not in _isi:
        b = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", "2", "-ar", str(R), "-"], capture_output=True).stdout
        x = np.frombuffer(b, "<f4").reshape(-1, 2).astype(np.float64)
        k = np.abs(x).max(1)
        a = int(np.argmax(k > 0.04 * k.max()))          # buang senyap di depan
        x = x[max(0, a - 60):] / k.max()
        x[:40] *= np.linspace(0, 1, 40)[:, None]
        _isi[p] = x
    return _isi[p]


def tinggi_nada(x, kira):
    """Nada sebenarnya (midi, pecahan) dekat nada pada nama berkasnya; oktafnya dicari sendiri."""
    y = x[int(0.03 * R):int(0.45 * R)].mean(1)
    if len(y) < 4096:
        y = np.pad(y, (0, 4096 - len(y)))
    f = np.abs(np.fft.rfft(y * np.hanning(len(y)), 1 << 18))
    q = np.fft.rfftfreq(1 << 18, 1 / R)
    baik, skor = kira, -1.0
    for o in (-12, 0, 12):
        for d in np.arange(-0.9, 0.91, 0.05):
            f0 = 440 * 2 ** ((kira + o + d - 69) / 12)
            s = sum(np.interp(f0 * h, q, f) / h ** 0.5 for h in (1, 2, 3, 4)) - 0.8 * sum(np.interp(f0 * (h - 0.5), q, f) for h in (1, 2))
            if s > skor:
                baik, skor = kira + o + d, s
    return baik


class Alat:
    """Alat bernada: rekaman terdekat digeser ke nada yang diminta."""

    def __init__(s, folder, saring, geser=0):
        s.r = []
        for d, _, ff in sorted(os.walk(folder)):
            for n in sorted(ff):
                m = re.search(r"_([A-G]#?)(-?\d)_", n)
                if n.endswith(".wav") and m and re.search(saring, n):
                    s.r.append([os.path.join(d, n), midi(m[1] + m[2]) + geser])
        s.nada = {}
        assert s.r, folder

    def ambil(s, m, d, lepas=0.08):
        dekat = min(abs(k - m) for _, k in s.r)
        calon = [p for p, k in s.r if abs(k - m) <= dekat]
        p = calon[rng.integers(len(calon))]
        x = baca(p)
        if p not in s.nada:
            s.nada[p] = tinggi_nada(x, dict(map(tuple, s.r))[p])
        asli = s.nada[p]
        asli += 12 * round((dict(map(tuple, s.r))[p] - asli) / 12)      # oktafnya menurut nama berkas
        n = 2 ** ((m - asli) / 12)
        pj = min(int((d + lepas) * R), int(len(x) / n) - 2)
        i = np.arange(pj) * n
        j = i.astype(int)
        w = (i - j)[:, None]
        y = x[j] * (1 - w) + x[j + 1] * w
        a = int(d * R)
        if a < pj:
            y[a:] *= np.exp(-np.arange(pj - a) / (lepas * R / 4))[:, None]
        y[-200:] *= np.linspace(1, 0, min(200, len(y)))[:, None]
        return y


class Tabuh:
    """Alat tanpa nada: salah satu rekaman dipilih acak supaya tidak seperti mesin."""

    def __init__(s, folder, saring):
        s.p = [os.path.join(d, n) for d, _, ff in sorted(os.walk(folder)) for n in sorted(ff) if n.endswith(".wav") and re.search(saring, n)]
        assert s.p, (folder, saring)

    def ambil(s, nada=0.0, d=9.0):
        x = baca(s.p[rng.integers(len(s.p))])
        n = 2 ** ((nada + rng.normal(0, 0.12)) / 12)
        i = np.arange(min(int(len(x) / n) - 2, int(d * R))) * n
        j = i.astype(int)
        y = x[j] * (1 - (i - j)[:, None]) + x[j + 1] * (i - j)[:, None]
        e = min(len(y), 1500)
        y[-e:] *= np.linspace(1, 0, e)[:, None]
        return y


# ------------------------------------------------------------------ meja campur
def saring(x, lo=None, hi=None, o=2):
    if lo:
        x = sosfilt(butter(o, lo, "highpass", fs=R, output="sos"), x, axis=0)
    if hi:
        x = sosfilt(butter(o, hi, "lowpass", fs=R, output="sos"), x, axis=0)
    return x


def ruang(d=1.4, lo=250, hi=6500):
    n = int(d * R)
    h = rng.normal(0, 1, (n, 2)) * np.exp(-np.arange(n) / R * 6.0 / d)[:, None]
    h[: int(0.012 * R)] *= 0.0
    h = saring(h, lo, hi)
    return h / np.sqrt((h ** 2).sum(0)).mean()


class Lagu:
    def __init__(s, bpm, bar, putar=True):
        s.k = 60.0 / bpm              # detik per ketuk
        s.bar, s.putar = bar, putar
        s.n = int(bar * 4 * s.k * R)
        s.jalur = {}

    def tulis(s, jalur, ketuk, x, keras=1.0, geser=0.0):
        b = s.jalur.setdefault(jalur, np.zeros((s.n + 6 * R, 2)))
        a = int((ketuk * s.k + (rng.normal(0, 0.0025) if ketuk > 0 else 0.0)) * R)
        a = max(a, 0)
        x = x[: len(b) - a] * keras
        kn = min(1.0, 1.0 + geser)
        kr = min(1.0, 1.0 - geser)
        b[a:a + len(x)] += x * [kr, kn]

    def jadi(s, nama, atur, lufs=-16.0, ekor=2.0):
        """atur: jalur -> (keras, gema, filter bawah, filter atas)"""
        tot = np.zeros((s.n + 6 * R, 2))
        gema = np.zeros_like(tot)
        for j, x in s.jalur.items():
            g, w, lo, hi = atur[j]
            x = saring(x, lo, hi)
            p = np.sqrt(np.mean(x[np.abs(x).max(1) > 1e-4] ** 2) + 1e-12)
            x = x / p * 0.1 * g
            tot += x
            gema += x * w
        tot += fftconvolve(gema, ruang(), axes=0)[: len(tot)]
        if s.putar:                  # ekornya disambung ke awal, jadi putarannya tidak terputus
            tot[: 6 * R] += tot[s.n:]
            tot = tot[: s.n]
        else:
            tot = tot[: s.n + int(ekor * R)]
            e = int(min(ekor, 1.5) * R)
            tot[-e:] *= np.linspace(1, 0, e)[:, None] ** 2
        tot = saring(np.concatenate([tot[-R:], tot]), 32)[R:] if s.putar else saring(tot, 32)
        tot = tot + 0.6 * saring(tot, 2500) - 0.25 * saring(tot, None, 110)      # pengeras suara HP lemah di nada rendah
        tot /= np.percentile(np.abs(tot), 99.7) * 1.25
        tot = np.tanh(tot * 1.15) / np.tanh(1.15)
        keluar = os.path.join(AKAR, "assets", "musik")
        os.makedirs(keluar, exist_ok=True)
        ke = os.path.join(keluar, nama + ".ogg")
        mentah = (tot * 0.89).astype("<f4").tobytes()
        ukur = subprocess.run(["ffmpeg", "-hide_banner", "-f", "f32le", "-ac", "2", "-ar", str(R), "-i", "-", "-af", "ebur128", "-f", "null", "-"], input=mentah, capture_output=True).stderr.decode()
        kini = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", ukur)[-1])
        g = min(10 ** ((lufs - kini) / 20), 0.94 / np.abs(tot * 0.89).max())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(R), "-i", "-", "-c:a", "libvorbis", "-q:a", "5", ke],
                       input=(tot * 0.89 * g).astype("<f4").tobytes(), check=True)
        print("%-10s %5.1f dtk  %.1f LUFS -> %.1f  puncak %.2f  %d KB" % (nama, len(tot) / R, kini, kini + 20 * np.log10(g), np.abs(tot * 0.89 * g).max(), os.path.getsize(ke) // 1024))


# ------------------------------------------------------------------ alat
S1 = VC + "/Idiophones/Struck Idiophones/"
M1 = VC + "/Membranophones/Struck Membranophones/"
A = {}


def siapkan():
    A.update(
        marimba=Alat(S1 + "Marimba", r"med|loud", 12), kolintang=Alat(S1 + "Balafon", r"hardM.*vl[23]", 12),
        trompet=Alat(VS + "/Brass/Trumpet/stac", r"_v3_", 12), trompet_p=Alat(VS + "/Brass/Trumpet/sus", r"_v3_", 12),
        trombon=Alat(VS + "/Brass/Tenor Trombone/stac", r"_v[34]_", 12), trombon_p=Alat(VS + "/Brass/Tenor Trombone/sus", r"_v3_", 12),
        horn=Alat(VS + "/Brass/F Horn/sus", r"_v3_", 12), tuba=Alat(VS + "/Brass/Tuba/stac", r"_v2_", 12),
        biola=Alat(VS + "/Strings/Violin Section/Spic", r".", 12), biola_p=Alat(VS + "/Strings/Violin Section/susVib", r".", 12),
        celo=Alat(VS + "/Strings/Cello Section/spic", r".", 12), celo_p=Alat(VS + "/Strings/Cello Section/susvib", r".", 12),
        bas=Alat(VS + "/Strings/Solo Contrabass/Pizz", r".", 12))
    for n, f, s in [("tepuk", S1 + "Claps", r"^Clap_"), ("tepuk1", S1 + "Claps", r"SoloClap_vl[34]"), ("dug", M1 + "Bass Drum 1", r"hit_v[57]"),
                    ("bedug", M1 + "Bass Drum 2", r"hit_(f|ff|mf\d)\."), ("tak", M1 + "Conga", r"Quinto_HitN_v3"), ("tung", M1 + "Conga", r"Conga_HitN_v3"),
                    ("dung", M1 + "Conga", r"Tumba_HitN_v[34]"), ("bongo", M1 + "Bongos", r"Hit1_v3"), ("rebana", M1 + "Frame Drum", r"HDrumL_Hit_v3"),
                    ("rebana_k", M1 + "Frame Drum", r"HDrumS_Hit(Muted)?_v3"), ("darbuka", M1 + "Darbuka", r"[34]_hit_vl2"),
                    ("snar", M1 + "Snare Drum, Modern 1", r"HitSN_v[79]"), ("snar_r", M1 + "Snare Drum, Modern 1", r"rollSN_v[45]"),
                    ("tom", M1 + "Tom 1", r"HitS_v4"), ("tenor", M1 + "Legacy Toms", r"_fff?_"), ("kecrek", S1 + "Shaker, Small", r"Faster"),
                    ("rebana_g", S1 + "Tambourine 1", r"Hit_v2|Shake"), ("simbal", S1 + "Suspended Cymbal 1", r"hit_(f|fff|stick_f)1"),
                    ("simbal2", S1 + "Clash Cymbals 1", r"ff\d|mf\d"), ("gong", S1 + "Gong 1", r"gong_f"), ("agogo", S1 + "Agogo Bells", r"^Agogo.*v[23]"), ("kajon", S1 + "Cajon", r"hit[23]_f")]:
        A[n] = Tabuh(f, s)


def bas_sintetis(m, d):
    """Bas listrik: gergaji yang diredam, dengan sinus di bawahnya."""
    t = np.arange(int((d + 0.05) * R)) / R
    f = 440 * 2 ** ((m - 69) / 12)
    x = sum(np.sin(2 * np.pi * f * h * t) / h * np.exp(-t * (1.5 + 2.2 * h)) for h in range(1, 14))
    x = 0.75 * x + 0.8 * np.sin(2 * np.pi * f * t) * np.exp(-t * 1.6)
    e = np.minimum(1, t / 0.004) * np.clip((d + 0.05 - t) / 0.05, 0, 1)
    return np.repeat((x * e)[:, None], 2, 1)


def tendang_sub(d=0.28):
    t = np.arange(int(d * R)) / R
    x = np.sin(2 * np.pi * np.cumsum(48 + 110 * np.exp(-t * 38)) / R) * np.exp(-t * 13)
    return np.repeat(x[:, None], 2, 1)


AKOR = {"Dm": [62, 65, 69], "Bb": [58, 62, 65], "F": [60, 65, 69], "C": [60, 64, 67], "Gm": [58, 62, 67], "A": [57, 61, 64], "Am": [57, 60, 64],
        "G": [59, 62, 67], "D": [57, 62, 66], "Em": [59, 64, 67], "Bm": [59, 62, 66]}
DASAR = {"Dm": 38, "Bb": 34, "F": 41, "C": 36, "Gm": 31, "A": 33, "Am": 33, "G": 31, "D": 38, "Em": 40, "Bm": 35}


def pukul(l, jalur, alat, bar, pola, keras=1.0, geser=0.0, nada=0.0):
    """pola: 16 huruf per bar; x keras, o sedang, . pelan, - diam."""
    for i, c in enumerate(pola):
        if c in "xo.":
            v = {"x": 1.0, "o": 0.68, ".": 0.36}[c] * rng.uniform(0.9, 1.05)
            l.tulis(jalur, bar * 4 + i / 4.0, A[alat].ambil(nada), keras * v, geser)


def lagukan(l, jalur, bar, isi, pendek, panjang, geser_nada=0, keras=1.0, geser=0.0):
    """isi: [(ketuk, lama, nada)]"""
    for k, d, n in isi:
        a = A[pendek] if d <= 0.55 else A[panjang]
        l.tulis(jalur, bar * 4 + k, a.ambil(midi(n) + geser_nada, d * l.k * 0.92, 0.12), keras, geser)


KAIT = [
    [(0, .75, "A4"), (.75, .75, "D5"), (1.5, 1, "F5"), (2.5, .5, "E5"), (3, .5, "D5"), (3.5, .5, "C5")],
    [(0, 1.5, "D5"), (1.5, .5, "A#4"), (2, .5, "D5"), (2.5, 1.25, "F5")],
    [(0, .75, "C5"), (.75, .75, "F5"), (1.5, 1, "A5"), (2.5, .5, "G5"), (3, .5, "F5"), (3.5, .5, "E5")],
    [(0, 1.5, "G5"), (1.5, .5, "E5"), (2, .5, "C5"), (2.5, 1.25, "E5")],
    [(0, .75, "A4"), (.75, .75, "D5"), (1.5, 1, "F5"), (2.5, .5, "E5"), (3, .5, "D5"), (3.5, .5, "C5")],
    [(0, 1.5, "D5"), (1.5, .5, "F5"), (2, .5, "A#5"), (2.5, 1.25, "A5")],
    [(0, .5, "G5"), (.5, .5, "G5"), (1, .5, "F5"), (1.5, 1, "G5"), (2.5, .5, "F5"), (3, .5, "E5"), (3.5, .5, "C5")],
    [(0, 2.5, "D5"), (2.75, .25, "A4"), (3, .25, "A4"), (3.5, .25, "C5")],
]
JALAN = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "Dm"]


def irama(l, b, isi=0, penuh=True):
    """Satu bar tabuhan: dug di ketukan, tepuk di 2 dan 4, dan kendang ala koplo."""
    for k in ([0, 1.5, 2.5] if b % 2 == 0 else [0, 1.5, 2, 3.25]):
        l.tulis("dug", b * 4 + k, tendang_sub(), 1.0)
        l.tulis("dug", b * 4 + k, A["dug"].ambil(0, 0.5), 0.5)
    if penuh:
        for k in (1, 3):
            l.tulis("tepuk", b * 4 + k, A["tepuk"].ambil(), 1.0)
            l.tulis("tepuk", b * 4 + k + 0.012, A["tepuk1"].ambil(), 0.6, 0.3)
            l.tulis("tepuk", b * 4 + k, A["snar"].ambil(0, 0.4), 0.45)
    pukul(l, "kendang", "tak", b, ["--x--.x--.x--.x-", "--x--.x-.-x-x.xx"][b % 2], 0.9, 0.25)
    pukul(l, "kendang", "tung", b, ["x--.--o-x---.-o-", "x--.--o-x-.-o---"][b % 2], 0.8, -0.1)
    pukul(l, "kendang", "dung", b, ["------x-------x-", "------x-----x---"][b % 2], 1.0, -0.25)
    pukul(l, "kecrek", "kecrek", b, "x.o.x.o.x.o.x.oo", 1.0, 0.35)
    if isi:
        pukul(l, "isian", "tom", b, "--------o-x-xoxx", 1.0, -0.2)
        pukul(l, "isian", "bongo", b, "----------.x.xxx", 0.8, 0.3)


def bas(l, b, akor, gaya=0):
    d = DASAR[akor]
    for k, lama, o in ([(0, .7, 0), (.75, .25, 0), (1.5, .5, 12), (2.5, .5, 0), (3, .25, 7), (3.5, .4, 12)] if gaya == 0 else [(0, 1.4, 0), (1.5, 1.0, 0), (2.5, .5, 7), (3, .9, 12)]):
        l.tulis("bas", b * 4 + k, bas_sintetis(d + o, lama * l.k), 1.0)


def kolintang(l, b, akor, pola=(0, 2, 1, 2, 0, 1, 2, 1), langkah=(0, .75, 1.5, 2, 2.5, 3, 3.25, 3.75), alat="marimba", naik=0, keras=1.0, geser=-0.3):
    for i, k in enumerate(langkah):
        l.tulis(alat, b * 4 + k, A[alat].ambil(AKOR[akor][pola[i % len(pola)]] + naik, 0.5, 0.3), keras * (1.0 if i % 3 == 0 else 0.75), geser)


def menu():
    l = Lagu(108, 40)
    for b in range(40):
        bag, i = b // 8, b % 8
        ak = JALAN[i]
        irama(l, b, i == 7, penuh=not (bag == 3 and i < 4))
        if i == 0:
            l.tulis("simbal", b * 4, A["simbal2"].ambil(0, 3.0), 1.0)
        bas(l, b, ak, 1 if bag == 3 else 0)
        kolintang(l, b, ak, keras=0.9)
        if bag in (0, 2, 4):
            kolintang(l, b, ak, (2, 1, 0, 2, 1, 2), (.5, 1.25, 1.75, 2.75, 3.25, 3.5), "kolintang", 12, 0.8, 0.35)
        if bag in (1, 2, 4):
            lagukan(l, "trompet", b, KAIT[i], "trompet", "trompet_p", 0, 1.0, 0.12)
            lagukan(l, "trombon", b, KAIT[i], "trombon", "trombon_p", -12, 1.0, -0.15)
        if bag == 3:                 # bagian tenang: gesek panjang dan kolintang yang bernyanyi
            for j, n in enumerate(AKOR[ak]):
                l.tulis("gesek", b * 4, A["biola_p" if j else "celo_p"].ambil(n + (0 if j else -12), 4 * l.k, 0.3), 0.8, 0.3 * (j - 1))
            for k, d, n in KAIT[i]:
                l.tulis("kolintang", b * 4 + k, A["kolintang"].ambil(midi(n), d * l.k, 0.4), 1.2, 0.1)
        if bag in (2, 4):
            for k in range(8):
                l.tulis("biola", b * 4 + k / 2, A["biola"].ambil(AKOR[ak][k % 3] + 12, 0.25, 0.1), 0.8 if k % 2 else 1.0, 0.3)
                l.tulis("biola", b * 4 + k / 2, A["celo"].ambil(DASAR[ak] + 12, 0.25, 0.1), 0.8 if k % 2 else 1.0, -0.3)
            for j, n in enumerate(AKOR[ak]):
                l.tulis("horn", b * 4, A["horn"].ambil(n, 1.4 * l.k, 0.2), 0.8, -0.2)
                l.tulis("horn", b * 4 + 2.5, A["horn"].ambil(n, 1.2 * l.k, 0.2), 0.8, -0.2)
            pukul(l, "kecrek", "rebana_g", b, "--x---x---x---x-", 0.6, -0.3)
    l.jadi("menu", dict(dug=(1.15, 0, None, 3000), tepuk=(0.62, .10, 250, None), kendang=(0.72, .08, 90, None), kecrek=(0.20, .03, 2500, None), isian=(0.45, .10, 80, None),
                        simbal=(0.28, .05, 400, None), bas=(1.0, 0, None, 900), marimba=(0.62, .14, 150, None), kolintang=(0.46, .16, 200, None), trompet=(0.62, .14, 180, 9000),
                        trombon=(0.52, .12, 110, 7000), gesek=(0.5, .25, 120, None), biola=(0.34, .16, 150, None), horn=(0.34, .2, 120, 5000)))


def tim():
    """Lebih santai, untuk layar tim, karier, dan toko."""
    l = Lagu(96, 32)
    ak8 = ["G", "D", "Em", "C", "G", "D", "C", "D"]
    nyanyi = [
        [(0, 1, "B4"), (1, .5, "D5"), (1.5, 1.5, "G5"), (3, .5, "F#5"), (3.5, .5, "E5")], [(0, 1.5, "F#5"), (1.5, .5, "E5"), (2, 1.75, "D5")],
        [(0, 1, "E5"), (1, .5, "G5"), (1.5, 1.5, "B5"), (3, .5, "A5"), (3.5, .5, "G5")], [(0, 1.5, "E5"), (1.5, .5, "D5"), (2, 1.75, "C5")],
        [(0, 1, "B4"), (1, .5, "D5"), (1.5, 1.5, "G5"), (3, .5, "A5"), (3.5, .5, "B5")], [(0, 1.5, "A5"), (1.5, .5, "F#5"), (2, 1.75, "D5")],
        [(0, .5, "E5"), (.5, .5, "G5"), (1, .5, "E5"), (1.5, 1, "D5"), (2.5, .5, "C5"), (3, 1, "E5")], [(0, 2.5, "D5"), (3, .5, "A4"), (3.5, .5, "B4")]]
    for b in range(32):
        bag, i = b // 8, b % 8
        ak = ak8[i]
        for k in ([0, 2.5] if b % 2 == 0 else [0, 1.75, 2.5]):
            l.tulis("dug", b * 4 + k, tendang_sub(), 1.0)
        for k in (1, 3):
            l.tulis("tepuk", b * 4 + k, A["kajon"].ambil(0, 0.5), 0.7)
            l.tulis("tepuk", b * 4 + k, A["tepuk1"].ambil(), 0.7, 0.2)
        pukul(l, "kecrek", "kecrek", b, "o.x.o.x.o.x.o.x.", 1.0, 0.35)
        pukul(l, "kendang", "rebana_k", b, "--.-x-.---.-x--.", 0.8, -0.3)
        pukul(l, "kendang", "tung", b, "x-----o---x-----", 0.8, 0.1)
        if i == 7:
            pukul(l, "kendang", "bongo", b, "--------.-o-x-xx", 0.9, 0.3)
        d = DASAR[ak]
        for k, lama, o in [(0, 1.3, 12), (1.5, .5, 19), (2.5, 1.2, 12)]:
            l.tulis("bas", b * 4 + k, A["bas"].ambil(d + o, lama * l.k, 0.15), 1.0)
            l.tulis("bas2", b * 4 + k, bas_sintetis(d + (12 if d < 34 else 0), lama * l.k), 1.0)
        kolintang(l, b, ak, (0, 1, 2, 1, 0, 2), (0, .5, 1.25, 2, 2.75, 3.5))
        if bag in (1, 3):
            for k, dd, n in nyanyi[i]:
                l.tulis("kolintang", b * 4 + k, A["kolintang"].ambil(midi(n), dd * l.k, 0.5), 1.0, 0.15)
        if bag == 2:
            lagukan(l, "horn", b, nyanyi[i], "horn", "horn", -12, 1.0, -0.1)
        if bag >= 2:
            for j, n in enumerate(AKOR[ak]):
                l.tulis("gesek", b * 4, A["biola_p" if j else "celo_p"].ambil(n + (0 if j else -12), 4 * l.k, 0.35), 0.8, 0.3 * (j - 1))
        if i == 0:
            l.tulis("simbal", b * 4, A["simbal"].ambil(0, 3.0), 0.7)
    l.jadi("tim", dict(dug=(0.8, 0, None, 2500), tepuk=(0.5, .14, 200, None), kecrek=(0.17, .04, 2500, None), kendang=(0.5, .12, 90, None), bas=(0.62, .03, 45, 3000), bas2=(0.5, 0, None, 500),
                       marimba=(0.66, .2, 150, None), kolintang=(0.56, .22, 200, None), horn=(0.52, .22, 110, 5000), gesek=(0.40, .28, 120, None), simbal=(0.16, .05, 500, None)))


def masuk():
    """Lorong menuju lapangan: tabuhan besar yang makin ramai, 8 bar."""
    l = Lagu(100, 8, False)
    for b, ak in enumerate(["Dm", "Dm", "Bb", "C", "Dm", "F", "Gm", "A"]):
        pukul(l, "bedug", "bedug", b, "x-----x---x-----" if b < 4 else "x-----x-x-x---x-", 1.0)
        pukul(l, "tenor", "tenor", b, ["----------------", "------------o-xx", "--o---o---o-x-xx", "--o-o-o-o-x-xxxx"][min(b // 2, 3)], 0.8, 0.2)
        pukul(l, "tepuk", "tepuk", b, "----x-------x---" if b >= 4 else "----------------", 0.9)
        for k in range(16 if b >= 4 else 8):
            q = k / (4 if b >= 4 else 2)
            l.tulis("celo", b * 4 + q, A["celo"].ambil(DASAR[ak] + 12 + (0 if k % 4 else 0), 0.22, 0.1), 1.0 if k % 4 == 0 else 0.7, -0.2)
            if b >= 2:
                l.tulis("biola", b * 4 + q, A["biola"].ambil(AKOR[ak][k % 3] + 12, 0.2, 0.1), 1.0 if k % 4 == 0 else 0.7, 0.3)
        for j, n in enumerate(AKOR[ak]):
            l.tulis("horn", b * 4, A["horn"].ambil(n - (12 if b < 4 else 0), 3.8 * l.k, 0.2), 0.5 + 0.07 * b, -0.2 + 0.2 * j)
        l.tulis("bas", b * 4, bas_sintetis(DASAR[ak], 3.6 * l.k), 1.0)
        if b >= 4:
            lagukan(l, "trompet", b, [KAIT[0], KAIT[2], KAIT[6], [(0, 1.5, "A5"), (1.5, .5, "G5"), (2, .5, "E5"), (2.5, 1.5, "C#5")]][b - 4], "trompet", "trompet_p", 0, 1.0, 0.1)
            lagukan(l, "trompet", b, [KAIT[0], KAIT[2], KAIT[6], [(0, 1.5, "A5"), (1.5, .5, "G5"), (2, .5, "E5"), (2.5, 1.5, "C#5")]][b - 4], "trombon", "trombon_p", -12, 0.8, -0.15)
    l.tulis("simbal", 0, A["gong"].ambil(0, 6.0), 1.0)
    l.tulis("simbal", 16, A["simbal2"].ambil(0, 4.0), 1.0)
    for x, n in (("horn", 62), ("horn", 65), ("horn", 69), ("trompet_p", 74), ("trombon_p", 50)):
        l.tulis("horn", 32, A[x].ambil(n, 1.3, 0.5), 1.1)
    l.tulis("simbal", 32, A["simbal2"].ambil(0, 4.0), 1.0)
    l.tulis("bedug", 32, A["bedug"].ambil(0, 3.0), 1.2)
    l.jadi("masuk", dict(bedug=(1.2, .12, None, 4000), tenor=(0.55, .14, 80, None), tepuk=(0.4, .16, 250, None), celo=(0.5, .16, 70, None), biola=(0.36, .18, 150, None), horn=(0.55, .24, 100, 6000),
                         bas=(0.7, 0, None, 600), trompet=(0.7, .16, 130, 9000), simbal=(0.35, .1, 60, None)), ekor=3.0)


def tabuh():
    """Tabuhan suporter di pinggir lapangan: bedug, tenor, dan tepuk tangan. Berputar selama laga."""
    l = Lagu(118, 16)
    for b in range(16):
        g = b // 4
        pola = [("x---x---x-x-x---", "--------------xx", "----x-------x---"), ("x--x--x-x--x--x-", "----x-------x---", "----x-------x---"),
                ("x---x---x-x-x---", "--x---x---x-x-xx", "x---x---x-x-x---"), ("x-x-x---x-x-x---", "------xx------xx", "x-x-x---x-x-x---")][g]
        pukul(l, "bedug", "bedug", b, pola[0], 1.0)
        pukul(l, "tenor", "tenor", b, pola[1], 0.8, 0.2)
        for r in range(5):           # beberapa orang, tidak tepat bersamaan
            for i, c in enumerate(pola[2]):
                if c == "x":
                    l.tulis("tepuk", b * 4 + i / 4 + rng.uniform(0, 0.05), A["tepuk" if r < 3 else "tepuk1"].ambil(rng.uniform(-2, 2)), rng.uniform(.5, 1), rng.uniform(-.7, .7))
        if g == 1:
            pukul(l, "agogo", "agogo", b, "x--x--x---x-x---", 0.8, -0.3)
    l.jadi("tabuh", dict(bedug=(1.0, .22, None, 3500), tenor=(0.6, .24, 90, 7000), tepuk=(0.6, .24, 250, 9000), agogo=(0.25, .2, 300, 8000)), lufs=-19.0)


def menang():
    l = Lagu(120, 3, False)
    for k, d, n in [(0, .5, "A4"), (.5, .25, "A4"), (.75, .25, "A4"), (1, 1, "D5"), (2, .75, "F#5"), (2.75, .25, "E5"), (3, .5, "F#5"), (3.5, .5, "G5"), (4, 3.2, "A5")]:
        for a, g, v in (("trompet", 0, 1.0), ("trombon", -12, .8), ("horn", -12, .6)):
            p = a if a == "horn" else (a if d <= .5 else a + "_p")
            l.tulis("brass", k, A[p].ambil(midi(n) + g, d * l.k * .95, .3), v, {"trompet": .15, "trombon": -.2, "horn": 0}[a])
    for n in (50, 57, 62, 66, 69, 74):
        l.tulis("brass", 4, A["horn" if n < 70 else "trompet_p"].ambil(n, 3.2 * l.k, .5), .5)
    l.tulis("bas", 1, bas_sintetis(38, 1.4), 1.0); l.tulis("bas", 4, bas_sintetis(38, 1.7), 1.0)
    pukul(l, "tabuh", "tenor", 0, "o-xxx---o-xxxxxx", 1.0)
    pukul(l, "tabuh", "bedug", 0, "x---x---x---x-x-", 1.0)
    for b in (1, 2):
        pukul(l, "tepuk", "tepuk", b, "x---x---x-x-x---" if b == 1 else "x---------------", 1.0)
        pukul(l, "tabuh", "bedug", b, "x---x---x-x-x---" if b == 1 else "x---------------", 1.0)
    l.tulis("simbal", 4, A["simbal2"].ambil(0, 5.0), 1.0)
    l.jadi("menang", dict(brass=(.9, .2, 100, 9000), bas=(.6, 0, None, 700), tabuh=(.7, .12, None, None), tepuk=(.4, .14, 250, None), simbal=(.3, .1, 300, None)), ekor=2.0)


def kalah():
    l = Lagu(84, 3, False)
    for b, (ak, isi) in enumerate([("Dm", [(0, 1.5, "F5"), (1.5, .5, "E5"), (2, 1.9, "D5")]), ("Bb", [(0, 1.5, "D5"), (1.5, .5, "C5"), (2, 1.9, "A#4")]), ("Dm", [(0, 3.5, "A4")])]):
        for k, d, n in isi:
            l.tulis("kolintang", b * 4 + k, A["marimba"].ambil(midi(n), d * l.k, .6), 1.0, .1)
            l.tulis("horn", b * 4 + k, A["horn"].ambil(midi(n) - 12, d * l.k, .3), .8, -.1)
        for j, n in enumerate(AKOR[ak]):
            l.tulis("gesek", b * 4, A["biola_p" if j else "celo_p"].ambil(n + (0 if j else -12), 4 * l.k, .5), .8, .3 * (j - 1))
        l.tulis("bas", b * 4, A["bas"].ambil(DASAR[ak] + 12, 2.0, .4), 1.0)
    l.jadi("kalah", dict(kolintang=(.6, .28, 150, None), horn=(.5, .26, 110, 4500), gesek=(.55, .3, 110, None), bas=(.6, .1, 45, 2500)), lufs=-18.0, ekor=1.5)


if __name__ == "__main__":
    siapkan()
    for n in sys.argv[3:] or ["menu", "tim", "masuk", "tabuh", "menang", "kalah"]:
        globals()[n]()
