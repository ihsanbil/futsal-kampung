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


func isi() -> void:
	if app.mode == "online" and not bool(app._pusat.get("contoh", false)):
		_tampil_pengumuman_penting()
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2(w - minf(330.0, w * 0.24), h - 56), minf(520.0, h - 300.0), -16.0)
	var lg := LogoGame.new()
	taruh(lg, Vector2(TEPI, 14), Vector2(392, 140))
	if kelompok == "":
		_kartu_utama()
	else:
		_panel_kelompok(kelompok)
	_profil()
	var kaki := baris(12)
	kaki.add_child(tulisan("Bilhaqtech", 16, UI.SAMAR))
	kaki.add_child(app._sosmed(22, UI.SAMAR, false))
	add_child(kaki)
	kaki.reset_size()
	kaki.position = Vector2(w - TEPI - kaki.get_combined_minimum_size().x, h - 36)
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

## Yang paling sering dibuka satu ketuk saja: main, perjalanan, karier, latihan, turnamen.
## Online, Tim, dan Toko membuka pilihannya masing-masing.
func _kartu_utama() -> void:
	var siap := 0
	Data.segarkan_misi()
	for m in Data.misi.get("daftar", []):
		siap += int(not m["diambil"] and int(m["progres"]) >= int(m["target"]))
	# tinggi baris mengikuti layar, sisanya untuk bilah chat di kaki
	var y := 166.0
	var j := 12.0
	var tb := clampf((h - y - 78.0 - j * 2.0) / 3.05, 120.0, 172.0)
	var kanan := TEPI + 330.0 + j
	var ber := Jalan.berikut()
	var wil: int = ber[0] if not ber.is_empty() else 4
	_kartu(Rect2(TEPI, y, 330, tb * 2.0 + j), {"judul": [Bahasa.t("Main cepat")], "sub": "Lawan komputer atau teman", "besar": true, "miring": 10.0}, app.buka_vs)
	_kartu(Rect2(kanan, y, 312, tb), {"judul": [Bahasa.t("Perjalanan")], "sub": Jalan.nama_berikut(), "gambar": load(G % ("piala%d" % mini(wil, 4))), "miring": 10.0,
		"isi_batang": Jalan.persen(), "ukuran_gambar": 86.0}, app.show_screen.bind("jalan"))
	_karier(Rect2(kanan, y + tb + j, 312, tb))
	var y2 := y + tb * 2.0 + j * 2.0
	var ol: bool = app.mode == "online"
	_kartu(Rect2(TEPI, y2, 330, tb), {"judul": ["Online"], "sub": "Ranked, seru-seruan, teman" if ol else "Mabar WiFi, atau masuk akun", "ikon": "dunia", "miring": 10.0,
		"pita": "TERSAMBUNG" if ol else "", "pita_warna": UI.KUNYIT}, func() -> void: _buka_kelompok("online"))
	for i in 4:
		var it: Array = [["susun", Bahasa.t("Tim"), func() -> void: _buka_kelompok("tim")], ["latihan", Bahasa.t("Latihan"), app.buka_tab.bind("latihan", 0)],
			["piala", Bahasa.t("Turnamen"), app.show_screen.bind("karier")], ["toko", Bahasa.t("Toko"), func() -> void: _buka_kelompok("toko")]][i]
		_petak(Rect2(kanan + (i % 2) * 161.0, y2 + int(i / 2) * (tb + j) * 0.5, 151, (tb - j) * 0.5), it[0], it[1], it[2], siap if i == 3 else 0)

