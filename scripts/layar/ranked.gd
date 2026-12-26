extends "res://scripts/layar/dasar.gd"
## Menu Ranked sendiri, terpisah dari Main Bareng atas arahan IHSAN
## 27 Des 2026. Poin, tingkat, cari lawan sesama platform, aturan
## poin, dan papan peringkat terpisah PC dan HP. Seru-seruan tetap
## santai di Main Bareng. Keadaannya di app._ranked.

func isi() -> void:
	var r: Dictionary = app._ranked
	if String(r.get("platform", "")) == "":
		r["platform"] = Online.platform()
	kepala("Ranked", "Tanding berjenjang sesama %s, biar adil" % Online.nama_platform(Online.platform()))
	tab(["Papan HP", "Papan PC"], 0 if String(r["platform"]) == "mobile" else 1, func(i: int) -> void:
		r["platform"] = "mobile" if i == 0 else "pc"
		r["dimuat"] = false
		ulang())
	_kiri(r)
	_papan(r)
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])
	if not bool(r.get("dimuat", false)) and not bool(r.get("contoh", false)):
		r["dimuat"] = true
		_muat()

func _kiri(r: Dictionary) -> void:
	var lb := minf(430.0, (w - TEPI * 2.0 - 16.0) * 0.38)
	var v := panel(Rect2(TEPI, 152, lb, h - 192), "",
		{"tepi": UI.EMAS, "tebal": 2.0, "atas": Color(UI.EMAS.darkened(0.72), 0.86)}, 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ikon := UI.icon("piala", 72, UI.EMAS)
	ikon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ikon)
	var plat := Online.nama_platform(Online.platform())
	var saya: Dictionary = r.get("saya", {})
	var profil: Dictionary = r.get("profil", {})
	var poin := int(profil.get("poin", saya.get("poin", 1000)))
	var tingkat := String(profil.get("tingkat", saya.get("tingkat", "Gang")))
	for t in [["RANKED %s" % plat, 32, UI.KAIN],
			["%s, %d poin" % [tingkat, poin], 24, UI.EMAS],
			["Menang %d, kalah %d, seri %d" % [int(profil.get("menang", saya.get("menang", 0))),
				int(profil.get("kalah", saya.get("kalah", 0))), int(profil.get("seri", saya.get("seri", 0)))], 18, UI.SAMAR]]:
		var l := tulisan(t[0], t[1], t[2], t[1] > 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	v.add_child(sela(0, 4))
	var b := UI.button("Cari lawan sesama %s" % plat, UI.EMAS, Vector2(330, 58), 22)
	b.tooltip_text = "Ranked dipisah per platform: PC lawan PC, HP lawan HP"
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.disabled = bool(r.get("sibuk", false)) or not Online.sudah_masuk()
	b.pressed.connect(_antre)
	v.add_child(b)
	if not Online.sudah_masuk():
		var masuk := UI.button("Masuk / Daftar", UI.KUNYIT, Vector2(300, 52), 20)
		masuk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		masuk.pressed.connect(func() -> void: app.buka_akun("ranked"))
		v.add_child(masuk)
	var aturan := paragraf("Menang tambah 25 poin, kalah kurang 20, seri tambah 5. Tingkat naik dari Gang, Kampung, Kecamatan, Kota, sampai Nusantara. Putus di tengah laga berarti kalah.", 16, UI.SAMAR)
	aturan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(aturan)
	var musim: Dictionary = r.get("musim", {})
	if not musim.is_empty():
		var ml := paragraf("%s, %s sampai %s. Hadiah tingkatmu %d koin masuk kotak hadiah sesudah musim selesai." % [
			String(musim.get("nama", "Musim ranked")),
			Time.get_date_string_from_unix_time(int(int(musim.get("mulai", 0)) / 1000)),
			Time.get_date_string_from_unix_time(int(int(musim.get("selesai", 0)) / 1000)),
			int(r.get("hadiah_musim", 0))], 16, UI.EMAS)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ml)
		if bool(r.get("bisa_klaim_musim", false)):
			var klaim := UI.button("Ambil hadiah musim", UI.EMAS, Vector2(300, 50), 19)
			klaim.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			klaim.pressed.connect(_klaim_musim)
			v.add_child(klaim)
	if String(r.get("pesan", "")) != "":
		var p := paragraf(String(r["pesan"]), 17, Color("ff8a70"))
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(p)

