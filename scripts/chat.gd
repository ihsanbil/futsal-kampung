extends CanvasLayer
## Chat global, teman, dan chat teman FUTSAL 27 dalam satu panel kiri.
## Hanya akun email terverifikasi yang sudah masuk yang bisa membaca dan
## menulis; nama tampil username saja, email tidak pernah tampil. Aturan
## chat docs/ATURAN-CHAT.md ditampilkan sebelum pertama kali menulis dan
## persetujuannya tercatat di server per akun; tombol Aturan berikon
## membuka aturan lagi kapan pun. Semua pesan lewat saringan server yang
## sama. Chat teman hanya antar
## teman yang saling menerima undangan, tidak ada chat pribadi dengan
## orang asing. Sambungan sosial tetap hidup selama akun masuk supaya
## status online teman, undangan teman, dan kartu undangan ruang sampai
## walau panel tertutup. Panel dibuka tutup tanpa mengganggu laga.

signal minta_masuk
signal undangan_ruang_diterima(kode: String)
signal pemberitahuan(teks: String)

const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")
const MAKS_TAMPIL := 100
const MAKS_KARAKTER := 200

var terbuka := false
var mode := "global"            # global, teman, chat_teman
var pesan: Array = []           # chat global {id, username, teks, sistem}
var diblokir := {}              # username -> true, cermin daftar blokir server
var status := ""
var teman: Array = []           # {username, online}
var undangan_masuk: Array = []  # {username}
var undangan_keluar: Array = [] # {username}
var chat_teman := {}            # username -> Array pesan seperti pesan global
var belum_dibaca := {}          # username -> jumlah pesan teman belum dibaca
var teman_aktif := ""           # lawan chat teman yang sedang dibuka
var kode_undang_ruang := ""     # terisi saat memilih teman untuk ruang kode
var status_teman := ""
var aturan_terbuka := false     # panel aturan menggantikan daftar pesan
var _aturan_diketahui := false  # status persetujuan sudah ditanya ke server

var _ws: WebSocketPeer = null
var _auth := false
var _ping_t := 0.0
var _sambung_lagi_t := -1.0
var _foto := false              # contoh untuk foto layar, tanpa jaringan
var _username_tersambung := ""
var _memuat_teman := false
var _undangan_ruang: Array = [] # antre kartu {id, dari, kedaluwarsa}
var _akar: Control
var _judul_label: Label
var _tab_global: Button
var _tab_teman: Button
var _aturan_label: Label
var _daftar: VBoxContainer
var _gulung: ScrollContainer
var _baris_tambah: HBoxContainer
var _isian_teman: LineEdit
var _baris_kirim: HBoxContainer
var _isian: LineEdit
var _status_label: Label
var _tombol_masuk: Button
var _tombol_aturan: Button
var _tombol_kirim: Button
var _bilah: Button
var _bilah_lencana: Panel
var _bilah_lencana_teks: Label
var _bilah_boleh := false   # bilah hanya di beranda atau lobi
var _kartu: PanelContainer
var _kartu_label: Label
var _kartu_sisa: Label

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bangun()
	_akar.visible = false
	_kartu.visible = false
	Online.sesi_berakhir.connect(func() -> void:
		_putus()
		_bersihkan_sesi()
		if terbuka:
			_segar())
	Online.status_berubah.connect(_status_online_berubah)
	if Online.sudah_masuk() and not Online.server_belum_aktif():
		_sambung.call_deferred()
		_muat_teman.call_deferred()

func _bersihkan_sesi() -> void:
	pesan.clear()
	diblokir.clear()
	teman.clear()
	undangan_masuk.clear()
	undangan_keluar.clear()
	chat_teman.clear()
	belum_dibaca.clear()
	teman_aktif = ""
	kode_undang_ruang = ""
	_undangan_ruang.clear()
	aturan_terbuka = false
	_aturan_diketahui = false
	_username_tersambung = ""
	_segar_kartu()
	_segar_bilah()

func _status_online_berubah() -> void:
	if _foto:
		return
	if Online.sudah_masuk() and not Online.server_belum_aktif():
		if _username_tersambung != Online.username:
			_username_tersambung = Online.username
			_sambung()
			_muat_blokir()
			_muat_teman()
			_muat_aturan()
	else:
		_putus()
		if _username_tersambung != "":
			_bersihkan_sesi()
			if terbuka:
				_segar()

# ------------------------------------------------------------------ buka tutup
func bilah_tampil(boleh: bool) -> void:
	_bilah_boleh = boleh
	_segar_bilah()

func _jumlah_lencana() -> int:
	var n := undangan_masuk.size()
	for u in belum_dibaca:
		n += int(belum_dibaca[u])
	return n

func _segar_bilah() -> void:
	if _bilah == null:
		return
	_bilah.visible = _bilah_boleh and not terbuka
	var lencana := _jumlah_lencana()
	var teks := "Chat global: masuk akun dulu untuk ngobrol"
	if Online.sudah_masuk() or _foto:
		teks = "Chat global: ketuk untuk ngobrol"
	for m in pesan:
		if not bool(m.get("sistem", false)):
			teks = "%s: %s" % [m["username"], m["teks"]]
	if lencana > 0:
		teks = "Teman: %d undangan/pesan baru" % lencana
	if teks.length() > 52:
		teks = teks.left(49).rsplit(" ", true, 1)[0] + "..."
	_bilah.text = teks
	if _bilah_lencana != null:
		_bilah_lencana.visible = lencana > 0
		_bilah_lencana_teks.text = str(lencana)

func buka(tab := "") -> void:
	if tab in ["global", "teman"]:
		mode = tab
		if tab == "teman":
			teman_aktif = ""
	terbuka = true
	_akar.visible = true
	_segar_bilah()
	_segar()
	if _foto:
		return
	if Online.sudah_masuk() and not Online.server_belum_aktif():
		_sambung()
		_muat_blokir()
		_muat_teman()
		_muat_aturan()

func buka_teman() -> void:
	buka("teman")

## Dari layar ruang kode: pilih teman online untuk diundang ke ruang ini.
func buka_undang_ruang(kode: String) -> void:
	kode_undang_ruang = kode
	status_teman = "Pilih teman online untuk diundang ke ruangmu."
	buka("teman")

func tutup() -> void:
	# Panel tertutup, sambungan sosial tetap hidup untuk undangan dan
	# status online selama akun masuk.
	terbuka = false
	_akar.visible = false
	_segar_bilah()

func _sambung() -> void:
	if _ws != null or not Online.sudah_masuk() or Online.server_belum_aktif() or _foto:
		return
	var url := Online.server
	if url.begins_with("https://"):
		url = "wss://" + url.trim_prefix("https://")
	elif url.begins_with("http://"):
		url = "ws://" + url.trim_prefix("http://")
	else:
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 65536
	_ws.outbound_buffer_size = 65536
	if _ws.connect_to_url(url + "/v1/ws/chat") != OK:
		_ws = null
		status = "Sambungan chat gagal. Periksa internet lalu buka lagi."
		_segar()
		return
	_auth = false
	_ping_t = 0.0
	status = "Menyambung ke chat..."
	_segar()

