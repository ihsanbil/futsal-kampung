extends RefCounted
## Tantangan tiap kecamatan di Jelajah Kampung: tim desa di lapangannya masing-masing, misi berurutan, lalu final kecamatan.
## Isinya disusun cerita_daerah.gd dari petanya; di sini kemajuannya, obrolannya, laganya, dan hadiahnya.
##
## Kemajuan disimpan per kecamatan di perangkat ini saja, dengan alasan yang sama seperti rumah.gd: kecamatan yang dikunjungi
## bisa menunjuk tempat tinggal sungguhan, jadi tidak ikut simpanan yang dikirim ke server.

const Daerah = preload("res://scripts/daerah.gd")
const Isi = preload("res://scripts/cerita_daerah.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Warga = preload("res://scripts/warga.gd")
const Rumah = preload("res://scripts/rumah.gd")
const BERKAS := "user://tantangan.json"
const WARNA := Color("37c6a4")

static var _simpan = null       # {kode: nomor alur berikutnya; 1000 = juara}

var g                           # jelajah.gd
var kode := ""
var nama := ""
var isi := {"tim": [], "warga": [], "alur": []}

# ------------------------------------------------------------------ simpanan
static func _baca() -> Dictionary:
	if _simpan == null:
		_simpan = {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(BERKAS)) if FileAccess.file_exists(BERKAS) else null
		if d is Dictionary:
			for k in d:
				if Rumah._kode(k) and typeof(d[k]) in [TYPE_INT, TYPE_FLOAT]:
					_simpan[k] = clampi(int(d[k]), 0, 1000)
	return _simpan

static func lupa() -> void:      # untuk tes: seperti game baru dibuka
	_simpan = null

static func maju(k: String) -> int:
	return _baca().get(k, 0)

static func juara(k: String) -> bool:
	return maju(k) >= 1000

static func piala() -> int:
	return _baca().keys().filter(func(k: String) -> bool: return juara(k)).size()

static func _catat(k: String, n: int) -> void:
	_baca()[k] = n
	var f := FileAccess.open(BERKAS, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_simpan))

# ------------------------------------------------------------------ siap
func siap(jelajah, d, tambahan) -> void:
	g = jelajah
	kode = d.kode
	nama = d.nama
	isi = Isi.susun(d, tambahan, kode != Daerah.BAWAAN)

## Orang-orangnya, bentuknya sama dengan daftar di jelajah.gd.
func orang(nm: String) -> Array:
	var o := []
	for i in isi["tim"].size():
		var t: Dictionary = isi["tim"][i]
		var w := Color(t["jersey"])
		o.append({"nama": t["kapten"], "jenis": "kapten", "di": Isi.tiga(t["di"]), "arah": Isi.tiga(t["arah"]), "benih": t["benih"], "kapten": i,
			"baju": {"baju": w, "aksen": w.lightened(0.55) if w.get_luminance() < 0.35 else w.darkened(0.6), "motif": 1 + int(t["benih"]) % 4, "pendek": true, "kaki": 1, "celana": Color("16181d"), "badan": int(t["benih"]) % 2, "rambut": 1 + int(t["benih"]) % 8},
			"sapaan": ["Cari lawan?", "Lapangan ini punya %s." % t["desa"], "Eh, orang baru."],
			"obrolan": ["Tiap sore kami latihan di sini.", "Dulu lapangan ini kebun singkong.", "Kalau mau main bagus, jangan takut kotor."]})
	var baju := {Isi.BU: {"tudung": true, "kerudung": Warga.SETELAN[2][0], "baju": Warga.SETELAN[2][1], "celana": Warga.SETELAN[2][2]},
		Isi.LURAH: {"lengan": true, "tua": true, "baju": Color("b9a071"), "celana": Color("4a3d2c"), "badan": 1, "rambut": 0}, Isi.GURU: {"lengan": true, "baju": Color("5f86a8"), "celana": Color("23262d"), "badan": 0, "rambut": 3},
		Isi.LILIS: {"wanita": true, "baju": Color("e8833a"), "aksen": Color("fff1d8"), "motif": 4, "celana": Color("26344a"), "rambut": 8}, Isi.KAKEK: {"tua": true, "baju": Color("d8d2c0"), "celana": Color("3f4a3c"), "badan": 0, "rambut": 0}}
	var kata := {Isi.BU: [["Sore, %s!" % nm, "Mampir dulu, Nak."], ["Kalau lapar bilang ibu, ya.", "Di sini semua orang suka bola, dari bayi sampai kakek-kakek."]],
		Isi.LURAH: [["Selamat datang di %s." % nama], ["Kecamatan ini aman, asal saling sapa.", "Lapangan desa itu tanah wakaf, jaga baik-baik."]], Isi.GURU: [["Sudah makan, %s?" % nm], ["Yang rajin latihan biasanya juga rajin belajar.", "Murid saya banyak yang mau jadi pemain futsal."]],
		Isi.LILIS: [["Awas, sepeda lewat!"], ["Aku bisa keliling kecamatan tanpa pegang setang.", "Jalan dekat sawah itu paling enak buat ngebut."]], Isi.KAKEK: [["Pelan-pelan, Nak."], ["Umur kakek sudah lupa berapa. Gol pertama kakek masih ingat.", "Main bola itu sabar."]]}
	for w in isi["warga"]:
		o.append({"nama": w["nama"], "jenis": "tetangga", "di": Isi.tiga(w["di"]), "arah": Isi.tiga(w["arah"]), "benih": 40 + String(w["nama"]).length() * 7, "baju": baju[w["nama"]], "sapaan": kata[w["nama"]][0], "obrolan": kata[w["nama"]][1]})
	return o

