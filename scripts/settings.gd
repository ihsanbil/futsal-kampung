extends Node
## Pengaturan yang disimpan di tablet: bantuan bidik, ukuran tombol, kualitas grafis.

const PATH := "user://pengaturan.cfg"
## Nomor versi format pengaturan. Pengaturan lama tanpa nomor ini dianggap
## versi 0 dan tetap dibaca apa adanya; pengaturan berformat lebih baru dari
## yang dikenal tidak dibaca dan tidak ditimpa, melainkan diamankan ke
## ".rusak" oleh simpan_aman.gd.
const VERSI_FORMAT := 1
const SimpanAman = preload("res://scripts/simpan_aman.gd")

var assist := 0          # 0 penuh, 1 sedang, 2 manual
var susunan := "umum"     # letak bawaan tombol: "umum" atau "lama", lihat hud.gd SUSUNAN
var button_scale := 1.0  # 0.7 sampai 1.6
var letak := {}          # letak tombol pilihan pemain: nama -> Vector2 bagian layar; kosong = letak bawaan
var besar := {}          # ukuran tombol satu per satu, dikali button_scale
var grafis := 2          # urutan GRAFIS; 4 = diatur sendiri
var quality := 1         # detail lapangan dan cahaya: 0 sederhana, 1 penuh
var fps_batas := 60
var baris := 1080        # ketajaman gambar 3D dalam baris; 0 = setajam layarnya
var bayangan := 2        # 0 mati, 1 sederhana, 2 halus (hanya Vulkan)
var pantulan := true     # lantai gedung memantulkan lampu dan papan iklan
var penonton := 2        # 0 sedikit, 1 sedang, 2 ramai
var halus_tepi := true
var otomatis := true     # turun naik sendiri mengikuti kesanggupan HP (lancar.gd)
var hemat_baterai := false      # menu cukup 30 fps
const PAD_AWAL := {"oper": "A", "umpan": "B", "tembak": "X", "terobos": "Y", "lari": "RB", "gocek": "RT", "ganti": "LB", "jurus": "R3", "power": "LT"}
var pad_tombol: Dictionary = PAD_AWAL.duplicate()
var kenal_tombol := {}           # petunjuk tombol laga pertama yang sudah dipahami (kenal_tombol.gd)
var petunjuk_tombol := false      # gambar tombol stik atau huruf papan ketik di layar laga
var getar_pad := true     # hanya di komputer
var gambar_pad := 0       # 0 menurut nama stiknya, 1 Xbox, 2 PlayStation
var stik_kenal := {}      # guid stik -> pemetaan dari layar Kenalkan stik
var peka := 1.0          # kepekaan kamera Jelajah: jari, tetikus, dan stik kanan
var tembus := 1.0        # terangnya tombol layar
var stik_diam := false   # stik layar diam di tempatnya, tidak mengikuti jempol
var vs := {}              # pilihan terakhir di layar VS
var ganti_otomatis := 1  # pindah pemain sendiri saat bertahan: 0 mati, 1 sedang, 2 cepat
var pindahan := false
var tangga := 0          # anak tangga terakhir lancar.gd
var suara := true
var keras_musik := 2        # urutan Suara.TINGKAT: mati, kecil, sedang, penuh
var keras_efek := 3
var keras_penonton := 3
var komentar := true      # komentator laga
var komentar_ramai := true      # false: hanya momen besar
var ulangan := true       # tayangan ulang sesudah gol
var kamera := 0           # urutan Kamera.NAMA: siaran, atas, lebar, belakang, dekat
var kam_tinggi := 0       # -5 sampai 5
var kam_jarak := 0
var kam_sudut := 0
var show_fps := false
var layar_penuh := true   # hanya di komputer, F11
var nama_pemain := 1       # nama di atas kepala: 0 mati, 1 pemain aktif, 2 timku, 3 semua
var level := 1             # kepintaran lawan: 0 mudah, 1 normal, 2 sulit
var half_minutes := 3     # lama satu babak: 2, 3 atau 5 menit
var kecepatan := 0        # tempo permainan ala PES: -2 sampai 2, 0 = tempo biasa
var cap_panda := true     # cap kaki bola panda di lantai; dimatikan dari toko saat bola panda dipilih
var bahasa := 0           # 0 Indonesia, 1 English untuk teks menu utama
var huruf_besar := 0      # aksesibilitas: 0 biasa, 1 besar, 2 sangat besar
var kontras_tinggi := false
var getar_hp := true
var kampung_online := true      # pemain lain terlihat di Jelajah Kampung
var darah := true          # luka dan percikan saat berantem di Jelajah Kampung
var kurangi_gerak := false