func _putus() -> void:
	if _ws != null:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.close(1000, "tutup")
		_ws = null
	_auth = false
	_sambung_lagi_t = -1.0

func _muat_blokir() -> void:
	if _foto:
		return
	var r := await Online.daftar_blokir()
	if r["ok"]:
		diblokir.clear()
		for u in r["data"].get("blocked", []):
			diblokir[String(u)] = true
		pesan = pesan.filter(func(m: Dictionary) -> bool:
			return bool(m.get("sistem", false)) or not diblokir.has(String(m.get("username", ""))))
		if terbuka:
			_segar()

## Status persetujuan aturan dari server. Belum menyetujui berarti panel
## aturan tampil sebelum bisa menulis, sesuai docs/ATURAN-CHAT.md.
func _muat_aturan() -> void:
	if _foto or not Online.sudah_masuk() or Online.server_belum_aktif():
		return
	var r := await Online.status_aturan_chat()
	if not r["ok"]:
		return
	_aturan_diketahui = true
	if not Online.aturan_chat_disetujui and terbuka and mode == "global":
		aturan_terbuka = true
	if terbuka:
		_segar()

func _setujui_aturan() -> void:
	if _foto:
		Online.aturan_chat_disetujui = true
		aturan_terbuka = false
		_segar()
		return
	status = "Menyimpan persetujuan aturan..."
	_segar()
	var r := await Online.setujui_aturan_chat()
	if r["ok"]:
		_aturan_diketahui = true
		aturan_terbuka = false
		status = "Terima kasih. Selamat ngobrol yang sopan."
	else:
		status = Online.pesan_galat(String(r["error"]))
	_segar()

func _muat_teman() -> void:
	if _foto or _memuat_teman or not Online.sudah_masuk() or Online.server_belum_aktif():
		return
	_memuat_teman = true
	var r := await Online.daftar_teman()
	_memuat_teman = false
	if not r["ok"]:
		if terbuka and mode != "global":
			status_teman = Online.pesan_galat(String(r["error"]))
			_segar()
		return
	teman = r["data"].get("teman", [])
	undangan_masuk = r["data"].get("undanganMasuk", [])
	undangan_keluar = r["data"].get("undanganKeluar", [])
	if teman_aktif != "" and not _adalah_teman(teman_aktif):
		teman_aktif = ""
		if mode == "chat_teman":
			mode = "teman"
	_segar_bilah()
	if terbuka:
		_segar()

func _adalah_teman(username: String) -> bool:
	for t in teman:
		if String(t.get("username", "")) == username:
			return true
	return false

func _teman_online(username: String) -> bool:
	for t in teman:
		if String(t.get("username", "")) == username:
			return bool(t.get("online", false))
	return false

func _process(dt: float) -> void:
	if _sambung_lagi_t >= 0.0:
		_sambung_lagi_t -= dt
		if _sambung_lagi_t < 0.0 and Online.sudah_masuk():
			_sambung()
	if not _undangan_ruang.is_empty():
		var kini := int(Time.get_unix_time_from_system() * 1000.0)
		var sebelum := _undangan_ruang.size()
		_undangan_ruang = _undangan_ruang.filter(func(u: Dictionary) -> bool:
			return int(u.get("kedaluwarsa", 0)) > kini)
		if _undangan_ruang.size() != sebelum:
			_segar_kartu()
	if _ws == null:
		return
	_ws.poll()
	var keadaan := _ws.get_ready_state()
	if keadaan == WebSocketPeer.STATE_OPEN:
		if not _auth:
			_auth = true
			# Token sesi hanya di pesan auth pertama ke server kita
			# sendiri, tidak masuk URL dan tidak ke pemain lain.
			_ws.send_text(JSON.stringify({"type": "auth", "sessionToken": Online.token_sesi(),
				"aturanChat": true}))
		_ping_t += dt
		if _ping_t >= 20.0:
			_ping_t = 0.0
			_ws.send_text(JSON.stringify({"type": "ping"}))
	if keadaan != WebSocketPeer.STATE_CONNECTING:
		while _ws != null and _ws.get_available_packet_count() > 0:
			var paket := _ws.get_packet()
			if _ws.was_string_packet():
				_terima(paket.get_string_from_utf8())
	if keadaan == WebSocketPeer.STATE_CLOSED and _ws != null:
		_ws = null
		_auth = false
		if Online.sudah_masuk() and not Online.server_belum_aktif():
			status = "Sambungan chat putus. Mencoba lagi..."
			_sambung_lagi_t = 5.0
			_segar()

# ------------------------------------------------------------------ terima pesan
func _terima(teks: String) -> void:
	var d = JSON.parse_string(teks)
	if typeof(d) != TYPE_DICTIONARY:
		return
	match String(d.get("type", "")):
		"riwayat":
			pesan.clear()
			for m in d.get("pesan", []):
				_tambah(m)
			var aturan: Dictionary = d.get("aturan", {}) if d.get("aturan") is Dictionary else {}
			if not aturan.is_empty():
				Online.aturan_chat_versi = int(aturan.get("versi", Online.aturan_chat_versi))
				Online.aturan_chat_disetujui = bool(aturan.get("disetujui", false))
				_aturan_diketahui = true
				if not Online.aturan_chat_disetujui and terbuka and mode == "global":
					aturan_terbuka = true
			status = "Tersambung. Jaga kata kata ya."
		"chat":
			_tambah(d)
		"chat_ditahan", "chat_terlalu_cepat", "chat_dibisukan", "chat_dibatasi", "chat_aturan_belum_disetujui":
			var pemberitahuan := teks_pemberitahuan(String(d.get("type", "")), d)
			var ke := String(d.get("ke", ""))
			if ke != "":
				_tambah_sistem_teman(ke, pemberitahuan)
			else:
				_tambah_sistem(pemberitahuan)
			if String(d.get("type", "")) == "chat_aturan_belum_disetujui":
				Online.aturan_chat_disetujui = false
				_aturan_diketahui = true
				if terbuka:
					aturan_terbuka = true
		"chat_teman":
			_tambah_chat_teman(d)
		"riwayat_teman":
			_pasang_riwayat_teman(String(d.get("username", "")), d.get("pesan", []))
		"chat_teman_ditolak":
			_tambah_sistem_teman(String(d.get("ke", "")),
				"Pesan tidak terkirim. Chat teman hanya untuk teman yang sudah saling menerima.")
			_muat_teman()
		"undangan_teman":
			pemberitahuan.emit("%s mengundangmu jadi teman. Buka panel Teman untuk menjawab."
				% String(d.get("dari", "")))
			_muat_teman()
		"undangan_teman_dijawab":
			pemberitahuan.emit("%s menerima undangan temanmu." % String(d.get("username", ""))
				if bool(d.get("terima", false))
				else "%s belum menerima undangan temanmu." % String(d.get("username", "")))
			_muat_teman()
		"teman_berubah":
			_muat_teman()
		"teman_status":
			for t in teman:
				if String(t.get("username", "")) == String(d.get("username", "")):
					t["online"] = bool(d.get("online", false))
					t["platform"] = String(d.get("platform", ""))
		"undangan_ruang":
			_undangan_ruang.append({"id": String(d.get("id", "")),
				"dari": String(d.get("dari", "")),
				"platform": String(d.get("platform", "")),
				"kedaluwarsa": int(d.get("kedaluwarsa", 0))})
			_segar_kartu()
		"undangan_ruang_dijawab":
			pemberitahuan.emit("%s menerima undangan ruangmu." % String(d.get("username", ""))
				if bool(d.get("terima", false))
				else "%s menolak undangan ruangmu." % String(d.get("username", "")))
			if bool(d.get("terima", false)):
				kode_undang_ruang = ""
		"save_berubah":
			# Server menyatakan save awan berubah di luar perangkat ini
			# (mis. akun GM sesudah deploy server). Aplikasi yang sudah
			# lama terbuka tidak menarik save sendiri selama lokal tidak
			# berubah, jadi dorongan ini yang memicu sinkron ulang.
			Online.sinkron_awal()
		"pong":
			pass
	_segar_bilah()
	if terbuka:
		_segar()

