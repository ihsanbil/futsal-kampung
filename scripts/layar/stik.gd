extends "res://scripts/layar/dasar.gd"
## Atur, bagian Stik: arti tiap tombol stik sungguhan, bisa diganti.

const Stik = preload("res://scripts/stik.gd")
var _menunggu := ""

class Lambang extends Control:
	var tombol := "A"
	func _draw() -> void:
		Pad.lambang(self, tombol, size * 0.5, 16)

func isi() -> void:
	kepala("Atur", "Stik Bluetooth atau USB")
	tab(app.TAB_ATUR, 2, app.buka_atur)
	var v := panel(Rect2(TEPI, 140, 790, 0), "", {}, 4)
	var j := baris(10)
	for it in [["", 190], ["Bawa bola", 290], ["Bertahan", 270]]:
		var l := tulisan(it[0], 16, UI.SAMAR)
		l.custom_minimum_size.x = it[1]
		j.add_child(l)
	v.add_child(j)
	for f in Stik.FUNGSI:
		var b := baris(10)
		var t := UI.button("", UI.KUNYIT if _menunggu == f else Color.WHITE, Vector2(180, 44), 16)
		if _menunggu == f:
			t.text = "Tekan tombolnya"
		else:
			var lb := Lambang.new()
			lb.tombol = Settings.pad_tombol[f]
			lb.set_anchors_preset(Control.PRESET_FULL_RECT)
			lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.add_child(lb)
		t.pressed.connect(_tunggu.bind(f))
		b.add_child(t)
		for i in 2:
			var l := tulisan(Stik.FUNGSI[f][1 + i], 18)
			if i == 0 and Stik.FUNGSI[f][2] == "":
				l.custom_minimum_size.x = 570      # kalimat panjang tanpa pasangan memakai dua kolom
				b.add_child(l)
				break
			b.add_child(pas(l, [290, 270][i]))
		v.add_child(b)
	v.add_child(garis())
	var kaki := baris(10)
	kaki.add_child(paragraf("Stik kiri lari. Stik kanan gocek, atau ganti pemain ke arah itu saat bertahan.", 16))
	var ba := UI.button("Kembalikan awal", Color.WHITE, Vector2(170, 44), 17)
	ba.pressed.connect(func() -> void:
		Settings.pad_tombol = Stik.awal()
		_simpan())
	kaki.add_child(ba)
	v.add_child(kaki)
	var x := TEPI + 806.0
	var k := panel(Rect2(x, 140, minf(w - TEPI - x, 420), 0), "Stik", {}, 10)
	var nama := ""
	for a in Input.get_connected_joypads():
		nama += ("\n" if nama != "" else "") + Input.get_joy_name(a)
	k.add_child(paragraf(nama if nama != "" else ("Belum ada stik. Colokkan kabelnya atau sambungkan lewat Bluetooth, lalu tekan salah satu tombolnya." if PC.aktif
			else "Belum ada stik. Sambungkan lewat Bluetooth HP, lalu tekan salah satu tombolnya."), 17, UI.KAIN))
	pilihan(k, "Tombol di layar", ["Mati", "Nyala"], int(Settings.petunjuk_tombol), func(i: int) -> void:
		Settings.petunjuk_tombol = i == 1
		_simpan(), 84)
	if PC.aktif:
		pilihan(k, "Getar", ["Mati", "Nyala"], int(Settings.getar_pad), func(i: int) -> void:
			Settings.getar_pad = i == 1
			Pad.getar(-1, 0.6, 0.6, 0.25)
			_simpan(), 84)
		pilihan(k, "Gambar", ["Auto", "Xbox", "PS"], Settings.gambar_pad, func(i: int) -> void:
			Settings.gambar_pad = i
			Pad.segarkan()
			_simpan(), 72)
		var kn := UI.button("Kenalkan stik", Color.WHITE, Vector2(0, 46), 18)
		kn.pressed.connect(func() -> void: app.show_screen("kenal"))
		k.add_child(kn)
	var c := UI.button("Coba di lapangan", UI.CABAI, Vector2(0, 54), 19)
	c.pressed.connect(func() -> void: app.coba_kontrol("stik"))
	k.add_child(c)
	var kb := GridContainer.new()      # kombinasi, sama dengan PES
	kb.columns = 2
	kb.add_theme_constant_override("h_separation", 16)
	kb.add_theme_constant_override("v_separation", 4)
	for it in Stik.KOMBINASI:
		var g := baris(4)
		for n in [it[0], it[1]]:
			var lb := Lambang.new()
			lb.tombol = Settings.pad_tombol[n]
			lb.custom_minimum_size = Vector2(26, 26)
			g.add_child(lb)
		g.add_child(tulisan(it[2], 16))
		kb.add_child(g)
	k.add_child(garis())
	k.add_child(tulisan("Kombinasi", 17, UI.SAMAR))
	k.add_child(kb)
	petunjuk([["A", "Ganti tombol"], ["LB", "Bagian lain"], ["B", "Kembali"]])

func _tunggu(f: String) -> void:
	if not Pad.aktif:
		app.toast("Tekan ini memakai stik, lalu tekan tombol barunya")
		return
	_menunggu = f
	app.stik_menunggu = f
	Pad.tangkap = func(t: String) -> void:
		app.stik_menunggu = ""
		var lama: String = Settings.pad_tombol[f]
		for g in Settings.pad_tombol:      # bertukar, supaya tidak ada dua fungsi di satu tombol
			if Settings.pad_tombol[g] == t:
				Settings.pad_tombol[g] = lama
		Settings.pad_tombol[f] = t
		_simpan()
	ulang()

func siapkan(aplikasi) -> void:
	_menunggu = aplikasi.stik_menunggu
	super(aplikasi)

func _exit_tree() -> void:
	if app.stik_menunggu == "":
		Pad.tangkap = Callable()

func _simpan() -> void:
	Settings.save_settings()
	ulang()
