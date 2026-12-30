"""Suara Jelajah Kampung dari rekaman CC0 freesound.org: python3 -I tools/bikin_suara_desa.py folder_berisi_<nomor>.mp3
Hasilnya assets/suara/{bel,ayam,klakson,cebur}_<i>.wav. Perlu numpy, scipy, ffmpeg."""
import os, subprocess, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt

R = 44100
KELUAR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "suara")


def rekam(n):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(sys.argv[1], n + ".mp3"), "-f", "f32le", "-ac", "1", "-ar", str(R), "-"], capture_output=True).stdout
    return np.frombuffer(b, "<f4").astype(np.float64)


def simpan(nama, x, lo=None, puncak=0.85):
    if lo:
        x = sosfilt(butter(2, lo, "highpass", fs=R, output="sos"), x)
    a, b = int(0.003 * R), int(0.06 * R)
    x = x * np.minimum(1, np.minimum(np.arange(len(x)) / a, np.arange(len(x))[::-1] / b))
    x = np.tanh(x / np.abs(x).max() * 1.2)
    x = x / np.abs(x).max() * puncak
    with wave.open(os.path.join(KELUAR, nama + ".wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(nama, round(len(x) / R, 2))


def ketukan(x, n, sebelum=0.02, lama=0.4, jeda=0.6):
    """Potongan paling keras yang tidak bertumpuk."""
    e = np.convolve(x ** 2, np.ones(1024) / 1024, "same")
    o = []
    while len(o) < n:
        i = int(e.argmax())
        a = max(0, i)
        batas = e[i] * 0.02
        while a > 0 and e[a] > batas and i - a < 0.25 * R:
            a -= 64
        o.append(x[max(0, a - int(sebelum * R)):a + int(lama * R)])
        e[max(0, i - int(jeda * R)):i + int(jeda * R)] = 0
    return o


simpan("bel_1", rekam("536554"), 500)
b = rekam("188032")
simpan("bel_2", b[:int(1.1 * R)], 500)
for i, x in enumerate(ketukan(sosfilt(butter(2, 350, "highpass", fs=R, output="sos"), rekam("233098")), 4)):
    simpan("ayam_%d" % (i + 1), x, 300, 0.7)
k = rekam("329612")
simpan("klakson_1", k[int(3.45 * R):int(4.15 * R)], 150)
simpan("cebur_1", rekam("807962")[:int(1.5 * R)], 80)