## Pemberitahuan generik dari server. Tidak menyebut kata atau pola yang
## kena saringan, supaya saringan tidak gampang diakali.
static func teks_pemberitahuan(jenis: String, d: Dictionary) -> String:
	match jenis:
		"chat_ditahan":
			return "Pesanmu ditahan dan tidak ditampilkan. Jaga kata kata, jangan kirim tautan, nomor HP, email, atau ajakan pindah aplikasi."
		"chat_terlalu_cepat":
			return "Terlalu cepat. Tunggu %d detik sebelum kirim lagi." % maxi(1, int(d.get("tungguDetik", 2)))
		"chat_dibisukan":
			return "Kamu dibisukan sementara karena spam atau pesan tertahan berulang. Coba lagi nanti."
		"chat_dibatasi":
			return "Akunmu dibatasi dari chat dan ranked karena pelanggaran berat berulang. Mode Seru-seruan tetap bisa dimainkan."
		"chat_aturan_belum_disetujui":
			return "Baca dan setujui aturan chat dulu sebelum menulis."
	return ""

## Teks aturan ringkas di game. Lengkapnya docs/ATURAN-CHAT.md.
static func teks_aturan() -> Array:
	return [
		["BOLEH", "Ngobrol sopan soal game, cari teman main, tanya cara main, rayakan gol, dan bahasa daerah yang sopan."],
		["DILARANG", "Kata kasar, hinaan, perundungan, SARA, konten dewasa, ancaman, spam, tautan, nomor HP, email, alamat, ajakan pindah aplikasi, jual beli akun atau koin, curang, menyamar jadi admin atau HAQ Studio, dan membuka data pribadi orang lain."],
		["AKIBATNYA", "Pesan melanggar ditahan. Spam dan pesan tertahan berulang dibisukan sementara, bisu berikutnya makin lama. Pelanggaran berat berulang membatasi akun dari chat dan ranked."],
		["LAPOR DAN BLOKIR", "Tombol Lapor di bawah pesan mengirim laporan ke pengelola. Tombol Blokir menghentikan pesan, undangan teman, dan undangan ruang dari pemain itu."],
		["JAGA AKUNMU", "Admin tidak pernah meminta kata sandi, PIN, atau kode verifikasi di chat. Yang meminta itu bukan admin, laporkan dan blokir."],
	]

func _tambah(m: Dictionary) -> void:
	var username := String(m.get("username", ""))
	if username == "" or diblokir.has(username):
		return
	var id := String(m.get("id", ""))
	for lama in pesan:
		if id != "" and String(lama.get("id", "")) == id:
			return
	pesan.append({"id": id, "username": username, "platform": String(m.get("platform", "")),
		"teks": String(m.get("teks", "")).left(MAKS_KARAKTER), "sistem": false})
	while pesan.size() > MAKS_TAMPIL:
		pesan.pop_front()

func _tambah_sistem(teks: String) -> void:
	if teks == "":
		return
	pesan.append({"id": "", "username": "", "teks": teks, "sistem": true})
	while pesan.size() > MAKS_TAMPIL:
		pesan.pop_front()

func _daftar_chat_teman(username: String) -> Array:
	if not chat_teman.has(username):
		chat_teman[username] = []
	return chat_teman[username]

func _tambah_sistem_teman(username: String, teks: String) -> void:
	if username == "" or teks == "":
		return
	var daftar := _daftar_chat_teman(username)
	daftar.append({"id": "", "username": "", "teks": teks, "sistem": true})
	while daftar.size() > MAKS_TAMPIL:
		daftar.pop_front()

func _tambah_chat_teman(d: Dictionary) -> void:
	var dari := String(d.get("dari", ""))
	var ke := String(d.get("ke", ""))
	var lawan := ke if dari == Online.username else dari
	if lawan == "" or diblokir.has(dari):
		return
	var daftar := _daftar_chat_teman(lawan)
	var id := String(d.get("id", ""))
	for lama in daftar:
		if id != "" and String(lama.get("id", "")) == id:
			return
	daftar.append({"id": id, "username": dari, "platform": String(d.get("platform", "")),
		"teks": String(d.get("teks", "")).left(MAKS_KARAKTER), "sistem": false})
	while daftar.size() > MAKS_TAMPIL:
		daftar.pop_front()
	if dari != Online.username and not (terbuka and mode == "chat_teman" and teman_aktif == lawan):
		belum_dibaca[lawan] = int(belum_dibaca.get(lawan, 0)) + 1

func _pasang_riwayat_teman(username: String, isi: Array) -> void:
	if username == "":
		return
	var daftar: Array = []
	for m in isi:
		daftar.append({"id": String(m.get("id", "")),
			"username": String(m.get("dari", "")), "platform": String(m.get("platform", "")),
			"teks": String(m.get("teks", "")).left(MAKS_KARAKTER), "sistem": false})
	# Pesan sistem lokal yang belum ada di server tetap di bawah.
	for lama in _daftar_chat_teman(username):
		if bool(lama.get("sistem", false)):
			daftar.append(lama)
	chat_teman[username] = daftar

func _ws_siap() -> bool:
	return _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and _auth

func kirim(teks: String) -> bool:
	var bersih := teks.strip_edges().left(MAKS_KARAKTER)
	if bersih == "":
		return false
	if not _foto and _aturan_diketahui and not Online.aturan_chat_disetujui:
		aturan_terbuka = true
		_segar()
		return false
	if not _ws_siap():
		_tambah_sistem("Chat belum tersambung. Tunggu sebentar lalu coba lagi.")
		_segar()
		return false
	_ws.send_text(JSON.stringify({"type": "chat", "teks": bersih}))
	return true

func kirim_teman(username: String, teks: String) -> bool:
	var bersih := teks.strip_edges().left(MAKS_KARAKTER)
	if bersih == "" or username == "":
		return false
	if not _foto and _aturan_diketahui and not Online.aturan_chat_disetujui:
		aturan_terbuka = true
		_segar()
		return false
	if not _ws_siap():
		_tambah_sistem_teman(username, "Chat belum tersambung. Tunggu sebentar lalu coba lagi.")
		_segar()
		return false
	_ws.send_text(JSON.stringify({"type": "chat_teman", "ke": username, "teks": bersih}))
	return true

