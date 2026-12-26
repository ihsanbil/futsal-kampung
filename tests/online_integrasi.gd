extends Node
## Tes integrasi klien Godot melawan server-online lokal sungguhan dengan
## penangkap surat uji (tests/server_uji.mjs). Alur yang dibuktikan:
## daftar, verifikasi kode dari surat uji, masuk klien kedua, save awan
## unggah dan muat, bentrok 409 dan pilihan pemain, buat dan gabung ruang
## kode, biner laga bolak balik, teman keluar.
##
## Jalan:
##   PORT_UJI=3217 SURAT_UJI=/tmp/surat.jsonl DATA_UJI=/tmp/db.json \
##     node tests/server_uji.mjs &
##   FUTSAL_SERVER=http://127.0.0.1:3217 SURAT_UJI=/tmp/surat.jsonl \
##     godot --headless --path . res://tests/online_integrasi.tscn

const OnlineSkrip = preload("res://scripts/online.gd")
const MabarSkrip = preload("res://scripts/mabar.gd")

var salah := 0
var server := ""
var surat_path := ""

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _tunggu(syarat: Callable, maks_detik := 10.0) -> bool:
	var mulai := Time.get_ticks_msec()
	while Time.get_ticks_msec() - mulai < int(maks_detik * 1000.0):
		if syarat.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return syarat.call()

func _kode_dari_surat(email: String, sesudah_baris: int) -> String:
	# Tunggu surat baru untuk email ini, ambil kode enam digitnya.
	var mulai := Time.get_ticks_msec()
	while Time.get_ticks_msec() - mulai < 10000:
		if FileAccess.file_exists(surat_path):
			var baris := FileAccess.get_file_as_string(surat_path).split("\n", false)
			for i in range(sesudah_baris, baris.size()):
				var d = JSON.parse_string(baris[i])
				if typeof(d) == TYPE_DICTIONARY and String(d.get("to", "")) == email:
					var teks := String(d.get("text", ""))
					var jalan := ""
					for c in teks + " ":
						if c >= "0" and c <= "9":
							jalan += c
						else:
							if jalan.length() == 6:
								return jalan
							jalan = ""
		await get_tree().create_timer(0.1).timeout
	return ""

func _baris_surat() -> int:
	if not FileAccess.file_exists(surat_path):
		return 0
	return FileAccess.get_file_as_string(surat_path).split("\n", false).size()

func _klien(nama: String, save_awal: Dictionary) -> Dictionary:
	var penampung := {"save": save_awal.duplicate(true)}
	var klien = OnlineSkrip.new()
	klien.server = server
	klien.berkas_sesi = "user://tes_integrasi_%s.bin" % nama
	klien.kunci_uji = "kunci-integrasi-" + nama
	if FileAccess.file_exists(klien.berkas_sesi):
		DirAccess.remove_absolute(klien.berkas_sesi)
	klien.ambil_save_lokal = func() -> Dictionary: return penampung["save"]
	klien.terapkan_save = func(d: Dictionary) -> bool:
		penampung["save"] = d.duplicate(true)
		return true
	add_child(klien)
	return {"klien": klien, "penampung": penampung}

func _save_uji(koin: int, nama_tim: String) -> Dictionary:
	return {"versi": 2, "tim": {"id": "kamu", "nama": nama_tim, "kode": "UJI",
		"jersey": "c8102e", "pemain": [{"nama": "Joko", "nomor": 1}]},
		"koin": koin, "karier": {"tingkat": 1, "fase": "grup"}, "misi": {}, "rekor": {},
		"warna_terbuka": [], "tingkat_terbuka": 1, "juara": [], "level": 3, "xp": 10,
		"runtun": 0, "jurus": [], "bintang": {"0": 3}, "klub": {}, "legenda": {}}

