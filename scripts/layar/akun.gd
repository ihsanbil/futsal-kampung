extends "res://scripts/layar/dasar.gd"
## Layar akun online: daftar, verifikasi email, masuk, lupa PIN, profil,
## ganti PIN, keluar, dan hapus akun. Keadaannya di app._akun, jaringannya
## di online.gd. PIN selalu disamarkan dan tidak disimpan di app._akun.
## Tampilan mengikuti kartu berikon beranda: kartu berwarna miring,
## ikon besar dalam lingkaran, judul dan keterangan rata kiri.
## Formulir dua kolom: keterangan langkah di kiri, isian di kanan.
## Profil berupa kartu identitas dan grid kartu pilihan.

var _f := {}            # nama -> LineEdit yang sedang tampil
var _tombol := []       # tombol yang dimatikan selama menunggu server
var _pesan_label: Label
var _pesan_panel: PanelContainer
var _status_label: Label
var _form_v: VBoxContainer
var _panel_node: PanelContainer
var _kiri_node: VBoxContainer
var _form_lebar := 640.0
var _banner_panel: PanelContainer
var _banner_label: Label
var _banner_coba: Button
var _kirim := Callable()    # aksi tombol utama langkah ini, untuk tombol Enter di kolom isian

func isi() -> void:
	var a: Dictionary = app._akun
	if Online.sudah_masuk() and a["langkah"] in ["masuk", "daftar", "verifikasi", "lupa", "reset"]:
		a["langkah"] = "profil"
	kepala("Akun online", _subjudul(), null, String(a.get("kembali", "awal")))
	_formulir()
	_rapikan()
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])
	if not Online.status_berubah.is_connected(_segar_status):
		Online.status_berubah.connect(_segar_status)
	if not Online.sudah_masuk() and String(a.get("jaringan", "")) == "":
		_cek_jaringan()

func _subjudul() -> String:
	if Online.server_belum_aktif():
		return "Server belum diaktifkan"
	if Online.sudah_masuk():
		return "Masuk sebagai " + Online.username
	return "Mode Online wajib masuk akun"

func _ke(langkah: String, pesan := "", galat := false) -> void:
	app._akun["langkah"] = langkah
	app._akun["pesan"] = pesan
	app._akun["galat"] = galat
	app._akun["sibuk"] = false
	ulang()

func _pesan(teks: String, galat := true) -> void:
	app._akun["pesan"] = teks
	app._akun["galat"] = galat
	if is_instance_valid(_pesan_label):
		_pesan_label.text = teks
		_pesan_label.add_theme_color_override("font_color", Color("ffb59f") if galat else Color("a7f0c9"))
	if is_instance_valid(_pesan_panel):
		_pesan_panel.visible = teks != ""
		_pesan_panel.add_theme_stylebox_override("panel", _gaya_strip(
			Color("ff8a70") if galat else UI.DAUN))
	elif teks != "" and app != null:
		# Profil tanpa strip pesan: kabar lewat toast supaya tetap terlihat.
		app.toast(teks)

## Periksa server bisa dihubungi. Tanpa internet, layar masuk
## menjelaskan Mode Online butuh internet dan Offline tetap jalan.
func _cek_jaringan() -> void:
	if Online.server_belum_aktif():
		return
	app._akun["jaringan"] = "memeriksa"
	var req := HTTPRequest.new()
	req.timeout = 6.0
	add_child(req)
	var err := req.request(Online.server + "/healthz")
	if err != OK:
		req.queue_free()
		app._akun["jaringan"] = "tidak"
		_segar_banner()
		return
	var jawab: Array = await req.request_completed
	req.queue_free()
	if not is_instance_valid(self):
		return
	app._akun["jaringan"] = "ada" if int(jawab[0]) == HTTPRequest.RESULT_SUCCESS \
		and int(jawab[1]) >= 200 and int(jawab[1]) < 300 else "tidak"
	_segar_banner()

## Banner jaringan diganti di tempat. Dulu layar dibangun ulang begitu
## hasil cek datang, dan PIN atau kode yang sudah diketik hilang.
func _segar_banner() -> void:
	if not is_instance_valid(_banner_panel):
		return
	var tidak := String(app._akun.get("jaringan", "")) == "tidak"
	_banner_panel.visible = Online.server_belum_aktif() or tidak
	if is_instance_valid(_banner_coba):
		_banner_coba.visible = tidak and not Online.server_belum_aktif()
	_rapikan()

func _galat(r: Dictionary) -> void:
	if String(r["error"]) == "jaringan":
		app._akun["jaringan"] = "tidak"
		_segar_banner()
		_pesan(Online.pesan_galat("jaringan"))
	else:
		_pesan(Online.pesan_galat(String(r["error"])))

func _sibuk(ya: bool) -> void:
	app._akun["sibuk"] = ya
	for b in _tombol:
		if is_instance_valid(b):
			b.disabled = ya or Online.server_belum_aktif()

func _segar_status() -> void:
	if is_instance_valid(_status_label):
		_status_label.text = _teks_status()