# ------------------------------------------------------------------ keadaan
## ["misi", isi] atau ["laga", nomor tim]; kosong kalau sudah juara atau kecamatannya tidak punya lapangan.
func kini() -> Array:
	var n := maju(kode)
	return isi["alur"][n] if n < isi["alur"].size() else []

func langkah_ke() -> Array:
	return [mini(maju(kode), isi["alur"].size()), isi["alur"].size()]

func menunggu(p) -> bool:
	var a := kini()
	if a.is_empty():
		return false
	return p.nama == (a[1]["dari"] if a[0] == "misi" else isi["tim"][a[1]]["kapten"])

func tujuan() -> String:
	var a := kini()
	if a.is_empty():
		return "Kamu juara %s" % nama if juara(kode) else ""
	if a[0] == "misi":
		return "Temui %s: %s" % [a[1]["dari"], a[1]["judul"]]
	var t: Dictionary = isi["tim"][a[1]]
	return "%s lawan %s, temui %s" % ["Final" if t["akhir"] else "Laga", t["nama"], t["kapten"]]

## Nama urusannya untuk daftar di peta.
func singkat() -> String:
	var a := kini()
	return "" if a.is_empty() else ("Misi: " + a[1]["judul"] if a[0] == "misi" else "Lawan " + isi["tim"][a[1]]["nama"])

# ------------------------------------------------------------------ bicara
## Benar kalau orang ini urusannya di sini. Dipanggil jelajah.gd sebelum obrolan biasa.
func bicara(p) -> bool:
	var a := kini()
	if not a.is_empty() and a[0] == "misi" and a[1]["dari"] == p.nama:
		g.mulai_misi((a[1] as Dictionary).merged({"daerah": kode}))
		return true
	return false

func ucap_kapten(p) -> void:
	var i := int(p.get_meta("kapten"))
	var t: Dictionary = isi["tim"][i]
	var a := kini()
	if not a.is_empty() and a[0] == "laga" and a[1] == i:
		var l := lawan(i)
		g._ucap(("Ini finalnya. Satu kecamatan menonton. %s." if t["akhir"] else "%s siap. " % t["nama"] + "%s.") % Perjalanan.teks_syarat(l), [["Lawan", "daerah_laga"], ["Nanti dulu", "tutup"]])
	elif _sudah(i):
		g._ucap(["Kemarin kami lengah. Main lagi?", "Pialanya masih di rumahmu? Main lagi?"][int(t["akhir"])], [["Lawan", "daerah_laga"], ["Ngobrol", "lanjut"], ["Dadah", "dadah"]])
	else:
		g._ucap("Namamu belum pernah kudengar. %s dulu, baru ke sini." % tujuan(), [["Ngobrol", "lanjut"], ["Dadah", "dadah"]])

func _sudah(i: int) -> bool:
	for n in mini(maju(kode), isi["alur"].size()):
		if isi["alur"][n][0] == "laga" and isi["alur"][n][1] == i:
			return true
	return false

func pilih(perintah: String) -> bool:
	if perintah != "daerah_laga":
		return false
	var p = g.ngobrol
	g.selesai_bicara()
	p.kata("Ayo!", 1.6)
	g.mulai_laga(p)
	return true