func _ready() -> void:
	server = OS.get_environment("FUTSAL_SERVER")
	surat_path = OS.get_environment("SURAT_UJI")
	if server == "" or surat_path == "":
		print("GAGAL FUTSAL_SERVER dan SURAT_UJI wajib diisi, lihat kepala berkas ini")
		get_tree().quit(1)
		return
	await _jalan()
	print("ONLINE INTEGRASI: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)

func _jalan() -> void:
	var unik := str(int(Time.get_unix_time_from_system()) % 100000)
	var username := "uji_" + unik
	var email := "uji" + unik + "@contoh.id"
	var pin := "84729163"
	var a := _klien("a", _save_uji(1234, "Tim Uji A"))
	var b := _klien("b", _save_uji(50, "Tim Uji B"))
	var ka = a["klien"]
	var kb = b["klien"]

	# Daftar: akun belum aktif, belum bisa masuk sebelum verifikasi.
	var baris0 := _baris_surat()
	var r: Dictionary = await ka.daftar(username, email, pin)
	_cek(r["ok"] and bool(r["data"].get("mailSent", false)) and not ka.sudah_masuk(),
		"daftar diterima, surat uji terkirim, belum ada sesi")
	r = await ka.masuk(username, pin)
	_cek(not r["ok"] and String(r["error"]) == "email_belum_terverifikasi",
		"masuk sebelum verifikasi ditolak email_belum_terverifikasi")
	var kode := await _kode_dari_surat(email, baris0)
	_cek(kode.length() == 6, "kode verifikasi terbaca dari penangkap surat uji")
	r = await ka.verifikasi(username, "000000" if kode != "000000" else "111111")
	_cek(not r["ok"] and String(r["error"]) == "kode_tidak_sah", "kode salah ditolak")
	r = await ka.verifikasi(username, kode)
	_cek(r["ok"] and ka.sudah_masuk(), "verifikasi kode uji mengaktifkan dan memberi sesi")

	# Save awan: server kosong, save lokal A diunggah sebagai versi pertama.
	_cek(await _tunggu(func() -> bool: return ka.keadaan_save == "tersinkron" and ka.base_version == 1),
		"save lokal klien A terunggah versi 1, keadaan %s" % ka.keadaan_save)

	# Klien kedua masuk akun sama: save lokalnya beda, jadi ditanya dulu.
	r = await kb.masuk(username, pin)
	_cek(r["ok"] and kb.sudah_masuk(), "klien B masuk akun yang sama")
	_cek(await _tunggu(func() -> bool: return kb.keadaan_save == "bentrok"),
		"klien B save lokal beda dari server: bentrok ditanyakan, tidak ditimpa diam diam")
	kb.pilih_bentrok(true)
	_cek(await _tunggu(func() -> bool: return kb.keadaan_save == "tersinkron"),
		"klien B memilih save server")
	_cek(int(b["penampung"]["save"]["koin"]) == 1234
		and String(b["penampung"]["save"]["tim"]["nama"]) == "Tim Uji A",
		"save klien A termuat utuh di klien B")

	# B progres, unggah. A mengunggah dari versi basi: 409 lalu ditanya.
	b["penampung"]["save"]["koin"] = 1400
	kb.unggah_sekarang()
	_cek(await _tunggu(func() -> bool: return kb.keadaan_save == "tersinkron" and kb.base_version == 2),
		"progres klien B terunggah versi 2")
	a["penampung"]["save"]["koin"] = 1300
	ka.unggah_sekarang()
	_cek(await _tunggu(func() -> bool: return ka.keadaan_save == "bentrok"),
		"unggahan basi klien A kena bentrok 409 dan ditanyakan ke pemain")
	_cek(int(a["penampung"]["save"]["koin"]) == 1300, "save lokal A tidak hilang selama bentrok")
	ka.pilih_bentrok(true)
	_cek(await _tunggu(func() -> bool: return ka.keadaan_save == "tersinkron" and int(a["penampung"]["save"]["koin"]) == 1400),
		"klien A memilih save server versi 2")

	# Ruang kode: A buat, C gabung (akun berbeda, satu akun satu ruang).
	var c := _klien("c", _save_uji(10, "Tim Uji C"))
	var kc = c["klien"]
	var baris_c := _baris_surat()
	r = await kc.daftar("teman_" + unik, "teman" + unik + "@contoh.id", pin)
	_cek(r["ok"], "akun teman C terdaftar")
	var kode_c := await _kode_dari_surat("teman" + unik + "@contoh.id", baris_c)
	r = await kc.verifikasi("teman_" + unik, kode_c)
	_cek(r["ok"] and kc.sudah_masuk(), "akun teman C terverifikasi dan masuk")
	var tuan = MabarSkrip.new()
	var tamu = MabarSkrip.new()
	add_child(tuan)
	add_child(tamu)
	r = await ka.buat_ruang()
	_cek(r["ok"] and String(r["data"].get("code", "")).length() == 6,
		"ruang kode dibuat, kode enam digit diterima")
	var kode_ruang := String(r["data"].get("code", ""))
	_cek(tuan.sambung_online("tuan", String(r["data"].get("roomToken", "")), server, ka.token_sesi()),
		"tuan rumah menyambung WebSocket ruang")
	r = await kc.gabung_ruang("000000" if kode_ruang != "000000" else "111111")
	_cek(not r["ok"] and String(r["error"]) == "kode_tidak_ditemukan",
		"kode ruang salah ditolak generik")
	r = await kc.gabung_ruang(kode_ruang)
	_cek(r["ok"], "tamu gabung pakai kode ruang")
	_cek(tamu.sambung_online("tamu", String(r["data"].get("roomToken", "")), server, kc.token_sesi()),
		"tamu menyambung WebSocket ruang")
	_cek(await _tunggu(func() -> bool: return tuan.ada_teman() and tamu.ada_teman()),
		"salam versi 10 dan terima bolak balik, dua duanya berpasangan: tim teman %s"
			% String(tuan.teman_tim.get("nama", "")))

	var potret_diterima := {"isi": PackedByteArray()}
	tamu.potret.connect(func(isi: PackedByteArray) -> void: potret_diterima["isi"] = isi)
	var potret_uji := PackedByteArray()
	potret_uji.resize(201)
	for i in potret_uji.size():
		potret_uji[i] = i % 251
	tuan.siaran = true
	tuan.kirim_potret(potret_uji)
	_cek(await _tunggu(func() -> bool: return potret_diterima["isi"] == potret_uji),
		"potret biner 201 bait diteruskan server apa adanya ke tamu")

	var tombol_diterima := {"isi": []}
	tuan.tombol.connect(func(n: String, turun: bool, lama: float) -> void:
		tombol_diterima["isi"] = [n, turun, lama])
	tamu.kirim_stik(Vector3(0.5, 0, -0.25), true, Vector2(0.3, 1.2))
	tamu.kirim_tombol("tendang", true, 0.5)
	_cek(await _tunggu(func() -> bool: return tombol_diterima["isi"] == ["tendang", true, 0.5] and tuan.stik_tamu.is_equal_approx(Vector3(0.5, 0, -0.25)) and tuan.lari_tamu),
		"stik dan tombol tamu sampai ke tuan rumah")

	var kabar_diterima := {"isi": []}
	tamu.kabar_masuk.connect(func(t: float, jenis: String, isi: Array) -> void:
		kabar_diterima["isi"] = [t, jenis, isi])
	tuan.jam = 42.0
	tuan.kabar("pesan", ["Gol!", Color.WHITE, 2.0])
	_cek(await _tunggu(func() -> bool: return kabar_diterima["isi"].size() == 3 and kabar_diterima["isi"][1] == "pesan"),
		"kabar laga tuan rumah sampai ke tamu")

	var mulai_diterima := {"cfg": {}}
	tamu.mulai.connect(func(cfg: Dictionary) -> void: mulai_diterima["cfg"] = cfg)
	var tim := Data.tim_laga(Data.tim)
	tuan.mulai_laga({"tim": [tim, tuan.teman_tim], "lapangan": "gor",
		"babak_detik": 180.0, "tim_tamu": 1, "bola": 0})
	_cek(await _tunggu(func() -> bool: return not mulai_diterima["cfg"].is_empty() and mulai_diterima["cfg"]["lapangan"] == "gor"),
		"isi laga mulai sampai ke tamu lewat ruang kode")

	var putus_tuan := {"sebab": ""}
	tuan.putus.connect(func(sebab: String) -> void: putus_tuan["sebab"] = sebab)
	tamu.tutup()
	_cek(await _tunggu(func() -> bool: return String(putus_tuan["sebab"]) != ""),
		"tamu keluar, tuan rumah diberi tahu: " + String(putus_tuan["sebab"]))
	tuan.tutup()

	# Lupa PIN lewat surat uji, PIN lama mati, sesi lama dicabut.
	var baris1 := _baris_surat()
	r = await kb.lupa(email)
	_cek(r["ok"], "lupa PIN menjawab ok generik")
	var kode_reset := await _kode_dari_surat(email, baris1)
	_cek(kode_reset.length() == 6, "kode reset terbaca dari penangkap surat uji")
	r = await kb.reset(email, kode_reset, "91827364")
	_cek(r["ok"] and kb.sudah_masuk(), "reset PIN memberi sesi baru")
	r = await ka.masuk(username, pin)
	_cek(not r["ok"] and String(r["error"]) == "username_atau_pin_salah",
		"PIN lama mati sesudah reset")
	ka.unggah_sekarang()
	_cek(await _tunggu(func() -> bool: return not ka.sudah_masuk()),
		"sesi lama klien A dicabut sesudah reset")

	# Hapus akun uji sesudahnya.
	r = await kb.hapus_akun("91827364")
	_cek(r["ok"] and not kb.sudah_masuk(), "akun uji terhapus")
