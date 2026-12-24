"""Merakit semua suara lapangan dan penonton dari rekaman asli berlisensi CC0:
    python3 -I tools/bikin_suara.py folder_bahan folder_vcsl [nama ...]
folder_bahan berisi rekaman freesound.org bernama <nomor>.mp3, "logam" (100 CC0 metal and wood SFX, opengameart.org),
"kaki" (footsteps-0, opengameart.org), dan tepuk.wav (applause in a large hall, opengameart.org). Daftar lengkapnya di
CREDITS.md. Hasilnya assets/suara/<nama>_<i>.wav, penonton dan suara latar .ogg. Perlu numpy, scipy, dan ffmpeg."""
import os, subprocess, sys
import numpy as np
from scipy.signal import butter, resample_poly, sosfilt, sosfiltfilt

R = 44100
KELUAR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "suara")
BH, VC, PILIH = sys.argv[1], sys.argv[2], sys.argv[3:]
rng = np.random.default_rng(27)
_isi = {}


def rekam(n, a=0.0, d=None, ch=1):
    """Potongan rekaman: detik ke-a sepanjang d."""
    p = n if n.startswith("/") else os.path.join(BH, n if "." in n else n + ".mp3")
    if (p, ch) not in _isi:
        b = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", str(ch), "-ar", str(R), "-"], capture_output=True).stdout
        _isi[(p, ch)] = np.frombuffer(b, "<f4").reshape(-1, ch).astype(np.float64)
        assert len(_isi[(p, ch)]), p
    x = _isi[(p, ch)][int(a * R):None if d is None else int((a + d) * R)].copy()
    return x[:, 0] if ch == 1 else x


def saring(x, lo=None, hi=None, orde=2):
    for f, j in ((lo, "highpass"), (hi, "lowpass")):
        if f:
            x = sosfilt(butter(orde, f, j, fs=R, output="sos"), x, axis=0)
    return x


def tepi(x, masuk=0.002, keluar=0.05):
    a, b = int(masuk * R), int(keluar * R)
    x = x.copy()
    w = np.ones(len(x))
    w[:a] = np.linspace(0, 1, a)
    w[-b:] = np.minimum(w[-b:], np.cos(np.linspace(0, np.pi / 2, b)) ** 2)
    return x * (w if x.ndim == 1 else w[:, None])


def nada(x, k):
    """Naik (k > 1) atau turun, panjangnya ikut berubah."""
    return resample_poly(x, 1000, int(round(1000 * k)), axis=0)


def kuat(x, jendela=0.03):
    """Keras yang terdengar dari pengeras suara HP: bass di bawah 250 Hz hampir tidak keluar."""
    y = saring(x if x.ndim == 1 else x.mean(1), 250) ** 2
    n = max(1, int(jendela * R))
    return np.sqrt(max(np.convolve(y, np.ones(n) / n, "same").max(), 1e-12))


def padat(x, dorong=1.0):
    """Bass yang tidak terdengar di HP diubah jadi nada atasnya, puncaknya dibulatkan."""
    x = x / np.abs(x).max()
    b = saring(x, None, 220)
    return x + 0.5 * saring(np.tanh(4 * dorong * b), 180, 1400) + 0.35 * saring(x, 900)


def tumpuk(*xs):
    """Menjumlah potongan (x, keras, mulai detik)."""
    n = max(len(x) + int(t * R) for x, _, t in xs)
    y = np.zeros(n if xs[0][0].ndim == 1 else (n, 2))
    for x, k, t in xs:
        i = int(t * R)
        y[i:i + len(x)] += k * x
    return y


def satu(x):
    return x / kuat(x)


def simpan(nama, xs, target=0.16):
    """Semua variasi satu nama sama keras; bedanya antar-nama diatur di scripts/suara.gd."""
    for i, x in enumerate(xs, 1):
        x = x * target / kuat(x)
        p = np.abs(x).max()
        if p > 0.95:      # puncak dibulatkan, tidak dipotong
            x = np.tanh(x / 0.95 * 1.1) * 0.95 / np.tanh(max(1.1 * p / 0.95, 1.1))
        stereo = x.ndim == 2
        f = os.path.join(KELUAR, "%s_%d.%s" % (nama, i, "ogg" if stereo else "wav"))
        k = ["-c:a", "libvorbis", "-q:a", "5"] if stereo else ["-c:a", "pcm_s16le"]
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(R), "-ac", str(2 if stereo else 1), "-i", "-", *k, f],
                       input=x.astype("<f4").tobytes(), check=True)
        print("%-18s %5.2f s  puncak %.2f  kuat %.3f" % (os.path.basename(f), len(x) / R, np.abs(x).max(), kuat(x)))


# ------------------------------------------------------------------ bola
def kena(n, t, d=0.32, geser=1.0):
    return tepi(nada(saring(rekam(n, t - 0.004, d), 55), geser), 0.001, 0.12)


