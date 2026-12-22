"""Membuat suara game sendiri (bukan rekaman orang lain): sorak penonton, tendangan, peluit.
python3 tools/sound_gen.py assets/suara"""
import os, sys, wave
import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/suara"
os.makedirs(OUT, exist_ok=True)
SR = 22050
rng = np.random.default_rng(7)


def save(name, x, sr=SR):
    x = np.asarray(x, np.float64)
    x = x / max(1e-9, np.abs(x).max()) * 0.92
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def lowpass(x, a):
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc); y[i] = acc
    return y


def bandnoise(n, lo, hi):
    """Derau pita frekuensi lewat FFT."""
    X = np.fft.rfft(rng.normal(0, 1, n))
    f = np.fft.rfftfreq(n, 1 / SR)
    X[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(X, n)


def env(n, a, d, sus=1.0, r=0.0):
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-4))
    if d:
        e *= np.exp(-np.maximum(0, t - a) / d) * (1 - sus) + sus
    if r:
        e *= np.clip((t[-1] - t) / r, 0, 1)
    return e


def crowd(sec, energy=1.0, voices=60):
    """Gemuruh penonton: banyak 'suara' berformant acak di atas derau pita rendah."""
    n = int(sec * SR)
    base = bandnoise(n, 120, 1800) * 0.6
    t = np.arange(n) / SR
    out = base.copy()
    for _ in range(voices):
        f0 = rng.uniform(110, 260)
        start = rng.uniform(0, sec); dur = rng.uniform(0.4, 1.6)
        m = (t > start) & (t < start + dur)
        if not m.any(): continue
        tt = t[m] - start
        vib = 1 + 0.03 * np.sin(2 * np.pi * rng.uniform(4, 7) * tt)
        ph = 2 * np.pi * f0 * np.cumsum(vib) / SR
        v = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
        v *= np.sin(np.pi * tt / dur) ** 2 * rng.uniform(0.05, 0.2) * energy
        out[m] += v
    # ayunan keras-pelan pelan
    out *= 0.75 + 0.25 * np.sin(2 * np.pi * t / sec * 2 + 1.0)
    return out


# gemuruh penonton yang bisa diulang tanpa sambungan terdengar
n = int(12 * SR); fade = int(1.5 * SR)
c = crowd(12 + 1.5, 1.0, 140)
loop = c[:n].copy()
w = np.linspace(0, 1, fade)
loop[:fade] = loop[:fade] * w + c[n:n + fade] * (1 - w)
save("penonton.wav", loop)
# sorak gol: naik cepat lalu meluruh, lebih tinggi nadanya
s = crowd(4.0, 2.5, 220) + bandnoise(int(4 * SR), 300, 3500) * 0.9
save("sorak_gol.wav", s * env(len(s), 0.25, 1.6, 0.1, 0.4))
# "uuuh" penonton saat peluang gagal
u = crowd(1.8, 2.0, 120) * env(int(1.8 * SR), 0.2, 0.7, 0.0, 0.2)
save("uuh.wav", lowpass(u, 0.25))
# tendangan keras: dentum rendah + klik kulit bola
n = int(0.25 * SR); t = np.arange(n) / SR
thump = np.sin(2 * np.pi * (95 + 60 * np.exp(-t * 40)) * t) * np.exp(-t * 26)
click = bandnoise(n, 1500, 6000) * np.exp(-t * 140) * 0.7
save("tendang.wav", thump + click)
# operan: lebih pelan dan pendek
n = int(0.16 * SR); t = np.arange(n) / SR
save("oper.wav", np.sin(2 * np.pi * (130 + 40 * np.exp(-t * 50)) * t) * np.exp(-t * 38) + bandnoise(n, 1200, 4500) * np.exp(-t * 180) * 0.45)
# bola kena tiang
n = int(0.7 * SR); t = np.arange(n) / SR
save("tiang.wav", (np.sin(2 * np.pi * 820 * t) + 0.6 * np.sin(2 * np.pi * 1310 * t) + 0.3 * np.sin(2 * np.pi * 2240 * t)) * np.exp(-t * 7) + bandnoise(n, 2000, 8000) * np.exp(-t * 90) * 0.5)


def whistle(sec, trill=True):
    n = int(sec * SR); t = np.arange(n) / SR
    f = 3150 + (80 * np.sign(np.sin(2 * np.pi * 28 * t)) if trill else 0)
    ph = 2 * np.pi * np.cumsum(f + 25 * np.sin(2 * np.pi * 5 * t)) / SR
    am = (0.75 + 0.25 * np.sin(2 * np.pi * 28 * t)) if trill else 1.0
    x = (np.sin(ph) + 0.15 * np.sin(2 * ph)) * am + bandnoise(n, 2500, 5000) * 0.12
    return x * env(n, 0.02, 0, 1.0, 0.06)


save("peluit_pendek.wav", whistle(0.35))
save("peluit_panjang.wav", whistle(1.1))
gap = np.zeros(int(0.12 * SR))
save("peluit_akhir.wav", np.concatenate([whistle(0.45), gap, whistle(0.45), gap, whistle(1.2)]))
print("OK", sorted(os.listdir(OUT)))
