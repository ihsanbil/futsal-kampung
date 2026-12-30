extends "res://scripts/layar/dasar.gd"
## Main bareng dua jalur: WiFi atau hotspot yang sama, dan online ruang
## kode lewat server kita (wajib masuk akun). Keadaannya di app._mabar.

const Skuad = preload("res://scripts/skuad.gd")

class Pancar extends Control:
	## Gelombang mencari di sekitar.
	var warna := UI.KUNYIT
	func _ready() -> void:
		if Settings.kurangi_gerak:      # gelombang diam, tidak digambar ulang tiap bingkai
			set_process(false)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var t := 0.0 if Settings.kurangi_gerak else Time.get_ticks_msec() / 1000.0
		for i in 3:
			var u := fposmod(t * 0.45 + i / 3.0, 1.0)
			draw_arc(c, 26.0 + u * (size.x * 0.5 - 30.0), 0, TAU, 48, Color(warna, (1.0 - u) * 0.7), 3.0, true)
		draw_circle(c, 24, Color(warna, 0.25), true, -1.0, true)
		for i in 3:
			draw_arc(c + Vector2(0, 9), 6.0 + i * 7.0, -PI * 0.78, -PI * 0.22, 16, UI.KAIN, 3.0, true)

func isi() -> void:
	var m: Dictionary = app._mabar
	if m["langkah"] == "regu" and Mabar.peran == "":
		m["langkah"] = ""
	var langkah: String = m["langkah"]
	var online: bool = int(m.get("tab", 0)) == 1
	kepala("2 lawan 2" if langkah == "regu" else "Main bareng", "Kursi kosong dipegang komputer" if langkah == "regu" else "Seru-seruan lewat internet, Ranked ada menu sendiri" if online else "Satu WiFi atau hotspot")
	if langkah in ["", "cari"]:
		tab(["WiFi / hotspot", "Online"], int(m.get("tab", 0)), func(i: int) -> void:
			if i != int(m.get("tab", 0)):
				app.batal_antre()      # antre online tidak membajak alur WiFi
			m["tab"] = i
			m["langkah"] = ""
			m["pesan"] = ""
			ulang())
	match langkah:
		"":
			if online:
				_awal_online()
			else:
				_awal()
		"cari": _cari()
		"kode_tuan": _kode_tuan()
		"regu": _regu()
		_: _ruang(langkah == "tuan")
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

func _awal() -> void:
	var lb := minf(560.0, (w - TEPI * 2.0 - 16.0) * 0.5)
	var tg := minf(430.0, h - 192.0)
	for i in 2:
		var warna: Color = [UI.CABAI, UI.KUNYIT][i]
		var r := Rect2(w * 0.5 - lb - 8.0 + i * (lb + 16.0), 152.0 + (h - 192.0 - tg) * 0.4, lb, tg)
		var v := panel(r, "", {"tepi": Color(warna, 0.6)}, 12)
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
		app._mabar["mode_online"] = ""
		app._mabar["langkah"] = "tuan"
		app.show_screen("mabar")
	else:
		app.toast("Ruang tidak bisa dibuat. Tutup permainan lain lalu coba lagi.")

func _mulai_cari() -> void:
	if Mabar.cari():
		app._mabar["mode_online"] = ""
		app._mabar["langkah"] = "cari"
		app.show_screen("mabar")
	else:
		app.toast("Pencarian ruang tidak bisa dimulai. Periksa WiFi lalu coba lagi.")

