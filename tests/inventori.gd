extends Node
## Pemain dari Kartu Pahlawan: jadi pemain sungguhan di skuad atau inventori, nilainya sama
## dengan kartunya, kartu lama ikut masuk, pindah tempat tanpa ada yang hilang, tidak bisa dijual,
## bertahan sesudah disimpan, dan benar benar turun ke lapangan.
const Inventori = preload("res://scripts/inventori.gd")
const Bursa = preload("res://scripts/bursa.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Foto = preload("res://scripts/foto_kartu.gd")
const MabarSkrip = preload("res://scripts/mabar.gd")
const App = preload("res://scripts/main.gd")
var salah := 0

func _cek(ok: bool, t: String) -> void:
	print("INVENTORI: ", "" if ok else "GAGAL ", t)
	salah += int(not ok)

## Isi gacha bawaan server, dibaca dari kodenya supaya tidak ada daftar kedua.
func _kartu() -> Array:
	var out := []
	var r := RegEx.create_from_string("kartu\\(\"([^\"]+)\",\"([^\"]+)\",\"([^\"]+)\",(\\d+),\"([^\"]+)\",\"([^\"]+)\".*\\[([\\d,]+)\\]\\)")
	for m in r.search_all(FileAccess.get_file_as_string("res://server-online/src/fitur.js")):
		var s := m.get_string(7).split(",")
		out.append({"id": m.get_string(1), "nama": m.get_string(2), "tingkat": m.get_string(3), "rating": int(m.get_string(4)), "posisi": m.get_string(5), "klubId": m.get_string(6), "negara": "Arunika",
			"statistik": {"lari": int(s[0]), "tembak": int(s[1]), "oper": int(s[2]), "gocek": int(s[3]), "jaga": int(s[4]), "fisik": int(s[5])}})
	return out

func _semua() -> Array:
	return Inventori.skuad() + Inventori.daftar()

func _foto(nama: String) -> void:
	if OS.get_environment("FOTO") == "":
		return
	for i in 60:      # sampai semua wajah selesai dipotret
		await get_tree().process_frame
		if i > 2 and preload("res://scripts/potret.gd")._antre.is_empty():
			break
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("FOTO"), nama])

func _teks(n: Node) -> String:
	return "\n".join(n.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text))

func _tombol(n: Node, t: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and (b.text == t or b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.to_lower() == t.to_lower())):
			return b
	return null

