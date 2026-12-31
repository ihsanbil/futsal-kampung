extends Node
## Toko olahraga: isi rak lengkap, gambarnya ada, beli, pakai, lepas, coba di badan, seragam tim, simpanan lama, dan toko di kampung.
## godot --headless --fixed-fps 60 --path . res://tests/belanja.tscn
const Toko = preload("res://scripts/toko.gd")
const Rupa = preload("res://scripts/rupa.gd")
const Barang = preload("res://scripts/layar/barang.gd")
const Jelajah = preload("res://scripts/jelajah.gd")
const Pemain = preload("res://scripts/player.gd")
var salah := 0

func _cek(ok: bool, t: String) -> void:
	print("BELANJA: ", "" if ok else "GAGAL ", t)
	salah += int(not ok)

func _ready() -> void:
	seed(3)
	Data.tim = Data.Skuad.lengkap(Data.tim_awal())
	Data.awal_selesai = true
	for k in ["barang", "pakai"]:
		Data.klub.erase(k)
	Toko.rapikan()
	_isi()
	_beli()
	_badan()
	_seragam()
	await _kampung()
	print("BELANJA: selesai, salah ", salah)
	get_tree().quit(salah)

func _isi() -> void:
	var nama := {}
	var kembar := 0
	for j in Toko.BARANG:
		_cek(Toko.NAMA.has(j) and Toko.IKON.has(j), "%s: %d barang, bernama dan berikon" % [j, Toko.BARANG[j].size()])
		for b in Toko.BARANG[j]:
			kembar += int(nama.has(j + b[0]))
			nama[j + b[0]] = 1
	_cek(kembar == 0, "tidak ada nama kembar di satu rak")
	_cek(Toko.BARANG["sepatu"].all(func(b: Array) -> bool: return b[2] < Rupa.WARNA_SEPATU.size() and b[3] < Rupa.WARNA_SEPATU.size() and b[4] < Rupa.POLA_SEPATU.size() and b[6] < 4), "warna, corak, dan sol sepatu ada semua")
	_cek(Toko.wakil_bentuk().size() == Rupa.BENTUK_SEPATU.size() and Toko.wakil_bentuk().all(func(n: int) -> bool: return Toko.sebentuk(n).size() == 4), "sepuluh bentuk sepatu, masing-masing empat warna")
	_cek(range(Toko.BARANG["sepatu"].size()).all(_sepatu_utuh), "bentuk, corak, sol, dan warna sepatu kembali utuh dari simpanan")
	_cek(Rupa.ciri_sepatu({"pola": 3, "sepatu2": 7})["warna2"] == 7 and Rupa.ciri_sepatu({"pola": 3, "sepatu2": 7})["pola"] == 3 and Rupa.ciri_sepatu({})["warna2"] == -1, "simpanan lama tetap terbaca")
	_cek(Toko.BARANG["baju"].all(func(b: Array) -> bool: return b.size() == 2 or b[6] < Data.MOTIF_NAMA.size()), "motif baju ada semua")
	var g: Image = (load("res://assets/toko/rak.png") as Texture2D).get_image()
	var ke := 0
	var kosong := 0
	for j in Barang.DIPOTRET:
		for i in Toko.BARANG[j].size():
			if int(Toko.BARANG[j][i][1]) > 0 or j == "tas":
				var r := Rect2i(Vector2i(ke % Barang.KOLOM, ke / Barang.KOLOM) * Barang.PETAK, Vector2i(Barang.PETAK, Barang.PETAK))
				var isi := g.get_region(r).get_used_rect().size
				kosong += int(maxi(isi.x, isi.y) < Barang.PETAK * 0.8)
			ke += 1
	_cek(kosong == 0 and g.get_height() == ceili(ke / float(Barang.KOLOM)) * Barang.PETAK, "gambar rak cocok dengan daftar barang (tools/bake_toko.gd), kosong %d" % kosong)

func _beli() -> void:
	Data.koin = 10
	_cek(not Toko.beli("baju/1") and not Toko.punya("baju/1") and Data.koin == 10, "koin kurang tidak bisa beli")
	Data.koin = 100000
	var h := Toko.harga("topi/3")
	_cek(Toko.beli("topi/3") and Data.koin == 100000 - h and Toko.terpasang("topi/3") and not Toko.beli("topi/3"), "beli topi: koin terpotong sekali, langsung dipakai")
	for j in Toko.BARANG:
		for i in Toko.BARANG[j].size():
			var id := "%s/%d" % [j, i]
			if not Toko.punya(id):
				Toko.beli(id)
	var semua := true
	for j in Toko.BARANG:
		for i in Toko.BARANG[j].size():
			var id := "%s/%d" % [j, i]
			Toko.pasang(id)
			if not Toko.punya(id) or not Toko.terpasang(id):
				semua = false
				print("BELANJA: tidak terpasang ", id)
	_cek(semua, "semua barang bisa dibeli dan dipakai")
	Toko.copot("alat/1")
	_cek(not Toko.terpasang("alat/1") and Toko.terpasang("alat/0") and Toko.terpasang("alat/2"), "aksesori dilepas satu per satu")
	Toko.rapikan()["pakai"]["ganti"] = 0
	_cek(not Toko.terpasang("baju/12") and Toko.terpasang("tas/7") and Toko.terpasang("bola/10"), "kembali ke baju cerita: pakaian toko lepas, tas dan bola tetap")