func _cari() -> void:
	var lk := minf(420.0, w * 0.34)
	var tg := h - 152.0 - 40.0
	var v := panel(Rect2(TEPI, 152, lk, tg), "Mencari ruang", {}, 12)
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
	e.text_submitted.connect(func(_t: String) -> void: b.pressed.emit())
	h_.add_child(b)
	v.add_child(h_)
	var d := panel(Rect2(TEPI + lk + 16, 152, w - TEPI * 2.0 - lk - 16, tg), "Ruang di sekitarmu", {}, 10)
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
	var chat_online: bool = Mabar.jalur == "online"
	var ta := h - 104.0 - (250.0 if tuan else 60.0) - (150.0 if chat_online else 0.0)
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
			if chat_online and s == 1 and Mabar.lawan_platform != "":
				var pb := baris(6)
				pb.add_child(UI.icon(Online.ikon_platform(Mabar.lawan_platform), 24, UI.KAIN))
				pb.add_child(tulisan("%s main di %s" % [Mabar.lawan_username, Online.nama_platform(Mabar.lawan_platform)], 17, UI.SAMAR))
				k.add_child(pb)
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
				var l2 := tulisan("Online ruang kode" if Mabar.jalur == "online"
					else "Alamatmu: %s" % (al[0] if al.size() > 0 else "belum tersambung WiFi"), 17, UI.SAMAR)
				l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(l2)
			v.add_child(sela())
	var vs := tulisan("VS", 46, UI.KAIN, true)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(vs, Vector2(w * 0.5 - 60, 104 + ta * 0.5 - 34), Vector2(120, 60))
	if not tuan:
		if chat_online:
			_chat_ruang(Rect2(TEPI, 104.0 + ta + 14.0, w - TEPI * 2.0, h - 104.0 - ta - 54.0))
		return
	var y := 104.0 + ta + 14.0
	var tinggi_pilihan := 150.0 if chat_online else h - y - 40.0
	var v := panel(Rect2(TEPI, y, w - TEPI * 2.0 - 316.0, tinggi_pilihan), "", {}, 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var m: Dictionary = app._mabar
	pilihan(v, "Cara main", ["Saling lawan", "Satu tim"], m["jenis"], func(i: int) -> void:
		m["jenis"] = i
		ulang(), 150.0, 110.0)
	var lap: Array = app._daftar_lapangan()
	pilihan(v, "Lapangan", lap.map(func(k: String) -> String: return app.LAPANGAN_NAMA[k]), m["lapangan"], func(i: int) -> void:
		m["lapangan"] = i
		ulang(), 150.0, 110.0)
	var go := utama("MAIN", "", app._mulai_mabar, Rect2(w - TEPI - 300.0, y + (tinggi_pilihan - 92.0) * 0.5, 300, 92))
	go.disabled = not teman
	if not teman:
		go.modulate.a = 0.45
	if chat_online:
		_chat_ruang(Rect2(TEPI, y + tinggi_pilihan + 10.0, w - TEPI * 2.0,
			h - y - tinggi_pilihan - 50.0))

# ------------------------------------------------------------------ online ruang kode
func _awal_online() -> void:
	var m: Dictionary = app._mabar
	if not Online.sudah_masuk():
		var lebar := minf(820.0, w - TEPI * 2.0)
		var v := panel(Rect2((w - lebar) * 0.5, 152, lebar, h - 192), "Main online", {}, 14)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var ajak := paragraf("Seru-seruan santai bareng teman atau lawan acak di sini. Ranked tanding berjenjang ada menu sendiri di beranda online.", 21, UI.SAMAR)
		ajak.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ajak)
		if Online.server_belum_aktif():
			v.add_child(paragraf("Server online belum diaktifkan, jadi seru-seruan belum bisa dipakai. Mabar WiFi tetap bisa.", 19, Color("ffc545")))
		var b := tombol_utama("Masuk / Daftar", "Akun username, email, dan PIN", func() -> void: app.buka_akun("mabar"), 76.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 420
		v.add_child(b)
		return
	# Main bareng online isinya Seru-seruan saja: santai, tanpa poin.
	# Satu lawan satu atau dua lawan dua, kodenya satu kolom untuk keduanya.
	var sibuk := bool(m.get("sibuk", false))
	var lb := minf(520.0, (w - TEPI * 2.0 - 16.0) * 0.5)
	var tg := h - 152.0 - 184.0
	for i in 2:
		var warna: Color = [UI.KUNYIT, UI.CABAI][i]
		var v := panel(Rect2(w * 0.5 - lb - 8.0 + i * (lb + 16.0), 152, lb, tg), "", {"tepi": Color(warna, 0.6)}, 10)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		for t in [[["1 LAWAN 1", "2 LAWAN 2"][i], 38, UI.KAIN], [["Santai, tanpa poin", "Main berempat, kursi kosong diisi komputer"][i], 18, UI.SAMAR]]:
			var l := paragraf(t[0], t[1], t[2]) if t[1] < 20 else tulisan(t[0], t[1], t[2], true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		v.add_child(sela(0, 6))
		for t in [[["Cari lawan", "cari"], ["Buat kode", "buat"]], [["Buat ruang", "regu"]]][i]:
			var b := UI.button(t[0], warna, Vector2(280, 56), 22)
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			b.disabled = sibuk
			b.pressed.connect({"cari": _antre_mode.bind("seru"), "buat": _buat_online, "regu": _buat_regu}[t[1]])
			v.add_child(b)
	var vk := panel(Rect2(w * 0.5 - lb - 8.0, 152.0 + tg + 14.0, lb * 2.0 + 16.0, 78), "", {}, 0)
	vk.alignment = BoxContainer.ALIGNMENT_CENTER
	var baris_kode := baris(14)
	baris_kode.alignment = BoxContainer.ALIGNMENT_CENTER
	baris_kode.add_child(tulisan("Punya kode dari teman?", 20))
	var e: LineEdit = app._isian("", 6, 150.0, 26)
	e.placeholder_text = "123456"
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	baris_kode.add_child(e)
	var gabung_b := UI.button("Gabung", UI.KUNYIT, Vector2(170, 52), 20)
	gabung_b.disabled = sibuk
	gabung_b.pressed.connect(func() -> void: _gabung_online(e.text.strip_edges()))
	e.text_submitted.connect(func(_t: String) -> void:
		if not gabung_b.disabled:
			gabung_b.pressed.emit())
	baris_kode.add_child(gabung_b)
	vk.add_child(baris_kode)
	# Chat global dan Teman pintunya di kelompok Online beranda dan
	# bilah chat beranda, tidak diulang sebagai tombol di sini.
	if String(m.get("pesan", "")) != "":
		var l := tulisan(String(m["pesan"]), 19, Color("ff8a70"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(l, Vector2(TEPI, h - 72), Vector2(w - TEPI * 2.0, 30))

## Antre dua mode yang terpisah. Seru-seruan boleh lintas platform,
## ranked hanya sesama platform dan server yang menjaga aturannya.
## Lingkarannya di app.antre_online supaya awet saat layar dibangun ulang.
func _antre_mode(mode: String) -> void:
	app.antre_online(mode)

func _buat_online() -> void:
	var m: Dictionary = app._mabar
	m["mode_online"] = "seru"      # ruang kode selalu Seru-seruan
	m["sibuk"] = true
	m["pesan"] = ""
	app.toast("Membuat ruang kode...")
	var r := await Online.buat_ruang()
	m["sibuk"] = false
	if not is_instance_valid(self):
		return
	if r["ok"]:
		if Mabar.sambung_online("tuan", String(r["data"].get("roomToken", "")),
				Online.server, Online.token_sesi()):
			m["kode"] = String(r["data"].get("code", ""))
			m["chat"] = []
			m["langkah"] = "kode_tuan"
			app.show_screen("mabar")
			return
		m["pesan"] = "Tidak bisa menyambung ke server ruang. Periksa internet lalu coba lagi."
	elif String(r["error"]) == "belum_masuk":
		app.buka_akun("mabar")
		app.toast(Online.pesan_galat("belum_masuk"))
		return
	else:
		m["pesan"] = Online.pesan_galat(String(r["error"]))
	ulang()

func _gabung_online(kode: String) -> void:
	var m: Dictionary = app._mabar
	if kode.length() != 6 or not kode.is_valid_int():
		m["pesan"] = "Kode ruang enam digit angka dari temanmu."
		ulang()
		return
	m["mode_online"] = "seru"      # ruang kode selalu Seru-seruan
	m["sibuk"] = true
	m["pesan"] = ""
	app.toast("Gabung ruang...")
	var r := await Online.gabung_ruang(kode)
	m["sibuk"] = false
	if not is_instance_valid(self):
		return
	if r["ok"]:
		if Mabar.sambung_online("tamu", String(r["data"].get("roomToken", "")),
				Online.server, Online.token_sesi()):
			m["kode"] = kode
			m["chat"] = []
			m["langkah"] = "tamu"
			app.show_screen("mabar")
			return
		m["pesan"] = "Tidak bisa menyambung ke server ruang. Periksa internet lalu coba lagi."
	elif String(r["error"]) == "ruang_regu":      # kode ruang 2 lawan 2: masuk lewat pintunya sendiri
		await _masuk_regu("tamu", kode)
		return
	elif String(r["error"]) == "belum_masuk":
		app.buka_akun("mabar")
		app.toast(Online.pesan_galat("belum_masuk"))
		return
	else:
		m["pesan"] = Online.pesan_galat(String(r["error"]))
	ulang()

func _buat_regu() -> void:
	await _masuk_regu("tuan", "")

func _masuk_regu(peran: String, kode: String) -> void:
	var m: Dictionary = app._mabar
	m["mode_online"] = "regu"
	m["sibuk"] = true
	m["pesan"] = ""
	app.toast("Membuat ruang..." if peran == "tuan" else "Gabung ruang...")
	var r: Dictionary
	if peran == "tuan":
		r = await Online.buat_regu()
	else:
		r = await Online.gabung_regu(kode)
	m["sibuk"] = false
	if not is_instance_valid(self):
		return
	if r["ok"]:
		if Mabar.sambung_online(peran, String(r["data"].get("roomToken", "")), Online.server, Online.token_sesi()):
			m["kode"] = String(r["data"].get("code", kode))
			m["chat"] = []
			m["langkah"] = "regu"
			app.show_screen("mabar")
			return
		m["pesan"] = "Tidak bisa menyambung ke server ruang. Periksa internet lalu coba lagi."
	elif String(r["error"]) == "belum_masuk":
		app.buka_akun("mabar")
		app.toast(Online.pesan_galat("belum_masuk"))
		return
	else:
		m["pesan"] = Online.pesan_galat(String(r["error"]))
	ulang()

## Ruang 2 lawan 2: kode di atas, dua tim dengan dua kursi, tanda siap di bawah.
func _regu() -> void:
	var m: Dictionary = app._mabar
	var tuan: bool = Mabar.peran == "tuan"
	var aku: Dictionary = Mabar.kursi[Mabar.kursiku] if Mabar.kursiku >= 0 and Mabar.kursi[Mabar.kursiku] != null else {}
	var siap := bool(aku.get("siap", false))
	var kode := String(m.get("kode", ""))
	var vk := panel(Rect2(TEPI, 104, w - TEPI * 2.0, 92), "", {}, 0)
	vk.alignment = BoxContainer.ALIGNMENT_CENTER
	var bk := baris(18)
	bk.alignment = BoxContainer.ALIGNMENT_CENTER
	bk.add_child(tulisan("Kode ruang", 20, UI.SAMAR))
	bk.add_child(tulisan(kode.left(3) + " " + kode.right(3), 52, UI.KAIN, true))
	var salin := UI.button("Salin kode", Color.WHITE, Vector2(170, 50), 19)
	salin.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(kode)
		app.toast("Kode disalin, kirim ke temanmu"))
	bk.add_child(salin)
	vk.add_child(bk)
	var bawah := 118.0
	var ta := h - 208.0 - bawah - 36.0
	var lb := (w - TEPI * 2.0 - 110.0) * 0.5
	for t in 2:
		var warna: Color = [UI.KUNYIT, UI.CABAI][t]
		var v := panel(Rect2(TEPI if t == 0 else w - TEPI - lb, 208, lb, ta), "Tim %d" % (t + 1), {"tepi": warna, "tebal": 2.0}, 12)
		for k in [t * 2, t * 2 + 1]:
			v.add_child(_kursi_regu(k, warna, not tuan and not siap))
	var vs := tulisan("VS", 46, UI.KAIN, true)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(vs, Vector2(w * 0.5 - 55, 208 + ta * 0.5 - 34), Vector2(110, 60))
	var y := 208.0 + ta + 14.0
	var p := panel(Rect2(TEPI, y, w - TEPI * 2.0 - 316.0, bawah - 18.0), "", {}, 6)
	p.alignment = BoxContainer.ALIGNMENT_CENTER
	if tuan:
		var lap: Array = app._daftar_lapangan()
		pilihan(p, "Lapangan", lap.map(func(k: String) -> String: return app.LAPANGAN_NAMA[k]), m["lapangan"], func(i: int) -> void:
			m["lapangan"] = i
			ulang(), 150.0, 110.0)
	var isi_ := Mabar.kursi.filter(func(k) -> bool: return k != null)
	var belum := isi_.filter(func(k) -> bool: return not k["siap"])
	var kabar := "Menyambung..." if aku.is_empty() or not tuan and not Mabar.ada_teman() else "Bagikan kodenya, tunggu temanmu masuk" if isi_.size() < 2 \
		else "Tekan SIAP kalau tim sudah pas" if not siap else "Menunggu %s" % ", ".join(belum.map(func(k) -> String: return k["username"])) if not belum.is_empty() else "Laga dimulai..."
	p.add_child(tulisan(kabar, 19, UI.DAUN if isi_.size() > 1 else UI.SAMAR))
	var bisa: bool = not aku.is_empty() and Mabar.ada_teman() and not Mabar.regu_mulai
	var go := utama("BATAL SIAP" if siap else "SIAP", "", func() -> void: Mabar.siap_regu(not siap), Rect2(w - TEPI - 300.0, y + (bawah - 18.0 - 92.0) * 0.5, 300, 92))
	go.disabled = not bisa
	if not bisa:
		go.modulate.a = 0.45

func _kursi_regu(k: int, warna: Color, boleh_pindah: bool) -> Control:
	var orang = Mabar.kursi[k]
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Kaca.buat({"atas": Color(warna, 0.16 if orang != null else 0.04), "bawah": Color(warna, 0.08 if orang != null else 0.02),
		"tepi": Color(warna, 0.9 if k == Mabar.kursiku else 0.25), "tebal": 2.0 if k == Mabar.kursiku else 1.0}).isian(18, 8))
	var b := baris(14)
	p.add_child(b)
	if orang == null:
		b.add_child(UI.icon("atur", 34, UI.SAMAR))
		b.add_child(tulisan("Komputer", 23, UI.SAMAR))
		b.add_child(sela())
		if boleh_pindah:
			var t := UI.button("Pindah ke sini", Color.WHITE, Vector2(170, 48), 17)
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			t.pressed.connect(func() -> void: Mabar.pindah_kursi(k))
			b.add_child(t)
		return p
	b.add_child(UI.icon(Online.ikon_platform(String(orang["platform"])), 34, UI.KAIN))
	var n := tulisan(String(orang["username"]) + (" (kamu)" if k == Mabar.kursiku else ""), 24, UI.KAIN, true)
	b.add_child(n)
	b.add_child(sela())
	b.add_child(tulisan("Siap" if orang["siap"] else "Belum siap" if orang["ada"] else "Menyambung...", 19, UI.DAUN if orang["siap"] else UI.SAMAR))
	return p

func _kode_tuan() -> void:
	var m: Dictionary = app._mabar
	var lebar := minf(860.0, w - TEPI * 2.0)
	var v := panel(Rect2((w - lebar) * 0.5, 116, lebar, h - 156), "Kode ruangmu", {}, 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var kode := String(m.get("kode", ""))
	var besar := tulisan(kode.left(3) + " " + kode.right(3) if kode.length() == 6 else kode, 118, UI.KAIN, true)
	besar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(besar)
	var info := paragraf("Beri kode ini ke temanmu. Kode berlaku 5 menit, hanya bisa dipakai sekali, dan orang ketiga tidak bisa masuk.", 20, UI.SAMAR)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var tunggu := tulisan("Temanmu tersambung, menunggu timnya..." if Mabar.online_berpasangan()
		else "Menunggu temanmu memasukkan kode...", 21, UI.DAUN)
	tunggu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tunggu)
	var baris_tombol := baris(12)
	baris_tombol.alignment = BoxContainer.ALIGNMENT_CENTER
	var undang := UI.button("Undang teman", UI.CABAI, Vector2(260, 56), 20)
	undang.pressed.connect(func() -> void: Chat.buka_undang_ruang(kode))
	baris_tombol.add_child(undang)
	var batal := UI.button("Batalkan ruang", Color.WHITE, Vector2(260, 56), 20)
	batal.pressed.connect(func() -> void:
		Mabar.tutup()
		m["langkah"] = ""
		m["kode"] = ""
		ulang())
	baris_tombol.add_child(batal)
	v.add_child(baris_tombol)
	var catatan := paragraf("Teman online menerima kartu undangan di game. Kode di atas tetap bisa dipakai seperti biasa.", 17, UI.SAMAR)
	catatan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(catatan)


## Chat ruang teman: saringan server sama dengan chat global. Pesan
## terakhir teman bisa dilaporkan atau pengirimnya diblokir dari sini.
func _chat_ruang(r: Rect2) -> void:
	var v := panel(r, "Chat ruang", {}, 6)
	var daftar: Array = app._mabar.get("chat", [])
	var baris_teks: Array = []
	for m in daftar.slice(maxi(0, daftar.size() - 3)):
		var plat := Online.nama_platform(String(m.get("platform", "")))
		baris_teks.append(("%s (%s): %s" % [m["username"], plat, m["teks"]] if plat != "" else "%s: %s" % [m["username"], m["teks"]]) if String(m["username"]) != ""
			else String(m["teks"]))
	var l := paragraf("\n".join(baris_teks) if not baris_teks.is_empty()
		else "Sapa temanmu dengan sopan. Jangan kirim tautan, nomor HP, atau email.", 17, UI.SAMAR)
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(l)
	var baris_ := baris(8)
	var e: LineEdit = app._isian("", 200, 0.0, 19)
	e.placeholder_text = "Tulis pesan yang sopan..."
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris_.add_child(e)
	var kirim := UI.button("Kirim", UI.KUNYIT, Vector2(110, 48), 18)
	kirim.pressed.connect(func() -> void:
		if Mabar.kirim_chat(e.text):
			e.text = "")
	e.text_submitted.connect(func(_t: String) -> void: kirim.pressed.emit())
	baris_.add_child(kirim)
	var terakhir_teman := {}
	for m in daftar:
		if String(m["username"]) != "" and String(m["username"]) != Online.username \
				and String(m["id"]) != "":
			terakhir_teman = m
	if not terakhir_teman.is_empty():
		var lapor := UI.button("Lapor", Color.WHITE, Vector2(96, 48), 16)
		lapor.pressed.connect(func() -> void:
			var hasil := await Online.lapor_pesan(String(terakhir_teman["id"]))
			app.toast("Laporan terkirim ke pengelola." if hasil["ok"]
				else Online.pesan_galat(String(hasil["error"]))))
		baris_.add_child(lapor)
		var blokir := UI.button("Blokir", Color.WHITE, Vector2(96, 48), 16)
		blokir.pressed.connect(func() -> void:
			await Online.blokir_pemain(String(terakhir_teman["username"]))
			app.toast("%s diblokir." % terakhir_teman["username"]))
		baris_.add_child(blokir)
	v.add_child(baris_)