## Petak kecil: ikon dan nama. Lencana emas menghitung hadiah yang siap diambil.
func _petak(r: Rect2, ikon: String, nama: String, tekan: Callable, lencana := 0) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("pilihan")
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, kartu_kaca(false, 0.0 if k == "normal" else 0.12))
	var ic := UI.icon(ikon, 28, UI.KAIN)
	ic.position = Vector2(14, (r.size.y - 28.0) * 0.5)
	b.add_child(ic)
	var l := tulisan(nama, 21, UI.KAIN, true)
	l.position = Vector2(52, (r.size.y - 32.0) * 0.5)
	b.add_child(l)
	pas(l, r.size.x - 60.0)
	if lencana > 0:
		var n := lambang("", 26.0)
		(n.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = UI.EMAS
		n.position = Vector2(r.size.x - 20.0, -8.0)
		var t := tulisan(str(lencana), 16, UI.TINTA, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.position = Vector2(0, 1)
		t.size = Vector2(26, 24)
		n.add_child(t)
		b.add_child(n)
	b.pressed.connect(func() -> void: Suara.main("klik", 0.6))
	b.pressed.connect(tekan)
	taruh(b, r.position, r.size)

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
	# Satu baris ikon sistem, berjarak sama dan lurus dengan tepi kanan papan nama di atasnya.
	var ikon := [["lonceng", "Kabar", func() -> void: app.buka_pusat(0), UI.EMAS if Online.pengumuman_belum_dibaca else UI.KAIN],
		["akun", "Akun", func() -> void: app.buka_akun("beranda"), UI.KUNYIT if Online.sudah_masuk() else UI.KAIN],
		["ganti", "Mode", func() -> void:
			app.mode = ""
			app.show_screen("awal"), UI.KAIN],
		["atur", "Atur", func() -> void: app.show_screen("atur"), UI.KAIN],
		["keluar", "Keluar", func() -> void:
			Data.simpan()
			get_tree().quit(), UI.KAIN]]
	for i in ikon.size():
		var x := w - TEPI - 52.0 - (ikon.size() - 1 - i) * 68.0
		var b := IconButton.new()
		b.kind = ikon[i][0]
		b.bg = ikon[i][3]
		b.pressed.connect(ikon[i][2])
		taruh(b, Vector2(x, 120), Vector2(52, 52))
		var cap := tulisan(ikon[i][1], 15, UI.KAIN, true)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(cap, Vector2(x - 8, 172), Vector2(68, 20))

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
		"online":
			if app.mode == "online":
				return [["mabar", "Seru-seruan", "Santai, tanpa poin", func() -> void: app.buka_mabar(1)],
					["tangga", "Ranked", "Rebut poin dan peringkat", func() -> void: app.show_screen("ranked")],
					["teman", "Teman", "Daftar dan undangan", func() -> void: Chat.buka_teman()],
					["chat", "Chat global", "Ngobrol dengan pemain", func() -> void: Chat.buka("global")],
					["riwayat", "Riwayat laga", "Hasil online terakhir", func() -> void: app.buka_pusat(1)],
					["piala", "Turnamen online", "Jadwal dan bagan", func() -> void: app.buka_pusat(4)],
				["kalender", "Event", "Ikut, ambil hadiahnya", func() -> void: app.buka_pusat(6)],
				["teman", "Komunitas", "Klub dan kawan mabar", func() -> void: app.buka_pusat(8)]]
			return [["mabar", Bahasa.t("Main bareng"), "WiFi atau kode online", func() -> void: app.buka_mabar(0)],
				["wifi", "Masuk Online", "Chat, teman, Seru-seruan, Ranked", func() -> void: app.pilih_online()]]
		"tim":
			return [["baju", Bahasa.t("Tim saya"), "Seragam dan pemain", func() -> void: app.buka_tab("tim", 1)],
				["ganti", Bahasa.t("Transfer"), "Bursa pemain", func() -> void: app.show_screen("transfer")],
				["piala", Bahasa.t("Piala"), "Lemari piala", func() -> void: app.buka_tab("lemari", 0)]]
		"toko":
			return [["toko", Bahasa.t("Jalur hadiah"), "XP main jadi hadiah gratis", func() -> void: app.buka_tab("toko", 0)],
				["hadiah", "Kotak hadiah", "Hadiah misi dan musim", func() -> void: app.buka_pusat(2)],
				["sepatu", "Perlengkapan", "Bola, seragam, selebrasi", func() -> void: app.buka_tab("toko", 1)],
				["bintang", "Misi online", "Khusus Mode Online", func() -> void: app.buka_pusat(3)],
				["gacha", "Gacha", "Card Legenda Gang seri Pahlawan", func() -> void: app.buka_pusat(7)]]
	return []

func _panel_kelompok(nama: String) -> void:
	# Kelompok terbuka menggantikan empat kartu beranda di area yang sama:
	# grid kartu berikon, latar dan pemain tetap terlihat.
	var gelap := ColorRect.new()
	gelap.color = Color(0.01, 0.03, 0.06, 0.42)
	gelap.size = Vector2(w, h)
	gelap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gelap)
	var judul: String = {"online": "Online", "tim": "Tim", "toko": "Toko"}.get(nama, nama)
	var ikon_judul: String = {"online": "dunia", "tim": "susun", "toko": "toko"}.get(nama, "bola")
	var kepala := baris(12)
	kepala.add_child(UI.icon(ikon_judul, 42, UI.KUNYIT))
	var jt := tulisan(judul.to_upper(), 36, UI.KAIN, true)
	kepala.add_child(jt)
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
	var kolom_n := 2
	var baris_n := int(ceil(float(pilihan.size()) / kolom_n))
	var lebar := 322.0
	var atas := 222.0
	var bawah := h - 78.0
	var tinggi := minf(128.0, (bawah - atas - 14.0 * (baris_n - 1)) / baris_n)
	var kartu := []
	for i in pilihan.size():
		var it: Array = pilihan[i]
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
			b.add_theme_stylebox_override(k, kartu_kaca(false, 0.0 if k == "normal" else 0.12))
		var d_ikon := 72.0 if tinggi > 150.0 else 58.0
		var tanda := lambang(String(it[0]), d_ikon)
		tanda.position = Vector2(20, (tinggi - d_ikon) * 0.5)
		b.add_child(tanda)
		var t := tulisan(String(it[1]), 23, UI.KAIN, true)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tx := 20.0 + d_ikon + 16.0
		t.position = Vector2(tx, tinggi * 0.5 - 38.0)
		t.size = Vector2(lebar_kartu - tx - 20.0, 34)
		t.clip_text = true
		b.add_child(t)
		var sub := paragraf(String(it[2]), 16, UI.SAMAR)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.position = Vector2(tx, tinggi * 0.5 - 2.0)
		sub.size = Vector2(lebar_kartu - tx - 20.0, 44)
		b.add_child(sub)
		var tekan: Callable = it[3]
		b.pressed.connect(func() -> void:
			Suara.main("klik", 0.6)
			kelompok = ""
			tekan.call())
		taruh(b, r.position, r.size)
		kartu.append(b)
	UI.masuk(kartu, Vector2(0, 26))