func _papan(r: Dictionary) -> void:
	var lb := minf(430.0, (w - TEPI * 2.0 - 16.0) * 0.38)
	var x := TEPI + lb + 16.0
	var lebar := w - TEPI - x
	var v := panel(Rect2(x, 152, lebar, h - 192), "Papan peringkat %s" % Online.nama_platform(String(r["platform"])), {}, 8)
	var papan: Array = r.get("papan", [])
	if papan.is_empty():
		var kosong := paragraf("Belum ada pemain berperingkat di papan ini. Main ranked pertamamu, namamu tampil di sini." if bool(r.get("dimuat", false)) else "Memuat papan peringkat...", 18, UI.SAMAR)
		kosong.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(kosong)
	else:
		var gulung := ScrollContainer.new()
		gulung.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gulung.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(gulung)
		var daftar := kolom(4)
		daftar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gulung.add_child(daftar)
		for baris_data in papan:
			daftar.add_child(_baris(baris_data, lebar - 70.0))
	var saya: Dictionary = r.get("saya", {})
	if not saya.is_empty():
		v.add_child(garis())
		var peringkat = saya.get("peringkat", null)
		var teks := "Peringkatku #%d, %d poin, %s" % [int(peringkat), int(saya.get("poin", 1000)), String(saya.get("tingkat", "Gang"))] \
			if peringkat != null else "Peringkatku belum ada di papan %s, %d poin, %s" % [
				Online.nama_platform(String(r["platform"])), int(saya.get("poin", 1000)), String(saya.get("tingkat", "Gang"))]
		var l := tulisan(teks, 19, UI.EMAS, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)

func _baris(d: Dictionary, lebar: float) -> Control:
	var p := PanelContainer.new()
	var saya := bool(d.get("saya", false))
	p.add_theme_stylebox_override("panel", Kaca.buat({
		"sudut": [8.0, 8.0, 8.0, 8.0],
		"tepi": UI.EMAS if saya else Color(0, 0, 0, 0),
		"tebal": 2.0 if saya else 0.0,
		"atas": Color(UI.EMAS.darkened(0.75), 0.9) if saya else Color(1, 1, 1, 0.04)}).isian(12, 7))
	p.custom_minimum_size.x = lebar
	var b := baris(10)
	p.add_child(b)
	var no := tulisan("#%d" % int(d.get("peringkat", 0)), 20, UI.EMAS if int(d.get("peringkat", 99)) <= 3 else UI.SAMAR, true)
	no.custom_minimum_size.x = 52
	b.add_child(no)
	b.add_child(UI.icon(Online.ikon_platform(String(d.get("platform", ""))), 26, UI.KAIN))
	var nama := tulisan(String(d.get("username", "")), 20, UI.KAIN, saya)
	nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nama.clip_text = true
	b.add_child(nama)
	b.add_child(tulisan(String(d.get("tingkat", "")), 17, UI.SAMAR))
	b.add_child(tulisan("%d poin" % int(d.get("poin", 0)), 19, UI.EMAS, true))
	b.add_child(tulisan("M%d K%d" % [int(d.get("menang", 0)), int(d.get("kalah", 0))], 17, UI.SAMAR))
	return p

func _muat() -> void:
	var r: Dictionary = app._ranked
	if Online.sudah_masuk():
		var profil := await Online.profil_ranked()
		if is_instance_valid(self) and profil["ok"]:
			r["profil"] = profil["data"]
		var musim_r := await Online.musim_ranked()
		if is_instance_valid(self) and musim_r["ok"]:
			r["musim"] = musim_r["data"].get("musim", {})
			r["hadiah_musim"] = int(musim_r["data"].get("hadiahSaya", 0))
			r["bisa_klaim_musim"] = bool(musim_r["data"].get("bisaKlaim", false))
		var papan := await Online.papan_ranked(String(r["platform"]))
		if not is_instance_valid(self):
			return
		if papan["ok"]:
			r["papan"] = papan["data"].get("papan", [])
			r["saya"] = papan["data"].get("saya", {})
		else:
			r["pesan"] = Online.pesan_galat(String(papan["error"]))
	ulang()

func _antre() -> void:
	var r: Dictionary = app._ranked
	r["sibuk"] = true
	r["pesan"] = "Mencari lawan ranked sesama %s..." % Online.nama_platform(Online.platform())
	ulang()
	for coba in 40:
		var hasil := await Online.antre_ranked() if coba == 0 else await Online.status_ranked()
		if not is_instance_valid(self):
			return
		if not hasil["ok"]:
			r["sibuk"] = false
			r["pesan"] = Online.pesan_galat(String(hasil["error"]))
			ulang()
			return
		if String(hasil["data"].get("status", "")) == "berpasangan":
			r["sibuk"] = false
			var peran := "tuan" if String(hasil["data"].get("role", "")) == "host" else "tamu"
			if Mabar.sambung_online(peran, String(hasil["data"].get("roomToken", "")),
					Online.server, Online.token_sesi()):
				app._mabar["tab"] = 1
				app._mabar["kode"] = String(hasil["data"].get("code", ""))
				app._mabar["mode_online"] = "ranked"
				app._mabar["chat"] = []
				app._mabar["langkah"] = peran
				app._mabar["pesan"] = ""
				app.show_screen("mabar")
				return
			r["pesan"] = "Tidak bisa menyambung ke ruang online. Coba lagi."
			ulang()
			return
		await get_tree().create_timer(2.0).timeout
		if not is_instance_valid(self):
			return
	r["sibuk"] = false
	r["pesan"] = "Belum ada lawan ranked sesama %s. Coba lagi nanti atau main seru-seruan di Main bareng." % Online.nama_platform(Online.platform())
	await Online.keluar_antre_ranked()
	ulang()


func _klaim_musim() -> void:
	var r := await Online.ambil_hadiah_musim()
	if is_instance_valid(self):
		app.toast("Hadiah musim masuk kotak hadiah" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
