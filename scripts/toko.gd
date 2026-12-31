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
	# [nama, harga, warna, warna kedua, corak, bentuk mulai 1, sol]: nomor di rupa.gd WARNA_SEPATU, POLA_SEPATU, BENTUK_SEPATU, SOL_SEPATU. Tiap bentuk empat warna.
	"sepatu": [["Kilat Toska", 350, 12, 5, 0, 3, 1], ["Rajut Pink", 350, 13, 5, 0, 2, 0], ["Lari Perak", 500, 14, 1, 0, 6, 0], ["Kilat Lava", 600, 15, 5, 2, 3, 1],
		["Klasik Putih Merah", 150, 0, 6, 0, 1, 2], ["Klasik Hitam Putih", 150, 5, 0, 0, 1, 2], ["Klasik Biru Kuning", 220, 7, 3, 0, 1, 2], ["Klasik Marun Emas", 450, 19, 11, 0, 1, 2],
		["Rajut Hitam Limau", 400, 5, 10, 0, 2, 1], ["Rajut Ungu Toska", 450, 9, 12, 2, 2, 0], ["Rajut Merah Putih", 450, 6, 0, 0, 2, 0], ["Kilat Limau", 400, 10, 5, 0, 3, 1],
		["Kilat Petir", 550, 6, 3, 4, 3, 1], ["Kanvas Hitam", 120, 5, 6, 0, 4, 0], ["Kanvas Merah", 120, 6, 0, 0, 4, 0], ["Kanvas Krem", 150, 16, 17, 0, 4, 2],
		["Kanvas Hijau", 150, 8, 16, 0, 4, 0], ["Kanvas Tinggi Hitam", 180, 5, 6, 0, 5, 0], ["Kanvas Tinggi Merah", 180, 6, 5, 0, 5, 0], ["Kanvas Tinggi Biru", 200, 18, 16, 0, 5, 0],
		["Kanvas Tinggi Kuning", 200, 3, 5, 0, 5, 0], ["Lari Biru Tua", 300, 18, 16, 0, 6, 0], ["Lari Pink", 320, 4, 0, 0, 6, 0], ["Lari Hijau", 320, 8, 3, 0, 6, 0],
		["Basket Putih Biru", 400, 0, 7, 0, 7, 3], ["Basket Merah Hitam", 400, 6, 5, 0, 7, 0], ["Basket Ungu Kuning", 450, 9, 3, 0, 7, 3], ["Basket Hitam Emas", 750, 5, 11, 0, 7, 3],
		["Selop Hitam", 100, 5, 0, 0, 8, 0], ["Selop Hijau", 120, 8, 16, 0, 8, 2], ["Selop Kawung", 350, 17, 16, 8, 8, 2], ["Selop Sisik", 320, 7, 12, 5, 8, 0],
		["Kawung Kuning", 250, 3, 5, 0, 9, 1], ["Kawung Putih Hijau", 250, 0, 8, 0, 9, 2], ["Kawung Karbon", 550, 5, 14, 6, 9, 1], ["Kawung Cat", 600, 0, 13, 7, 9, 0],
		["Skate Cokelat", 250, 17, 16, 0, 10, 2], ["Skate Hitam", 250, 5, 0, 0, 10, 0], ["Skate Biru Tua", 280, 18, 3, 0, 10, 2], ["Skate Marun", 280, 19, 16, 0, 10, 0]],
	# [nama, harga, kaus, corak kedua, celana, kaus kaki, motif, mengilap]: motif menurut data.gd MOTIF_NAMA
	"baju": [["Baju cerita", 0], ["Merah Putih", 250, "c8102e", "ffffff", "ffffff", "c8102e", 4], ["Garis Halus", 300, "0f3d2e", "e9e4d6", "0f3d2e", "e9e4d6", 15],
		["Kuning Jalak", 300, "ffc21a", "16181d", "16181d", "ffc21a", 2], ["Catur", 350, "f4f4f4", "16181d", "16181d", "f4f4f4", 12], ["Kilat Toska", 350, "0d8f94", "f4f4f4", "0a5b60", "0d8f94", 9],
		["Loreng Rimba", 400, "55663a", "26301c", "26301c", "55663a", 8], ["Pecahan Ungu", 400, "4b2a94", "ff5fa8", "2a1758", "4b2a94", 7], ["Bintang Timur", 500, "14306e", "ffd24a", "14306e", "ffd24a", 14],
		["Kawung Cokelat", 500, "4a2a1a", "e2b86b", "2a1a12", "e2b86b", 10], ["Mega Mendung", 600, "1d3f8f", "cfe4ff", "14224a", "cfe4ff", 11], ["Api Malam", 650, "16181d", "ff4a14", "16181d", "ff4a14", 13],
		["Kawung Juara", 1200, "16181d", "e8b93a", "16181d", "e8b93a", 10, 1]],
	# [nama, harga, warna, warna kedua, hiasan]
	"celana": [["Ikut baju", 0], ["Hitam garis putih", 100, "16181d", "f4f4f4", 0], ["Putih garis merah", 100, "f4f4f4", "c8102e", 0], ["Abu pita kuning", 120, "5a616c", "ffc21a", 5],
		["Biru samping putih", 160, "1c3f9c", "f4f4f4", 2], ["Merah samping hitam", 160, "b8141f", "16181d", 2], ["Loreng", 220, "55663a", "26301c", 4], ["Kawung", 260, "2a1a12", "e2b86b", 3]],
	"kaus": [["Ikut baju", 0], ["Putih polos", 60, "f4f4f4", "f4f4f4", 1], ["Hitam pita merah", 80, "16181d", "c8102e", 0], ["Merah cincin putih", 90, "c8102e", "f4f4f4", 2], ["Belang hijau", 120, "1f7a4d", "f4f4f4", 3],
		["Belang ungu", 120, "4b2a94", "ffd24a", 3], ["Zigzag kuning", 140, "ffc21a", "16181d", 4], ["Zigzag biru", 140, "1c3f9c", "8fd4ff", 4]],
	# [nama, harga, bentuk, warna, warna kedua]
	"topi": [["Tanpa topi", 0], ["Topi merah", 200, "topi", "b8141f", "f4f4f4"], ["Topi hitam", 200, "topi", "1a1c22", "ffc21a"], ["Topi biru putih", 220, "topi", "f0eee6", "1c3f9c"], ["Topi hijau", 220, "topi", "1f5a3a", "e9e4d6"],
		["Topi rimba krem", 250, "rimba", "c9b48c", "8a744c"], ["Topi rimba hitam", 250, "rimba", "22242b", "5a616c"], ["Peci hitam", 180, "peci", "15161b", "2a2c34"],
		["Ikat kepala hitam", 100, "ikat", "2b303c", "c9ced8"], ["Ikat kepala merah", 100, "ikat", "b8141f", "f4f4f4"], ["Ikat kepala batik", 150, "ikat", "4a2a1a", "e2b86b"], ["Caping", 150, "caping", "b9995f", "8a6c3b"]],
	# sarung tangan kiper
	"sarung": [["Ikut seragam", 0], ["Merah putih", 250, "c8102e", "f4f4f4"], ["Limau hitam", 300, "a6e02c", "16181d"], ["Biru es", 300, "2f8fe0", "e8f4ff"], ["Hitam emas", 550, "16181d", "e8b93a"]],
	# [nama, harga, bagian di rupa.gd TAMPIL_KOSONG]: masing-masing bisa dipakai bersamaan
	"alat": [["Gelang kain", 50, "gelang"], ["Pelindung lutut", 80, "lutut"], ["Handuk leher", 60, "handuk"]],
	# [nama, harga, badan, saku dan tali]
	"tas": [["Biru jingga", 0, "24364f", "e07a2c"], ["Hitam merah", 200, "1a1c22", "c8202e"], ["Hijau tentara", 220, "4a5636", "c9b48c"], ["Merah hitam", 220, "a81c28", "1c1d22"],
		["Krem cokelat", 250, "cdb892", "6b4526"], ["Toska kuning", 250, "10838a", "ffc21a"], ["Ungu pink", 280, "4b2a94", "ff6fb0"], ["Putih perak", 300, "e8e8e6", "8c96a4"]],
}
const NAMA := {"bola": "Bola", "jejak": "Jejak bola", "gol": "Perayaan gol", "sepatu": "Sepatu", "baju": "Baju", "celana": "Celana", "kaus": "Kaus kaki", "topi": "Topi", "sarung": "Sarung tangan", "alat": "Aksesori", "tas": "Tas"}
const IKON := {"bola": "bola", "jejak": "gocek", "gol": "piala", "sepatu": "sepatu", "baju": "baju", "celana": "celana", "kaus": "kaus_kaki", "topi": "topi", "sarung": "sarung", "alat": "gelang", "tas": "tas"}
## Yang dijual Ko Hendra di Toko Olahraga Bintang (Jelajah), urut dari kepala ke kaki.
const RAK := ["topi", "baju", "celana", "kaus", "sepatu", "sarung", "alat", "tas", "bola"]
const DI_BADAN := ["topi", "baju", "celana", "kaus", "sepatu", "sarung", "alat"]      # dilepas semua kalau kembali ke baju cerita
const PAKET := [["Paket Neon", ["bola/2", "jejak/2", "sepatu/0"], 850], ["Paket Api", ["bola/3", "jejak/1", "gol/1", "sepatu/3"], 1500]]
const JEJAK := [[Color("8cd9ff")], [Color("ffd23a"), Color("ff4a10")], [Color("5cff8a")], [Color("ffcf4a")], [Color("ffffff"), Color("ff2038")], []]      # kosong: pelangi
const GOL := [[Color("c8102e"), Color.WHITE, Color("ffd640")], [Color("ff7a2a"), Color("ffd23a"), Color("4ad4ff")], [Color("e0102a"), Color.WHITE, Color("e0102a")], [Color("ffe08a"), Color("ffc21a"), Color("d08a10")]]

