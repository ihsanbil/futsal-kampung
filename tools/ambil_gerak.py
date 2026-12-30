"""Kumpulan gerak bebas dari orang asli: mulai lari, rem, belok, putar balik, jalan, berdiri.
Game memilih sendiri potongan yang paling cocok tiap saat (scripts/padan.gd), jadi tidak ada siklus yang diulang-ulang.
Usage: python3 tools/ambil_gerak.py cmu_2020_dfe3e9e0.h5 tools/gerak_bebas.bin
Isi berkas: panjang kepala (int32), kepala JSON, lalu bingkai int16 (nilai x 8192), 30 bingkai per detik."""
import sys, json
import numpy as np
from ambil_rekaman import I, FPS, KAKI, muat, saluran, di, satuan

# (klip, dari detik, sampai detik, diperlambat, pilihan). Subjek 143 dibaca dua kali terlalu cepat; untuk langkah
# menyamping dan mundur kecepatan itu justru dipakai karena pemain futsal bergeser secepat itu.
# 127_37 pernah dipakai dan dibuang: orangnya memungut barang di tengah lari.
# siaga: kuda-kuda bertahan. rendah, tegak, buka: lihat REKAM di bake_gerakan.gd.
T = {"tegak": 9.0}       # pelarinya terlalu merunduk untuk pemain bola
TEGAP = {"siaga": 1, "rendah": 0.07, "tegak": -13.0, "buka": 12.0}
KLIP = [
    ("077_13", 0.3, 22.7, 1), ("077_12", 0.3, 15.9, 1), ("077_10", 0.3, 11.1, 1, T), ("077_11", 0.3, 5.0, 1, T),
    ("038_03", 0.1, 6.2, 1), ("143_04", 1.0, 17.6, 2), ("143_42", 1.0, 8.6, 2), ("143_02", 0.05, 3.2, 2), ("143_03", 1.0, 3.75, 2),
    ("127_03", 0.9, 2.65, 1, T), ("127_04", 1.6, 3.55, 1, T), ("127_06", 0.03, 1.27, 1, T), ("127_07", 0.03, 1.07, 1, T), ("127_08", 0.03, 1.07, 1, T),
    ("127_09", 0.03, 1.57, 1), ("127_10", 0.03, 1.27, 1, T), ("127_11", 0.03, 1.57, 1), ("127_12", 0.03, 1.37, 1, T), ("127_15", 0.03, 1.27, 1),
    ("127_16", 0.03, 2.07, 1), ("127_17", 0.03, 3.05, 1, T), ("127_18", 0.03, 3.15, 1, T), ("127_20", 0.03, 2.85, 1, T),
    ("016_37", 0.03, 1.35, 1), ("016_38", 0.03, 1.27, 1), ("016_41", 0.03, 1.27, 1), ("016_42", 0.03, 1.55, 1), ("016_43", 0.03, 1.65, 1),
    ("016_46", 0.03, 1.07, 1), ("016_48", 0.03, 0.97, 1), ("016_49", 0.03, 0.97, 1), ("016_50", 0.03, 0.97, 1), ("016_51", 0.03, 1.35, 1),
    ("016_55", 0.03, 1.35, 1, T), ("016_56", 0.03, 1.27, 1, T), ("016_57", 0.03, 2.15, 1), ("016_08", 0.03, 1.85, 1),
    ("009_01", 0.03, 1.07, 1), ("128_02", 0.03, 1.27, 1), ("128_03", 0.03, 1.27, 1),
    ("143_14", 0.3, 11.6, 2), ("143_32", 0.3, 12.4, 2),
    ("077_02", 0.2, 15.0, 1), ("082_08", 0.2, 9.0, 1), ("015_04", 0.2, 8.0, 1),
    ("077_03", 2.8, 16.0, 1, {"siaga": 1, "tegak": 9.0}), ("077_34", 2.4, 18.0, 1, {"siaga": 1, "tegak": 14.0}), ("139_14", 0.2, 8.1, 1, {"siaga": 1, "tegak": 20.0}), ("139_15", 0.2, 8.7, 1, {"siaga": 1, "tegak": 20.0}), ("078_30", 0.1, 5.6, 1, {"siaga": 1, "tegak": 22.0, "rendah": -0.06}),
    ("143_40", 1.2, 7.8, 1, TEGAP), ("143_39", 1.6, 8.7, 1, TEGAP),
    # mulai lari dari berdiri dan berhenti dari lari
    ("104_53", 0.4, 2.5, 1.08, T), ("104_54", 0.3, 2.05, 1.06, T), ("104_55", 1.1, 3.4, 1.08, T), ("104_56", 0.03, 3.1, 1.2), ("104_57", 0.03, 3.1, 1.15),
    # jalan: mulai, berhenti, menikung lebar, belok tajam, dan berputar di tempat
    ("016_31", 0.03, 3.3, 1), ("016_32", 0.03, 4.6, 1), ("016_33", 0.03, 2.25, 1), ("016_34", 0.03, 2.7, 1),
    ("016_17", 0.03, 4.1, 1), ("016_19", 0.03, 3.2, 1), ("016_21", 0.03, 2.4, 1), ("016_22", 0.03, 2.4, 1), ("016_23", 0.03, 2.3, 1), ("016_24", 0.03, 2.3, 1),
    ("016_25", 0.03, 2.2, 1), ("016_26", 0.03, 2.1, 1), ("016_27", 0.03, 1.85, 1), ("016_28", 0.03, 2.1, 1), ("016_29", 0.03, 2.2, 1), ("016_30", 0.03, 2.0, 1),
    ("069_16", 0.4, 6.9, 0.8), ("069_18", 1.4, 6.6, 0.8),
    # berdiri santai: memindah berat badan, menoleh, menggaruk
    ("015_05", 92.0, 98.0, 1), ("040_10", 0.1, 4.8, 1), ("091_24", 0.1, 5.0, 1), ("075_15", 18.7, 22.2, 1), ("041_10", 26.9, 30.0, 1),
    # joging lalu belok tegak lurus
    ("016_52", 0.03, 1.25, 1), ("016_53", 0.03, 1.05, 1), ("016_54", 0.03, 1.05, 1),
]
PUTAR = ["R_root", "R_lowerback", "R_upperback", "R_thorax", "R_head", "R_lclavicle", "R_rclavicle", "R_lfoot", "R_rfoot"]
VEKTOR = [a + b for a in "lr" for b in ("ank", "lutut", "d1", "d2", "pol")]