func _lapor(m: Dictionary, lawan := "") -> void:
	var r := await Online.lapor_pesan(String(m.get("id", "")))
	var teks := "Laporan terkirim ke pengelola. Terima kasih." if r["ok"] \
		else Online.pesan_galat(String(r["error"]))
	if lawan != "":
		_tambah_sistem_teman(lawan, teks)
	else:
		_tambah_sistem(teks)
	if terbuka:
		_segar()

func _blokir(username: String) -> void:
	diblokir[username] = true
	pesan = pesan.filter(func(m: Dictionary) -> bool:
		return bool(m.get("sistem", false)) or String(m.get("username", "")) != username)
	teman = teman.filter(func(t: Dictionary) -> bool:
		return String(t.get("username", "")) != username)
	undangan_masuk = undangan_masuk.filter(func(t: Dictionary) -> bool:
		return String(t.get("username", "")) != username)
	undangan_keluar = undangan_keluar.filter(func(t: Dictionary) -> bool:
		return String(t.get("username", "")) != username)
	chat_teman.erase(username)
	belum_dibaca.erase(username)
	if teman_aktif == username:
		teman_aktif = ""
		mode = "teman"
	_tambah_sistem("%s diblokir. Pertemanan dan undangannya terputus, pesannya tidak tampil lagi." % username)
	_segar_bilah()
	_segar()
	await Online.blokir_pemain(username)
	_muat_teman()

# ------------------------------------------------------------------ aksi teman
func _undang_teman_dari_isian() -> void:
	var username := _isian_teman.text.strip_edges()
	if username == "":
		return
	if not Online.username_sah(username):
		status_teman = Online.pesan_galat("username_tidak_sah")
		_segar()
		return
	status_teman = "Mengirim undangan ke %s..." % username
	_segar()
	var r := await Online.undang_teman(username)
	if r["ok"]:
		_isian_teman.text = ""
		status_teman = "%s sudah jadi temanmu." % username \
			if String(r["data"].get("status", "")) == "teman" \
			else "Undangan terkirim. %s harus menerima dulu sebelum jadi teman." % username
	else:
		status_teman = Online.pesan_galat(String(r["error"]))
	_muat_teman()
	_segar()

func _jawab_teman(username: String, terima: bool) -> void:
	var r := await Online.jawab_undangan_teman(username, terima)
	status_teman = ("%s sekarang temanmu. Selamat main bareng." % username if terima
		else "Undangan %s ditolak." % username) if r["ok"] \
		else Online.pesan_galat(String(r["error"]))
	_muat_teman()
	_segar()

func _hapus_teman(username: String, batal_undangan := false) -> void:
	var r := await Online.hapus_teman(username)
	status_teman = ("Undangan ke %s dibatalkan." % username if batal_undangan
		else "%s dihapus dari daftar teman." % username) if r["ok"] \
		else Online.pesan_galat(String(r["error"]))
	chat_teman.erase(username)
	belum_dibaca.erase(username)
	_muat_teman()
	_segar()

func _buka_chat_teman(username: String) -> void:
	teman_aktif = username
	mode = "chat_teman"
	belum_dibaca.erase(username)
	_segar_bilah()
	_segar()
	if _ws_siap() and not _foto:
		_ws.send_text(JSON.stringify({"type": "riwayat_teman", "username": username}))

func _undang_ke_ruang(username: String) -> void:
	if kode_undang_ruang == "":
		return
	status_teman = "Mengundang %s ke ruangmu..." % username
	_segar()
	var r := await Online.undang_ke_ruang(username, kode_undang_ruang)
	status_teman = "Undangan ruang terkirim ke %s. Tunggu dia menerima." % username \
		if r["ok"] else Online.pesan_galat(String(r["error"]))
	_segar()

# ------------------------------------------------------------------ kartu undangan ruang
func _segar_kartu() -> void:
	if _kartu == null:
		return
	_kartu.visible = not _undangan_ruang.is_empty()
	if _undangan_ruang.is_empty():
		return
	var u: Dictionary = _undangan_ruang[0]
	var plat := Online.nama_platform(String(u.get("platform", "")))
	_kartu_label.text = "%s (%s) mengundangmu main bareng di ruangnya." % [String(u.get("dari", "")), plat] \
		if plat != "" else "%s mengundangmu main bareng di ruangnya." % String(u.get("dari", ""))
	_kartu_sisa.text = "+%d undangan lain menunggu" % (_undangan_ruang.size() - 1) \
		if _undangan_ruang.size() > 1 else ""
	_kartu_sisa.visible = _undangan_ruang.size() > 1

func _jawab_kartu(terima: bool) -> void:
	if _undangan_ruang.is_empty():
		return
	var u: Dictionary = _undangan_ruang.pop_front()
	_segar_kartu()
	if _foto:
		return
	var r := await Online.jawab_undangan_ruang(String(u.get("id", "")), terima)
	if terima:
		if r["ok"] and String(r["data"].get("code", "")) != "":
			undangan_ruang_diterima.emit(String(r["data"]["code"]))
		else:
			pemberitahuan.emit(Online.pesan_galat(String(r["error"])))