const PER_TINGKAT := 250       # XP tiap tingkat jalur
## 30 tingkat: angka berarti koin, "mampu/lari" kartu kemampuan, sisanya barang.
const JALUR := [100, "jejak/1", 150, "mampu/lari", "bola/1", 150, "gol/1", "mampu/oper", 200, "sepatu/0",
	200, "jejak/2", "mampu/tembak", 250, "bola/2", 250, "mampu/gocek", "gol/2", 250, "sepatu/1",
	300, "mampu/tahan", "jejak/5", 300, "bola/3", "mampu/tembak", 400, "gol/3", 500, "bola/4"]

static var _diperiksa = null      # daftar barang yang sudah dibersihkan

static func _ada(id) -> bool:
	return id is String and BARANG.has(id.get_slice("/", 0)) and id.get_slice_count("/") == 2 and nomor(id) >= 0 and nomor(id) < BARANG[id.get_slice("/", 0)].size()

static func rapikan() -> Dictionary:
	var k: Dictionary = Data.klub
	if not k.get("barang") is Array:
		k["barang"] = []
	if not k.get("pakai") is Dictionary:
		k["pakai"] = {}
	if not is_same(_diperiksa, k["barang"]):      # baru dimuat: bisa dari versi lain atau rusak
		k["barang"] = (k["barang"] as Array).filter(_ada)
		_diperiksa = k["barang"]
		for j in k["pakai"].keys():
			var isi: int = {"ganti": 2}.get(j, BARANG.get(j, []).size() + int(j == "sepatu")) if not String(j).begins_with("alat") else 2
			if not (k["pakai"][j] is int or k["pakai"][j] is float) or int(k["pakai"][j]) < 0 or int(k["pakai"][j]) >= isi:
				k["pakai"].erase(j)
	if not k.has("jalur"):
		k["jalur"] = {"xp": 0, "ambil": [], "musim": 1}
	return k

