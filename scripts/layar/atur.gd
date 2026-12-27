extends "res://scripts/layar/dasar.gd"
## Atur, bagian Permainan. Dua kolom kartu supaya tidak ada baris yang
## bocor di tepi bawah dan kolom pilihan rata.

const Kamera = preload("res://scripts/kamera.gd")

func isi() -> void:
	kepala("Atur", "Versi %s, buatan Bilhaqtech" % ProjectSettings.get_setting("application/config/version", ""))
	tab(app.TAB_ATUR, 0, app.buka_atur)
	var lebar := (w - TEPI * 2.0 - 20.0) * 0.5
	var kiri := panel(Rect2(TEPI, 152, lebar, 0), "", {}, 10)
	_kepala_panel(kiri, "bola", UI.DAUN, "Permainan")
	# Bahasa paling sering dicari: kartu aksen sendiri di atas kolom kiri.
	var bahasa := PanelContainer.new()
	bahasa.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
		"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": Color(UI.KUNYIT, 0.8), "tebal": 2.0,
		"atas": Color(UI.KUNYIT.darkened(0.68), 0.94),
		"bawah": Color(0.02, 0.05, 0.09, 0.95)}).isian(14, 10))
	kiri.add_child(bahasa)
	var bb := baris(12)
	bahasa.add_child(bb)
	bb.add_child(UI.icon("dunia", 40, UI.KUNYIT))
	var bt := kolom(0)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bt.add_child(tulisan("Bahasa", 21, UI.KAIN, true))
	bt.add_child(tulisan("Language", 15, UI.SAMAR))
	bb.add_child(bt)
	for i in 2:
		var t := UI.button(["Indonesia", "English"][i],
			UI.KUNYIT if i == Settings.bahasa else Color.WHITE, Vector2(132, 52), 18)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.pressed.connect(func() -> void:
			Settings.bahasa = i
			_simpan())
		bb.add_child(t)
	_baris(kiri, "Bantuan bidik", ["Penuh", "Sedang", "Manual"], "assist")
	_baris(kiri, "Level komputer", Settings.LEVEL, "level")
	pilihan(kiri, "Kecepatan permainan", ["-2", "-1", "0", "+1", "+2"], Settings.kecepatan + 2, func(i: int) -> void:
		Settings.kecepatan = i - 2
		_simpan(), 62.0, 196.0)
	pilihan(kiri, "Lama babak", ["2 menit", "3 menit", "5 menit"], [2, 3, 5].find(Settings.half_minutes), func(i: int) -> void:
		Settings.half_minutes = [2, 3, 5][i]
		_simpan(), 104.0, 196.0)
	var kanan := panel(Rect2(TEPI + lebar + 20.0, 152, lebar, 0), "", {}, 10)
	_kepala_panel(kanan, "taktik", UI.EMAS, "Laga")
	_baris(kanan, "Ganti pemain saat bertahan", ["Manual", "Otomatis", "Cepat"], "ganti_otomatis")
	_baris(kanan, "Ulangan gol", ["Mati", "Nyala"], "ulangan")
	_baris(kanan, "Nama pemain", ["Mati", "Aktif", "Timku", "Semua"], "nama_pemain")
	_baris(kanan, "Tampilkan fps", ["Tidak", "Ya"], "show_fps")
	var b := baris(8)
	var l := tulisan("Kamera laga", 19)
	l.custom_minimum_size.x = 196
	b.add_child(l)
	var t := UI.button("%s, atur sendiri" % Kamera.NAMA[Settings.kamera], Color.WHITE, Vector2(216, 44), 17)
	t.pressed.connect(func() -> void: app.show_screen("kamera"))
	b.add_child(t)
	kanan.add_child(b)
	kanan.add_child(garis())
	var simpan_b := baris(10)
	simpan_b.add_child(UI.icon("simpan", 26, UI.DAUN))
	simpan_b.add_child(paragraf("Semua pengaturan tersimpan otomatis di perangkat ini.", 16, UI.SAMAR))
	kanan.add_child(simpan_b)
	# Jalan pintas yang paling sering dicari pemain, strip lebar di bawah
	# dua kolom supaya tidak perlu menebak tab.
	var pintas := panel(Rect2(TEPI, h - 188, w - TEPI * 2.0, 128), "", {}, 10)
	_kepala_panel(pintas, "cari", Color("ff5f9e"), "Sering dicari")
	var pb := baris(16)
	pintas.add_child(pb)
	var atur_tombol := UI.button("Atur tombol", UI.KUNYIT, Vector2(0, 56), 20)
	atur_tombol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atur_tombol.pressed.connect(func() -> void: app.buka_atur(1))
	pb.add_child(atur_tombol)
	var nama_tim := UI.button("Nama tim", Color.WHITE, Vector2(0, 56), 20)
	nama_tim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nama_tim.pressed.connect(func() -> void:
		var Tim = preload("res://scripts/layar/tim.gd")
		Tim._kini = 0
		app.show_screen("tim"))
	pb.add_child(nama_tim)
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])

func _kepala_panel(v: VBoxContainer, ikon: String, warna: Color, teks: String) -> void:
	var b := baris(10)
	b.add_child(UI.icon(ikon, 28, warna))
	b.add_child(tulisan(teks.to_upper(), 21, UI.KAIN, true))
	v.add_child(b)

func _baris(v: Node, nama: String, teks: Array, kunci: String) -> void:
	pilihan(v, nama, teks, int(Settings.get(kunci)), func(i: int) -> void:
		Settings.set(kunci, i == 1 if Settings.get(kunci) is bool else i)
		_simpan(), 82.0 if teks.size() > 3 else 104.0, 196.0)

func _simpan() -> void:
	Settings.save_settings()
	ulang()