func _ready() -> void:
	load_settings()
	pasang_fps(false)

const GRAFIS := ["Rendah", "Sedang", "Tinggi", "Ultra"]
const ISI_GRAFIS := [
	{"quality": 0, "baris": 720, "bayangan": 1, "pantulan": false, "penonton": 0, "halus_tepi": false},
	{"quality": 1, "baris": 900, "bayangan": 1, "pantulan": true, "penonton": 1, "halus_tepi": true},
	{"quality": 1, "baris": 1080, "bayangan": 2, "pantulan": true, "penonton": 2, "halus_tepi": true},
	{"quality": 1, "baris": 0, "bayangan": 2, "pantulan": true, "penonton": 2, "halus_tepi": true},
]
# Komputer: layarnya lebar dan dilihat dari dekat, jadi mulai dari Sedang gambarnya selalu setajam layar.
const ISI_PC := [
	{"quality": 1, "baris": 900, "bayangan": 1, "pantulan": false, "penonton": 1, "halus_tepi": true},
	{"quality": 1, "baris": 1080, "bayangan": 2, "pantulan": true, "penonton": 2, "halus_tepi": true},
	{"quality": 1, "baris": 1440, "bayangan": 2, "pantulan": true, "penonton": 2, "halus_tepi": true},
	{"quality": 1, "baris": 0, "bayangan": 2, "pantulan": true, "penonton": 2, "halus_tepi": true},
]
var pc := OS.has_feature("windows") or OS.has_environment("UJI_PC")
const VERSI_TANGGA := "4"      # naikkan tiap kali TANGGA di lancar.gd berubah
const KUNCI_GRAFIS := ["grafis", "quality", "fps_batas", "baris", "bayangan", "pantulan", "penonton", "halus_tepi", "otomatis", "hemat_baterai", "tangga"]

func pilih_grafis(i: int) -> void:
	grafis = clampi(i, 0, 3)
	var isi: Dictionary = (ISI_PC if pc else ISI_GRAFIS)[grafis]
	for k in isi:
		set(k, isi[k])
	tangga = 0

## Kecepatan layar HP ini; pilihan 90 dan 120 fps hanya ditawarkan kalau layarnya sanggup.
func layar_hz() -> float:
	var hz := DisplayServer.screen_get_refresh_rate()
	return hz if hz > 0.0 else 60.0

func pasang_fps(laga: bool) -> void:
	Engine.max_fps = fps_batas if laga or not hemat_baterai else 30

## Nilai pengaturan tidak dipercaya begitu saja: berkas lama atau rusak
## sebagian bisa berisi tipe salah dan angka di luar rentang. Yang salah tipe
## diganti bawaan aman, yang di luar rentang dijepit, supaya tidak ada indeks
## daftar yang keluar jalur.
static func _angka(v, bawaan: int, a: int, b: int) -> int:
	return clampi(int(v), a, b) if (v is int or v is float) and is_finite(float(v)) else bawaan

static func _pecahan(v, bawaan: float, a: float, b: float) -> float:
	return clampf(float(v), a, b) if (v is int or v is float) and is_finite(float(v)) else bawaan

