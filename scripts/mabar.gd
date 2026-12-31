extends Node
## Main bareng dua tablet. Dua jalur, satu logika laga:
## WiFi atau hotspot yang sama lewat ENet, tanpa internet dan tanpa server.
## Online ruang kode lewat WebSocket ke server kita (server-online/): wajib
## masuk akun, kode enam digit sekali pakai, biner laga diteruskan server
## apa adanya ke pasangan saja, maksimal 1024 bait per pesan.
## Tuan rumah menghitung seluruh laga. Tamu mengirim stik dan tombol, lalu menerima potret keadaan (tamu.gd).
## Yang dikirim ke lawan hanya data laga mabar yang sudah ada: tim, isi laga,
## potret, kabar laga, stik, dan tombol. Save, koin, karier, email, username,
## dan identitas perangkat tidak pernah dikirim ke lawan.

signal ruang_berubah            # daftar ruang yang ditemukan, atau isi ruang sendiri
signal tersambung               # tamu diterima tuan rumah
signal putus(sebab: String)
signal mulai(cfg: Dictionary)   # tamu: tuan rumah memulai laga
signal tamu_siap                # tuan rumah: laga di tablet tamu sudah termuat
signal dua_siap                 # tuan rumah: kedua pemain sudah menekan SIAP
signal tombol(n: String, turun: bool, lama: float)
signal tombol_kursi(kursi_: int, n: String, turun: bool, lama: float)      # 2 lawan 2: tombol dari kursi tertentu
signal regu_berubah             # 2 lawan 2: isi kursi atau tanda siap berubah
signal regu_jalan               # 2 lawan 2, tuan rumah: semua yang duduk sudah siap
signal kursi_pergi(kursi_: int, nama: String)
signal potret(isi: PackedByteArray)
signal kabar_masuk(t: float, jenis: String, isi: Array)
signal chat_masuk(id: String, username: String, teks: String, platform: String)  # chat ruang tersaring; username kosong berarti pesan sendiri yang diterima server
signal chat_pemberitahuan(teks: String)

const VERSI := 11               # naik dari 10: potret membawa cooldown powerplay kedua tim supaya tombol POWER tamu tidak tampil saat tuan rumah masih menolak; kedua tablet wajib versi sama
const VERSI_REGU := 1            # 2 lawan 2: semua orang di satu ruang wajib sama
const PORT := 24814             # laga
const PORT_CARI := 24815        # pencarian ruang
const SAPAAN := "FUTSAL-KAMPUNG-CARI"
const JAWAB := "FUTSAL-KAMPUNG-RUANG"
## Jenis pesan biner ruang kode. Isinya protokol mabar versi 11 yang sama:
## salam berisi versi dan tim, potret adalah bungkus tamu.gd apa adanya.
const B_SALAM := 1
const B_TERIMA := 2
const B_TOLAK := 3
const B_MULAI := 4
const B_SIAP := 5
const B_TOMBOL := 6
const B_STIK := 7
const B_POTRET := 8
const B_KABAR := 9
const B_MAKS := 1024            # batas biner server ruang kode
const TANDA_SIAP := 83          # bait ekor SALAM dan TERIMA: game ini punya tombol SIAP
const JEDA_SALAM := 1.5         # detik; salam diulang selama tuan rumah belum menjawab
const SABAR_LAWAN := 25.0       # detik; lawan dari antrean yang tidak kunjung masuk ruang
const TOMBOL_SAH := ["tendang", "oper", "terobos", "gocek", "gocek_tahan", "gocek_atas", "gocek_bawah", "gocek_kiri", "gocek_kanan", "lari", "jurus", "jurus_tahan",
	"p_oper", "p_umpan", "p_tembak", "p_terobos", "p_lambung", "p_ganti", "p_kuda", "p_arah", "p_cungkil", "p_terarah", "p_satu_dua", "p_tipu", "lewati_ulangan", "power"]
const KABAR_SAH := ["suara", "pesan", "sorot", "aksi", "henti", "wasit", "kartu", "sudut", "susunan", "tirai", "gol", "komentar", "amati", "statistik", "selesai", "efek", "kilat", "pesan_tim"]

var peran := ""                 # "", "tuan", "tamu"
var jalur := ""                 # "", "wifi", "online"
var teman_tim := {}             # tim lawan; tamu WiFi tidak diberi tahu, jadi kosong
var lawan_username := ""        # online: username lawan dari server
var lawan_platform := ""        # online: platform lawan dari sesi server, pc atau mobile
var ruang := {}                 # tamu: alamat -> {nama, t}
var siaran := false             # tuan rumah: suara, pesan, dan aksi laga ikut dikirim
var jam := 0.0                  # waktu laga tuan rumah, dicap di setiap kabar
var stik_tamu := Vector3.ZERO
var lari_tamu := false
var bidik_tamu := Vector2(0.0, 0.6)   # bidikan bola mati tamu, digeser di tabletnya dan dikirim bersama stiknya
var tersendat := false   # tamu: potret dari tuan rumah berhenti datang
var _stik_terakhir := 0  # tuan rumah: kapan kiriman stik tamu terakhir tiba (ms)
var _potret_terakhir := 0 # tamu: kapan potret terakhir tiba (ms)
var _teman := 0                 # id jaringan lawan bicara
var _cari: PacketPeerUDP = null
var _t := 0.0
var _antre_cari := []
var _ws: WebSocketPeer = null
var _ws_auth := false           # pesan auth JSON pertama sudah terkirim
var _ws_paired := false
var _mulai_diterima := false
var _siap_diterima := false
var siap_saya := false           # lobi ranked: aku sudah menekan SIAP
var siap_lawan := false          # lobi ranked: lawan sudah menekan SIAP
var dari_antrean := false        # lawan dipasangkan server, bukan teman lewat kode
var _lawan_punya_siap := false   # game lawan mengenal tombol SIAP
var _salam_t := 0.0
var _tunggu_lawan_t := 0.0
var _ws_sengaja := false        # kita sendiri yang menutup, bukan putus
var _ws_token_ruang := ""
var _ws_token_sesi := ""
var _ping_t := 0.0
var _potret_kirim_terakhir := 0
var _stik_kirim_terakhir := 0
# 2 lawan 2 lewat ruang empat kursi di server (server-online/src/regu.js): kursi 0 dan 1 satu tim, 2 dan 3 lawannya,
# kursi 0 tuan rumah. Isi biner sama dengan mabar berdua; dari teman ke tuan rumah diberi satu bait nomor kursi oleh server.
var regu := false
var kursi: Array = [null, null, null, null]      # {username, platform, siap, ada} atau null
var kursiku := -1
var regu_mulai := false
var _tim_orang := {}            # tuan rumah: username -> timnya
var _masukan := {}              # tuan rumah: nomor kursi -> [stik, lari, bidik, waktu]
var _termuat := {}              # tuan rumah: kursi yang lapangannya sudah termuat
var _chat_menunggu := ""        # teks chat ruang sendiri menunggu diterima server

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_masuk)
	multiplayer.peer_disconnected.connect(_keluar)
	multiplayer.connected_to_server.connect(func() -> void:
		_teman = 1
		_longgar(1)
		_salam.rpc_id(1, VERSI, Data.tim_laga(Data.tim)))
	multiplayer.connection_failed.connect(func() -> void: _selesai("Tidak bisa masuk ke ruang itu"))
	multiplayer.server_disconnected.connect(func() -> void: _selesai("Tuan rumah keluar"))

