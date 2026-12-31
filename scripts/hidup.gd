extends RefCounted
## Karier bebas: orang yang sama bermain di liga, berjalan di kampung, dan punya kendaraan. Angkanya dua saja:
## koin (Data.koin) dan Nama, 0 sampai 100, yaitu seberapa terkenal dan dipercaya. Rencananya di docs/KARIER-BEBAS.md.

const Legenda = preload("res://scripts/legenda.gd")
const Motor = preload("res://scripts/motor.gd")
const Sepeda = preload("res://scripts/sepeda.gd")

# ------------------------------------------------------------------ Nama
const SEBUTAN := [[0, "Anak baru"], [8, "Dikenal di gang"], [20, "Andalan kampung"], [35, "Bintang kecamatan"], [55, "Bintang kota"], [75, "Nama nasional"], [95, "Legenda"]]
## Setinggi ini Nama bisa naik dari liga tingkat itu. Mau lebih terkenal, naik liga dulu.
const PUNCAK_LIGA := [30, 45, 62, 82, 100]
const PUNCAK_KAMPUNG := 25      # cerita, bos, dan ujian warga saja belum cukup untuk jadi bintang
const GAJI := [20, 45, 90, 160, 260]

static func nama() -> int:
	if not Data.jelajah.has("nama"):
		Data.jelajah["nama"] = _nama_awal()
	return clampi(int(Data.jelajah["nama"]), 0, 100)

## Pemain lama tidak mulai dari nol: dihitung dari yang sudah dicapainya.
static func _nama_awal() -> int:
	var n := mini(PUNCAK_KAMPUNG, int(Data.jelajah.get("bab", 0)) * 4 + int(Data.jelajah.get("cerita", 0)))
	if Legenda.ada():
		n = maxi(n, [0, 20, 38, 55, 75][int(Data.legenda["tingkat"]) - 1])
		n = mini(PUNCAK_LIGA[int(Data.legenda["tingkat"]) - 1], n + 3 * (Data.legenda["piala"] as Array).size())
	return n

static func sebutan(n := -1) -> String:
	n = nama() if n < 0 else n
	var s := ""
	for x in SEBUTAN:
		if n >= int(x[0]):
			s = x[1]
	return s

## Mengembalikan perubahan yang sebenarnya terjadi. Yang turun tidak dibatasi puncak.
static func tambah(n: int, puncak := PUNCAK_KAMPUNG) -> int:
	var lama := nama()
	var baru := maxi(lama, mini(lama + n, puncak)) if n > 0 else maxi(0, lama + n)
	Data.jelajah["nama"] = baru
	return baru - lama

## Sesudah satu laga liga atau timnas: gaji dan perubahan Nama. res dan naik seperti pada Legenda.catat.
static func sesudah_liga(res: Dictionary, naik: Dictionary, tingkat: int, juara: bool) -> Dictionary:
	var a: Dictionary = res["aku"]
	var s: Array = res["skor"]
	var menang: bool = s[0] > s[1] or (res.get("pen") != null and res["pen"][0] > res["pen"][1])
	var kalah: bool = s[0] < s[1] and not menang
	var n := (2 if menang else 0) + int(a["terbaik"]) + int(bool(naik.get("tugas", false))) + (1 if float(a["nilai"]) >= 7.5 else 0) + (6 if juara else 0) - 2 * int(a["merah"])
	Data.jelajah["runtun_kalah"] = int(Data.jelajah.get("runtun_kalah", 0)) + 1 if kalah else 0
	if kalah and int(Data.jelajah["runtun_kalah"]) >= 3:      # kalah beruntun: orang mulai ragu
		n -= 2
	var ubah := tambah(n, PUNCAK_LIGA[tingkat - 1])
	return {"gaji": roundi(GAJI[tingkat - 1] * (1.0 + nama() / 100.0)), "nama": ubah}

static func umur() -> int:
	if Legenda.ada():
		return int(Legenda.aku().get("umur", 17))
	return 17

# ------------------------------------------------------------------ kendaraan
## toko: bengkel (Mas Bejo) atau dealer (Jalan Raya). umur dan nama: syarat membelinya. cat: warna yang bisa dipilih.
const KENDARAAN := {
	"sepeda": {"nama": "Sepeda kampung", "ikon": "sepeda", "toko": "bengkel", "harga": 400, "umur": 0, "syarat": 0,
		"cat": [Color("c22a2e"), Color("2f6fb8"), Color("1f7a4d"), Color("e2b22c"), Color("7a3f8c"), Color("23262b")]},
	"gunung": {"nama": "Sepeda gunung", "ikon": "sepeda", "toko": "bengkel", "harga": 1200, "umur": 0, "syarat": 0, "cat": [Color("b3161c")]},
	"bebek": {"nama": "Motor bebek bekas", "ikon": "motor", "toko": "bengkel", "harga": 2600, "umur": 17, "syarat": 0, "cat": Motor.CAT["bebek"]},
	"skuter": {"nama": "Skuter", "ikon": "motor", "toko": "dealer", "harga": 4800, "umur": 17, "syarat": 0,
		"cat": [Color("e8e6df"), Color("c22a2e"), Color("2a5d9c"), Color("23262b"), Color("d99a22"), Color("3f8f7a")]},
	"skuter_mewah": {"nama": "Skuter besar", "ikon": "motor", "toko": "dealer", "harga": 8500, "umur": 17, "syarat": 25, "cat": Motor.CAT["skuter_mewah"]},
	"skuter_besar": {"nama": "Motor besar", "ikon": "motor", "toko": "dealer", "harga": 12000, "umur": 17, "syarat": 40, "cat": Motor.CAT["skuter_besar"]},
}
const GARASI := 8                # paling banyak sebanyak ini
const JUAL := 0.6                # dijual lagi seharga ini
const ONGKOS_CAT := 60
## Nomor di jaringan (kampung_online.gd), lima bit: [id, banyak catnya], 0 = pinjaman. Hanya boleh ditambah di belakang.
const NOMOR := [["sepeda", 6], ["bebek", 4], ["skuter", 6], ["skuter_mewah", 3], ["skuter_besar", 4], ["gunung", 1]]

