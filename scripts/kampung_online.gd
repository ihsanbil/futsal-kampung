extends Node
## Pemain lain di Jelajah Kampung, lewat server-online/src/kampung.js. Yang dikirim hanya letak, penampilan, gaya,
## dan nomor kalimat siap pakai; tidak ada teks bebas. Tanpa akun atau tanpa internet kampungnya tetap jalan sendiri.

const VERSI := 1               # naik kalau paketnya berubah: yang berbeda tidak dicampur
const Denah = preload("res://scripts/denah.gd")
const Hidup = preload("res://scripts/hidup.gd")
const OrangOnline = preload("res://scripts/orang_online.gd")
const UCAP := ["Halo!", "Main yuk!", "Ikut aku!", "Tunggu!", "Mantap!", "Makasih!", "Maaf!", "Dadah!"]
const GAYA := ["lambai", "joget", "samba", "salto", "bangga", "tinju", "sorak", "bungkuk"]
const NAIK := 1
const BAWA := 2
const SEMBUNYI := 4            # sedang laga atau adegan; lima bit di atasnya: kendaraan dan catnya (Hidup.NOMOR)
const JEDA := 0.1
const JEDA_DIAM := 1.0

signal jumlah_berubah

var game                       # jelajah.gd
var orang := {}                # nomor -> orang_online.gd
var tersambung := false
var _ws: WebSocketPeer = null
var _lagi_t := 0.0             # detik sampai mencoba lagi, negatif: jangan
var _gagal := 0
var _kirim_t := 0.0
var _ping_t := 0.0
var _lalu := PackedByteArray()
var _datang := []              # menunggu dibuat, satu per satu supaya tidak tersendat
var _datang_t := 0.0
var _ruang := {}               # ruang tanding yang sedang kutawarkan
var _nanti := {}               # ajakan yang menunggu aku selesai bicara

