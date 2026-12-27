extends "res://scripts/layar/dasar.gd"
## Pilihan pertama sesudah pembuka: Mode Offline langsung beranda tanpa
## akun, atau Mode Online yang wajib masuk akun sebelum beranda online,
## chat, teman, Seru-seruan, dan Ranked. Pemain yang sesinya tersimpan
## memilih Online langsung lanjut tanpa login ulang.

const LogoGame = preload("res://scripts/logo_game.gd")

func isi() -> void:
	var lg := LogoGame.new()
	taruh(lg, Vector2(TEPI, 14), Vector2(392, 140))
	var judul := tulisan("PILIH CARA MAIN", 36, UI.KAIN, true)
	judul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(judul, Vector2(0, 146), Vector2(w, 46))
	var sub := tulisan("Dua cara masuk, save dan menunya beda", 18, UI.SAMAR)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(sub, Vector2(0, 190), Vector2(w, 26))
	var lb := (w - TEPI * 2.0 - 20.0) * 0.5
	var y := 228.0
	var tg := h - y - 40.0
	_kartu(Rect2(TEPI, y, lb, tg), "bola", UI.DAUN, "MODE OFFLINE", "TANPA AKUN",
		[["main", "Langsung main, tanpa akun"],
			["piala", "Karier, liga, toko, dan laga jalan"],
			["simpan", "Save tersimpan di HP ini"]],
		"Main Offline", func() -> void: app.pilih_offline())
	var sub_online := [["akun", "Masuk atau daftar akun dulu"],
		["chat", "Chat, teman, Seru-seruan, Ranked"],
		["dunia", "Save awan ikut akunmu"]]
	if Online.sudah_masuk():
		sub_online[0] = ["akun", "Sudah masuk sebagai " + Online.username]
	_kartu(Rect2(TEPI + lb + 20.0, y, lb, tg), "dunia", UI.KUNYIT, "MODE ONLINE", "AKUN + CHAT",
		sub_online, "Masuk Online", func() -> void: app.pilih_online())
	petunjuk([["A", "Pilih"], ["B", "Keluar"]])

## Kartu pilihan: ikon besar dalam lingkaran warna, judul rata kiri,
## daftar isi berikon, tombol selebar kartu di kaki. Bukan balok kosong
## berteks tengah.
func _kartu(r: Rect2, ikon: String, warna: Color, judul: String, pita: String,
		baris_teks: Array, tombol: String, tekan: Callable) -> void:
	var v := panel(r, "", {"miring": 10.0, "tepi": Color(warna, 0.9), "tebal": 2.5,
		"pijar": 6.0, "atas": Color(warna.darkened(0.66), 0.94),
		"bawah": Color(0.02, 0.05, 0.09, 0.96)}, 14)
	var kepala := baris(16)
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.95)
	ls.set_corner_radius_all(44)
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.custom_minimum_size = Vector2(88, 88)
	var ic := UI.icon(ikon, 58, Color("10222e"))
	ic.size = Vector2(58, 58)
	ic.position = Vector2(15, 15)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.add_child(ic)
	kepala.add_child(lingkaran)
	var teks_kepala := kolom(2)
	teks_kepala.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	teks_kepala.add_child(tulisan(pita, 16, warna, true))
	teks_kepala.add_child(tulisan(judul, 40, UI.KAIN, true))
	kepala.add_child(teks_kepala)
	v.add_child(kepala)
	v.add_child(garis())
	for t in baris_teks:
		var mini := PanelContainer.new()
		mini.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
			"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": Color(warna, 0.4), "tebal": 1.0,
			"atas": Color(0.04, 0.08, 0.13, 0.82),
			"bawah": Color(0.02, 0.05, 0.09, 0.88)}).isian(16, 14))
		mini.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(mini)
		var b := baris(14)
		mini.add_child(b)
		var ic2 := UI.icon(String(t[0]), 38, warna)
		ic2.custom_minimum_size = Vector2(38, 38)
		ic2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(ic2)
		var l := tulisan(String(t[1]), 21, UI.KAIN)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(l)
	v.add_child(sela())
	var b := tombol_utama(tombol, "", tekan, 76.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(b)
