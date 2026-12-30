extends "res://scripts/layar/dasar.gd"
## Layar utama: kartu-kartu mode di kiri, pemainmu di kanan.

const LogoGame = preload("res://scripts/logo_game.gd")
const Kartu = preload("res://scripts/layar/kartu.gd")
const KartuFoto = preload("res://scripts/layar/kartu_foto.gd")
const Ranked = preload("res://scripts/layar/ranked.gd")
const Jalan = preload("res://scripts/jalan.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Bahasa = preload("res://scripts/bahasa.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
static var kelompok := ""
static var _pengumuman_dicek := false
const G := "res://assets/menu/%s.png"
const FOTO := "res://assets/menu/kartu_%s.jpg"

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
	if kelompok != "":
		_panel_kelompok()
		petunjuk([["A", "Pilih"], ["B", "Kembali"]])
		return
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2(w - minf(330.0, w * 0.24), h - 56), minf(520.0, h - 300.0), -16.0)
	var lg := LogoGame.new()
	taruh(lg, Vector2(TEPI, 14), Vector2(392, 140))
	_kartu_utama()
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
	_kartu(Rect2(TEPI, y, 330, tb), {"judul": [Bahasa.t("Main cepat")], "sub": "Lawan komputer atau teman", "ikon": "main", "miring": 10.0, "panas": true}, app.buka_vs)
	_kartu(Rect2(TEPI, y + tb + j, 330, tb), {"judul": [Bahasa.t("Jelajah Kampung")], "sub": Perjalanan.nama_bab() if Data.jelajah.get("kali", 0) else "Dari gang jadi juara", "ikon": "rumah", "miring": 10.0,
		"pita": "BARU" if not Data.jelajah.get("kali", 0) else "", "pita_warna": UI.DAUN}, app.buka_jelajah)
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

## Online, Tim, dan Toko: satu kartu utama yang besar, beberapa kartu pendamping,
## dan petak kecil untuk yang jarang dibuka.
func _buka_kelompok(nama: String) -> void:
	kelompok = nama
	ulang()

## Pintu ditutup dulu, supaya tombol kembali dari layar tujuan mendarat di beranda.
func _pilih(tekan: Callable) -> void:
	kelompok = ""
	tekan.call()

func _foto(r: Rect2, isi_: Dictionary, tekan: Callable) -> Button:
	var k := KartuFoto.new()
	for n in isi_:
		k.set(n, isi_[n])
	k.pressed.connect(_pilih.bind(tekan))
	taruh(k, r.position, r.size)
	return k

func _panel_kelompok() -> void:
	kepala({"online": "Online", "tim": Bahasa.t("Tim"), "toko": Bahasa.t("Toko")}.get(kelompok, "Menu"))
	for b in get_children():
		if b is IconButton and b.kind == "kembali":
			b.tooltip_text = "Tutup"
			for c in b.pressed.get_connections():
				b.pressed.disconnect(c["callable"])
			b.pressed.connect(_buka_kelompok.bind(""))
	var bilah: bool = app.mode == "online"      # bilah chat di kaki layar
	var r := Rect2(TEPI, 104, w - TEPI * 2.0, h - 104.0 - (78.0 if bilah else 46.0))
	var kartu: Array = []
	match kelompok:
		"online":
			kartu = _isi_online(r) if app.mode == "online" else _isi_mabar(r)
		"tim":
			kartu = _isi_tim(r)
		"toko":
			kartu = _isi_toko(r)
	UI.masuk(kartu, Vector2(0, 22))

const JARAK := 14.0

## Potong satu bidang menjadi kartu utama di kiri dan sisanya di kanan.
static func _belah(r: Rect2, bagian: float) -> Array:
	var a := (r.size.x - JARAK) * bagian
	return [Rect2(r.position, Vector2(a, r.size.y)), Rect2(r.position + Vector2(a + JARAK, 0), Vector2(r.size.x - JARAK - a, r.size.y))]

static func _kolom_rata(r: Rect2, n: int) -> Array:
	var a := (r.size.x - JARAK * (n - 1)) / n
	return range(n).map(func(i: int) -> Rect2: return Rect2(r.position + Vector2((a + JARAK) * i, 0), Vector2(a, r.size.y)))

static func _baris_rata(r: Rect2, bagian: float) -> Array:
	var a := (r.size.y - JARAK) * bagian
	return [Rect2(r.position, Vector2(r.size.x, a)), Rect2(r.position + Vector2(0, a + JARAK), Vector2(r.size.x, r.size.y - JARAK - a))]

