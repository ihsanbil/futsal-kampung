extends "res://scripts/layar/dasar.gd"
## Layar utama: kartu-kartu mode di kiri, pemainmu di kanan.

const LogoGame = preload("res://scripts/logo_game.gd")
const Kartu = preload("res://scripts/layar/kartu.gd")
const Jalan = preload("res://scripts/jalan.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Bahasa = preload("res://scripts/bahasa.gd")
static var kelompok := ""
static var _pengumuman_dicek := false
const G := "res://assets/menu/%s.png"

func _kartu(r: Rect2, isi_: Dictionary, tekan: Callable) -> Button:
	var k := Kartu.new()
	for n in isi_:
		k.set(n, isi_[n])
	k.pressed.connect(tekan)
	taruh(k, r.position, r.size)
	return k


## Ikon besar dalam lingkaran warna di tengah bawah kartu utama, supaya
## kartu Online dan Toko tidak jadi balok kosong berikon pojok.
func _ikon_besar(k: Button, ikon: String, warna: Color, ukuran: Vector2) -> void:
	var d := minf(128.0, ukuran.y - 92.0)
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.95)
	ls.set_corner_radius_all(d * 0.5)
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.position = Vector2((ukuran.x - d) * 0.5, ukuran.y - d - 22.0)
	lingkaran.size = Vector2(d, d)
	k.add_child(lingkaran)
	var ic := UI.icon(ikon, int(d * 0.66), Color("10222e"))
	ic.size = Vector2(d * 0.66, d * 0.66)
	ic.position = lingkaran.position + Vector2(d * 0.17, d * 0.17)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.add_child(ic)

func isi() -> void:
	if app.mode == "online" and not bool(app._pusat.get("contoh", false)):
		_tampil_pengumuman_penting()
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2(w - minf(330.0, w * 0.24), h - 56), minf(520.0, h - 300.0), -16.0)
	var lg := LogoGame.new()
	taruh(lg, Vector2(TEPI, 14), Vector2(392, 140))
	var y := 166.0
	# Beranda berkelompok: empat kartu besar saja, pilihan di dalamnya.
	# Semua menu lama tetap tercapai dua ketuk, home tidak menumpuk.
	var siap := 0
	Data.segarkan_misi()
	for m in Data.misi.get("daftar", []):
		siap += int(not m["diambil"] and int(m["progres"]) >= int(m["target"]))
	if kelompok == "":
		_kartu(Rect2(TEPI, y, 330, 268), {"judul": [Bahasa.t("Main")], "sub": "Cepat, karier, latihan", "besar": true, "pita": "SATU LAYAR"}, func() -> void: _buka_kelompok("main"))
		var k_online := _kartu(Rect2(TEPI + 340, y, 312, 268), {"judul": ["Online"], "sub": "Seru-seruan, Ranked, teman, chat" if app.mode == "online" else "WiFi, kode, masuk online", "gambar": null, "ikon": "", "miring": 10.0, "panas": app.mode == "online", "pita": "ONLINE" if app.mode == "online" else "OFFLINE", "pita_warna": UI.KUNYIT}, func() -> void: _buka_kelompok("online"))
		_ikon_besar(k_online, "dunia", UI.KUNYIT, Vector2(312, 268))
		_kartu(Rect2(TEPI, y + 280, 330, 196), {"judul": ["Tim"], "sub": "Tim saya, transfer, piala", "gambar": load(G % "seragam"), "miring": 0.0, "ukuran_gambar": 112.0, "huruf": 34}, func() -> void: _buka_kelompok("tim"))
		var k_toko := _kartu(Rect2(TEPI + 340, y + 280, 312, 196), {"judul": ["Toko"], "sub": "Misi, kotak hadiah, perlengkapan", "ikon": "", "miring": 0.0, "huruf": 34, "pita": "%d HADIAH" % siap if siap > 0 else "", "pita_warna": UI.EMAS}, func() -> void: _buka_kelompok("toko"))
		_ikon_besar(k_toko, "toko", UI.EMAS, Vector2(312, 196))
	if kelompok != "":
		_panel_kelompok(kelompok)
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
	var k := _kartu(r, {"judul": [Bahasa.t("Karier pemain")], "sub": sub, "gambar": null, "ikon": "" if ada else "karier", "miring": 10.0, "panas": not ada, "pita": "" if ada else "BARU", "pita_warna": UI.DAUN}, app.buka_legenda)
	if ada:
		var f: Control = app._wajah(Data.tim_laga(Legenda.timku()), int(Legenda.aku()["posisi"]), 62)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.position = Vector2(r.size.x - 90, 58)
		k.add_child(f)

