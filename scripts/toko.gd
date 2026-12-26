extends RefCounted
## Toko dan jalur hadiah. Semuanya dibayar koin dari bermain, tidak ada uang asli.
## Simpanannya di Data.klub: barang (yang dimiliki), pakai (yang dipasang), jalur (kemajuan hadiah).

const Skuad = preload("res://scripts/skuad.gd")
const SEPATU_AWAL := 12        # warna sepatu sebelum nomor ini gratis untuk semua
const PANDA := 10              # nomor corak bola panda di BARANG["bola"]; menggelinding meninggalkan cap kaki (cap_panda.gd)

## jenis -> [[nama, harga], ...]; yang pertama gratis dan sudah terpasang. Untuk sepatu nomornya dihitung dari SEPATU_AWAL.
const BARANG := {
	"bola": [["Klasik", 0], ["Merah Putih", 350], ["Neon", 500], ["Api", 700], ["Emas", 1200], ["Batik", 600], ["Galaksi", 900], ["Daun", 400], ["Karbon", 800], ["Es", 600], ["Panda", 700]],
	"jejak": [["Biru", 0], ["Api", 300], ["Hijau", 300], ["Emas", 500], ["Merah Putih", 400], ["Pelangi", 900]],
	"gol": [["Kertas", 0], ["Semburan api", 500], ["Merah Putih", 400], ["Hujan emas", 900]],
	"sepatu": [["Toska neon", 350], ["Pink neon", 350], ["Perak", 500], ["Lava", 600]],
}
const NAMA := {"bola": "Bola", "jejak": "Jejak bola", "gol": "Perayaan gol", "sepatu": "Sepatu"}
const PAKET := [["Paket Neon", ["bola/2", "jejak/2", "sepatu/0"], 850], ["Paket Api", ["bola/3", "jejak/1", "gol/1", "sepatu/3"], 1500]]
const JEJAK := [[Color("8cd9ff")], [Color("ffd23a"), Color("ff4a10")], [Color("5cff8a")], [Color("ffcf4a")], [Color("ffffff"), Color("ff2038")], []]      # kosong: pelangi
const GOL := [[Color("c8102e"), Color.WHITE, Color("ffd640")], [Color("ff7a2a"), Color("ffd23a"), Color("4ad4ff")], [Color("e0102a"), Color.WHITE, Color("e0102a")], [Color("ffe08a"), Color("ffc21a"), Color("d08a10")]]

const PER_TINGKAT := 250       # XP tiap tingkat jalur
## 30 tingkat: angka berarti koin, "mampu/lari" kartu kemampuan, sisanya barang.
const JALUR := [100, "jejak/1", 150, "mampu/lari", "bola/1", 150, "gol/1", "mampu/oper", 200, "sepatu/0",
	200, "jejak/2", "mampu/tembak", 250, "bola/2", 250, "mampu/gocek", "gol/2", 250, "sepatu/1",
	300, "mampu/tahan", "jejak/5", 300, "bola/3", "mampu/tembak", 400, "gol/3", 500, "bola/4"]

static func rapikan() -> Dictionary:
	var k: Dictionary = Data.klub
	if not k.has("barang"):
		k["barang"] = []
	if not k.has("pakai"):
		k["pakai"] = {}
	if not k.has("jalur"):
		k["jalur"] = {"xp": 0, "ambil": [], "musim": 1}
	return k

static func punya(id: String) -> bool:
	return harga_asli(id) == 0 or rapikan()["barang"].has(id)

static func nomor(id: String) -> int:
	return id.get_slice("/", 1).to_int()

static func nama(id: String) -> String:
	var j := id.get_slice("/", 0)
	if j == "mampu":
		return "%s +1" % Skuad.MAMPU[id.get_slice("/", 1)]
	return BARANG[j][nomor(id)][0]

static func harga_asli(id: String) -> int:
	return int(BARANG[id.get_slice("/", 0)][nomor(id)][1])

