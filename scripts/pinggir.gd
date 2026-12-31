extends RefCounted
## Laga dari pinggir lapangan: kamu pelatih atau asistennya. Kelima pemain bermain sendiri; kamu berteriak, mengganti
## pemain sambil bola jalan, meminta time-out, dan menjawab pertanyaan singkat di menit yang genting.
## Dibuat match.gd bila cfg punya "pinggir": {peran, percaya, segar, tampil, wajah, baju, kepala}. Layarnya papan_pinggir.gd.

const Pemain = preload("res://scripts/player.gd")
const Papan = preload("res://scripts/papan_pinggir.gd")
const BARIS := 1.5                # pelatih berdiri sejauh ini di luar garis samping
const TEMPAT := Vector2(-8.6, -1.2)        # daerah teknis: batas x
const ZONA := -4.9                # zona pergantian
const LAMA := 15.0                # detik satu teriakan diingat pemain
const PERINTAH := {
	"tekan": {"kata": "TEKAN!", "nama": "Tekan", "ikon": "tekan", "ubah": {"tekanan": 2, "garis": 2}, "gerak": "tunjuk_ka"},
	"mundur": {"kata": "MUNDUR!", "nama": "Mundur", "ikon": "mundur", "ubah": {"tekanan": 0, "garis": 0}, "gerak": "atur_kawan"},
	"sabar": {"kata": "SABAR!", "nama": "Sabar", "ikon": "sabar", "ubah": {"tempo": 0}, "gerak": "atur_kawan"},
	"tembak": {"kata": "TEMBAK!", "nama": "Tembak", "ikon": "sasaran", "ubah": {"tempo": 2}, "gerak": "tunjuk_ki"},
}
## Kata-kata saat time-out: kemampuan yang naik sementara dan berapa lama.
const PIDATO := {
	"tenang": {"nama": "Tenang dulu", "arti": "Operan lebih rapi", "ikon": "sabar", "naik": {"oper": 0.12, "gocek": 0.05}},
	"semangat": {"nama": "Lari lagi", "arti": "Rebutan lebih kuat", "ikon": "lari", "naik": {"lari": 0.08, "tahan": 0.10}},
	"nekat": {"nama": "Habis habisan", "arti": "Berani menembak", "ikon": "sasaran", "naik": {"tembak": 0.16, "tahan": -0.05}},
}
const LAMA_PIDATO := 70.0

var m                             # match.gd
var c: Dictionary
var asisten := false
var orang = null                  # kamu
var kepala = null                 # pelatih kepala, kalau kamu asistennya
var cadangan = null               # satu badan di bangku: yang menunggu masuk atau baru keluar
var papan
var perintah := ""
var sisa := 0.0
var dengar := 1.0                 # terlalu sering berteriak, pemain berhenti mendengar
var cepat := false                # maju cepat; melambat sendiri kalau ada peluang
var laju := 1.0
var ganti := {}                   # {"r": peran, "j": urutan cadangan, "fase", "t"}
var jatah := [1, 1]               # time-out tiap babak
var minta := false
var pidato := ""
var pidato_t := 0.0
var tanya := {}                   # {"jenis", "teks", "opsi": [[teks, ikon, cb], ...], "t"}
var main_t := {}                  # nomor asli pemain -> detik bermain
var jitu := 0                     # saran asisten yang berbuah
var tahu := true                  # gaya lawan sudah dicatat
var _nilai := {}                  # saran yang sedang ditunggu hasilnya: {"t", "skor"}
var _tanya_cd := 14.0
var _sudah := {}                  # pertanyaan yang sudah pernah muncul
var _main_total := 0.0
var _gol_lalu := [0, 0]
var _balik := {}                  # keadaan laga sebelum time-out
var _adegan_t := 0.0
var _kiper_t := 0.0               # sisa waktu menunggu bola untuk menyuruh kiper maju
var _tiru_t := 0.0                # jeda pelatih kepala memerintah sendiri

func _init(laga) -> void:
	m = laga
	c = m.cfg["pinggir"]
	asisten = String(c.get("peran", "pelatih")) == "asisten"
	tahu = bool(c.get("tahu", true))

