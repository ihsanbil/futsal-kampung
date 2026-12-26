extends "res://scripts/layar/dasar.gd"
## Main bareng lewat WiFi atau hotspot: buat ruang, cari ruang, lalu tunggu berdua. Keadaannya di app._mabar.

const Skuad = preload("res://scripts/skuad.gd")

class Pancar extends Control:
	## Gelombang mencari di sekitar.
	var warna := UI.KUNYIT
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var t := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var u := fposmod(t * 0.45 + i / 3.0, 1.0)
			draw_arc(c, 26.0 + u * (size.x * 0.5 - 30.0), 0, TAU, 48, Color(warna, (1.0 - u) * 0.7), 3.0, true)
		draw_circle(c, 24, Color(warna, 0.25), true, -1.0, true)
		for i in 3:
			draw_arc(c + Vector2(0, 9), 6.0 + i * 7.0, -PI * 0.78, -PI * 0.22, 16, UI.KAIN, 3.0, true)

func isi() -> void:
	var m: Dictionary = app._mabar
	var langkah: String = m["langkah"]
	kepala("Main bareng", "Satu WiFi atau hotspot")
	match langkah:
		"": _awal()
		"cari": _cari()
		_: _ruang(langkah == "tuan")
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

func _awal() -> void:
	var lb := (w - TEPI * 2.0 - 16.0) * 0.5
	var tg := h - 116.0 - 40.0
	for i in 2:
		var warna: Color = [UI.CABAI, UI.KUNYIT][i]
		var r := Rect2(TEPI + i * (lb + 16.0), 116, lb, tg)
		var v := panel(r, "", {"tepi": warna, "tebal": 2.0, "atas": Color(warna.darkened(0.72), 0.86)}, 12)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var p := Pancar.new()
		p.warna = warna
		p.custom_minimum_size = Vector2(minf(230, tg * 0.42), minf(230, tg * 0.42))
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(p)
		for t in [[["BUAT RUANG", "GABUNG TEMAN"][i], 34, UI.KAIN], [["Kamu jadi tuan rumah", "Masuk ke ruang temanmu"][i], 19, UI.SAMAR]]:
			var l := tulisan(t[0], t[1], t[2], t[1] > 20)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		v.add_child(sela(0, 8))
		var b := UI.button(["Buat", "Cari"][i], warna, Vector2(220, 58), 23)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_buat if i == 0 else _mulai_cari)
		v.add_child(b)

func _buat() -> void:
	if Mabar.buat():
		app._mabar["langkah"] = "tuan"
		app.show_screen("mabar")
	else:
		app.toast("Ruang tidak bisa dibuat. Tutup permainan lain lalu coba lagi.")

func _mulai_cari() -> void:
	if Mabar.cari():
		app._mabar["langkah"] = "cari"
		app.show_screen("mabar")
	else:
		app.toast("Pencarian ruang tidak bisa dimulai. Periksa WiFi lalu coba lagi.")

func _cari() -> void:
	var lk := minf(420.0, w * 0.34)
	var tg := h - 116.0 - 40.0
	var v := panel(Rect2(TEPI, 116, lk, tg), "Mencari ruang", {}, 12)
	var p := Pancar.new()
	p.custom_minimum_size = Vector2(170, 170)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(p)
	v.add_child(sela())
	v.add_child(tulisan("Tidak muncul? Isi alamat tuan rumah", 17, UI.SAMAR))
	var h_ := baris(10)
	var al := Mabar.alamat()
	var e: LineEdit = app._isian(app._mabar["alamat"] if app._mabar["alamat"] != "" else (al[0].substr(0, al[0].rfind(".") + 1) if al.size() > 0 else "192.168."), 15, lk - 180.0)
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	e.text_changed.connect(func(t: String) -> void: app._mabar["alamat"] = t)
	h_.add_child(e)
	var b := UI.button("Masuk", UI.KUNYIT, Vector2(120, 50), 20)
	b.pressed.connect(func() -> void: app._gabung_mabar(e.text.strip_edges()))
	h_.add_child(b)
	v.add_child(h_)
	var d := panel(Rect2(TEPI + lk + 16, 116, w - TEPI * 2.0 - lk - 16, tg), "Ruang di sekitarmu", {}, 10)
	if Mabar.ruang.is_empty():
		var l := tulisan("Minta temanmu tekan Buat ruang", 21, UI.SAMAR)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		d.add_child(l)
	for a: String in Mabar.ruang:
		var r: Dictionary = Mabar.ruang[a]
		var t := UI.button("%s    %s" % [r["nama"], a if r["cocok"] else "versinya beda"], UI.KUNYIT, Vector2(0, 66), 22)
		t.disabled = not r["cocok"]
		t.pressed.connect(func() -> void: app._gabung_mabar(a))
		d.add_child(t)