func _teks_status() -> String:
	var nama := {"belum_masuk": "Save belum tersinkron", "server_belum_aktif": "Server belum aktif",
		"memeriksa": "Tersimpan otomatis", "tersinkron": "Tersimpan otomatis",
		"menunggu": "Tersimpan otomatis", "mengunggah": "Tersimpan otomatis",
		"gagal": "Gagal terhubung",
		"ditolak": "Menunggu giliran simpan"}
	var t: String = nama.get(Online.keadaan_save, Online.keadaan_save)
	if Online.pesan_save != "":
		t += "\n" + Online.pesan_save
	return t

# ------------------------------------------------------------------ bahan kartu
## Lingkaran warna berisi ikon tinta, sama seperti kartu kelompok beranda.
func _lingkaran(warna: Color, ikon: String, ukuran: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(ukuran, ukuran)
	c.size = Vector2(ukuran, ukuran)
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.94)
	ls.set_corner_radius_all(int(ukuran * 0.5))
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.size = Vector2(ukuran, ukuran)
	c.add_child(lingkaran)
	if ikon != "":
		var ic := UI.icon(ikon, int(ukuran * 0.62), UI.TINTA)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(ukuran * 0.19, ukuran * 0.19)
		c.add_child(ic)
	return c

func _gaya_kartu(warna: Color, kuat := false) -> StyleBox:
	return Kaca.buat({"miring": 10.0, "sudut": [16.0, 16.0, 16.0, 16.0],
		"tepi": Color(warna, 0.9 if kuat else 0.55), "tebal": 2.0 if kuat else 1.5,
		"pijar": 5.0 if kuat else 0.0,
		"atas": Color(warna.darkened(0.62), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)})