func ada_teman() -> bool:
	if regu and peran == "tuan":
		return kursi.slice(1).any(func(k) -> bool: return k != null)
	return _teman != 0 and (peran == "tamu" or not teman_tim.is_empty())

# ------------------------------------------------------------------ ruang
func buat() -> bool:
	tutup()
	var e := ENetMultiplayerPeer.new()
	if e.create_server(PORT, 1) != OK:
		return false
	multiplayer.multiplayer_peer = e
	peran = "tuan"
	jalur = "wifi"
	_cari = PacketPeerUDP.new()
	if _cari.bind(PORT_CARI) != OK:
		# ruangnya tidak akan ditemukan pencarian teman; gagal yang rapi
		# lebih baik daripada menunggu tanpa kabar
		tutup()
		return false
	return true

func cari() -> bool:
	tutup()
	jalur = "wifi"
	_cari = PacketPeerUDP.new()
	_cari.set_broadcast_enabled(true)
	if _cari.bind(0) != OK:
		_tutup_cari()
		return false
	_t = 99.0
	return true

func gabung(alamat: String) -> bool:
	_tutup_cari()
	_lepas()
	var e := ENetMultiplayerPeer.new()
	if not alamat.is_valid_ip_address() or e.create_client(alamat, PORT) != OK:
		return false
	multiplayer.multiplayer_peer = e
	peran = "tamu"
	jalur = "wifi"
	return true

func tutup() -> void:
	_tutup_ws(true)
	_tutup_cari()
	_lepas()
	ruang.clear()

func _lepas() -> void:
	siaran = false
	jalur = ""
	_ws_auth = false
	_ws_paired = false
	_mulai_diterima = false
	_siap_diterima = false
	siap_saya = false
	siap_lawan = false
	dari_antrean = false
	_lawan_punya_siap = false
	_salam_t = 0.0
	_tunggu_lawan_t = 0.0
	_ws_token_ruang = ""
	_ws_token_sesi = ""
	_potret_kirim_terakhir = 0
	_stik_kirim_terakhir = 0
	_teman = 0
	teman_tim = {}
	lawan_username = ""
	lawan_platform = ""
	stik_tamu = Vector3.ZERO
	lari_tamu = false
	tersendat = false
	_stik_terakhir = 0
	_potret_terakhir = 0
	bidik_tamu = Vector2(0.0, 0.6)
	regu = false
	kursi = [null, null, null, null]
	kursiku = -1
	regu_mulai = false
	_tim_orang.clear()
	_masukan.clear()
	_termuat.clear()
	peran = ""
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func _tutup_cari() -> void:
	_antre_cari.clear()
	if _cari != null:
		_cari.close()
		_cari = null

func _selesai(sebab: String) -> void:
	if peran == "":
		return
	_tutup_ws(false)
	_lepas.call_deferred()
	peran = ""
	jalur = ""
	putus.emit(sebab)

func _masuk(id: int) -> void:
	if peran == "tuan":
		_teman = id
		_longgar(id)

func _keluar(id: int) -> void:
	if peran == "tuan" and id == _teman:
		_teman = 0
		teman_tim = {}
		siaran = false
		putus.emit("Temanmu keluar")
		ruang_berubah.emit()

## Memuat lapangan bisa beberapa detik; sambungan tidak boleh dianggap putus selama itu.
func _longgar(id: int) -> void:
	var p: ENetPacketPeer = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	if p != null:
		p.set_timeout(0, 20000, 45000)

## Alamat WiFi atau hotspot tablet ini. Jaringan seluler dilewati.
func alamat() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_interfaces():
		var n := String(a["name"]).to_lower()
		if n.begins_with("rmnet") or n.begins_with("ccmni") or n.begins_with("tun") or n.begins_with("dummy") or n.begins_with("docker"):
			continue
		for ip: String in a["addresses"]:
			if ip.begins_with("192.168.") or ip.begins_with("10.") or (ip.begins_with("172.") and int(ip.get_slice(".", 1)) in range(16, 32)):
				out.append(ip)
	return out