func siap() -> void:
	m.human = null
	var baju: Dictionary = c.get("baju", {})
	orang = _badan(baju.merged({"Tampil": c.get("tampil", {})}, true), int(c.get("wajah", 27)), Vector3(ZONA + 1.8, 0, _z()))
	if asisten:
		kepala = _badan(baju.merged({"Tampil": {"badan": 2, "janggut": 1}}, true), 27, Vector3(ZONA + 3.4, 0, _z()))
	var d: Array = m.teams[0]["pemain"]
	if d.size() > 5:
		cadangan = _badan(Pemain.Rupa.seragam(m.teams[0], 6 if d.size() > 6 else 5), m._benih(0, 6 if d.size() > 6 else 5), Vector3(ZONA - 2.4, 0, _z() - 0.15))
		_namai(cadangan, d[6 if d.size() > 6 else 5])
	for i in (m.segar[0] as Array).size():
		m.segar[0][i] = minf(float(m.segar[0][i]), float(c.get("segar", 1.0)))

func pasang_papan() -> void:
	papan = Papan.new()
	papan.p = self
	m._layer.add_child(papan)

func _z() -> float:
	return -(m.HZ + BARIS)

func _badan(kit: Dictionary, benih: int, di: Vector3):
	var p = Pemain.new()
	p.wasit = true
	m.add_child(p)
	p.setup(m, 0, 1, kit, benih)
	p.base_speed = 4.4
	p.collision_layer = 0
	p.collision_mask = 0
	p.taruh(di, Vector3(0, 0, 1))
	return p

func _namai(p, d: Dictionary) -> void:
	p.set_nama(String(d.get("nama", "")), int(d.get("nomor", 12)))
	p.data = d

func badan() -> Array:
	return [orang, kepala, cadangan].filter(func(p) -> bool: return p != null)

# ------------------------------------------------------------------ dipakai otak dan match
func ubah(k: String):
	return PERINTAH[perintah]["ubah"].get(k) if perintah != "" else null

func ambang() -> float:
	return -0.16 if perintah == "tembak" else (0.10 if perintah == "sabar" else 0.0)

func dorong(k: String) -> float:
	return float(PIDATO[pidato]["naik"].get(k, 0.0)) if pidato != "" else 0.0

## Yang diminta keluar berlari ke zona pergantian; otaknya berhenti dulu.
func urus(p) -> bool:
	if ganti.is_empty() or p.team != 0 or p.role != int(ganti["r"]) or ganti["fase"] != "keluar":
		return false
	if m.ball.holder == p:
		return false
	m.go_to(p, Vector3(ZONA, 0, -m.HZ - 0.25), 1.0, true)
	return true

# ------------------------------------------------------------------ perintah
## Tombol stik, layar, dan papan ketik masuk lewat sini. Empat tombol muka sama letaknya dengan empat teriakan.
const TOMBOL := {"terobos": "tekan", "p_terobos": "tekan", "p_lambung": "tekan", "p_umpan": "mundur", "gocek": "mundur", "gocek_ketuk": "mundur", "oper": "sabar", "p_oper": "sabar", "p_satu_dua": "sabar", "tendang": "tembak", "p_tembak": "tembak", "p_cungkil": "tembak"}

func tekan(n: String) -> void:
	if n == "power":
		minta_waktu()
	elif n in ["lari", "p_kuda"]:
		alih_cepat()
	elif n in ["p_ganti", "jurus"]:
		papan.buka_ganti(-1 if papan.pilih >= 0 or papan.memilih else 0)
	elif TOMBOL.has(n):
		var a: String = TOMBOL[n]
		if not tanya.is_empty():
			jawab({"sabar": 0, "mundur": 1}.get(a, -1))
		elif m.state == "timeout":
			papan.ketuk_pidato(["tembak", "sabar", "mundur"].find(a))
		elif papan.memilih:
			papan.pilih_tombol(a)
		else:
			teriak(a)

func bisa_teriak() -> bool:
	return m.state in ["play", "ambil", "setpiece", "kickoff"] and not m.get_tree().paused

func teriak(k: String) -> void:
	if not bisa_teriak() or perintah == k and sisa > LAMA * 0.7:
		return
	orang.aksi(PERINTAH[k]["gerak"])
	m.hud.sorot(PERINTAH[k]["kata"], orang, Color.WHITE)
	Suara.main("decit", 0.4, 0.8)
	if asisten:
		_usulkan(k)
		return
	_pasang(k)

