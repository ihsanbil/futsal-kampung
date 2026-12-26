extends Node
## Tes logika klien online tanpa server sungguhan: validasi akun, pesan
## galat generik, keputusan sinkron save termasuk bentrok dan pilihan
## gabung, berkas sesi terenkripsi, dan alamat contoh yang jujur belum aktif.

const OnlineSkrip = preload("res://scripts/online.gd")

var salah := 0

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _ready() -> void:
	_tes_validasi()
	_tes_pesan()
	_tes_kanonis_dan_ringkasan()
	_tes_keputusan_sinkron()
	_tes_sesi_terenkripsi()
	await _tes_server_belum_aktif()
	print("ONLINE: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)

static func _mengandung(bait: PackedByteArray, teks: String) -> bool:
	var cari := teks.to_utf8_buffer()
	for i in maxi(0, bait.size() - cari.size() + 1):
		if bait.slice(i, i + cari.size()) == cari:
			return true
	return false

func _tes_validasi() -> void:
	_cek(OnlineSkrip.username_sah("pemain_a1") and OnlineSkrip.username_sah("abc"),
		"username sah diterima")
	_cek(not OnlineSkrip.username_sah("ab") and not OnlineSkrip.username_sah("Nama Asli")
		and not OnlineSkrip.username_sah("admin") and not OnlineSkrip.username_sah("a".repeat(21)),
		"username pendek, berhuruf besar berspasi, cadangan, dan kepanjangan ditolak")
	_cek(OnlineSkrip.email_sah("kamu@contoh.id") and not OnlineSkrip.email_sah("kamu@contoh")
		and not OnlineSkrip.email_sah("kamu contoh.id") and not OnlineSkrip.email_sah("@contoh.id"),
		"email sah dan tidak sah dibedakan")
	_cek(OnlineSkrip.pin_sah("847291") and OnlineSkrip.pin_sah("0123456789ab".left(0) + "rahasia9"),
		"PIN digit acak dan kata sandi huruf angka diterima")
	_cek(not OnlineSkrip.pin_sah("123456") and not OnlineSkrip.pin_sah("654321")
		and not OnlineSkrip.pin_sah("111111") and not OnlineSkrip.pin_sah("12345")
		and not OnlineSkrip.pin_sah("hanya huruf") and not OnlineSkrip.pin_sah("12345678"),
		"PIN urutan lurus, digit sama, kependekan, dan kata sandi tanpa huruf ditolak")

func _tes_pesan() -> void:
	# Pesan tidak boleh membocorkan username atau email mana yang terdaftar.
	var daftar := OnlineSkrip.pesan_galat("username_atau_email_sudah_dipakai")
	_cek(daftar.contains("Username atau email") and not daftar.contains("sudah terdaftar"),
		"galat daftar generik: " + daftar)
	_cek(OnlineSkrip.pesan_galat("username_atau_pin_salah") == "Username atau PIN salah.",
		"galat masuk generik")
	_cek(OnlineSkrip.pesan_galat("server_belum_aktif").contains("belum diaktifkan"),
		"server belum aktif dikatakan jujur")
	_cek(OnlineSkrip.pesan_galat("jaringan").contains("tetap bisa"),
		"galat jaringan menyebut main tanpa akun tetap bisa")
	_cek(OnlineSkrip.pesan_galat("kode_tidak_ditemukan").contains("kedaluwarsa"),
		"kode ruang salah atau kedaluwarsa satu pesan generik")

func _tes_kanonis_dan_ringkasan() -> void:
	var a := {"koin": 500, "tim": {"nama": "Kampung Merah", "pemain": [{"nomor": 7}]}, "level": 3}
	var b := {"level": 3.0, "tim": {"pemain": [{"nomor": 7.0}], "nama": "Kampung Merah"}, "koin": 500.0}
	_cek(OnlineSkrip.hash_save(a) == OnlineSkrip.hash_save(b),
		"save sama beda urutan kunci dan int lawan float hashnya sama")
	b["koin"] = 501.0
	_cek(OnlineSkrip.hash_save(a) != OnlineSkrip.hash_save(b), "save beda koin hashnya beda")
	var r := OnlineSkrip.ringkasan({"level": 5, "koin": 900, "bintang": {"0": 0b111, "1": 0b010},
		"tim": {"nama": "Kampung Merah"}, "karier": {"tingkat": 2, "fase": "semi"},
		"legenda": {"musim": 3}})
	_cek(r["level"] == 5 and r["koin"] == 900 and r["bintang"] == 4 and r["tingkat"] == 2
		and r["fase"] == "semi" and r["musim"] == 3 and r["tim"] == "Kampung Merah",
		"ringkasan save untuk pilihan bentrok: %s" % str(r))

func _tes_keputusan_sinkron() -> void:
	# putuskan(hash_lokal, hash_server, base, versi_server, hash_sinkron)
	_cek(OnlineSkrip.putuskan("x", "x", -1, 3, "") == "sama",
		"isi sama tidak perlu apa apa")
	_cek(OnlineSkrip.putuskan("lokal", "server", -1, 3, "") == "tanya",
		"pertama masuk perangkat ini, dua duanya ada dan beda: tanya pemain")
	_cek(OnlineSkrip.putuskan("baru", "lama", 3, 3, "lama") == "unggah",
		"hanya lokal berubah sejak sinkron: unggah")
	_cek(OnlineSkrip.putuskan("lama", "baru", 3, 4, "lama") == "muat",
		"hanya server berubah sejak sinkron: muat server")
	_cek(OnlineSkrip.putuskan("lokalku", "servermu", 3, 4, "lama") == "tanya",
		"dua duanya berubah: bentrok, tanya pemain, jangan timpa diam diam")
	_cek(OnlineSkrip.putuskan("lama", "aneh", 3, 3, "lama") == "tanya",
		"versi sama tetapi isi server tidak dikenal: tanya, bukan timpa")

func _tes_sesi_terenkripsi() -> void:
	var berkas := "user://tes_online_sesi.bin"
	if FileAccess.file_exists(berkas):
		DirAccess.remove_absolute(berkas)
	var klien = OnlineSkrip.new()
	klien.berkas_sesi = berkas
	klien.kunci_uji = "kunci-uji-satu"
	add_child(klien)
	klien.username = "pemain_uji"
	klien._token = "token-rahasia-uji"
	klien.base_version = 7
	klien._hash_sinkron = "hash-uji"
	klien._simpan_sesi()
	var mentah := FileAccess.get_file_as_bytes(berkas)
	_cek(not _mengandung(mentah, "token-rahasia-uji") and not _mengandung(mentah, "pemain_uji"),
		"token dan username tidak terbaca mentah di berkas sesi")
	var klien2 = OnlineSkrip.new()
	klien2.berkas_sesi = berkas
	klien2.kunci_uji = "kunci-uji-satu"
	klien2._muat_sesi()
	_cek(klien2.username == "pemain_uji" and klien2.token_sesi() == "token-rahasia-uji"
		and klien2.base_version == 7 and klien2._hash_sinkron == "hash-uji",
		"sesi termuat lagi dengan kunci yang benar")
	var klien3 = OnlineSkrip.new()
	klien3.berkas_sesi = berkas
	klien3.kunci_uji = "kunci-uji-lain"
	klien3._muat_sesi()
	_cek(not klien3.sudah_masuk(), "kunci salah tidak membuka sesi")
	klien._buang_sesi()
	_cek(not FileAccess.file_exists(berkas) and not klien.sudah_masuk(),
		"keluar membuang berkas sesi")
	klien.queue_free()
	klien2.free()
	klien3.free()

func _tes_server_belum_aktif() -> void:
	var klien = OnlineSkrip.new()
	add_child(klien)
	_cek(klien.server_belum_aktif() and klien.server.ends_with(".invalid"),
		"alamat awal contoh .invalid yang jelas belum aktif: " + klien.server)
	var r := await klien.daftar("pemain_a", "a@contoh.id", "847291")
	_cek(not r["ok"] and String(r["error"]) == "server_belum_aktif",
		"daftar ke server contoh gagal jujur tanpa pura pura berhasil")
	klien.queue_free()