func _process(dt: float) -> void:
	if _ws != null:
		_poll_ws(dt)
	# koneksi tersendat jangan membekukan laga: stik tamu basi dikosongkan,
	# tamu diberi tahu potretnya berhenti, sebelum timeout ENet yang lama itu
	var kini_ms := Time.get_ticks_msec()
	if peran == "tuan" and _teman != 0 and _stik_terakhir > 0 and kini_ms - _stik_terakhir > 2500:
		stik_tamu = Vector3.ZERO
		lari_tamu = false
	for k in _masukan:
		if kini_ms - int(_masukan[k][3]) > 2500:
			_masukan[k][0] = Vector3.ZERO
			_masukan[k][1] = false
	if peran == "tamu":
		tersendat = _potret_terakhir > 0 and kini_ms - _potret_terakhir > 2500
	if _cari == null:
		return
	if peran == "tuan":
		while _cari.get_available_packet_count() > 0:
			var isi := _cari.get_packet().get_string_from_utf8()
			if isi == SAPAAN and _teman == 0:
				_cari.set_dest_address(_cari.get_packet_ip(), _cari.get_packet_port())
				_cari.put_packet(("%s|%d|%s" % [JAWAB, VERSI, String(Data.tim.get("nama", "Tim")).replace("|", " ")]).to_utf8_buffer())
		return
	_t += dt
	if _t > 4.0 and _antre_cari.is_empty():
		# Banyak HP membuang pesan siaran, jadi setiap alamat di jaringan juga
		# disapa satu per satu. Sapaan siaran didahulukan, alamat yang sama
		# tidak disapa dua kali, dan lajunya dibatasi di bawah supaya
		# pencarian tidak membanjiri jaringan.
		_t = 0.0
		var terlihat := {}
		_antre_cari = []
		for a in ["255.255.255.255", "127.0.0.1"]:
			terlihat[a] = true
			_antre_cari.append(a)
		for ip in alamat():
			var awal := ip.substr(0, ip.rfind(".") + 1)
			if not terlihat.has(awal + "255"):
				terlihat[awal + "255"] = true
				_antre_cari.append(awal + "255")
			for i in range(1, 255):
				var a := awal + str(i)
				if a != ip and not terlihat.has(a):
					terlihat[a] = true
					_antre_cari.append(a)
	for i in mini(3, _antre_cari.size()):
		if _cari.set_dest_address(_antre_cari.pop_front(), PORT_CARI) == OK:
			_cari.put_packet(SAPAAN.to_utf8_buffer())
	var ubah := false
	var kini := Time.get_ticks_msec()
	while _cari.get_available_packet_count() > 0:
		var b := _cari.get_packet().get_string_from_utf8().split("|")
		var dari := _cari.get_packet_ip()
		if b.size() == 3 and b[0] == JAWAB:
			ubah = ubah or not ruang.has(dari)
			ruang[dari] = {"nama": b[2].left(20), "cocok": int(b[1]) == VERSI, "t": kini}
	for a in ruang.keys():
		if kini - int(ruang[a]["t"]) > 8000:
			ruang.erase(a)
			ubah = true
	if ubah:
		ruang_berubah.emit()

# ------------------------------------------------------------------ tamu ke tuan rumah
@rpc("any_peer", "call_remote", "reliable")
func _salam(versi: int, tim: Dictionary) -> void:
	if peran != "tuan" or multiplayer.get_remote_sender_id() != _teman:
		return
	if versi != VERSI:
		_tolak.rpc_id(_teman)
		return
	teman_tim = rapikan(tim)
	_terima.rpc_id(_teman)
	ruang_berubah.emit()

@rpc("any_peer", "call_remote", "reliable")
func _lapor_siap() -> void:
	if peran == "tuan" and multiplayer.get_remote_sender_id() == _teman:
		tamu_siap.emit()

@rpc("any_peer", "call_remote", "reliable")
func _tombol(n: String, turun: bool, lama: float) -> void:
	if peran == "tuan" and multiplayer.get_remote_sender_id() == _teman and n in TOMBOL_SAH:
		tombol.emit(n, turun, clampf(lama, 0.0, 5.0))

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _stik(arah: Vector2, lari: bool, bidik: Vector2) -> void:
	if peran == "tuan" and multiplayer.get_remote_sender_id() == _teman and arah.is_finite() and bidik.is_finite():
		arah = arah.limit_length(1.0)
		stik_tamu = Vector3(arah.x, 0, arah.y)
		lari_tamu = lari
		bidik_tamu = Vector2(clampf(bidik.x, -1.7, 1.7), clampf(bidik.y, 0.1, 2.4))
		_stik_terakhir = Time.get_ticks_msec()

func lapor_siap() -> void:
	if peran != "tamu":
		return
	if jalur == "online":
		_kirim_biner(PackedByteArray([B_SIAP]))
	else:
		_lapor_siap.rpc_id(1)

func kirim_tombol(n: String, turun: bool, lama := 0.0) -> void:
	if not ada_teman():
		return
	if jalur == "online":
		_kirim_biner(bungkus_tombol(n, turun, lama))
	else:
		_tombol.rpc_id(1, n, turun, lama)

func kirim_stik(arah: Vector3, lari: bool, bidik: Vector2) -> void:
	if not ada_teman():
		return
	if jalur == "online":
		# Batas server 90 pesan per detik: stik online 30 kali per detik,
		# kiriman berikutnya selalu yang terbaru jadi tidak ada yang basi.
		var kini := Time.get_ticks_msec()
		if kini - _stik_kirim_terakhir < 33:
			return
		_stik_kirim_terakhir = kini
		_kirim_biner(bungkus_stik(Vector2(arah.x, arah.z), lari, bidik))
	else:
		_stik.rpc_id(1, Vector2(arah.x, arah.z), lari, bidik)

# ------------------------------------------------------------------ tuan rumah ke tamu
@rpc("authority", "call_remote", "reliable")
func _terima() -> void:
	tersambung.emit()

@rpc("authority", "call_remote", "reliable")
func _tolak() -> void:
	_selesai("Versi permainan berbeda. Pasang versi yang sama di kedua tablet.")

@rpc("authority", "call_remote", "reliable")
func _mulai(cfg: Dictionary) -> void:
	mulai.emit(cfg)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _potret(isi: PackedByteArray) -> void:
	_potret_terakhir = Time.get_ticks_msec()
	potret.emit(isi)

@rpc("authority", "call_remote", "reliable", 3)
func _kabar(t: float, jenis: String, isi: Array) -> void:
	kabar_masuk.emit(t, jenis, isi)

func mulai_laga(cfg: Dictionary) -> void:
	if not ada_teman():
		return
	if jalur == "online":
		_kirim_biner(bungkus_mulai(cfg))
	else:
		_mulai.rpc_id(_teman, cfg)

func kirim_potret(isi: PackedByteArray) -> void:
	if not ada_teman():
		return
	if jalur == "online":
		# Potret online 30 kali per detik, dihaluskan tamu.gd seperti WiFi
		# tersendat. Isi potretnya sendiri tidak diubah sama sekali.
		var kini := Time.get_ticks_msec()
		if kini - _potret_kirim_terakhir < 33:
			return
		_potret_kirim_terakhir = kini
		var b := PackedByteArray([B_POTRET])
		b.append_array(isi)
		_kirim_biner(b)
	else:
		_potret.rpc_id(_teman, isi)

func kabar(jenis: String, isi: Array) -> void:
	if not siaran or not ada_teman():
		return
	if jalur == "online":
		_kirim_biner(bungkus_kabar(jam, jenis, isi))
	else:
		_kabar.rpc_id(_teman, jam, jenis, isi)