static func _benar(v, bawaan: bool) -> bool:
	return v if v is bool else bawaan

static func _vs_sah(v) -> Dictionary:
	if not v is Dictionary or not v.get("kit") is Array or v["kit"].size() != 2:
		return {}
	return {"cara": _angka(v.get("cara"), 0, 0, 2), "kiri": _angka(v.get("kiri"), 0, 0, 40), "kanan": _angka(v.get("kanan"), 1, 0, 40),
		"kit": [_angka(v["kit"][0], 0, 0, 1), _angka(v["kit"][1], 0, 0, 1)],
		"lapangan": v["lapangan"] if v.get("lapangan") in ["gang", "gang_malam", "gor", "arena"] else "gor", "gugur": _benar(v.get("gugur"), false)}

## Berkas pengaturan yang utuh: bisa dibaca ConfigFile, punya bagian "main",
## dan versi formatnya tidak lebih baru dari yang dikenal. Berkas kosong atau
## setengah tertulis dianggap rusak.
static func _sah_berkas(path: String) -> bool:
	var c := ConfigFile.new()
	if c.load(path) != OK or not c.has_section("main"):
		return false
	var versi = c.get_value("main", "versi_format", 0)
	return typeof(versi) in [TYPE_INT, TYPE_FLOAT] and int(versi) <= VERSI_FORMAT