# ------------------------------------------------------------------ tampilan
func _bangun() -> void:
	_akar = Control.new()
	_akar.add_to_group("lapis")      # panel terbuka mengurung fokus stik, kembali menutupnya
	_akar.set_meta("mundur", tutup)
	_akar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_akar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_akar)
	var gelap := ColorRect.new()
	gelap.color = Color(0, 0, 0, 0.45)
	gelap.set_anchors_preset(Control.PRESET_FULL_RECT)
	gelap.mouse_filter = Control.MOUSE_FILTER_STOP
	gelap.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			tutup())
	_akar.add_child(gelap)
	# Panel melebar dari sisi kiri, sama untuk chat global dan teman,
	# supaya tombol utama beranda di tengah dan kanan tetap terlihat.
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 6.0,
		"sudut": [16.0, 16.0, 16.0, 16.0], "tepi": Color(UI.KUNYIT, 0.75), "tebal": 2.0,
		"pijar": 6.0, "atas": Color(0.045, 0.09, 0.14, 0.985),
		"bawah": Color(0.02, 0.045, 0.08, 0.99)}).isian(18, 14))
	p.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	p.anchor_left = 0.0
	p.anchor_right = 0.0
	p.anchor_top = 0.0
	p.anchor_bottom = 1.0
	p.offset_left = 16
	p.offset_right = 476
	p.offset_top = 16
	p.offset_bottom = -16
	_akar.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var kepala := HBoxContainer.new()
	kepala.add_theme_constant_override("separation", 10)
	kepala.add_child(_lingkaran_ikon("chat", UI.KUNYIT, 46))
	_judul_label = UI.judul("CHAT GLOBAL", 28, UI.KAIN)
	_judul_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_judul_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_judul_label.clip_text = true
	kepala.add_child(_judul_label)
	_tombol_aturan = UI.button("Aturan", UI.KUNYIT, Vector2(104, 48), 18)
	_tombol_aturan.text = ""
	_tombol_aturan.custom_minimum_size = Vector2(52, 48)
	_tombol_aturan.tooltip_text = "Aturan chat"
	_tombol_aturan.pressed.connect(func() -> void:
		aturan_terbuka = true
		_segar())
	kepala.add_child(_tombol_aturan)
	var tutup_b := UI.button("Tutup", Color.WHITE, Vector2(104, 48), 18)
	tutup_b.text = ""
	tutup_b.custom_minimum_size = Vector2(52, 48)
	tutup_b.tooltip_text = "Tutup"
	tutup_b.pressed.connect(tutup)
	kepala.add_child(tutup_b)
	v.add_child(kepala)
	var tab_baris := HBoxContainer.new()
	tab_baris.add_theme_constant_override("separation", 8)
	_tab_global = UI.button("Global", UI.KUNYIT, Vector2(0, 48), 19)
	_tab_global.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_global.pressed.connect(func() -> void:
		mode = "global"
		aturan_terbuka = _aturan_diketahui and not Online.aturan_chat_disetujui and not _foto
		_segar())
	tab_baris.add_child(_tab_global)
	_tab_teman = UI.button("Teman", Color.WHITE, Vector2(0, 48), 19)
	_tab_teman.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_teman.pressed.connect(func() -> void:
		mode = "teman"
		teman_aktif = ""
		aturan_terbuka = false
		_segar()
		_muat_teman())
	tab_baris.add_child(_tab_teman)
	v.add_child(tab_baris)
	_aturan_label = UI.label("", 16, UI.SAMAR, false)
	_aturan_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_aturan_label)
	_status_label = UI.label("", 16, UI.KUNYIT, false)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status_label)
	_tombol_masuk = UI.button("Masuk / Daftar", UI.CABAI, Vector2(0, 54), 20)
	_tombol_masuk.pressed.connect(func() -> void:
		tutup()
		minta_masuk.emit())
	v.add_child(_tombol_masuk)
	_baris_tambah = HBoxContainer.new()
	_baris_tambah.add_theme_constant_override("separation", 8)
	_isian_teman = LineEdit.new()
	_isian_teman.max_length = 20
	_isian_teman.placeholder_text = "Username teman"
	_isian_teman.custom_minimum_size = Vector2(0, 52)
	_isian_teman.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.isian(_isian_teman, 19)
	_isian_teman.text_submitted.connect(func(_t: String) -> void: _undang_teman_dari_isian())
	_baris_tambah.add_child(_isian_teman)
	var undang_b := UI.button("Undang", UI.KUNYIT, Vector2(104, 52), 19)
	undang_b.pressed.connect(_undang_teman_dari_isian)
	_baris_tambah.add_child(undang_b)
	v.add_child(_baris_tambah)
	_gulung = ScrollContainer.new()
	_gulung.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gulung.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_gulung)
	_daftar = VBoxContainer.new()
	_daftar.add_theme_constant_override("separation", 8)
	_daftar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gulung.add_child(_daftar)
	_baris_kirim = HBoxContainer.new()
	_baris_kirim.add_theme_constant_override("separation", 8)
	_isian = LineEdit.new()
	_isian.max_length = MAKS_KARAKTER
	_isian.placeholder_text = "Tulis pesan yang sopan..."
	_isian.custom_minimum_size = Vector2(0, 52)
	_isian.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.isian(_isian, 19)
	_isian.text_submitted.connect(func(_t: String) -> void: _kirim_dari_isian())
	_baris_kirim.add_child(_isian)
	_tombol_kirim = UI.button("Kirim", UI.KUNYIT, Vector2(104, 52), 19)
	_tombol_kirim.pressed.connect(_kirim_dari_isian)
	_baris_kirim.add_child(_tombol_kirim)
	v.add_child(_baris_kirim)
	# Bilah chat melayang pojok bawah kiri ala lobi: pesan terakhir
	# bergulir di sini, ketuk untuk membuka panel dari sisi kiri.
	_bilah = UI.button("Chat global", Color.WHITE, Vector2(520, 46), 17)
	_bilah.tooltip_text = "Chat global dan teman"
	_bilah.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bilah.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bilah.anchor_top = 1.0
	_bilah.anchor_bottom = 1.0
	_bilah.offset_left = 40
	_bilah.offset_right = 560
	_bilah.offset_top = -58
	_bilah.offset_bottom = -12
	_bilah.pressed.connect(func() -> void:
		buka("teman" if _jumlah_lencana() > 0 else "global"))
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		var g = Kaca.buat({"miring": 8.0, "sudut": [10.0, 10.0, 10.0, 10.0],
			"tepi": Color(UI.KUNYIT, 0.8), "tebal": 2.0, "pijar": 5.0,
			"atas": Color(0.05, 0.11, 0.17, 0.97), "bawah": Color(0.02, 0.05, 0.09, 0.98)})
		if "pressed" in k or k == "hover":
			g.atas = g.atas.lightened(0.15)
		var sb = g.isian(10, 8)
		sb.content_margin_left = 52
		_bilah.add_theme_stylebox_override(k, sb)
	_bilah_lencana = Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color("ff4d4d")
	ls.set_corner_radius_all(14)
	_bilah_lencana.add_theme_stylebox_override("panel", ls)
	_bilah_lencana.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bilah_lencana.position = Vector2(484, 9)
	_bilah_lencana.size = Vector2(28, 28)
	_bilah_lencana.visible = false
	_bilah_lencana_teks = UI.label("", 16, UI.KAIN, false)
	_bilah_lencana_teks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bilah_lencana_teks.position = Vector2(0, 3)
	_bilah_lencana_teks.size = Vector2(28, 22)
	_bilah_lencana_teks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bilah_lencana.add_child(_bilah_lencana_teks)
	_bilah.add_child(_bilah_lencana)
	add_child(_bilah)
	# Kartu undangan ruang kecil pojok kanan bawah: tidak menutupi layar
	# dan tidak menimpa bilah chat di kiri atau tombol utama di tengah.
	_kartu = UI.panel(UI.KUNYIT, 14, 14)
	_kartu.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_kartu.anchor_left = 1.0
	_kartu.anchor_right = 1.0
	_kartu.anchor_top = 1.0
	_kartu.anchor_bottom = 1.0
	_kartu.offset_left = -380
	_kartu.offset_right = -16
	_kartu.offset_top = -244
	_kartu.offset_bottom = -64
	add_child(_kartu)
	var kv := VBoxContainer.new()
	kv.add_theme_constant_override("separation", 8)
	_kartu.add_child(kv)
	var kartu_kepala := HBoxContainer.new()
	kartu_kepala.add_theme_constant_override("separation", 10)
	kartu_kepala.add_child(_lingkaran_ikon("undang", UI.EMAS, 40))
	var kartu_judul := UI.judul("UNDANGAN MAIN BARENG", 19, UI.KUNYIT)
	kartu_judul.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kartu_kepala.add_child(kartu_judul)
	kv.add_child(kartu_kepala)
	_kartu_label = UI.label("", 19, UI.KAIN, false)
	_kartu_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kv.add_child(_kartu_label)
	_kartu_sisa = UI.label("", 15, UI.SAMAR, false)
	kv.add_child(_kartu_sisa)
	var kartu_baris := HBoxContainer.new()
	kartu_baris.add_theme_constant_override("separation", 8)
	var terima_b := UI.button("Terima", UI.CABAI, Vector2(0, 50), 19)
	terima_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terima_b.pressed.connect(func() -> void: _jawab_kartu(true))
	kartu_baris.add_child(terima_b)
	var tolak_b := UI.button("Tolak", Color.WHITE, Vector2(0, 50), 19)
	tolak_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tolak_b.pressed.connect(func() -> void: _jawab_kartu(false))
	kartu_baris.add_child(tolak_b)
	kv.add_child(kartu_baris)
	_segar_bilah()
	_segar_kartu()