# ------------------------------------------------------------------ online ruang kode
## Sambung ke ruang kode server. Token ruang dari POST /v1/rooms atau
## /v1/rooms/join (online.gd), token sesi hanya untuk pesan auth pertama
## ke server kita sendiri, tidak pernah masuk URL dan tidak ke lawan.
func sambung_online(peran_baru: String, token_ruang: String, server: String, token_sesi: String) -> bool:
	tutup()
	var url := server
	if url.begins_with("https://"):
		url = "wss://" + url.trim_prefix("https://")
	elif url.begins_with("http://"):
		url = "ws://" + url.trim_prefix("http://")
	else:
		return false
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 65536
	_ws.outbound_buffer_size = 65536
	if _ws.connect_to_url(url + "/v1/ws") != OK:
		_ws = null
		return false
	peran = peran_baru
	jalur = "online"
	_ws_sengaja = false
	_ws_token_ruang = token_ruang
	_ws_token_sesi = token_sesi
	_ping_t = 0.0
	return true

## Lobi ranked: aku siap. Laga dimulai tuan rumah begitu dua duanya siap,
## tidak ada lagi satu pemain yang menunggu tombol di layar orang lain.
func nyatakan_siap() -> void:
	if jalur != "online" or not ada_teman() or siap_saya or _ws == null \
			or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	siap_saya = true
	_ws.send_text(JSON.stringify({"type": "ready"}))
	_periksa_siap()
	ruang_berubah.emit()

## Lawan yang gamenya belum punya tombol SIAP dihitung siap: dulu tuan
## rumahnya yang langsung memulai.
func _periksa_siap() -> void:
	if peran == "tuan" and siap_saya and (siap_lawan or not _lawan_punya_siap):
		dua_siap.emit()

func online_berpasangan() -> bool:
	return jalur == "online" and _ws_paired

## Chat ruang teman lewat kendali teks WebSocket yang sama. Server
## menyaringnya sama seperti chat global; pesan sendiri baru tampil
## sesudah server menerimanya (chat_terkirim), yang ditahan hanya
## memunculkan pemberitahuan generik.
func kirim_chat(teks: String) -> bool:
	var bersih := teks.strip_edges().left(200)
	if bersih == "" or jalur != "online" or _ws == null \
			or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not _ws_auth:
		return false
	_chat_menunggu = bersih
	_ws.send_text(JSON.stringify({"type": "chat", "teks": bersih}))
	return true

func _tutup_ws(kirim_bye: bool) -> void:
	if _ws == null:
		return
	_ws_sengaja = true
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		if kirim_bye and _ws_auth:
			_ws.send_text(JSON.stringify({"type": "bye"}))
		_ws.close(1000, "bye")
	_ws = null
	_ws_token_ruang = ""
	_ws_token_sesi = ""

func _poll_ws(dt: float) -> void:
	_ws.poll()
	var keadaan := _ws.get_ready_state()
	if keadaan == WebSocketPeer.STATE_OPEN:
		if not _ws_auth:
			_ws_auth = true
			_ws.send_text(JSON.stringify({"type": "auth",
				"sessionToken": _ws_token_sesi, "roomToken": _ws_token_ruang,
				"aturanChat": true, "laporPutus": true}))
			_ws_token_ruang = ""
			_ws_token_sesi = ""
		_ping_t += dt
		if _ping_t >= 20.0:
			# Ruang menunggu dan laga diam tidak boleh diputus server
			# karena diam 90 detik; ping kendali memang disediakan server.
			_ping_t = 0.0
			_ws.send_text(JSON.stringify({"type": "ping"}))
		if _ws_paired and _teman == 0:
			_menunggu_lawan(dt)
		if regu and peran == "tuan" and regu_mulai and not _siap_diterima and not _termuat.is_empty():
			_tunggu_lawan_t += dt      # satu HP macet saat memuat tidak menahan yang lain selamanya
			if _tunggu_lawan_t >= 40.0:
				_siap_diterima = true
				tamu_siap.emit()
		if regu and peran == "tamu" and _teman == 0 and kursiku > 0:
			_salam_t += dt
			if _salam_t >= JEDA_SALAM:
				_kirim_salam()
	if keadaan != WebSocketPeer.STATE_CONNECTING:
		# Kuras paket dulu sebelum membaca keadaan tertutup, supaya pesan
		# peer_left atau room_expired yang datang bersama penutupan tidak
		# tertutup pesan putus generik.
		while _ws != null and _ws.get_available_packet_count() > 0:
			var paket := _ws.get_packet()
			if _ws.was_string_packet():
				_terima_kendali(paket.get_string_from_utf8())
			else:
				_terima_biner(paket)
	if keadaan == WebSocketPeer.STATE_CLOSED and _ws != null:
		var kode := _ws.get_close_code()
		var alasan := _ws.get_close_reason()
		_ws = null
		if peran != "" and not _ws_sengaja:
			# Paket terakhir hilang kalau tiba sekaligus dengan penutupannya,
			# jadi alasan tutup dari server ikut dibaca.
			var sebab := "Sambungan ke server putus. Periksa internet lalu %s." % ("cari lawan lagi" if dari_antrean else "buat ruang baru")
			if alasan == "room_closed":
				sebab = _kata_pergi()
			elif alasan == "room_expired":
				sebab = "Ruang kedaluwarsa. Laga berhenti."
			elif kode == 1008:
				sebab = "Sambungan diputus server karena terlalu cepat. Buat ruang baru."
			elif kode == 1009:
				sebab = "Sambungan diputus server karena pesan terlalu besar. Buat ruang baru."
			_selesai(sebab)

## Berpasangan di server belum berarti lawan sudah tersambung: dari antrean,
## tamu masuk ruang lebih dulu dan salam pertamanya dibuang server. Jadi
## salam diulang sampai dijawab, dan lawan yang tidak pernah masuk dilepas.
func _menunggu_lawan(dt: float) -> void:
	if peran == "tamu":
		_salam_t += dt
		if _salam_t >= JEDA_SALAM:
			_kirim_salam()
	if dari_antrean:
		_tunggu_lawan_t += dt
		if _tunggu_lawan_t >= SABAR_LAWAN:
			_selesai("Lawanmu tidak jadi masuk. Cari lawan lagi.")

func _kata_pergi() -> String:
	if regu:
		return "Tuan rumah menutup ruang."
	return "Lawanmu keluar. Cari lawan lagi." if dari_antrean else "Temanmu keluar dari ruang. Laga berhenti."

func _kirim_salam() -> void:
	_salam_t = 0.0
	_kirim_biner(bungkus_salam(VERSI, Data.tim_laga(Data.tim)))