KERAS = [3.93, 8.07, 11.00, 17.51, 18.99, 20.51, 27.40, 28.76]       # 515908: 26 tendangan bola asli
PELAN = [12.26, 13.02, 13.91, 14.68, 15.46, 16.29]


def tendang():
    return [padat(kena("515908", t)) for t in KERAS]


def geledek():
    h = []
    for t, u in ((18.99, 0.86), (20.51, 0.82), (28.76, 0.88), (11.00, 0.84)):
        a = satu(kena("515908", t, 0.4, u))
        b = satu(kena("816823", 0.58, 0.42, u))
        w = np.arange(int(0.5 * R)) / R
        angin = satu(saring(rng.normal(0, 1, len(w)), 500, 2600) * np.minimum(1, w / 0.04) * np.exp(-w * 9))
        h.append(padat(tumpuk((a, 1.0, 0), (b, 0.8, 0), (tepi(angin), 0.12, 0.02)), 1.5))
    return h


def oper():
    return [padat(kena("521825", t, 0.26), 0.7) for t in (0.56, 1.95, 3.65, 4.97, 6.38, 7.82, 9.03, 10.38)]


def sentuh():
    return [padat(kena("515908", t, 0.16, 1.12), 0.5) for t in PELAN]


def kontrol():
    return [padat(kena("515908", t, 0.2, 0.96), 0.6) for t in (14.68, 15.46, 23.52, 25.89, 13.02, 5.14)]


def pantul():
    return [padat(kena(n, t, 0.24), 0.6) for n, t in (("514640", 0.005), ("543179", 0.30), ("543179", 1.98), ("543179", 2.69), ("543179", 3.38))]


def papan():
    h = [padat(kena("543167", t, 0.42)) for t in (0.28, 0.89, 1.59)]
    for t, k, u in ((8.07, "wood_hit_02", 0.8), (17.51, "wood_hit_05", 0.75), (24.69, "wood_slam_02", 0.9)):
        h.append(padat(tumpuk((satu(kena("515908", t, 0.3, 0.9)), 1.0, 0), (satu(tepi(nada(saring(rekam("logam/%s.ogg" % k), 90), u), 0.001, 0.08)), 0.45, 0.002))))
    return h


def tiang():
    """Pipa baja gawang: dentang beberapa nada sekaligus, ditambah pukulan logam dan bola asli."""
    h = []
    for u, t, k in ((1.0, 3.93, "metal_hit_04"), (0.95, 20.51, "metal_hit_01"), (1.06, 27.40, "metal_hit_05"), (0.9, 18.99, "metal_hit_04")):
        w = np.arange(int(1.1 * R)) / R
        d = sum(a * np.sin(2 * np.pi * f * u * w * (1 + 0.0006 * np.exp(-w * 30)) + rng.uniform(0, 6)) * np.exp(-w / l)
                for f, a, l in ((318, .55, .30), (520, 1, .34), (527, .5, .30), (1012, .8, .24), (1655, .55, .17), (2390, .4, .11), (3280, .25, .07), (4410, .15, .04)))
        h.append(tepi(tumpuk((satu(d * np.minimum(1, w / 0.0015)), 1.0, 0), (satu(kena("515908", t)), 0.8, 0), (satu(tepi(saring(rekam("logam/%s.ogg" % k), 200))), 0.5, 0)), 0.001, 0.3))
    return h


def jaring():
    """Bola menahan jaring: bola membentur, tali mendesir, lalu berayun."""
    h = []
    for i in range(4):
        w = np.arange(int(0.75 * R)) / R
        b = saring(rng.normal(0, 1, len(w)), 1500, 7500) * (np.minimum(1, w / 0.02) * np.exp(-w * 11))
        c = saring(rng.normal(0, 1, len(w)), 700, 3000) * np.exp(-((w - rng.uniform(.18, .26)) / 0.09) ** 2)
        butir = np.zeros(len(w))      # simpul tali yang saling bergesek
        for t in rng.exponential(0.12, 70):
            j = int(t * R)
            if j < len(w) - 400:
                butir[j:j + 300] += rng.uniform(.2, 1) * saring(rng.normal(0, 1, 300), 2500) * np.exp(-np.arange(300) / 60) * np.exp(-t * 4)
        h.append(tepi(tumpuk((satu(b), .8, 0), (satu(c), .3, 0), (satu(butir), .5, .01), (satu(saring(kena("515908", PELAN[i], .3, .8), None, 900)), .5, 0)), .002, .2))
    return h


# ------------------------------------------------------------------ badan
def tepis():
    """Telapak sarung tangan menampar bola."""
    h = []
    for i, t in enumerate((0.09, 1.02, 2.87, 4.10, 8.12)):
        h.append(padat(tumpuk((satu(saring(kena("445673", t, 0.2, 0.85), None, 5200)), .9, 0), (satu(kena("515908", KERAS[i], 0.3, .92)), .8, 0)), .8))
    return h


