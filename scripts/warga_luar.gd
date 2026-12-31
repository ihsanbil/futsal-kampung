extends RefCounted
## Orang-orang di luar Gang 27: siapa namanya, bajunya, dan apa katanya. Panggilan dan salamnya ikut daerahnya.

const Warga = preload("res://scripts/warga.gd")

## awalan kode provinsi -> [panggilan laki, panggilan perempuan, laki tua, perempuan tua, salam, nama laki, nama perempuan]
const JAWA_L := ["Agus", "Bagus", "Slamet", "Tri", "Wawan", "Yanto", "Eko", "Heru", "Joko", "Puji"]
const JAWA_P := ["Sri", "Wati", "Endang", "Ningsih", "Tutik", "Lestari", "Yuli", "Retno"]
const UMUM_L := ["Andi", "Rizal", "Hendra", "Budi", "Iwan", "Ferry", "Arif", "Dedi", "Rahman", "Yusuf"]
const UMUM_P := ["Dewi", "Rina", "Yanti", "Lina", "Nur", "Maya", "Fitri", "Ida"]
const SUNDA_L := ["Asep", "Ujang", "Dadang", "Cecep", "Aceng", "Jajang", "Engkus", "Oman", "Deden", "Encep"]
const SUNDA_P := ["Euis", "Neneng", "Lilis", "Entin", "Imas", "Yayah", "Cucu", "Iis"]
const DAERAH := {
	"32": ["Kang", "Teh", "Abah", "Ambu", ["Punten!", "Mangga, mampir!", "Bade ka mana?"], SUNDA_L, SUNDA_P],
	"36": ["Kang", "Teh", "Abah", "Emak", ["Punten!", "Mampir atuh!"], SUNDA_L, SUNDA_P],
	"31": ["Bang", "Mpok", "Babe", "Nyak", ["Eh, mau ke mane?", "Mampir, dah!"], UMUM_L, UMUM_P],
	"33": ["Mas", "Mbak", "Mbah", "Mbah", ["Monggo!", "Nuwun sewu.", "Arep nang ndi?"], JAWA_L, JAWA_P],
	"34": ["Mas", "Mbak", "Mbah", "Mbah", ["Monggo, pinarak!", "Nuwun sewu."], JAWA_L, JAWA_P],
	"35": ["Cak", "Ning", "Mbah", "Mbah", ["Monggo!", "Mampir, Rek!"], JAWA_L, JAWA_P],
	"51": ["Bli", "Mbok", "Pekak", "Dadong", ["Rahajeng!", "Lakar kija?"], ["Wayan", "Made", "Nyoman", "Ketut", "Putu"], ["Wayan", "Made", "Komang", "Kadek", "Luh"]],
	"13": ["Uda", "Uni", "Inyiak", "Uwo", ["Ka pai kama?", "Singgah dulu!"], UMUM_L, UMUM_P],
	"12": ["Bang", "Kak", "Opung", "Opung", ["Horas!", "Mau ke mana, Lae?"], UMUM_L, UMUM_P],
	"73": ["Daeng", "Kak", "Daeng", "Daeng", ["Mauki ke mana?", "Singgahki dulu!"], UMUM_L, UMUM_P],
}
const LAIN := ["Bang", "Kak", "Pak", "Bu", ["Halo!", "Mari, mampir!", "Mau ke mana?"], UMUM_L, UMUM_P]
const ANAK := ["Dika", "Rafi", "Salsa", "Ilham", "Naya", "Fajar", "Zahra", "Galih"]

const BAJU := [Color("7a8f5a"), Color("b04a3a"), Color("3d6f8e"), Color("d2b45a"), Color("8a5f86"), Color("d8d2c4"), Color("4d7a6a"), Color("c67f3c"), Color("5a6474"), Color("9a3f55")]

const OBROLAN := {
	"petani": ["Kalau airnya cukup, tiga bulan juga panen.", "Matahari begini, caping jangan sampai ketinggalan.", "Burung pipit tahun ini banyak sekali.", "Dulu di sini sawah semua, sampai ujung sana."],
	"jalan": ["Jalan kaki saja, hitung-hitung olahraga.", "Dari %s ke sini lumayan juga, ya.", "Kalau mau main bola, lapangan paling bagus ya di Gang 27.", "Hati-hati di jalan, banyak motor."],
	"rumah": ["Beginilah kalau sore, duduk-duduk di depan rumah.", "Anak-anak sini semua mau jadi pemain futsal.", "Lebaran nanti yang merantau pada pulang. Ramai lagi.", "Tamu dari mana? Mampir, ada kopi."],
	"motor": ["Bensin naik, ya, pelan-pelan saja.", "Buru-buru, Bos. Ada antaran.", "Jalan di sini sudah lumayan mulus."],
	"anak": ["Bang, ajari aku menendang kencang!", "Kalau sudah besar aku mau main di arena.", "Bang, dari Gang 27, ya? Keren!"],
}

static func panggilan() -> Array:
	var kode := (preload("res://scripts/rumah.gd").daerah() + "32").substr(0, 2)
	return DAERAH.get(kode, LAIN)

## Data untuk satu orang; peran: jalan, petani, rumah, motor, anak.
static func orang(peran: String, i: int, r: RandomNumberGenerator) -> Dictionary:
	var P := panggilan()
	var wanita := peran != "motor" and i % 2 == 1 or peran == "motor" and i % 3 == 2
	var tua := peran in ["petani", "rumah"] and r.randf() < 0.55
	var nama: String
	if peran == "anak":
		nama = ANAK[i % ANAK.size()]
	else:
		var isi: Array = P[6 if wanita else 5]
		nama = "%s %s" % [P[(3 if wanita else 2) if tua else (1 if wanita else 0)], isi[(i * 3 + r.randi_range(0, 1)) % isi.size()]]
	var w: Color = BAJU[(i * 7 + 3) % BAJU.size()]
	var b := {}
	if peran == "anak":
		b = {"anak": true, "pendek": true, "wanita": i % 2 == 1, "baju": w, "celana": Warga.CELANA[i % 6], "rambut": 8 if i % 2 == 1 else [5, 3, 1][i % 3], "tinggi": 0.72 + 0.03 * (i % 4)}
	elif wanita:
		var s: Array = Warga.SETELAN[(i * 5 + 1) % Warga.SETELAN.size()]
		b = {"tudung": true, "kerudung": s[0], "baju": s[1], "celana": s[2], "rok": peran != "motor" and i % 4 != 3, "tua": tua}
	else:
		b = {"baju": w, "aksen": w.darkened(0.35), "motif": [0, 3, 0, 4, 6][i % 5], "celana": Warga.CELANA[(i * 5) % 6], "badan": i % 2, "rambut": [2, 0, 3, 4][i % 4], "tua": tua,
			"lengan": peran in ["petani", "motor"], "pendek": peran == "rumah" and i % 4 == 0}
	return {"nama": nama, "baju": b, "sapaan": P[4] if peran != "anak" else ["Halo, Bang!", "Bang, main yuk!"], "peran": peran,
		"obrolan": (OBROLAN[peran] as Array).map(func(t: String) -> String: return t % ("Desa " + _desa()) if t.contains("%s") else t)}

static func _desa() -> String:
	var D = preload("res://scripts/daerah.gd").aktif
	return D.desa[0][0] if D != null and not D.desa.is_empty() else "sebelah"
