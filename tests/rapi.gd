extends Node
## Audit rapi: ikon tab unik, grafis menu ikut mutu perangkat,
## huruf besar dan Kurangi gerak berlaku di semua layar.
const UI = preload("res://scripts/ui.gd")
const Panggung = preload("res://scripts/panggung.gd")
const Piala3D = preload("res://scripts/piala3d.gd")
const Masuk = preload("res://scripts/masuk.gd")
const Pusat = preload("res://scripts/layar/pusat.gd")
const Dasar = preload("res://scripts/layar/dasar.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _ready() -> void:
	# Tiap deretan tab: semua berikon dan tidak ada ikon yang berulang.
	for deret in [["Permainan", "Tombol", "Stik", "Grafis", "Suara", "Bantuan", "Aksesibilitas"],
			["Latihan", "Tantangan", "Main bebas", "Belajar", "Rekor"],
			["Lemari piala", "Target klub", "Riwayat lokal", "Pemain hebat"],
			["Wajah", "Rambut", "Badan", "Perlengkapan", "Selebrasi"],
			["Jalur hadiah", "Perlengkapan", "Misi harian"],
			["Pasar", "Pemain muda", "Incaran", "Jual"],
			["Logo & nama", "Seragam", "Pemain", "Latih", "Jurus", "Gocekan", "Taktik"],
			["Cara main", "Online", "Keamanan", "Privasi"]]:
		var ikon := []
		for t in deret:
			ikon.append(UI.ikon_untuk(t))
		_cek(not ikon.has("") and ikon.size() == ikon.duplicate().size() and _unik(ikon),
			"tab tidak unik berikon: %s -> %s" % [deret, ikon])
	# Ikon tombol searah dengan maksudnya, bukan kata umum di belakang.
	_cek(UI.ikon_untuk("Kembali ke chat") == "kembali", "Kembali ke chat harus ikon kembali")
	_cek(UI.ikon_untuk("Tutup karier") == "silang", "Tutup karier harus ikon silang")
	_cek(UI.ikon_untuk("Buka blokir") != UI.ikon_untuk("Blokir"), "Buka blokir tidak boleh seikon Blokir")
	_cek(UI.ikon_untuk("Profil") == "akun", "Profil harus berikon akun")
	_cek(UI.ikon_untuk("Saya setuju") == "cek", "Saya setuju harus berikon cek")

	# Grafis menu ikut mutu: Rendah ringan, Tinggi tajam.
	Settings.pc = false
	var panggung = Panggung.new()
	add_child(panggung)
	Settings.pilih_grafis(0)
	panggung.ukur(Vector2(1280, 720), Vector2(1920, 1080))
	_cek(panggung.msaa_3d == Viewport.MSAA_DISABLED, "panggung Rendah masih MSAA")
	_cek(panggung.size.y <= 720, "panggung Rendah digambar %d baris" % panggung.size.y)
	Settings.pilih_grafis(2)
	panggung.ukur(Vector2(1280, 720), Vector2(1920, 1080))
	_cek(panggung.msaa_3d == Viewport.MSAA_4X, "panggung Tinggi bukan MSAA 4x")
	_cek(panggung.size.y == 1080, "panggung Tinggi digambar %d baris" % panggung.size.y)
	Settings.pilih_grafis(0)
	var piala = Piala3D.new()
	add_child(piala)
	_cek(piala._vp.msaa_3d == Viewport.MSAA_DISABLED, "piala Rendah masih MSAA")

	# Huruf isian ikut ukuran huruf aksesibilitas.
	Settings.huruf_besar = 2
	var isian := LineEdit.new()
	UI.isian(isian, 20)
	_cek(isian.get_theme_font_size("font_size") == 25,
		"huruf isian tidak membesar: %d" % isian.get_theme_font_size("font_size"))
	Settings.huruf_besar = 0

	# Kurangi gerak: garis tips lorong diam, kartu Pusat langsung tampil,
	# piala tidak berputar sendiri.
	Settings.kurangi_gerak = true
	var petak = Masuk.Petak.new()
	add_child(petak)
	_cek(not petak.is_processing(), "petak tips tetap digambar ulang saat Kurangi gerak")
	var pusat = Pusat.new()
	var kartu := Control.new()
	pusat._kartu_semua = [kartu]
	pusat._muncul()
	_cek(kartu.modulate.a == 1.0 and kartu.scale == Vector2.ONE,
		"kartu Pusat tetap beranimasi saat Kurangi gerak")
	var putar_awal: float = piala._n.rotation.y
	piala._process(0.5)
	_cek(is_equal_approx(piala._n.rotation.y, putar_awal),
		"piala tetap berputar sendiri saat Kurangi gerak")
	Settings.kurangi_gerak = false
	# Seretan piala sama cepatnya di 60 dan 120 Hz.
	var hasil := []
	for hz in [60.0, 120.0]:
		piala._n.rotation.y = 0.0
		piala._seret = 0.05
		piala.laju = 0.0
		for i in int(hz):
			piala._process(1.0 / hz)
		hasil.append(piala._n.rotation.y)
	_cek(absf(hasil[0] - hasil[1]) < 0.02,
		"seretan piala beda di 60/120 Hz: %.3f lawan %.3f" % hasil)

	# Ikon lepas diam tidak menjalankan _process tiap bingkai; ikon tombol
	# mengikuti teks dan keadaan mati tombolnya (Lihat menjadi Sembunyi
	# harus berganti ikon mata tertutup, teks kosong ikon saja tetap).
	var ikon_lepas = UI.icon("bola", 28, UI.KUNYIT)
	add_child(ikon_lepas)
	_cek(not ikon_lepas.is_processing(), "ikon lepas tetap _process tiap bingkai")
	var lihat = UI.button("Lihat", Color.WHITE, Vector2(160, 56), 18)
	add_child(lihat)
	await get_tree().process_frame
	var ikon_lihat = lihat.get_child(0)
	_cek(ikon_lihat.kind == "mata", "ikon Lihat bukan mata: %s" % ikon_lihat.kind)
	lihat.text = "Sembunyi"
	await get_tree().process_frame
	await get_tree().process_frame
	_cek(ikon_lihat.kind == "mata_tutup", "ikon Sembunyi tidak ikut berganti: %s" % ikon_lihat.kind)
	lihat.text = ""
	await get_tree().process_frame
	await get_tree().process_frame
	_cek(ikon_lihat.kind == "mata_tutup", "tombol ikon saja kehilangan ikonnya")
	lihat.disabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	_cek(is_equal_approx(ikon_lihat.modulate.a, 0.4), "ikon tombol mati tidak meredup")
	lihat.queue_free()
	ikon_lepas.queue_free()

	# Stik yang sedang dipakai belum tentu alat 0; layar Tim memutar pemain
	# dari sumbu stik kanan alat yang aktif ini.
	Pad._alat = 3
	_cek(Pad.alat() == 3, "Pad.alat tidak melaporkan stik aktif")
	Pad._alat = -1

	# Tombol berikon yang dibebaskan sebelum panggilan tertunda ikonnya
	# jalan tidak boleh galat alignment Nil (penyebab CI Bangun APK gagal).
	var tombol_sementara = UI.button("Main", UI.KUNYIT, Vector2(200, 56), 20)
	add_child(tombol_sementara)
	tombol_sementara.free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Modal tanya mengurung pilihan stik: tombol di belakangnya tidak
	# ikut terpilih, hanya Batal dan tombol ya di dalam modal.
	var layar_modal = Dasar.new()
	layar_modal.w = 1280.0
	layar_modal.h = 720.0
	add_child(layar_modal)
	var belakang := UI.button("Main", UI.KUNYIT, Vector2(200, 56), 20)
	layar_modal.add_child(belakang)
	layar_modal.tanya("Jual pemain?", "Tidak bisa kembali.", "Jual", Callable())
	await get_tree().process_frame
	var pilihan_modal := Pad.menu()
	_cek(pilihan_modal.size() == 2 and not pilihan_modal.has(belakang),
		"pilihan stik tembus modal: %d tombol" % pilihan_modal.size())
	layar_modal.queue_free()
	await get_tree().process_frame
	# Aksi Pusat sekali jalan: ketuk kedua selagi server menjawab ditolak.
	_cek(pusat._mulai_aksi() and not pusat._mulai_aksi(),
		"aksi Pusat bisa jalan dua kali bersamaan")
	pusat._aksi_sibuk = false
	# Tombol ikon saja tetap berlabel.
	var tombol_ikon = preload("res://scripts/icon_button.gd").new()
	tombol_ikon.kind = "kembali"
	add_child(tombol_ikon)
	_cek(tombol_ikon.tooltip_text == "Kembali",
		"tombol ikon kembali tanpa label: %s" % tombol_ikon.tooltip_text)
	tombol_ikon.queue_free()

	Settings.pilih_grafis(2)
	print("RAPI ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)

func _unik(a: Array) -> bool:
	for i in a.size():
		if a.count(a[i]) > 1:
			return false
	return true