static func nomor(id: String, cat: int) -> int:
	var n := 1
	for x in NOMOR:
		if x[0] == id:
			return n + clampi(cat, 0, x[1] - 1)
		n += x[1]
	return 0

## Kebalikannya: [id, cat], atau sepeda biru untuk yang tidak dikenal.
static func dari_nomor(n: int) -> Array:
	n -= 1
	for x in NOMOR:
		if n >= 0 and n < x[1]:
			return [x[0], n]
		n -= x[1]
	return ["sepeda", 1]

## Milik pemain: [[id, nomor cat], ...].
static func garasi() -> Array:
	return Data.jelajah.get_or_add("garasi", [])

static func punya(id: String) -> int:
	for i in garasi().size():
		if garasi()[i][0] == id:
			return i
	return -1

static func roda_dua(id: String) -> bool:
	return id in ["sepeda", "gunung"]

static func warna(id: String, cat: int) -> Color:
	var c = KENDARAAN[id]["cat"][cat % (KENDARAAN[id]["cat"] as Array).size()]
	return c[1] if c is Array else c

static func jual(id: String) -> int:
	return int(int(KENDARAAN[id]["harga"]) * JUAL)

## Kenapa belum bisa dibeli, atau kosong kalau bisa.
static func halangan(id: String) -> String:
	var k: Dictionary = KENDARAAN[id]
	if umur() < int(k["umur"]):
		return "Umurmu %d. Motor dijual mulai umur %d" % [umur(), int(k["umur"])]
	if nama() < int(k["syarat"]):
		return "Butuh Nama %d, sekarang %d" % [int(k["syarat"]), nama()]
	if punya(id) < 0 and garasi().size() >= GARASI:
		return "Garasimu penuh"
	if Data.koin < int(k["harga"]):
		return "Kurang %s koin" % preload("res://scripts/ui.gd").ribuan(int(k["harga"]) - Data.koin)
	return ""

static func beli(id: String, cat: int) -> bool:
	if punya(id) >= 0 or halangan(id) != "":
		return false
	Data.koin -= int(KENDARAAN[id]["harga"])
	garasi().append([id, cat])
	pilih(id)
	Data.simpan()
	return true

static func jual_lagi(id: String) -> int:
	var i := punya(id)
	if i < 0:
		return 0
	garasi().remove_at(i)
	Data.koin += jual(id)
	Data.simpan()
	return jual(id)

static func ganti_cat(id: String, cat: int) -> bool:
	var i := punya(id)
	if i < 0 or garasi()[i][1] == cat or Data.koin < ONGKOS_CAT:
		return false
	Data.koin -= ONGKOS_CAT
	garasi()[i][1] = cat
	Data.simpan()
	return true

## Yang terakhir dipakai menunggu di depan rumah: yang paling depan di daftar untuk jenisnya.
static func pilih(id: String) -> void:
	var i := punya(id)
	if i > 0:
		garasi().push_front(garasi().pop_at(i))

static func buat(id: String, cat: int):
	var b
	match id:
		"sepeda":
			b = Sepeda.new()
			b.siap(warna(id, cat))
		"gunung":
			b = Sepeda.new()
			b.siap_gunung()
		"skuter":
			b = Motor.new()
			b.siap(warna(id, cat))
		_:
			b = Motor.new()
			b.siap_asia(id, cat)
	b.set_meta("id", id)
	b.set_meta("cat", cat)
	return b

# ------------------------------------------------------------------ simpanan
static func rapikan(d: Dictionary, o: Dictionary) -> void:
	for k in [["nama", 100], ["runtun_kalah", 99], ["ojek", 9999]]:
		if typeof(d.get(k[0])) in [TYPE_INT, TYPE_FLOAT]:
			o[k[0]] = clampi(int(d[k[0]]), 0, k[1])
	if d.get("garasi") is Array:
		var g := []
		var ada := {}
		for x in d["garasi"]:
			if x is Array and x.size() == 2 and x[0] is String and KENDARAAN.has(x[0]) and typeof(x[1]) in [TYPE_INT, TYPE_FLOAT] and not ada.has(x[0]) and g.size() < GARASI:
				ada[x[0]] = true
				g.append([x[0], posmod(int(x[1]), (KENDARAAN[x[0]]["cat"] as Array).size())])
		if not g.is_empty():
			o["garasi"] = g
	var m: Dictionary = load("res://scripts/melatih.gd").rapikan(d.get("melatih"))
	if not m.is_empty():
		o["melatih"] = m
	m = load("res://scripts/klubku.gd").rapikan(d.get("klubku"))
	if not m.is_empty():
		o["klubku"] = m
