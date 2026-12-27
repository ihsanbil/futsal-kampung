extends "res://scripts/layar/dasar.gd"
## Atur, bagian Aksesibilitas: ukuran huruf, kontras, getar, kurangi gerak.

func isi() -> void:
	kepala("Atur", "Aksesibilitas")
	tab(app.TAB_ATUR, 6, app.buka_atur)
	var v := kolom(12)
	taruh(v, Vector2(TEPI, 152), Vector2(742, 472))
	_kartu(v, "aturan", UI.KUNYIT, "Ukuran huruf", "Tulisan menu jadi lebih besar",
		["Biasa", "Besar", "Sangat besar"], Settings.huruf_besar,
		func(i: int) -> void:
			Settings.huruf_besar = i
			_simpan())
	_kartu(v, "mata", UI.DAUN, "Kontras tulisan", "Tulisan kedua dibuat seterang tulisan utama",
		["Biasa", "Tinggi"], int(Settings.kontras_tinggi),
		func(i: int) -> void:
			Settings.kontras_tinggi = i == 1
			_simpan())
	_kartu(v, "hp", UI.EMAS, "Getar HP", "Hanya untuk gol dan tombol penting",
		["Mati", "Nyala"], int(Settings.getar_hp),
		func(i: int) -> void:
			Settings.getar_hp = i == 1
			if Settings.getar_hp:
				Input.vibrate_handheld(60)
			_simpan())
	_kartu(v, "lari", Color("ff5f9e"), "Kurangi gerak", "Ayunan kamera dan gerakan latar dimatikan",
		["Mati", "Nyala"], int(Settings.kurangi_gerak),
		func(i: int) -> void:
			Settings.kurangi_gerak = i == 1
			_simpan())
	_contoh()
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])

## Satu pengaturan satu kartu: ikon lingkaran, nama, keterangan, pilihan.
func _kartu(induk: VBoxContainer, ikon: String, warna: Color, nama: String,
		ket: String, opsi: Array, kini: int, pilih: Callable) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
		"sudut": [14.0, 14.0, 14.0, 14.0], "tepi": Color(warna, 0.55), "tebal": 1.5,
		"atas": Color(warna.darkened(0.72), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(16, 11))
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	induk.add_child(p)
	var b := baris(14)
	p.add_child(b)
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.95)
	ls.set_corner_radius_all(26)
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.custom_minimum_size = Vector2(52, 52)
	lingkaran.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ic := UI.icon(ikon, 34, Color("10222e"))
	ic.size = Vector2(34, 34)
	ic.position = Vector2(9, 9)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.add_child(ic)
	b.add_child(lingkaran)
	var teks := kolom(1)
	teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	teks.add_child(tulisan(nama, 21, UI.KAIN, true))
	teks.add_child(tulisan(ket, 16, UI.SAMAR))
	b.add_child(teks)
	for i in opsi.size():
		var t := UI.button(String(opsi[i]), UI.KUNYIT if i == kini else Color.WHITE,
			Vector2(118, 48), 17)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.pressed.connect(func() -> void: pilih.call(i))
		b.add_child(t)

## Contoh hidup di kanan: judul, teks, dan tombol persis seperti menu,
## ikut berubah saat ukuran huruf atau kontras diganti.
func _contoh() -> void:
	var v := panel(Rect2(TEPI + 762, 152, w - TEPI * 2.0 - 762, 472), "",
		{"tepi": Color(UI.KUNYIT, 0.6), "tebal": 1.5}, 12)
	var kepala := baris(10)
	kepala.add_child(UI.icon("cek", 30, UI.DAUN))
	kepala.add_child(tulisan("CONTOH", 21, UI.KAIN, true))
	v.add_child(kepala)
	v.add_child(tulisan("Terbaca jelas", 27, UI.KAIN, true))
	v.add_child(paragraf("Tulisan kedua tetap terbaca di layar kecil, tombol tetap besar dan berikon.", 18, UI.SAMAR))
	var contoh_tombol := UI.button("Main cepat", UI.KUNYIT, Vector2(0, 56), 20)
	v.add_child(contoh_tombol)
	v.add_child(sela())
	v.add_child(garis())
	for it in [["aturan", "Huruf", ["Biasa", "Besar", "Sangat besar"][Settings.huruf_besar]],
			["mata", "Kontras", "Tinggi" if Settings.kontras_tinggi else "Biasa"],
			["hp", "Getar HP", "Nyala" if Settings.getar_hp else "Mati"],
			["lari", "Kurangi gerak", "Nyala" if Settings.kurangi_gerak else "Mati"]]:
		var b := baris(10)
		b.add_child(UI.icon(String(it[0]), 26, UI.KUNYIT))
		var l := tulisan(String(it[1]), 18, UI.SAMAR)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(l)
		b.add_child(tulisan(String(it[2]), 18, UI.KAIN, true))
		v.add_child(b)

func _simpan() -> void:
	Settings.save_settings()
	ulang()
