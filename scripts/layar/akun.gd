extends "res://scripts/layar/dasar.gd"
## Layar akun online: daftar, verifikasi email, masuk, lupa PIN, profil,
## ganti PIN, keluar, dan hapus akun. Keadaannya di app._akun, jaringannya
## di online.gd. PIN selalu disamarkan dan tidak disimpan di app._akun.

var _f := {}            # nama -> LineEdit yang sedang tampil
var _tombol := []       # tombol yang dimatikan selama menunggu server
var _pesan_label: Label
var _status_label: Label

func isi() -> void:
	var a: Dictionary = app._akun
	if Online.sudah_masuk() and a["langkah"] in ["masuk", "daftar", "verifikasi", "lupa", "reset"]:
		a["langkah"] = "profil"
	kepala("Akun online", _subjudul(), null, String(a.get("kembali", "awal")))
	_formulir()
	_catatan()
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
		_pesan_label.add_theme_color_override("font_color", Color("ff8a70") if galat else UI.DAUN)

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
		if is_instance_valid(self):
			ulang()
		return
	var jawab: Array = await req.request_completed
	req.queue_free()
	if not is_instance_valid(self):
		return
	app._akun["jaringan"] = "ada" if int(jawab[0]) == HTTPRequest.RESULT_SUCCESS \
		and int(jawab[1]) >= 200 and int(jawab[1]) < 300 else "tidak"
	ulang()

func _galat(r: Dictionary) -> void:
	if String(r["error"]) == "jaringan":
		app._akun["jaringan"] = "tidak"
		ulang()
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
	var nama := {"belum_masuk": "Belum masuk", "server_belum_aktif": "Server belum aktif",
		"memeriksa": "Memeriksa save server", "tersinkron": "Tersinkron",
		"menunggu": "Menunggu disimpan", "mengunggah": "Menyimpan ke server",
		"bentrok": "Save bentrok, perlu pilihanmu", "gagal": "Gagal terhubung",
		"ditolak": "Save ditolak server"}
	var t: String = nama.get(Online.keadaan_save, Online.keadaan_save)
	if Online.pesan_save != "":
		t += "\n" + Online.pesan_save
	return t

# ------------------------------------------------------------------ bahan formulir
var _form_v: VBoxContainer