func _kirim_dari_isian() -> void:
	var terkirim := kirim_teman(teman_aktif, _isian.text) if mode == "chat_teman" \
		else kirim(_isian.text)
	if terkirim:
		_isian.text = ""

func _warna_tab(b: Button, aktif: bool) -> void:
	var warna := UI.KUNYIT if aktif else Color.WHITE
	b.add_theme_stylebox_override("normal", UI._tombol_sb(warna, false))
	b.add_theme_stylebox_override("hover", UI._tombol_sb(warna, false))
	b.add_theme_stylebox_override("pressed", UI._tombol_sb(warna, true))
	b.add_theme_stylebox_override("hover_pressed", UI._tombol_sb(warna, true))

func _segar() -> void:
	_segar_bilah()
	if _daftar == null:
		return
	var masuk := Online.sudah_masuk() or _foto
	_judul_label.add_theme_font_size_override("font_size", 23 if aturan_terbuka else 28)
	_judul_label.text = "ATURAN CHAT" if aturan_terbuka \
		else "CHAT GLOBAL" if mode == "global" \
		else "TEMAN" if mode == "teman" else teman_aktif.to_upper()
	_warna_tab(_tab_global, mode == "global")
	_warna_tab(_tab_teman, mode != "global")
	var lencana := _jumlah_lencana()
	_tab_teman.text = "Teman (%d)" % lencana if lencana > 0 else "Teman"
	_aturan_label.text = "Baca dulu ya. Aturan ini menjaga semua pemain, terutama anak." if aturan_terbuka else \
		"Username saja yang tampil. Pesan disaring server, jaga kata kata ya." \
		if mode == "global" else \
		"Tambah teman pakai username. Undangan harus diterima dulu, chat teman disaring server." \
		if mode == "teman" else \
		"Chat hanya dengan temanmu ini. Pesan disaring server, jaga kata kata ya."
	if Online.server_belum_aktif() and not _foto:
		_status_label.text = "Server online belum diaktifkan, jadi chat dan teman belum bisa dipakai."
	elif not masuk:
		_status_label.text = "Chat dan teman hanya untuk akun email terverifikasi. Masuk dulu ya."
	elif aturan_terbuka:
		_status_label.text = "Setujui sekali untuk bisa menulis. Tombol Aturan membuka ini lagi kapan pun." \
			if not Online.aturan_chat_disetujui else "Kamu sudah menyetujui aturan ini."
	elif mode == "global":
		_status_label.text = status
	elif mode == "teman":
		_status_label.text = status_teman
	else:
		_status_label.text = "%s sedang online." % teman_aktif if _teman_online(teman_aktif) \
			else "%s sedang offline. Pesan tampil saat dia membuka chat teman." % teman_aktif
	_tombol_masuk.visible = not masuk and not aturan_terbuka
	_baris_tambah.visible = masuk and mode == "teman" and not aturan_terbuka
	_baris_kirim.visible = masuk and mode != "teman" and not aturan_terbuka
	_isian.placeholder_text = "Tulis pesan untuk %s..." % teman_aktif \
		if mode == "chat_teman" else "Tulis pesan yang sopan..."
	_isian.editable = masuk and (not Online.server_belum_aktif() or _foto) \
		and (not _aturan_diketahui or Online.aturan_chat_disetujui or _foto)
	_tombol_kirim.disabled = not _isian.editable
	for anak in _daftar.get_children():
		anak.queue_free()
	if aturan_terbuka:
		_isi_aturan()
	else:
		match mode:
			"global":
				_isi_global()
			"teman":
				_isi_teman()
			"chat_teman":
				_isi_chat_teman()
	_gulung.set_deferred("scroll_vertical", 0 if aturan_terbuka or mode == "teman" else 100000)

func _label_kosong(teks: String) -> Label:
	var l := UI.label(teks, 17, UI.SAMAR, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Lingkaran warna berisi ikon gelap, bahasa visual yang sama dengan
## kartu kelompok beranda.
func _lingkaran_ikon(ikon: String, warna: Color, d: float) -> Panel:
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.95)
	ls.set_corner_radius_all(d * 0.5)
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.custom_minimum_size = Vector2(d, d)
	lingkaran.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := UI.icon(ikon, int(d * 0.62), Color("10222e"))
	ic.size = Vector2(d * 0.62, d * 0.62)
	ic.position = Vector2(d * 0.19, d * 0.19)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.add_child(ic)
	return lingkaran

## Kartu kaca buram satu isi: pesan, teman, undangan, atau bagian aturan.
func _kotak(aksen: Color) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 6.0,
		"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": Color(aksen, 0.5) if aksen != UI.DAUN else Color(UI.GARIS, 0.8), "tebal": 1.0,
		"atas": Color(0.05, 0.085, 0.13, 0.96),
		"bawah": Color(0.025, 0.055, 0.09, 0.97)}).isian(13, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	return [p, v]

## Avatar lingkaran inisial username dengan titik status online.
func _avatar(username: String, online: bool) -> Panel:
	var warna: Color = [UI.DAUN, UI.KUNYIT, UI.CABAI, Color("b478ff"),
		Color("ff5f9e"), UI.EMAS][absi(hash(username)) % 6]
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.95)
	ls.set_corner_radius_all(21)
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.custom_minimum_size = Vector2(42, 42)
	lingkaran.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var huruf := UI.judul(username.left(1).to_upper(), 21, Color("10222e"))
	huruf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	huruf.position = Vector2(0, 8)
	huruf.size = Vector2(42, 26)
	huruf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.add_child(huruf)
	var titik := Panel.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = UI.DAUN if online else UI.GARIS
	ts.set_corner_radius_all(6)
	ts.border_color = Color(0.02, 0.05, 0.09)
	ts.set_border_width_all(2)
	titik.add_theme_stylebox_override("panel", ts)
	titik.position = Vector2(31, 31)
	titik.size = Vector2(12, 12)
	titik.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.add_child(titik)
	return lingkaran