# ------------------------------------------------------------------ laga
## Lawan makin kuat di kecamatan yang sama, dan sedikit lebih kuat di tiap kecamatan yang sudah ditaklukkan.
func lawan(i: int) -> Dictionary:
	var t: Dictionary = isi["tim"][i]
	return {"nama": t["nama"], "jersey": t["jersey"], "gaya": t["gaya"], "detik": t["detik"], "skor": t["skor"], "syarat": t["syarat"],
		"kuat": clampf(0.46 + 0.05 * mini(piala(), 6) + 0.30 * float(t["tangga"]), 0.4, 1.0)}

func cfg_laga(i: int) -> Dictionary:
	var l := lawan(i)
	return {"mode": "laga", "lapangan": "gor" if isi["tim"][i]["akhir"] else "gang", "babak": -1, "babak_isi": l, "babak_detik": float(l["detik"]), "kembali": "jelajah",
		"judul": "%s, lawan %s" % ["Final %s" % nama if isi["tim"][i]["akhir"] else "Lapangan %s" % isi["tim"][i]["desa"], l["nama"]],
		"tim": [Perjalanan.berbaju(g.tim, Perjalanan.baju()), g.tim_lawan(l, 1 + int(float(l["kuat"]) * 4.0), i, float(l["kuat"]) > 0.7)], "hasil_cb": hasil.bind(kode, i, l, isi["alur"].find(["laga", i]), isi["alur"].size())}

static func hasil(res: Dictionary, k: String, i: int, l: Dictionary, urutan: int, banyak: int) -> Dictionary:
	var s: Array = res["skor"]
	var st: Dictionary = res["stats"]
	var lulus := Perjalanan.lolos(l, s, st)
	var bintang: Array = l["syarat"].map(func(x: Array) -> Array:
		var m := Jenjang.maju(x, s, st, l["skor"])
		return [Jenjang.teks(x), m[0] >= m[1], m[0] >= m[1]])
	var baru := lulus and maju(k) == urutan
	var akhir := urutan == banyak - 1
	var koin := (300 if akhir else 45 + 15 * i) if baru else (20 if lulus else 5)
	if baru:
		_catat(k, 1000 if akhir else urutan + 1)
		Hidup.tambah(6 if akhir else 2)
	if int(s[0]) > int(s[1]):
		Data.catat("menang", 1)
	for n in ["gol", "gol_jauh", "oper", "rebut", "juggling", "gaya", "salto"]:
		Data.catat(n, int(st.get(n, 0)))
	Data.koin += koin
	var xp := Data.tambah_xp(Jenjang.xp_laga(lulus, s, st, float(l["kuat"]), 0))
	Data.simpan()
	Perjalanan.kabar = {"kapten": i, "lulus": lulus, "juara": baru and akhir, "koin": koin}
	return {"judul": ("Juara kecamatan!" if baru and akhir else "Lolos!") if lulus else "Belum lolos", "baris": ["%s   %d - %d" % [l["nama"], int(s[0]), int(s[1])]], "koin": koin, "xp": xp, "bintang": bintang}

## Pulang dari laga desa: kaptennya menanggapi.
func sambut(p, d: Dictionary) -> void:
	p._sapa_t = 30.0
	if d.get("juara", false):
		Suara.main("naik", 1.0)
		p.aksi("sorak", 1.6)
		g.hud.pesan("Juara %s!" % nama, "Piala kecamatan ke-%d" % piala())
		g.obrolkan([[p.nama, "Tiga musim tidak ada yang bisa. Hari ini kamu."], [p.nama, "Bawa pialanya pulang. Bilang ke orang Gang 27, %s menunggu balas dendam." % nama]], p, func() -> void: pass)
	elif d.get("lulus", false):
		p.kata("Kamu memang jago. Namamu bakal sampai ke desa sebelah.", 3.6)
		p.aksi("sorak", 1.5)
		g.hud.pesan("Lolos!", tujuan())
	else:
		p.kata("Belum. Datang lagi kalau sudah siap.", 3.2)
		p.aksi("bangga", 1.7)

## Satu misi kecamatan selesai. Kembaliannya koinnya.
func misi_selesai() -> int:
	var n := maju(kode)
	_catat(kode, n + 1)
	Hidup.tambah(1)
	return 35 + 6 * n