func _ready() -> void:
	seed(3)
	get_tree().create_timer(50.0 if OS.get_environment("FOTO") == "" else 220.0, true, false, true).timeout.connect(func() -> void:
		print("INVENTORI GAGAL: berhenti di tengah")
		get_tree().quit(1))
	get_viewport().disable_3d = true      # pemain di menu punya ruang gambar sendiri
	if OS.get_environment("FOTO") != "":
		Settings.grafis = 0      # perender lunak: gambar ringan sudah cukup untuk memeriksa tata letak
	Data.tim = Skuad.lengkap(Data.tim_awal())
	Data.klub.erase("inventori")
	Data.awal_selesai = true
	var isi := _kartu()
	_cek(isi.size() == 40, "%d kartu bawaan terbaca" % isi.size())
	var meleset := isi.filter(func(x: Dictionary) -> bool:
		var p := Inventori.dari_kartu(x)
		return absi(Skuad.nilai(p, Bursa.peran(p)) - int(x["rating"])) > 1)
	_cek(meleset.is_empty(), "nilai pemain sama dengan nilai kartunya, meleset %s" % str(meleset.map(func(x: Dictionary) -> String: return x["id"])))
	# buka kartu satu per satu: dua masuk cadangan, sisanya inventori, yang sama tidak dobel
	_cek(Inventori.terima(isi[0]) == "tim" and Inventori.terima(isi[3]) == "tim", "skuad longgar: langsung masuk cadangan")
	_cek(Inventori.terima(isi[1]) == "inventori" and Inventori.terima(isi[1]) == "", "skuad penuh: masuk inventori, tidak dobel")
	_cek(Inventori.skuad().size() == 12 and Inventori.daftar().size() == 1 and Inventori.letak("dipo-wira") == "tim" and Inventori.letak("kartika-rara") == "inventori", "letaknya tercatat")
	_cek(Inventori.terima({"id": "seragam-emas", "nama": "Seragam Emas", "tingkat": "epik", "jenis": "seragam"}) == "" and Inventori.letak("seragam-emas") == "", "barang selain pemain tidak jadi pemain")
	# kartu yang sudah lama dimiliki
	var id_semua := isi.map(func(x: Dictionary) -> String: return x["id"])
	_cek(Inventori.selaras(id_semua.slice(0, 20), isi) == 17 and Inventori.selaras(id_semua.slice(0, 20), isi) == 0, "kartu lama ikut masuk sekali saja")
	var orang := _semua().size()
	# pindah tempat: tidak ada yang hilang atau berlipat
	var i := Inventori.skuad().find_custom(func(p: Dictionary) -> bool: return p.get("kartu", "") == "dipo-wira")
	var lama := Inventori.jadikan_inti(i)
	_cek(Inventori.skuad()[4]["kartu"] == "dipo-wira" and is_same(Inventori.skuad()[i], lama), "cadangan jadi inti, yang lama jadi cadangan")
	i = Inventori.daftar().find_custom(func(p: Dictionary) -> bool: return p.get("kartu", "") == "gerbang-fajar")
	var keluar := Inventori.masukkan(i, true)
	_cek(Inventori.skuad()[0].get("kartu", "") == "gerbang-fajar" and not keluar.is_empty() and Inventori.skuad().size() == 12, "kiper kartu jadi inti, %s menyingkir" % keluar.get("nama", "?"))
	_cek(_semua().size() == orang, "jumlah orang tetap %d" % _semua().size())
	var no := Inventori.skuad().map(func(p: Dictionary) -> int: return int(p["nomor"]))
	_cek(no.all(func(n: int) -> bool: return n > 0 and no.count(n) == 1), "nomor punggung tidak kembar")
	# batas: kiper terakhir dan skuad minimal
	while Inventori._kiper(Inventori.skuad()) > 1:
		Inventori.simpan(range(12).filter(func(x: int) -> bool: return x < Inventori.skuad().size() and Bursa.peran(Inventori.skuad()[x]) == 0)[-1])
	_cek(Inventori.alasan_tidak_simpan(0) != "" and not Inventori.simpan(0), "kiper terakhir tidak bisa disimpan")
	while Inventori.skuad().size() > 8:
		Inventori.simpan(Inventori.skuad().size() - 1 if Bursa.peran(Inventori.skuad()[-1]) != 0 else 5)
	_cek(not Inventori.simpan(3) and _semua().size() == orang, "skuad paling sedikit delapan, tidak ada yang hilang")
	# pilih terbaik dari semuanya
	var rata := Skuad.rata(Data.tim)
	Inventori.terbaik()
	_cek(Inventori.skuad().size() == 12 and Skuad.rata(Data.tim) > rata + 10 and Inventori._kiper(Inventori.skuad()) == 2 and _semua().size() == orang, "pilihkan terbaik: rata rata %d ke %d" % [rata, Skuad.rata(Data.tim)])
	_cek(Inventori.terbaik() == 0, "pilihan kedua tidak mengubah apa pun")
	# tidak bisa dijual: kartunya tetap milikmu, jadi koinnya akan tidak habis habis
	i = Inventori.skuad().find_custom(func(p: Dictionary) -> bool: return p.has("kartu"))
	var koin := Data.koin
	_cek(Bursa.alasan_tidak_jual(i) != "" and Bursa.jual(i) == 0 and Data.koin == koin, "pemain kartu tidak bisa dijual")
	# simpan lalu muat, dengan sampah di dalamnya
	var teks := JSON.stringify(Data.isi_simpan())
	_cek(teks.length() < 60000, "simpanan %d huruf, di bawah batas server 64 KB" % teks.length())
	var d: Dictionary = JSON.parse_string(teks)
	d["klub"]["inventori"].append_array([5, "x", {"nama": "tanpa mampu"}, null])
	_cek(Data.terapkan_simpan(d) and _semua().size() == orang and Inventori.letak("kartika-rara") != "", "utuh sesudah dimuat, sampah dibuang")
	_cek(Inventori.selaras(id_semua.slice(0, 20), isi) == 0, "sesudah dimuat kartunya masih dikenali")
	# semua empat puluh kartu pun muat
	Inventori.selaras(id_semua, isi)
	teks = JSON.stringify(Data.isi_simpan())
	_cek(_semua().size() == orang + 20 and teks.length() < 62000, "empat puluh kartu: %d orang, %d huruf" % [_semua().size(), teks.length()])
	# laga online: angka dan wajah sampai utuh ke lawan
	Inventori.terbaik()
	var tim := Data.tim_laga(Data.tim)
	var salam := MabarSkrip.bungkus_salam(MabarSkrip.VERSI, tim)
	var mulai := MabarSkrip.bungkus_mulai({"tim": [tim, tim], "lapangan": "arena"})
	var b := StreamPeerBuffer.new()
	b.data_array = salam
	b.seek(2)
	var sampai := MabarSkrip.rapikan(MabarSkrip.buka_tim(b))
	_cek(salam.size() <= 1024 and mulai.size() <= 1024 and sampai["pemain"][4]["mampu"] == tim["pemain"][4]["mampu"] and sampai["pemain"][4]["wajah"] == tim["pemain"][4]["wajah"], "sampai utuh ke lawan online (%d dan %d bait)" % [salam.size(), mulai.size()])
	# layar Tim saya
	var app = App.new()
	add_child(app)
	await get_tree().process_frame
	app.mode = "offline"
	app.LAYAR["tim"].pilih_kartu("dipo-wira")
	app.show_screen("tim")
	await get_tree().create_timer(0.5).timeout
	_cek(Data.tim["pemain"][app._orang]["kartu"] == "dipo-wira" and app.LAYAR["tim"]._inv == -1, "layar tim memilih kartu yang diminta")
	_cek(_teks(app).contains("Inventori, %d pemain" % Inventori.daftar().size()), "daftar inventori tampil")
	await _foto("1_skuad")
	var kiper_inv: String = Inventori.daftar().filter(func(p: Dictionary) -> bool: return p.has("kartu"))[0]["kartu"]
	app.LAYAR["tim"].pilih_kartu(kiper_inv)
	app.show_screen("tim")
	await get_tree().create_timer(0.5).timeout
	_cek(app.LAYAR["tim"]._inv >= 0 and _tombol(app, "Masukkan ke cadangan") != null, "pemain inventori bisa dipilih")
	var terlihat: bool = app._screen.find_children("*", "ScrollContainer", true, false).any(func(g: ScrollContainer) -> bool: return not g.is_queued_for_deletion() and g.scroll_vertical > 300)
	_cek(terlihat, "daftar menggulir ke pemain yang dipilih")
	await _foto("2_inventori")
	_tombol(app, "Jadikan inti").pressed.emit()
	await get_tree().create_timer(0.4).timeout
	_cek(Data.tim["pemain"].slice(0, 5).any(func(p: Dictionary) -> bool: return p.get("kartu", "") == kiper_inv), "tombol Jadikan inti memasangnya")
	await _foto("3_jadi_inti")
	_tombol(app, "Ke inventori").pressed.emit()
	await get_tree().create_timer(0.4).timeout
	_cek(app.LAYAR["tim"]._inv >= 0 and Inventori.letak(kiper_inv) == "inventori", "tombol Ke inventori menyimpannya")
	_tombol(app, "Pilihkan terbaik").pressed.emit()
	await get_tree().create_timer(0.4).timeout
	_cek(Skuad.rata(Data.tim) >= 85, "tombol Pilihkan terbaik: rata rata %d" % Skuad.rata(Data.tim))
	await _foto("4_terbaik")
	app.LAYAR["transfer"]._kini = 3
	app.LAYAR["transfer"]._pilih = "kamu/4"
	app.show_screen("transfer")
	await get_tree().create_timer(0.3).timeout
	_cek(_teks(app).contains("tidak bisa dijual"), "layar Jual menjelaskan kenapa tidak bisa dijual")
	await _foto("5_jual")
	if OS.get_environment("FOTO") != "":
		return get_tree().quit()
	# turun ke lapangan
	app.start_match({"mode": "laga", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(app.semua_tim()[9])], "lapangan": "gor", "babak_detik": 30.0, "langsung": true})
	for k in 200:
		await get_tree().process_frame
		if app._match != null and app._match.players.size() >= 10:
			break
	var inti: Array = Data.tim["pemain"].slice(0, 5).map(func(p: Dictionary) -> String: return p["nama"])
	_cek(app._match != null and app._match.teams[0]["pemain"].slice(0, 5).map(func(p: Dictionary) -> String: return p["nama"]) == inti, "turun ke lapangan: %s" % ", ".join(inti))
	print("INVENTORI ", "OK" if salah == 0 else "GAGAL %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
