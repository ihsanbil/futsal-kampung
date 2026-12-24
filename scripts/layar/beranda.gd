extends "res://scripts/layar/dasar.gd"
## Layar utama: kartu-kartu mode di kiri, pemainmu di kanan.

const LogoGame = preload("res://scripts/logo_game.gd")
const Kartu = preload("res://scripts/layar/kartu.gd")
const G := "res://assets/menu/%s.png"

func _kartu(r: Rect2, isi_: Dictionary, tekan: Callable) -> Button:
	var k := Kartu.new()
	for n in isi_:
		k.set(n, isi_[n])
	k.pressed.connect(tekan)
	taruh(k, r.position, r.size)
	return k

func isi() -> void:
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2(w - minf(330.0, w * 0.24), h - 56), 520.0, -16.0)
	var lg := LogoGame.new()
	taruh(lg, Vector2(TEPI, 14), Vector2(392, 140))
	var y := 166.0
	var ber: Dictionary = app._lawan_karier()
	_kartu(Rect2(TEPI, y, 330, 268), {"judul": ["Main"], "sub": "Lawan komputer atau teman", "besar": true, "pita": "SATU LAYAR"}, func() -> void: app.buka_vs())
	_kartu(Rect2(TEPI + 340, y, 312, 128), {"judul": ["Turnamen"], "sub": ("Lawan " + String(ber["nama"])) if not ber.is_empty() else "Piala berikutnya", "gambar": load(G % ("piala%d" % (int(Data.karier.get("tingkat", 1)) - 1))), "miring": 10.0}, app.show_screen.bind("karier"))
	_kartu(Rect2(TEPI + 340, y + 140, 312, 128), {"judul": ["Mabar WiFi"], "sub": "Tiap orang pakai HP sendiri", "panas": true, "gambar": null, "miring": 10.0}, app.show_screen.bind("mabar"))
	_kartu(Rect2(TEPI, y + 280, 321, 122), {"judul": ["Tim saya"], "sub": "Seragam dan pemain", "gambar": load(G % "seragam"), "miring": 0.0, "ukuran_gambar": 96.0}, app.show_screen.bind("tim"))
	_kartu(Rect2(TEPI + 333, y + 280, 308, 122), {"judul": ["Latihan"], "sub": "Asah, lalu tantangan", "gambar": load(G % "kerucut"), "miring": 0.0, "ukuran_gambar": 96.0}, app.show_screen.bind("latihan"))
	var siap := 0
	Data.segarkan_misi()
	for m in Data.misi.get("daftar", []):
		siap += int(not m["diambil"] and int(m["progres"]) >= int(m["target"]))
	_kartu(Rect2(TEPI, y + 414, 232, 62), {"judul": ["Misi dan toko"], "panas": true, "miring": 0.0, "pita": "%d HADIAH" % siap if siap > 0 else "", "pita_warna": UI.EMAS}, app.show_screen.bind("toko"))
	_kartu(Rect2(TEPI + 244, y + 414, 166, 62), {"judul": ["Transfer"], "miring": 0.0}, app.show_screen.bind("transfer"))
	_kartu(Rect2(TEPI + 422, y + 414, 219, 62), {"judul": ["Lemari piala"], "miring": 0.0}, app.show_screen.bind("lemari"))
	_profil()
	var kaki := baris(12)
	kaki.add_child(tulisan("Bilhaqtech", 16, UI.SAMAR))
	kaki.add_child(app._sosmed(22, UI.SAMAR, false))
	add_child(kaki)
	kaki.reset_size()
	kaki.position = Vector2(w - TEPI - kaki.get_combined_minimum_size().x, h - 36)
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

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
	var k := IconButton.new()
	k.kind = "keluar"
	k.bg = UI.KAIN
	k.pressed.connect(func() -> void:
		Data.simpan()
		get_tree().quit())
	taruh(k, Vector2(w - TEPI - 116, 122), Vector2(52, 52))