func _pasang(k: String) -> void:
	dengar = maxf(0.3, dengar - (0.3 if perintah != "" else 0.14))
	perintah = k
	sisa = LAMA * (0.45 + 0.55 * dengar) * (1.25 if tahu else 1.0)
	papan.kilat()
	if dengar < 0.42:
		m.hud.show_msg("Kebanyakan teriak, pemain bingung", Color("ffd23a"), 1.6)

## Asisten hanya mengusulkan; pelatih kepala menimbang seberapa ia percaya dan seberapa masuk akal.
func _usulkan(k: String) -> void:
	var beda: int = m.score[0] - m.score[1]
	var cocok := 0.0
	match k:
		"tekan": cocok = 0.25 if beda < 0 else (-0.1 if beda > 1 else 0.05)
		"mundur": cocok = 0.25 if beda > 0 and m.half == 2 else (-0.3 if beda < 0 else 0.0)
		"sabar": cocok = 0.15 if beda > 0 else 0.0
		"tembak": cocok = 0.15 if m.gaya(1) == "rapat" else (0.1 if beda < 0 else 0.0)
	var mau: bool = m.rng.randf() < 0.3 + 0.55 * float(c.get("percaya", 40.0)) / 100.0 + cocok + (0.1 if tahu else 0.0)
	m.get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
		if not is_instance_valid(kepala) or m.state == "end":
			return
		kepala.face_toward(orang.global_position)
		kepala.aksi("angguk" if mau else "geleng")
		m.hud.sorot("Boleh!" if mau else "Belum.", kepala, Color("9fe870") if mau else Color("ffb0a0"))
		if mau:
			_pasang(k)
			_nilai = {"t": 26.0, "skor": m.score.duplicate()})

# ------------------------------------------------------------------ ganti pemain
func bisa_ganti(r: int, j: int) -> bool:
	var d: Array = m.teams[0]["pemain"]
	return ganti.is_empty() and r in range(5) and j >= 5 and j < d.size() and m.role_of(0, r) != null and (r == 0) == (int(d[j]["posisi"]) == 0) \
		and not (m.kartu != null and m.kartu.kena_merah(0, j)) and m.state in ["play", "ambil", "setpiece", "kickoff"] and m.setpiece_taker != m.role_of(0, r)

func minta_ganti(r: int, j: int) -> void:
	if not bisa_ganti(r, j):
		return
	if asisten:
		var mau: bool = m.rng.randf() < 0.35 + 0.5 * float(c.get("percaya", 40.0)) / 100.0 + 0.4 * m.lelah(m.role_of(0, r))
		orang.aksi("obrol_a", 1.2)
		kepala.aksi("angguk" if mau else "geleng")
		m.hud.sorot("Boleh!" if mau else "Tahan dulu.", kepala, Color("9fe870") if mau else Color("ffb0a0"))
		if not mau:
			return
	_mulai_ganti(r, j)

func _mulai_ganti(r: int, j: int) -> void:
	var d: Dictionary = m.teams[0]["pemain"][j]
	ganti = {"r": r, "j": j, "fase": "keluar", "t": 0.0, "p": m.role_of(0, r)}
	if cadangan != null:
		cadangan.kit = Pemain.Rupa.seragam(m.teams[0], j, r == 0)
		cadangan.ganti_orang(m.teams[0]["tampil"][j], m._benih(0, j))
		_namai(cadangan, d)
	m.hud.sorot("GANTI", orang, Color("ffd23a"))
	orang.aksi("lambai", 1.0)