func _terima_kendali(teks: String) -> void:
	var d = JSON.parse_string(teks)
	if typeof(d) != TYPE_DICTIONARY:
		return
	match String(d.get("type", "")):
		"regu":
			_terima_regu(d)
		"hello", "paired":
			var lawan = d.get("lawan", null)
			if typeof(lawan) == TYPE_DICTIONARY:
				lawan_username = String(lawan.get("username", ""))
				lawan_platform = String(lawan.get("platform", ""))
			if String(d.get("type", "")) == "paired" or bool(d.get("paired", false)):
				_berpasangan()
			ruang_berubah.emit()
		"peer_left", "bye":
			_selesai(_kata_pergi())
		"room_expired":
			_selesai("Kode ruang kedaluwarsa. Buat ruang baru lalu beri kode barunya ke temanmu."
				if not _ws_paired else "Ruang kedaluwarsa. Laga berhenti.")
		"room_closed":
			if not _ws_sengaja:
				_selesai(_kata_pergi())
		"chat":
			chat_masuk.emit(String(d.get("id", "")), String(d.get("username", "")),
				String(d.get("teks", "")).left(200), String(d.get("platform", "")))
		"chat_terkirim":
			if _chat_menunggu != "":
				chat_masuk.emit(String(d.get("id", "")), "", _chat_menunggu, Online.platform_saya)
				_chat_menunggu = ""
		"chat_ditahan", "chat_terlalu_cepat", "chat_dibisukan", "chat_dibatasi", "chat_aturan_belum_disetujui":
			_chat_menunggu = ""
			chat_pemberitahuan.emit(Chat.teks_pemberitahuan(String(d.get("type", "")), d))
		"ready":
			siap_lawan = true
			_periksa_siap()
			ruang_berubah.emit()

func _berpasangan() -> void:
	# Server mengabari "paired" sekali lagi begitu lawan benar benar
	# tersambung: salam dikirim lagi saat itu juga, tidak menunggu jeda.
	if peran == "tamu" and _teman == 0:
		_kirim_salam()
	if _ws_paired:
		return
	_ws_paired = true
	ruang_berubah.emit()

func _kirim_biner(isi: PackedByteArray) -> void:
	if _ws == null or isi.is_empty():
		return
	if isi.size() > B_MAKS:
		# Server menutup koneksi untuk pesan di atas 1024 bait; pesan
		# sebesar itu tidak pernah sah dalam protokol ini, jadi dibuang
		# di sini daripada memutus laga. Isinya tidak dicatat ke log.
		return
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send(isi, WebSocketPeer.WRITE_MODE_BINARY)

func _terima_biner(isi: PackedByteArray) -> void:
	if regu and peran == "tuan":
		if isi.size() > 1:
			_dari_kursi(isi[0], isi.slice(1))
		return
	if isi.is_empty() or isi.size() > B_MAKS:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = isi
	var jenis := b.get_u8()
	match jenis:
		B_SALAM:
			if peran != "tuan":
				return
			if _teman != 0:      # salam ulangan: jawabannya mungkin belum sampai
				_kirim_biner(bungkus_terima(VERSI, Data.tim_laga(Data.tim)))
				return
			var versi := b.get_u8() if b.get_available_bytes() >= 1 else -1
			if versi != VERSI:
				_kirim_biner(PackedByteArray([B_TOLAK, VERSI]))
				_selesai("Versi permainan temanmu berbeda. Minta dia memperbarui game, lalu buat ruang baru.")
				return
			var tim := buka_tim(b)
			if tim.is_empty():
				_selesai("Kiriman temanmu tidak bisa dibaca. Buat ruang baru.")
				return
			teman_tim = rapikan(tim)
			_teman = 1
			_lawan_punya_siap = b.get_available_bytes() >= 1 and b.get_u8() == TANDA_SIAP
			_kirim_biner(bungkus_terima(VERSI, Data.tim_laga(Data.tim)))
			ruang_berubah.emit()
		B_TERIMA:
			if peran != "tamu" or _teman != 0:
				return
			if regu:      # jawaban untuk satu kursi, dikirim ke semua
				if b.get_available_bytes() >= 1 and b.get_u8() == kursiku:
					_teman = 1
					tersambung.emit()
				return
			var versi := b.get_u8() if b.get_available_bytes() >= 1 else -1
			if versi != VERSI:
				_selesai("Versi permainan tuan rumah berbeda. Perbarui game, lalu gabung lagi.")
				return
			_teman = 1
			_lawan_punya_siap = b.get_available_bytes() >= 1 and b.get_u8() == TANDA_SIAP
			if _lawan_punya_siap:
				var tim := buka_tim(b)
				teman_tim = rapikan(tim) if not tim.is_empty() else {}
			tersambung.emit()
			ruang_berubah.emit()
		B_TOLAK:
			if peran != "tamu" or _teman != 0 or _mulai_diterima:
				return
			_selesai("Versi permainan berbeda. Perbarui game di kedua HP, lalu coba lagi.")
		B_MULAI:
			if peran != "tamu" or _teman == 0 or _mulai_diterima:
				return
			var cfg := buka_mulai(b)
			if not cfg.is_empty():
				_mulai_diterima = true
				mulai.emit(cfg)
		B_SIAP:
			if peran == "tuan" and _teman != 0 and not _siap_diterima:
				_siap_diterima = true
				tamu_siap.emit()
		B_TOMBOL:
			if peran != "tuan":
				return
			var t := buka_tombol(b)
			if not t.is_empty():
				tombol.emit(t[0], t[1], t[2])
		B_STIK:
			if peran != "tuan":
				return
			var s := buka_stik(b)
			if s.is_empty():
				return
			stik_tamu = Vector3(s[0].x, 0, s[0].y)
			lari_tamu = s[1]
			bidik_tamu = s[2]
			_stik_terakhir = Time.get_ticks_msec()
		B_POTRET:
			if peran != "tamu":
				return
			_potret_terakhir = Time.get_ticks_msec()
			potret.emit(isi.slice(1))
		B_KABAR:
			if peran != "tamu":
				return
			var k := buka_kabar(isi)
			if not k.is_empty():
				kabar_masuk.emit(k[0], k[1], k[2])

