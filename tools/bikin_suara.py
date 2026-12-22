"""Membuat semua suara permainan dari nol (numpy): python3 tools/bikin_suara.py"""
import numpy as np, wave, os
R = 22050
rng = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "suara")
def t(d): return np.arange(int(R * d)) / R
def noise(d): return rng.normal(0, 1, int(R * d))
def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / R)
    f *= 1 / (1 + (lo / np.maximum(q, 1)) ** 4) / (1 + (q / hi) ** 4)
    return np.fft.irfft(f, len(x))
def n1(x): return x / np.abs(x).max()
def save(n, x, vol=0.9):
    x = n1(x) * vol
    with wave.open(f"{OUT}/{n}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def thump(d, f0, f1, k):
    a = t(d); f = f1 + (f0 - f1) * np.exp(-a * 40)
    return np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-a * k)
def pad(x, n): return np.pad(x, (0, max(0, n - len(x))))[:n]

a = t(0.3); save("tendang", thump(0.3, 190, 62, 17) + 0.5 * n1(band(noise(0.3), 700, 4200)) * np.exp(-a * 75))
a = t(0.16); save("oper", thump(0.16, 210, 105, 30) + 0.35 * n1(band(noise(0.16), 500, 2600)) * np.exp(-a * 90), 0.7)
a = t(0.18); save("pantul", thump(0.18, 260, 125, 30) + 0.15 * n1(band(noise(0.18), 900, 3000)) * np.exp(-a * 80), 0.6)
def pluit(d):
    a = t(d); env = np.minimum(1, a / 0.015) * np.minimum(1, (d - a) / 0.04)
    tr = 0.62 + 0.38 * np.sign(np.sin(2 * np.pi * 34 * a)) * 0.8
    ph = 2 * np.pi * np.cumsum(2350 + 45 * np.sin(2 * np.pi * 34 * a)) / R
    return (np.sin(ph) + 0.35 * np.sin(2.02 * ph) + 0.12 * n1(band(noise(d), 1800, 5000))) * tr * env
save("peluit", pluit(0.38), 0.5)
save("peluit_panjang", np.concatenate([pluit(0.3), np.zeros(int(R * 0.12)), pluit(0.3), np.zeros(int(R * 0.12)), pluit(0.95)]), 0.5)
a = t(0.42); save("sapu", band(noise(0.42), 500, 3200) * np.sin(np.pi * (a / 0.42) ** 0.6) ** 2, 0.6)
a = t(0.22); save("tepis", thump(0.22, 300, 150, 26) + 0.7 * n1(band(noise(0.22), 900, 5000)) * np.exp(-a * 45), 0.7)
a = t(0.07); save("klik", np.sin(2 * np.pi * 620 * a) * np.exp(-a * 85) + 0.4 * np.sin(2 * np.pi * 1240 * a) * np.exp(-a * 120), 0.45)
def tok(f):
    a = t(0.2); return (np.sin(2 * np.pi * f * a) + 0.5 * np.sin(2 * np.pi * f * 2.76 * a) * np.exp(-a * 30)) * np.exp(-a * 24)
k = np.zeros(int(R * 1.15))
for m, f in ((0, 430), (.13, 430), (.26, 540), (.45, 430), (.58, 430), (.71, 540), (.84, 640)):
    i = int(m * R); s = tok(f); k[i:i + len(s)] += s[:len(k) - i]
save("kentongan", k, 0.7)
# kerumunan: banyak "suara orang" (gigi gergaji lewat formant vokal) ditambah desau
def orang(d, f0, naik=0.0):
    a = t(d); v = f0 * (1 + naik * a / d + 0.02 * np.sin(2 * np.pi * rng.uniform(3, 6) * a + rng.uniform(0, 6)))
    ph = np.cumsum(v) / R + rng.uniform(); saw = 2 * (ph % 1) - 1
    f1, f2 = [(730, 1100), (570, 850), (500, 1500)][rng.integers(3)]
    return n1(band(saw, f1 * 0.7, f1 * 1.3)) + 0.5 * n1(band(saw, f2 * 0.8, f2 * 1.2))
D = 2.8; a = t(D); c = 0.9 * n1(band(noise(D), 450, 2600))
for _ in range(34):
    st = abs(rng.normal(0, 0.12)); o = orang(D, rng.uniform(150, 420), rng.uniform(-0.05, 0.12))
    c += 0.16 * o * np.clip((a - st) / 0.12, 0, 1) * np.exp(-np.maximum(0, a - rng.uniform(0.7, 1.7)) * 2.2)
save("sorak", c * np.minimum(1, a / 0.09) * np.minimum(1, (D - a) / 0.9), 0.9)
D = 6.0; L = 6.8; a = t(L); c = 0.8 * n1(band(noise(L), 250, 1500)) * (1 + 0.25 * np.sin(2 * np.pi * a / 3.0))
for _ in range(46):
    d = rng.uniform(0.25, 0.8); st = int(rng.uniform(0, L - d) * R); o = orang(d, rng.uniform(110, 330), rng.uniform(-0.2, 0.2)) * np.hanning(int(R * d))
    c[st:st + len(o)] += 0.22 * o
n = int(D * R); f = len(c) - n; w = np.linspace(0, 1, f); x = c[:n].copy(); x[:f] = x[:f] * w + c[n:] * (1 - w)
save("latar", x, 0.6)