func _gaya_strip(warna: Color) -> StyleBox:
	return Kaca.buat({"sudut": [10.0, 10.0, 10.0, 10.0],
		"tepi": Color(warna, 0.8), "tebal": 1.5,
		"atas": Color(warna.darkened(0.7), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(14, 10)

## Kartu pilihan berikon besar: judul dan keterangan rata kiri.
## lebar dan tinggi menentukan letak isi; dipakai di formulir dan profil.
func _kartu_pilihan(teks: String, sub: String, ikon: String, warna: Color,
		lebar: float, tinggi: float, tekan: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("pilihan")
	b.tooltip_text = teks
	b.custom_minimum_size = Vector2(lebar, tinggi)
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var g = _gaya_kartu(warna)
		if k in ["pressed", "hover"]:
			g.atas = g.atas.lightened(0.16)
			g.bawah = g.bawah.lightened(0.16)
		if k == "disabled":
			g.tepi = Color(UI.GARIS, 0.4)
			g.atas = Color(0.05, 0.08, 0.12, 0.9)
		b.add_theme_stylebox_override(k, g)
	var ukuran_ikon := minf(72.0 if tinggi > 140.0 else 56.0, tinggi - 24.0)
	var ling := _lingkaran(warna, ikon, ukuran_ikon)
	ling.position = Vector2(16, (tinggi - ukuran_ikon) * 0.5)
	b.add_child(ling)
	var tx := 16.0 + ukuran_ikon + 14.0
	var judul := tulisan(teks, 23 if tinggi > 140.0 else 21, UI.KAIN, true)
	judul.mouse_filter = Control.MOUSE_FILTER_IGNORE
	judul.position = Vector2(tx, tinggi * 0.5 - (30.0 if sub != "" else 15.0))
	judul.size = Vector2(lebar - tx - 14, 30)
	judul.clip_text = true
	pas(judul, lebar - tx - 14)
	b.add_child(judul)
	if sub != "":
		var s := tulisan(sub, 16, UI.SAMAR)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.position = Vector2(tx, tinggi * 0.5 + 2.0)
		s.size = Vector2(lebar - tx - 14, 22)
		s.clip_text = true
		pas(s, lebar - tx - 14)
		b.add_child(s)
	b.pressed.connect(func() -> void: Suara.main("klik", 0.5))
	b.pressed.connect(tekan)
	_tombol.append(b)
	return b

## Strip pesan berwarna: merah untuk galat, hijau untuk kabar baik.
func _strip_pesan(v: VBoxContainer) -> void:
	_pesan_panel = PanelContainer.new()
	var galat := bool(app._akun.get("galat", false))
	_pesan_panel.add_theme_stylebox_override("panel", _gaya_strip(
		Color("ff8a70") if galat else UI.DAUN))
	var b := baris(10)
	_pesan_panel.add_child(b)
	b.add_child(_lingkaran(Color("ff8a70") if galat else UI.DAUN,
		"lapor" if galat else "cek", 38.0))
	_pesan_label = paragraf(String(app._akun.get("pesan", "")), 17,
		Color("ffb59f") if galat else Color("a7f0c9"))
	_pesan_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(_pesan_label)
	_pesan_panel.visible = String(app._akun.get("pesan", "")) != ""
	v.add_child(_pesan_panel)

# ------------------------------------------------------------------ bahan formulir
## Dua kolom: kartu keterangan langkah dan privasi di kiri,
## panel isian di kanan. Tinggi panel mengikuti isi di _rapikan.
func _panel_form(judul: String, ikon: String, warna: Color, keterangan: String) -> VBoxContainer:
	var kiri_lebar := 336.0
	_form_lebar = minf(648.0, w - TEPI * 2.0 - kiri_lebar - 16.0)
	var x0 := (w - kiri_lebar - 16.0 - _form_lebar) * 0.5
	_kiri_node = kolom(14)
	_kiri_node.position = Vector2(x0, 104)
	_kiri_node.size = Vector2(kiri_lebar, 400)
	add_child(_kiri_node)
	# Kartu langkah: ikon besar, judul, keterangan rata kiri.
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", _gaya_kartu(warna, true).isian(20, 18))
	var hv := kolom(10)
	hero.add_child(hv)
	hv.add_child(_lingkaran(warna, ikon, 76.0))
	hv.add_child(tulisan(judul.to_upper(), 32, UI.KAIN, true))
	hv.add_child(paragraf(keterangan, 17, UI.SAMAR))
	_kiri_node.add_child(hero)
	# Kartu privasi mengisi sisa kolom kiri, bukan strip di panel isian.
	var privasi := PanelContainer.new()
	privasi.add_theme_stylebox_override("panel", _gaya_kartu(UI.DAUN).isian(18, 14))
	var pv := kolom(8)
	privasi.add_child(pv)
	var pb := baris(10)
	pb.add_child(_lingkaran(UI.DAUN, "mata_tutup", 42.0))
	var pt := tulisan("AMAN UNTUK PEMAIN", 18, UI.KAIN, true)
	pt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.add_child(pt)
	pv.add_child(pb)
	pv.add_child(paragraf("Username bebas, boleh nama sendiri. Email asli hanya untuk verifikasi dan lupa PIN, tidak tampil ke pemain lain. Save lokal Mode Offline diunggah sesudah kamu daftar dan verifikasi.", 15, UI.SAMAR))
	_kiri_node.add_child(privasi)
	# Kartu save berpindah perangkat mengisi sisa kolom kiri.
	var pindah := PanelContainer.new()
	pindah.add_theme_stylebox_override("panel", _gaya_kartu(UI.LANGIT).isian(18, 14))
	var dv := kolom(8)
	pindah.add_child(dv)
	var db := baris(10)
	db.add_child(_lingkaran(UI.LANGIT, "simpan", 42.0))
	var dt := tulisan("SAVE IKUT BERPINDAH", 18, UI.KAIN, true)
	dt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	db.add_child(dt)
	dv.add_child(db)
	dv.add_child(paragraf("Save di server bisa dibuka lagi di HP atau PC lain sesudah masuk akun yang sama.", 15, UI.SAMAR))
	_kiri_node.add_child(pindah)
	# Panel isian kanan.
	_panel_node = PanelContainer.new()
	_panel_node.add_theme_stylebox_override("panel", Kaca.buat({
		"sudut": [16.0, 16.0, 16.0, 16.0], "tepi": Color(warna, 0.5)}).isian(22, 18))
	_panel_node.position = Vector2(x0 + kiri_lebar + 16.0, 104)
	_panel_node.size = Vector2(_form_lebar, 400)
	add_child(_panel_node)
	var v := kolom(11)
	_panel_node.add_child(v)
	_form_v = v
	_banner_panel = null
	if Online.server_belum_aktif() or not Online.sudah_masuk():
		_banner(v, "Server belum aktif. Mode Offline tetap bisa dimainkan." if Online.server_belum_aktif()
			else "Mode Online butuh internet untuk masuk atau daftar. Periksa koneksimu, atau main Mode Offline dulu, save di HP ini tetap aman.", true)
		_segar_banner()
	_strip_pesan(v)
	return v

func _banner(v: VBoxContainer, teks: String, ada_coba: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _gaya_strip(UI.EMAS))
	var b := baris(10)
	p.add_child(b)
	b.add_child(_lingkaran(UI.EMAS, "wifi", 38.0))
	_banner_label = paragraf(teks, 16, Color("ffe1a1"))
	_banner_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(_banner_label)
	_banner_coba = null
	if ada_coba:
		_banner_coba = UI.button("Coba lagi", UI.KUNYIT, Vector2(140, 48), 18)
		_banner_coba.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_banner_coba.pressed.connect(func() -> void: _cek_jaringan())
		b.add_child(_banner_coba)
	_banner_panel = p
	v.add_child(p)

## Tinggi panel isian mengikuti isinya dan ditaruh di tengah area,
## kolom kiri disamakan tingginya. Isi yang melebihi area digulung.
func _rapikan() -> void:
	if _panel_node == null or not is_instance_valid(_panel_node):
		return
	var atas := 100.0
	var area := h - 36.0 - atas
	# Panel isian setinggi isinya saja, kolom kiri setinggi kartunya;
	# keduanya ditaruh di tengah area supaya tidak ada panel kosong.
	var perlu_form := _form_v.get_combined_minimum_size().y + 36.0
	var tinggi := clampf(perlu_form, 300.0, area)
	if perlu_form > area and _form_v.get_parent() == _panel_node:
		var gulung := ScrollContainer.new()
		gulung.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_panel_node.remove_child(_form_v)
		_panel_node.add_child(gulung)
		_form_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gulung.add_child(_form_v)
	_form_v.alignment = BoxContainer.ALIGNMENT_CENTER if tinggi > perlu_form + 8.0 \
		else BoxContainer.ALIGNMENT_BEGIN
	_panel_node.position.y = atas + (area - tinggi) * 0.5
	_panel_node.size.y = tinggi
	if _kiri_node != null and is_instance_valid(_kiri_node):
		var tinggi_kiri := minf(_kiri_node.get_combined_minimum_size().y, area)
		_kiri_node.position.y = atas + (area - tinggi_kiri) * 0.5
		_kiri_node.size.y = tinggi_kiri

func _isian(v: VBoxContainer, nama: String, label: String, nilai: String, maks: int,
		rahasia := false, papan := LineEdit.KEYBOARD_TYPE_DEFAULT, petunjuk_teks := "") -> LineEdit:
	var l := tulisan(label.to_upper(), 15, UI.SAMAR, true)
	v.add_child(l)
	var baris_ := baris(8)
	var e := LineEdit.new()
	e.text = nilai
	e.max_length = maks
	e.secret = rahasia
	e.virtual_keyboard_type = papan
	e.placeholder_text = petunjuk_teks
	e.custom_minimum_size = Vector2(0, 56)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.isian(e, 22)
	baris_.add_child(e)
	if rahasia:
		var lihat := UI.button("Lihat", Color.WHITE, Vector2(104, 56), 18)
		lihat.pressed.connect(func() -> void:
			e.secret = not e.secret
			lihat.text = "Sembunyi" if not e.secret else "Lihat")
		baris_.add_child(lihat)
	v.add_child(baris_)
	_f[nama] = e
	# Enter di papan ketik HP atau PC mengirim formulir, sama seperti
	# menekan tombol utamanya; dulu tidak terjadi apa apa.
	e.text_submitted.connect(func(_t: String) -> void:
		if _kirim.is_valid() and not bool(app._akun.get("sibuk", false)):
			_kirim.call())
	if nama in ["username", "email"]:
		e.text_changed.connect(func(t: String) -> void: app._akun[nama] = t.strip_edges())
	return e

func _utama_form(v: VBoxContainer, teks: String, tekan: Callable) -> Button:
	_kirim = tekan
	var b := tombol_utama(teks, "", func() -> void:
		if not bool(app._akun.get("sibuk", false)):
			tekan.call(), 66.0)
	b.disabled = Online.server_belum_aktif()
	v.add_child(b)
	_tombol.append(b)
	return b

func _lebar_isi() -> float:
	return _form_lebar - 44.0

func _kecil(v: VBoxContainer, teks: String, tekan: Callable, warna := UI.LANGIT,
		sub := "", ikon := "") -> Button:
	var b := _kartu_pilihan(teks, sub, ikon if ikon != "" else UI.ikon_untuk(teks),
		warna, _lebar_isi(), 68.0, tekan)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(b)
	return b

func _dua(v: VBoxContainer, a_teks: String, a_tekan: Callable, b_teks: String, b_tekan: Callable,
		a_warna := UI.DAUN, b_warna := UI.EMAS, a_sub := "", b_sub := "") -> void:
	var baris_ := baris(10)
	var lebar := (_lebar_isi() - 10.0) * 0.5
	for it in [[a_teks, a_tekan, a_warna, a_sub], [b_teks, b_tekan, b_warna, b_sub]]:
		var b := _kartu_pilihan(it[0], it[3], UI.ikon_untuk(it[0]), it[2], lebar, 68.0, it[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		baris_.add_child(b)
	v.add_child(baris_)

func _nilai(nama: String) -> String:
	return (_f[nama] as LineEdit).text.strip_edges() if _f.has(nama) else ""

# ------------------------------------------------------------------ formulir per langkah
func _formulir() -> void:
	match String(app._akun["langkah"]):
		"daftar": _daftar()
		"verifikasi": _verifikasi()
		"lupa": _lupa()
		"reset": _reset()
		"profil": _profil()
		"ganti_pin": _ganti_pin()
		"ganti_username": _ganti_username()
		"hapus": _hapus()
		_: _masuk()

func _masuk() -> void:
	var v := _panel_form("Masuk", "akun", UI.KUNYIT,
		"Masuk untuk chat, teman, Seru-seruan, dan Ranked. Save timmu ikut tersimpan di server.")
	_isian(v, "username", "Username", String(app._akun.get("username", "")), 24, false,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "contoh: Ihsan Bilhaq")
	_isian(v, "pin", "PIN atau kata sandi", "", 64, true)
	_utama_form(v, "Masuk", _kirim_masuk)
	_dua(v, "Daftar akun baru", func() -> void: _ke("daftar"),
		"Lupa PIN", func() -> void: _ke("lupa"),
		UI.DAUN, UI.EMAS, "Belum punya akun", "Kode ke emailmu")
	_kecil(v, "Saya punya kode verifikasi", func() -> void: _ke("verifikasi"),
		UI.LANGIT, "Kode enam digit dari email", "surat")

func _kirim_masuk() -> void:
	var u := _nilai("username").strip_edges()
	if not Online.username_sah(u):
		_pesan(Online.pesan_galat("username_tidak_sah"))
		return
	if _nilai("pin") == "":
		_pesan("Isi PIN dulu.")
		return
	_sibuk(true)
	_pesan("Menghubungi server...", false)
	var r := await Online.masuk(u, _nilai("pin"))
	if not is_instance_valid(self):
		return
	_sibuk(false)
	if r["ok"]:
		_sesudah_masuk("")
	elif String(r["error"]) == "email_belum_terverifikasi":
		_ke("verifikasi", Online.pesan_galat("email_belum_terverifikasi"), true)
	else:
		_galat(r)

func _daftar() -> void:
	var v := _panel_form("Daftar akun", "tambah", UI.DAUN,
		"Username bebas, yang penting email asli yang bisa kamu buka. Kode verifikasi dikirim ke email itu.")
	_isian(v, "username", "Username, boleh nama sendiri", String(app._akun.get("username", "")), 24, false,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "bebas, contoh: Ihsan Bilhaq")
	_isian(v, "email", "Email yang bisa kamu buka", String(app._akun.get("email", "")), 254, false,
		LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS, "contoh: kamu@contoh.id")
	_isian(v, "pin", "PIN 6 sampai 12 digit", "", 64, true,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "jangan tanggal lahir, jangan urutan lurus")
	_utama_form(v, "Daftar", _kirim_daftar)
	_kecil(v, "Kebijakan privasi", func() -> void: OS.shell_open(Online.WEB + "/privasi/"),
		UI.LANGIT, "Dengan mendaftar kamu setuju. Di bawah 13 tahun, minta izin orang tua dulu.", "perisai")
	_kecil(v, "Sudah punya akun? Masuk", func() -> void: _ke("masuk"),
		UI.KUNYIT, "Kembali ke layar masuk", "akun")

func _kirim_daftar() -> void:
	var u := _nilai("username").strip_edges()
	var email := _nilai("email").to_lower()
	if not Online.username_sah(u):
		_pesan(Online.pesan_galat("username_tidak_sah"))
		return
	if not Online.email_sah(email):
		_pesan(Online.pesan_galat("email_tidak_sah"))
		return
	if not Online.pin_sah(_nilai("pin")):
		_pesan(Online.pesan_galat("pin_tidak_sah"))
		return
	_sibuk(true)
	_pesan("Menghubungi server...", false)
	var r := await Online.daftar(u, email, _nilai("pin"))
	if not is_instance_valid(self):
		return
	_sibuk(false)
	if r["ok"]:
		app._akun["baru_daftar"] = true
		if bool(r["data"].get("mailSent", false)):
			_ke("verifikasi", "Akun dibuat. Kode enam digit dikirim ke emailmu, berlaku 15 menit. Periksa kotak masuk dan spam.", false)
		else:
			_ke("verifikasi", "Akun dibuat, tetapi surat kode belum terkirim dari server. Coba tombol Kirim ulang kode sebentar lagi.", true)
	else:
		_galat(r)

func _verifikasi() -> void:
	var v := _panel_form("Verifikasi email", "surat", UI.LANGIT,
		"Masukkan kode enam digit dari emailmu. Kode berlaku 15 menit dan hanya bisa dipakai sekali.")
	_isian(v, "username", "Username", String(app._akun.get("username", "")), 24)
	_isian(v, "kode", "Kode dari email", "", 6, false, LineEdit.KEYBOARD_TYPE_NUMBER, "123456")
	_utama_form(v, "Verifikasi", _kirim_verifikasi)
	_dua(v, "Kirim ulang kode", _kirim_ulang, "Kembali masuk", func() -> void: _ke("masuk"),
		UI.EMAS, UI.KUNYIT, "Kode baru ke email", "Sudah terverifikasi")

func _kirim_verifikasi() -> void:
	var u := _nilai("username").strip_edges()
	var kode := _nilai("kode")
	if not Online.username_sah(u):
		_pesan(Online.pesan_galat("username_tidak_sah"))
		return
	if kode.length() != 6 or not kode.is_valid_int():
		_pesan("Kode harus enam digit angka dari emailmu.")
		return
	_sibuk(true)
	_pesan("Menghubungi server...", false)
	var r := await Online.verifikasi(u, kode)
	if not is_instance_valid(self):
		return
	_sibuk(false)
	if r["ok"]:
		_sesudah_masuk("", bool(app._akun.get("baru_daftar", false)))
	else:
		_galat(r)

func _kirim_ulang() -> void:
	var u := _nilai("username").strip_edges()
	if not Online.username_sah(u):
		_pesan(Online.pesan_galat("username_tidak_sah"))
		return
	_sibuk(true)
	var r := await Online.kirim_ulang(u)
	if not is_instance_valid(self):
		return
	_sibuk(false)
	if r["ok"]:
		_pesan("Bila username itu terdaftar dan belum terverifikasi, kode baru dikirim ke emailnya. Tunggu semenit sebelum minta lagi.", false)
	else:
		_galat(r)

func _lupa() -> void:
	var v := _panel_form("Lupa PIN", "kunci", UI.EMAS,
		"Kode atur ulang dikirim ke email yang terdaftar di akunmu.")
	_isian(v, "email", "Email akunmu", String(app._akun.get("email", "")), 254, false,
		LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_utama_form(v, "Kirim kode", _kirim_lupa)
	_kecil(v, "Ingat PIN? Masuk", func() -> void: _ke("masuk"),
		UI.KUNYIT, "Kembali ke layar masuk", "akun")

func _kirim_lupa() -> void:
	var email := _nilai("email").to_lower()
	if not Online.email_sah(email):
		_pesan(Online.pesan_galat("email_tidak_sah"))
		return
	_sibuk(true)
	_pesan("Menghubungi server...", false)
	var r := await Online.lupa(email)
	if not is_instance_valid(self):
		return
	_sibuk(false)
	if r["ok"]:
		_ke("reset", "Bila email itu terdaftar, kode enam digit dikirim ke sana. Kode berlaku 15 menit.", false)
	else:
		_galat(r)

func _reset() -> void:
	var v := _panel_form("Atur PIN baru", "kunci", UI.EMAS,
		"Masukkan kode dari email dan PIN barumu. Sesi perangkat lain dicabut sesudahnya.")
	_isian(v, "email", "Email akunmu", String(app._akun.get("email", "")), 254, false,
		LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_isian(v, "kode", "Kode dari email", "", 6, false, LineEdit.KEYBOARD_TYPE_NUMBER, "123456")
	_isian(v, "pin", "PIN baru 6 sampai 12 digit", "", 64, true)
	_utama_form(v, "Atur PIN baru", _kirim_reset)
	_kecil(v, "Kembali masuk", func() -> void: _ke("masuk"),
		UI.KUNYIT, "PIN lama masih ingat", "akun")

func _kirim_reset() -> void:
	var email := _nilai("email").to_lower()
	var kode := _nilai("kode")
	if not Online.email_sah(email):
		_pesan(Online.pesan_galat("email_tidak_sah"))
		return
	if kode.length() != 6 or not kode.is_valid_int():
		_pesan("Kode harus enam digit angka dari emailmu.")
		return
	if not Online.pin_sah(_nilai("pin")):
		_pesan(Online.pesan_galat("pin_tidak_sah"))
		return
	_sibuk(true)
	_pesan("Menghubungi server...", false)
	var r := await Online.reset(email, kode, _nilai("pin"))
	if not is_instance_valid(self):
		return
	_sibuk(false)
	if r["ok"]:
		_sesudah_masuk("PIN baru terpasang. Sesi perangkat lain sudah dicabut.")
	else:
		_galat(r)

func _sesudah_masuk(pesan: String, baru_daftar := false) -> void:
	app._akun["baru_daftar"] = false
	if baru_daftar and not Data.awal_selesai:
		# Akun baru yang belum punya tim: setup tim dan pemain dulu.
		# Save offline yang sudah selesai tidak ditimpa onboarding ulang.
		app.mode = "online"
		app._akun["pesan"] = ""
		app.show_screen("mulai")
		return
	app.mode = "online"
	app._akun["jaringan"] = "ada"
	if String(app._akun.get("kembali", "")) == "awal":
		app._akun["pesan"] = ""
		app.show_screen("beranda")
		if pesan != "":
			app.toast(pesan)
	elif String(app._akun.get("kembali", "")) == "mabar":
		app._mabar["tab"] = 1
		app._akun["pesan"] = ""
		app.show_screen("mabar")
		if pesan != "":
			app.toast(pesan)
	elif String(app._akun.get("kembali", "")) == "ranked":
		# Masuk dari gerbang Ranked pulang ke Ranked, bukan profil.
		app._akun["pesan"] = ""
		app.show_screen("ranked")
		if pesan != "":
			app.toast(pesan)
	else:
		_ke("profil", pesan, false)

# ------------------------------------------------------------------ profil
func _profil() -> void:
	_panel_node = null
	_kiri_node = null
	var r := Online.ringkasan(Data.isi_simpan())
	var lebar := w - TEPI * 2.0
	var y := 100.0
	# Kartu identitas: ikon akun besar, username, statistik tim,
	# status sinkron, dan tombol sinkron sebagai aksi utama.
	var kepala_h := 136.0
	var kepala_panel := Panel.new()  # isi manual, bukan container
	kepala_panel.add_theme_stylebox_override("panel", _gaya_kartu(UI.KUNYIT, true))
	taruh(kepala_panel, Vector2(TEPI, y), Vector2(lebar, kepala_h))
	var ling := _lingkaran(UI.KUNYIT, "akun", 92.0)
	ling.position = Vector2(24, (kepala_h - 92.0) * 0.5)
	kepala_panel.add_child(ling)
	var kind_saya := Online.ikon_platform(Online.platform_saya if Online.platform_saya != "" else Online.platform())
	var nama := tulisan(Online.username, 40, UI.KAIN, true)
	nama.position = Vector2(138, 18)
	nama.size = Vector2(420, 50)
	nama.clip_text = true
	kepala_panel.add_child(nama)
	var sub := tulisan("Tim %s" % String(r["tim"]), 18, UI.SAMAR)
	sub.position = Vector2(140, 66)
	sub.size = Vector2(420, 26)
	sub.clip_text = true
	kepala_panel.add_child(sub)
	if kind_saya != "":
		var pic := _lingkaran(UI.LANGIT, kind_saya, 38.0)
		pic.position = Vector2(140, kepala_h - 50)
		kepala_panel.add_child(pic)
		var plat_teks := tulisan("Main di " + Online.nama_platform(
			Online.platform_saya if Online.platform_saya != "" else Online.platform()), 17, UI.KAIN, true)
		plat_teks.position = Vector2(188, kepala_h - 42)
		kepala_panel.add_child(plat_teks)
	# Statistik ringkas sebagai kartu angka kecil.
	var stats := [["Level", str(int(r["level"])), UI.KUNYIT],
		["Koin", str(int(r["koin"])), UI.EMAS],
		["Bintang", str(int(r["bintang"])), Color("b478ff")]]
	var sx := TEPI + 470.0
	for i in stats.size():
		var s: Array = stats[i]
		var kartu := Panel.new()
		kartu.add_theme_stylebox_override("panel", _gaya_kartu(s[2]))
		taruh(kartu, Vector2(sx + i * 118.0, y + 22), Vector2(108, 92))
		var angka := tulisan(String(s[1]), 32, UI.KAIN, true)
		angka.position = Vector2(14, 12)
		kartu.add_child(angka)
		var lab := tulisan(String(s[0]).to_upper(), 15, s[2], true)
		lab.position = Vector2(15, 56)
		kartu.add_child(lab)
	# Status sinkron dan tombolnya di kanan kartu identitas.
	var sinkron_x := w - TEPI - 316.0
	_status_label = paragraf(_teks_status(), 15, UI.KUNYIT)
	_status_label.position = Vector2(sinkron_x - TEPI, 14)
	_status_label.size = Vector2(292, 100)
	kepala_panel.add_child(_status_label)
	# Auto save: tanpa tombol simpan manual, status kecil saja.
	y += kepala_h + 14.0
	# Strip pesan bila ada, grid menyusut mengikuti.
	if String(app._akun.get("pesan", "")) != "":
		var strip_v := kolom(0)
		strip_v.position = Vector2(TEPI, y)
		strip_v.size = Vector2(lebar, 54)
		add_child(strip_v)
		_strip_pesan(strip_v)
		y += 66.0
	else:
		_pesan_panel = null
		_pesan_label = null
	# Grid kartu pilihan empat kolom mengisi sisa layar.
	# Grid profil hanya urusan akun. Riwayat, Kotak hadiah, Pengumuman,
	# ruang kode, dan Chat global masing-masing punya satu pintu di
	# beranda (kelompok Online/Toko dan ikon Kabar), tidak diulang di sini.
	var pilihan := [
		["Statistik saya", "Laga, menang, gol online", "taktik", Color("b478ff"),
			func() -> void: app.buka_pusat(5, Online.username, "akun")],
		["Ganti PIN", "Perangkat lain dikeluarkan", "kunci", UI.EMAS,
			func() -> void: _ke("ganti_pin")],
		["Ganti username", "Sekali per 30 hari", "atur", Color("2ee6c8"),
			func() -> void: _ke("ganti_username")],
		["Unduh data akun", "Salinan dikirim ke email", "unduh", UI.LANGIT,
			_unduh_data],
		["Keluar", "Dari perangkat ini saja", "keluar", Color("ff8a70"),
			_tanya_keluar],
		["Keluar semua perangkat", "Semua HP dikeluarkan", "keluar", UI.CABAI,
			_tanya_keluar_semua],
		["Hapus akun", "Permanen, tidak bisa kembali", "sampah", Color("ff5f5f"),
			func() -> void: _ke("hapus")]]
	var kolom_n := 4
	var baris_n := int(ceil(float(pilihan.size()) / kolom_n))
	var kartu_w := (lebar - 12.0 * (kolom_n - 1)) / kolom_n
	var kartu_h := (h - 40.0 - y - 12.0 * (baris_n - 1)) / baris_n
	var kartu := []
	for i in pilihan.size():
		var it: Array = pilihan[i]
		var b := _kartu_pilihan(it[0], it[1], it[2], it[3], kartu_w, kartu_h, it[4])
		taruh(b, Vector2(TEPI + (i % kolom_n) * (kartu_w + 12.0),
			y + int(i / kolom_n) * (kartu_h + 12.0)), Vector2(kartu_w, kartu_h))
		kartu.append(b)
	UI.masuk(kartu, Vector2(0, 22))

## Keluar akun kembali ke pilihan Mode Offline atau Mode Online.
func _ke_awal(pesan: String) -> void:
	app.mode = ""
	app._akun["langkah"] = "masuk"
	app._akun["jaringan"] = ""
	app._akun["pesan"] = ""
	app._akun["sibuk"] = false
	app.show_screen("awal")
	app.toast(pesan)

func _tanya_keluar() -> void:
	# Keluar biasa langsung, tanpa modal konfirmasi mengganggu.
	_sibuk(true)
	var r := await Online.keluar()
	if is_instance_valid(self):
		_ke_awal("Sudah keluar dari perangkat ini." if r["ok"]
			else "Sudah keluar dari perangkat ini. Server tidak terjangkau, jadi sesi di server berakhir sendiri nanti.")

func _tanya_keluar_semua() -> void:
	tanya("Keluar semua perangkat?", "Semua HP yang masuk akun ini akan dikeluarkan, termasuk HP ini.", "Keluar semua",
		func() -> void:
			_sibuk(true)
			var r := await Online.keluar_semua()
			if is_instance_valid(self):
				if r["ok"]:
					_ke_awal("Semua perangkat sudah dikeluarkan.")
				else:
					_sibuk(false)
					_galat(r))

func _ganti_pin() -> void:
	var v := _panel_form("Ganti PIN", "kunci", UI.EMAS,
		"Sesudah PIN diganti, perangkat lain yang masuk akun ini dikeluarkan.")
	_isian(v, "pin_lama", "PIN lama", "", 64, true)
	_isian(v, "pin", "PIN baru 6 sampai 12 digit", "", 64, true)
	_utama_form(v, "Ganti PIN", _kirim_ganti_pin)
	_kecil(v, "Batal", func() -> void: _ke("profil"),
		UI.LANGIT, "Kembali ke profil", "kembali")

func _kirim_ganti_pin() -> void:
	if not Online.pin_sah(_nilai("pin")):
		_pesan(Online.pesan_galat("pin_tidak_sah"))
		return
	_sibuk(true)
	_pesan("Menghubungi server...", false)
	var r := await Online.ganti_pin(_nilai("pin_lama"), _nilai("pin"))
	if not is_instance_valid(self):
		return
	_sibuk(false)
	if r["ok"]:
		_ke("profil", "PIN diganti. Perangkat lain sudah dikeluarkan.", false)
	else:
		_galat(r)

func _hapus() -> void:
	var v := _panel_form("Hapus akun", "sampah", Color("ff5f5f"),
		"Akun, email, sesi, dan save akun ini di server dan di HP ini dihapus permanen dan tidak bisa dikembalikan. Save Mode Offline di HP ini tetap ada.")
	_isian(v, "pin", "PIN untuk konfirmasi", "", 64, true)
	_utama_form(v, "Hapus akun saya", _tanya_hapus)
	_kecil(v, "Batal", func() -> void: _ke("profil"),
		UI.DAUN, "Akun tetap aman", "kembali")

func _tanya_hapus() -> void:
	if _nilai("pin") == "":
		_pesan("Isi PIN dulu untuk konfirmasi.")
		return
	var pin := _nilai("pin")
	tanya("Hapus akun permanen?", "Save di server ikut terhapus. Ini tidak bisa dibatalkan.", "Hapus permanen",
		func() -> void:
			_sibuk(true)
			var r := await Online.hapus_akun(pin)
			if is_instance_valid(self):
				if r["ok"]:
					_ke_awal("Akun sudah dihapus. Save Mode Offline di HP ini tetap ada.")
				else:
					_sibuk(false)
					_galat(r))


func _unduh_data() -> void:
	if bool(app._akun.get("sibuk", false)):
		return
	_sibuk(true)
	_pesan("Mengirim salinan data ke email terdaftar...", false)
	var r := await Online.unduh_data_akun()
	if is_instance_valid(self):
		_sibuk(false)
		_pesan("Salinan data akun terkirim ke email terdaftar." if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))), not bool(r.get("ok", false)))

func _ganti_username() -> void:
	var v := _panel_form("Ganti username", "atur", Color("2ee6c8"),
		"Sekali per 30 hari. Username lama dicadangkan untukmu selama 30 hari, tidak bisa dipakai orang lain. Kata kasar ditolak.")
	_isian(v, "username_baru", "Username baru, boleh nama sendiri", "", 24, false,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "bebas, contoh: Ihsan Bilhaq")
	_utama_form(v, "Ganti username", _kirim_ganti_username)
	_kecil(v, "Batal", func() -> void: _ke("profil"),
		UI.LANGIT, "Kembali ke profil", "kembali")

func _kirim_ganti_username() -> void:
	var baru := _nilai("username_baru").strip_edges()
	if not Online.username_sah(baru):
		_pesan(Online.pesan_galat("username_tidak_sah"))
		return
	_sibuk(true)
	_pesan("Menghubungi server...", false)
	var r := await Online.ganti_username(baru)
	if is_instance_valid(self):
		_sibuk(false)
		if bool(r.get("ok", false)):
			_ke("profil", "Username diganti jadi " + Online.username, false)
		else:
			_pesan(Online.pesan_galat(String(r.get("error", ""))))
