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
var _chat_mentah_semua: Array = []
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

## Klien chat global mentah untuk akun kedua, karena autoload Chat hanya
## satu. Pesan masuk dikumpulkan di dict["masuk"].
func _chat_mentah(token: String) -> Dictionary:
	var ws := WebSocketPeer.new()
	ws.inbound_buffer_size = 65536
	var d := {"ws": ws, "masuk": [], "auth": false, "token": token}
	ws.connect_to_url(server.replace("http://", "ws://") + "/v1/ws/chat")
	_chat_mentah_semua.append(d)
	return d

func _process(_dt: float) -> void:
	for d in _chat_mentah_semua:
		var ws: WebSocketPeer = d["ws"]
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN and not d["auth"]:
			d["auth"] = true
			ws.send_text(JSON.stringify({"type": "auth", "sessionToken": d["token"]}))
		while ws.get_available_packet_count() > 0:
			var paket := ws.get_packet()
			if ws.was_string_packet():
				var isi = JSON.parse_string(paket.get_string_from_utf8())
				if typeof(isi) == TYPE_DICTIONARY:
					d["masuk"].append(isi)

func _admin(jalur: String, token: String, badan := {}) -> Dictionary:
	var req := HTTPRequest.new()
	add_child(req)
	req.request(server + jalur, PackedStringArray([
		"Content-Type: application/json", "Authorization: Bearer " + token]),
		HTTPClient.METHOD_POST, JSON.stringify(badan))
	var jawab: Array = await req.request_completed
	req.queue_free()
	return {"status": int(jawab[1])}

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
	r = await ka.status_aturan_chat()
	_cek(r["ok"] and not ka.aturan_chat_disetujui,
		"akun baru belum menyetujui aturan chat")
	r = await ka.setujui_aturan_chat()
	_cek(r["ok"] and ka.aturan_chat_disetujui,
		"persetujuan aturan chat tercatat di server")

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
	r = await kc.setujui_aturan_chat()
	_cek(r["ok"] and kc.aturan_chat_disetujui, "akun teman C menyetujui aturan chat")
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

	# Chat ruang tersaring: normal sampai, kata kasar ditahan di server.
	var chat_tamu := {"isi": []}
	tamu.chat_masuk.connect(func(id: String, username: String, teks: String, _platform: String) -> void:
		chat_tamu["isi"].append([id, username, teks]))
	var chat_tuan := {"isi": []}
	tuan.chat_masuk.connect(func(id: String, username: String, teks: String, _platform: String) -> void:
		chat_tuan["isi"].append([id, username, teks]))
	var pemberitahuan_tamu := {"isi": []}
	tamu.chat_pemberitahuan.connect(func(teks: String) -> void:
		pemberitahuan_tamu["isi"].append(teks))
	_cek(tuan.kirim_chat("halo dari tuan rumah"), "chat ruang tuan rumah terkirim")
	var syarat_chat_tamu := func() -> bool:
		return chat_tamu["isi"].size() >= 1 \
			and chat_tamu["isi"][0][2] == "halo dari tuan rumah" \
			and chat_tamu["isi"][0][1] == username
	_cek(await _tunggu(syarat_chat_tamu),
		"chat ruang sampai ke tamu hanya dengan username pengirim")
	await get_tree().create_timer(0.3).timeout
	tamu.kirim_chat("dasar anjing")
	_cek(await _tunggu(func() -> bool: return pemberitahuan_tamu["isi"].size() >= 1),
		"chat ruang kata kasar ditahan, pengirim diberi tahu generik")
	await get_tree().create_timer(0.3).timeout
	var bocor_ruang := false
	for m in chat_tuan["isi"]:
		if String(m[2]).contains("anjing"):
			bocor_ruang = true
	_cek(not bocor_ruang, "chat ruang tertahan tidak sampai ke tuan rumah")
	tamu.kirim_chat("siap main yang sopan")
	var syarat_chat_tuan := func() -> bool:
		for m in chat_tuan["isi"]:
			if String(m[2]) == "siap main yang sopan":
				return true
		return false
	_cek(await _tunggu(syarat_chat_tuan),
		"chat ruang tamu yang sopan sampai ke tuan rumah")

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

	# Chat global: autoload Chat sebagai akun A, klien mentah sebagai C.
	Online.server = server
	Online.username = username
	Online.aturan_chat_disetujui = true
	Chat._aturan_diketahui = true
	Online._token = ka.token_sesi()
	Chat.buka()
	var mentah_c := _chat_mentah(kc.token_sesi())
	var syarat_sambung := func() -> bool:
		return Chat.status.contains("Tersambung") and mentah_c["masuk"].size() >= 1
	_cek(await _tunggu(syarat_sambung),
		"chat global tersambung dan riwayat diterima dua klien")
	Chat.kirim("halo semua dari chat global")
	var syarat_global := func() -> bool:
		for m in mentah_c["masuk"]:
			if String(m.get("type", "")) == "chat" and String(m.get("teks", "")) == "halo semua dari chat global":
				return String(m.get("username", "")) == username and not m.has("email")
		return false
	_cek(await _tunggu(syarat_global),
		"pesan chat global tampil ke pemain lain hanya dengan username")
	var id_global := ""
	for m in mentah_c["masuk"]:
		if String(m.get("teks", "")) == "halo semua dari chat global":
			id_global = String(m.get("id", ""))
	await get_tree().create_timer(0.3).timeout
	Chat.kirim("hubungi 081234567890 ya")
	var syarat_ditahan := func() -> bool:
		for m in Chat.pesan:
			if bool(m.get("sistem", false)) and String(m.get("teks", "")).contains("ditahan"):
				return true
		return false
	_cek(await _tunggu(syarat_ditahan),
		"nomor HP di chat global ditahan, pengirim diberi tahu generik")
	await get_tree().create_timer(0.3).timeout
	var bocor := false
	for m in mentah_c["masuk"]:
		if String(m.get("teks", "")).contains("081234567890"):
			bocor = true
	_cek(not bocor, "pesan tertahan tidak tampil ke pemain lain")
	r = await kc.lapor_pesan(id_global)
	_cek(r["ok"], "lapor pesan chat global tercatat")
	r = await kc.blokir_pemain(username)
	_cek(r["ok"], "blokir pemain diterima server")
	r = await kc.daftar_blokir()
	_cek(r["ok"] and username in r["data"].get("blocked", []),
		"daftar blokir memuat pemain yang diblokir")
	r = await kc.buka_blokir(username)
	_cek(r["ok"], "blokir dibuka lagi")
	var token_admin := OS.get_environment("FUTSAL_ADMIN_UJI")
	if token_admin != "":
		var jawab_admin := await _admin("/v1/admin/mute", "token-salah-uji",
			{"username": "teman_" + unik, "menit": 5})
		_cek(jawab_admin["status"] == 401, "token admin salah ditolak")
		jawab_admin = await _admin("/v1/admin/mute", token_admin,
			{"username": "teman_" + unik, "menit": 5})
		_cek(jawab_admin["status"] == 200, "token admin benar bisa membisukan")
		jawab_admin = await _admin("/v1/admin/unmute", token_admin,
			{"username": "teman_" + unik})
		_cek(jawab_admin["status"] == 200, "admin membuka bisu lagi")
	# Teman: undang pakai username, harus diterima dulu, status online,
	# chat teman tersaring, undang ke ruang, tolak, dan blokir memutus.
	var nama_teman := "teman_" + unik
	r = await ka.undang_teman(nama_teman)
	_cek(r["ok"] and String(r["data"].get("status", "")) == "menunggu",
		"undangan teman terkirim dan menunggu diterima")
	r = await kc.daftar_teman()
	_cek(r["ok"] and r["data"].get("undanganMasuk", []).size() == 1
		and String(r["data"]["undanganMasuk"][0].get("username", "")) == username
		and not JSON.stringify(r["data"]).contains("@contoh.id"),
		"undangan masuk tampil hanya dengan username, tanpa email")
	var syarat_kabar_undang := func() -> bool:
		for m in mentah_c["masuk"]:
			if String(m.get("type", "")) == "undangan_teman" and String(m.get("dari", "")) == username:
				return true
		return false
	_cek(await _tunggu(syarat_kabar_undang), "kabar undangan teman sampai ke penerima")
	r = await kc.jawab_undangan_teman(username, true)
	_cek(r["ok"], "undangan teman diterima")
	r = await ka.daftar_teman()
	_cek(r["ok"] and r["data"].get("teman", []).size() == 1
		and String(r["data"]["teman"][0].get("username", "")) == nama_teman
		and bool(r["data"]["teman"][0].get("online", false)),
		"daftar teman memuat teman yang sedang online")
	Chat._muat_teman()
	_cek(await _tunggu(func() -> bool: return Chat._adalah_teman(nama_teman)),
		"panel teman klien A memuat teman baru")
	await get_tree().create_timer(0.3).timeout
	_cek(Chat.kirim_teman(nama_teman, "halo teman dari chat teman"), "chat teman terkirim")
	var syarat_chat_teman := func() -> bool:
		for m in mentah_c["masuk"]:
			if String(m.get("type", "")) == "chat_teman" and String(m.get("teks", "")) == "halo teman dari chat teman":
				return String(m.get("dari", "")) == username and not m.has("email")
		return false
	_cek(await _tunggu(syarat_chat_teman), "chat teman sampai hanya dengan username pengirim")
	mentah_c["ws"].send_text(JSON.stringify({"type": "chat_teman", "ke": username,
		"teks": "halo juga dari teman"}))
	var syarat_balas_teman := func() -> bool:
		for m in Chat.chat_teman.get(nama_teman, []):
			if String(m.get("teks", "")) == "halo juga dari teman":
				return true
		return false
	_cek(await _tunggu(syarat_balas_teman), "balasan chat teman masuk ke panel klien A")
	await get_tree().create_timer(0.3).timeout
	Chat.kirim_teman(nama_teman, "dasar anjing")
	var syarat_teman_ditahan := func() -> bool:
		for m in Chat.chat_teman.get(nama_teman, []):
			if bool(m.get("sistem", false)) and String(m.get("teks", "")).contains("ditahan"):
				return true
		return false
	_cek(await _tunggu(syarat_teman_ditahan), "chat teman kata kasar ditahan saringan yang sama")
	await get_tree().create_timer(0.3).timeout
	var bocor_teman := false
	for m in mentah_c["masuk"]:
		if String(m.get("teks", "")).contains("anjing"):
			bocor_teman = true
	_cek(not bocor_teman, "chat teman tertahan tidak sampai ke teman")

	# Tolak undangan teman dari akun keempat.
	var d := _klien("d", _save_uji(10, "Tim Uji D"))
	var kd = d["klien"]
	var baris_d := _baris_surat()
	r = await kd.daftar("asing_" + unik, "asing" + unik + "@contoh.id", pin)
	var kode_d := await _kode_dari_surat("asing" + unik + "@contoh.id", baris_d)
	r = await kd.verifikasi("asing_" + unik, kode_d)
	_cek(r["ok"], "akun keempat terverifikasi untuk uji tolak")
	r = await kd.undang_teman(username)
	_cek(r["ok"], "akun keempat mengundang A jadi teman")
	r = await ka.jawab_undangan_teman("asing_" + unik, false)
	_cek(r["ok"], "undangan teman ditolak A")
	r = await kd.daftar_teman()
	_cek(r["ok"] and r["data"].get("undanganKeluar", []).is_empty()
		and r["data"].get("teman", []).is_empty(),
		"undangan yang ditolak hilang dan tidak jadi teman")

	# Undang teman online ke ruang kode: tolak dulu, lalu terima dan gabung.
	r = await ka.buat_ruang()
	_cek(r["ok"], "ruang kode baru dibuat untuk undangan teman")
	var kode_undang := String(r["data"].get("code", ""))
	r = await ka.undang_ke_ruang(nama_teman, kode_undang)
	_cek(r["ok"], "teman online diundang ke ruang")
	var id_undangan := ""
	var syarat_undang_ruang := func() -> bool:
		for m in mentah_c["masuk"]:
			if String(m.get("type", "")) == "undangan_ruang" and String(m.get("dari", "")) == username:
				return not m.has("code")
		return false
	_cek(await _tunggu(syarat_undang_ruang),
		"kartu undangan ruang sampai tanpa kode ruang di dalamnya")
	for m in mentah_c["masuk"]:
		if String(m.get("type", "")) == "undangan_ruang":
			id_undangan = String(m.get("id", ""))
	r = await kc.jawab_undangan_ruang(id_undangan, false)
	_cek(r["ok"], "undangan ruang ditolak teman")
	r = await ka.undang_ke_ruang(nama_teman, kode_undang)
	_cek(r["ok"], "teman diundang lagi ke ruang yang sama")
	_cek(await _tunggu(func() -> bool:
		var n := 0
		for m in mentah_c["masuk"]:
			if String(m.get("type", "")) == "undangan_ruang":
				n += 1
		return n >= 2), "undangan ruang kedua sampai ke teman")
	for m in mentah_c["masuk"]:
		if String(m.get("type", "")) == "undangan_ruang":
			id_undangan = String(m.get("id", ""))
	r = await kc.jawab_undangan_ruang(id_undangan, true)
	_cek(r["ok"] and String(r["data"].get("code", "")) == kode_undang,
		"undangan ruang diterima, server memberi kode ruang")
	r = await kc.gabung_ruang(String(r["data"].get("code", "")))
	_cek(r["ok"], "teman gabung ruang lewat kode dari undangan")

	# Blokir memutus pertemanan dua arah.
	r = await kc.blokir_pemain(username)
	_cek(r["ok"], "teman memblokir A")
	r = await ka.daftar_teman()
	_cek(r["ok"] and r["data"].get("teman", []).is_empty(),
		"blokir memutus daftar teman pihak yang diblokir")
	r = await kc.daftar_teman()
	_cek(r["ok"] and r["data"].get("teman", []).is_empty(),
		"blokir memutus daftar teman pihak yang memblokir")
	r = await kc.buka_blokir(username)
	_cek(r["ok"], "blokir dibuka lagi sesudah uji teman")
	Chat.tutup()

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
