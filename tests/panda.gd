extends Node
## Bola panda: ada di toko dan bisa dipasang, pilihan cap tersimpan, cap dibuat saat menggelinding,
## jumlahnya dibatasi dan memudar, hemat CPU menguranginya, cap mati tidak membuat cap,
## corak kiriman mabar dijepit ke nomor yang sah.
const Toko = preload("res://scripts/toko.gd")
const Bola = preload("res://scripts/ball.gd")
const CapPanda = preload("res://scripts/cap_panda.gd")
const Rupa = preload("res://scripts/rupa.gd")
var gagal := 0

class LagaPalsu:
	var ball = null
	var state := "main"

func _gelinding(cap, bola, jauh: float) -> void:
	var x: float = bola.global_position.x
	var tujuan := x + jauh
	while x < tujuan:
		x = minf(x + 0.25, tujuan)
		bola.global_position = Vector3(x, Bola.R, 0)
		cap.langkah(0.016)      # gelinding cepat: cap belum sempat memudar, jadi batas jumlah yang teruji

func _ready() -> void:
	# corak dan ikonnya ada
	_cek(Toko.BARANG["bola"].size() == 11 and Toko.nama("bola/%d" % Toko.PANDA) == "Panda", "bola panda tidak ada di toko")
	var tex: Texture2D = load("res://assets/bola/bola10.png")
	_cek(tex != null and tex.get_width() == 2048 and tex.get_height() == 1024, "tekstur bola panda salah ukuran")
	var ikon: Texture2D = load("res://assets/bola/ikon.png")
	_cek(ikon != null and ikon.get_height() == 480, "atlas ikon bola tidak memuat panda")
	# bisa dipasang dan terbaca kembali; keadaan toko dipulihkan sesudahnya
	var pakai_lama := Toko.pakai("bola")
	var punya_lama: bool = Toko.rapikan()["barang"].has("bola/%d" % Toko.PANDA)
	if not punya_lama:
		Toko.rapikan()["barang"].append("bola/%d" % Toko.PANDA)
	Toko.pasang("bola/%d" % Toko.PANDA)
	_cek(Toko.pakai("bola") == Toko.PANDA, "bola panda tidak terpasang")
	var bola = Bola.new()
	bola.corak = Toko.PANDA
	add_child(bola)
	_cek(bola.panda() and bola.corak_pakai() == Toko.PANDA, "bola tidak mengaku panda")
	# pilihan cap tersimpan dan terbaca dari berkas lain, pengaturan asli tidak disentuh
	var cap_lama := Settings.cap_panda
	Settings.cap_panda = false
	_cek(Settings.save_settings("user://tes_panda.cfg"), "simpan pilihan cap gagal")
	Settings.cap_panda = true
	_cek(Settings.load_settings("user://tes_panda.cfg") and Settings.cap_panda == false, "pilihan cap tidak terbaca kembali")
	Settings.cap_panda = true
	# cap dibuat, dibatasi, lalu memudar habis
	var laga := LagaPalsu.new()
	laga.ball = bola
	var cap = CapPanda.new()
	cap.m = laga
	add_child(cap)
	bola.global_position = Vector3(0, Bola.R, 0)
	cap.langkah(0.05)
	_gelinding(cap, bola, 60.0)
	print("  cap sesudah gelinding 60 m: %d (batas %d)" % [cap.jumlah(), CapPanda.MAKS])
	_cek(cap.jumlah() > 50 and cap.jumlah() <= CapPanda.MAKS, "cap tidak dibuat atau melebihi batas")
	cap.langkah(CapPanda.LAMA + 0.1)
	_cek(cap.jumlah() == 0, "cap tidak memudar habis")
	# hemat CPU: cap lebih jarang dan batasnya lebih kecil
	Rupa.hemat_cpu = true
	_gelinding(cap, bola, 60.0)
	print("  cap hemat CPU sesudah 60 m: %d (batas %d)" % [cap.jumlah(), CapPanda.MAKS_HEMAT])
	_cek(cap.jumlah() > 10 and cap.jumlah() <= CapPanda.MAKS_HEMAT, "hemat CPU tidak mengurangi cap")
	Rupa.hemat_cpu = false
	cap.langkah(CapPanda.LAMA + 0.1)
	cap.bersihkan()      # satu cap bisa lahir saat jarak menyusut sesudah hemat dimatikan
	# cap dimatikan: tidak ada cap baru
	Settings.cap_panda = false
	_gelinding(cap, bola, 20.0)
	_cek(cap.jumlah() == 0, "cap mati tetapi cap tetap dibuat")
	Settings.cap_panda = true
	# bola lain tidak bercap, bola melayang tidak bercap
	bola.corak = 0
	_gelinding(cap, bola, 20.0)
	_cek(cap.jumlah() == 0, "bola bukan panda ikut bercap")
	bola.corak = Toko.PANDA
	bola.global_position = Vector3(bola.global_position.x, 1.2, 0)
	for i in 20:
		bola.global_position.x += 0.5
		cap.langkah(0.05)
	_cek(cap.jumlah() == 0, "bola melayang ikut bercap")
	# mabar: versi naik dan corak kiriman dijepit
	_cek(Mabar.VERSI == 10, "versi mabar tidak naik untuk corak bola")
	_cek(Mabar.corak_bola(Toko.PANDA) == Toko.PANDA and Mabar.corak_bola(99) == 10 and Mabar.corak_bola(-7) == -1 and Mabar.corak_bola("panda") == -1, "corak bola kiriman tidak dijepit")
	# pulihkan keadaan
	Settings.cap_panda = cap_lama
	Toko.rapikan()["pakai"]["bola"] = pakai_lama
	if not punya_lama:
		Toko.rapikan()["barang"].erase("bola/%d" % Toko.PANDA)
	Data.simpan()
	print("PANDA ", "SELESAI salah %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)
