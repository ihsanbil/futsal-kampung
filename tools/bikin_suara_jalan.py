"""Suara kendaraan Jelajah Kampung, semuanya disintesis di sini: deru motor dan mobil (berputar tanpa sambungan),
kereta lewat, pesawat lewat. Pakai: python3 tools/bikin_suara_jalan.py"""
import numpy as np, wave, os, subprocess, tempfile

SR = 32000
DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "suara")
rng = np.random.default_rng(27)


def saring(x, lo, hi):
    """Penyaring lulus pita lewat FFT, tepinya halus."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 6) / (1 + (f / hi) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def tulis(nama, x, puncak, ogg=False):
    x = x / np.abs(x).max() * puncak
    b = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    p = os.path.join(DIR, nama + ".wav")
    if ogg:
        p = os.path.join(tempfile.mkdtemp(), "a.wav")
    with wave.open(p, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(b)
    if ogg:
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "4", os.path.join(DIR, nama + ".ogg")], check=True)


def mesin(nama, f0, silinder, dasar, knalpot, lama=1.6):
    """Ledakan tiap silinder menggetarkan knalpot. f0 = ledakan per detik; panjangnya kelipatan bulat supaya berputar mulus."""
    n_ledak = int(round(f0 * lama / silinder)) * silinder
    N = int(SR * n_ledak / f0)
    x = np.zeros(N)
    t = np.arange(N) / SR
    for i in range(n_ledak):
        p = i * N / n_ledak + rng.normal(0, 0.006) * SR / f0
        kuat = 1 + 0.10 * rng.normal() + 0.16 * (i % silinder == 0)
        u = (t - p / SR) % (N / SR)
        x += kuat * (1 - np.exp(-u * 2600)) * np.exp(-u * knalpot[0]) * np.sin(2 * np.pi * knalpot[1] * u + 0.4)
        x += 0.35 * kuat * np.exp(-u * knalpot[0] * 1.8) * np.sin(2 * np.pi * knalpot[2] * u)
    d = saring(rng.normal(0, 1, N * 3), 300, 2600)[N:2 * N]
    k = SR // 40                     # derau disambung silang supaya awal dan akhirnya bertemu
    r = np.linspace(0, 1, k)
    d[-k:] = d[-k:] * (1 - r) + saring(rng.normal(0, 1, N * 3), 300, 2600)[N - k:N] * r
    x = saring(np.tile(x, 3), 45, dasar)[N:2 * N]
    tulis(nama, x / np.abs(x).max() + 0.05 * d / np.abs(d).max(), 0.6)


def lewat(lama, tengah, laju, jarak):
    """[kerasnya, geseran nada] sumber bunyi yang melintas lurus."""
    t = np.arange(int(SR * lama)) / SR
    s = (t - tengah) * laju
    r = np.hypot(s, jarak)
    return t, jarak / r, 1 / (1 + laju * s / r / 343.0)


mesin("mesin_motor_1", 62.0, 1, 3200, (95, 128, 410))
mesin("mesin_mobil_1", 78.0, 4, 1500, (70, 92, 210))

# kereta: gemuruh, roda di sambungan rel, dan seruling dua nada di awal
t, k, d = lewat(7.0, 3.2, 24.0, 11.0)
g = saring(rng.normal(0, 1, len(t)), 35, 240) * 3.0 + saring(rng.normal(0, 1, len(t)), 500, 2400) * 0.9
sisa = np.clip(1.6 - np.abs(t - 3.6) / 2.4, 0, 1) ** 1.2
x = g / np.abs(g).max() * (0.25 * k + 0.75 * sisa)
for i in range(9):
    for e in (0.0, 0.085, 0.62, 0.705):
        p = 1.75 + i * 0.83 * 0.52 + e * 0.52
        u = np.maximum(t - p, 0)
        x += 0.42 * (t > p) * np.exp(-u * 46) * (np.sin(2 * np.pi * 96 * u) + 0.5 * np.sin(2 * np.pi * 340 * u))
fase = np.cumsum(d) / SR
s = sum(a * np.sin(2 * np.pi * f * h * fase) for f, h, a in [(311, 1, 1), (311, 2, .5), (311, 3, .3), (415, 1, .9), (415, 2, .45), (415, 3, .22), (311, 5, .1)])
x += 0.20 * s * np.clip(t / 0.08, 0, 1) * np.clip((1.5 - t) / 0.25, 0, 1)
tulis("kereta_1", x * np.clip(t / 0.05, 0, 1) * np.clip((7.0 - t) / 1.4, 0, 1), 0.85, True)

# pesawat: desis bernada turun waktu melintas, gemuruh menyusul di belakangnya
t, k, d = lewat(7.5, 3.0, 78.0, 95.0)
n = rng.normal(0, 1, len(t))
gem = saring(n, 40, 420)
des = saring(n, 900, 5200)
fase = np.cumsum(d) / SR
sir = sum(a * np.sin(2 * np.pi * f * fase + 1.7 * np.sin(2 * np.pi * 0.7 * t)) for f, a in [(1480, 1), (2230, .5), (2960, .3)])
x = gem / np.abs(gem).max() * np.exp(-((t - 4.2) / 1.9) ** 2) + 0.42 * des / np.abs(des).max() * k ** 1.6 + 0.05 * sir * k ** 2.2 * (t < 5)
tulis("pesawat_1", x * np.clip(t / 0.4, 0, 1) * np.clip((7.5 - t) / 1.6, 0, 1), 0.85, True)