## Muat pengaturan. Berkas utama yang rusak diamankan ke ".rusak" dan
## cadangan baik terakhir dipulihkan dulu oleh simpan_aman.gd. false kalau
## memang tidak ada pengaturan yang bisa dipakai. Jalur bisa diganti hanya
## untuk tes, supaya pengaturan asli tidak tersentuh.
func load_settings(path := PATH) -> bool:
	if not SimpanAman.siapkan(path, _sah_berkas):
		return false
	var c := ConfigFile.new()
	if c.load(path) != OK:
		return false
	assist = _angka(c.get_value("main", "assist", 0), 0, 0, 2)
	button_scale = _pecahan(c.get_value("main", "button_scale", 1.0), 1.0, 0.7, 1.6)
	var susunan_simpan = c.get_value("main", "susunan", "umum")
	susunan = "lama" if susunan_simpan is String and susunan_simpan == "lama" else "umum"
	letak = {}
	besar = {}
	for n in c.get_section_keys("tombol") if c.has_section("tombol") else []:
		var v = c.get_value("tombol", n)
		if v is Vector3 and v.is_finite():
			besar[n] = clampf(v.z, 0.6, 1.8)
			if v.x >= 0.0:
				letak[n] = Vector2(clampf(v.x, 0.0, 1.0), clampf(v.y, 0.0, 1.0))
	petunjuk_tombol = _benar(c.get_value("main", "petunjuk_tombol", false), false)
	var kt = c.get_value("main", "kenal_tombol", {})
	kenal_tombol = kt if kt is Dictionary else {}
	getar_pad = _benar(c.get_value("main", "getar_pad", true), true)
	gambar_pad = _angka(c.get_value("main", "gambar_pad", 0), 0, 0, 2)
	var sk = c.get_value("main", "stik_kenal", {})
	if sk is Dictionary and sk.values().all(func(x) -> bool: return x is String):
		stik_kenal = sk
	stik_diam = _benar(c.get_value("main", "stik_diam", false), false)
	peka = _pecahan(c.get_value("main", "peka", 1.0), 1.0, 0.3, 3.0)
	tembus = _pecahan(c.get_value("main", "tembus", 1.0), 1.0, 0.3, 1.0)
	var pt = c.get_value("main", "pad_tombol", {})
	if pt is Dictionary and pt.keys().all(func(x) -> bool: return PAD_AWAL.has(x)) and pt.values().all(func(x) -> bool: return x is String):
		# simpanan lama belum punya fungsi baru (jurus): yang kurang diisi bawaan, susunan pemain tetap dipakai
		var calon: Dictionary = PAD_AWAL.duplicate()
		for f in pt:
			calon[f] = pt[f]
		# Nama tombol asing atau dua fungsi di satu tombol membuat fungsi
		# lain tidak bisa ditekan sama sekali; susunan rusak begitu
		# dikembalikan ke bawaan, bukan dipakai apa adanya.
		var sah := ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "R3"]
		var nilai: Array = calon.values()
		if nilai.all(func(x) -> bool: return x in sah) and nilai.size() == sah.size() \
				and sah.all(func(x) -> bool: return nilai.count(x) <= 1):
			pad_tombol = calon
		else:
			pad_tombol = PAD_AWAL.duplicate()
	else:
		pad_tombol = PAD_AWAL.duplicate()
	vs = _vs_sah(c.get_value("main", "vs", {}))
	ganti_otomatis = _angka(c.get_value("main", "ganti_otomatis", 1), 1, 0, 2)
	if c.has_section("grafis"):
		for k in KUNCI_GRAFIS:
			var v = c.get_value("grafis", k, get(k))
			if typeof(v) == typeof(get(k)):
				set(k, v)
		grafis = clampi(grafis, 0, 4)
		quality = clampi(quality, 0, 1)
		baris = 0 if baris <= 0 else clampi(baris, 360, 2160)
		bayangan = clampi(bayangan, 0, 2)
		penonton = clampi(penonton, 0, 2)
		tangga = clampi(tangga, 0, 7)
		# anak tangga hemat dari versi lama tidak berlaku lagi: versi baru mulai dari gambar terbaik
		if String(c.get_value("grafis", "versi", "")) != VERSI_TANGGA:
			tangga = 0
			if pc and grafis < 4:      # isi tiap mutu di komputer ikut diperbarui
				pilih_grafis(grafis)
		fps_batas = fps_batas if fps_batas in [30, 60, 90, 120] else 60
	else:
		pindahan = true      # dari versi sebelum layar Grafis: setelan buram yang dulu tersimpan otomatis dibuang
		pilih_grafis(0 if _angka(c.get_value("main", "quality", 1), 1, 0, 1) == 0 else (2 if RenderingServer.get_current_rendering_method() != "gl_compatibility" else 1))
	kamera = _angka(c.get_value("main", "kamera", 0), 0, 0, 4)
	kam_tinggi = _angka(c.get_value("main", "kam_tinggi", 0), 0, -5, 5)
	kam_jarak = _angka(c.get_value("main", "kam_jarak", 0), 0, -5, 5)
	kam_sudut = _angka(c.get_value("main", "kam_sudut", 0), 0, -5, 5)
	suara = _benar(c.get_value("main", "suara", true), true)
	komentar = _benar(c.get_value("main", "komentar", true), true)
	komentar_ramai = _benar(c.get_value("main", "komentar_ramai", true), true)
	for k in ["keras_musik", "keras_efek", "keras_penonton"]:
		set(k, _angka(c.get_value("main", k, get(k)), int(get(k)), 0, 3))
	ulangan = _benar(c.get_value("main", "ulangan", true), true)
	show_fps = _benar(c.get_value("main", "show_fps", false), false)
	layar_penuh = _benar(c.get_value("main", "layar_penuh", true), true)
	nama_pemain = _angka(c.get_value("main", "nama_pemain", 1), 1, 0, 3)
	level = _angka(c.get_value("main", "level", 1), 1, 0, 2)
	half_minutes = _angka(c.get_value("main", "half_minutes", 3), 3, 0, 9999)
	half_minutes = half_minutes if half_minutes in [2, 3, 5] else 3
	kecepatan = _angka(c.get_value("main", "kecepatan", 0), 0, -2, 2)
	cap_panda = _benar(c.get_value("main", "cap_panda", true), true)
	bahasa = _angka(c.get_value("main", "bahasa", 0), 0, 0, 1)
	huruf_besar = _angka(c.get_value("main", "huruf_besar", 0), 0, 0, 2)
	kontras_tinggi = _benar(c.get_value("main", "kontras_tinggi", false), false)
	getar_hp = _benar(c.get_value("main", "getar_hp", true), true)
	kampung_online = _benar(c.get_value("main", "kampung_online", true), true)
	darah = _benar(c.get_value("main", "darah", true), true)
	kurangi_gerak = _benar(c.get_value("main", "kurangi_gerak", false), false)
	return true

