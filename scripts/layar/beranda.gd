extends "res://scripts/layar/dasar.gd"
## Layar utama: kartu-kartu mode di kiri, pemainmu di kanan.

const LogoGame = preload("res://scripts/logo_game.gd")
const Kartu = preload("res://scripts/layar/kartu.gd")
const Jalan = preload("res://scripts/jalan.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Bahasa = preload("res://scripts/bahasa.gd")
const G := "res://assets/menu/%s.png"

func _kartu(r: Rect2, isi_: Dictionary, tekan: Callable) -> Button:
	var k := Kartu.new()
	for n in isi_:
		k.set(n, isi_[n])
	k.pressed.connect(tekan)
	taruh(k, r.position, r.size)
	return k

func isi() -> void:
	if app.mode == "online" and not bool(app._pusat.get("contoh", false)):
		_tampil_pengumuman_penting()
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2(w - minf(330.0, w * 0.24), h - 56), 520.0, -16.0)
	var lg := LogoGame.new()
	taruh(lg, Vector2(TEPI, 14), Vector2(392, 140))
	var y := 166.0
	var ber := Jalan.berikut()
	var wil: int = ber[0] if not ber.is_empty() else 4
	_kartu(Rect2(TEPI, y, 330, 268), {"judul": [Bahasa.t("Main")], "sub": "Lawan komputer atau teman", "besar": true, "pita": "SATU LAYAR"}, func() -> void: app.buka_vs())
	_kartu(Rect2(TEPI + 340, y, 312, 128), {"judul": [Bahasa.t("Perjalanan")], "sub": Jalan.nama_berikut(), "gambar": load(G % ("piala%d" % mini(wil, 4))), "miring": 10.0, "panas": true,
		"isi_batang": Jalan.persen(), "ukuran_gambar": 86.0, "pita": "LANJUT" if Jalan.persen() > 0.0 else "MULAI DI SINI", "pita_warna": UI.EMAS}, app.show_screen.bind("jalan"))
	_karier(Rect2(TEPI + 340, y + 140, 312, 128))
	if app.mode == "online":
		# Ranked menu sendiri berikon piala emas sejajar menu utama,
		# bukan numpang di Main bareng. Main bareng isinya seru-seruan.
		_kartu(Rect2(TEPI, y + 280, 150, 122), {"judul": [Bahasa.t("Tim saya")], "sub": "Seragam", "gambar": load(G % "seragam"), "miring": 0.0, "ukuran_gambar": 42.0, "rendah": true, "huruf": 24}, app.show_screen.bind("tim"))
		_kartu(Rect2(TEPI + 160, y + 280, 150, 122), {"judul": [Bahasa.t("Latihan")], "sub": "Asah skill", "gambar": load(G % "kerucut"), "miring": 0.0, "ukuran_gambar": 42.0, "rendah": true, "huruf": 24}, app.show_screen.bind("latihan"))
		_kartu(Rect2(TEPI + 320, y + 280, 160, 122), {"judul": [Bahasa.t("Main bareng")], "sub": "Seru-seruan", "gambar": null, "ikon": "teman", "miring": 0.0, "huruf": 23}, app.show_screen.bind("mabar"))
		_kartu(Rect2(TEPI + 490, y + 280, 151, 122), {"judul": ["Ranked"], "sub": "Poin dan papan", "gambar": null, "ikon": "piala", "miring": 0.0, "huruf": 26, "panas": true}, app.show_screen.bind("ranked"))
	else:
		_kartu(Rect2(TEPI, y + 280, 206, 122), {"judul": [Bahasa.t("Tim saya")], "sub": "Seragam dan pemain", "gambar": load(G % "seragam"), "miring": 0.0, "ukuran_gambar": 46.0, "rendah": true}, app.show_screen.bind("tim"))
		_kartu(Rect2(TEPI + 217, y + 280, 206, 122), {"judul": [Bahasa.t("Latihan")], "sub": "Asah, lalu tantangan", "gambar": load(G % "kerucut"), "miring": 0.0, "ukuran_gambar": 46.0, "rendah": true}, app.show_screen.bind("latihan"))
		_kartu(Rect2(TEPI + 434, y + 280, 207, 122), {"judul": [Bahasa.t("Main bareng")], "sub": "WiFi atau kode online", "gambar": null, "ikon": "teman", "miring": 0.0}, app.show_screen.bind("mabar"))
	var siap := 0
	Data.segarkan_misi()
	for m in Data.misi.get("daftar", []):
		siap += int(not m["diambil"] and int(m["progres"]) >= int(m["target"]))
	_kartu(Rect2(TEPI, y + 414, 194, 62), {"judul": [Bahasa.t("Misi & toko")], "ikon": "bintang", "huruf": 22, "miring": 0.0, "pita": "%d HADIAH" % siap if siap > 0 else "", "pita_warna": UI.EMAS}, app.show_screen.bind("toko"))
	_kartu(Rect2(TEPI + 204, y + 414, 157, 62), {"judul": [Bahasa.t("Turnamen")], "ikon": "piala", "huruf": 22, "miring": 0.0}, app.show_screen.bind("karier"))
	_kartu(Rect2(TEPI + 371, y + 414, 150, 62), {"judul": [Bahasa.t("Transfer")], "ikon": "ganti", "huruf": 22, "miring": 0.0}, app.show_screen.bind("transfer"))
	_kartu(Rect2(TEPI + 531, y + 414, 110, 62), {"judul": [Bahasa.t("Piala")], "ikon": "piala", "huruf": 22, "miring": 0.0}, app.show_screen.bind("lemari"))
	_profil()
	var kaki := baris(12)
	kaki.add_child(tulisan("Bilhaqtech", 16, UI.SAMAR))
	kaki.add_child(app._sosmed(22, UI.SAMAR, false))
	add_child(kaki)
	kaki.reset_size()
	kaki.position = Vector2(w - TEPI - kaki.get_combined_minimum_size().x, h - 36)
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