## Satu barang yang belum dimiliki didiskon 30 persen tiap hari.
static func diskon() -> String:
	var a := []
	for j in BARANG:
		for i in BARANG[j].size():
			if not punya("%s/%d" % [j, i]):
				a.append("%s/%d" % [j, i])
	return "" if a.is_empty() else a[absi(hash(Data._hari())) % a.size()]

static func harga(id: String) -> int:
	var h := harga_asli(id)
	return int(h * 0.7 / 10.0) * 10 if id == diskon() else h

static func pakai(j: String) -> int:
	return int(Data.klub.get("pakai", {}).get(j, 0))

static func pasang(id: String) -> void:
	if not punya(id):
		return
	var j := id.get_slice("/", 0)
	if j == "sepatu":
		for p in Data.tim["pemain"]:
			var t: Dictionary = p.get("tampil", {})
			t["sepatu"] = SEPATU_AWAL + nomor(id)
			t["kaki"] = 0
			p["tampil"] = t
	else:
		rapikan()["pakai"][j] = nomor(id)
	Data.simpan()

static func beli(id: String) -> bool:
	var h := harga(id)
	if punya(id) or Data.koin < h:
		return false
	Data.koin -= h
	rapikan()["barang"].append(id)
	pasang(id)
	return true

## Harga paket dikurangi barang yang sudah kamu punya.
static func harga_paket(i: int) -> int:
	var semua := 0
	var sisa := 0
	for id in PAKET[i][1]:
		semua += harga_asli(id)
		sisa += 0 if punya(id) else harga_asli(id)
	return int(float(PAKET[i][2]) * sisa / semua / 10.0) * 10

static func beli_paket(i: int) -> bool:
	var h := harga_paket(i)
	if h <= 0 or Data.koin < h:
		return false
	Data.koin -= h
	for id in PAKET[i][1]:
		if not punya(id):
			rapikan()["barang"].append(id)
		pasang(id)
	return true

# ------------------------------------------------------------------ jalur hadiah
static func tingkat() -> int:
	return mini(JALUR.size(), int(rapikan()["jalur"]["xp"]) / PER_TINGKAT)

static func isi_tingkat() -> int:
	return int(rapikan()["jalur"]["xp"]) % PER_TINGKAT if tingkat() < JALUR.size() else PER_TINGKAT

static func tambah(xp: int) -> void:
	rapikan()["jalur"]["xp"] = int(rapikan()["jalur"]["xp"]) + xp

static func sudah(i: int) -> bool:
	return (rapikan()["jalur"]["ambil"] as Array).any(func(x) -> bool: return int(x) == i)

static func siap() -> Array:
	return range(tingkat()).filter(func(i: int) -> bool: return not sudah(i))

## Ambil hadiah tingkat ke-i. Barang yang sudah dimiliki diganti koin. Mengembalikan tulisan hadiahnya.
static func ambil(i: int) -> String:
	if i >= tingkat() or sudah(i):
		return ""
	rapikan()["jalur"]["ambil"].append(i)
	var x = JALUR[i]
	var t := ""
	if x is int:
		Data.koin += x
		t = "+%d koin" % x
	elif String(x).begins_with("mampu/"):
		var k := String(x).get_slice("/", 1)
		for r in 5:
			var m: Dictionary = Data.tim["pemain"][r]["mampu"]
			m[k] = mini(99, int(m[k]) + 1)
		t = "%s +1 untuk pemain inti" % Skuad.MAMPU[k]
	elif punya(x):
		Data.koin += 200
		t = "Sudah punya, diganti 200 koin"
	else:
		rapikan()["barang"].append(x)
		pasang(x)
		t = "%s: %s" % [NAMA[String(x).get_slice("/", 0)], nama(x)]
	Data.simpan()
	return t

static func tamat() -> bool:
	return tingkat() >= JALUR.size() and siap().is_empty()

static func mulai_lagi() -> void:
	if tamat():
		var j: Dictionary = rapikan()["jalur"]
		j["xp"] = maxi(0, int(j["xp"]) - JALUR.size() * PER_TINGKAT)
		j["ambil"] = []
		j["musim"] = int(j["musim"]) + 1
		Data.simpan()
