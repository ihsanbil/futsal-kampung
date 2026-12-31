extends "res://scripts/layar/dasar.gd"
## Pusat online: pengumuman dari panel web, riwayat laga, kotak hadiah,
## misi harian online, turnamen terjadwal, profil pemain, event, gacha.
## Tab hanya menampilkan bagian yang sejenis dengan yang sedang dibuka,
## tiga paling banyak; sembilan sekaligus terlalu ramai di HP.

const Bahasa = preload("res://scripts/bahasa.gd")
const KartuPemain = preload("res://scripts/kartu_pemain.gd")
const BukaKartu = preload("res://scripts/buka_kartu.gd")
const Pentas = preload("res://scripts/pentas_kartu.gd")
const Foto = preload("res://scripts/foto_kartu.gd")
const Inventori = preload("res://scripts/inventori.gd")
const TAB := ["Pengumuman", "Riwayat", "Kotak hadiah", "Misi online", "Turnamen online", "Profil", "Event", "Gacha", "Komunitas"]
const BAGIAN := [[0, 6, 4], [2, 3, 7], [5, 1, 8]]      # kabar; hadiah; pemain
const TAB_IKON := ["lonceng", "riwayat", "hadiah", "bintang", "piala", "akun", "kalender", "gacha", "teman"]
static var _kini := 0
static var profil_nama := ""
var _isi: VBoxContainer
var _koin: Control
var _data := {}
var _kartu_semua: Array = []
var _skor_lapor := {}      # "id:ronde:lawan" -> [skor saya, skor lawan] yang sedang diisi
static var _aksi_sibuk := false    # satu aksi server sekali jalan: ketuk ganda tidak menggandakan klaim atau gacha

func _mulai_aksi() -> bool:
	if _aksi_sibuk:
		return false
	_aksi_sibuk = true
	return true

func isi() -> void:
	var gelap := ColorRect.new()
	gelap.color = Color(0.01, 0.03, 0.06, 0.38)
	gelap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(gelap, Vector2.ZERO, Vector2(w, h))
	Poni.lebarkan(gelap, app._penuh())
	_koin = koin()
	kepala(Bahasa.t(TAB[_kini]), "", _koin,
		String(app._pusat.get("asal", "beranda")))
	_tab_pusat()
	var gl := ScrollContainer.new()
	gl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var sb := gl.get_v_scroll_bar()
	sb.add_theme_stylebox_override("scroll", UI.style(Color(0, 0, 0, 0), 4, 0))
	sb.add_theme_stylebox_override("grabber", UI.style(Color(UI.KUNYIT, 0.5), 4, 0))
	sb.add_theme_stylebox_override("grabber_highlight", UI.style(Color(UI.KUNYIT, 0.8), 4, 0))
	taruh(gl, Vector2(TEPI, 164), Vector2(w - TEPI * 2.0, h - 188))
	_isi = kolom(14)
	_isi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_isi.custom_minimum_size.y = h - 196.0
	_isi.alignment = BoxContainer.ALIGNMENT_BEGIN
	gl.add_child(_isi)
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])
	_kartu_semua = []
	if bool(app._pusat.get("contoh", false)):
		_data = app._pusat.get("data", {})
		_gambar()
	elif _kini == 0:
		_kosong("lonceng", "Memuat pengumuman", "Mengambil kabar terbaru dari haqstudio.my.id...")
		_muncul()
		_muat_pengumuman()
	elif not Online.sudah_masuk():
		_kosong("akun", "Masuk Mode Online dulu", "Menu ini memakai akunmu supaya riwayat, hadiah, dan misimu ikut tersimpan.")
		_muncul()
	else:
		_kosong(TAB_IKON[_kini], "Memuat " + TAB[_kini].to_lower(), "Sebentar, mengambil data akunmu...")
		_muncul()
		_muat()

func _tab_pusat() -> void:
	var kelompok: Array = BAGIAN.filter(func(k: Array) -> bool: return _kini in k)[0]
	tab(kelompok.map(func(i: int) -> String: return TAB[i]), kelompok.find(_kini), func(i: int) -> void:
		_kini = kelompok[i]
		ulang(), 98.0)

func _muat_pengumuman() -> void:
	var r := await Online.muat_pengumuman()
	if not is_instance_valid(_isi):
		return
	_data = {"pengumuman": r.get("data", {})}
	_gambar()
	if r["ok"]:
		Online.tandai_pengumuman_dibaca()

func _muat() -> void:
	var r: Dictionary
	match _kini:
		1: r = await Online.riwayat_laga()
		2: r = await Online.kotak_hadiah()
		3: r = await Online.misi_online()
		4: r = await Online.turnamen_online()
		5: r = await Online.profil_pemain(profil_nama if profil_nama != "" else Online.username)
		6: r = await Online.event_online()
		7: r = await Online.gacha_online()
		8: r = await Online.komunitas_online()
		_: r = {"ok": true, "data": {}}
	if not is_instance_valid(_isi):
		return
	if not bool(r.get("ok", false)):
		_data = {"galat": Online.pesan_galat(String(r.get("error", "")))}
	else:
		_data = r.get("data", {})
		if _kini == 7 and _data.get("gacha") is Dictionary:
			var masuk := Inventori.selaras(_data.get("koleksi", []), _data["gacha"].get("isi", []))
			if masuk > 0:
				app.toast("%d pemain dari kartumu masuk Tim saya" % masuk)
		if _kini == 7 and _data.has("saldoKoin"):
			# Saldo server yang benar: koin lokal bisa tertinggal dari
			# belanja perangkat lain, tombol gacha jangan menipu.
			if bool(_data.get("gm", false)):
				Online.gm = true
			Data.koin = int(_data["saldoKoin"])
			Data.simpan()
	_gambar()

## Koin di kepala layar mengikuti belanja dan hadiah tanpa membuka ulang layarnya.
func _segarkan_koin() -> void:
	var baru := koin()
	add_child(baru)
	baru.reset_size()
	baru.position = _koin.position + Vector2(_koin.size.x - baru.size.x, 0)
	move_child(baru, _koin.get_index())
	_koin.queue_free()
	_koin = baru

func _gambar() -> void:
	_segarkan_koin()
	for c in _isi.get_children():
		c.queue_free()
	_kartu_semua = []
	if String(_data.get("galat", "")) != "":
		_kosong("wifi", "Belum bisa dimuat", String(_data["galat"]))
	else:
		match _kini:
			0: _pengumuman()
			1: _riwayat()
			2: _hadiah()
			3: _misi()
			4: _turnamen()
			5: _profil()
			6: _event()
			7: _gacha()
			8: _komunitas()
	_muncul()

## Kartu masuk berurutan: memudar dan membesar halus dari tengahnya.
func _muncul() -> void:
	# HP mutu Rendah dan Kurangi gerak langsung tampil. Koleksi 40 card
	# tidak boleh menunggu giliran animasi sampai dua detik atau membuat
	# 40 tween menggambar ulang card vektor bersamaan di HP lemah.
	if Settings.kurangi_gerak or Settings.grafis == 0:
		return
	for i in _kartu_semua.size():
		var c: Control = _kartu_semua[i]
		if not is_instance_valid(c):
			continue
		var jeda := minf(0.04 * i, 0.32)
		c.modulate.a = 0.0
		c.scale = Vector2(0.96, 0.96)
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(jeda)
		tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_delay(jeda) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2 if w >= 980.0 else 1
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_isi.add_child(g)
	return g

func _judul_bagian(teks: String, ikon: String, warna: Color) -> void:
	var b := baris(10)
	var ic := UI.icon(ikon, 28, warna)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(ic)
	var lb := tulisan(teks.to_upper(), 20, UI.KAIN, true)
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(lb)
	var gr := garis()
	gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(gr)
	_isi.add_child(b)
	_kartu_semua.append(b)

