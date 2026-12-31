extends Node
## Tes logika klien online tanpa server sungguhan: validasi akun, pesan
## galat generik, keputusan sinkron save termasuk bentrok dan pilihan
## gabung, berkas sesi terenkripsi, dan alamat produksi Altare.

const OnlineSkrip = preload("res://scripts/online.gd")
const MabarSkrip = preload("res://scripts/mabar.gd")

## Klien dengan server pura pura: jawaban antre, bisa ditunda, supaya
## balapan ganti akun dan bentrok 409 bisa diuji tanpa server sungguhan.
class KlienUji extends "res://scripts/online.gd":
	var antre: Array = []        # [{tunda, jawab}] dimakan urut per permintaan
	var permintaan: Array = []   # [metode, jalur] yang benar benar terkirim
	var penangan := Callable()   # (metode, jalur) -> jawab, untuk server yang selalu sama
	var tunda_semua := 0.0

	func _minta(metode: HTTPClient.Method, jalur: String, _badan := {}, _pakai_token := false) -> Dictionary:
		permintaan.append([metode, jalur])
		if penangan.is_valid():
			if tunda_semua > 0.0:
				await get_tree().create_timer(tunda_semua).timeout
			return penangan.call(metode, jalur)
		var item: Dictionary = antre.pop_front() if not antre.is_empty() else {}
		var tunda := float(item.get("tunda", 0.0))
		if tunda > 0.0:
			await get_tree().create_timer(tunda).timeout
		return item.get("jawab", {"ok": false, "status": 0, "data": {}, "error": "jaringan"})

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
	_tes_bungkus_biner()
	await _tes_generasi_sesi()
	await _tes_409_berbackoff()
	_tes_polling_hash()
	await _tes_server_produksi()
	_uji_play()
	print("ONLINE: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)

static func _mengandung(bait: PackedByteArray, teks: String) -> bool:
	var cari := teks.to_utf8_buffer()
	for i in maxi(0, bait.size() - cari.size() + 1):
		if bait.slice(i, i + cari.size()) == cari:
			return true
	return false

func _tes_validasi() -> void:
	_cek(OnlineSkrip.username_sah("pemain_a1") and OnlineSkrip.username_sah("Ihsan Bilhaq")
		and OnlineSkrip.username_sah("Budi.27!") and OnlineSkrip.username_sah("Al"),
		"username bebas termasuk nama sendiri berspasi huruf besar diterima")
	_cek(not OnlineSkrip.username_sah("a") and not OnlineSkrip.username_sah("  ")
		and not OnlineSkrip.username_sah("Admin") and not OnlineSkrip.username_sah("HAQ Studio")
		and not OnlineSkrip.username_sah("a".repeat(25)),
		"username kosong, menyamar admin, dan kepanjangan ditolak")
	_cek(OnlineSkrip.email_sah("kamu@contoh.id") and not OnlineSkrip.email_sah("kamu@contoh")
		and not OnlineSkrip.email_sah("kamu contoh.id") and not OnlineSkrip.email_sah("@contoh.id"),
		"email sah dan tidak sah dibedakan")
	_cek(OnlineSkrip.pin_sah("847291") and OnlineSkrip.pin_sah("0123456789ab".left(0) + "rahasia9"),
		"PIN digit acak dan kata sandi huruf angka diterima")
	_cek(not OnlineSkrip.pin_sah("123456") and not OnlineSkrip.pin_sah("654321")
		and not OnlineSkrip.pin_sah("111111") and not OnlineSkrip.pin_sah("12345")
		and not OnlineSkrip.pin_sah("hanya huruf") and not OnlineSkrip.pin_sah("12345678")
		and not OnlineSkrip.pin_sah("-847291") and not OnlineSkrip.pin_sah("+847291"),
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
	_cek(OnlineSkrip.pesan_galat("jaringan").contains("Mode Online butuh internet")
		and OnlineSkrip.pesan_galat("jaringan").contains("Mode Offline tetap bisa"),
		"galat jaringan menjelaskan Online butuh internet, Offline tetap jalan")
	_cek(OnlineSkrip.pesan_galat("kode_tidak_ditemukan").contains("kedaluwarsa"),
		"kode ruang salah atau kedaluwarsa satu pesan generik")
	_cek(OnlineSkrip.pesan_galat("laga_berjalan").contains("antrean atau ruang lain")
		and OnlineSkrip.pesan_galat("laga_berjalan").contains("Keluar dulu"),
		"antre ditolak karena masih di antrean atau ruang lain dijelaskan, bukan generik")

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
		"ringkasan save untuk skor otomatis: %s" % str(r))

func _tes_keputusan_sinkron() -> void:
	# putuskan(hash_lokal, hash_server, base, versi_server, hash_sinkron)
	_cek(OnlineSkrip.putuskan("x", "x", -1, 3, "") == "sama",
		"isi sama tidak perlu apa apa")
	_cek(OnlineSkrip.putuskan("lokal", "server", -1, 3, "") == "otomatis",
		"pertama masuk perangkat ini, dua duanya ada dan beda: otomatis tanpa modal")
	_cek(OnlineSkrip.putuskan("baru", "lama", 3, 3, "lama") == "unggah",
		"hanya lokal berubah sejak sinkron: unggah")
	_cek(OnlineSkrip.putuskan("lama", "baru", 3, 4, "lama") == "muat",
		"hanya server berubah sejak sinkron: muat server")
	_cek(OnlineSkrip.putuskan("lokalku", "servermu", 3, 4, "lama") == "otomatis",
		"dua duanya berubah: otomatis diam diam, tanpa modal pilih save")
	_cek(OnlineSkrip.putuskan("lama", "aneh", 3, 3, "lama") == "otomatis",
		"versi sama tetapi isi server tidak dikenal: otomatis, tanpa modal")

	_cek(OnlineSkrip.skor_progres({"level": 9, "koin": 10}) > OnlineSkrip.skor_progres({"level": 1, "koin": 9999}),
		"skor progres level lebih tinggi menang untuk auto save")
	_cek(OnlineSkrip.skor_progres({"level": 2, "koin": 100}) == OnlineSkrip.skor_progres({"level": 2, "koin": 100}),
		"skor seri berarti server yang dipakai")
	_cek(OnlineSkrip.banding_progres({"level": 3, "koin": 0}, {"level": 2, "koin": 500000}) > 0,
		"koin sebesar apa pun tidak mengalahkan level lebih tinggi saat bentrok")
	_cek(OnlineSkrip.banding_progres({"level": 2, "xp": 10, "koin": 0}, {"level": 2, "xp": 90, "koin": 99999}) < 0,
		"level sama: xp lebih besar menang sebelum koin dihitung")
	_cek(OnlineSkrip.banding_progres({"level": 2, "koin": 100}, {"level": 2, "koin": 100}) == 0,
		"progres persis sama seri, server yang dipakai")
	_cek(OnlineSkrip.banding_progres(
		{"level": 2, "karier": {"tingkat": 1}, "legenda": {"musim": 9}, "koin": 0},
		{"level": 2, "karier": {"tingkat": 3}, "legenda": {"musim": 0}, "koin": 99999}) < 0,
		"musim legenda banyak tidak mengalahkan tingkat karier lebih tinggi")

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

## Respons save akun lama yang datang sesudah ganti akun tidak boleh
## diterapkan ke akun baru, dan unggahan lama tidak boleh mengubah
## versi dasar akun baru.
func _tes_generasi_sesi() -> void:
	var berkas := "user://tes_online_generasi.bin"
	if FileAccess.file_exists(berkas):
		DirAccess.remove_absolute(berkas)
	var klien = KlienUji.new()
	klien.berkas_sesi = berkas
	klien.kunci_uji = "kunci-uji-generasi"
	klien.server = "https://uji.local"
	var lokal := {"level": 1, "koin": 10}
	var diterapkan: Array = []
	klien.ambil_save_lokal = func() -> Dictionary: return lokal
	klien.terapkan_save = func(d: Dictionary) -> bool:
		diterapkan.append(d)
		lokal = d
		return true
	add_child(klien)
	klien.set_process(false)
	# Akun A memeriksa save, jawabannya lambat; di tengah jalan keluar
	# lalu masuk akun B. Save A tidak boleh menimpa keadaan B.
	klien.username = "akun_a"
	klien._token = "token-a"
	klien.antre = [{"tunda": 0.25, "jawab": {"ok": true, "status": 200,
		"data": {"version": 9, "save": {"level": 9, "koin": 900}}, "error": ""}}]
	klien.sinkron_awal()
	await get_tree().create_timer(0.05).timeout
	klien._buang_sesi()
	klien.server = "https://server-online-belum-aktif.invalid"
	klien._pasang_sesi({"username": "akun_b", "sessionToken": "token-b", "expiresAt": 0})
	await get_tree().create_timer(0.4).timeout
	_cek(diterapkan.is_empty() and klien.username == "akun_b" and klien.base_version == -1,
		"save akun lama yang terlambat tidak diterapkan ke akun baru")
	# Unggahan A yang selesai sesudah ganti ke B tidak mengubah versi B.
	klien.server = "https://uji.local"
	klien.username = "akun_a"
	klien._token = "token-a"
	klien.base_version = 3
	klien.antre = [{"tunda": 0.25, "jawab": {"ok": true, "status": 200,
		"data": {"version": 99}, "error": ""}}]
	klien._unggah(3)
	await get_tree().create_timer(0.05).timeout
	klien._buang_sesi()
	klien.server = "https://server-online-belum-aktif.invalid"
	klien._pasang_sesi({"username": "akun_b", "sessionToken": "token-b", "expiresAt": 0})
	await get_tree().create_timer(0.4).timeout
	_cek(klien.username == "akun_b" and klien.base_version == -1,
		"unggahan akun lama yang terlambat tidak mengubah versi akun baru")
	klien.queue_free()
	if FileAccess.file_exists(berkas):
		DirAccess.remove_absolute(berkas)

## Server yang selalu bentrok 409 (perangkat lain terus menulis) tidak
## boleh dihujani unggahan tanpa jeda: percobaan dibatasi, jedanya
## membesar, lalu dijadwalkan ulang, bukan berputar selamanya.
func _tes_409_berbackoff() -> void:
	var berkas := "user://tes_online_409.bin"
	if FileAccess.file_exists(berkas):
		DirAccess.remove_absolute(berkas)
	var klien = KlienUji.new()
	klien.berkas_sesi = berkas
	klien.kunci_uji = "kunci-uji-409"
	klien.server = "https://uji.local"
	klien.username = "akun_uji"
	klien._token = "token-uji"
	klien.base_version = 1
	var lokal := {"level": 5, "koin": 10}
	klien.ambil_save_lokal = func() -> Dictionary: return lokal
	klien.terapkan_save = func(_d: Dictionary) -> bool: return true
	var put := [0]
	klien.tunda_semua = 0.01
	klien.penangan = func(metode: int, _jalur: String) -> Dictionary:
		if metode == HTTPClient.METHOD_PUT:
			put[0] += 1
			return {"ok": false, "status": 409, "data": {}, "error": "save_bentrok"}
		return {"ok": true, "status": 200,
			"data": {"version": 2, "save": {"level": 1, "koin": 0}}, "error": ""}
	add_child(klien)
	klien.set_process(false)
	klien.skala_jeda_409 = 0.01
	klien._unggah(1)
	await get_tree().create_timer(1.0).timeout
	_cek(OnlineSkrip.jeda_409(1) == 1.0 and OnlineSkrip.jeda_409(2) == 2.0
		and OnlineSkrip.jeda_409(3) == 4.0 and OnlineSkrip.jeda_409(4) == 8.0
		and OnlineSkrip.jeda_409(9) == 8.0,
		"jeda backoff 409 membesar 1 2 4 8 detik lalu berhenti di 8")
	_cek(put[0] >= 2 and put[0] <= 6,
		"bentrok 409 dicoba ulang terbatas, bukan dihujani: %d PUT" % put[0])
	_cek(klien.keadaan_save in ["menunggu", "gagal"] and klien._coba_lagi_pada > Time.get_ticks_msec() / 1000.0,
		"sesudah batas 409 unggahan dijadwalkan ulang, keadaan %s" % klien.keadaan_save)
	klien.queue_free()
	if FileAccess.file_exists(berkas):
		DirAccess.remove_absolute(berkas)

## Polling save tiap detik tidak boleh meng-hash seluruh save tiap kali:
## hash hanya dihitung ulang sesudah Data benar benar disimpan lagi.
func _tes_polling_hash() -> void:
	var klien = KlienUji.new()
	klien.server = "https://server-online-belum-aktif.invalid"
	add_child(klien)
	klien.set_process(false)
	var h1: String = klien._hash_lokal()
	var revisi: int = Data.revisi
	Data.koin += 1    # berubah di ingatan, belum disimpan
	_cek(klien._hash_lokal() == h1 and Data.revisi == revisi,
		"polling memakai hash simpanan selama revisi Data sama")
	Data.simpan()
	_cek(Data.revisi > revisi and klien._hash_lokal() != h1,
		"sesudah Data disimpan hash dihitung ulang dan berubah")
	Data.koin -= 1
	Data.simpan()
	klien.queue_free()

func _tes_server_produksi() -> void:
	var klien = OnlineSkrip.new()
	add_child(klien)
	_cek(not klien.server_belum_aktif() and klien.server == "https://futsal-kampung.go.altare.global",
		"alamat produksi Altare terpasang: " + klien.server)
	klien.server = "https://server-online-belum-aktif.invalid"
	var r := await klien.daftar("pemain_a", "a@contoh.id", "847291")
	_cek(not r["ok"] and String(r["error"]) == "server_belum_aktif",
		"alamat contoh .invalid tetap gagal jujur tanpa pura pura berhasil")
	klien.queue_free()


func _tes_bungkus_biner() -> void:
	var tim := Data.tim_laga(Data.tim)
	var salam := MabarSkrip.bungkus_salam(MabarSkrip.VERSI, tim)
	_cek(salam.size() <= MabarSkrip.B_MAKS, "salam tim muat batas server: %d bait" % salam.size())
	var b := StreamPeerBuffer.new()
	b.data_array = salam
	_cek(b.get_u8() == MabarSkrip.B_SALAM and b.get_u8() == MabarSkrip.VERSI,
		"salam membawa jenis dan versi protokol 10")
	var tim_buka := MabarSkrip.rapikan(MabarSkrip.buka_tim(b))
	_cek(tim_buka["nama"] == tim["nama"] and tim_buka["kode"] == tim["kode"]
		and tim_buka["pemain"][4]["nama"] == tim["pemain"][4]["nama"]
		and tim_buka["pemain"][4]["nomor"] == tim["pemain"][4]["nomor"]
		and tim_buka["jersey"] == tim["jersey"]
		and tim_buka["taktik"] == tim["taktik"] and tim_buka["gocekan"] == tim["gocekan"],
		"tim bolak balik biner utuh: %s %s" % [tim_buka["nama"], tim_buka["kode"]])
	var cfg := {"tim": [tim, tim_buka], "lapangan": "gor", "babak_detik": 180.0, "tim_tamu": 1, "bola": 3}
	var mulai := MabarSkrip.bungkus_mulai(cfg)
	_cek(mulai.size() <= MabarSkrip.B_MAKS, "isi laga dua tim muat batas server: %d bait" % mulai.size())
	var b2 := StreamPeerBuffer.new()
	b2.data_array = mulai
	b2.get_u8()
	var cfg_buka := MabarSkrip.buka_mulai(b2)
	_cek(cfg_buka["lapangan"] == "gor" and cfg_buka["tim_tamu"] == 1 and cfg_buka["bola"] == 3
		and absf(float(cfg_buka["babak_detik"]) - 180.0) < 0.01
		and cfg_buka["tim"][0]["nama"] == tim["nama"],
		"isi laga bolak balik biner utuh")
	var b3 := StreamPeerBuffer.new()
	b3.data_array = MabarSkrip.bungkus_tombol("tendang", true, 0.5)
	b3.get_u8()
	_cek(MabarSkrip.buka_tombol(b3) == ["tendang", true, 0.5], "tombol bolak balik biner")
	var b4 := StreamPeerBuffer.new()
	b4.data_array = MabarSkrip.bungkus_stik(Vector2(0.5, -0.25), true, Vector2(0.3, 1.2))
	b4.get_u8()
	var stik := MabarSkrip.buka_stik(b4)
	_cek(stik[0].is_equal_approx(Vector2(0.5, -0.25)) and stik[1] and stik[2].is_equal_approx(Vector2(0.3, 1.2)),
		"stik dan bidikan bolak balik biner")
	var kabar := MabarSkrip.bungkus_kabar(12.5, "gol", [0, Vector3(1, 2, 3), "Asep"])
	_cek(kabar.size() <= MabarSkrip.B_MAKS and MabarSkrip.buka_kabar(kabar)[1] == "gol",
		"kabar laga bolak balik biner: %d bait" % kabar.size())
	_cek(MabarSkrip.buka_kabar(MabarSkrip.bungkus_kabar(1.0, "chat_bebas", ["halo"])).is_empty(),
		"kabar laga di luar daftar ditolak, chat hanya lewat jalur tersaring server")
	_cek(Chat.teks_pemberitahuan("chat_ditahan", {}).contains("ditahan")
		and Chat.teks_pemberitahuan("chat_terlalu_cepat", {"tungguDetik": 3}).contains("3 detik")
		and Chat.teks_pemberitahuan("chat_dibisukan", {}).contains("dibisukan")
		and Chat.teks_pemberitahuan("chat_dibatasi", {}).contains("ranked")
		and Chat.teks_pemberitahuan("chat_aturan_belum_disetujui", {}).contains("aturan"),
		"pemberitahuan chat generik Bahasa Indonesia tanpa pola saringan")
	var aturan_gabung := ""
	for bagian in Chat.teks_aturan():
		aturan_gabung += String(bagian[0]) + " " + String(bagian[1]) + " "
	_cek(aturan_gabung.contains("bahasa daerah") and aturan_gabung.contains("SARA")
		and aturan_gabung.contains("jual beli akun") and aturan_gabung.contains("menyamar")
		and aturan_gabung.contains("Lapor") and aturan_gabung.contains("Blokir")
		and aturan_gabung.contains("tidak pernah meminta kata sandi"),
		"teks aturan ringkas memuat boleh, dilarang, akibat, lapor blokir, jaga akun")
	_cek(OnlineSkrip.pesan_galat("akun_dinonaktifkan").contains("dinonaktifkan")
		and OnlineSkrip.pesan_galat("pesan_ditahan").contains("ditahan"),
		"pesan galat akun dinonaktifkan dan pesan ditahan jelas")
	_cek(MabarSkrip.buka_tim(StreamPeerBuffer.new()).is_empty(),
		"kiriman tim kosong ditolak tanpa error")

## Versi Google Play: update tidak boleh mengarah ke unduhan web, dan angka versinya terpisah.
func _uji_play() -> void:
	var o := KlienUji.new()
	o.platform_uji = "mobile"
	o.update_web = {"terbaru": "99.0.0", "minimum": "99.0.0", "android": "https://contoh.id/a.apk"}
	o._segar_update()
	_cek(o.wajib_update and o.tautan_update() == "https://contoh.id/a.apk", "versi web: update dari web")
	OnlineSkrip.play_uji = true
	o._segar_update()
	_cek(not o.wajib_update and not o.ada_update, "versi Play: angka versi web tidak mengunci pemain Play")
	_cek(o.tautan_update() == OnlineSkrip.PLAY and OnlineSkrip.tempat_unduh() == "Google Play", "versi Play: update membuka Play Store")
	_cek(not "haqstudio" in OnlineSkrip.pesan_galat("versi_beda"), "versi Play: pesan beda versi tidak menyuruh unduh di web")
	o.update_web["play"] = {"terbaru": "99.0.0", "minimum": "99.0.0"}
	o._segar_update()
	_cek(o.wajib_update and o.ada_update, "versi Play: wajib update lewat angka Play")
	OnlineSkrip.play_uji = false
	o.free()