# ------------------------------------------------------------------ bungkus biner ruang kode
## Tim dibungkus ringkas supaya salam dan isi laga muat di bawah batas
## 1024 bait server. Hanya bidang yang dibaca rapikan() yang dikirim;
## hasil buka_tim tetap melewati rapikan() sebelum dipakai.
## Isi kursi dari server. Tuan rumah memulai begitu server bilang semua siap.
func _terima_regu(d: Dictionary) -> void:
	var baru = d.get("kursi")
	if not baru is Array or baru.size() != 4:
		return
	regu = true
	for i in 4:
		var k = baru[i]
		if k is Dictionary:
			k = {"username": String(k.get("username", "")).left(24), "platform": String(k.get("platform", "")), "siap": bool(k.get("siap", false)), "ada": bool(k.get("ada", false))}
		else:
			k = null
		var lama = kursi[i]
		kursi[i] = k
		if lama != null and k == null and regu_mulai:
			_masukan.erase(i)
			_termuat.erase(i)
			kursi_pergi.emit(i, lama["username"])
	var aku := int(d.get("aku", -1))
	if aku != kursiku:
		kursiku = aku
		_salam_t = JEDA_SALAM
	var jalan := bool(d.get("mulai", false))
	if jalan != regu_mulai:
		regu_mulai = jalan
		_mulai_diterima = false
		_siap_diterima = false
		_termuat.clear()
		_tunggu_lawan_t = 0.0
		if jalan and peran == "tuan":
			regu_jalan.emit()
	elif jalan and peran == "tuan":
		_periksa_termuat()
	regu_berubah.emit()

func _dari_kursi(k: int, isi: PackedByteArray) -> void:
	if k < 1 or k > 3 or kursi[k] == null or isi.size() > B_MAKS:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = isi
	match b.get_u8():
		B_SALAM:
			if b.get_available_bytes() >= 1:
				b.get_u8()      # versinya sudah dicocokkan server saat bergabung
			var t := buka_tim(b)
			if not t.is_empty():
				_tim_orang[kursi[k]["username"]] = rapikan(t)
			_kirim_biner(PackedByteArray([B_TERIMA, k]))
			regu_berubah.emit()
		B_SIAP:
			_termuat[k] = true
			_periksa_termuat()
		B_TOMBOL:
			var t := buka_tombol(b)
			if not t.is_empty():
				tombol_kursi.emit(k, t[0], t[1], t[2])
		B_STIK:
			var s := buka_stik(b)
			if not s.is_empty():
				_masukan[k] = [Vector3(s[0].x, 0, s[0].y), s[1], s[2], Time.get_ticks_msec()]

func _periksa_termuat() -> void:
	if _siap_diterima or _termuat.is_empty():
		return
	for i in range(1, 4):
		if kursi[i] != null and not _termuat.has(i):
			return
	_siap_diterima = true
	tamu_siap.emit()

## Tim yang dibawa kursi ini, kosong bila kursinya kosong atau timnya belum sampai.
func tim_di(k: int) -> Dictionary:
	if kursi[k] == null:
		return {}
	return Data.tim_laga(Data.tim) if k == kursiku else _tim_orang.get(kursi[k]["username"], {})

func nama_kursi(k: int) -> String:
	return String(kursi[k]["username"]) if k >= 0 and k < 4 and kursi[k] != null else ""

## Stik kursi k dijadikan stik "teman" yang dibaca laga.
func pakai_masukan(k: int) -> void:
	var x: Array = _masukan.get(k, [Vector3.ZERO, false, Vector2(0.0, 0.6), 0])
	stik_tamu = x[0]
	lari_tamu = x[1]
	bidik_tamu = x[2]

func stik_kursi(k: int) -> Vector3:
	return _masukan[k][0] if _masukan.has(k) else Vector3.ZERO

func _kendali_regu(isi: Dictionary) -> void:
	if regu and _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(isi))

func siap_regu(ya: bool) -> void:
	_kendali_regu({"type": "siap", "ya": ya})

func pindah_kursi(ke: int) -> void:
	_kendali_regu({"type": "pindah", "ke": ke})

## Tuan rumah: laga usai, semua kembali ke lobi yang sama.
func regu_usai() -> void:
	if peran == "tuan":
		_kendali_regu({"type": "selesai"})

static func _tulis_teks(b: StreamPeerBuffer, t: String, maks: int) -> void:
	var bait := t.left(maks).to_utf8_buffer()
	b.put_u8(mini(bait.size(), 255))
	b.put_data(bait.slice(0, 255))

static func _baca_teks(b: StreamPeerBuffer, maks: int) -> String:
	if b.get_available_bytes() < 1:
		return ""
	var n := mini(b.get_u8(), b.get_available_bytes())
	if n <= 0:
		return ""
	var hasil: Array = b.get_data(n)
	return (hasil[1] as PackedByteArray).get_string_from_utf8().left(maks)

static func _tulis_warna(b: StreamPeerBuffer, c) -> void:
	var col := Color("1f5fd1")
	if c is Color:
		col = c
	elif c is String and Color.html_is_valid(c):
		col = Color(c)
	b.put_u8(col.r8)
	b.put_u8(col.g8)
	b.put_u8(col.b8)

static func _baca_warna(b: StreamPeerBuffer) -> Color:
	if b.get_available_bytes() < 3:
		return Color("1f5fd1")
	return Color8(b.get_u8(), b.get_u8(), b.get_u8())