func _langkah_ganti(dt: float) -> void:
	if cadangan == null:
		return
	var siap_di := Vector3(ZONA - 0.7, 0, -m.HZ - 0.75)
	if ganti.is_empty():
		var bangku := Vector3(ZONA - 2.4, 0, _z() - 0.15)
		if m.flat_dist(cadangan.global_position, bangku) > 0.4:
			m.go_to(cadangan, bangku, 0.5)
		else:
			cadangan.move_dir = Vector3.ZERO
			cadangan.face_toward(m.ball.global_position)
		return
	ganti["t"] = float(ganti["t"]) + dt
	if m.flat_dist(cadangan.global_position, siap_di) > 0.25:
		m.go_to(cadangan, siap_di, 0.8)
	else:
		cadangan.move_dir = Vector3.ZERO
		cadangan.face_toward(ganti["p"].global_position)
	var p = ganti["p"]
	if p.keluar:
		ganti = {}
		return
	# sampai di garis, atau bola sedang mati lama: tukar badan persis di tempat masing-masing
	if m.flat_dist(p.global_position, Vector3(ZONA, 0, -m.HZ - 0.25)) < 0.75 and m.flat_dist(cadangan.global_position, siap_di) < 0.9:
		_tukar(p)
	elif float(ganti["t"]) > 14.0:
		_tukar(p)

func _tukar(p) -> void:
	var r: int = ganti["r"]
	var j: int = ganti["j"]
	var a: Vector3 = p.global_position
	var b: Vector3 = cadangan.global_position
	var fa: Vector3 = p.facing
	var fb: Vector3 = cadangan.facing
	m.tukar_urutan(0, r, j)
	m.pasang_susunan(0)
	cadangan.kit = Pemain.Rupa.seragam(m.teams[0], j, r == 0)
	cadangan.ganti_orang(m.teams[0]["tampil"][j], m._benih(0, j))
	_namai(cadangan, m.teams[0]["pemain"][j])
	if float(ganti["t"]) <= 14.0:
		p.taruh(b, fb)
		cadangan.taruh(a, -fa)
	ganti = {}
	Suara.main("tepuk", 0.35)

# ------------------------------------------------------------------ time-out
func bisa_waktu() -> bool:
	return jatah[m.half - 1] > 0 and not minta and m.state != "timeout" and m.state in ["play", "ambil", "setpiece", "kickoff", "goal", "ulang"]

func minta_waktu() -> void:
	if not bisa_waktu():
		return
	if asisten and m.rng.randf() > 0.4 + 0.5 * float(c.get("percaya", 40.0)) / 100.0:
		kepala.aksi("geleng")
		m.hud.sorot("Simpan dulu.", kepala, Color("ffb0a0"))
		return
	minta = true
	orang.aksi("lambai", 1.2)
	m.hud.show_msg("Time-out saat bola mati", Color.WHITE, 1.4)

## Aturannya: time-out diberikan saat tim yang memintanya memegang bola mati.
func _cek_waktu() -> void:
	if not minta or m._tirai:
		return
	var punya: bool = m.state == "ambil" and m.setpiece_taker != null and m.setpiece_taker.team == 0 and m._jenis_mati in ["samping", "sudut", "gawang", "bebas"] and m.state_t < 1.6
	if not punya and not (m.state == "kickoff" and m._kick_tim == 0 and m.state_t < 1.0):
		return
	minta = false
	jatah[m.half - 1] -= 1
	_balik = {"kickoff": m.state == "kickoff", "jenis": m._jenis_mati, "pos": m._tujuan_mati}
	Suara.main("peluit", 0.5)
	m._buka_tirai(_kumpul)

func _kumpul() -> void:
	m.state = "timeout"
	m.state_t = 0.0
	_adegan_t = 0.0
	perintah = ""
	if not ganti.is_empty():
		_tukar(ganti["p"])
	var pusat := pusat_kumpul()
	(kepala if asisten else orang).taruh(pusat + Vector3(0, 0, -1.15), Vector3(0, 0, 1))
	if asisten:
		orang.taruh(pusat + Vector3(1.0, 0, -1.0), Vector3(-0.3, 0, 1).normalized())
	var i := 0
	for p in m.team_players[0]:
		var a: float = lerpf(-1.25, 1.25, i / maxf(1.0, m.team_players[0].size() - 1.0))
		var q := pusat + Vector3(sin(a) * 1.25, 0, cos(a) * 0.85 - 0.1)
		p.lapis_lengan = ""
		p.taruh(q, (pusat + Vector3(0, 0, -1.15) - q).normalized())
		p.move_dir = Vector3.ZERO
		i += 1
	if cadangan != null:
		cadangan.taruh(pusat + Vector3(-1.9, 0, -0.7), Vector3(1, 0, 0.1).normalized())
	for p in m.team_players[1]:      # lawan berkumpul di pihaknya sendiri
		var a: float = TAU * p.role / 5.0
		p.taruh(Vector3(5.2 + sin(a) * 1.1, 0, -8.6 + cos(a) * 1.0), Vector3(-sin(a), 0, -cos(a)))
		p.move_dir = Vector3.ZERO
	m.ball.holder = null
	m.ball.place(m._tujuan_mati if not _balik["kickoff"] else Vector3.ZERO)
	(kepala if asisten else orang).aksi("obrol_a")