## Label di bawah ikon kanan atas: semua ikon berlabel, teks terang
## supaya tetap terbaca di atas tribun yang terang.
func _label_ikon(x: float, teks: String) -> void:
	var cap := tulisan(teks, 15, UI.KAIN, true)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(cap, Vector2(x - 6, 176), Vector2(64, 20))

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
	_label_ikon(w - TEPI - 52, "Atur")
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
		var cap := tulisan(it[1], 15, UI.KAIN, true)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(cap, Vector2(x - 6, 176), Vector2(64, 20))
	var k := IconButton.new()
	k.kind = "keluar"
	k.bg = UI.KAIN
	k.pressed.connect(func() -> void:
		Data.simpan()
		get_tree().quit())
	taruh(k, Vector2(w - TEPI - 116, 122), Vector2(52, 52))
	_label_ikon(w - TEPI - 116, "Keluar")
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
		var cap2 := tulisan(it2[1], 15, UI.KAIN, true)
		cap2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(cap2, Vector2(x2 - 6, 258), Vector2(64, 20))


## Pengumuman tidak membajak beranda: cukup lencana emas di ikon Kabar,
## pemain membuka sendiri bila mau. Tanpa modal mengganggu.
func _tampil_pengumuman_penting() -> void:
	if _pengumuman_dicek:
		return
	_pengumuman_dicek = true
	var r := await Online.muat_pengumuman()
	if is_instance_valid(self) and bool(r.get("ok", false)) and Online.pengumuman_belum_dibaca:
		ulang()

## Panel kelompok di atas beranda: kartu pilihan besar berikon.
func _buka_kelompok(nama: String) -> void:
	kelompok = nama
	ulang()

func _pilihan() -> Array:
	match kelompok:
		"main":
			return [["bola", "Main cepat", "Lawan komputer atau teman", func() -> void: app.buka_vs()],
				["gocek", Bahasa.t("Perjalanan"), Jalan.nama_berikut(), func() -> void: app.show_screen("jalan")],
				["karier", Bahasa.t("Karier pemain"), "Jadi satu pemain, dari kampung", func() -> void: app.buka_legenda()],
				["latihan", Bahasa.t("Latihan"), "Asah skill dan tantangan", func() -> void: app.show_screen("latihan")],
				["piala", Bahasa.t("Turnamen"), "Liga lokal dan piala", func() -> void: app.show_screen("karier")]]
		"online":
			if app.mode == "online":
				return [["mabar", "Seru-seruan", "Santai, lintas platform", func() -> void: app.show_screen("mabar")],
					["tangga", "Ranked", "Sesama platform, poin dan papan", func() -> void: app.show_screen("ranked")],
					["teman", "Teman", "Daftar teman dan undangan", func() -> void: Chat.buka_teman()],
					["chat", "Chat global", "Ngobrol sopan bareng pemain", func() -> void: Chat.buka()],
					["riwayat", "Riwayat laga", "Hasil online terakhir", func() -> void: app.buka_pusat(1)],
					["piala", "Turnamen online", "Jadwal dan bagan", func() -> void: app.buka_pusat(4)],
					["bintang", "Misi online", "Misi harian khusus online", func() -> void: app.buka_pusat(3)],
				["kalender", "Event", "Event berjalan dan hadiahnya", func() -> void: app.buka_pusat(6)]]
			return [["mabar", Bahasa.t("Main bareng"), "WiFi atau kode online", func() -> void: app.show_screen("mabar")],
				["wifi", "Masuk Online", "Chat, teman, Seru-seruan, Ranked", func() -> void: app.pilih_online()],
				["lonceng", "Pengumuman", "Kabar dari HAQ Studio", func() -> void: app.buka_pusat(0)]]
		"tim":
			return [["baju", Bahasa.t("Tim saya"), "Seragam dan pemain", func() -> void: app.show_screen("tim")],
				["ganti", Bahasa.t("Transfer"), "Bursa pemain", func() -> void: app.show_screen("transfer")],
				["piala", Bahasa.t("Piala"), "Lemari piala", func() -> void: app.show_screen("lemari")]]
		"toko":
			return [["toko", Bahasa.t("Misi & toko"), "Misi harian dan jalur hadiah", func() -> void: app.show_screen("toko")],
				["hadiah", "Kotak hadiah", "Hadiah misi dan musim", func() -> void: app.buka_pusat(2)],
				["sepatu", "Perlengkapan", "Bola, seragam, selebrasi", func() -> void: app.show_screen("toko")],
				["bintang", "Misi online", "Khusus Mode Online", func() -> void: app.buka_pusat(3)],
				["gacha", "Gacha", "Koin hasil main, kosmetik saja", func() -> void: app.buka_pusat(7)]]
	return []