func _ruang(tuan: bool) -> void:
	var teman: bool = Mabar.ada_teman()
	var warna_: Array = [UI.KUNYIT, UI.CABAI]
	var lb := minf(520.0, (w - TEPI * 2.0 - 130.0) * 0.5)
	var ta := h - 104.0 - (250.0 if tuan else 60.0)
	var tim: Array = [Data.tim_laga(Data.tim), Mabar.teman_tim if tuan else {}]
	for s in 2:
		var r := Rect2(TEPI if s == 0 else w - TEPI - lb, 104, lb, ta)
		var v := panel(r, ["Kamu", "Temanmu" if tuan else "Tuan rumah"][s], {"tepi": warna_[s], "tebal": 2.0}, 8)
		var ada: bool = s == 0 or (tuan and teman)
		if ada:
			var a := baris(14)
			a.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var lg: Control = app._logo(tim[s], minf(110, ta * 0.42))
			lg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			a.add_child(lg)
			var k := kolom(4)
			k.alignment = BoxContainer.ALIGNMENT_CENTER
			var n := tulisan(String(tim[s]["nama"]).to_upper(), 27, UI.KAIN, true)
			k.add_child(n)
			pas(n, lb - 190.0)
			k.add_child(tulisan("Siap", 19, UI.DAUN))
			a.add_child(k)
			v.add_child(a)
		else:
			v.add_child(sela())
			if not teman:
				var p := Pancar.new()
				p.warna = warna_[1]
				p.custom_minimum_size = Vector2(minf(130, ta * 0.5), minf(130, ta * 0.5))
				p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				v.add_child(p)
			var l := tulisan(("Sudah masuk. Tunggu dia menekan MAIN." if teman else "Menyambung...") if not tuan else "Menunggu temanmu masuk...", 20, UI.DAUN if teman else UI.KAIN)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
			if tuan:
				var al := Mabar.alamat()
				var l2 := tulisan("Alamatmu: %s" % (al[0] if al.size() > 0 else "belum tersambung WiFi"), 17, UI.SAMAR)
				l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(l2)
			v.add_child(sela())
	var vs := tulisan("VS", 46, UI.KAIN, true)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(vs, Vector2(w * 0.5 - 60, 104 + ta * 0.5 - 34), Vector2(120, 60))
	if not tuan:
		return
	var y := 104.0 + ta + 14.0
	var v := panel(Rect2(TEPI, y, w - TEPI * 2.0 - 316.0, h - y - 40.0), "", {}, 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var m: Dictionary = app._mabar
	pilihan(v, "Cara main", ["Saling lawan", "Satu tim"], m["jenis"], func(i: int) -> void:
		m["jenis"] = i
		ulang(), 150.0, 110.0)
	var lap: Array = app._daftar_lapangan()
	pilihan(v, "Lapangan", lap.map(func(k: String) -> String: return app.LAPANGAN_NAMA[k]), m["lapangan"], func(i: int) -> void:
		m["lapangan"] = i
		ulang(), 150.0, 110.0)
	var go := utama("MAIN", "", app._mulai_mabar, Rect2(w - TEPI - 300.0, y + (h - y - 40.0 - 92.0) * 0.5, 300, 92))
	go.disabled = not teman
	if not teman:
		go.modulate.a = 0.45
