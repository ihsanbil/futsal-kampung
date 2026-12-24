extends RefCounted
## Formasi dan cara main. Dipakai kedua tim: lawan memilih menurut gaya mainnya, tim kamu menurut papan taktik.
## Titik ditulis sebagai (maju, samping) untuk tim yang menyerang ke kanan; peran: kiper, fixo, ala kiri, ala kanan, pivo.

const FORMASI := {
	"1-2-1": {"arti": "Seimbang. Satu di belakang, dua di sayap, satu di depan.",
		"jaga": [Vector2(-19, 0), Vector2(-13.5, 0), Vector2(-9, -5), Vector2(-9, 5), Vector2(-4, 0)],
		"mulai": [Vector2(-19, 0), Vector2(-11, 0), Vector2(-5.5, -5.5), Vector2(-5.5, 5.5), Vector2(-0.7, 0)]},
	"2-2": {"arti": "Kotak. Dua di belakang, dua di depan. Kuat menekan.",
		"jaga": [Vector2(-19, 0), Vector2(-12.5, -3), Vector2(-5, -3.8), Vector2(-12.5, 3), Vector2(-5, 3.8)],
		"mulai": [Vector2(-19, 0), Vector2(-10, -3.4), Vector2(-3.2, -4.6), Vector2(-10, 3.4), Vector2(-0.7, 0)]},
	"3-1": {"arti": "Tiga di belakang, satu menunggu di depan. Aman lalu serang balik.",
		"jaga": [Vector2(-19, 0), Vector2(-14, 0), Vector2(-12, -5), Vector2(-12, 5), Vector2(-3, 0)],
		"mulai": [Vector2(-19, 0), Vector2(-12, 0), Vector2(-9, -5.5), Vector2(-9, 5.5), Vector2(-0.7, 0)]},
	"4-0": {"arti": "Tanpa penyerang tetap. Semua berputar dan mengoper cepat.",
		"jaga": [Vector2(-19, 0), Vector2(-12, -2), Vector2(-9.5, -6), Vector2(-9.5, 6), Vector2(-8.5, 2)],
		"mulai": [Vector2(-19, 0), Vector2(-9.5, -2.4), Vector2(-7, -7), Vector2(-7, 7), Vector2(-0.7, 0)]},
}
const PILIHAN := {
	"tekanan": ["Tunggu", "Sedang", "Kejar terus"],
	"tempo": ["Sabar", "Sedang", "Cepat"],
	"garis": ["Dalam", "Sedang", "Maju"],
}
## Susunan bola mati. Berlaku untuk tim yang menendang.
const MATI := {
	"sudut": ["Pendek", "Tiang jauh", "Ke belakang"],
	"bebas": ["Tembak", "Oper samping", "Umpan silang"],
}
const NAMA := {"sudut": "Tendangan sudut", "bebas": "Tendangan bebas", "tekanan": "Tekanan", "tempo": "Tempo oper", "garis": "Garis bertahan"}
const AWAL := {"formasi": "1-2-1", "tekanan": 1, "tempo": 1, "garis": 1, "sudut": 0, "bebas": 0, "penendang": 0}      # penendang: nomor punggung, 0 berarti yang tembakannya terbaik
const LAWAN := {
	"keras": {"formasi": "2-2", "tekanan": 2, "tempo": 1, "garis": 2, "sudut": 1},
	"oper": {"formasi": "4-0", "tekanan": 1, "tempo": 2, "garis": 1, "bebas": 1},
	"jauh": {"formasi": "3-1", "tekanan": 1, "tempo": 1, "garis": 1, "sudut": 2},
	"rapat": {"formasi": "1-2-1", "tekanan": 0, "tempo": 0, "garis": 0, "bebas": 2},
}

## Isi apa pun (simpanan lama, kiriman tablet teman) dijadikan taktik yang sah.
static func sah(t) -> Dictionary:
	var out := AWAL.duplicate()
	if t is Dictionary:
		if t.get("formasi") is String and FORMASI.has(t["formasi"]):
			out["formasi"] = t["formasi"]
		for k in PILIHAN:
			if typeof(t.get(k)) in [TYPE_INT, TYPE_FLOAT]:
				out[k] = clampi(int(t[k]), 0, 2)
		for k in MATI:
			if typeof(t.get(k)) in [TYPE_INT, TYPE_FLOAT]:
				out[k] = clampi(int(t[k]), 0, 2)
		if typeof(t.get("penendang")) in [TYPE_INT, TYPE_FLOAT]:
			out["penendang"] = clampi(int(t["penendang"]), 0, 99)
	return out

## Tempat berdiri kawan saat sudut atau tendangan bebas dekat gawang, urut peran 1 sampai 4: [jarak dari garis gawang, sisi] ;
## sisi 1 berarti sama dengan sisi bola. Yang pertama di daftar UTAMA adalah tujuan operan komputer.
const TEMPAT := {
	"sudut": [[Vector2(10, 0.1), Vector2(4.5, 0.62), Vector2(4.0, -0.35), Vector2(2.2, 0.12)],
		[Vector2(9.5, 0.3), Vector2(6.0, 0.35), Vector2(1.6, -0.24), Vector2(3.4, -0.02)],
		[Vector2(8.2, 0.18), Vector2(8.8, -0.42), Vector2(3.0, -0.28), Vector2(2.4, 0.16)]],
	"bebas": [[Vector2(12, 0.0), Vector2(6.0, 0.7), Vector2(5.0, -0.6), Vector2(1.8, -0.2)],
		[Vector2(12, 0.0), Vector2(8.0, -0.45), Vector2(8.0, 0.75), Vector2(2.4, -0.2)],
		[Vector2(12, 0.0), Vector2(1.6, -0.26), Vector2(3.0, -0.5), Vector2(3.4, 0.05)]],
}
const UTAMA := {"sudut": [2, 3, 1], "bebas": [0, 2, 2]}      # peran yang dituju

static func untuk(tim: Dictionary) -> Dictionary:
	if tim.has("taktik"):
		return sah(tim["taktik"])
	return sah(LAWAN.get(tim.get("gaya", ""), {}))
