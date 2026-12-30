extends Node
## Regresi audit menu duplikat 28 Des 2026: satu pintu masuk per fitur
## dan kartu mendarat di tab/mode yang dijanjikan tulisannya.
const App = preload("res://scripts/main.gd")
const Beranda = preload("res://scripts/layar/beranda.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _teks(n: Node, keluar: Array) -> void:
	if n is Label:
		keluar.append((n as Label).text)
	if n is Button:
		keluar.append((n as Button).text)
		if (n as Button).tooltip_text != "":
			keluar.append((n as Button).tooltip_text)
	for c in n.get_children():
		_teks(c, keluar)

func _semua(app) -> Array:
	var teks: Array = []
	_teks(app._screen, teks)
	return teks

func _tekan(app, judul: String) -> bool:
	for b in app._screen.find_children("*", "Button", true, false):
		if (b as Button).tooltip_text == judul or (b as Button).text == judul:
			(b as Button).pressed.emit()
			return true
	return false

func _ready() -> void:
	get_viewport().disable_3d = true
	var app = App.new()
	add_child(app)
	await get_tree().process_frame
	Data.awal_selesai = true
	app._pusat = {"contoh": true, "data": {}}
	Online.username = "pemain_uji"
	Online._token = "uji"
	Chat._foto = true

	# Beranda: ikon kanan atas hanya sistem plus Kabar.
	app.mode = "online"
	Beranda.kelompok = ""
	app.show_screen("beranda")
	await get_tree().process_frame
	var teks := _semua(app)
	for ada in ["Mode", "Akun", "Keluar", "Atur", "Kabar"]:
		_cek(teks.has(ada), "beranda kehilangan ikon " + ada)
	_cek(not teks.has("Teman"), "ikon Teman duplikat masih di beranda")
	_cek(not teks.has("Hadiah"), "ikon Hadiah duplikat masih di beranda")

	# Kelompok Online: pintu kanonis fitur online, tanpa Misi online
	# dan Pengumuman.
	Beranda.kelompok = "online"
	app.show_screen("beranda")
	await get_tree().process_frame
	teks = _semua(app)
	for ada in ["Seru-seruan", "Ranked", "Teman", "Komunitas",
			"Riwayat laga", "Turnamen online", "Event"]:
		_cek(teks.has(ada), "kelompok Online kehilangan " + ada)
	# Chat global sudah ada di bilah kaki layar, tidak diulang jadi kartu.
	for tidak in ["Misi online", "Pengumuman", "Kotak hadiah", "Chat global"]:
		_cek(not teks.has(tidak), "kelompok Online masih menduplikat " + tidak)

	# Kartu diam di tempatnya sesudah masuk: tidak menimpa bilah chat atau kartu lain.
	await get_tree().create_timer(1.2).timeout
	var kotak := []
	for b in app._screen.find_children("*", "Button", true, false):
		kotak.append([(b as Button).tooltip_text + (b as Button).text, (b as Button).get_global_rect()])
	_cek(Chat._bilah.is_visible_in_tree(), "bilah chat tidak tampil di kelompok Online")
	kotak.append(["bilah chat", Chat._bilah.get_global_rect()])
	for i in kotak.size():
		for j in i:
			_cek(not (kotak[i][1] as Rect2).grow(-1.0).intersects((kotak[j][1] as Rect2).grow(-1.0)),
				"%s menimpa %s" % [kotak[i][0], kotak[j][0]])

	# Kartu Ranked memuat tingkat, poin, dan sisa poin dari profil akun ini saja.
	app.ranked_milik()["profil"] = {"poin": 1075, "tingkat": "Kampung"}
	app.ranked_milik()["contoh"] = true
	app.show_screen("beranda")
	await get_tree().process_frame
	teks = _semua(app)
	for ada in ["Kampung", "1.075 poin", "125 poin lagi ke Kecamatan"]:
		_cek(teks.has(ada), "kartu Ranked kehilangan " + ada)
	Online.username = "pemain_lain"
	app.show_screen("beranda")
	await get_tree().process_frame
	_cek(not _semua(app).has("1.075 poin"), "poin akun lama masih tampil sesudah ganti akun")
	Online.username = "pemain_uji"

	# Bilah chat membuka tab global, bukan sisa tab Teman.
	Chat.mode = "teman"
	Chat._bilah.pressed.emit()
	_cek(Chat.mode == "global", "bilah chat mendarat di tab " + Chat.mode)
	Chat.tutup()

	# Seru-seruan mendarat di tab Online walau tab WiFi sisa kunjungan.
	app._mabar["tab"] = 0
	Beranda.kelompok = "online"
	app.show_screen("beranda")
	await get_tree().process_frame
	_cek(_tekan(app, "Seru-seruan"), "kartu Seru-seruan tidak ditemukan")
	await get_tree().process_frame
	_cek(app._last_screen == "mabar" and int(app._mabar["tab"]) == 1,
		"Seru-seruan mendarat di tab %s" % app._mabar["tab"])
	teks = _semua(app)
	# sejak 1.1.8 isinya dua kartu, satu lawan satu dan dua lawan dua
	for ada in ["1 LAWAN 1", "2 LAWAN 2", "Cari lawan", "Buat ruang"]:
		_cek(teks.has(ada), "layar Seru-seruan tidak menampilkan " + ada)
	_cek(not teks.has("Chat dan teman"), "tombol Chat dan teman duplikat masih ada")

	# Kelompok Toko: pintu kanonis Kotak hadiah dan Misi online.
	app.mode = "online"
	Beranda.kelompok = "toko"
	app.show_screen("beranda")
	await get_tree().process_frame
	teks = _semua(app)
	for ada in ["Jalur hadiah", "Kotak hadiah", "Perlengkapan",
			"Misi online", "Gacha"]:
		_cek(teks.has(ada), "kelompok Toko kehilangan " + ada)

	# Main bareng offline mendarat di tab WiFi walau tab Online sisa.
	app.mode = "offline"
	app._mabar["tab"] = 1
	Beranda.kelompok = "online"
	app.show_screen("beranda")
	await get_tree().process_frame
	teks = _semua(app)
	_cek(not teks.has("Pengumuman"), "Pengumuman duplikat di kelompok Online offline")
	_cek(_tekan(app, "Main bareng"), "kartu Main bareng tidak ditemukan")
	await get_tree().process_frame
	_cek(app._last_screen == "mabar" and int(app._mabar["tab"]) == 0,
		"Main bareng offline mendarat di tab %s" % app._mabar["tab"])

	# Akun: grid hanya urusan akun plus Statistik saya.
	app.mode = "online"
	app._akun["langkah"] = "profil"
	app._akun["kembali"] = "beranda"
	app.show_screen("akun")
	await get_tree().process_frame
	teks = _semua(app)
	for ada in ["Statistik saya", "Ganti PIN", "Ganti username",
			"Unduh data akun", "Keluar", "Hapus akun"]:
		_cek(teks.has(ada), "akun kehilangan " + ada)
	for tidak in ["Riwayat laga", "Kotak hadiah", "Pengumuman",
			"Main ruang kode", "Chat global"]:
		_cek(not teks.has(tidak), "akun masih menduplikat " + tidak)

	# Lupa PIN: kode bisa diminta lagi dari layar PIN baru, dan pesannya jujur.
	var Akun = App.LAYAR["akun"]
	_cek(Akun.pesan_kode({"ok": true}, "terkirim") == ["terkirim", false], "server lama: pesan kode berubah")
	_cek(Akun.pesan_kode({"ok": true, "surat": false}, "terkirim")[1], "surat mati masih mengaku terkirim")
	_cek("42 detik" in Akun.pesan_kode({"surat": true, "tunggu": 42}, "")[0]
		and "25 menit" in Akun.pesan_kode({"surat": true, "tunggu": 1500}, "")[0], "sisa tunggu kode tidak disebut")
	var token_uji := Online._token
	Online._token = ""
	app._akun.merge({"langkah": "reset", "email": "bukan-email", "pesan": ""}, true)
	app.show_screen("akun")
	await get_tree().process_frame
	_cek(_semua(app).has("Kirim ulang kode"), "layar PIN baru tanpa tombol kirim ulang")
	_tekan(app, "Kirim ulang kode")
	_cek(String(app._akun["langkah"]) == "reset" and String(app._akun["pesan"]) != "", "kirim ulang dengan email salah tidak ditegur")
	Online._token = token_uji
	app._akun["langkah"] = "profil"
	app.show_screen("akun")
	await get_tree().process_frame

	# Statistik dari Akun: tombol kembali pulang ke Akun.
	_cek(_tekan(app, "Statistik saya"), "kartu Statistik saya tidak ditemukan")
	await get_tree().process_frame
	_cek(app._last_screen == "pusat", "Statistik saya tidak membuka pusat")
	_cek(String(app._pusat.get("asal", "")) == "akun", "asal pusat bukan akun")

	# Masuk dari gerbang Ranked pulang ke Ranked, bukan profil.
	app._ranked["dimuat"] = true
	app._akun["langkah"] = "masuk"
	app._akun["kembali"] = "ranked"
	app.show_screen("akun")
	await get_tree().process_frame
	for c in app._screen.get_children():
		if c.has_method("_sesudah_masuk"):
			c._sesudah_masuk("")
	await get_tree().process_frame
	_cek(app._last_screen == "ranked",
		"sesudah masuk dari Ranked mendarat di " + app._last_screen)

	# Atur: tanpa strip jalan pintas duplikat.
	app.show_screen("atur")
	await get_tree().process_frame
	teks = _semua(app)
	_cek(not teks.has("Atur tombol"), "strip Atur tombol duplikat masih ada")
	_cek(not teks.has("Nama tim"), "strip Nama tim duplikat masih ada")

	# Misi harian toko: tanpa pintu Misi online duplikat.
	app.buka_tab("toko", 2)
	await get_tree().process_frame
	teks = _semua(app)
	_cek(not teks.has("Misi online dan kotak hadiah"),
		"pintu Misi online duplikat di toko masih ada")

	Chat._foto = false
	print("MENU DUPLIKAT ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(1 if gagal > 0 else 0)