def tangkap():
    a = kena("514989", 0.02, 0.17, 0.9)
    return [padat(tumpuk((satu(a), .8, 0), (satu(saring(kena("445673", t, .2, .75), None, 3500)), .5, .004), (satu(kena("515908", u, .2, .85)), .5, 0)), .7)
            for t, u in ((0.09, 12.26), (1.02, 14.68), (8.12, 15.46))]


def sapu():
    """Badan dan sepatu meluncur di lantai."""
    h = []
    for i in range(4):
        d = rng.uniform(.5, .65)
        w = np.arange(int(d * R)) / R
        gores = saring(rng.normal(0, 1, len(w)), 350, 2600) * (1 + .5 * np.interp(w, np.linspace(0, d, 24), rng.uniform(-1, 1, 24)))
        gores *= np.minimum(1, w / .03) * np.exp(-w * 4.5)
        h.append(tepi(tumpuk((satu(gores), 1, 0), (satu(kena("395331", .17, .4, 1.1)), .5, 0)), .002, .2))
    return h


def jatuh():
    return [padat(tepi(nada(saring(rekam(n, a, d), 60), u), .004, .15), .8)
            for n, a, d, u in (("346694", .47, .5, 1), ("395331", .08, .55, 1), ("504617", .29, .7, 1), ("346694", .47, .5, .9), ("395331", .08, .55, 1.12))]


def langkah():
    """Sol karet di lantai: kena tumit lalu telapak."""
    h = []
    for i in range(1, 7):
        x = rekam("kaki/kaki%02d.ogg" % i)
        a = max(0, int(np.argmax(np.abs(x))) - 260)
        h.append(tepi(saring(x[a:a + int(.12 * R)], 120, 5000), .002, .05))
    return h


def decit():
    """Sol karet mencengkeram lantai kayu lalu lepas berulang, ribuan kali sedetik."""
    h = []
    for f0, f1, d in ((1500, 1900, .11), (1950, 1600, .09), (1250, 1750, .15), (2200, 2500, .07), (1700, 1400, .13), (1400, 2050, .10)):
        w = np.arange(int(d * R)) / R
        g = np.interp(w, np.linspace(0, d, 9), rng.normal(0, 1, 9))
        f = (f0 + (f1 - f0) * (w / d) ** 1.4) * (1 + .018 * g + .01 * saring(rng.normal(0, 1, len(w)), None, 300) * 6)
        p = np.cumsum(f) / R
        x = 2 * (p % 1) - 1
        x = saring(x, f0 * .7, 7000) + .4 * saring(rng.normal(0, 1, len(w)), 1800, 6500) * np.abs(x)
        h.append(tepi(x * np.minimum(1, w / .012) * (.7 + .3 * np.abs(g)), .004, .035))
    return h


# ------------------------------------------------------------------ peluit dan layar
PEL = "Aerophones/Edge-blown Aerophones/Ball Whistle/Main_BallWhistle_%s-001.wav"


def _pel(d, u=1.0):
    x = nada(rekam(os.path.join(VC, PEL % "Long")), u)
    a = int(np.argmax(np.abs(x) > .15 * np.abs(x).max()))
    return tepi(x[max(0, a - 200):][:int(d * R)], .003, .05)


def peluit():
    return [_pel(d, u) for d, u in ((.42, 1), (.36, 1.02), (.5, .985))]


def peluit_panjang():
    return [tumpuk((_pel(.36), 1, 0), (_pel(.36, 1.01), 1, .52), (_pel(1.15, .995), 1, 1.04))]


def vc(f, **k):
    x = rekam(os.path.join(VC, f), **k)
    a = int(np.argmax(np.abs(x) > .05 * np.abs(x).max()))
    return x[max(0, a - 60):]


def cari(folder, kata):
    d = os.path.join(VC, folder)
    f = sorted(n for n in os.listdir(d) if n.endswith(".wav") and kata.lower() in n.lower())
    assert f, (folder, kata)
    return [os.path.join(folder, n) for n in f]


def kentongan():
    p = [tepi(vc(f)[:int(.5 * R)], .001, .2) for f in cari("Idiophones/Struck Idiophones/Slit Drum", "")]
    p.sort(key=lambda x: np.argmax(np.abs(np.fft.rfft(x, 1 << 16))))
    lo, hi = p[0] / np.abs(p[0]).max(), p[-1] / np.abs(p[-1]).max()
    return [tumpuk(*[(hi if n else lo, k, t) for t, n, k in ((0, 0, .8), (.13, 0, .7), (.26, 1, .9), (.45, 0, .8), (.58, 0, .7), (.71, 1, .9), (.84, 1, 1))])]