## Karier satu pemain: wajah pemainmu, klubnya, dan lawan berikutnya.
func _karier(r: Rect2) -> void:
	var ada := Legenda.ada()
	var sub := "Jadi satu pemain, dari kampung"
	if ada:
		var l := Legenda.berikut()
		sub = "%s, %s" % [Legenda.aku()["nama"], Legenda.timku()["nama"] if not l.is_empty() else "musim selesai"]
	var k := _kartu(r, {"judul": [Bahasa.t("Karier pemain")], "sub": sub, "gambar": null, "ikon": "" if ada else "bintang", "miring": 10.0, "panas": not ada, "pita": "" if ada else "BARU", "pita_warna": UI.DAUN}, app.buka_legenda)
	if ada:
		var f: Control = app._wajah(Data.tim_laga(Legenda.timku()), int(Legenda.aku()["posisi"]), 62)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.position = Vector2(r.size.x - 90, 58)
		k.add_child(f)

func _profil() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"sudut": [10.0, 10.0, 10.0, 10.0]}).isian(14, 9))
	var luar := baris(12)
	p.add_child(luar)
	var v := kolom(5)
	v.custom_minimum_size.x = 214
	luar.add_child(v)
	var a := baris(10)
	var nm := tulisan(String(Data.tim.get("nama", "")), 20, UI.KAIN, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	a.add_child(nm)
	a.add_child(tulisan("LV %d" % Data.level, 18, UI.SAMAR, true))
	v.add_child(a)
	v.add_child(batang(Data.isi_level(), UI.KUNYIT, 5))
	v.add_child(UI.coin_row(Data.koin, 18, UI.KAIN))
	luar.add_child(app._wajah(Data.tim_laga(Data.tim), 4, 62))
	add_child(p)
	p.reset_size()
	p.position = Vector2(w - TEPI - p.get_combined_minimum_size().x, 22)
	var b := IconButton.new()
	b.kind = "atur"
	b.bg = UI.KAIN
	b.pressed.connect(func() -> void: app.show_screen("atur"))
	taruh(b, Vector2(w - TEPI - 52, 122), Vector2(52, 52))
	# Teman dan akun sejajar ikon keluar dan atur, tidak menimpa pemain.
	# Panel teman melebar dari kiri, jadi daftarnya tidak menabrak
	# tombol utama beranda di tengah.
	var ikon_baris := [["ganti", "Mode", func() -> void:
			app.mode = ""
			app.show_screen("awal")],
		["teman", "Teman", func() -> void: Chat.buka_teman()],
		["akun", "Akun", func() -> void: app.buka_akun("beranda")]]
	for i in ikon_baris.size():
		var it: Array = ikon_baris[i]
		var b2 := IconButton.new()
		b2.kind = it[0]
		b2.bg = UI.EMAS if it[0] == "lonceng" and Online.pengumuman_belum_dibaca else UI.KUNYIT if it[0] == "akun" and Online.sudah_masuk() else UI.KAIN
		b2.pressed.connect(it[2])
		var x := w - TEPI - 52 - 116 - (ikon_baris.size() - 1 - i) * 64
		taruh(b2, Vector2(x, 122), Vector2(52, 52))
		var cap := tulisan(it[1], 15, UI.SAMAR, true)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(cap, Vector2(x - 6, 176), Vector2(64, 20))
	var k := IconButton.new()
	k.kind = "keluar"
	k.bg = UI.KAIN
	k.pressed.connect(func() -> void:
		Data.simpan()
		get_tree().quit())
	taruh(k, Vector2(w - TEPI - 116, 122), Vector2(52, 52))
	# Kabar dan hadiah baris kedua di kanan, sejajar keluar dan atur,
	# supaya tidak menimpa kepala pemain.
	for i in 2:
		var it2: Array = [["lonceng", "Kabar", func() -> void: app.buka_pusat(0)],
			["hadiah", "Hadiah", func() -> void: app.buka_pusat(2)]][i]
		var b3 := IconButton.new()
		b3.kind = it2[0]
		b3.bg = UI.EMAS if it2[0] == "lonceng" and Online.pengumuman_belum_dibaca else UI.KAIN
		b3.pressed.connect(it2[2])
		var x2 := w - TEPI - 116 + i * 64
		taruh(b3, Vector2(x2, 204), Vector2(52, 52))
		var cap2 := tulisan(it2[1], 15, UI.SAMAR, true)
		cap2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(cap2, Vector2(x2 - 6, 258), Vector2(64, 20))


## Pengumuman bentuk modal dari panel web tampil sekali saat masuk.
func _tampil_pengumuman_penting() -> void:
	var r := await Online.muat_pengumuman()
	if not is_instance_valid(self) or not bool(r.get("ok", false)):
		return
	if Online.pengumuman_belum_dibaca and String(Online.pengumuman_web.get("bentuk", "")) == "modal" \
			and not bool(app._pusat.get("pengumuman_tampil", false)):
		app._pusat["pengumuman_tampil"] = true
		app.buka_pusat(0)