func pusat_kumpul() -> Vector3:
	return Vector3(ZONA + 1.6, 0, -m.HZ + 0.5)

func adegan(dt: float) -> void:
	_adegan_t += dt
	var bicara = kepala if asisten else orang
	for p in badan() + m.team_players[0] + m.team_players[1]:
		p.move_dir = Vector3.ZERO
	if bicara.action_t <= 0.0 and _adegan_t > 0.4:
		bicara.aksi(["obrol_a", "obrol_b", "obrol_c", "atur_kawan"][m.rng.randi() % 4])
	if _adegan_t > 14.0:      # wasit memanggil
		pilih_pidato("tenang" if m.score[0] >= m.score[1] else "semangat")

func pilih_pidato(k: String) -> void:
	if m.state != "timeout" or m._tirai:
		return
	pidato = k
	pidato_t = LAMA_PIDATO
	for t in 2:
		for i in (m.segar[t] as Array).size():
			m.segar[t][i] = minf(1.0, float(m.segar[t][i]) + (0.10 if t == 0 else 0.05))
	m.semangat[1] *= 0.5
	for p in m.team_players[0]:
		p.aksi("angguk" if k == "tenang" else "sorak", 1.1, m.rng.randf_range(0.9, 1.1))
	(kepala if asisten else orang).aksi("sorak" if k != "tenang" else "angguk", 1.0)
	Suara.main("tepuk", 0.5)
	m.state_t = -99.0      # papan pidatonya menutup, adegannya sebentar lagi selesai
	m.get_tree().create_timer(1.0, false).timeout.connect(func() -> void:
		if m.state == "timeout":
			m._buka_tirai(_lanjut))

func _lanjut() -> void:
	orang.taruh(Vector3(ZONA + 1.8, 0, _z()), Vector3(0, 0, 1))
	if asisten:
		kepala.taruh(Vector3(ZONA + 3.4, 0, _z()), Vector3(0, 0, 1))
	if cadangan != null:
		cadangan.taruh(Vector3(ZONA - 2.4, 0, _z() - 0.15), Vector3(0, 0, 1))
	if _balik["kickoff"]:
		m.start_kickoff(0)
		return
	m._setpiece(0, _balik["jenis"], _balik["pos"])
	for p in m.players:
		var v: Vector2 = m.tempat_jaga(p.team, p.role)
		var s: float = m.attack_sign(p.team)
		var geser: float = clampf(_balik["pos"].x * 0.35, -4.0, 4.0)
		if p.role != 0:
			p.taruh(Vector3(clampf(v.x * s + geser, -m.HX + 1.0, m.HX - 1.0), 0, v.y * s), Vector3(s, 0, 0))
		else:
			p.taruh(Vector3(-s * (m.HX - 0.8), 0, 0), Vector3(s, 0, 0))
	if m.setpiece_taker != null:
		var q: Vector3 = _balik["pos"]
		m.setpiece_taker.taruh(q - Vector3(signf(q.x) * 1.4 * float(absf(q.x) < 18.0), 0, signf(q.z) * 1.2), Vector3(1, 0, 0))

