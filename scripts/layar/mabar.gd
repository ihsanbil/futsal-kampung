extends "res://scripts/layar/dasar.gd"
## Main bareng dua jalur: WiFi atau hotspot yang sama, dan online ruang
## kode lewat server kita (wajib masuk akun). Keadaannya di app._mabar.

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
	var online: bool = int(m.get("tab", 0)) == 1
	kepala("Main bareng", "Seru-seruan atau ranked lewat internet" if online else "Satu WiFi atau hotspot")
	if langkah in ["", "cari"]:
		tab(["WiFi / hotspot", "Online"], int(m.get("tab", 0)), func(i: int) -> void:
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
		_: _ruang(langkah == "tuan")
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

func _awal() -> void:
	var lb := (w - TEPI * 2.0 - 16.0) * 0.5
	var tg := h - 152.0 - 40.0
	for i in 2:
		var warna: Color = [UI.CABAI, UI.KUNYIT][i]
		var r := Rect2(TEPI + i * (lb + 16.0), 152, lb, tg)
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
		var ajak := paragraf("Dua mode yang beda jelas. Seru-seruan santai bareng teman atau lawan acak, ranked tanding berjenjang sesama platform.", 21, UI.SAMAR)
		ajak.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ajak)
		if Online.server_belum_aktif():
			v.add_child(paragraf("Server online belum diaktifkan, jadi dua mode ini belum bisa dipakai. Mabar WiFi tetap bisa.", 19, Color("ffc545")))
		var b := tombol_utama("Masuk / Daftar", "Akun username, email, dan PIN", func() -> void: app.buka_akun("mabar"), 76.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 420
		v.add_child(b)
		return
	# Dua kartu mode terpisah sejak awal: kiri Seru-seruan santai hijau,
	# kanan Ranked piala emas serius. Pemain tidak bingung masuk mana.
	var lb := (w - TEPI * 2.0 - 16.0) * 0.5
	var tg := h - 152.0 - 104.0
	# --- Seru-seruan
	var vs := panel(Rect2(TEPI, 152, lb, tg), "",
		{"tepi": UI.DAUN, "tebal": 2.0, "atas": Color(UI.DAUN.darkened(0.72), 0.86)}, 12)
	vs.alignment = BoxContainer.ALIGNMENT_CENTER
	var ikon_s := UI.icon("dunia", 64, UI.DAUN)
	ikon_s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vs.add_child(ikon_s)
	for t in [["SERU-SERUAN", 34, UI.KAIN],
			["Santai, tanpa poin, kalah tidak dihukum", 18, UI.SAMAR],
			["Ruang kode, undang teman, lawan acak boleh PC lawan HP", 17, UI.SAMAR]]:
		var l := tulisan(t[0], t[1], t[2], t[1] > 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vs.add_child(l)
	vs.add_child(sela(0, 6))
	var cari_b := UI.button("Cari lawan santai", UI.DAUN, Vector2(300, 56), 22)
	cari_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cari_b.disabled = bool(m.get("sibuk", false))
	cari_b.pressed.connect(func() -> void: _antre_mode("seru"))
	vs.add_child(cari_b)
	var baris_kode := baris(10)
	baris_kode.alignment = BoxContainer.ALIGNMENT_CENTER
	var buat_b := UI.button("Buat kode", UI.KUNYIT, Vector2(190, 52), 20)
	buat_b.disabled = bool(m.get("sibuk", false))
	buat_b.pressed.connect(_buat_online)
	baris_kode.add_child(buat_b)
	var e: LineEdit = app._isian("", 6, 130.0, 26)
	e.placeholder_text = "123456"
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	baris_kode.add_child(e)
	var gabung_b := UI.button("Gabung", UI.KUNYIT, Vector2(150, 52), 20)
	gabung_b.disabled = bool(m.get("sibuk", false))
	gabung_b.pressed.connect(func() -> void: _gabung_online(e.text.strip_edges()))
	baris_kode.add_child(gabung_b)
	vs.add_child(baris_kode)
	# --- Ranked
	var vr := panel(Rect2(TEPI + lb + 16.0, 152, lb, tg), "",
		{"tepi": UI.EMAS, "tebal": 2.0, "atas": Color(UI.EMAS.darkened(0.72), 0.86)}, 12)
	vr.alignment = BoxContainer.ALIGNMENT_CENTER
	var ikon_r := UI.icon("piala", 64, UI.EMAS)
	ikon_r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vr.add_child(ikon_r)
	var plat := Online.nama_platform(Online.platform())
	for t in [["RANKED", 34, UI.KAIN],
			["Tanding berjenjang, menang naik kalah turun", 18, UI.SAMAR],
			["%s hanya ketemu %s, biar adil" % [plat, plat], 17, UI.SAMAR],
			[String(m.get("ranked_label", "Poin dan tingkatmu tampil di sini")), 19, UI.EMAS]]:
		var l := tulisan(t[0], t[1], t[2], t[1] > 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vr.add_child(l)
	vr.add_child(sela(0, 6))
	var ranked_b := UI.button("Ranked sesama %s" % plat, UI.EMAS, Vector2(320, 58), 22)
	ranked_b.tooltip_text = "Ranked dipisah per platform: PC lawan PC, HP lawan HP"
	ranked_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ranked_b.disabled = bool(m.get("sibuk", false))
	ranked_b.pressed.connect(func() -> void: _antre_mode("ranked"))
	vr.add_child(ranked_b)
	var catatan := tulisan("Putus di tengah laga ranked berarti kalah", 16, UI.SAMAR)
	catatan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vr.add_child(catatan)
	if not bool(m.get("ranked_dimuat", false)):
		m["ranked_dimuat"] = true
		_muat_profil_ranked()
	var chat_b := UI.button("Chat dan teman", Color.WHITE, Vector2(230, 52), 19)
	chat_b.pressed.connect(func() -> void: Chat.buka())
	taruh(chat_b, Vector2(w * 0.5 - 115, h - 84), Vector2(230, 52))
	if String(m.get("pesan", "")) != "":
		var l := tulisan(String(m["pesan"]), 19, Color("ff8a70"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(l, Vector2(TEPI, h - 120), Vector2(w - TEPI * 2.0, 30))

func _muat_profil_ranked() -> void:
	var r := await Online.profil_ranked()
	if not is_instance_valid(self) or not r["ok"]:
		return
	app._mabar["ranked_label"] = "%s, %d poin di %s" % [
		String(r["data"].get("tingkat", "Gang")), int(r["data"].get("poin", 1000)),
		Online.nama_platform(Online.platform())]
	ulang()

## Antre dua mode yang terpisah. Seru-seruan boleh lintas platform,
## ranked hanya sesama platform dan server yang menjaga aturannya.
func _antre_mode(mode: String) -> void:
	var m: Dictionary = app._mabar
	m["sibuk"] = true
	m["mode_online"] = mode
	m["pesan"] = "Mencari lawan santai..." if mode == "seru" \
		else "Mencari lawan ranked sesama %s..." % Online.nama_platform(Online.platform())
	ulang()
	for coba in 40:
		var r: Dictionary
		if mode == "seru":
			r = await Online.antre_seru() if coba == 0 else await Online.status_seru()
		else:
			r = await Online.antre_ranked() if coba == 0 else await Online.status_ranked()
		if not is_instance_valid(self):
			return
		if not r["ok"]:
			m["sibuk"] = false
			m["pesan"] = Online.pesan_galat(String(r["error"]))
			ulang()
			return
		if String(r["data"].get("status", "")) == "berpasangan":
			m["sibuk"] = false
			var peran := "tuan" if String(r["data"].get("role", "")) == "host" else "tamu"
			if Mabar.sambung_online(peran, String(r["data"].get("roomToken", "")),
					Online.server, Online.token_sesi()):
				m["kode"] = String(r["data"].get("code", ""))
				m["chat"] = []
				m["langkah"] = peran
				m["pesan"] = ""
				app.show_screen("mabar")
				return
			m["pesan"] = "Tidak bisa menyambung ke ruang online. Coba lagi."
			ulang()
			return
		await get_tree().create_timer(2.0).timeout
		if not is_instance_valid(self):
			return
	m["sibuk"] = false
	m["pesan"] = "Belum ada lawan santai. Coba lagi nanti atau buat ruang kode." if mode == "seru" \
		else "Belum ada lawan ranked sesama %s. Coba lagi nanti atau main seru-seruan." % Online.nama_platform(Online.platform())
	if mode == "seru":
		await Online.keluar_antre_seru()
	else:
		await Online.keluar_antre_ranked()
	ulang()

func _buat_online() -> void:
	var m: Dictionary = app._mabar
	m["sibuk"] = true
	m["pesan"] = ""
	ulang()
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
	m["sibuk"] = true
	m["pesan"] = ""
	ulang()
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
	elif String(r["error"]) == "belum_masuk":
		app.buka_akun("mabar")
		app.toast(Online.pesan_galat("belum_masuk"))
		return
	else:
		m["pesan"] = Online.pesan_galat(String(r["error"]))
	ulang()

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