func _badan() -> void:
	var t := Data.tim_laga(Data.tim)
	var asli := var_to_str(t)
	var o := Toko.busana(t, 4)
	_cek(o["jersey"] == t["jersey"] and int(o["tampil"][4].get("topi", 0)) == 0, "baju cerita tidak berubah")
	o = Toko.busana(t, 4, {"baju": 10, "celana": 3, "kaus": 6, "topi": 6, "sepatu": 13, "sarung": 4, "alat1": 1, "tas": 5})
	var k := Rupa.seragam(o, 4)
	_cek(k["Jersey"] == Color("1d3f8f") and k["Motif"] == 11 and k["Celana"] == Color("5a616c") and k["Kaos kaki"] == Color("ffc21a") and k["Tampil"]["topi"] == 6 and k["Tampil"]["pola"] == 31 and k["Tampil"]["sepatu2"] == 23 and k["Tampil"]["sarung"] == 5 and k["Tampil"]["tas"] == 5, "semua yang dicoba terpasang di badan")
	_cek(var_to_str(t) == asli, "tim aslinya tidak ikut berubah saat mencoba")
	_cek(k["Tampil"].size() <= 24, "tampilan muat dikirim ke kampung online (%d dari 24)" % k["Tampil"].size())
	var m := Pemain.MODEL.instantiate() as Node3D
	add_child(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for i in Toko.BARANG["topi"].size():
		Pemain.dandani(m, Rupa.seragam(Toko.busana(t, 4, {"topi": i}), 4), 1)
		var p := sk.get_node_or_null("Penutup")
		var harus: bool = i > 0 and Toko.BARANG["topi"][i][2] != "ikat"
		var ok := (p != null) == harus
		if p != null:      # topinya di kepala, bukan melayang atau tenggelam
			var kotak: AABB = (p.get_child(0) as MeshInstance3D).mesh.get_aabb()
			ok = ok and kotak.position.y > 1.60 and kotak.end.y < 1.95 and kotak.size.x < 0.62
		if not ok:
			_cek(false, "topi %d salah tempat" % i)
	Pemain.dandani(m, Rupa.seragam(t, 4), 1)
	_cek(sk.get_node_or_null("Penutup") == null, "topi lepas sesudah tidak dipakai")
	m.free()

func _seragam() -> void:
	Toko.jadi_seragam({"baju": 11, "celana": 0, "kaus": 0})
	var t := Data.tim_laga(Data.tim)
	_cek(t["jersey"].is_equal_approx(Color("16181d")) and int(t["motif"]) == 13, "baju dijadikan seragam tim")
	_cek(Toko.corak_terbuka("baju", 13) and Toko.corak_terbuka("baju", 0) and Toko.corak_terbuka("sepatu", 8), "corak yang dibeli terbuka di layar tim")
	Data.klub["barang"] = ["bola/2", "sepatu/1", "hantu/3", 7, "baju/99"]
	Data.klub["pakai"] = {"bola": 2, "sepatu": 99, "hantu": 1}
	Toko.rapikan()
	_cek(Data.klub["barang"] == ["bola/2", "sepatu/1"] and Data.klub["pakai"] == {"bola": 2}, "simpanan rusak dibersihkan tanpa membuang barang yang benar")
	_cek(not Toko.corak_terbuka("baju", 13), "corak yang belum dibeli tertutup")

func _sepatu_utuh(i: int) -> bool:
	var b: Array = Toko.BARANG["sepatu"][i]
	var t := Toko._tampil_sepatu(i)
	var c := Rupa.ciri_sepatu(t, 5)
	return c["bentuk"] == b[5] - 1 and c["pola"] == b[4] and c["sol"] == b[6] and c["warna2"] == b[3] and t.values().max() <= 100

func _kampung() -> void:
	Data.koin = 5000
	Data.jelajah = {"nama": 27, "bab": 2}
	Jelajah.Rumah.atur_daerah("")
	var j = Jelajah.new()
	add_child(j)
	for i in 20:
		await get_tree().physics_frame
	j.karier.buka_toko("olahraga")
	await get_tree().physics_frame
	var l = j.hud.toko_olahraga()
	_cek(l != null and not get_tree().paused and l._rak.size() == 4 and l._bentuk.size() == 10, "toko Ko Hendra terbuka, dunianya tetap jalan")
	var dulu: Vector3 = j.me.global_position
	for k in Toko.RAK:
		l._buka(k)
		for i in Toko.BARANG[k].size():
			l._pilih(i)
		for i in 6:
			await get_tree().physics_frame
	_cek(j.me.global_position.distance_to(dulu) < 0.3, "pemain berdiri di tempat selama mencoba")
	_cek(absf(j.me.alas - 0.05) < 0.004 and absf(j.me.model.position.y - j.me.alas) < 0.001 and preload("res://scripts/medan.gd").alas(0, 0) == 0.0, "badan berdiri di atas lantai toko, tidak tenggelam (%.3f)" % j.me.alas)
	l._buka("baju")
	l._pilih(8)
	_cek(int(j.me.kit["Motif"]) == 14 and not Toko.punya("baju/8"), "baju dicoba di badan sebelum dibeli")
	var koin := Data.koin
	l.jalankan("beli")
	_cek(Toko.terpasang("baju/8") and Data.koin < koin, "dibeli dan dipakai")
	l._pilih(9)
	l.jalankan("tutup")
	for i in 5:
		await get_tree().physics_frame
	_cek(j.hud.toko_olahraga() == null and j.karier.toko == "" and int(j.me.kit["Motif"]) == 14, "keluar toko: yang belum dibeli dilepas lagi")
	j.queue_free()
	await get_tree().process_frame