static func bungkus_tim(b: StreamPeerBuffer, t: Dictionary) -> void:
	const Skuad = preload("res://scripts/skuad.gd")
	const Taktik = preload("res://scripts/taktik.gd")
	const Gaya = preload("res://scripts/gaya.gd")
	const Selebrasi = preload("res://scripts/selebrasi.gd")
	_tulis_teks(b, String(t.get("nama", "Tim")), 20)
	_tulis_teks(b, String(t.get("kode", "TMN")), 4)
	b.put_u8(clampi(int(t.get("logo_bentuk", 0)), 0, 9))
	b.put_u8(clampi(int(t.get("logo_isi", 0)), 0, 8))
	b.put_u8(clampi(int(t.get("motif", 0)), 0, Data.MOTIF_NAMA.size() - 1))
	b.put_u8(clampi(int(t.get("gk_motif", 0)), 0, 9))
	b.put_u16(clampi(int(t.get("benih", 0)), 0, 9999))
	var hias: Dictionary = t.get("hias", {}) if t.get("hias") is Dictionary else {}
	for k in ["celana", "kaus", "kilap", "huruf", "logo"]:
		b.put_u8(clampi(int(hias.get(k, int(k == "logo"))), 0, 5))
	_tulis_teks(b, String(hias.get("teks", "")), 14)
	for k in ["jersey", "celana", "kaos", "gk", "logo_warna", "aksen", "gk_celana", "gk_kaos"]:
		_tulis_warna(b, t.get(k))
	var taktik: Dictionary = Taktik.sah(t.get("taktik"))
	b.put_u8(maxi(0, Taktik.FORMASI.keys().find(taktik["formasi"])))
	for k in ["tekanan", "tempo", "garis", "sudut", "bebas"]:
		b.put_u8(clampi(int(taktik[k]), 0, 2))
	b.put_u8(clampi(int(taktik["penendang"]), 0, 99))
	var gocekan: Dictionary = Gaya.sah(t.get("gocekan"))
	for k in Gaya.TEMPAT:
		b.put_u8(maxi(0, Gaya.DAFTAR.keys().find(gocekan[k])))
	var tampil_kosong: Dictionary = load("res://scripts/rupa.gd").TAMPIL_KOSONG
	var daftar: Array = t.get("pemain", []) if t.get("pemain") is Array else []
	var tampil: Array = t.get("tampil", []) if t.get("tampil") is Array else []
	for i in 5:
		var p: Dictionary = daftar[i] if i < daftar.size() and daftar[i] is Dictionary else {}
		_tulis_teks(b, String(p.get("nama", "Pemain %d" % (i + 1))), 14)
		b.put_u8(clampi(int(p.get("nomor", i + 1)), 1, 99))
		b.put_u8(Selebrasi.DAFTAR.keys().find(p.get("selebrasi", "")) + 1)
		var wajah := clampi(int(p.get("wajah", 0)), 0, 1000000)
		b.put_u8(wajah >> 16 & 255)
		b.put_u8(wajah >> 8 & 255)
		b.put_u8(wajah & 255)
		b.put_u8(clampi(int(p.get("posisi", i)), 0, 4))
		var mampu: Dictionary = p.get("mampu", {}) if p.get("mampu") is Dictionary else {}
		b.put_u8(int(not mampu.is_empty()))
		for k in Skuad.MAMPU:
			b.put_u8(clampi(int(mampu.get(k, 60)), 20, 99))
		var d: Dictionary = tampil[i] if i < tampil.size() and tampil[i] is Dictionary else {}
		for k in tampil_kosong:
			b.put_8(clampi(int(d.get(k, tampil_kosong[k])), -1, 100))

static func buka_tim(b: StreamPeerBuffer) -> Dictionary:
	const Skuad = preload("res://scripts/skuad.gd")
	const Taktik = preload("res://scripts/taktik.gd")
	const Gaya = preload("res://scripts/gaya.gd")
	const Selebrasi = preload("res://scripts/selebrasi.gd")
	if b.get_available_bytes() < 60:
		return {}
	var out := {"nama": _baca_teks(b, 20), "kode": _baca_teks(b, 4)}
	if b.get_available_bytes() < 40:
		return {}
	out["logo_bentuk"] = b.get_u8()
	out["logo_isi"] = b.get_u8()
	out["motif"] = b.get_u8()
	out["gk_motif"] = b.get_u8()
	out["benih"] = b.get_u16()
	var hias := {}
	for k in ["celana", "kaus", "kilap", "huruf", "logo"]:
		hias[k] = b.get_u8()
	hias["teks"] = _baca_teks(b, 14)
	out["hias"] = hias
	for k in ["jersey", "celana", "kaos", "gk", "logo_warna", "aksen", "gk_celana", "gk_kaos"]:
		out[k] = _baca_warna(b)
	if b.get_available_bytes() < 30:
		return {}
	var formasi := Taktik.FORMASI.keys()
	out["taktik"] = {"formasi": formasi[clampi(b.get_u8(), 0, formasi.size() - 1)],
		"tekanan": b.get_u8(), "tempo": b.get_u8(), "garis": b.get_u8(),
		"sudut": b.get_u8(), "bebas": b.get_u8(), "penendang": b.get_u8()}
	var gocekan := {}
	var daftar_gocek := Gaya.DAFTAR.keys()
	for k in Gaya.TEMPAT:
		gocekan[k] = daftar_gocek[clampi(b.get_u8(), 0, daftar_gocek.size() - 1)]
	out["gocekan"] = gocekan
	var tampil_kosong: Dictionary = load("res://scripts/rupa.gd").TAMPIL_KOSONG
	var pemain := []
	var tampil := []
	for i in 5:
		if b.get_available_bytes() < 20:
			return {}
		var p := {"nama": _baca_teks(b, 14), "nomor": b.get_u8()}
		var sel := b.get_u8() - 1
		p["selebrasi"] = Selebrasi.DAFTAR.keys()[sel] if sel >= 0 and sel < Selebrasi.DAFTAR.size() else ""
		p["wajah"] = b.get_u8() << 16 | b.get_u8() << 8 | b.get_u8()
		p["posisi"] = b.get_u8()
		var ada_mampu := b.get_u8() != 0
		var mampu := {}
		for k in Skuad.MAMPU:
			mampu[k] = b.get_u8()
		if ada_mampu:
			p["mampu"] = mampu
		pemain.append(p)
		var d := {}
		for k in tampil_kosong:
			d[k] = b.get_8() if b.get_available_bytes() >= 1 else tampil_kosong[k]
		tampil.append(d)
	out["pemain"] = pemain
	out["tampil"] = tampil
	return out

static func bungkus_salam(versi: int, tim: Dictionary) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(B_SALAM)
	b.put_u8(versi)
	bungkus_tim(b, tim)
	b.put_u8(TANDA_SIAP)
	return b.data_array

## Jawaban tuan rumah membawa timnya, supaya tamu melihat lawannya di lobi.
## Game lama hanya membaca dua bait pertamanya.
static func bungkus_terima(versi: int, tim: Dictionary) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(B_TERIMA)
	b.put_u8(versi)
	b.put_u8(TANDA_SIAP)
	bungkus_tim(b, tim)
	return b.data_array

static func bungkus_mulai(cfg: Dictionary) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(B_MULAI)
	var tim: Array = cfg.get("tim", [])
	for i in 2:
		bungkus_tim(b, tim[i] if i < tim.size() and tim[i] is Dictionary else {})
	_tulis_teks(b, String(cfg.get("lapangan", "gang")), 16)
	b.put_float(clampf(float(cfg.get("babak_detik", 180.0)), 30.0, 600.0))
	b.put_u8(clampi(int(cfg.get("tim_tamu", 1)), 0, 1))
	b.put_8(clampi(int(cfg.get("bola", -1)), -1, 99))
	if cfg.has("kursi"):      # 2 lawan 2: tim tiap kursi, -1 kosong
		for i in 4:
			b.put_8(clampi(int(cfg["kursi"][i]), -1, 1))
	return b.data_array