def gauss(x, sig):
    n = int(sig * 3) + 1; k = np.exp(-0.5 * (np.arange(-n, n + 1) / sig) ** 2); k /= k.sum()
    return np.stack([np.convolve(np.pad(x[:, i], n, mode="reflect", reflect_type="odd"), k, "valid") for i in range(x.shape[1])], 1)

def ambil(nama, a, b, lambat, _=None):
    from scipy.spatial.transform import Rotation as Rt
    p, R, dt = muat("CMU_" + nama); dt *= lambat
    lat = p[:, I["lfemur"]] - p[:, I["rfemur"]]
    th = np.unwrap(np.arctan2(-lat[:, 0], lat[:, 1]))
    th = gauss(th[:, None], 0.13 / dt)[:, 0]
    f = np.stack([np.cos(th), np.sin(th)], 1)
    o, s = saluran(p, R, f)
    akar = (p[:, I["lfemur"]] + p[:, I["rfemur"]])[:, :2] / 2 * s
    jalur = gauss(akar, 0.10 / dt)
    kiri = np.stack([-f[:, 1], f[:, 0]], 1)
    e = akar - jalur
    o["xz"] = np.stack([(e * kiri).sum(1), (e * f).sum(1)], 1)
    v = np.gradient(jalur, dt, axis=0)
    o["laju"] = np.stack([(v * kiri).sum(1), (v * f).sum(1), np.gradient(th, dt)], 1)     # kiri, maju, putar (positif = ke kiri)
    # buang derau alat rekam: tiap saluran dihaluskan 0,028 detik (arah dan putaran dinormalkan lagi oleh di())
    for k in o:
        o[k] = gauss(o[k].reshape(len(o[k]), -1), 0.028 / dt).reshape(o[k].shape)
    n = int((min(b, (len(p) - 2) * dt) - a) * FPS)
    q = di(o, a + np.arange(n + 1) / FPS, dt)
    isi = []
    for k in PUTAR:
        x = Rt.from_matrix(q[k]).as_quat()
        for i in range(1, len(x)):
            if np.dot(x[i], x[i - 1]) < 0: x[i] = -x[i]
        isi.append(x)
    isi += [q[k] for k in VEKTOR] + [q["y"], q["xz"], q["laju"] / 4]
    m = np.concatenate(isi, 1)
    print("%s %5.1f d  laju maks %.1f" % (nama, len(m) / FPS, np.linalg.norm(q["laju"][:, :2], axis=1).max()))
    return m

if __name__ == "__main__":
    semua, daftar, n = [], [], 0
    for k in KLIP:
        m = ambil(*k); semua.append(m); daftar.append([k[0], n, len(m), k[4] if len(k) > 4 else {}]); n += len(m)
    A = np.clip(np.round(np.concatenate(semua) * 8192), -32768, 32767).astype("<i2")
    kepala = json.dumps({"klip": daftar, "kanal": A.shape[1], "bingkai": n}).encode()
    kepala += b" " * (-len(kepala) % 4)
    open(sys.argv[2], "wb").write(np.array([len(kepala)], "<i4").tobytes() + kepala + A.tobytes())
    print("bingkai", n, "detik %.0f" % (n / FPS), "kanal", A.shape[1], "KB", A.nbytes // 1024)
