"""Suara buka pack, dibuat dari derau (bukan rekaman): python3 tools/bikin_suara_kartu.py
sobek = foil dirobek, kartu = kartu berdesir saat dibalik. Hasilnya assets/suara/<nama>_<i>.wav. Perlu numpy dan scipy."""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

R = 44100
KELUAR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "suara")
rng = np.random.default_rng(27)


def saring(x, lo, hi):
    return sosfilt(butter(2, [lo, hi], "bandpass", fs=R, output="sos"), x)


def geser(x, dari, ke, lebar):
    """Derau yang nadanya bergeser: beberapa pita bergantian mengeras."""
    y, u = np.zeros(len(x)), np.linspace(0, 1, len(x))
    for f in np.geomspace(min(dari, ke), max(dari, ke), 7):
        kini = np.geomspace(dari, ke, len(x))
        y += saring(x, f / lebar, min(f * lebar, 19000)) * np.exp(-(np.log(kini / f) / 0.28) ** 2)
    return y / np.abs(y).max() * (np.sin(np.pi * u) ** 0.8)


def sobek():
    h = []
    for i in range(3):
        n = int((0.36 + 0.05 * i) * R)
        t = np.arange(n) / R
        kasar = np.repeat(rng.uniform(0.15, 1.0, n // 300 + 1), 300)[:n]      # foil robek tersentak kecil, ratusan kali per detik
        kasar = np.convolve(kasar, np.ones(90) / 90, "same")
        x = geser(rng.normal(0, 1, n), 2200, 6200 + 500 * i, 1.5) * kasar
        for s in np.sort(rng.uniform(0, t[-1] - 0.02, 46)):
            j = int(s * R)
            m = min(500, n - j)
            x[j:j + m] += rng.uniform(.15, .7) * saring(rng.normal(0, 1, m), 2500, 9500) * np.exp(-np.arange(m) / rng.uniform(30, 110))
        h.append(x * np.minimum(1, t / 0.01) * np.minimum(1, (t[-1] - t) / 0.06))
    return h


def kartu():
    h = []
    for i in range(4):
        n = int((0.20 + 0.02 * i) * R)
        t = np.arange(n) / R
        x = geser(rng.normal(0, 1, n), 700 + 90 * i, 2600 + 200 * i, 1.6) * 0.8
        j = int(0.085 * R)
        m = n - j
        x[j:] += 0.35 * saring(rng.normal(0, 1, m), 1800, 6000) * np.exp(-np.arange(m) / 260)
        h.append(x * np.minimum(1, t / 0.008) * np.minimum(1, (t[-1] - t) / 0.05))
    return h


for f in (sobek, kartu):
    for i, x in enumerate(f(), 1):
        wavfile.write(os.path.join(KELUAR, f"{f.__name__}_{i}.wav"), R, (x / np.abs(x).max() * 0.82 * 32767).astype(np.int16))
        print(f.__name__, i, round(len(x) / R, 2))