static func buka_mulai(b: StreamPeerBuffer) -> Dictionary:
	var tim0 := buka_tim(b)
	var tim1 := buka_tim(b)
	if tim0.is_empty() or tim1.is_empty() or b.get_available_bytes() < 7:
		return {}
	var out := {"tim": [tim0, tim1], "lapangan": _baca_teks(b, 16),
		"babak_detik": b.get_float(), "tim_tamu": b.get_u8(), "bola": b.get_8()}
	if b.get_available_bytes() >= 4:
		out["kursi"] = [b.get_8(), b.get_8(), b.get_8(), b.get_8()].map(func(t: int) -> int: return clampi(t, -1, 1))
	return out

static func bungkus_tombol(n: String, turun: bool, lama: float) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(B_TOMBOL)
	b.put_u8(maxi(0, TOMBOL_SAH.find(n)))
	b.put_u8(int(turun))
	b.put_float(clampf(lama, 0.0, 5.0))
	return b.data_array

static func buka_tombol(b: StreamPeerBuffer) -> Array:
	if b.get_available_bytes() < 6:
		return []
	var i := b.get_u8()
	if i >= TOMBOL_SAH.size():
		return []
	return [TOMBOL_SAH[i], b.get_u8() != 0, clampf(b.get_float(), 0.0, 5.0)]

static func bungkus_stik(arah: Vector2, lari: bool, bidik: Vector2) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(B_STIK)
	b.put_float(arah.x)
	b.put_float(arah.y)
	b.put_u8(int(lari))
	b.put_float(bidik.x)
	b.put_float(bidik.y)
	return b.data_array

static func buka_stik(b: StreamPeerBuffer) -> Array:
	if b.get_available_bytes() < 17:
		return []
	var arah := Vector2(b.get_float(), b.get_float())
	var lari := b.get_u8() != 0
	var bidik := Vector2(b.get_float(), b.get_float())
	if not arah.is_finite() or not bidik.is_finite():
		return []
	return [arah.limit_length(1.0), lari,
		Vector2(clampf(bidik.x, -1.7, 1.7), clampf(bidik.y, 0.1, 2.4))]

static func bungkus_kabar(t: float, jenis: String, isi: Array) -> PackedByteArray:
	var b := PackedByteArray([B_KABAR])
	b.append_array(var_to_bytes([t, jenis, isi]))
	return b

static func buka_kabar(isi: PackedByteArray) -> Array:
	var v = bytes_to_var(isi.slice(1))
	if typeof(v) != TYPE_ARRAY or (v as Array).size() != 3:
		return []
	if typeof(v[0]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v[0])):
		return []
	if String(v[1]) not in KABAR_SAH or typeof(v[2]) != TYPE_ARRAY:
		return []
	return [float(v[0]), String(v[1]), v[2]]

# ------------------------------------------------------------------ kiriman luar tidak dipercaya begitu saja
## Corak bola kiriman tuan rumah: -1 berarti pakai pilihan sendiri, selain itu nomor corak toko.
static func corak_bola(v) -> int:
	if not (v is int or v is float):
		return -1
	return clampi(int(v), -1, preload("res://scripts/toko.gd").BARANG["bola"].size() - 1)

static func rapikan(t: Dictionary) -> Dictionary:
	var out := {"nama": _teks(t.get("nama"), "Tim teman", 20), "kode": _teks(t.get("kode"), "TMN", 4), "gaya": "", "latih": {}, "jurus": [],
		"logo_bentuk": _angka(t.get("logo_bentuk"), 0, 9), "logo_isi": _angka(t.get("logo_isi"), 0, 8), "motif": _angka(t.get("motif"), 0, Data.MOTIF_NAMA.size() - 1), "gk_motif": _angka(t.get("gk_motif"), 0, 9), "hias": {}, "benih": _angka(t.get("benih"), 0, 9999), "kekuatan": 0.7, "pemain": []}
	var hias = t.get("hias")
	if hias is Dictionary:
		for k in ["celana", "kaus", "kilap", "huruf", "logo"]:
			out["hias"][k] = _angka(hias.get(k, int(k == "logo")), 0, 5)
		out["hias"]["teks"] = _teks(hias.get("teks"), "", 14)
	for k in ["jersey", "celana", "kaos", "gk", "logo_warna", "aksen", "gk_celana", "gk_kaos"]:
		var c = t.get(k)
		out[k] = Color(c, 1.0) if c is Color else Color("1f5fd1")
	var daftar = t.get("pemain")
	for i in 5:
		var p = daftar[i] if daftar is Array and i < daftar.size() else {}
		if not p is Dictionary:
			p = {}
		out["pemain"].append({"nama": _teks(p.get("nama"), "Pemain %d" % (i + 1), 14), "nomor": _angka(p.get("nomor", i + 1), 1, 99),
			"selebrasi": p["selebrasi"] if preload("res://scripts/selebrasi.gd").DAFTAR.has(p.get("selebrasi")) else ""})
		var o: Dictionary = out["pemain"][i]
		if p.has("wajah"):
			o["wajah"] = _angka(p["wajah"], 0, 1000000)
		o["posisi"] = _angka(p.get("posisi", i), 0, 4)
		var mp = p.get("mampu")
		if mp is Dictionary:
			o["mampu"] = {}
			for k in preload("res://scripts/skuad.gd").MAMPU:
				o["mampu"][k] = _angka(mp.get(k, 60), 20, 99)
	var tampil = t.get("tampil")
	out["tampil"] = []
	out["taktik"] = preload("res://scripts/taktik.gd").sah(t.get("taktik"))
	out["gocekan"] = preload("res://scripts/gaya.gd").sah(t.get("gocekan"))
	for i in 5:
		var d := {}
		var asal = tampil[i] if tampil is Array and i < tampil.size() else {}
		for k in load("res://scripts/rupa.gd").TAMPIL_KOSONG:      # dimuat saat perlu; Mabar sudah hidup sejak layar pembuka
			if asal is Dictionary and asal.has(k):
				d[k] = _angka(asal[k], -1, 100)
		out["tampil"].append(d)
	return out

static func _teks(v, cadangan: String, maks: int) -> String:
	return (v as String).strip_edges().left(maks) if v is String and (v as String).strip_edges() != "" else cadangan

static func _angka(v, a: int, b: int) -> int:
	return clampi(int(v), a, b) if v is int or v is float else a