static func punya(id: String) -> bool:
	return harga_asli(id) == 0 or (Data.klub.get("barang", []) as Array).has(id)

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
static var _diskon := ["", ""]

static func diskon() -> String:
	var kunci := "%s%s" % [Data._hari(), Data.klub.get("barang", []).size()]
	if _diskon[0] == kunci:
		return _diskon[1]
	var a := []
	for j in BARANG:
		for i in BARANG[j].size():
			if not punya("%s/%d" % [j, i]):
				a.append("%s/%d" % [j, i])
	_diskon = [kunci, "" if a.is_empty() else a[absi(hash(Data._hari())) % a.size()]]
	return _diskon[1]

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
			t.merge(_tampil_sepatu(nomor(id)), true)
			p["tampil"] = t
	elif j == "sarung":
		var k: Dictionary = Data.tim["pemain"][0]
		var t: Dictionary = k.get("tampil", {})
		t["sarung"] = 1 + nomor(id)
		k["tampil"] = t
	rapikan()["pakai"][_kunci(id)] = nomor(id) + int(j in ["sepatu", "alat"])
	if j in DI_BADAN:
		rapikan()["pakai"]["ganti"] = 1
	Data.simpan()

## Sepatu dan aksesori tidak punya pilihan gratis di urutan pertama: 0 berarti belum memakai yang dari toko.
static func _kunci(id: String) -> String:
	return "alat%d" % nomor(id) if id.begins_with("alat/") else id.get_slice("/", 0)