# ------------------------------------------------------------------ pertanyaan singkat
func _bertanya(dt: float) -> void:
	if not tanya.is_empty():
		tanya["t"] = float(tanya["t"]) - dt / maxf(0.5, laju)
		if float(tanya["t"]) <= 0.0 or not m.state in ["play", "ambil", "setpiece", "kickoff"]:
			tanya = {}
		return
	_tanya_cd -= dt
	if _tanya_cd > 0.0 or m.state != "play" or not ganti.is_empty() or papan.memilih:
		return
	_tanya_cd = 3.0
	var beda: int = m.score[0] - m.score[1]
	var akhir: bool = m.half == 2 and m.clock < m.half_time * 0.3
	for r in range(1, 5):      # capek atau sudah kartu kuning
		var p = m.role_of(0, r)
		if p == null:
			continue
		var j: int = m.saran_ganti(0, r)
		if j < 0:
			continue
		if m.kartu != null and m.kartu.punya_kuning(p) and not _sudah.has("k%d" % p.number):
			_ajukan("k%d" % p.number, "%s sudah kartu kuning" % p.nama, [["Ganti", "ganti", _mulai_ganti.bind(r, j)], ["Tahan", "perisai", _tahan.bind(p)]])
			return
		if float(m.segar[0][r]) < 0.42 and not _sudah.has("c%d" % p.number):
			_ajukan("c%d" % p.number, "%s mulai habis napas" % p.nama, [["Ganti", "ganti", _mulai_ganti.bind(r, j)], ["Tahan", "lari", _tahan.bind(p)]])
			return
	if m.langgar[0] >= m.BATAS_LANGGAR and not _sudah.has("l%d" % m.half):
		_ajukan("l%d" % m.half, "Satu pelanggaran lagi, tendangan sepuluh meter", [["Main bersih", "perisai", _pasang.bind("mundur")], ["Biarkan", "tekan", Callable()]])
	elif akhir and beda == 1 and not _sudah.has("unggul"):
		_ajukan("unggul", "Unggul satu gol. Sisanya bagaimana?", [["Kunci", "mundur", _pasang.bind("mundur")], ["Cari gol", "sasaran", _pasang.bind("tekan")]])
	elif akhir and beda in [-1, -2] and not _sudah.has("kiper"):
		_ajukan("kiper", "Tertinggal. Kiper ikut maju?", [["Maju", "power", func() -> void: _kiper_t = 25.0], ["Jangan", "sarung", Callable()]])

func _ajukan(k: String, teks: String, opsi: Array) -> void:
	_sudah[k] = true
	_tanya_cd = 20.0
	tanya = {"jenis": k, "teks": teks, "opsi": opsi, "t": 7.0, "lama": 7.0}
	Suara.main("klik", 0.6)

func jawab(i: int) -> void:
	if tanya.is_empty() or i < 0 or i >= tanya["opsi"].size():
		return
	var cb: Callable = tanya["opsi"][i][2]
	tanya = {}
	orang.aksi("angguk", 0.8)
	if cb.is_valid():
		cb.call()

func _tahan(p) -> void:
	m.hud.sorot("Masih kuat!", p, Color("9fe870"))
	m.segar[0][p.role] = minf(1.0, float(m.segar[0][p.role]) + 0.06)

# ------------------------------------------------------------------ tiap langkah
func alih_cepat() -> void:
	cepat = not cepat
	Suara.main("klik", 0.5)

## Ada peluang: tempo kembali biasa supaya tidak terlewat.
func genting() -> bool:
	if m.state != "play" or m.sedang_penalti() or not tanya.is_empty() or papan.memilih:
		return true
	var b: Vector3 = m.ball.global_position
	return absf(b.x) > m.HX - 8.5 and (m.ball.holder == null or m.ball.holder.role != 0)

func normalkan() -> void:
	laju = 1.0
	Engine.time_scale = m._tempo

func langkah(dt: float) -> void:
	# gerak lambat sesudah gol menurunkan tempo sendiri; itu tidak diganggu
	if Engine.time_scale >= m._tempo * 0.99:
		laju = move_toward(laju, 2.0 if cepat and not genting() else 1.0, dt * (1.6 if not genting() else 5.0))
		if m._generasi != 0 and m._generasi == m._generasi_tempo:
			Engine.time_scale = m._tempo * laju
	if m.state == "timeout":
		return
	_jalan()
	dengar = minf(1.0, dengar + dt * 0.022)
	if m.state == "play":
		_main_total += dt
		for p in m.team_players[0]:
			var i := int(p.data.get("i", p.role))
			main_t[i] = float(main_t.get(i, 0.0)) + dt
		if sisa > 0.0:
			sisa -= dt
			if sisa <= 0.0:
				perintah = ""
		if pidato_t > 0.0:
			pidato_t -= dt
			if pidato_t <= 0.0:
				pidato = ""
		if _kiper_t > 0.0:
			_kiper_t -= dt
			if m.ball.global_position.x > 0.0 and m.kiper.boleh_power(0):
				m.kiper.alih_power(0)
	m.bantu_tekan[0] = perintah == "tekan"
	_langkah_ganti(dt)
	_cek_waktu()
	_bertanya(dt)
	_gol_dan_saran(dt)
	if asisten:
		_kepala_sendiri(dt)