func _chip(teks: String, warna: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(warna, 0.16)
	sb.border_color = Color(warna, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(tulisan(teks, 15, warna, true))
	return p

## Kartu angka kecil untuk ringkasan: nilai besar di atas, arti di bawah.
func _angka(nilai: String, arti: String, warna: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", kartu_kaca().isian(10, 10))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := kolom(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var n := tulisan(nilai, 30, warna_arti(warna), true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var a := tulisan(arti, 17, UI.SAMAR)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	p.add_child(v)
	_kartu_semua.append(p)
	return p

## Satu kartu isi. opsi: lencana, progres (Vector2 nilai,target),
## progres_teks, tombol, tekan, mati, warna_tombol, besar, tambahan
## (Callable menerima kolom isi untuk baris ekstra di bawah keterangan).
func _kartu(ikon: String, warna: Color, judul: String, isi_teks: String,
		opsi := {}) -> PanelContainer:
	var besar := bool(opsi.get("besar", false))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", kartu_kaca().isian(18, 16))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := kolom(10)
	p.add_child(v)
	var atas := baris(16)
	v.add_child(atas)
	atas.add_child(lambang(ikon, 76.0 if besar else 60.0, warna_arti(warna)))
	var teks := kolom(3)
	teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var baris_judul := baris(10)
	var jt := tulisan(judul, 29 if besar else 24, UI.KAIN, true)
	jt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jt.clip_text = true
	baris_judul.add_child(jt)
	if String(opsi.get("lencana", "")) != "":
		baris_judul.add_child(_chip(String(opsi["lencana"]), warna))
	teks.add_child(baris_judul)
	if isi_teks != "":
		teks.add_child(paragraf(isi_teks, 18 if besar else 17, UI.SAMAR))
	atas.add_child(teks)
	if opsi.has("progres"):
		var pr: Vector2 = opsi["progres"]
		var bp := baris(12)
		var batang_ := batang(clampf(pr.x / maxf(pr.y, 1.0), 0.0, 1.0), UI.EMAS if pr.x >= pr.y else UI.KUNYIT, 10)
		batang_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bp.add_child(batang_)
		bp.add_child(tulisan(String(opsi.get("progres_teks",
			"%d dari %d" % [int(pr.x), int(pr.y)])), 16, UI.KAIN, true))
		v.add_child(bp)
	if opsi.has("tambahan"):
		(opsi["tambahan"] as Callable).call(v)
	if String(opsi.get("tombol", "")) != "":
		var mati := bool(opsi.get("mati", false))
		var tb := baris(0)
		tb.alignment = BoxContainer.ALIGNMENT_END
		var t := UI.button(String(opsi["tombol"]),
			UI.REDUP if mati else opsi.get("warna_tombol", UI.KUNYIT), Vector2(210, 52), 18)
		t.disabled = mati
		var tekan: Callable = opsi.get("tekan", Callable())
		if tekan.is_valid():
			t.pressed.connect(tekan)
		tb.add_child(t)
		v.add_child(tb)
	_kartu_semua.append(p)
	return p

func _kosong(ikon: String, judul: String, isi_teks: String) -> void:
	_isi.add_child(_kartu(ikon, UI.KUNYIT, judul, isi_teks, {"besar": true}))

func _pengumuman() -> void:
	var p: Dictionary = _data.get("pengumuman", {}) if _data.get("pengumuman", {}) is Dictionary else {}
	if not bool(p.get("tampil", false)):
		_kosong("lonceng", "Belum ada pengumuman", "Kabar dari Haq Studio akan muncul di sini.")
		return
	var penting := String(p.get("bentuk", "modal")) == "modal"
	_isi.add_child(_kartu("lonceng", UI.EMAS if penting else UI.KUNYIT,
		String(p.get("judul", "Pengumuman")) if String(p.get("judul", "")) != "" else "Pengumuman",
		String(p.get("teks", "")) ,
		{"besar": true, "lencana": "PENTING" if penting else "KABAR"}))

func _riwayat() -> void:
	var daftar: Array = _data.get("riwayat", [])
	if daftar.is_empty():
		_kosong("riwayat", "Belum ada laga online", "Hasil Seru-seruan dan Ranked akan tercatat di sini sesudah laga selesai.")
		return
	var hitung := {"menang": 0, "kalah": 0, "seri": 0}
	for r in daftar:
		if hitung.has(String(r.get("hasil", ""))):
			hitung[String(r["hasil"])] += 1
	var ringkas := baris(14)
	ringkas.add_child(_angka(str(daftar.size()), "Laga tercatat", UI.KUNYIT))
	ringkas.add_child(_angka(str(hitung["menang"]), "Menang", UI.DAUN))
	ringkas.add_child(_angka(str(hitung["seri"]), "Seri", UI.LANGIT))
	ringkas.add_child(_angka(str(hitung["kalah"]), "Kalah", UI.CABAI))
	_isi.add_child(ringkas)
	var g := _grid()
	for r in daftar:
		var hasil := String(r.get("hasil", ""))
		var warna := UI.DAUN if hasil == "menang" else UI.CABAI if hasil == "kalah" else UI.LANGIT
		var poin := int(r.get("poin", 0))
		g.add_child(_kartu("tangga" if String(r.get("mode", "")) == "ranked" else "dunia", warna,
			"%s lawan %s" % [hasil.capitalize() if hasil != "" else "Laga", String(r.get("lawan", ""))],
			"%s, lawan main di %s\nPoin %s" % [
				"Ranked" if String(r.get("mode", "")) == "ranked" else "Seru-seruan",
				Online.nama_platform(String(r.get("platformLawan", ""))),
				("+" if poin > 0 else "") + str(poin)],
			{"lencana": "%s - %s" % [str(r.get("skorSaya", "-")), str(r.get("skorLawan", "-"))]}))

func _hadiah() -> void:
	var daftar: Array = _data.get("hadiah", [])
	if daftar.is_empty():
		_kosong("hadiah", "Kotak hadiah kosong", "Hadiah misi, musim ranked, dan kiriman HAQ Studio terkumpul di sini.")
		return
	var belum := 0
	for h in daftar:
		belum += int(not bool(h.get("diambil", false)))
	_judul_bagian("%d hadiah, %d belum diambil" % [daftar.size(), belum], "hadiah", UI.EMAS)
	var g := _grid()
	for i in daftar.size():
		var h: Dictionary = daftar[i]
		var diambil := bool(h.get("diambil", false))
		var id_h := String(h.get("id", ""))
		g.add_child(_kartu("hadiah", UI.SAMAR if diambil else UI.EMAS,
			String(h.get("judul", "Hadiah")), String(h.get("isi", "")),
			{"lencana": "%d koin" % int(h.get("koin", 0)),
			"tombol": "Sudah diambil" if diambil else "Ambil hadiah",
			"tekan": func() -> void: _ambil_hadiah(id_h), "mati": diambil,
			"warna_tombol": UI.EMAS}))

func _ambil_hadiah(id_h: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.ambil_hadiah(id_h)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		if r["data"].has("saldoKoin"):
			Data.koin = int(r["data"]["saldoKoin"])
			Online.catat_versi_save(int(r["data"].get("saveVersion", Online.base_version)))
		else:
			Data.koin += int(r["data"].get("koin", 0))
		Data.simpan()
		Online.unggah_sekarang()
		app.toast("Hadiah masuk, koin bertambah")
		_muat()
	else:
		app.toast(Online.pesan_galat(String(r.get("error", ""))))

func _misi() -> void:
	var daftar: Array = _data.get("misi", [])
	if daftar.is_empty():
		_kosong("bintang", "Misi hari ini belum ada", "Coba buka lagi nanti.")
		return
	_judul_bagian("Misi hari ini", "bintang", UI.EMAS)
	var g := _grid()
	for i in daftar.size():
		var m: Dictionary = daftar[i]
		var selesai := bool(m.get("selesai", false))
		var diambil := bool(m.get("diambil", false))
		var id_m := String(m.get("id", ""))
		g.add_child(_kartu("bintang",
			UI.SAMAR if diambil else UI.EMAS if selesai else UI.KUNYIT,
			String(m.get("judul", "Misi")), "Hadiah masuk kotak hadiah sesudah diambil.",
			{"lencana": "%d koin" % int(m.get("koin", 0)),
			"progres": Vector2(int(m.get("progres", 0)), int(m.get("target", 1))),
			"tombol": "Sudah diambil" if diambil else "Ambil misi" if selesai else "Belum selesai",
			"tekan": func() -> void: _ambil_misi(id_m), "mati": diambil or not selesai,
			"warna_tombol": UI.EMAS}))

func _ambil_misi(id_m: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.ambil_misi(id_m)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Hadiah misi masuk kotak hadiah" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

func _turnamen() -> void:
	var daftar: Array = _data.get("turnamen", [])
	if not daftar.is_empty():
		var ringkas := baris(14)
		ringkas.add_child(_angka(str(daftar.size()), "Turnamen", UI.KUNYIT))
		ringkas.add_child(_angka(str(daftar.reduce(func(n, t): return n + int(t.get("jumlahPeserta", 0)), 0)), "Peserta", UI.DAUN))
		ringkas.add_child(_angka(str(daftar.reduce(func(n, t): return n + int(t.get("hadiahKoin", 0)), 0)), "Koin hadiah", UI.EMAS))
		_isi.add_child(ringkas)
	if daftar.is_empty():
		_kosong("piala", "Belum ada turnamen online", "Jadwalnya akan tampil di sini.")
		return
	for i in daftar.size():
		var t: Dictionary = daftar[i]
		var status := String(t.get("status", "daftar"))
		var teks_status: String = {"daftar": "Pendaftaran dibuka", "ditunda": "Ditunda, peserta kurang dari 4",
			"berjalan": "Bagan sudah dibuat", "selesai": "Selesai, juara " + String(t.get("juara", ""))}.get(status, status)
		var bagan: Array = t.get("bagan", [])
		var id_t := String(t.get("id", ""))
		var warna: Color = UI.EMAS
		var laga_saya := _laga_saya(t, status)
		var mulai := ""
		if int(t.get("mulai", 0)) > 0:
			mulai = ", mulai " + _tanggal(int(t["mulai"]))
		_isi.add_child(_kartu("piala", warna,
			String(t.get("nama", "Turnamen online")),
			"%s%s\n%d peserta, hadiah %d koin" % [teks_status, mulai,
				int(t.get("jumlahPeserta", 0)), int(t.get("hadiahKoin", 0))],
			{"besar": true, "lencana": teks_status.to_upper(),
			"tombol": "Sudah daftar" if bool(t.get("terdaftar", false)) else "Daftar turnamen",
			"tekan": func() -> void: _daftar_turnamen(id_t),
			"mati": bool(t.get("terdaftar", false)) or status != "daftar",
			"tambahan": func(v: VBoxContainer) -> void:
				for pasangan in bagan:
					var bp := baris(10)
					bp.add_child(sela(100, 0))
					var ic := UI.icon("teman", 24, UI.KUNYIT)
					ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					bp.add_child(ic)
					var skor := ""
					if pasangan.get("skorKiri") != null:
						skor = "  %d-%d" % [int(pasangan["skorKiri"]), int(pasangan["skorKanan"])]
					if String(pasangan.get("pemenang", "")) != "":
						skor += "  menang " + String(pasangan["pemenang"])
					bp.add_child(tulisan("Ronde %d: %s lawan %s%s" % [int(pasangan.get("ronde", 1)),
						String(pasangan.get("kiri", "")),
						String(pasangan.get("kanan", "bye")) if pasangan.get("kanan") != null else "bye", skor],
						17, UI.KAIN))
					v.add_child(bp)
				if not laga_saya.is_empty():
					_panel_lapor(v, id_t, laga_saya, warna)}))

## Laga bagan yang wajib kulaporkan: turnamen berjalan, aku terdaftar,
## belum ada pemenang, dan lawannya jelas. Kosong bila tidak ada.
## "awal" berisi laporanku yang sudah masuk server ([saya, lawan]) bila ada.
func _laga_saya(t: Dictionary, status: String) -> Dictionary:
	if status != "berjalan" or not bool(t.get("terdaftar", false)) \
			or Online.username == "":
		return {}
	for pasangan in t.get("bagan", []):
		if not (pasangan is Dictionary):
			continue
		if String(pasangan.get("pemenang", "")) != "":
			continue
		var kiri := String(pasangan.get("kiri", ""))
		var kanan := String(pasangan.get("kanan", "")) \
			if pasangan.get("kanan") != null else ""
		if Online.username != kiri and Online.username != kanan:
			continue
		var lawan := kanan if kiri == Online.username else kiri
		if lawan == "" or lawan == "bye":
			continue
		var laporan: Dictionary = pasangan.get("laporan", {}) \
			if pasangan.get("laporan", {}) is Dictionary else {}
		var punya: Array = laporan.get(Online.username, []) \
			if laporan.get(Online.username, []) is Array else []
		var awal := []
		if punya.size() == 2:
			awal = [int(punya[0]), int(punya[1])] if kiri == Online.username \
				else [int(punya[1]), int(punya[0])]
		return {"lawan": lawan, "ronde": int(pasangan.get("ronde", 1)),
			"awal": awal}
	return {}

## Panel lapor hasil di dalam kartu turnamen, sejajar kolom teks kartu.
## Skor diisi stepper besar; isian disimpan di _skor_lapor supaya tidak
## hilang bila pengiriman gagal atau kartu digambar ulang.
func _panel_lapor(v: VBoxContainer, id_t: String, laga: Dictionary,
		warna: Color) -> void:
	var lawan := String(laga["lawan"])
	var kunci := "%s:%d:%s" % [id_t, int(laga["ronde"]), lawan]
	if not _skor_lapor.has(kunci):
		var awal: Array = laga.get("awal", [])
		_skor_lapor[kunci] = awal.duplicate() if awal.size() == 2 else [0, 0]
	var sudah: bool = (laga.get("awal", []) as Array).size() == 2
	var bungkus := baris(0)
	if w >= 980.0:
		bungkus.add_child(sela(100, 0))
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
		"sudut": [14.0, 14.0, 14.0, 14.0], "tepi": Color(warna, 0.6),
		"tebal": 1.5, "atas": Color(0.02, 0.05, 0.09, 0.72),
		"bawah": Color(0.02, 0.05, 0.09, 0.88)}).isian(16, 14))
	bungkus.add_child(p)
	v.add_child(bungkus)
	var isi_p := kolom(10)
	p.add_child(isi_p)
	var kepala_p := baris(10)
	var ic := UI.icon("lapor", 26, warna)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala_p.add_child(ic)
	var judul := tulisan("Lapor hasil ronde %d lawan %s" % [int(laga["ronde"]), lawan],
		21, UI.KAIN, true)
	judul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	judul.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	judul.clip_text = true
	kepala_p.add_child(judul)
	isi_p.add_child(kepala_p)
	isi_p.add_child(paragraf(
		"Kamu sudah melaporkan skor ini, menunggu lawan. Ubah lalu lapor lagi bila keliru." if sudah else
		"Isi skor akhir lagamu. Hasil dicatat sesudah lawan melaporkan skor yang sama.",
		15, UI.SAMAR))
	var label_skor: Array = []
	var tombol_kurang: Array = []
	var tombol_tambah: Array = []
	var pesan := tulisan("", 15, UI.SAMAR)
	pesan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pesan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pesan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var segarkan := func() -> void:
		var skor: Array = _skor_lapor[kunci]
		for sisi in 2:
			(label_skor[sisi] as Label).text = str(int(skor[sisi]))
			(tombol_kurang[sisi] as Button).disabled = int(skor[sisi]) <= 0
			(tombol_tambah[sisi] as Button).disabled = int(skor[sisi]) >= 99
		if int(skor[0]) == int(skor[1]):
			pesan.text = "Skor seri. Laga turnamen harus ada pemenangnya."
			pesan.add_theme_color_override("font_color", UI.CABAI)
		else:
			pesan.text = "%s %d-%d, tercatat sesudah lawan lapor skor sama." % [
				"Kamu menang" if int(skor[0]) > int(skor[1]) else "Kamu kalah",
				int(skor[0]), int(skor[1])]
			pesan.add_theme_color_override("font_color", UI.SAMAR)
	for sisi in 2:
		var sisi_i := sisi
		var aksen := UI.KUNYIT if sisi == 0 else UI.CABAI
		var bp := baris(10)
		var nama := kolom(0)
		nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nama.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm := tulisan(Online.username if sisi == 0 else lawan, 20, UI.KAIN, true)
		nm.clip_text = true
		nama.add_child(nm)
		nama.add_child(tulisan("Skor kamu" if sisi == 0 else "Skor lawan", 14, aksen, true))
		bp.add_child(nama)
		var kurang := UI.button("-", Color.WHITE, Vector2(56, 52), 26)
		kurang.tooltip_text = "Kurangi skor kamu" if sisi == 0 else "Kurangi skor lawan"
		kurang.pressed.connect(func() -> void:
			_skor_lapor[kunci][sisi_i] = clampi(int(_skor_lapor[kunci][sisi_i]) - 1, 0, 99)
			segarkan.call())
		bp.add_child(kurang)
		tombol_kurang.append(kurang)
		var angka := tulisan("0", 36, aksen, true)
		angka.custom_minimum_size = Vector2(64, 52)
		angka.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		angka.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bp.add_child(angka)
		label_skor.append(angka)
		var tambah := UI.button("+", Color.WHITE, Vector2(56, 52), 26)
		tambah.tooltip_text = "Tambah skor kamu" if sisi == 0 else "Tambah skor lawan"
		tambah.pressed.connect(func() -> void:
			_skor_lapor[kunci][sisi_i] = clampi(int(_skor_lapor[kunci][sisi_i]) + 1, 0, 99)
			segarkan.call())
		bp.add_child(tambah)
		tombol_tambah.append(tambah)
		isi_p.add_child(bp)
	var kaki := baris(12)
	kaki.add_child(pesan)
	var kirim := UI.button("Lapor hasil", UI.EMAS, Vector2(220, 56), 19)
	kirim.pressed.connect(func() -> void: _kirim_lapor(id_t, kunci, kirim))
	kaki.add_child(kirim)
	isi_p.add_child(kaki)
	segarkan.call()

func _kirim_lapor(id_t: String, kunci: String, tombol: Button) -> void:
	var skor: Array = _skor_lapor.get(kunci, [0, 0])
	if int(skor[0]) == int(skor[1]):
		app.toast("Skor seri tidak bisa dilaporkan. Laga turnamen harus ada pemenangnya.")
		return
	tombol.disabled = true
	tombol.text = "Mengirim..."
	var r := await Online.lapor_hasil_turnamen(id_t, int(skor[0]), int(skor[1]))
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		var st := String((r.get("data", {}) as Dictionary).get("status", ""))
		app.toast("Hasil dicatat, bagan diperbarui." if st == "dicatat"
			else "Hasil terkirim, menunggu laporan lawan yang sama.")
		_skor_lapor.erase(kunci)
		_muat()
	else:
		app.toast(Online.pesan_galat(String(r.get("error", ""))))
		if is_instance_valid(tombol):
			tombol.disabled = false
			tombol.text = "Lapor hasil"

func _tanggal(ms: int) -> String:
	if ms <= 0:
		return "tanggal menyusul"
	var d := Time.get_datetime_dict_from_unix_time(ms / 1000 + 7 * 3600)
	var bulan := ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli",
		"Agustus", "September", "Oktober", "November", "Desember"]
	return "%d %s %d" % [int(d["day"]), bulan[clampi(int(d["month"]) - 1, 0, 11)], int(d["year"])]

func _daftar_turnamen(id_t: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.daftar_turnamen(id_t)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Kamu terdaftar di turnamen" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

func _profil() -> void:
	if String(_data.get("username", "")) == "":
		_kosong("akun", "Profil belum dimuat", "Ketuk username di chat atau daftar teman untuk melihat profil pemain.")
		return
	var st: Dictionary = _data.get("statistik", {})
	var rk: Dictionary = _data.get("ranked", {})
	var plat := String(_data.get("platform", ""))
	var daring := bool(_data.get("online", false))
	_isi.add_child(_kartu(Online.ikon_platform(plat) if plat != "" else "akun", UI.KUNYIT,
		String(_data["username"]),
		"%s%s" % ["Online, main di " + Online.nama_platform(plat) if daring else "Sedang offline",
			", sejak " + Time.get_date_string_from_unix_time(int(int(_data.get("sejak", 0)) / 1000)) if int(_data.get("sejak", 0)) > 0 else ""],
		{"besar": true, "lencana": "ONLINE" if daring else "OFFLINE"}))
	var g := _grid()
	for plat_r in ["mobile", "pc"]:
		var p: Dictionary = rk.get(plat_r, {})
		g.add_child(_kartu("hp" if plat_r == "mobile" else "pc",
			UI.DAUN if plat_r == "mobile" else UI.LANGIT,
			"Ranked " + Online.nama_platform(plat_r),
			"Menang %d, kalah %d, seri %d" % [int(p.get("menang", 0)),
				int(p.get("kalah", 0)), int(p.get("seri", 0))],
			{"lencana": String(p.get("tingkat", "Gang")).to_upper(),
			"tambahan": func(v: VBoxContainer) -> void:
				var bp := baris(0)
				bp.add_child(sela(84, 0))
				bp.add_child(tulisan("%d poin" % int(p.get("poin", 1000)), 30, UI.EMAS, true))
				v.add_child(bp)}))
	g.add_child(_kartu("taktik", Color("b478ff"), "Statistik online",
		"%d gol, menang %d, kalah %d, seri %d" % [int(st.get("gol", 0)),
			int(st.get("menang", 0)), int(st.get("kalah", 0)), int(st.get("seri", 0))],
		{"lencana": "%d LAGA" % int(st.get("lagaOnline", 0))}))
	if String(_data["username"]) != Online.username:
		var nama := String(_data["username"])
		g.add_child(_kartu("teman", Color("ff5f9e"), "Jadi teman",
			"Undang " + nama + " jadi teman. Undangan harus diterima dulu.",
			{"tombol": "Undang teman", "tekan": func() -> void: _undang(nama)}))

func _undang(nama: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.undang_teman(nama)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Undangan teman terkirim" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))

func _event() -> void:
	var daftar: Array = _data.get("event", [])
	if not daftar.is_empty():
		var ringkas := baris(14)
		ringkas.add_child(_angka(str(daftar.size()), "Event", UI.KUNYIT))
		ringkas.add_child(_angka(str(daftar.filter(func(e): return String(e.get("status", "")) == "berjalan").size()), "Berjalan", UI.DAUN))
		ringkas.add_child(_angka(str(daftar.reduce(func(n, e): return n + int(e.get("hadiahKoin", 0)), 0)), "Koin hadiah", UI.EMAS))
		_isi.add_child(ringkas)
	if daftar.is_empty():
		_kosong("kalender", "Belum ada event", "Event dari panel admin HAQ Studio akan tampil di sini.")
		return
	for i in daftar.size():
		var e: Dictionary = daftar[i]
		var status := String(e.get("status", "berjalan"))
		var teks_status: String = {"berjalan": "Berjalan", "akan_datang": "Akan datang", "selesai": "Selesai"}.get(status, status)
		var id_e := String(e.get("id", ""))
		var progres := int(e.get("progres", 0))
		var target := int(e.get("target", 1))
		var tombol := "Ikut event"
		var mati := status == "selesai"
		if bool(e.get("terdaftar", false)):
			tombol = "Klaim hadiah" if progres >= target else "Sedang ikut"
			mati = progres < target
		var hadiah := "Hadiah %d koin" % int(e.get("hadiahKoin", 0))
		if String(e.get("hadiahPerlengkapan", "")) != "":
			hadiah += " dan " + String(e["hadiahPerlengkapan"])
		_isi.add_child(_kartu("kalender",
			UI.SAMAR if status == "selesai" else UI.EMAS,
			String(e.get("judul", "Event")),
			"%s sampai %s\n%s\n%s" % [
				_tanggal(int(e.get("mulai", 0))), _tanggal(int(e.get("selesai", 0))),
				String(e.get("syarat", "")) if String(e.get("syarat", "")) != "" else "Syarat tampil di sini saat event dibuka.", hadiah],
			{"besar": true, "lencana": teks_status.to_upper(),
			"progres": Vector2(progres, target),
			"progres_teks": "Target %d dari %d" % [progres, target],
			"tombol": tombol,
			"tekan": func() -> void: _aksi_event(id_e, bool(e.get("terdaftar", false))),
			"mati": mati, "warna_tombol": UI.EMAS}))

func _aksi_event(id_e: String, sudah_ikut: bool) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.klaim_event(id_e) if sudah_ikut else await Online.ikut_event(id_e)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Hadiah event masuk kotak hadiah" if sudah_ikut and bool(r.get("ok", false)) else "Kamu ikut event" if bool(r.get("ok", false)) else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

static func _data_kartu(item: Dictionary) -> Dictionary:
	return Inventori.lengkapi(item)

var _buka: BukaKartu
var _pajangan: Pentas
var _bungkus_toko := Rect2()      # letak bungkus di pajangan
var _pernah_dipajang := false

## Layar kartu: bungkusnya dan kartu terbaik di kiri, tombol buka di kanan, koleksi di bawah.
func _gacha() -> void:
	var g: Dictionary = _data.get("gacha", {})
	if g.is_empty():
		_kosong("gacha", "Gacha belum dibuka", "Isi gacha diatur dari panel admin HAQ Studio.")
		return
	var peluang: Dictionary = g.get("peluang", {})
	var harga := int(g.get("harga", 100))
	var aktif := bool(_data.get("aktif", true))
	var target := maxi(int(g.get("pityTarget", 25)), 1)
	var sisa := maxi(target - int(_data.get("pity", 0)), 1)
	var koleksi: Array = _data.get("koleksi", [])
	var semua: Array = (g.get("isi", []) as Array).map(func(x: Dictionary) -> Dictionary: return _data_kartu(x))
	semua.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rating"]) > int(b["rating"]))
	var punya := semua.filter(func(x: Dictionary) -> bool: return Foto.kunci(x) in koleksi).size()

	var luas := w - TEPI * 2.0
	var tinggi := 404.0
	var hero := Control.new()
	hero.custom_minimum_size = Vector2(0, tinggi)
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_isi.add_child(hero)
	var kiri := luas * 0.56
	_pajang(hero, semua, koleksi, Vector2(kiri, tinggi))

	var v := kolom(12)
	v.position = Vector2(kiri + 24.0, 0)
	v.size = Vector2(luas - kiri - 24.0, tinggi)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(v)
	v.add_child(tulisan("Kartu Pahlawan", 46, UI.KAIN, true))
	var a := baris(12)
	a.add_child(tulisan("%d dari %d kartu terkumpul" % [punya, semua.size()], 19, UI.KAIN))
	v.add_child(a)
	v.add_child(batang(punya / maxf(1.0, semua.size()), UI.KUNYIT, 8))
	v.add_child(tulisan("Pack berikutnya pasti Epik atau Legenda" if sisa <= 1 else "Epik atau Legenda pasti keluar dalam %d pack" % sisa, 19, UI.EMAS))
	var sela_ := Control.new()
	sela_.custom_minimum_size.y = 4
	v.add_child(sela_)
	var tombol := baris(14)
	var lebar := (luas - kiri - 38.0) * 0.5
	for it in [["Buka 1", 1, UI.CABAI], ["Buka 10", 10, UI.KAIN]]:
		var bisa := aktif and (Online.gm or Data.koin >= harga * int(it[1]))
		var b := BukaKartu.tombol_koin(it[0], harga * int(it[1]), it[2] if bisa else UI.REDUP, Vector2(lebar, 72))
		b.disabled = not bisa
		b.pressed.connect(_putar_gacha.bind(int(it[1])))
		tombol.add_child(b)
	v.add_child(tombol)
	if not aktif:
		v.add_child(tulisan("Gacha sedang tutup.", 18, UI.CABAI))
	elif not Online.gm and Data.koin < harga:
		v.add_child(tulisan("Kurang %d koin. Main laga atau ambil misi." % (harga - Data.koin), 18, UI.CABAI))
	var p := HFlowContainer.new()
	p.add_theme_constant_override("h_separation", 18)
	p.add_theme_constant_override("v_separation", 4)
	for t in ["legenda", "epik", "langka", "biasa"]:
		var satu := baris(7)
		var titik := Panel.new()
		titik.custom_minimum_size = Vector2(12, 16)
		titik.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		titik.mouse_filter = Control.MOUSE_FILTER_IGNORE
		titik.add_theme_stylebox_override("panel", UI.style(KartuPemain.RUPA[t][4], 3, 0))
		satu.add_child(titik)
		satu.add_child(tulisan("%s %d%%" % [KartuPemain.NAMA[t], int(peluang.get(t, 0))], 16, UI.SAMAR))
		p.add_child(satu)
	v.add_child(p)
	v.add_child(paragraf("Pemain yang kamu dapat langsung masuk Tim saya dan bisa dimainkan. Kartu dobel kembali %d koin." % int(harga * 0.2), 15, UI.SAMAR))

	if not semua.is_empty():
		_judul_bagian("Koleksi", "gacha", UI.KAIN)
		var gr := GridContainer.new()
		gr.columns = 6 if w >= 1400.0 else 5
		gr.add_theme_constant_override("h_separation", 16)
		gr.add_theme_constant_override("v_separation", 16)
		gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_isi.add_child(gr)
		var lk := floorf((luas - 12.0 - 16.0 * (gr.columns - 1)) / gr.columns)
		for x in semua:
			var ada := Foto.kunci(x) in koleksi
			var k := KartuPemain.new()
			k.atur(x, ada, true)
			k.custom_minimum_size = Vector2(lk, lk * KartuPemain.RASIO)
			k.bisa_dipilih(_lihat_kartu.bind(x, ada, k))
			gr.add_child(k)

	var hasil: Array = _data.get("hasil_daftar", [])
	if not hasil.is_empty() and not is_instance_valid(_buka):
		_buka_layar(harga)
		_buka.hasil(_siapkan_hasil(hasil))

## Kipas kartu terbaik dengan bungkusnya di depan.
func _pajang(induk: Control, semua: Array, koleksi: Array, luas: Vector2) -> void:
	var sorot := TextureRect.new()
	sorot.texture = BukaKartu.bulatan()
	sorot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sorot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sorot.size = Vector2(luas.x * 1.05, luas.y * 1.5)
	sorot.position = Vector2(luas.x * 0.02, -luas.y * 0.25)
	sorot.modulate = Color(0.95, 0.72, 0.30, 0.30)
	induk.add_child(sorot)
	var p := Pentas.new()
	induk.add_child(p)
	p.siapkan(luas)
	p.hidup = true
	_pajangan = p
	var tb := luas.y * 0.90
	_bungkus_toko = Rect2(22.0, luas.y * 0.05, tb * BukaKartu.BUNGKUS.get_width() / BukaKartu.BUNGKUS.get_height(), tb)
	# Kartu kanan menindih yang kiri, supaya nilai dan logo di sisi kiri tiap kartu tetap terbaca.
	var t := luas.y * 0.74
	var uk := Vector2(t / KartuPemain.RASIO, t)
	var pilih := semua.slice(0, 3 if luas.x > 780.0 else 2)
	var awal := 268.0
	var jarak := (luas.x - awal - uk.x - 22.0) / maxf(1.0, pilih.size() - 1)
	for i in pilih.size():
		var tempat := Rect2(Vector2(awal + jarak * i, luas.y * 0.5 - t * 0.5), uk)
		var k := p.buat_kartu(pilih[i], t, true)
		k.tuju = p.titik(tempat.get_center(), -0.35 + 0.16 * i)
		k.putar = Vector3(0.0, -0.20, deg_to_rad([-1.5, -2.5, -4.0][i]))
		k.ayun = 0.7
		k.fase = 1.0 + i * 1.7
		k.kenyal = 0.95 - 0.12 * i
		k.redam = 0.72
		k.lompat()
		if not _pernah_dipajang:      # pertama dibuka: kartunya keluar dari balik bungkus
			k.letak = p.titik(_bungkus_toko.get_center(), -0.5)
			k.sudut.y = -1.1
		var tombol := Button.new()
		tombol.position = tempat.position
		tombol.size = uk
		tombol.focus_mode = Control.FOCUS_NONE
		tombol.mouse_filter = Control.MOUSE_FILTER_PASS
		for n in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			tombol.add_theme_stylebox_override(n, StyleBoxEmpty.new())
		tombol.add_to_group("pilihan")
		tombol.pressed.connect(_lihat_kartu.bind(pilih[i], Foto.kunci(pilih[i]) in koleksi, tombol))
		tombol.button_down.connect(func() -> void: k.laju.z -= 4.0)
		induk.add_child(tombol)
	var b := p.buat_bungkus(tb)
	b.tuju = p.titik(_bungkus_toko.get_center(), 0.15)
	b.putar.z = deg_to_rad(4.0)
	b.ayun = 1.0
	b.lompat()
	_pernah_dipajang = true

const POSISI := {"GK": "Kiper", "FIXO": "Bek", "ALA": "Sayap", "PIVO": "Penyerang"}

## Satu kartu dari dekat, dengan ceritanya.
func _lihat_kartu(x: Dictionary, ada: bool, dari: Control = null) -> void:
	Suara.main("klik", 0.6)
	var lapis := Control.new()
	lapis.add_to_group("lapis")
	var tutup_ := func() -> void:
		if not lapis.is_in_group("lapis"):
			return
		lapis.remove_from_group("lapis")
		for c in lapis.find_children("*", "Button", true, false):
			c.remove_from_group("pilihan")
		lapis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := lapis.create_tween()
		tw.tween_property(lapis, "modulate:a", 0.0, 0.0 if Settings.kurangi_gerak else 0.11)
		tw.tween_callback(lapis.queue_free)
	lapis.set_meta("mundur", tutup_)
	lapis.mouse_filter = Control.MOUSE_FILTER_STOP
	taruh(lapis, Vector2.ZERO, Vector2(w, h))
	var gelap := ColorRect.new()
	gelap.color = Color(0.008, 0.022, 0.045, 0.985)
	gelap.size = Vector2(w, h)
	Poni.lebarkan(gelap, app._penuh())
	lapis.add_child(gelap)
	var t := minf(h - 100.0, 600.0)
	var uk := Vector2(t / KartuPemain.RASIO, t)
	var kiri := (w - uk.x - 56.0 - 440.0) * 0.5
	var tempat := Rect2(Vector2(kiri, (h - t) * 0.5), uk)
	var p := Pentas.new()
	lapis.add_child(p)
	p.siapkan(Vector2(w, h))
	p.hidup = true
	var k := p.buat_kartu(x, t, false, ada)
	k.tuju = p.titik(tempat.get_center())
	k.ayun = 1.0
	k.kenyal = 1.35
	k.redam = 0.78
	k.lompat()
	if dari != null:      # terbang dari tempatnya di layar, sambil berputar
		var r := dari.get_global_rect()
		k.letak = p.titik(r.get_center() - global_position)
		k._besar = r.size.y / t
		k.sudut.y = -0.7
	else:
		k._besar = 0.8
	# Geser untuk memiringkan, ketuk kartunya untuk memutarnya, ketuk di luar untuk menutup.
	var pegang := {"awal": Vector2.ZERO, "jauh": 0.0, "ya": false}
	gelap.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				pegang.merge({"awal": e.position, "jauh": 0.0, "ya": true}, true)
				return
			var geser: float = pegang["jauh"]
			pegang["ya"] = false
			k.kenyal_putar = 1.1
			k.redam_putar = 0.55
			k.putar = Vector3(0, roundf(k.putar.y / TAU) * TAU, 0)
			if geser < 14.0:
				if not tempat.has_point(e.position):
					tutup_.call()
				elif ada:
					k.putar.y += TAU
					Suara.main("kartu", 0.6)
		elif e is InputEventMouseMotion and pegang["ya"]:
			var d: Vector2 = e.position - pegang["awal"]
			pegang["jauh"] = maxf(pegang["jauh"], d.length())
			k.kenyal_putar = 2.4
			k.redam_putar = 0.8
			k.putar = Vector3(clampf(d.y / 420.0, -0.5, 0.5), roundf(k.putar.y / TAU) * TAU + clampf(d.x / 320.0, -0.8, 0.8), 0.0))
	var v := kolom(10)
	v.position = Vector2(kiri + uk.x + 56.0, (h - t) * 0.5)
	v.size = Vector2(440, t)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lapis.add_child(v)
	v.add_child(pas(tulisan(String(x.get("nama", "")), 46, UI.KAIN, true), 440))
	v.add_child(tulisan("%s, %s" % [POSISI.get(String(x.get("posisi", "")), "Pemain"), String(x.get("klub", ""))], 20, UI.SAMAR))
	if String(x.get("kisah", "")) != "":
		v.add_child(paragraf(String(x["kisah"]), 19, UI.KAIN))
	for it in [["Gaya main", x.get("gaya", "")], ["Kaki andalan", x.get("kaki", "")], ["Tingkat", KartuPemain.NAMA.get(String(x.get("tingkat", "")), "Biasa")]]:
		if String(it[1]) != "":
			var b := baris(10)
			var n := tulisan(it[0], 18, UI.SAMAR)
			n.custom_minimum_size.x = 140
			b.add_child(n)
			b.add_child(tulisan(String(it[1]), 18, UI.KAIN, true))
			v.add_child(b)
	if not ada:
		v.add_child(tulisan("Belum kamu punya", 19, UI.EMAS, true))
	else:
		var letak := Inventori.letak(Foto.kunci(x))
		if letak != "":
			v.add_child(tulisan("Ada di skuadmu" if letak == "tim" else "Ada di inventorimu", 19, UI.DAUN, true))
			var atur := UI.button("Lihat di Tim saya", UI.KUNYIT, Vector2(260, 62), 22)
			atur.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			atur.pressed.connect(_ke_tim.bind(Foto.kunci(x)))
			v.add_child(atur)
	var tutup := UI.button("Tutup", UI.KAIN, Vector2(220, 62), 22)
	tutup.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tutup.pressed.connect(tutup_)
	v.add_child(tutup)
	if not Settings.kurangi_gerak:
		gelap.modulate.a = 0.0
		gelap.create_tween().tween_property(gelap, "modulate:a", 1.0, 0.16)
		v.modulate.a = 0.0
		var ke := v.position.x
		v.position.x = ke + 44.0
		var tw := v.create_tween().set_parallel(true)
		tw.tween_property(v, "modulate:a", 1.0, 0.28).set_delay(0.08)
		tw.tween_property(v, "position:x", ke, 0.45).set_delay(0.08).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)

## Komunitas tahap aman: klub universitas fiktif sebagai identitas,
## komunitas pemain maksimal 30, papan pengumuman pengurus tersaring
## server, tanpa chat bebas baru dan tanpa data pribadi.
func _komunitas() -> void:
	var daftar: Array = _data.get("komunitas", [])
	var saya: Dictionary = _data.get("saya", {}) if _data.get("saya", {}) is Dictionary else {}
	var klub_daftar: Array = _data.get("klubUniversitas", [])
	_judul_bagian("Komunitas", "teman", UI.KUNYIT)
	if saya.is_empty():
		_isi.add_child(_kartu("teman", UI.DAUN, "Belum punya komunitas",
			"Gabung komunitas yang terbuka, atau buat sendiri. Maksimal 30 anggota.",
			{"besar": true}))
	else:
		_isi.add_child(_kartu_komunitas(saya, true))
	if not klub_daftar.is_empty():
		_judul_bagian("Klub", "piala", UI.EMAS)
		var gk := _grid()
		for i in klub_daftar.size():
			var k: Dictionary = klub_daftar[i]
			gk.add_child(_kartu("piala", UI.EMAS,
				String(k.get("nama", "")), "%s, %s. Gaya: %s." % [
					String(k.get("julukan", "")), String(k.get("kota", "")),
					String(k.get("gaya", ""))],
				{"lencana": String(k.get("singkat", ""))}))
	if saya.is_empty():
		_judul_bagian("Buat komunitas", "tambah", UI.KUNYIT)
		_isi.add_child(_form_komunitas(klub_daftar))
	_judul_bagian("Komunitas pemain", "dunia", UI.LANGIT)
	var lain: Array = daftar.filter(func(k): return not bool(k.get("anggotaSaya", false)))
	if lain.is_empty():
		_isi.add_child(_kartu("dunia", UI.LANGIT,
			"Belum ada komunitas lain" if not saya.is_empty() else "Belum ada komunitas",
			"Komunitas terbuka pemain lain akan tampil di sini." if not saya.is_empty()
			else "Jadi yang pertama membuat komunitas untuk kawan mabar dan jadwal main bareng."))
	else:
		var g := _grid()
		for k in lain:
			g.add_child(_kartu_komunitas(k, false, not saya.is_empty()))

func _kartu_komunitas(k: Dictionary, milik_saya: bool, sudah_punya := false) -> PanelContainer:
	var klub: Dictionary = k.get("klub", {}) if k.get("klub", {}) is Dictionary else {}
	var id_kom := String(k.get("id", ""))
	var peran := String(k.get("peranSaya", ""))
	var isi_teks := String(k.get("deskripsi", ""))
	if isi_teks == "":
		isi_teks = "Komunitas mabar yang sopan dan aman."
	isi_teks += "\n%s, %s." % [String(klub.get("nama", "Klub kampus fiktif")),
		String(klub.get("julukan", ""))]
	var papan: Array = k.get("papan", [])
	if not papan.is_empty():
		isi_teks += "\nPapan: " + String((papan[0] as Dictionary).get("isi", ""))
	var opsi := {"lencana": "%d/%d ANGGOTA" % [int(k.get("jumlahAnggota", 0)),
			int(k.get("batasAnggota", 30))],
		"besar": milik_saya,
		"progres": Vector2(int(k.get("jumlahAnggota", 0)), int(k.get("batasAnggota", 30))),
		"progres_teks": "Terbuka" if bool(k.get("terbuka", true)) else "Tertutup"}
	if milik_saya:
		var semua_anggota: Array = k.get("anggota", [])
		var nama_anggota: Array = []
		for a in semua_anggota.slice(0, 12):
			nama_anggota.append("%s (%s%s)" % [String(a.get("username", "")),
				String(a.get("peran", "anggota")),
				", online" if bool(a.get("online", false)) else ""])
		isi_teks += "\nAnggota: " + ", ".join(nama_anggota)
		if semua_anggota.size() > 12:
			isi_teks += ", dan %d kawan lain" % (semua_anggota.size() - 12)
		opsi["tombol"] = "Keluar komunitas"
		opsi["warna_tombol"] = UI.CABAI
		opsi["tekan"] = func() -> void: _aksi_komunitas("keluar", id_kom)
	else:
		var penuh := int(k.get("jumlahAnggota", 0)) >= int(k.get("batasAnggota", 30))
		opsi["tombol"] = "Sudah punya komunitas" if sudah_punya else \
			"Penuh" if penuh else "Gabung" if bool(k.get("terbuka", true)) else "Tertutup"
		opsi["mati"] = sudah_punya or penuh or not bool(k.get("terbuka", true))
		opsi["warna_tombol"] = UI.DAUN
		opsi["tekan"] = func() -> void: _aksi_komunitas("gabung", id_kom)
	var kartu := _kartu("teman", UI.DAUN if milik_saya else UI.LANGIT,
		String(k.get("nama", "Komunitas")), isi_teks, opsi)
	if milik_saya and peran == "ketua":
		var v_atur := kartu.get_child(0) as VBoxContainer
		var b_atur := UI.button("Tutup gabung" if bool(k.get("terbuka", true)) else "Buka gabung",
			Color.WHITE, Vector2(190, 50), 17)
		b_atur.pressed.connect(func() -> void: _atur_komunitas(id_kom, not bool(k.get("terbuka", true))))
		var baris_atur := baris(0)
		baris_atur.alignment = BoxContainer.ALIGNMENT_END
		baris_atur.add_child(b_atur)
		v_atur.add_child(baris_atur)
	if milik_saya and peran in ["ketua", "wakil"]:
		var v := kartu.get_child(0) as VBoxContainer
		var e := LineEdit.new()
		e.placeholder_text = "Tulis pengumuman sopan untuk anggota"
		e.max_length = 240
		e.custom_minimum_size = Vector2(0, 54)
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.isian(e, 19)
		v.add_child(e)
		var b := UI.button("Kirim ke papan", UI.EMAS, Vector2(220, 52), 18)
		b.pressed.connect(func() -> void: _aksi_komunitas("papan", id_kom, e.text))
		var baris_t := baris(0)
		baris_t.alignment = BoxContainer.ALIGNMENT_END
		baris_t.add_child(b)
		v.add_child(baris_t)
	if not (milik_saya and peran == "ketua"):      # anggota juga boleh melapor
		var v := kartu.get_child(0) as VBoxContainer
		var b := UI.button("Lapor", Color.WHITE, Vector2(130, 48), 17)
		b.pressed.connect(func() -> void: _aksi_komunitas("lapor", id_kom))
		var baris_t := baris(0)
		baris_t.alignment = BoxContainer.ALIGNMENT_END
		baris_t.add_child(b)
		v.add_child(baris_t)
	return kartu

func _form_komunitas(klub_daftar: Array) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", kartu_kaca().isian(18, 16))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := kolom(10)
	p.add_child(v)
	var nama := LineEdit.new()
	nama.placeholder_text = "Nama komunitas, contoh Gang Fajar FC"
	nama.max_length = 32
	nama.custom_minimum_size = Vector2(0, 56)
	UI.isian(nama, 20)
	v.add_child(nama)
	var deskripsi := LineEdit.new()
	deskripsi.placeholder_text = "Deskripsi singkat, tanpa kontak atau tautan"
	deskripsi.max_length = 160
	deskripsi.custom_minimum_size = Vector2(0, 56)
	UI.isian(deskripsi, 19)
	v.add_child(deskripsi)
	var pilih := OptionButton.new()
	pilih.custom_minimum_size = Vector2(0, 56)
	pilih.visible = not klub_daftar.is_empty()      # daftar klub belum datang: jangan pajang kotak kosong
	pilih.add_theme_font_override("font", UI.badan(600))
	pilih.add_theme_font_size_override("font_size", 19)
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		pilih.add_theme_stylebox_override(k, kartu_kaca(false, 0.0 if k == "normal" else 0.12).isian(16, 10))
	for k in klub_daftar:
		pilih.add_item(String(k.get("nama", "Klub kampus fiktif")))
	v.add_child(pilih)
	var terbuka := CheckBox.new()
	terbuka.text = "Terbuka, pemain lain boleh gabung"
	terbuka.button_pressed = true
	terbuka.add_theme_font_override("font", UI.badan(600))
	terbuka.add_theme_font_size_override("font_size", 18)
	terbuka.add_theme_color_override("font_color", UI.KAIN)
	v.add_child(terbuka)
	var b := UI.button("Buat komunitas", UI.CABAI, Vector2(240, 58), 20)
	b.pressed.connect(func() -> void:
		var klub_id := ""
		if pilih.selected >= 0 and pilih.selected < klub_daftar.size():
			klub_id = String((klub_daftar[pilih.selected] as Dictionary).get("id", ""))
		_buat_komunitas(nama.text, deskripsi.text, klub_id, terbuka.button_pressed))
	var baris_t := baris(0)
	baris_t.alignment = BoxContainer.ALIGNMENT_END
	baris_t.add_child(b)
	v.add_child(baris_t)
	_kartu_semua.append(p)
	return p

func _buat_komunitas(nama: String, deskripsi: String, klub_id: String, terbuka: bool) -> void:
	if nama.strip_edges().length() < 3:
		app.toast("Nama komunitas minimal 3 huruf")
		return
	if not _mulai_aksi():
		return
	var r := await Online.buat_komunitas(nama.strip_edges(), deskripsi.strip_edges(), klub_id, terbuka)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	app.toast("Komunitas dibuat, selamat datang ketua" if bool(r.get("ok", false))
		else Online.pesan_galat(String(r.get("error", ""))))
	if bool(r.get("ok", false)):
		_muat()

func _atur_komunitas(id_kom: String, terbuka: bool) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.atur_komunitas(id_kom, terbuka)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	app.toast("Komunitas dibuka untuk gabung" if terbuka else "Komunitas ditutup untuk gabung baru"
		if bool(r.get("ok", false)) else Online.pesan_galat(String(r.get("error", ""))))
	if bool(r.get("ok", false)):
		_muat()

func _aksi_komunitas(aksi: String, id_kom: String, isi := "") -> void:
	if not _mulai_aksi():
		return
	var r: Dictionary
	match aksi:
		"gabung": r = await Online.gabung_komunitas(id_kom)
		"keluar": r = await Online.keluar_komunitas(id_kom)
		"papan": r = await Online.papan_komunitas(id_kom, isi.strip_edges())
		_: r = await Online.lapor_komunitas(id_kom)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	var pesan: String = {"gabung": "Kamu bergabung ke komunitas",
		"keluar": "Kamu keluar dari komunitas",
		"papan": "Pengumuman tampil di papan komunitas",
		"lapor": "Laporan terkirim, terima kasih"}.get(aksi, "Berhasil")
	app.toast(pesan if bool(r.get("ok", false))
		else Online.pesan_galat(String(r.get("error", ""))))
	if bool(r.get("ok", false)) and aksi != "lapor":
		_muat()


func _siapkan_hasil(daftar: Array) -> Array:
	return daftar.map(func(x: Dictionary) -> Dictionary: return {"item": _data_kartu(x.get("item", {})), "duplikat": bool(x.get("duplikat", false)), "kembaliKoin": int(x.get("kembaliKoin", 0)),
		"letak": String(x.get("letak", "tim"))})

func _buka_layar(harga: int) -> void:
	_buka = BukaKartu.new()
	_buka.w = w
	_buka.h = h
	_buka.harga = harga
	_buka.bisa_lagi = Online.gm or Data.koin >= harga
	# Bungkus di pajangan yang sama itu juga yang terbang ke tengah layar.
	if is_instance_valid(_pajangan) and _pajangan.is_visible_in_tree():
		_buka.asal = Rect2(_pajangan.global_position - global_position + _bungkus_toko.position, _bungkus_toko.size)
		_pajangan.visible = false
	_buka.add_to_group("lapis")
	_buka.set_meta("mundur", _tutup_buka)
	_buka.tutup.connect(_tutup_buka)
	_buka.atur_tim.connect(func() -> void:      # yang terpilih: pemain baru dengan nilai tertinggi
		var baru: Array = _buka.daftar.filter(func(x: Dictionary) -> bool: return Inventori.letak(Foto.kunci(x["item"])) != "" and not bool(x["duplikat"]))
		baru.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["item"]["rating"]) > int(b["item"]["rating"]))
		_ke_tim(Foto.kunci(baru[0]["item"]) if not baru.is_empty() else ""))
	_buka.lagi.connect(func() -> void:
		_tutup_buka(false)
		_putar_gacha(1))
	add_child(_buka)

