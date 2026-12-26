extends "res://scripts/layar/dasar.gd"
## Pilihan pertama sesudah pembuka: Mode Offline langsung beranda tanpa
## akun, atau Mode Online yang wajib masuk akun sebelum beranda online,
## chat, teman, Seru-seruan, dan Ranked. Pemain yang sesinya tersimpan
## memilih Online langsung lanjut tanpa login ulang.

const LogoGame = preload("res://scripts/logo_game.gd")

func isi() -> void:
	var lg := LogoGame.new()
	taruh(lg, Vector2(TEPI, 14), Vector2(392, 140))
	var judul := tulisan("PILIH CARA MAIN", 34, UI.KAIN, true)
	judul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(judul, Vector2(0, 150), Vector2(w, 44))
	var lb := (w - TEPI * 2.0 - 20.0) * 0.5
	var y := 208.0
	var tg := h - y - 56.0
	_kartu(Rect2(TEPI, y, lb, tg), "bola", UI.DAUN, "MODE OFFLINE",
		["Langsung main, tanpa akun",
			"Karier, liga, toko, dan laga jalan",
			"Save tersimpan di HP ini"],
		"Main Offline", func() -> void: app.pilih_offline())
	var sub_online := ["Masuk atau daftar akun dulu",
		"Chat, teman, Seru-seruan, Ranked",
		"Save awan ikut akunmu"]
	if Online.sudah_masuk():
		sub_online = ["Sudah masuk sebagai " + Online.username,
			"Chat, teman, Seru-seruan, Ranked",
			"Save awan ikut akunmu"]
	_kartu(Rect2(TEPI + lb + 20.0, y, lb, tg), "dunia", UI.KUNYIT, "MODE ONLINE",
		sub_online, "Masuk Online", func() -> void: app.pilih_online())
	petunjuk([["A", "Pilih"], ["B", "Keluar"]])

func _kartu(r: Rect2, ikon: String, warna: Color, judul: String,
		baris_teks: Array, tombol: String, tekan: Callable) -> void:
	var v := panel(r, "", {"tepi": warna, "tebal": 3.0,
		"atas": Color(warna.darkened(0.72), 0.88)}, 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := UI.icon(ikon, 84, warna)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var j := tulisan(judul, 38, UI.KAIN, true)
	j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(j)
	for t in baris_teks:
		var l := tulisan(String(t), 19, UI.SAMAR)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	v.add_child(sela(0, 10))
	var b := tombol_utama(tombol, "", tekan, 72.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = minf(380.0, r.size.x - 90.0)
	v.add_child(b)