func _isi_aturan() -> void:
	var rupa := {"BOLEH": ["cek", UI.DAUN], "DILARANG": ["silang", Color("ff5f6e")],
		"AKIBATNYA": ["lonceng", UI.EMAS], "LAPOR DAN BLOKIR": ["lapor", Color("b478ff")],
		"JAGA AKUNMU": ["kunci", UI.KUNYIT]}
	for bagian in teks_aturan():
		var r: Array = rupa.get(String(bagian[0]), ["aturan", UI.KUNYIT])
		var kotak := _kotak(r[1])
		_daftar.add_child(kotak[0])
		var b := HBoxContainer.new()
		b.add_theme_constant_override("separation", 12)
		kotak[1].add_child(b)
		b.add_child(_lingkaran_ikon(String(r[0]), r[1], 44))
		var teks := VBoxContainer.new()
		teks.add_theme_constant_override("separation", 3)
		teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		teks.add_child(_judul_bagian(String(bagian[0])))
		var isi := UI.label(String(bagian[1]), 17, UI.KAIN, false)
		isi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		teks.add_child(isi)
		b.add_child(teks)
	if Online.aturan_chat_disetujui:
		var kembali := UI.button("Kembali ke chat", Color.WHITE, Vector2(0, 52), 19)
		kembali.pressed.connect(func() -> void:
			aturan_terbuka = false
			_segar())
		_daftar.add_child(kembali)
	else:
		var setuju := UI.button("Saya setuju", UI.CABAI, Vector2(0, 56), 20)
		setuju.pressed.connect(_setujui_aturan)
		_daftar.add_child(setuju)
		var nanti := UI.button("Nanti saja", Color.WHITE, Vector2(0, 48), 17)
		nanti.pressed.connect(tutup)
		_daftar.add_child(nanti)
		_daftar.add_child(_label_kosong("Belum setuju berarti belum bisa menulis. Membaca chat dan main tetap bisa."))

func _isi_global() -> void:
	if pesan.is_empty():
		_daftar.add_child(_label_kosong("Belum ada pesan. Sapa pemain lain dengan sopan."))
	for m in pesan:
		_daftar.add_child(_baris_pesan(m))

func _isi_chat_teman() -> void:
	var kembali := UI.button("Kembali ke daftar teman", Color.WHITE, Vector2(0, 44), 16)
	kembali.pressed.connect(func() -> void:
		mode = "teman"
		teman_aktif = ""
		_segar())
	_daftar.add_child(kembali)
	var daftar := _daftar_chat_teman(teman_aktif)
	if daftar.is_empty():
		_daftar.add_child(_label_kosong("Belum ada pesan dengan %s. Sapa dia dengan sopan." % teman_aktif))
	for m in daftar:
		_daftar.add_child(_baris_pesan(m, teman_aktif))

func _judul_bagian(teks: String, ikon := "") -> Control:
	if ikon == "":
		return UI.judul(teks, 19, UI.KUNYIT)
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 8)
	b.add_child(UI.icon(ikon, 24, UI.KUNYIT))
	var l := UI.judul(teks, 19, UI.KUNYIT)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(l)
	return b

func _tombol_kecil(teks: String, warna: Color, lebar: float) -> Button:
	return UI.button(teks, warna, Vector2(lebar, 44), 16)

func _baris_tombol(tombol: Array) -> HBoxContainer:
	var baris_ := HBoxContainer.new()
	baris_.add_theme_constant_override("separation", 6)
	for b in tombol:
		baris_.add_child(b)
	return baris_

func _isi_teman() -> void:
	if kode_undang_ruang != "":
		_daftar.add_child(_label_kosong("Undang teman online ke ruang kodemu, atau beri kode ruang seperti biasa."))
		var selesai := _tombol_kecil("Selesai memilih", Color.WHITE, 170)
		selesai.pressed.connect(func() -> void:
			kode_undang_ruang = ""
			status_teman = ""
			_segar())
		_daftar.add_child(selesai)
	if not undangan_masuk.is_empty():
		_daftar.add_child(_judul_bagian("UNDANGAN MASUK", "undang"))
		for t in undangan_masuk:
			var username := String(t.get("username", ""))
			var kartu := _kotak(UI.EMAS)
			var kotak: VBoxContainer = kartu[1]
			var kepala_undang := HBoxContainer.new()
			kepala_undang.add_child(_avatar(username, false))
			kepala_undang.add_theme_constant_override("separation", 6)
			kepala_undang.add_child(_baris_nama(username, String(t.get("platform", "")), UI.KAIN, 18))
			kepala_undang.add_child(UI.label("mengundangmu jadi teman", 18, UI.KAIN, false))
			kotak.add_child(kepala_undang)
			var terima := _tombol_kecil("Terima", UI.KUNYIT, 104)
			terima.pressed.connect(func() -> void: _jawab_teman(username, true))
			var tolak := _tombol_kecil("Tolak", Color.WHITE, 92)
			tolak.pressed.connect(func() -> void: _jawab_teman(username, false))
			var blokir := _tombol_kecil("Blokir", Color.WHITE, 92)
			blokir.pressed.connect(func() -> void: _blokir(username))
			kotak.add_child(_baris_tombol([terima, tolak, blokir]))
			_daftar.add_child(kartu[0])
	_daftar.add_child(_judul_bagian("TEMANMU", "teman"))
	if teman.is_empty():
		_daftar.add_child(_label_kosong("Belum ada teman. Undang pakai username teman yang kamu kenal, dia harus menerima dulu."))
	for t in teman:
		var username := String(t.get("username", ""))
		var online := bool(t.get("online", false))
		var kartu := _kotak(UI.DAUN if online else UI.GARIS)
		var kotak: VBoxContainer = kartu[1]
		var kepala := HBoxContainer.new()
		kepala.add_theme_constant_override("separation", 10)
		kepala.add_child(_avatar(username, online))
		var nama := _baris_nama(username, String(t.get("platform", "")), UI.KAIN, 19)
		nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kepala.add_child(nama)
		var belum := int(belum_dibaca.get(username, 0))
		kepala.add_child(UI.label("%d pesan baru" % belum if belum > 0
			else "online" if online else "offline", 16,
			UI.EMAS if belum > 0 else UI.DAUN if online else UI.SAMAR, false))
		kotak.add_child(kepala)
		var tombol: Array = []
		if kode_undang_ruang != "":
			var undang := _tombol_kecil("Undang ke ruang", UI.CABAI, 150)
			undang.disabled = not online
			undang.pressed.connect(func() -> void: _undang_ke_ruang(username))
			tombol.append(undang)
		var profil_b := _tombol_kecil("Profil", Color.WHITE, 84)
		profil_b.pressed.connect(func() -> void: _buka_profil(username))
		tombol.append(profil_b)
		var chat_b := _tombol_kecil("Chat", UI.KUNYIT, 84)
		chat_b.pressed.connect(func() -> void: _buka_chat_teman(username))
		tombol.append(chat_b)
		var blokir := _tombol_kecil("Blokir", Color.WHITE, 84)
		blokir.pressed.connect(func() -> void: _blokir(username))
		tombol.append(blokir)
		var hapus := _tombol_kecil("Hapus", Color.WHITE, 84)
		hapus.pressed.connect(func() -> void: _hapus_teman(username))
		tombol.append(hapus)
		kotak.add_child(_baris_tombol(tombol))
		_daftar.add_child(kartu[0])
	if not undangan_keluar.is_empty():
		_daftar.add_child(_judul_bagian("UNDANGAN TERKIRIM", "kirim"))
		for t in undangan_keluar:
			var username := String(t.get("username", ""))
			var kartu := _kotak(UI.GARIS)
			var kotak: VBoxContainer = kartu[1]
			var kepala_keluar := HBoxContainer.new()
			kepala_keluar.add_theme_constant_override("separation", 10)
			kepala_keluar.add_child(_avatar(username, false))
			var tunggu := UI.label("%s, menunggu dia menerima" % username, 17, UI.SAMAR, false)
			tunggu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			kepala_keluar.add_child(tunggu)
			kotak.add_child(kepala_keluar)
			var batal := _tombol_kecil("Batalkan", Color.WHITE, 118)
			batal.pressed.connect(func() -> void: _hapus_teman(username, true))
			kotak.add_child(_baris_tombol([batal]))
			_daftar.add_child(kartu[0])