func _ke_tim(id: String) -> void:
	_data.erase("hasil_daftar")
	app.LAYAR["tim"].pilih_kartu(id)
	app.show_screen("tim")

## Selagi server masih mengundi, tombol kembali tidak menutup: koinnya sudah terpakai dan kartunya sedang datang.
func _tutup_buka(gambar := true) -> void:
	if not is_instance_valid(_buka) or _buka.daftar.is_empty():
		return
	if not _buka.terbuka:
		_buka.lewati()
		return
	_buka.pergi()
	_buka = null
	_data.erase("hasil_daftar")
	if gambar:
		_gambar()

func _putar_gacha(jumlah := 1) -> void:
	var g: Dictionary = _data.get("gacha", {})
	var harga := int(g.get("harga", 100))
	if not bool(_data.get("aktif", true)):
		app.toast("Gacha sedang tutup. Coba lagi saat gacha dibuka.")
		return
	if not Online.gm and Data.koin < harga * jumlah:
		app.toast("Koin hasil main belum cukup untuk buka pack")
		return
	if not _mulai_aksi():
		return
	_data.erase("hasil_daftar")
	_buka_layar(harga)
	Suara.main("koin", 0.6)
	var daftar: Array = []
	var galat := ""
	for i in jumlah:
		_buka.kabar(i + 1, jumlah)
		var r := await Online.putar_gacha()
		if not is_instance_valid(self):
			_aksi_sibuk = false
			return
		if not bool(r.get("ok", false)):
			galat = String(r.get("error", ""))
			break
		if r["data"].has("saldoKoin"):
			Data.koin = int(r["data"]["saldoKoin"])
			Online.catat_versi_save(int(r["data"].get("saveVersion", Online.base_version)))
		else:
			Data.koin = Data.koin - harga + int(r["data"].get("kembaliKoin", 0))
		_data["pity"] = int(r["data"].get("pity", 0))
		_data["koleksi"] = r["data"].get("koleksi", [])
		var item = r["data"].get("item", {})
		if item is Dictionary and not bool(r["data"].get("duplikat", false)):
			r["data"]["letak"] = Inventori.terima(item)
		daftar.append(r["data"])
	_aksi_sibuk = false
	if daftar.is_empty():
		_buka.pergi()
		_buka = null
		app.toast(Online.pesan_galat(galat))
		_gambar()
		return
	Data.simpan()
	Online.unggah_sekarang()
	_data["hasil_daftar"] = daftar
	if galat != "":
		app.toast("Putaran berhenti di tengah: " + Online.pesan_galat(galat))
	_buka.bisa_lagi = Online.gm or Data.koin >= harga
	_buka.hasil(_siapkan_hasil(daftar))
	_segarkan_koin()      # koleksi dan sisa pack digambar ulang saat layar ini ditutup, bukan di tengah adegannya
