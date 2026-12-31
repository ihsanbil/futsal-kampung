extends Node3D
## Karier bebas di Jelajah Kampung: Nama dan gaji, liga lewat pelatih, etalase (coba, beli, cat, jual), memanggil
## kendaraan sendiri, simpanan garasi, nomor kendaraan di jaringan, dan ngojek dari jemput sampai dibayar.
const Jelajah = preload("res://scripts/jelajah.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
const Melatih = preload("res://scripts/melatih.gd")
const Klubku = preload("res://scripts/klubku.gd")
const Motor = preload("res://scripts/motor.gd")
var gagal := 0
var j

func _cek(b: bool, t: String) -> void:
	print("%s %s" % ["ok   " if b else "GAGAL", t])
	gagal += int(not b)

func _tunggu(cb: Callable, batas: float) -> float:
	var t := 0.0
	while t < batas and not cb.call():
		await get_tree().process_frame
		t += 1.0 / 60.0
	return t

func _baru(isi := {}) -> void:
	if j != null:
		j.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Data.jelajah = isi
	j = Jelajah.new()
	add_child(j)
	for i in 3:
		await get_tree().process_frame

func _ready() -> void:
	Settings.quality = 0
	Settings.otomatis = false
	Data.awal_selesai = true
	Data.koin = 200
	Data.legenda = {}
	_angka()
	_nomor()
	await _baru({"nama": 5})
	await _pelatih()
	await _melatih()
	await _klub()
	await _toko()
	await _panggil()
	await _ngojek()
	await _simpanan()
	print("SELESAI gagal=%d" % gagal)
	get_tree().paused = false
	get_tree().quit(1 if gagal > 0 else 0)

func _res(a: int, b: int, nilai := 7.0) -> Dictionary:
	return {"skor": [a, b], "aku": {"terbaik": 0, "nilai": nilai, "merah": 0}}

func _angka() -> void:
	Data.jelajah = {"nama": 28}
	var h := Hidup.sesudah_liga(_res(3, 1, 8.0), {"tugas": true}, 1, false)
	_cek(Hidup.nama() == 30 and h["nama"] == 2, "Nama berhenti di puncak Liga Gang (30)")
	_cek(h["gaji"] == roundi(20 * 1.3), "gaji Liga Gang ikut Nama: %d koin" % h["gaji"])
	Hidup.sesudah_liga(_res(3, 1, 8.0), {}, 2, true)
	_cek(Hidup.nama() == 39, "juara di liga berikutnya: Nama %d" % Hidup.nama())
	for i in 3:
		h = Hidup.sesudah_liga(_res(0, 1, 5.0), {}, 2, false)
	_cek(h["nama"] == -2 and Hidup.nama() == 37, "kalah tiga kali beruntun menurunkan Nama")
	_cek(Hidup.tambah(3) == 0, "ujian kampung tidak menaikkan yang sudah terkenal")

func _nomor() -> void:
	var sudah := {}
	for id in Hidup.KENDARAAN:
		for c in (Hidup.KENDARAAN[id]["cat"] as Array).size():
			var n := Hidup.nomor(id, c)
			_cek(n > 0 and n < 32 and not sudah.has(n) and Hidup.dari_nomor(n) == [id, c], "nomor jaringan %s cat %d: %d" % [id, c, n])
			sudah[n] = true
	_cek(Hidup.dari_nomor(0)[0] == "sepeda" and Hidup.dari_nomor(31)[0] == "sepeda", "nomor tidak dikenal jadi sepeda")

func _pelatih() -> void:
	var s = j.cari("Pelatih Surya")
	_cek(s != null and j.karier.pelatih_menunggu(), "pelatih menunggu di gang")
	j.pindah(Vector2(s.global_position.x, s.global_position.z - 1.4), Vector2(0, 1))
	await _tunggu(func() -> bool: return j.sasaran() == s, 2.0)
	_cek(j.sasaran() == s, "pelatih bisa diajak bicara")
	j.bicara_dengan(s)
	j.pilih("liga_klub")
	_cek(j.karier._klub.size() == 3, "tiga klub ditawarkan")
	j.pilih("liga_gabung%d" % j.karier._klub[0])
	_cek(Legenda.ada() and int(Legenda.aku()["umur"]) == 16, "karier liga dimulai dari kampung, umur 16")
	_cek(Hidup.nama() == 5, "Nama dari kampung terbawa")
	var ke := [""]
	j.keluar.connect(func(t: String) -> void: ke[0] = t)
	j.pilih("liga_main")
	await _tunggu(func() -> bool: return ke[0] != "", 3.0)
	_cek(ke[0] == "liga", "berangkat ke laga liga")
	Perjalanan.kabar = {"liga": {"menang": true, "juara": false, "nilai": 8.0, "gaji": 24, "nama": 3}}
	await _baru(Data.jelajah)
	s = j.cari("Pelatih Surya")
	_cek(j.flat_dist(j.me.global_position, s.global_position) < 4.0 and s.bicara != "", "pulang laga: pelatih menyambut")
	_cek(Perjalanan.kabar.is_empty(), "sambutannya sekali saja")

func _isi(p: String) -> bool:
	return j.pilihan.any(func(x: Array) -> bool: return x[1] == p)

func _melatih() -> void:
	# lewat Pak RT: tiga klub gang, lalu berangkat
	await _baru({"nama": 12})
	var rt = j.cari("Pak RT Broto")
	_cek(rt != null and not j.hud._penting(rt), "Pak RT ada, belum ada urusan melatih")
	j.pindah(Vector2(rt.global_position.x, rt.global_position.z) + Vector2(0, -1.6), Vector2(0, 1))
	await _tunggu(func() -> bool: return j.sasaran() == rt, 1.0)
	j.bicara_dengan(rt)
	_cek(_isi("latih_tanya"), "Pak RT menawarkan jadi pelatih")
	j.pilih("latih_tanya")
	_cek(j.pilihan.size() == 4 and String(j.pilihan[0][1]).begins_with("latih_gabung1"), "tiga klub Liga Gang mencari pelatih")
	j.pilih(j.pilihan[1][1])
	_cek(Melatih.ada() and not Melatih.asisten() and _isi("latih_main"), "jadi pelatih %s" % Melatih.timku()["nama"])
	var ke := [""]
	j.keluar.connect(func(t: String) -> void: ke[0] = t)
	j.pilih("latih_main")
	await _tunggu(func() -> bool: return ke[0] != "", 3.0)
	_cek(ke[0] == "melatih", "berangkat melatih")
	# pulang: Pak RT menyambut, pemain yang duduk terus mau bicara
	var isi: Dictionary = Data.jelajah
	for w in 3:
		Perjalanan.kabar = {"melatih": Melatih.catat({"skor": [2, 1]}, {0: 1.0, 1: 1.0, 2: 1.0, 3: 1.0, 4: 1.0}, -1, 0)}
	await _baru(isi)
	rt = j.cari("Pak RT Broto")
	_cek(j.flat_dist(j.me.global_position, rt.global_position) < 4.0 and rt.bicara != "", "pulang melatih: Pak RT menyambut")
	_cek(j.hud._penting(rt), "Pak RT menandai laga berikutnya")
	var orang: Array = j.orang.filter(func(x) -> bool: return x.has_meta("kecewa"))
	_cek(orang.size() == 1 and j.flat_dist(orang[0].global_position, rt.global_position) < 6.0, "pemain yang kecewa menunggu di dekat balai")
	if orang.size() == 1:
		var i := int(orang[0].get_meta("kecewa"))
		var h := Melatih.hati(i)
		j.selesai_bicara()
		j.bicara_dengan(orang[0])
		_cek(_isi("latih_janji") and _isi("latih_bukti") and _isi("latih_tim"), "tiga cara menjawabnya")
		j.pilih("latih_janji")
		_cek(Melatih.hati(i) > h + 15.0 and Melatih.mau_bicara() != i, "dijanjikan main: hatinya naik")
		j.selesai_bicara()
	# asisten lewat Pelatih Surya
	j.bicara_dengan(rt)
	j.pilih("latih_tanya")
	j.pilih("latih_stop")
	j.pilih("latih_yakin")
	_cek(not Melatih.ada(), "berhenti melatih")
	j.selesai_bicara()
	var s = j.cari("Pelatih Surya")
	j.bicara_dengan(s)
	_cek(_isi("latih_tanya"), "Pelatih Surya butuh asisten")
	j.pilih("latih_tanya")
	j.pilih("latih_asisten")
	_cek(Melatih.asisten() and int(Melatih.d()["klub"]) == Melatih.SURYA, "jadi asisten Pelatih Surya")
	j.selesai_bicara()
	Data.jelajah.erase("melatih")
	await _baru({"nama": 5})

## Beli klub gang dari Pak Haji Darmo, cari sponsor, lalu berangkat main di kandang.
func _klub() -> void:
	Data.koin = 7000
	await _baru({"nama": 16})
	var h = j.cari("Pak Haji Darmo")
	_cek(j.hud._penting(h), "Pak Haji mencari penerus klub")
	j.bicara_dengan(h)
	_cek(_isi("klub_tanya"), "Pak Haji bisa ditanya soal klub gang")
	j.pilih("klub_tanya")
	_cek(_isi("klub_beli"), "klubnya ditawarkan")
	j.pilih("klub_beli")
	_cek(Klubku.ada() and Data.koin == 7000 - Klubku.HARGA_KLUB and _isi("klub_kantor"), "klub terbeli")
	j.selesai_bicara()
	for it in [["Bu Ratna", "es"], ["Mak Yati", "warung"]]:
		var p = j.cari(it[0])
		j.bicara_dengan(p)
		_cek(_isi("klub_sponsor"), "%s bisa diajak bicara soal spanduk" % it[0])
		j.pilih("klub_sponsor")
		j.pilih("klub_pasang")
		_cek(Klubku.bersponsor(it[1]), "%s memasang spanduk" % it[0])
		j.selesai_bicara()
	var e = j.cari("Ko Hendra")
	j.bicara_dengan(e)
	j.pilih("klub_sponsor")
	_cek(not _isi("klub_pasang"), "Ko Hendra menunggu Namamu naik")
	j.selesai_bicara()
	var ke := [""]
	j.keluar.connect(func(t: String) -> void: ke[0] = t)
	j.bicara_dengan(h)
	j.pilih("klub_tanya")
	_cek(_isi("klub_main") and _isi("klub_pinggir"), "bisa main sendiri atau dari pinggir lapangan")
	j.pilih("klub_main")
	await _tunggu(func() -> bool: return ke[0] != "", 3.0)
	_cek(ke[0] == "klubku_main", "berangkat main di kandang")
	# pulang: Pak Haji menyambut, tribun yang baru dibangun berdiri dan padat
	Klubku.d()["bangun"]["tribun"] = 3
	Perjalanan.kabar = {"klubku": Klubku.catat([3, 1])}
	await _baru(Data.jelajah)
	h = j.cari("Pak Haji Darmo")
	_cek(j.flat_dist(j.me.global_position, h.global_position) < 4.0 and h.bicara != "", "pulang dari laga: Pak Haji menyambut")
	var padat := 0
	for d in j.find_children("*", "StaticBody3D", true, false):
		if absf(d.global_position.x + 17.5) < 0.2 and d.global_position.z < -13.0 and d.global_position.z > -17.0:
			padat += 1
	_cek(padat == 1, "tribunnya tidak bisa ditembus")
	Data.jelajah.erase("klubku")
	await _baru({"nama": 5})

func _toko() -> void:
	Data.legenda = {}
	Data.koin = 10000
	Data.jelajah["nama"] = 10
	j.pindah(Vector2(46, 51), Vector2(0, -1))
	j.karier.buka_toko("dealer")
	var e = j.hud._papan
	_cek(get_tree().paused and e != null, "etalase dealer terbuka")
	_cek(e._isi == ["skuter", "skuter_mewah", "skuter_besar"], "isinya tiga motor")
	e.pajang("skuter_mewah", 0)
	e.jalankan("beli")
	_cek(Hidup.garasi().is_empty() and Data.koin == 10000, "belum cukup terkenal: tidak terbeli")
	e.pajang("skuter", 2)
	e.jalankan("coba")
	_cek(not get_tree().paused and j.me.naik is Motor and not j.karier.coba.is_empty(), "mencoba skuter")
	j.karier.coba["t"] = 0.05
	await _tunggu(func() -> bool: return j.karier.toko != "", 4.0)
	_cek(j.karier.toko == "dealer" and j.me.naik == null and Hidup.garasi().is_empty(), "waktu habis: kembali ke etalase")
	e = j.hud._papan
	_cek(e.id() == "skuter" and e.cat == 2, "motor dan cat yang tadi masih dipajang")
	e.jalankan("beli")
	_cek(Data.koin == 5200 and Hidup.garasi() == [["skuter", 2]], "skuter terbeli 4.800 koin")
	_cek(j.me.naik is Motor and j.me.naik.has_meta("milik") and j.karier.toko == "", "langsung dinaiki")
	j.turun()
	await _tunggu(func() -> bool: return false, 0.4)
	Data.legenda = {"aku": {"umur": 16}}
	_cek(not Legenda.ada() or Hidup.halangan("bebek") != "", "umur 16 belum boleh beli motor")
	Data.legenda = {}
	j.karier.buka_toko("bengkel")
	e = j.hud._papan
	e.pajang("sepeda", 3)
	e.jalankan("beli")
	_cek(Hidup.garasi()[0] == ["sepeda", 3] and Data.koin == 4800, "sepeda terbeli")
	j.turun()
	j.karier.buka_toko("bengkel")
	e = j.hud._papan
	e.pajang("sepeda", 0)
	e.jalankan("cat")
	_cek(Hidup.garasi()[0] == ["sepeda", 0] and Data.koin == 4740, "dicat ulang 60 koin")
	e.jalankan("jual")
	_cek(Hidup.punya("sepeda") == 0, "sekali tekan belum menjual")
	e.jalankan("jual")
	_cek(Hidup.punya("sepeda") < 0 and Data.koin == 4980 and not j.ramai.milik.has("sepeda"), "terjual 240 koin")
	e.jalankan("tutup")
	_cek(not get_tree().paused and j.karier.toko == "", "etalase ditutup")

func _panggil() -> void:
	for di in [Vector2(-54, 0), Vector2(20, -30), Vector2(-30, 50)]:
		j.pindah(di, Vector2(0, 1))
		await _tunggu(func() -> bool: return false, 0.2)
		j.karier.panggil("skuter")
		var b = j.ramai.milik["skuter"]
		var d: float = j.flat_dist(b.global_position, j.me.global_position)
		_cek(d < 7.0 and d > 0.7, "skuter datang ke %s, %.1f m" % [di, d])
	var m = j.ramai.milik["skuter"]
	j.pindah(Vector2(m.global_position.x + 0.9, m.global_position.z), Vector2.LEFT)
	await _tunggu(func() -> bool: return j.sasaran() == m, 2.0)
	_cek(j.sasaran() == m, "motor sendiri didahulukan")

func _ngojek() -> void:
	var o = j.karier.ojek
	var k0: int = Data.koin
	var t = j.cari("Bang Togar")
	j.pindah(Vector2(t.global_position.x, t.global_position.z) + Vector2(1.2, 0), Vector2.LEFT)
	j.bicara_dengan(t)
	_cek(j._pilihan_biasa(t).any(func(x: Array) -> bool: return x[1] == "ojek_mulai"), "Bang Togar menawarkan ngojek")
	j.pilih("ojek_mulai")
	_cek(o.jalan(), "mulai ngojek")
	if j.me.naik == null:
		j.naiki(j.ramai.milik["skuter"])
	await _tunggu(func() -> bool: return o.tahap == "jemput", 2.0)
	_cek(o.tahap == "jemput" and o.orang != null, "ada yang memesan: %s" % o.teks())
	_cek(o._asal.distance_to(o._ke) > 110.0, "tujuannya tidak terlalu dekat")
	j.me.global_position = Vector3(o._asal.x, 0, o._asal.y) + Vector3(1.6, 0, 0)
	j.me.naik.laju = 0.0
	await _tunggu(func() -> bool: return o.tahap == "antar", 2.0)
	_cek(o.tahap == "antar" and o.orang.naik != null, "penumpangnya naik: %s" % o.teks())
	await _tunggu(func() -> bool: return j.hud.peta.tuju != null, 1.0)
	_cek(j.hud.peta.tuju != null, "radar menunjukkan jalannya")
	var p = o.orang
	j.me.global_position = Vector3(o._ke.x, 0, o._ke.y) + Vector3(1.0, 0, 0)
	await _tunggu(func() -> bool: return o.tahap == "jeda", 2.0)
	_cek(o.antaran == 1 and Data.koin == k0 + o.dapat and o.dapat >= o.ongkos, "sampai, dibayar %d koin (ongkos %d)" % [o.dapat, o.ongkos])
	_cek(int(Data.jelajah["ojek"]) == 1 and p.naik == null and p in j.orang, "penumpangnya turun")
	await _tunggu(func() -> bool: return o.tahap == "jemput", 5.0)
	_cek(o.tahap == "jemput", "pesanan berikutnya masuk")
	j.turun()
	o._turun_t = 100.0
	await _tunggu(func() -> bool: return not o.jalan(), 1.0)
	_cek(not o.jalan() and j.hud.peta.tuju == null, "turun lama: selesai ngojek")

func _simpanan() -> void:
	Data.jelajah["garasi"] = [["skuter", 9], ["roket", 1], ["skuter", 1], "x", ["gunung", 0]]
	var r: Dictionary = Perjalanan.rapikan(Data.jelajah.duplicate(true))
	_cek(r["garasi"] == [["skuter", 3], ["gunung", 0]], "garasi dari simpanan dirapikan")
	_cek(int(r["nama"]) == 10 and int(r["ojek"]) == 1, "Nama dan hitungan ojek tersimpan")
	await _baru(r)
	_cek(j.ramai.milik.has("skuter") and j.ramai.milik.has("gunung"), "kendaraan menunggu di rumah sesudah game dibuka lagi")