func _panel_kelompok(nama: String) -> void:
	# Kelompok terbuka menggantikan empat kartu beranda di area yang sama:
	# grid kartu berikon besar berwarna beda, latar dan pemain tetap
	# terlihat, tidak ada panel balok dan tidak ada kartu bocor di tepi.
	var gelap := ColorRect.new()
	gelap.color = Color(0.01, 0.03, 0.06, 0.42)
	gelap.size = Vector2(w, h)
	gelap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gelap)
	var judul: String = {"main": "Main", "online": "Online", "tim": "Tim", "toko": "Toko"}.get(nama, nama)
	var ikon_judul: String = {"main": "main", "online": "dunia", "tim": "susun", "toko": "toko"}.get(nama, "bola")
	var kepala := baris(12)
	kepala.add_child(UI.icon(ikon_judul, 42, UI.KUNYIT))
	var jt := tulisan(judul.to_upper(), 36, UI.KAIN, true)
	kepala.add_child(jt)
	var js := tulisan("Pilih menu", 18, UI.SAMAR)
	js.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala.add_child(js)
	taruh(kepala, Vector2(TEPI, 156), Vector2(560, 52))
	var tutup_b := IconButton.new()
	tutup_b.kind = "silang"
	tutup_b.bg = UI.KAIN
	tutup_b.tooltip_text = "Tutup"
	tutup_b.pressed.connect(func() -> void:
		kelompok = ""
		ulang())
	taruh(tutup_b, Vector2(TEPI + 618, 156), Vector2(52, 52))
	var pilihan := _pilihan()
	var warna := [UI.DAUN, UI.KUNYIT, UI.CABAI, Color("b478ff"), Color("ff5f9e"), UI.LANGIT, UI.EMAS, Color("2ee6c8")]
	var kolom_n := 2
	var baris_n := int(ceil(float(pilihan.size()) / kolom_n))
	var lebar := 322.0
	var atas := 222.0
	var bawah := h - 78.0
	var tinggi := minf(188.0, (bawah - atas - 14.0 * (baris_n - 1)) / baris_n)
	atas += maxf(0.0, (bawah - atas - (tinggi * baris_n + 14.0 * (baris_n - 1))) * 0.5)
	var kartu := []
	for i in pilihan.size():
		var it: Array = pilihan[i]
		var c: Color = warna[i % warna.size()]
		# Kartu terakhir yang sendirian di baris bawah melebar penuh
		# selebar dua kolom, supaya tidak ada lubang kosong kiri-kanan.
		var sendiri := pilihan.size() % 2 == 1 and i == pilihan.size() - 1
		var lebar_kartu := lebar * 2.0 + 14.0 if sendiri else lebar
		var r := Rect2(TEPI + (i % kolom_n) * (lebar + 14.0), atas + int(i / kolom_n) * (tinggi + 14.0), lebar_kartu, tinggi)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.add_to_group("pilihan")
		b.tooltip_text = String(it[1])
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			var g = Kaca.buat({"miring": 10.0, "sudut": [16.0, 16.0, 16.0, 16.0],
				"tepi": Color(c, 0.85), "tebal": 2.0, "pijar": 5.0,
				"atas": Color(c.darkened(0.62), 0.92), "bawah": Color(0.02, 0.05, 0.09, 0.94)})
			if "pressed" in k or k == "hover":
				g.atas = g.atas.lightened(0.16)
				g.bawah = g.bawah.lightened(0.16)
			b.add_theme_stylebox_override(k, g)
		var lingkaran := Panel.new()
		var ls := StyleBoxFlat.new()
		ls.bg_color = Color(c, 0.92)
		ls.set_corner_radius_all(34)
		lingkaran.add_theme_stylebox_override("panel", ls)
		lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var d_ikon := 84.0 if tinggi > 150.0 else 68.0
		ls.set_corner_radius_all(int(d_ikon * 0.5))
		lingkaran.position = Vector2(20, (tinggi - d_ikon) * 0.5)
		lingkaran.size = Vector2(d_ikon, d_ikon)
		b.add_child(lingkaran)
		var ic_uk := 58.0 if tinggi > 150.0 else 46.0
		var ic := UI.icon(String(it[0]), int(ic_uk), Color("10222e"))
		ic.size = Vector2(ic_uk, ic_uk)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(20 + (d_ikon - ic_uk) * 0.5, (tinggi - ic_uk) * 0.5)
		b.add_child(ic)
		var panah := UI.icon("terobos", 26, Color(c, 0.85))
		panah.size = Vector2(26, 26)
		panah.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panah.position = Vector2(lebar_kartu - 44.0, (tinggi - 26.0) * 0.5)
		b.add_child(panah)
		var t := tulisan(String(it[1]), 23, UI.KAIN, true)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tx := 20.0 + d_ikon + 16.0
		t.position = Vector2(tx, tinggi * 0.5 - 38.0)
		t.size = Vector2(lebar_kartu - tx - 54.0, 34)
		t.clip_text = true
		b.add_child(t)
		var sub := paragraf(String(it[2]), 16, UI.SAMAR)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.position = Vector2(tx, tinggi * 0.5 - 2.0)
		sub.size = Vector2(lebar_kartu - tx - 54.0, 44)
		b.add_child(sub)
		var tekan: Callable = it[3]
		b.pressed.connect(func() -> void:
			Suara.main("klik", 0.6)
			kelompok = ""
			tekan.call())
		taruh(b, r.position, r.size)
		kartu.append(b)
	UI.masuk(kartu, Vector2(0, 26))