const LEVEL := ["Mudah", "Normal", "Sulit"]
# Pengali tempo tiap tingkat kecepatan. Langkah 15 persen supaya bedanya terasa jelas
# seperti di PES; langkah yang lebih kecil kemarin dinilai tidak terlalu berpengaruh.
const TEMPO := [0.7, 0.85, 1.0, 1.15, 1.3]
func tempo() -> float:
	return TEMPO[clampi(kecepatan, -2, 2) + 2]
## Kekuatan lawan sesudah level komputer. Lawan yang lebih kuat juga memberi XP lebih banyak.
func kuat_lawan(k: float) -> float:
	return [k * 0.4, k, lerpf(k, 1.0, 0.4)][clampi(level, 0, 2)]

## Simpan lewat berkas sementara dan cadangan, lihat simpan_aman.gd.
## Jalur bisa diganti hanya untuk tes, supaya pengaturan asli tidak tersentuh.
func save_settings(path := PATH) -> bool:
	var c := ConfigFile.new()
	c.set_value("main", "versi_format", VERSI_FORMAT)
	c.set_value("main", "assist", assist)
	c.set_value("main", "button_scale", button_scale)
	c.set_value("main", "susunan", susunan)
	for n in letak.keys() + besar.keys():
		var p: Vector2 = letak.get(n, Vector2(-1, -1))
		c.set_value("tombol", n, Vector3(p.x, p.y, besar.get(n, 1.0)))
	c.set_value("main", "ganti_otomatis", ganti_otomatis)
	for k in ["vs", "kenal_tombol", "petunjuk_tombol", "getar_pad", "gambar_pad", "stik_kenal", "stik_diam", "tembus", "peka", "pad_tombol", "keras_musik", "keras_efek", "keras_penonton"]:
		c.set_value("main", k, get(k))
	for k in KUNCI_GRAFIS:
		c.set_value("grafis", k, get(k))
	c.set_value("grafis", "versi", VERSI_TANGGA)
	c.set_value("main", "kamera", kamera)
	c.set_value("main", "kam_tinggi", kam_tinggi)
	c.set_value("main", "kam_jarak", kam_jarak)
	c.set_value("main", "kam_sudut", kam_sudut)
	c.set_value("main", "suara", suara)
	c.set_value("main", "ulangan", ulangan)
	c.set_value("main", "komentar", komentar)
	c.set_value("main", "komentar_ramai", komentar_ramai)
	c.set_value("main", "show_fps", show_fps)
	c.set_value("main", "layar_penuh", layar_penuh)
	c.set_value("main", "nama_pemain", nama_pemain)
	c.set_value("main", "level", level)
	c.set_value("main", "half_minutes", half_minutes)
	c.set_value("main", "kecepatan", kecepatan)
	c.set_value("main", "cap_panda", cap_panda)
	c.set_value("main", "bahasa", bahasa)
	c.set_value("main", "huruf_besar", huruf_besar)
	c.set_value("main", "kontras_tinggi", kontras_tinggi)
	c.set_value("main", "getar_hp", getar_hp)
	c.set_value("main", "kampung_online", kampung_online)
	c.set_value("main", "darah", darah)
	c.set_value("main", "kurangi_gerak", kurangi_gerak)
	if c.save(SimpanAman.sementara(path)) != OK:
		push_warning("Tidak bisa menulis berkas sementara untuk " + path)
		return false
	return SimpanAman.pasang(path, _sah_berkas)