func _panel_form(judul: String) -> VBoxContainer:
	var lebar := minf(720.0, w - TEPI * 2.0)
	var v := panel(Rect2((w - lebar) * 0.5, 108, lebar, h - 148), judul, {}, 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_form_v = v
	if Online.server_belum_aktif():
		var b := paragraf("Server belum aktif. Mode Offline tetap bisa dimainkan.", 17, Color("ffc545"))
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
	elif not Online.sudah_masuk() and String(app._akun.get("jaringan", "")) == "tidak":
		var b := paragraf("Mode Online butuh internet untuk masuk atau daftar. Periksa koneksimu, atau main Mode Offline dulu, save di HP ini tetap aman.", 17, Color("ffc545"))
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
		var coba := UI.button("Coba lagi", UI.KUNYIT, Vector2(240, 52), 19)
		coba.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coba.pressed.connect(func() -> void: _cek_jaringan())
		v.add_child(coba)
	if String(app._akun.get("pesan", "")) != "":
		_pesan_label = paragraf(String(app._akun["pesan"]), 18,
			Color("ff8a70") if bool(app._akun.get("galat", false)) else UI.DAUN)
		v.add_child(_pesan_label)
	return v

func _isian(v: VBoxContainer, nama: String, label: String, nilai: String, maks: int,
		rahasia := false, papan := LineEdit.KEYBOARD_TYPE_DEFAULT, petunjuk_teks := "") -> LineEdit:
	v.add_child(tulisan(label, 18, UI.SAMAR))
	var baris_ := baris(8)
	var e := LineEdit.new()
	e.text = nilai
	e.max_length = maks
	e.secret = rahasia
	e.virtual_keyboard_type = papan
	e.placeholder_text = petunjuk_teks
	e.custom_minimum_size = Vector2(0, 52)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.isian(e, 22)
	baris_.add_child(e)
	if rahasia:
		var lihat := UI.button("Lihat", Color.WHITE, Vector2(104, 52), 18)
		lihat.pressed.connect(func() -> void:
			e.secret = not e.secret
			lihat.text = "Sembunyi" if not e.secret else "Lihat")
		baris_.add_child(lihat)
	v.add_child(baris_)
	_f[nama] = e
	if nama in ["username", "email"]:
		e.text_changed.connect(func(t: String) -> void: app._akun[nama] = t.strip_edges())
	return e

func _utama_form(v: VBoxContainer, teks: String, tekan: Callable) -> Button:
	var b := tombol_utama(teks, "", tekan, 64.0)
	b.disabled = Online.server_belum_aktif()
	v.add_child(b)
	_tombol.append(b)
	return b

func _kecil(v: VBoxContainer, teks: String, tekan: Callable, warna := Color.WHITE) -> Button:
	var b := UI.button(teks, warna, Vector2(0, 52), 19)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(tekan)
	v.add_child(b)
	_tombol.append(b)
	return b

func _dua(v: VBoxContainer, a_teks: String, a_tekan: Callable, b_teks: String, b_tekan: Callable) -> void:
	var baris_ := baris(10)
	for it in [[a_teks, a_tekan], [b_teks, b_tekan]]:
		var b := UI.button(it[0], Color.WHITE, Vector2(0, 52), 19)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(it[1])
		baris_.add_child(b)
		_tombol.append(b)
	v.add_child(baris_)

func _nilai(nama: String) -> String:
	return (_f[nama] as LineEdit).text.strip_edges() if _f.has(nama) else ""

func _catatan() -> void:
	if _form_v == null:
		return
	_form_v.add_child(garis())
	var t := paragraf("Username jangan nama asli. Email hanya untuk verifikasi dan lupa PIN, tidak tampil ke pemain lain. Save lokal Mode Offline diunggah sesudah kamu daftar dan verifikasi.", 16, UI.SAMAR)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_form_v.add_child(t)

# -+ formulir per langkah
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
	var v := _panel_form("Masuk")
	_isian(v, "username", "Username", String(app._akun.get("username", "")), 20, false,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "contoh: pemain_a")
	_isian(v, "pin", "PIN atau kata sandi", "", 64, true)
	_utama_form(v, "Masuk", _kirim_masuk)
	_dua(v, "Daftar akun baru", func() -> void: _ke("daftar"),
		"Lupa PIN", func() -> void: _ke("lupa"))
	v.add_child(paragraf("Belum terverifikasi? Masukkan kode dari email lewat tombol di bawah.", 17, UI.SAMAR))
	_kecil(v, "Saya punya kode verifikasi", func() -> void: _ke("verifikasi"))

func _kirim_masuk() -> void:
	var u := _nilai("username").to_lower()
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
		_sesudah_masuk("Selamat datang, %s. Save server sedang diperiksa." % Online.username)
	elif String(r["error"]) == "email_belum_terverifikasi":
		_ke("verifikasi", Online.pesan_galat("email_belum_terverifikasi"), true)
	else:
		_galat(r)

func _daftar() -> void:
	var v := _panel_form("Daftar akun")
	_isian(v, "username", "Username (jangan nama asli)", String(app._akun.get("username", "")), 20, false,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "3 sampai 20 huruf kecil, angka, garis bawah")
	_isian(v, "email", "Email yang bisa kamu buka", String(app._akun.get("email", "")), 254, false,
		LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS, "contoh: kamu@contoh.id")
	_isian(v, "pin", "PIN 6 sampai 12 digit", "", 64, true,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "jangan tanggal lahir, jangan urutan lurus")
	_utama_form(v, "Daftar", _kirim_daftar)
	_kecil(v, "Sudah punya akun? Masuk", func() -> void: _ke("masuk"))

func _kirim_daftar() -> void:
	var u := _nilai("username").to_lower()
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
		if bool(r["data"].get("mailSent", false)):
			_ke("verifikasi", "Akun dibuat. Kode enam digit dikirim ke emailmu, berlaku 15 menit. Periksa kotak masuk dan spam.", false)
		else:
			_ke("verifikasi", "Akun dibuat, tetapi surat kode belum terkirim dari server. Coba tombol Kirim ulang kode sebentar lagi.", true)
	else:
		_galat(r)

func _verifikasi() -> void:
	var v := _panel_form("Verifikasi email")
	v.add_child(paragraf("Masukkan kode enam digit dari emailmu. Kode berlaku 15 menit dan hanya bisa dipakai sekali.", 18, UI.SAMAR))
	_isian(v, "username", "Username", String(app._akun.get("username", "")), 20)
	_isian(v, "kode", "Kode dari email", "", 6, false, LineEdit.KEYBOARD_TYPE_NUMBER, "123456")
	_utama_form(v, "Verifikasi", _kirim_verifikasi)
	_dua(v, "Kirim ulang kode", _kirim_ulang, "Kembali masuk", func() -> void: _ke("masuk"))

func _kirim_verifikasi() -> void:
	var u := _nilai("username").to_lower()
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
		_sesudah_masuk("Email terverifikasi. Selamat datang, %s." % Online.username)
	else:
		_galat(r)

func _kirim_ulang() -> void:
	var u := _nilai("username").to_lower()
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
	var v := _panel_form("Lupa PIN")
	v.add_child(paragraf("Kode atur ulang dikirim ke email yang terdaftar di akunmu.", 18, UI.SAMAR))
	_isian(v, "email", "Email akunmu", String(app._akun.get("email", "")), 254, false,
		LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_utama_form(v, "Kirim kode", _kirim_lupa)
	_kecil(v, "Ingat PIN? Masuk", func() -> void: _ke("masuk"))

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
	var v := _panel_form("Atur PIN baru")
	_isian(v, "email", "Email akunmu", String(app._akun.get("email", "")), 254, false,
		LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_isian(v, "kode", "Kode dari email", "", 6, false, LineEdit.KEYBOARD_TYPE_NUMBER, "123456")
	_isian(v, "pin", "PIN baru 6 sampai 12 digit", "", 64, true)
	_utama_form(v, "Atur PIN baru", _kirim_reset)
	_kecil(v, "Kembali masuk", func() -> void: _ke("masuk"))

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

func _sesudah_masuk(pesan: String) -> void:
	app.mode = "online"
	app._akun["jaringan"] = "ada"
	if String(app._akun.get("kembali", "")) == "awal":
		app._akun["pesan"] = ""
		app.show_screen("beranda")
		app.toast(pesan)
	elif String(app._akun.get("kembali", "")) == "mabar":
		app._mabar["tab"] = 1
		app._akun["pesan"] = ""
		app.show_screen("mabar")
		app.toast(pesan)
	else:
		_ke("profil", pesan, false)

func _profil() -> void:
	var v := _panel_form("Profil")
	var r := Online.ringkasan(Data.isi_simpan())
	var nama_baris := baris(8)
	nama_baris.alignment = BoxContainer.ALIGNMENT_CENTER
	var kind_saya := Online.ikon_platform(Online.platform_saya if Online.platform_saya != "" else Online.platform())
	if kind_saya != "":
		nama_baris.add_child(UI.icon(kind_saya, 34, UI.KAIN))
	nama_baris.add_child(tulisan(Online.username, 34, UI.KAIN, true))
	if kind_saya != "":
		nama_baris.add_child(tulisan("main di " + Online.nama_platform(Online.platform_saya if Online.platform_saya != "" else Online.platform()), 18, UI.SAMAR))
	v.add_child(nama_baris)
	v.add_child(paragraf("Tim %s, level %d, koin %d, bintang %d" % [r["tim"], r["level"], r["koin"], r["bintang"]], 19, UI.SAMAR))
	_status_label = paragraf(_teks_status(), 18, UI.KUNYIT)
	v.add_child(_status_label)
	if Online.keadaan_save == "bentrok":
		_utama_form(v, "Pilih save", func() -> void: app.tampil_bentrok())
	elif Online.keadaan_save == "gagal":
		_utama_form(v, "Coba sinkron lagi", func() -> void: Online.sinkron_awal())
	else:
		_utama_form(v, "Simpan ke server sekarang", func() -> void: Online.unggah_sekarang())
	_dua(v, "Ganti PIN", func() -> void: _ke("ganti_pin"),
		"Main ruang kode", func() -> void:
			app._mabar["tab"] = 1
			app.show_screen("mabar"))
	_dua(v, "Statistik saya", func() -> void: app.buka_pusat(5, Online.username),
		"Riwayat laga", func() -> void: app.buka_pusat(1))
	_dua(v, "Kotak hadiah", func() -> void: app.buka_pusat(2),
		"Pengumuman", func() -> void: app.buka_pusat(0))
	_dua(v, "Unduh data akun", _unduh_data,
		"Ganti username", func() -> void: _ke("ganti_username"))
	_kecil(v, "Chat global", func() -> void: Chat.buka())
	_dua(v, "Keluar", _tanya_keluar, "Keluar semua perangkat", _tanya_keluar_semua)
	_kecil(v, "Hapus akun", func() -> void: _ke("hapus"), Color("ff8a70"))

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
	tanya("Keluar dari akun?", "Save di HP ini tetap ada. Kamu bisa masuk lagi kapan pun.", "Keluar",
		func() -> void:
			_sibuk(true)
			var r := await Online.keluar()
			if is_instance_valid(self):
				_ke_awal("Sudah keluar dari perangkat ini." if r["ok"]
					else "Sudah keluar dari perangkat ini. Server tidak terjangkau, jadi sesi di server berakhir sendiri nanti."))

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
	var v := _panel_form("Ganti PIN")
	v.add_child(paragraf("Sesudah PIN diganti, perangkat lain yang masuk akun ini dikeluarkan.", 18, UI.SAMAR))
	_isian(v, "pin_lama", "PIN lama", "", 64, true)
	_isian(v, "pin", "PIN baru 6 sampai 12 digit", "", 64, true)
	_utama_form(v, "Ganti PIN", _kirim_ganti_pin)
	_kecil(v, "Batal", func() -> void: _ke("profil"))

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
	var v := _panel_form("Hapus akun")
	v.add_child(paragraf("Akun, email, sesi, dan save di server dihapus permanen dan tidak bisa dikembalikan. Save di HP ini tetap ada untuk Mode Offline.", 18, Color("ff8a70")))
	_isian(v, "pin", "PIN untuk konfirmasi", "", 64, true)
	_utama_form(v, "Hapus akun saya", _tanya_hapus)
	_kecil(v, "Batal", func() -> void: _ke("profil"))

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
					_ke_awal("Akun sudah dihapus. Save di HP ini tetap ada untuk Mode Offline.")
				else:
					_sibuk(false)
					_galat(r))


func _unduh_data() -> void:
	_pesan("Mengirim salinan data ke email terdaftar...", false)
	var r := await Online.unduh_data_akun()
	if is_instance_valid(self):
		_pesan("Salinan data akun terkirim ke email terdaftar." if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))), not bool(r.get("ok", false)))

func _ganti_username() -> void:
	var v := _panel_form("Ganti username")
	v.add_child(paragraf("Sekali per 30 hari. Username lama dicadangkan untukmu selama 30 hari, tidak bisa dipakai orang lain. Kata kasar ditolak.", 18, UI.SAMAR))
	_isian(v, "username_baru", "Username baru", "", 20, false,
		LineEdit.KEYBOARD_TYPE_DEFAULT, "3 sampai 20 huruf kecil, angka, garis bawah")
	_utama_form(v, "Ganti username", _kirim_ganti_username)
	_kecil(v, "Batal", func() -> void: _ke("profil"))

func _kirim_ganti_username() -> void:
	var baru := _nilai("username_baru").to_lower()
	if not Online.username_sah(baru):
		_pesan(Online.pesan_galat("username_tidak_sah"))
		return
	var r := await Online.ganti_username(baru)
	if is_instance_valid(self):
		if bool(r.get("ok", false)):
			_ke("profil", "Username diganti jadi " + Online.username, false)
		else:
			_pesan(Online.pesan_galat(String(r.get("error", ""))))
