"""Membacakan naskah.py dengan Supertonic 3 (mesin suara terbuka, jalan di komputer sendiri), lalu menyimak hasilnya
dengan Whisper dan mengulang yang salah ucap:
    pip install sherpa-onnx numpy scipy
    python3 tools/komentar/rekam.py folder_supertonic folder_whisper [awalan kunci ...]
Kedua folder dari https://github.com/k2-fsa/sherpa-onnx/releases (tts-models dan asr-models). Hasilnya
assets/komentar/rekan/<kunci>_<i>.ogg. Yang berkasnya sudah ada dilewati."""
import difflib, os, re, subprocess, sys
import numpy as np
import sherpa_onnx
from scipy.signal import butter, sosfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import naskah

SUARA = 8                      # M4
TTS, ASR = sys.argv[1], sys.argv[2]
AWAL = tuple(sys.argv[3:])
KELUAR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "komentar", "rekan")
PENDEK = ("nama_", "nomor_", "tim_", "imbang_", "unggul_", "tinggal_")
BENAR = {"elastiko": "elastico", "rulet": "roulette", "hetrik": "hattrick", "gor": "gor"}


def mesin():
    f = lambda n: os.path.join(TTS, n)
    m = sherpa_onnx.OfflineTtsSupertonicModelConfig(f("duration_predictor.int8.onnx"), f("text_encoder.int8.onnx"), f("vector_estimator.int8.onnx"),
        f("vocoder.int8.onnx"), f("tts.json"), f("unicode_indexer.bin"), f("voice.bin"))
    return sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(supertonic=m, num_threads=4)))


def penyimak():
    f = lambda n: os.path.join(ASR, n)
    return sherpa_onnx.OfflineRecognizer.from_whisper(encoder=f("small-encoder.int8.onnx"), decoder=f("small-decoder.int8.onnx"), tokens=f("small-tokens.txt"),
                                                     language="id", num_threads=4)


def baca(t, teks, laju, langkah):
    g = sherpa_onnx.GenerationConfig()
    g.sid, g.speed, g.num_steps, g.extra = SUARA, laju, langkah, {"lang": "id"}
    a = t.generate(teks, g)
    return np.array(a.samples, dtype=np.float64), a.sample_rate


def pangkas(x, r):
    n = int(0.01 * r)
    e = np.sqrt((x[:len(x) // n * n].reshape(-1, n) ** 2).mean(1))
    ada = np.where(e > 0.018 * max(e.max(), 0.2) / 0.2)[0]
    a, b = max(0, ada[0] - 3) * n, min(len(e), ada[-1] + 9) * n
    x = x[a:b].copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-4 * n:] *= np.linspace(1, 0, 4 * n)
    return x


def siaran(x, r):
    """Seperti mikrofon komentator: dada tidak bergaung, suara maju, keras kecilnya dirapatkan."""
    h = lambda f, j: sosfilt(butter(2, f, j, fs=r, output="sos"), x)
    x = h(110, "highpass")
    x = x + 0.45 * sosfilt(butter(2, [1800, 5200], "bandpass", fs=r, output="sos"), x)
    e = np.sqrt(sosfilt(butter(1, 12, fs=r, output="sos"), x ** 2).clip(1e-9))
    acu = np.percentile(e, 90)
    x = x * (np.maximum(e, 0.08 * acu) / acu) ** -0.4
    return np.tanh(1.5 * x / np.percentile(np.abs(x), 99.7)) * 0.9


def simpan(f, x, r):
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(r), "-ac", "1", "-i", "-", "-af", "loudnorm=I=-15:TP=-1.5:LRA=7,aresample=44100",
                    "-c:a", "libvorbis", "-q:a", "3", f], input=x.astype("<f4").tobytes(), check=True)


def bersih(s):
    s = re.sub(r"\d+", lambda m: " ".join(naskah.bilang(int(m[0])).split()) if int(m[0]) < 100 else m[0], s.lower())
    s = re.sub(r"[^a-z ]", " ", s)
    return "".join(BENAR.get(k, k) for k in s.split())


def simak(r, x, sr):
    s = r.create_stream()
    s.accept_waveform(sr, np.concatenate([np.zeros(sr // 4), x, np.zeros(sr // 2)]).astype(np.float32))
    r.decode_stream(s)
    return s.result.text.strip()


def mirip(teks, dengar):
    return difflib.SequenceMatcher(None, bersih(teks), bersih(dengar)).ratio()


def ada_di(teks, dengar):
    """Semirip apa bagian terbaik dari deretan huruf yang didengar dengan teks pendek ini."""
    a, b = bersih(teks), bersih(dengar)
    return max([difflib.SequenceMatcher(None, a, b[i:i + n]).ratio() for n in range(max(1, len(a) - 1), len(a) + 2) for i in range(max(1, len(b) - n + 1))] or [0.0])


if __name__ == "__main__":
    os.makedirs(KELUAR, exist_ok=True)
    t, r = mesin(), penyimak()
    ragu, sisa = [], []
    jalan = lambda n: os.path.join(KELUAR, n + ".ogg")
    for n, teks, laju in naskah.semua():
        if n.startswith(AWAL) if AWAL else not os.path.exists(jalan(n)):
            sisa.append((n, teks, laju))
    # yang pendek (nama, angka, skor) dibacakan dulu semua, lalu disimak delapan sekaligus
    pendek = [x for x in sisa if x[0].startswith(PENDEK)]
    for i in range(0, len(pendek), 8):
        grup = [(n, k, *baca(t, k, l, 14)) for n, k, l in pendek[i:i + 8]]
        grup = [(n, k, pangkas(x, sr), sr) for n, k, x, sr in grup]
        sr = grup[0][3]
        d = simak(r, np.concatenate([np.concatenate([x, np.zeros(int(sr * 0.45))]) for _, _, x, _ in grup]), sr)
        for n, k, x, _ in grup:
            if ada_di(k, d) >= 0.72:
                simpan(jalan(n), siaran(x, sr), sr)
                sisa = [y for y in sisa if y[0] != n]
        print("     ", " ".join(k for _, k, _, _ in grup), " <- ", d, flush=True)
    for n, teks, laju in sisa:
        batas = 0.7 if n.startswith(PENDEK) else 0.88
        baik = (-1.0, "", None, 0)
        for l, k in ((laju, 14), (laju * 0.95, 16), (laju * 1.04, 12), (laju * 0.9, 20)):
            x, sr = baca(t, teks, l, k)
            x = pangkas(x, sr)
            d = simak(r, x, sr)
            if mirip(teks, d) > baik[0]:
                baik = (mirip(teks, d), d, x, sr)
            if baik[0] >= batas:
                break
        simpan(jalan(n), siaran(baik[2], baik[3]), baik[3])
        if baik[0] < batas:
            ragu.append(n)
        print("%s %.2f %5.2f dtk  %s  <- %s" % ("RAGU " if baik[0] < batas else "     ", baik[0], len(baik[2]) / baik[3], teks, baik[1]), flush=True)
    print("SELESAI, ragu", len(ragu), ragu)
