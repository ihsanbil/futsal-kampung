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
	var lb := (w - TEPI * 2.0 - 20.0) * 0.5
	var y := 214.0
	var tg := h - y - 40.0
	_kartu(Rect2(TEPI, y, lb, tg), "bola", UI.KUNYIT, "OFFLINE",
		[["main", "Langsung main, tanpa akun"],
			["piala", "Karier, turnamen, latihan, dan lawan teman"],
			["simpan", "Progres tersimpan di perangkat ini"]],
		"Main offline", func() -> void: app.pilih_offline())
	var sub_online := [["akun", "Pakai akun, daftarnya gratis"],
		["tangga", "Ranked, seru-seruan, teman, dan chat"],
		["dunia", "Progres ikut akunmu ke HP atau PC lain"]]
	if Online.sudah_masuk():
		sub_online[0] = ["akun", "Sudah masuk sebagai " + Online.username]
	_kartu(Rect2(TEPI + lb + 20.0, y, lb, tg), "dunia", UI.KUNYIT, "ONLINE",
		sub_online, "Main online", func() -> void: app.pilih_online())
	petunjuk([["A", "Pilih"], ["B", "Keluar"]])

## Satu cara main: judul, tiga keterangan berikon, dan tombolnya.
func _kartu(r: Rect2, ikon: String, warna: Color, judul: String, baris_teks: Array, tombol: String, tekan: Callable) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", kartu_kaca().isian(26, 22))
	taruh(p, r.position, r.size)
	var v := kolom(16)
	p.add_child(v)
	var atas := baris(16)
	atas.add_child(lambang(ikon, 72.0, warna))
	var jt := tulisan(judul, 38, UI.KAIN, true)
	jt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	atas.add_child(jt)
	v.add_child(atas)
	v.add_child(garis())
	v.add_child(sela())
	for t in baris_teks:
		var b := baris(14)
		b.add_child(UI.icon(String(t[0]), 30, warna))
		var l := tulisan(String(t[1]), 21)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(l)
		v.add_child(b)
	v.add_child(sela())
	var tb := tombol_utama(tombol, "", tekan, 76.0)
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(tb)
