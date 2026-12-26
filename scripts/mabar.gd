extends Node
## Main bareng dua tablet lewat WiFi atau hotspot yang sama, tanpa internet dan tanpa server.
## Tuan rumah menghitung seluruh laga. Tamu mengirim stik dan tombol, lalu menerima potret keadaan (tamu.gd).

signal ruang_berubah            # daftar ruang yang ditemukan, atau isi ruang sendiri
signal tersambung               # tamu diterima tuan rumah
signal putus(sebab: String)
signal mulai(cfg: Dictionary)   # tamu: tuan rumah memulai laga
signal tamu_siap                # tuan rumah: laga di tablet tamu sudah termuat
signal tombol(n: String, turun: bool, lama: float)
signal potret(isi: PackedByteArray)
signal kabar_masuk(t: float, jenis: String, isi: Array)

const VERSI := 10               # naik dari 9: isi laga tuan rumah membawa corak bola (termasuk bola panda) supaya kedua tablet melihat bola yang sama; kedua tablet wajib versi sama
const PORT := 24814             # laga
const PORT_CARI := 24815        # pencarian ruang
const SAPAAN := "FUTSAL-KAMPUNG-CARI"
const JAWAB := "FUTSAL-KAMPUNG-RUANG"

var peran := ""                 # "", "tuan", "tamu"
var teman_tim := {}             # tuan rumah: tim milik tamu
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
	return _teman != 0 and (peran == "tamu" or not teman_tim.is_empty())

# ------------------------------------------------------------------ ruang
func buat() -> bool:
	tutup()
	var e := ENetMultiplayerPeer.new()
	if e.create_server(PORT, 1) != OK:
		return false
	multiplayer.multiplayer_peer = e
	peran = "tuan"
	_cari = PacketPeerUDP.new()
	if _cari.bind(PORT_CARI) != OK:
		# ruangnya tidak akan ditemukan pencarian teman; gagal yang rapi
		# lebih baik daripada menunggu tanpa kabar
		tutup()
		return false
	return true

func cari() -> bool:
	tutup()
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
	return true

func tutup() -> void:
	_tutup_cari()
	_lepas()
	ruang.clear()

func _lepas() -> void:
	siaran = false
	_teman = 0
	teman_tim = {}
	stik_tamu = Vector3.ZERO
	lari_tamu = false
	tersendat = false
	_stik_terakhir = 0
	_potret_terakhir = 0
	bidik_tamu = Vector2(0.0, 0.6)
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
	_lepas.call_deferred()
	peran = ""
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
	# koneksi tersendat jangan membekukan laga: stik tamu basi dikosongkan,
	# tamu diberi tahu potretnya berhenti, sebelum timeout ENet yang lama itu
	var kini_ms := Time.get_ticks_msec()
	if peran == "tuan" and _teman != 0 and _stik_terakhir > 0 and kini_ms - _stik_terakhir > 2500:
		stik_tamu = Vector3.ZERO
		lari_tamu = false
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
	if peran == "tuan" and multiplayer.get_remote_sender_id() == _teman and n in ["tendang", "oper", "terobos", "gocek", "gocek_tahan", "gocek_atas", "gocek_bawah", "gocek_kiri", "gocek_kanan", "lari", "jurus", "jurus_tahan",
			"p_oper", "p_umpan", "p_tembak", "p_terobos", "p_lambung", "p_ganti", "p_kuda", "p_arah", "p_cungkil", "p_terarah", "p_satu_dua", "p_tipu", "lewati_ulangan"]:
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
	if peran == "tamu":
		_lapor_siap.rpc_id(1)

func kirim_tombol(n: String, turun: bool, lama := 0.0) -> void:
	if ada_teman():
		_tombol.rpc_id(1, n, turun, lama)

func kirim_stik(arah: Vector3, lari: bool, bidik: Vector2) -> void:
	if ada_teman():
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
	if ada_teman():
		_mulai.rpc_id(_teman, cfg)

func kirim_potret(isi: PackedByteArray) -> void:
	if ada_teman():
		_potret.rpc_id(_teman, isi)

func kabar(jenis: String, isi: Array) -> void:
	if siaran and ada_teman():
		_kabar.rpc_id(_teman, jam, jenis, isi)

# ------------------------------------------------------------------ kiriman luar tidak dipercaya begitu saja
## Corak bola kiriman tuan rumah: -1 berarti pakai pilihan sendiri, selain itu nomor corak toko.
static func corak_bola(v) -> int:
	if not (v is int or v is float):
		return -1
	return clampi(int(v), -1, preload("res://scripts/toko.gd").BARANG["bola"].size() - 1)

static func rapikan(t: Dictionary) -> Dictionary:
	var out := {"nama": _teks(t.get("nama"), "Tim teman", 20), "kode": _teks(t.get("kode"), "TMN", 4), "gaya": "", "latih": {}, "jurus": [],
		"logo_bentuk": _angka(t.get("logo_bentuk"), 0, 9), "logo_isi": _angka(t.get("logo_isi"), 0, 8), "motif": _angka(t.get("motif"), 0, 9), "gk_motif": _angka(t.get("gk_motif"), 0, 9), "hias": {}, "benih": _angka(t.get("benih"), 0, 9999), "kekuatan": 0.7, "pemain": []}
	var hias = t.get("hias")
	if hias is Dictionary:
		for k in ["celana", "kaus", "kilap", "huruf", "logo"]:
			out["hias"][k] = _angka(hias.get(k, int(k == "logo")), 0, 2)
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
