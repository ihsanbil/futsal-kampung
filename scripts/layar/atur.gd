extends "res://scripts/layar/dasar.gd"
## Atur, bagian Permainan.

const Kamera = preload("res://scripts/kamera.gd")

func isi() -> void:
	kepala("Atur", "Versi %s, buatan Bilhaqtech" % ProjectSettings.get_setting("application/config/version", ""))
	tab(app.TAB_ATUR, 0, app.buka_atur)
	var v := panel(Rect2(TEPI, 152, 690, 0), "", {}, 8)
	pilihan(v, "Bahasa", ["Indonesia", "English"], Settings.bahasa, func(i: int) -> void:
		Settings.bahasa = i
		_simpan())
	_baris(v, "Bantuan bidik", ["Penuh", "Sedang", "Manual"], "assist")
	_baris(v, "Level komputer", Settings.LEVEL, "level")
	# lima tombol selebar bawaan menyisakan labelnya sempit dan kolomnya
	# geser dari baris lain; teksnya pendek, jadi tombolnya dipersempit
	pilihan(v, "Kecepatan permainan", ["-2", "-1", "0", "+1", "+2"], Settings.kecepatan + 2, func(i: int) -> void:
		Settings.kecepatan = i - 2
		_simpan(), 76.0)
	pilihan(v, "Lama babak", ["2 menit", "3 menit", "5 menit"], [2, 3, 5].find(Settings.half_minutes), func(i: int) -> void:
		Settings.half_minutes = [2, 3, 5][i]
		_simpan())
	_baris(v, "Ganti pemain saat bertahan", ["Manual", "Otomatis", "Cepat"], "ganti_otomatis")
	_baris(v, "Ulangan gol", ["Mati", "Nyala"], "ulangan")
	_baris(v, "Nama pemain", ["Mati", "Aktif", "Timku", "Semua"], "nama_pemain")
	_baris(v, "Tampilkan fps", ["Tidak", "Ya"], "show_fps")
	var b := baris()
	var l := tulisan("Kamera laga", 19)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(l)
	var t := UI.button("%s, atur sendiri" % Kamera.NAMA[Settings.kamera], Color.WHITE, Vector2(216, 44), 17)
	t.pressed.connect(func() -> void: app.show_screen("kamera"))
	b.add_child(t)
	v.add_child(b)
	# Jalan pintas yang paling sering dicari pemain, supaya tidak perlu
	# menebak tab: posisi dan ukuran tombol, serta nama tim.
	var pintas := panel(Rect2(TEPI + 714, 152, w - TEPI * 2.0 - 714, 0), "Sering dicari", {}, 10)
	var atur_tombol := UI.button("Atur tombol", UI.KUNYIT, Vector2(0, 64), 20)
	atur_tombol.pressed.connect(func() -> void: app.buka_atur(1))
	pintas.add_child(atur_tombol)
	pintas.add_child(paragraf("Geser posisi dan ubah ukuran tombol layar sentuh satu per satu.", 16))
	var nama_tim := UI.button("Nama tim", Color.WHITE, Vector2(0, 64), 20)
	nama_tim.pressed.connect(func() -> void:
		var Tim = preload("res://scripts/layar/tim.gd")
		Tim._kini = 0
		app.show_screen("tim"))
	pintas.add_child(nama_tim)
	pintas.add_child(paragraf("Ganti nama, kode, dan logo timmu di Tim saya, Logo & nama.", 16))
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])

func _baris(v: Node, nama: String, teks: Array, kunci: String) -> void:
	pilihan(v, nama, teks, int(Settings.get(kunci)), func(i: int) -> void:
		Settings.set(kunci, i == 1 if Settings.get(kunci) is bool else i)
		_simpan())

func _simpan() -> void:
	Settings.save_settings()
	ulang()