func _isi_online(r: Rect2) -> Array:
	var kecil := 62.0
	var atas := Rect2(r.position, Vector2(r.size.x, r.size.y - kecil - JARAK))
	var dua := _belah(atas, 0.54)
	var kanan := _baris_rata(dua[1], 0.56)
	var bawah := _kolom_rata(kanan[1], 2)
	var rk := _foto(dua[0], {"judul": "Ranked", "sub": "Rebut poin dan peringkat", "utama": true, "ukuran_judul": 48,
		"foto": load(FOTO % "ranked"), "fokus": Vector2(0.85, 0.7)}, app.show_screen.bind("ranked"))
	_isi_ranked(rk)
	_segarkan_ranked(rk)
	var kartu := [rk,
		_foto(kanan[0], {"judul": "Seru-seruan", "sub": "Santai, tanpa poin", "ukuran_judul": 34, "foto": load(FOTO % "seru"), "fokus": Vector2(0.5, 0.45)}, app.buka_mabar.bind(1)),
		_foto(bawah[0], {"judul": "Turnamen online", "sub": "Jadwal dan bagan", "ukuran_judul": 25, "foto": load(FOTO % "turnamen"), "fokus": Vector2(0.36, 0.5)}, app.buka_pusat.bind(4)),
		_foto(bawah[1], {"judul": "Event", "sub": "Ikut, ambil hadiahnya", "ukuran_judul": 25, "foto": load(FOTO % "event"), "fokus": Vector2(0.42, 0.5)}, app.buka_pusat.bind(6))]
	var petak := _kolom_rata(Rect2(r.position.x, r.end.y - kecil, r.size.x, kecil), 3)
	for i in 3:
		var it: Array = [["teman", "Teman", func() -> void: Chat.buka_teman()], ["komunitas", "Komunitas", app.buka_pusat.bind(8)], ["riwayat", "Riwayat laga", app.buka_pusat.bind(1)]][i]
		_petak(petak[i], it[0], it[1], _pilih.bind(it[2]), Chat._jumlah_lencana() if i == 0 else 0)
	return kartu