static func terpasang(id: String) -> bool:
	var j := id.get_slice("/", 0)
	var n := nomor(id) + int(j in ["sepatu", "alat"])
	if j in DI_BADAN and n > 0 and pakai("ganti") != 1:
		return false      # sedang memakai baju cerita; yang dari toko tersimpan di tas
	if j == "sepatu" and not (Data.tim["pemain"] as Array).all(func(p: Dictionary) -> bool: return _bersepatu(p.get("tampil", {}), nomor(id))):
		return false      # sudah diganti lagi di Ubah penampilan
	return pakai(_kunci(id)) == n

## Corak kain dan sepatu di luar yang gratis terbuka sesudah barangnya dibeli.
static func corak_terbuka(j: String, n: int) -> bool:
	if n < (Data.MOTIF_GRATIS if j == "baju" else 4):
		return true
	var kolom := 6 if j == "baju" else 4
	return range(BARANG[j].size()).any(func(i: int) -> bool: return BARANG[j][i].size() > kolom and int(BARANG[j][i][kolom]) == n and punya("%s/%d" % [j, i]))

static func copot(id: String) -> void:
	rapikan()["pakai"].erase(_kunci(id))
	if id.begins_with("sarung/"):
		Data.tim["pemain"][0]["tampil"]["sarung"] = 1
	Data.simpan()

static func _tampil_sepatu(n: int) -> Dictionary:
	var s: Array = BARANG["sepatu"][n]
	return {"kaki": 0, "sepatu": s[2], "sepatu2": s[6] * 20 + s[3], "pola": s[5] * 9 + s[4]}

static func _bersepatu(t: Dictionary, n: int) -> bool:
	var s := _tampil_sepatu(n)
	return s.keys().all(func(k: String) -> bool: return k == "kaki" or int(t.get(k, -9)) == s[k])

## Nomor barang sepatu yang bentuknya sama dengan barang ke-n, dan satu wakil tiap bentuk untuk baris pilihan di atas rak.
static func sebentuk(n: int) -> Array:
	return range(BARANG["sepatu"].size()).filter(func(i: int) -> bool: return BARANG["sepatu"][i][5] == BARANG["sepatu"][n][5])

static func wakil_bentuk() -> Array:
	return range(1, 11).map(func(b: int) -> int: return range(BARANG["sepatu"].size()).filter(func(i: int) -> bool: return BARANG["sepatu"][i][5] == b)[0])

const BENTUK_GRATIS := [0, 1, 2, 3, 4, 9]      # menurut benih, Klasik, Rajut, Kilat, Kanvas, Kawung