def klik():
    p = cari("Idiophones/Struck Idiophones/Woodblock", "")
    return [tepi(saring(nada(vc(p[i])[:int(.1 * R)], u), 200, 5000), .001, .05) for i, u in ((0, 1.1), (1, 1.12))]


def lonceng(f, d, l):
    w = np.arange(int(d * R)) / R
    return sum(a * np.sin(2 * np.pi * f * m * w) * np.exp(-w / (l / m ** .7)) for m, a in ((1, 1), (2.01, .5), (3.03, .22), (4.2, .16), (5.4, .1))) * np.minimum(1, w / .002)


def koin():
    return [tepi(tumpuk((lonceng(987.8 * u, .5, .10), .8, 0), (lonceng(1318.5 * u, .7, .22), 1, .075)), .001, .2) for u in (1, 1.06)]


def naik():
    n = [523.25, 659.26, 783.99, 1046.5]
    return [tepi(tumpuk(*[(lonceng(f, 1.3, .3), .7 + .1 * i, .085 * i) for i, f in enumerate(n)], (lonceng(1318.5, 1.4, .45), .6, .36), (lonceng(1568, 1.4, .45), .5, .36)), .001, .4)]


# ------------------------------------------------------------------ penonton (stereo)
def ramai_(n, a, d, naik_=.05, turun=1.2, u=1.0):
    return tepi(nada(saring(rekam(n, a, d, 2), 90), u), naik_, turun)


def sorak():
    """Gol: gemuruh stadion, ditambah teriakan orang dekat dan peluit penonton gedung olahraga."""
    dasar = [("829456", 46.0, 8.6), ("829456", 25.6, 8.4), ("528799", 3.6, 8.4), ("829456", 110.0, 8.0), ("829456", 40.6, 6.2)]
    dekat = [("264291", 7.0, 6.5), ("264291", 168.3, 7.0), ("324892", .8, 7.0), ("264291", 279.0, 6.0), ("264291", 181.5, 6.0)]
    return [tumpuk((satu(ramai_(*a, .04, 2.6)), 1, 0), (satu(ramai_(*b, .04, 2.4)), .5, .06)) for a, b in zip(dasar, dekat)]


def ooh():
    h = []
    for u, a in ((1.0, 0.0), (.94, 3.1), (1.06, 6.4), (.97, 9.8)):
        h.append(tumpuk((satu(ramai_("494362", 2.75, 3.4, .12, 1.6, u)), 1, 0), (satu(ramai_("488472", a, 2.0, .05, .5, .98)), .28, .25)))
    return h


def tepuk():
    a = [tumpuk((satu(ramai_("tepuk.wav", t, 5.0, .25, 2.2, u)), 1, 0), (satu(ramai_("484513", 1.6, 5.6, .2, 2.0, v)), .4, .1))
         for t, u, v in ((3, 1, 1), (12, 1.03, .96), (22, .97, 1.04))]
    return a


def cemooh():
    return [tumpuk((satu(ramai_("264378", a, 3.6, .25, 1.6, u)), .7, 0), (satu(ramai_("678540", b, 3.8, .25, 1.6)), .7, 0)) for a, b, u in ((.4, 1, .97), (5, 9, 1), (12, 14, 1.03))]


def putar(x, silang):
    """Ujungnya disambung halus ke awalnya, supaya bisa diputar terus."""
    n = int(silang * R)
    w = np.sin(np.linspace(0, np.pi / 2, n))[:, None]
    y = x[:-n].copy()
    y[:n] = y[:n] * w + x[-n:] * w[::-1]
    return y


def rata(x, jendela=2.5):
    """Naik turunnya diratakan supaya sambungannya tidak ketahuan."""
    n = int(jendela * R)
    e = np.sqrt(np.convolve(np.pad((x ** 2).mean(1), n // 2, "reflect"), np.ones(n) / n, "same")[n // 2:][:len(x)])
    return x * (np.median(e) / e)[:, None]


def latar():
    x = rata(saring(rekam("829456", 202, 28, 2), 90))
    return [putar(x, 4)]


def ramai():
    x = rata(saring(rekam("528799", 11, 30, 2), 90))
    return [putar(x, 4)]


JALUR = {"latar": .10, "ramai": .13, "sorak": .2, "ooh": .17, "tepuk": .14, "cemooh": .15}
for n in ["tendang", "geledek", "oper", "sentuh", "kontrol", "pantul", "papan", "tiang", "jaring", "tepis", "tangkap", "sapu", "jatuh", "langkah", "decit",
          "peluit", "peluit_panjang", "kentongan", "klik", "koin", "naik", "sorak", "ooh", "tepuk", "cemooh", "latar", "ramai"]:
    if not PILIH or n in PILIH:
        simpan(n, globals()[n](), JALUR.get(n, .16))
