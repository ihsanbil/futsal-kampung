extends "res://scripts/layar/dasar.gd"
## Layar utama: kartu-kartu mode di kiri, pemainmu di kanan.

const LogoGame = preload("res://scripts/logo_game.gd")
const Kartu = preload("res://scripts/layar/kartu.gd")
const Jalan = preload("res://scripts/jalan.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Bahasa = preload("res://scripts/bahasa.gd")
static var kelompok := ""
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
	# Beranda berkelompok: empat kartu besar saja, pilihan di dalamnya.
	# Semua menu lama tetap tercapai dua ketuk, home tidak menumpuk.
	var siap := 0
	Data.segarkan_misi()
	for m in Data.misi.get("daftar", []):
		siap += int(not m["diambil"] and int(m["progres"]) >= int(m["target"]))
	_kartu(Rect2(TEPI, y, 330, 268), {"judul": [Bahasa.t("Main")], "sub": "Cepat, karier, latihan", "besar": true, "pita": "SATU LAYAR"}, func() -> void: _buka_kelompok("main"))
	_kartu(Rect2(TEPI + 340, y, 312, 268), {"judul": ["Online"], "sub": "Seru-seruan, Ranked, teman, chat" if app.mode == "online" else "WiFi, kode, masuk online", "gambar": null, "ikon": "dunia", "miring": 10.0, "panas": app.mode == "online", "pita": "ONLINE" if app.mode == "online" else "OFFLINE", "pita_warna": UI.KUNYIT}, func() -> void: _buka_kelompok("online"))
	_kartu(Rect2(TEPI, y + 280, 330, 196), {"judul": ["Tim"], "sub": "Tim saya, transfer, piala", "gambar": load(G % "seragam"), "miring": 0.0, "ukuran_gambar": 72.0, "huruf": 34}, func() -> void: _buka_kelompok("tim"))
	_kartu(Rect2(TEPI + 340, y + 280, 312, 196), {"judul": ["Toko"], "sub": "Misi, kotak hadiah, perlengkapan", "ikon": "hadiah", "miring": 0.0, "huruf": 34, "pita": "%d HADIAH" % siap if siap > 0 else "", "pita_warna": UI.EMAS}, func() -> void: _buka_kelompok("toko"))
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


## Panel kelompok di atas beranda: kartu pilihan besar berikon.
func _buka_kelompok(nama: String) -> void:
	kelompok = nama
	ulang()

func _pilihan() -> Array:
	match kelompok:
		"main":
			return [["bola", "Main cepat", "Lawan komputer atau teman", func() -> void: app.buka_vs()],
				["piala", Bahasa.t("Perjalanan"), Jalan.nama_berikut(), func() -> void: app.show_screen("jalan")],
				["bintang", Bahasa.t("Karier pemain"), "Jadi satu pemain, dari kampung", func() -> void: app.buka_legenda()],
				["kerucut", Bahasa.t("Latihan"), "Asah skill dan tantangan", func() -> void: app.show_screen("latihan")],
				["piala", Bahasa.t("Turnamen"), "Liga lokal dan piala", func() -> void: app.show_screen("karier")]]
		"online":
			if app.mode == "online":
				return [["teman", "Seru-seruan", "Santai, lintas platform", func() -> void: app.show_screen("mabar")],
					["piala", "Ranked", "Sesama platform, poin dan papan", func() -> void: app.show_screen("ranked")],
					["teman", "Teman", "Daftar teman dan undangan", func() -> void: Chat.buka_teman()],
					["chat", "Chat global", "Ngobrol sopan bareng pemain", func() -> void: Chat.buka()],
					["riwayat", "Riwayat laga", "Hasil online terakhir", func() -> void: app.buka_pusat(1)],
					["piala", "Turnamen online", "Jadwal dan bagan", func() -> void: app.buka_pusat(4)],
					["bintang", "Misi online", "Misi harian khusus online", func() -> void: app.buka_pusat(3)],
				["kalender", "Event", "Event berjalan dan hadiahnya", func() -> void: app.buka_pusat(6)]]
			return [["teman", Bahasa.t("Main bareng"), "WiFi atau kode online", func() -> void: app.show_screen("mabar")],
				["dunia", "Masuk Online", "Chat, teman, Seru-seruan, Ranked", func() -> void: app.pilih_online()],
				["lonceng", "Pengumuman", "Kabar dari HAQ Studio", func() -> void: app.buka_pusat(0)]]
		"tim":
			return [["seragam", Bahasa.t("Tim saya"), "Seragam dan pemain", func() -> void: app.show_screen("tim")],
				["ganti", Bahasa.t("Transfer"), "Bursa pemain", func() -> void: app.show_screen("transfer")],
				["piala", Bahasa.t("Piala"), "Lemari piala", func() -> void: app.show_screen("lemari")]]
		"toko":
			return [["bintang", Bahasa.t("Misi & toko"), "Misi harian dan jalur hadiah", func() -> void: app.show_screen("toko")],
				["hadiah", "Kotak hadiah", "Hadiah misi dan musim", func() -> void: app.buka_pusat(2)],
				["seragam", "Perlengkapan", "Bola, seragam, selebrasi", func() -> void: app.show_screen("toko")],
				["bintang", "Misi online", "Khusus Mode Online", func() -> void: app.buka_pusat(3)],
				["hadiah", "Gacha", "Koin hasil main, kosmetik saja", func() -> void: app.buka_pusat(7)]]
	return []

func _panel_kelompok(nama: String) -> void:
	var gelap := ColorRect.new()
	gelap.color = Color(0, 0, 0, 0.62)
	gelap.size = Vector2(w, h)
	add_child(gelap)
	var judul: String = {"main": "Main", "online": "Online", "tim": "Tim", "toko": "Toko"}.get(nama, nama)
	var p := panel(Rect2(TEPI + 70, 150, 560, h - 210), "", {"tepi": UI.KUNYIT, "tebal": 2.0}, 14)
	var kepala := baris(12)
	kepala.add_child(UI.judul(judul, 32, UI.KAIN))
	var tutup_b := UI.button("Tutup", Color.WHITE, Vector2(120, 48), 18)
	tutup_b.pressed.connect(func() -> void:
		kelompok = ""
		ulang())
	kepala.add_child(tutup_b)
	p.add_child(kepala)
	var gl := ScrollContainer.new()
	gl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(gl)
	var v := kolom(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gl.add_child(v)
	for it in _pilihan():
		var b := UI.button(String(it[1]) + "\n" + String(it[2]), UI.KUNYIT, Vector2(0, 76), 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tekan: Callable = it[3]
		b.pressed.connect(func() -> void:
			kelompok = ""
			tekan.call())
		v.add_child(b)