static func bentuk_terbuka(b: int) -> bool:
	return b in BENTUK_GRATIS or range(BARANG["sepatu"].size()).any(func(i: int) -> bool: return BARANG["sepatu"][i][5] == b and punya("sepatu/%d" % i))

static func warna_terbuka(w: int) -> bool:
	return w < SEPATU_AWAL or range(BARANG["sepatu"].size()).any(func(i: int) -> bool: return w in BARANG["sepatu"][i].slice(2, 4) and punya("sepatu/%d" % i))

## Ada yang bisa dipakai selain baju cerita.
static func punya_baju() -> bool:
	return (rapikan()["barang"] as Array).any(func(id) -> bool: return String(id).get_slice("/", 0) in DI_BADAN)

## Pakaian dari toko dipakaikan ke pemain r, untuk di kampung dan di layar toko. t: hasil Data.tim_laga; coba: {"baju": 3} barang yang sedang dicoba.
static func busana(t: Dictionary, r: int, coba := {}) -> Dictionary:
	var ambil := func(k: String) -> int:
		return int(coba[k]) if coba.has(k) else (pakai(k) if pakai("ganti") == 1 or k == "tas" else 0)
	var o := t.duplicate()
	var hias: Dictionary = (t.get("hias", {}) as Dictionary).duplicate()
	var gk := r == 0
	var b: Array = BARANG["baju"][clampi(ambil.call("baju"), 0, BARANG["baju"].size() - 1)]
	if b.size() > 2:
		o["gk" if gk else "jersey"] = Color(b[2])
		o["aksen"] = Color(b[3])
		o["gk_celana" if gk else "celana"] = Color(b[4])
		o["gk_kaos" if gk else "kaos"] = Color(b[5])
		o["gk_motif" if gk else "motif"] = b[6]
		o["polos"] = 0
		hias["kilap"] = 1 if b.size() > 7 else 0
		hias["celana"] = 0
		hias["kaus"] = 0
	var kain := {}
	for it in [["celana", "Celana"], ["kaus", "Kaos kaki"]]:
		var c: Array = BARANG[it[0]][clampi(ambil.call(it[0]), 0, BARANG[it[0]].size() - 1)]
		if c.size() > 2:
			o[("gk_" if gk else "") + ("celana" if it[0] == "celana" else "kaos")] = Color(c[2])
			hias[it[0]] = c[4]
			kain[it[1]] = Color(c[3])
	o["hias"] = hias
	o["hias_warna"] = kain
	var d: Dictionary = (t["tampil"][r] as Dictionary).duplicate()
	if ambil.call("sepatu") > 0:
		d.merge(_tampil_sepatu(mini(ambil.call("sepatu"), BARANG["sepatu"].size()) - 1), true)
	elif kain.has("Kaos kaki") and int(d.get("kaki", 0)) > 0:
		d["kaki"] = 0
	if ambil.call("topi") > 0:
		d["topi"] = ambil.call("topi")
		d["bandana"] = 0
	if ambil.call("sarung") > 0:
		d["sarung"] = 1 + ambil.call("sarung")
		d["gelang"] = 0
	for i in BARANG["alat"].size():
		if ambil.call("alat%d" % i) > 0:
			d[BARANG["alat"][i][2]] = 1
	d["tas"] = ambil.call("tas")
	var orang: Array = (t["tampil"] as Array).duplicate()
	orang[r] = d
	o["tampil"] = orang
	return o

## Baju, celana, dan kaus kaki yang sedang dipakai dijadikan seragam timmu di pertandingan.
static func jadi_seragam(coba := {}) -> void:
	var t: Dictionary = busana(Data.tim_laga(Data.tim), 4, coba)
	for k in ["jersey", "aksen", "celana", "kaos"]:
		Data.tim[k] = (t[k] as Color).to_html(false)
	Data.tim["motif"] = int(t["motif"])
	Data.tim["hias"] = (Data.tim.get("hias", {}) as Dictionary).merged({"kilap": t["hias"].get("kilap", 0), "celana": t["hias"].get("celana", 0), "kaus": t["hias"].get("kaus", 0)}, true)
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
