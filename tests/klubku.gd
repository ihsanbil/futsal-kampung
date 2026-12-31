extends Node
## Uji pemilik klub: beli, karcis, sponsor, pelatih, membangun, naik dan turun liga, simpanan rusak, dan ekonomi seratus laga.
const Klubku = preload("res://scripts/klubku.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Melatih = preload("res://scripts/melatih.gd")
const Match = preload("res://scripts/match.gd")
const Lapangan = preload("res://scripts/field.gd")
var salah := 0

func cek(nama: String, ok: bool, isi = "") -> void:
	salah += int(not ok)
	print("  %s %s %s" % ["ok" if ok else "SALAH", nama, isi])

func _ready() -> void:
	seed(5)
	Settings.otomatis = false
	_beli()
	_uang()
	_sponsor()
	_liga()
	_ekonomi()
	_simpanan()
	await _laga()
	print("SELESAI salah=%d" % salah)
	get_tree().quit(salah)

func _beli() -> void:
	Data.jelajah = {"nama": 12}
	Data.koin = 5000
	cek("koin kurang: klub tidak terbeli", not Klubku.beli() and Data.koin == 5000 and not Klubku.ada())
	Data.koin = 6000
	cek("klub terbeli", Klubku.beli() and Data.koin == 800 and Klubku.ada() and not Klubku.beli())
	var nama := {}
	for t in 5:
		for i in range(1, 8):
			nama[Klubku.tim(t + 1, i)["nama"]] = true
			nama[Melatih.tim(t + 1, i)["nama"]] = true
			nama[Data.NAMA_LAWAN[t][i]] = true
	cek("nama klub grup C tidak kembar", nama.size() == 105, nama.size())
	var rumah := 0
	for l in Klubku.d()["laga"]:
		rumah += int(int(l["a"]) == 0)
	cek("empat laga kandang, tiga tandang", rumah == 4 and Klubku.d()["laga"].size() == 28)

func _uang() -> void:
	cek("laga pertama di kandang", Klubku.kandang() and Klubku.lapangan() == "gang")
	var n := Klubku.penonton()
	var k0 := Data.koin
	var o := Klubku.catat([3, 1])
	cek("karcis dikurangi upah", o["penonton"] == n and n <= 45 and o["karcis"] == n * 2 and Data.koin == k0 + int(o["bersih"]) and o["upah"] >= 10, [o["penonton"], o["karcis"], o["upah"], o["bersih"]])
	cek("menang menambah ramai", o["ramai"] > o["ramai0"])
	o = Klubku.catat([0, 2])
	cek("tandang: tidak ada karcis, tetap bayar upah", not o["kandang"] and o["karcis"] == 0 and o["bersih"] == -int(o["upah"]) and o["ramai"] < o["ramai0"])
	cek("karcis mahal, peminat berkurang", Klubku.peminat(5) < Klubku.peminat(3) and Klubku.peminat(3) < Klubku.peminat(1))
	Data.koin = 3
	Klubku.d()["laga"] = Klubku.jadwal()
	Klubku.catat([1, 1])
	Data.koin = 3
	var r := Hidup.nama()
	o = Klubku.catat([1, 1])
	cek("upah nunggak: koin tidak minus, Nama turun", Data.koin == 0 and o.get("nunggak", false) and Hidup.nama() == r - 1)

func _sponsor() -> void:
	Data.jelajah = {"nama": 10}
	Data.koin = 20000
	Klubku.beli()
	cek("Bu Ratna dan Mak Yati mau, Mas Bejo belum kenal", Klubku.ajak_sponsor("es") and Klubku.ajak_sponsor("warung") and not Klubku.ajak_sponsor("bengkel") and not Klubku.ajak_sponsor("es"))
	Data.jelajah["nama"] = 60
	cek("tempat spanduk penuh", Klubku.alasan_tidak_sponsor("bengkel") != "" and Klubku.bangun("tribun") and Klubku.ajak_sponsor("bengkel"), Klubku.kapasitas())
	cek("spanduk tampil di lapangan", Klubku.rupa()["spanduk"].size() == 3 and int(Klubku.rupa()["tribun"]) == 1)
	var o := {}
	for i in 5:
		o = Klubku.catat([2, 0] if i == 0 else [0, 1])
	cek("Bu Ratna puas dan memberi bonus, dua lainnya pergi", o["senang"] == ["es"] and o["pergi"].size() == 2 and o["bonus"] == 80 and Klubku.bersponsor("es") and not Klubku.bersponsor("warung"), [o["senang"], o["pergi"]])
	cek("pelatih digaji menurut Nama", Klubku.gaji_pelatih("basri") and Klubku.mutu_pelatih() > 0.05 and Klubku.perkiraan()[1] == Klubku.upah() + 52)

func _liga() -> void:
	for arah in [1, -1]:
		Data.jelajah = {"nama": 30}
		Data.koin = 9000
		Klubku.beli()
		Klubku.d()["tingkat"] = 2
		Klubku.d()["laga"] = Klubku.jadwal()
		var o := {}
		while not Klubku.berikut().is_empty():
			o = Klubku.catat([9, 0] if arah > 0 else [0, 9])
		cek("musim selesai, peringkat %d" % int(o["musim"]), o["arah"] == arah and Klubku.arah() == arah and Klubku.d()["fase"] == "akhir" and (int(o["hadiah"]) == 1000 if arah > 0 else int(o["hadiah"]) == 0))
		Klubku.musim_baru()
		cek("naik atau turun liga", int(Klubku.d()["tingkat"]) == 2 + arah and Klubku.pekan() == 1 and int(Klubku.d()["musim"]) == 2)
		cek("pialanya tersimpan", Klubku.d()["piala"].size() == int(arah > 0))

## Robot pemilik: menyimpan hasil undian, memasang sponsor yang mau, membangun kalau uangnya ada.
func _ekonomi() -> void:
	Data.jelajah = {"nama": 15}
	Data.koin = Klubku.HARGA_KLUB + 300
	Klubku.beli()
	Klubku.gaji_pelatih("damar")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var habis := 0
	var kapan := {}
	var terendah := 99999
	for n in 100:
		if Klubku.d()["fase"] == "akhir":
			Klubku.musim_baru()
		for k in Klubku.SPONSOR:
			Klubku.ajak_sponsor(k)
		for k in ["tribun", "lantai", "papan", "lampu"]:
			var t := Klubku.tahap(k)
			if not t.is_empty() and Data.koin > int(t[1]) + 150 and Klubku.bangun(k):
				habis += int(t[1])
				kapan["%s%d" % [k, Klubku.bangunan(k)]] = n
		Klubku.catat(Klubku.undi(rng))
		terendah = mini(terendah, Data.koin)
	cek("seratus laga tanpa bangkrut", terendah > 0, terendah)
	cek("bangunan pertama dalam 30 laga, semuanya tidak langsung lunas", not kapan.is_empty() and kapan.values().min() <= 30 and kapan.values().max() > 30, [kapan, Data.koin, Klubku.d()["tingkat"], Hidup.nama()])

func _simpanan() -> void:
	var a := JSON.stringify(Klubku.rapikan(JSON.parse_string(JSON.stringify(Klubku.d()))))
	cek("simpanan pulang utuh", a == JSON.stringify(Klubku.rapikan(JSON.parse_string(a))) and int(JSON.parse_string(a)["tingkat"]) == int(Klubku.d()["tingkat"]) and JSON.parse_string(a)["bangun"]["tribun"] == Klubku.bangunan("tribun"))
	for x in [null, 3, {}, {"bangun": 4}]:
		cek("bukan klub", Klubku.rapikan(x).is_empty())
	var o := Klubku.rapikan({"bangun": {"tribun": 99, "lantai": "x"}, "tingkat": -4, "karcis": 1e99, "sponsor": {"es": 4, "warung": {"sisa": "a"}, "curang": {}}, "pelatih": 7, "laga": [1], "kas": [2, {"skor": 1}], "piala": 9, "ramai": -5, "fase": "akhir"})
	Data.jelajah["klubku"] = o
	cek("simpanan rusak tetap klub yang sah", o["bangun"]["tribun"] == 3 and o["bangun"]["lantai"] == 0 and o["tingkat"] == 1 and o["sponsor"].keys() == ["warung"] and o["fase"] == "liga" and Klubku.pekan() == 1 and Klubku.penonton() > 0)

## Laga kandang sungguhan lewat main.gd: main sendiri dan dari pinggir lapangan, lapangannya sudah dibangun.
func _laga() -> void:
	Data.jelajah = {"nama": 40}
	Data.koin = 9000
	Data.awal_selesai = true
	Klubku.beli()
	Klubku.d()["bangun"] = {"lantai": 2, "tribun": 3, "lampu": 1, "papan": 1}
	for k in ["es", "warung", "bengkel", "olahraga"]:
		Klubku.ajak_sponsor(k)
	Klubku.gaji_pelatih("wulan")
	var a = load("res://scenes/main.tscn").instantiate()
	add_child(a)
	await get_tree().process_frame
	for cara in ["main", "pinggir"]:
		Klubku.d()["laga"] = Klubku.jadwal()
		var koin := Data.koin
		a.main_klubku(cara)
		for i in 400:
			await get_tree().process_frame
			if a._match != null:
				break
		var m = a._match
		cek("%s: laganya mulai di kandang" % cara, m != null and not Lapangan.markas.is_empty() and Lapangan.Markas._tulisan.size() == 4 and (m.pinggir != null) == (cara == "pinggir"))
		if m == null:
			return
		for x in a.get_children():      # layar pembuka: ketuk untuk mulai
			if x.has_method("_akhiri"):
				x._akhiri()
		m.auto = cara == "main"
		m.half_time = 14.0
		m.clock = 14.0
		var n := 0
		while is_instance_valid(m) and not m._ended and n < 24000:
			n += 1
			if m.state == "babak" or m.papan != null and not m._ended:
				m.lanjutkan()
			if m.pinggir != null and not m.pinggir.tanya.is_empty():
				m.pinggir.jawab(0)
			await get_tree().physics_frame
		cek("%s: laganya selesai dan tercatat" % cara, m._ended and Klubku.pekan() == 2 and Klubku.d()["kas"].size() > 0, [m.state, m.score, n, Data.koin - koin])
		cek("%s: papan skornya mengikuti laga" % cara, String(Lapangan.Markas._tulisan[2].text) == "%d  %d" % [m.score[0], m.score[1]])
	a.queue_free()
	await get_tree().process_frame