## Username dengan ikon platform kecil di sampingnya: PC atau HP,
## supaya pemain stik tidak disangka pemain sentuh. Platform datang
## dari sesi server, bukan klaim klien.
func _baris_nama(username: String, platform: String, warna: Color, ukuran := 18) -> HBoxContainer:
	var baris_ := HBoxContainer.new()
	baris_.add_theme_constant_override("separation", 6)
	var kind := Online.ikon_platform(platform)
	if kind != "":
		var ic := UI.icon(kind, ukuran + 4, warna)
		ic.tooltip_text = "Main di " + Online.nama_platform(platform)
		baris_.add_child(ic)
	var nama := UI.label(username, ukuran, warna, false)
	baris_.add_child(nama)
	if kind != "":
		baris_.add_child(UI.label(Online.nama_platform(platform), ukuran - 3, UI.SAMAR, false))
	return baris_

func _baris_pesan(m: Dictionary, lawan := "") -> Control:
	if bool(m.get("sistem", false)):
		var strip := _kotak(UI.EMAS)
		var b := HBoxContainer.new()
		b.add_theme_constant_override("separation", 10)
		strip[1].add_child(b)
		b.add_child(_lingkaran_ikon("aturan", UI.EMAS, 38))
		var l := UI.label(String(m.get("teks", "")), 16, UI.EMAS, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(l)
		return strip[0]
	var username := String(m.get("username", ""))
	var sendiri := username == Online.username
	var kartu := _kotak(UI.KUNYIT if sendiri else UI.DAUN)
	var kotak: VBoxContainer = kartu[1]
	var kepala := HBoxContainer.new()
	kepala.add_theme_constant_override("separation", 9)
	kepala.add_child(_avatar(username, true))
	var nama_baris := _baris_nama(username, String(m.get("platform", "")),
		UI.KUNYIT if sendiri else UI.KAIN, 17)
	nama_baris.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala.add_child(nama_baris)
	if sendiri:
		var kamu := UI.label("kamu", 14, UI.SAMAR, false)
		kamu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kepala.add_child(kamu)
	kotak.add_child(kepala)
	var isi := UI.label(String(m.get("teks", "")), 18, UI.KAIN, false)
	isi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kotak.add_child(isi)
	if username != Online.username and String(m.get("id", "")) != "":
		var baris_ := HBoxContainer.new()
		baris_.add_theme_constant_override("separation", 8)
		var profil_b := UI.button("Profil", Color.WHITE, Vector2(92, 44), 15)
		profil_b.pressed.connect(func() -> void: _buka_profil(username))
		baris_.add_child(profil_b)
		var lapor := UI.button("Lapor", Color.WHITE, Vector2(84, 44), 15)
		var salinan: Dictionary = m.duplicate()
		lapor.pressed.connect(func() -> void: _lapor(salinan, lawan))
		baris_.add_child(lapor)
		var blokir := UI.button("Blokir", Color.WHITE, Vector2(84, 44), 15)
		blokir.pressed.connect(func() -> void: _blokir(username))
		baris_.add_child(blokir)
		kotak.add_child(baris_)
	return kartu[0]

# ------------------------------------------------------------------ contoh foto
## Contoh isi untuk foto layar menu (tests/menu.gd), tanpa jaringan.
func _contoh_dasar() -> void:
	_foto = true
	Online.username = "pemain_a"
	Online.aturan_chat_disetujui = true
	_aturan_diketahui = true
	aturan_terbuka = false
	teman = [
		{"username": "garuda_muda", "online": true, "platform": "pc"},
		{"username": "bintang_kecil", "online": true, "platform": "mobile"},
		{"username": "kiper_kampung", "online": false, "platform": ""},
	]
	undangan_masuk = [{"username": "sayap_kiri", "platform": "mobile"}]
	undangan_keluar = [{"username": "pivo_muda"}]
	chat_teman = {"garuda_muda": [
		{"id": "foto1", "username": "garuda_muda", "platform": "pc", "teks": "Halo, nanti main bareng lagi ya", "sistem": false},
		{"id": "foto2", "username": "pemain_a", "platform": "mobile", "teks": "Ayo, aku buat ruangnya lalu undang kamu", "sistem": false},
		{"id": "foto3", "username": "garuda_muda", "platform": "pc", "teks": "Siap, aku online sekarang", "sistem": false},
	]}
	status = "Tersambung. Jaga kata kata ya."
	status_teman = "Undang teman pakai username yang kamu kenal."

func contoh_untuk_foto() -> void:
	_contoh_dasar()
	mode = "global"
	pesan = [
		{"id": "foto1", "username": "garuda_muda", "platform": "pc", "teks": "Halo semua, ada yang mau main ruang kode?", "sistem": false},
		{"id": "foto2", "username": "pemain_a", "platform": "mobile", "teks": "Ayo, aku buat ruangnya. Kode aku kirim ke teman sekelas saja.", "sistem": false},
		{"id": "foto3", "username": "bintang_kecil", "platform": "mobile", "teks": "Gol terakhir tadi keren banget", "sistem": false},
		{"id": "", "username": "", "teks": teks_pemberitahuan("chat_ditahan", {}), "sistem": true},
	]
	buka()

func contoh_aturan_untuk_foto() -> void:
	_contoh_dasar()
	Online.aturan_chat_disetujui = false
	mode = "global"
	aturan_terbuka = true
	buka()
	aturan_terbuka = true
	_segar()

func contoh_teman_untuk_foto() -> void:
	_contoh_dasar()
	kode_undang_ruang = "482913"
	status_teman = "Pilih teman online untuk diundang ke ruangmu."
	buka("teman")

func contoh_chat_teman_untuk_foto() -> void:
	_contoh_dasar()
	buka("teman")
	_buka_chat_teman("garuda_muda")

func contoh_undangan_untuk_foto() -> void:
	_contoh_dasar()
	tutup()
	bilah_tampil(true)
	_undangan_ruang = [{"id": "foto", "dari": "garuda_muda", "platform": "pc",
		"kedaluwarsa": int(Time.get_unix_time_from_system() * 1000.0) + 3600000}]
	_segar_kartu()
	_segar_bilah()


## Ketuk username membuka profil pemain di Pusat online.
signal minta_profil(username: String)
func _buka_profil(username: String) -> void:
	tutup()
	minta_profil.emit(username)