func _jalan() -> void:
	var arah: Vector3 = m.arah_stik() if m.hud != null and not papan.memilih else Vector3.ZERO
	var x: float = orang.global_position.x
	var maju := 0.0 if absf(arah.x) < 0.2 or x < TEMPAT.x and arah.x < 0.0 or x > TEMPAT.y and arah.x > 0.0 else arah.x
	orang.move_dir = Vector3(maju, 0, clampf((_z() - orang.global_position.z) * 2.0, -0.4, 0.4))
	orang.stamina = 1.0
	if maju == 0.0:
		orang.move_dir = Vector3.ZERO if absf(_z() - orang.global_position.z) < 0.15 else orang.move_dir
		orang.face_toward(m.ball.global_position)
	if kepala != null:
		var q := Vector3(ZONA + 3.4 if x < ZONA + 2.6 else ZONA + 0.6, 0, _z())
		if m.flat_dist(kepala.global_position, q) > 0.5:
			m.go_to(kepala, q, 0.4)
		else:
			kepala.move_dir = Vector3.ZERO
			if kepala.action_t <= 0.0:
				kepala.face_toward(m.ball.global_position)

## Kamu ikut bereaksi pada gol; saran asisten dinilai dari apa yang terjadi sesudahnya.
func _gol_dan_saran(dt: float) -> void:
	for t in 2:
		if m.score[t] > _gol_lalu[t]:
			_gol_lalu[t] = m.score[t]
			for o in [orang, kepala]:
				if o != null:
					o.aksi(["sorak", "tinju", "joget"][m.rng.randi() % 3] if t == 0 else "kecewa")
			if not _nilai.is_empty():
				jitu += 1 if t == 0 else -1
				m.hud.show_msg("Saranmu jitu!" if t == 0 else "Saranmu meleset", Color("9fe870") if t == 0 else Color("ffb0a0"), 1.6)
				_nilai = {}
	if not _nilai.is_empty():
		_nilai["t"] = float(_nilai["t"]) - dt
		if float(_nilai["t"]) <= 0.0:
			_nilai = {}

## Pelatih kepala tetap memimpin walau kamu diam: mengganti yang lelah dan memberi perintah sesekali.
func _kepala_sendiri(dt: float) -> void:
	if m.state != "play":
		return
	_tiru_t += dt
	if _tiru_t < 18.0 or perintah != "" or not ganti.is_empty():
		return
	_tiru_t = 0.0
	for r in range(1, 5):
		if m.role_of(0, r) != null and float(m.segar[0][r]) < 0.36:
			var j: int = m.saran_ganti(0, r)
			if j >= 0:
				_mulai_ganti(r, j)
				return
	var beda: int = m.score[0] - m.score[1]
	if m.half == 2 and m.clock < m.half_time * 0.5 and beda != 0:
		var k := "tekan" if beda < 0 else "mundur"
		kepala.aksi(PERINTAH[k]["gerak"])
		m.hud.sorot(PERINTAH[k]["kata"], kepala, Color.WHITE)
		_pasang(k)

# ------------------------------------------------------------------ kamera dan hasil
func kamera_kumpul(t: float) -> Array:
	var q := pusat_kumpul() + Vector3(0, 1.2, -0.7)
	var a := 0.42 - 0.035 * t
	return [q + Vector3(sin(a) * 4.4, 0.75, cos(a) * 4.4), q, 40.0]

func hasil() -> Dictionary:
	var bagian := {}
	for i in main_t:
		bagian[i] = clampf(float(main_t[i]) / maxf(1.0, _main_total), 0.0, 1.0)
	var baik := -1
	if not (m.nilai_akhir as Array).is_empty():
		var p = m.semua[m.nilai_akhir[1]]
		if p.team == 0:
			baik = int(p.data.get("i", -1))
	return {"main": bagian, "terbaik": baik, "jitu": jitu}