func siap(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lagi_t = 0.6

func boleh() -> bool:
	return Settings.kampung_online and Online.sudah_masuk() and not Online.server_belum_aktif()

func banyak() -> int:
	return orang.size() + _datang.size()

func set_nyala(ya: bool) -> void:
	Settings.kampung_online = ya
	Settings.save_settings()
	if ya:
		_gagal = 0
		_lagi_t = 0.05
	else:
		putus()

func putus() -> void:
	if _ws != null:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.send_text(JSON.stringify({"type": "bye"}))
			_ws.close(1000, "bye")
		_ws = null
	_bersih()
	_lagi_t = -1.0

func _bersih() -> void:
	tersambung = false
	_datang.clear()
	_nanti = {}
	_ruang = {}
	for n in orang.keys():
		_buang(n)

func _exit_tree() -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.close(1000, "bye")
	_ws = null

func _notification(apa: int) -> void:
	if apa == NOTIFICATION_APPLICATION_RESUMED and _ws == null and _lagi_t > 0.0:
		_lagi_t = 0.3

# ------------------------------------------------------------------ sambungan
func _sambung() -> void:
	var url := Online.server
	url = "wss://" + url.trim_prefix("https://") if url.begins_with("https://") else "ws://" + url.trim_prefix("http://")
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 65536
	_ws.outbound_buffer_size = 16384
	if _ws.connect_to_url(url + "/v1/ws/kampung") != OK:
		_ws = null
		_ulangi()

## Mencoba lagi makin jarang; server lama yang belum punya kampung berhenti dicoba sesudah enam kali.
func _ulangi() -> void:
	_gagal += 1
	_lagi_t = minf(60.0, 2.0 * pow(2.0, _gagal)) if _gagal < 6 else -1.0

func _process(dt: float) -> void:
	if _ws == null:
		if _lagi_t > 0.0:
			_lagi_t -= dt
			if _lagi_t <= 0.0 and boleh():
				_sambung()
			elif _lagi_t <= 0.0:
				_lagi_t = 3.0
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not tersambung and _ping_t == 0.0:
				_kirim({"type": "auth", "sessionToken": Online.token_sesi(), "versi": VERSI, "rupa": rupa()})
				_ping_t = 25.0
			while _ws != null and _ws.get_available_packet_count() > 0:
				var p := _ws.get_packet()
				if _ws.was_string_packet():
					var d = JSON.parse_string(p.get_string_from_utf8())
					if d is Dictionary:
						_terima(d)
				else:
					_letak(p)
			_ping_t -= dt
			if _ping_t <= 0.0:
				_ping_t = 25.0
				_kirim({"type": "ping"})
			if tersambung:
				_lapor(dt)
				_buat_yang_datang(dt)
				_tawarkan()
		WebSocketPeer.STATE_CLOSED:
			var kode := _ws.get_close_code()
			_ws = null
			_ping_t = 0.0
			_bersih()
			if kode == 4001 or not boleh():
				_lagi_t = -1.0
			else:
				_ulangi()

func _kirim(isi: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(isi))

# ------------------------------------------------------------------ yang dikirim
func rupa() -> Dictionary:
	var k: Dictionary = game.me.kit
	var t := {}
	for n in k.get("Tampil", {}):
		if k["Tampil"][n] is int or k["Tampil"][n] is float:
			t[n] = int(k["Tampil"][n])
	return {"warna": ["Jersey", "Kaos kaki", "Celana", "Aksen"].map(func(n: String) -> String: return (k[n] as Color).to_html(false)) + ["2c4a7c"],
		"angka": ["Motif", "Hias celana", "Hias kaus", "Kilap", "Huruf", "Polos", "Nomor"].map(func(n: String) -> int: return int(k.get(n, 0))) + [0],
		"tampil": t, "benih": absi(game.me.benih) % 1000000}

static func kit(r: Dictionary, nama: String) -> Dictionary:
	var w: Array = r.get("warna", [])
	var a: Array = r.get("angka", [])
	var o := {"Teks": "", "Logo": {}, "Nama": nama.left(14), "Tampil": {}}
	for i in 4:
		o[["Jersey", "Kaos kaki", "Celana", "Aksen"][i]] = Color.from_string(String(w[i]) if i < w.size() else "", Color("c8c8c8"))
	for i in 7:
		o[["Motif", "Hias celana", "Hias kaus", "Kilap", "Huruf", "Polos", "Nomor"][i]] = int(a[i]) if i < a.size() else 0
	for n in r.get("tampil", {}):
		o["Tampil"][n] = int(r["tampil"][n])
	return o

func rupa_berubah() -> void:
	if tersambung:
		_kirim({"type": "rupa", "rupa": rupa()})

func bergaya(klip: String) -> void:
	if tersambung and klip in GAYA:
		_kirim({"type": "gaya", "g": GAYA.find(klip)})

func ucap(i: int) -> void:
	if tersambung:
		_kirim({"type": "ucap", "i": i})
		game.hud.sentil(UCAP[i])

## Letakku sepuluh kali per detik selagi bergerak, sekali per detik selagi diam.
func _lapor(dt: float) -> void:
	_kirim_t += dt
	if _kirim_t < JEDA:
		return
	var m = game.me
	var p: Vector3 = m.global_position
	var sembunyi: bool = game.laga != null or not Denah.di_kampung(Vector2(p.x, p.z), 6.0)      # pemain online bertemu di Gang 27
	var b := PackedByteArray()
	b.resize(8)
	b.encode_s16(0, clampi(roundi(p.x * 100.0), -14000, 14000))
	b.encode_s16(2, clampi(roundi(p.z * 100.0), -14000, 14000))
	b[4] = posmod(roundi(atan2(-m.facing.x, -m.facing.z) / TAU * 256.0), 256)
	b[5] = clampi(roundi(game.laju_pemain() * 10.0), 0, 255)
	var roda: int = Hidup.nomor(m.naik.get_meta("id", ""), m.naik.get_meta("cat", 0)) if m.naik != null else 0
	b[6] = roda << 3 | (NAIK if m.naik != null else 0) | (BAWA if game.ball.holder == m else 0) | (SEMBUNYI if sembunyi else 0)
	if b == _lalu and _kirim_t < JEDA_DIAM:
		return
	_kirim_t = 0.0
	_lalu = b
	_ws.send(b, WebSocketPeer.WRITE_MODE_BINARY)

# ------------------------------------------------------------------ yang diterima
func _terima(d: Dictionary) -> void:
	var n := int(d.get("n", 0))
	match String(d.get("type", "")):
		"kampung":
			tersambung = true
			_gagal = 0
			_lalu = PackedByteArray()
			for o in d.get("orang", []):
				_datang.append(o)
			jumlah_berubah.emit()
			if not _datang.is_empty():
				game.hud.pesan("Kampung ramai", "%d pemain lain ada di sini" % _datang.size())
		"datang":
			_datang = _datang.filter(func(o: Dictionary) -> bool: return int(o["n"]) != n)
			if orang.has(n):
				_buang(n)
			_datang.append(d)
			game.hud.sentil("%s masuk kampung" % String(d.get("username", "")))
			jumlah_berubah.emit()
		"pergi":
			_datang = _datang.filter(func(o: Dictionary) -> bool: return int(o["n"]) != n)
			if _nanti.get("n", 0) == n:
				_nanti = {}
			_buang(n)
			jumlah_berubah.emit()
		"rupa":
			if orang.has(n):
				orang[n].berganti(kit(d.get("rupa", {}), orang[n].nama), int(d["rupa"].get("benih", 0)))
		"gaya":
			if orang.has(n) and int(d.get("g", -1)) in range(GAYA.size()):
				orang[n].gaya(GAYA[int(d["g"])])
		"ucap":
			if orang.has(n) and int(d.get("i", -1)) in range(UCAP.size()):
				orang[n].kata(UCAP[int(d["i"])], 3.0)
				if int(d["i"]) in [0, 7]:
					orang[n].gaya("lambai")
		"ajak":
			if orang.has(n):
				_nanti = {"n": n, "kode": String(d.get("kode", "")), "t": Time.get_ticks_msec()}
		"ajak_gagal":
			_ruang = {}
			game.hud.pesan("Belum bisa", "Ajakannya tidak sampai. Coba sebentar lagi")
		"jawab":
			if _ruang.get("ke", 0) == n and orang.has(n):
				if bool(d.get("ya", false)):
					var r := _ruang
					_ruang = {}
					game.ke_tanding({"peran": "tuan", "kode": r["kode"], "token": r["token"]})
				else:
					game.hud.pesan("Nanti dulu", "%s sedang sibuk" % orang[n].nama)
					_ruang = {}

func _letak(p: PackedByteArray) -> void:
	if p.size() % 9 != 0:
		return
	var kini := Time.get_ticks_msec() * 0.001
	for i in range(0, p.size(), 9):
		var n := p[i]
		var s := [kini, Vector3(p.decode_s16(i + 1) * 0.01, 0, p.decode_s16(i + 3) * 0.01), p[i + 5] / 256.0 * TAU, p[i + 6] * 0.1, p[i + 7]]
		if orang.has(n):
			orang[n].terima(s)
		else:
			for o in _datang:
				if int(o["n"]) == n:
					o["letak"] = s

func _buat_yang_datang(dt: float) -> void:
	_datang_t -= dt
	if _datang.is_empty() or _datang_t > 0.0 or game.laga != null:
		return
	for i in _datang.size():
		if not _datang[i].has("letak"):
			continue
		var o: Dictionary = _datang.pop_at(i)
		_datang_t = 0.35
		var p = OrangOnline.new()
		game.add_child(p)
		p.siap_online(game, kit(o.get("rupa", {}), String(o["username"])), int(o.get("rupa", {}).get("benih", 0)))
		p.nama = String(o["username"])
		p.nomor_kampung = int(o["n"])
		p.terima(o["letak"])
		orang[p.nomor_kampung] = p
		game.orang.append(p)
		game.pasang_bayang()
		return

func _buang(n: int) -> void:
	if not orang.has(n):
		return
	var p = orang[n]
	orang.erase(n)
	if game.ngobrol == p:
		game.selesai_bicara()
	game.orang.erase(p)
	p.pulang()
	game.pasang_bayang()

# ------------------------------------------------------------------ bergaul
## Dialog yang terbuka sekarang adalah ajakan tanding.
func menawar() -> bool:
	return _nanti.has("tampil")

func bicara(p) -> void:
	game.hud.dialog(p.nama, "Lagi keliling kampung juga.", game.pilihan)

func pilihan(sapa := false) -> Array:
	if sapa:
		return [[UCAP[0], "ol_ucap0"], [UCAP[1], "ol_ucap1"], [UCAP[2], "ol_ucap2"], [UCAP[5], "ol_ucap5"], ["Kembali", "ol_kembali"]]
	return [["Sapa", "ol_sapa"], ["Ajak tanding", "ol_tanding"], ["Jadi teman", "ol_teman"], ["Sampai nanti", "tutup"]]

func pilih(perintah: String, p) -> void:
	match perintah:
		"ol_sapa", "ol_kembali":
			game.pilihan = pilihan(perintah == "ol_sapa")
			game.hud.dialog(p.nama, "Mau bilang apa?" if perintah == "ol_sapa" else "Lagi keliling kampung juga.", game.pilihan)
		"ol_tanding":
			game.selesai_bicara()
			_ajak(p)
		"ol_teman":
			game.selesai_bicara()
			var r: Dictionary = await Online.undang_teman(p.nama)
			if is_inside_tree():
				game.hud.pesan("Undangan terkirim" if r["ok"] else "Belum bisa", "Menunggu %s menerima" % p.nama if r["ok"] and is_instance_valid(p) else ("" if r["ok"] else Online.pesan_galat(String(r["error"]))))
		"ol_terima", "ol_tolak":
			game.selesai_bicara()
			var a := _nanti
			_nanti = {}
			if a.is_empty():
				return
			_kirim({"type": "jawab", "ke": a["n"], "ya": perintah == "ol_terima"})
			if perintah == "ol_terima":
				game.ke_tanding({"peran": "tamu", "kode": a["kode"]})
		_:
			if perintah.begins_with("ol_ucap"):
				game.selesai_bicara()
				ucap(int(perintah.substr(7)))
				if perintah == "ol_ucap0":
					game.bergaya("lambai")

func _ajak(p) -> void:
	if not _ruang.is_empty() and Time.get_ticks_msec() - int(_ruang["t"]) < 20000:
		game.hud.pesan("Sabar", "Ajakan tadi belum dijawab")
		return
	var n: int = p.nomor_kampung
	var nm: String = p.nama
	_ruang = {"ke": n, "t": Time.get_ticks_msec()}
	var r: Dictionary = await Online.buat_ruang()
	if not is_inside_tree() or _ruang.get("ke", 0) != n:
		return
	if not r["ok"]:
		_ruang = {}
		game.hud.pesan("Belum bisa", Online.pesan_galat(String(r["error"])))
		return
	_ruang["kode"] = String(r["data"].get("code", ""))
	_ruang["token"] = String(r["data"].get("roomToken", ""))
	_kirim({"type": "ajak", "ke": n, "kode": _ruang["kode"]})
	game.hud.pesan("Ajakan terkirim", "Menunggu jawaban %s" % nm)

## Ajakan yang masuk ditunjukkan begitu aku sedang tidak sibuk, dan hangus sesudah 20 detik.
func _tawarkan() -> void:
	if _nanti.is_empty() or _nanti.has("tampil"):
		return
	if Time.get_ticks_msec() - int(_nanti["t"]) > 20000:
		_kirim({"type": "jawab", "ke": _nanti["n"], "ya": false})
		_nanti = {}
		return
	if game.ngobrol != null or game.laga != null or game.sikap() != "jalan" or game.misi != null and game.misi.genting() or get_tree().paused or not orang.has(_nanti["n"]):
		return
	_nanti["tampil"] = true
	var p = orang[_nanti["n"]]
	Suara.main("naik", 0.6)
	game.ngobrol = p
	game.pilihan = [["Ayo", "ol_terima"], ["Nanti dulu", "ol_tolak"]]
	game.hud.dialog(p.nama, "Mengajakmu tanding futsal, satu lawan satu.", game.pilihan)