## Tingkat, poin, dan jarak ke tingkat berikutnya langsung terlihat di kartu Ranked.
func _isi_ranked(k: Button) -> void:
	for c in k.isian.get_children():
		c.queue_free()
	var p: Dictionary = app.ranked_milik().get("profil", {})
	var t: float = k.size.y
	if not p.is_empty():
		var poin := int(p.get("poin", 1000))
		var ke := Ranked.tingkat_ke(poin)
		var piala := TextureRect.new()
		piala.texture = load(G % ("piala%d" % ke))
		piala.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piala.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		piala.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piala.position = Vector2(24, t - 262)
		piala.size = Vector2(104, 132)
		k.isian.add_child(piala)
		var v := kolom(2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.position = Vector2(148, t - 256)
		v.custom_minimum_size.x = 268
		v.add_child(tulisan(String(p.get("tingkat", Ranked.TINGKAT[ke][0])), 38, UI.EMAS, true))
		v.add_child(tulisan("%s poin" % UI.ribuan(poin), 21, UI.KAIN, true))
		v.add_child(sela(0, 4))
		var naik := ke + 1 < Ranked.TINGKAT.size()
		if naik:
			var dari: int = Ranked.TINGKAT[ke][1]
			var sampai: int = Ranked.TINGKAT[ke + 1][1]
			v.add_child(batang(clampf(float(poin - dari) / (sampai - dari), 0.0, 1.0), UI.EMAS, 8))
		v.add_child(tulisan("%d poin lagi ke %s" % [int(Ranked.TINGKAT[ke + 1][1]) - poin, Ranked.TINGKAT[ke + 1][0]] if naik else "Tingkat tertinggi", 17, Color(UI.KAIN, 0.8)))
		k.isian.add_child(v)
	# Ajakan utama. Seluruh kartu bisa ditekan, jadi ini hanya gambar.
	var a := PanelContainer.new()
	a.add_theme_stylebox_override("panel", Kaca.buat({"tepi": UI.CABAI.lightened(0.2), "tebal": 2.0, "atas": UI.CABAI.darkened(0.18), "bawah": UI.CABAI.darkened(0.42), "sudut": [10.0, 10.0, 10.0, 10.0]}).isian(20, 8))
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := tulisan("Main ranked", 25, UI.KAIN, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.add_child(l)
	a.position = Vector2(24, t - 88)
	a.size = Vector2(minf(392.0, k.size.x - 48.0), 64)
	k.isian.add_child(a)

## Poin diambil dari server saat menu dibuka, paling sering sekali dalam 20 detik.
func _segarkan_ranked(k: Button) -> void:
	var r: Dictionary = app.ranked_milik()
	if bool(r.get("contoh", false)) or not Online.sudah_masuk() or Time.get_ticks_msec() < int(r.get("segar_lagi", 0)):
		return
	r["segar_lagi"] = Time.get_ticks_msec() + 20000
	var akun := Online.username
	var hasil := await Online.profil_ranked()
	if not hasil["ok"] or akun != Online.username:
		return
	r["profil"] = hasil["data"]
	if is_instance_valid(k) and is_instance_valid(self):
		_isi_ranked(k)

func _isi_mabar(r: Rect2) -> Array:
	var dua := _belah(r, 0.5)
	return [_foto(dua[0], {"judul": Bahasa.t("Main bareng"), "sub": "WiFi atau kode online", "ukuran_judul": 40, "foto": load(FOTO % "seru"), "fokus": Vector2(0.4, 0.4)}, app.buka_mabar.bind(0)),
		_foto(dua[1], {"judul": "Masuk Online", "sub": "Ranked, seru-seruan, chat, dan teman", "ukuran_judul": 40, "foto": load(FOTO % "ranked"), "fokus": Vector2(0.75, 0.6)}, app.pilih_online)]

func _isi_tim(r: Rect2) -> Array:
	var dua := _belah(r, 0.56)
	var kanan := _baris_rata(dua[1], 0.5)
	var a: Rect2 = dua[0]
	var saya := _foto(a, {"judul": Bahasa.t("Tim saya"), "sub": String(Data.tim.get("nama", "")), "utama": true, "ukuran_judul": 48, "foto": load(FOTO % "turnamen"), "fokus": Vector2(0.9, 0.5)}, app.buka_tab.bind("tim", 1))
	var lg: Control = app._logo(Data.tim_laga(Data.tim), 150)
	lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lg.position = Vector2(30, a.size.y - 190)
	saya.isian.add_child(lg)
	# Pemainmu sendiri, dengan seragam timmu, berdiri di dalam kartunya.
	app.pajang(0, Data.tim_laga(Data.tim), 4, a.end + Vector2(-a.size.x * 0.32, -34), a.size.y * 0.9, -16.0)
	pemain_di_sini()
	return [saya, _foto(kanan[0], {"judul": Bahasa.t("Transfer"), "sub": "Bursa pemain", "ukuran_judul": 34, "foto": load(FOTO % "event"), "fokus": Vector2(0.42, 0.5)}, app.show_screen.bind("transfer")),
		_foto(kanan[1], {"judul": Bahasa.t("Piala"), "sub": "Lemari piala", "ukuran_judul": 34, "benda": load(G % "piala4")}, app.buka_tab.bind("lemari", 0))]

func _isi_toko(r: Rect2) -> Array:
	var dua := _belah(r, 0.46)
	var kanan := _baris_rata(dua[1], 0.5)
	var k1 := _kolom_rata(kanan[0], 2)
	var k2 := _kolom_rata(kanan[1], 2)
	return [_foto(dua[0], {"judul": "Gacha", "sub": "Kumpulkan Kartu Pahlawan", "utama": true, "ukuran_judul": 48, "benda": load("res://assets/kartu/bungkus.webp"), "tinggi_benda": 0.86}, app.buka_pusat.bind(7)),
		_foto(k1[0], {"judul": Bahasa.t("Jalur hadiah"), "sub": "XP jadi hadiah gratis", "ikon": "tangga", "warna_ikon": UI.EMAS}, app.buka_tab.bind("toko", 0)),
		_foto(k1[1], {"judul": "Perlengkapan", "sub": "Bola, seragam, selebrasi", "benda": load(G % "seragam"), "tinggi_benda": 0.62}, app.buka_tab.bind("toko", 1)),
		_foto(k2[0], {"judul": "Kotak hadiah", "sub": "Hadiah misi dan musim", "ikon": "hadiah", "warna_ikon": UI.EMAS}, app.buka_pusat.bind(2)),
		_foto(k2[1], {"judul": "Misi online", "sub": "Khusus Mode Online", "ikon": "bintang", "warna_ikon": UI.EMAS}, app.buka_pusat.bind(3))]
