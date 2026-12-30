extends RefCounted
## Berantem di Jelajah Kampung. Tiga tombol: pukul, tendang, tangkis. Lawan ancang-ancang dulu; tandanya kuning bisa ditangkis,
## merah harus dihindari. Menangkis tepat waktu membuatnya limbung. Napas membatasi: asal pencet malah kehabisan tenaga.
## Yang kalah terduduk pusing, tidak lebih dari itu.

const Fx = preload("res://scripts/fx.gd")
## klip: [detik kena menurut klipnya, jangkauan, sakitnya terhadap pukulan biasa, dorongan mundur]
const JURUS := {"jab": [0.15, 1.12, 0.8, 0.10], "silang": [0.24, 1.18, 1.35, 0.2], "dorong_kaki": [0.30, 1.45, 1.6, 0.55]}
## Kekuatan preman di tiap bab: tenaga, sakit pukulannya, detik ancang-ancang, sering menangkis, jeda antar serangan.
const MUTU := [{"hp": 70.0, "sakit": 9.0, "ancang": 0.62, "tangkis": 0.18, "jeda": 1.25}, {"hp": 95.0, "sakit": 12.0, "ancang": 0.52, "tangkis": 0.28, "jeda": 1.05},
	{"hp": 90.0, "sakit": 13.0, "ancang": 0.46, "tangkis": 0.34, "jeda": 0.95}, {"hp": 120.0, "sakit": 16.0, "ancang": 0.40, "tangkis": 0.42, "jeda": 0.8}]
## Berapa pukulan beruntun yang membuatnya oleng; sesudah itu ia menutup diri dan membalas. Jadi memencet terus tidak bisa mengunci lawan.
const OLENG := [3, 2, 2, 1]
const HARGA := {"jab": 9.0, "silang": 13.0, "dorong_kaki": 24.0}

var g                        # jelajah.gd
var lawan := []
var napas := 100.0
var tangkis := false
var _tangkis_t := 0.0
var sisi_kamera := -0.75     # kamera berdiri di sisi gang yang lapang, tidak di balik tiang rumah
var _serang := {}            # serangan kita yang sedang berjalan: {"klip", "t", "ke"}
var _nanti := ""             # tombol yang ditekan sesaat sebelum gerakan sebelumnya selesai
var _urut := 0
var _urut_t := 0.0
var _limbung := 0.0          # kita kena telak: sebentar tidak bisa apa-apa
var _giliran = null          # yang boleh menyerang; yang lain mengitari
var _habis := 0.0
var _mutu := {}
var _oleng := 3
var _r := RandomNumberGenerator.new()

func mulai(jelajah, daftar: Array, bab: int) -> void:
	g = jelajah
	lawan = daftar
	_mutu = MUTU[clampi(bab, 0, 3)]
	_oleng = OLENG[clampi(bab, 0, 3)]
	_r.randomize()
	var ke: Vector3 = lawan[0].global_position - g.me.global_position
	sisi_kamera = -0.75 if (g.me.global_position.z - 7.0) * signf(ke.x) > 0.0 else 0.75
	for p in lawan:
		p.kata("", 0.01)
		p.hp = _mutu["hp"]
		p.hp_penuh = _mutu["hp"]
		p.serang = {}
		p.serang_t = _r.randf_range(0.9, 1.6)
		p.limbung = 0.0
		p.beruntun = 0
		p.beruntun_t = 0.0
		p.kalah = false
		p.ribut = true
		p.lapis_lengan = "siap_pukul"
	g.me.lapis_lengan = "siap_pukul"

func terdekat():
	var pilih = null
	var d := 99.0
	for p in lawan:
		if not p.kalah:
			var j: float = g.flat_dist(p.global_position, g.me.global_position)
			if j < d:
				d = j
				pilih = p
	return pilih

# ------------------------------------------------------------------ kita
func tekan(n: String) -> void:
	match n:
		"bola":
			_coba("jab" if _urut % 3 != 2 else "silang")
		"bicara":
			_coba("dorong_kaki")
		"lari":
			tangkis = true
			_tangkis_t = 0.0

func lepas(n: String) -> void:
	if n == "lari":
		tangkis = false

func _coba(k: String) -> void:
	if _limbung > 0.0 or tangkis:
		return
	if not _serang.is_empty() or g.me.action_t > 0.06:
		_nanti = k
		return
	if napas < HARGA[k]:
		g.hud.sentil("Habis napas")
		return
	napas -= HARGA[k]
	_nanti = ""
	_urut += 1
	_urut_t = 0.9
	g.me.aksi(k)
	_serang = {"klip": k, "t": float(JURUS[k][0])}

func langkah(dt: float) -> String:
	var me = g.me
	_limbung = maxf(0.0, _limbung - dt)
	_urut_t -= dt
	if _urut_t <= 0.0:
		_urut = 0
	_tangkis_t += dt
	if not tangkis and _serang.is_empty():
		napas = minf(100.0, napas + 24.0 * dt)
	var t = terdekat()
	me.lapis_lengan = "tangkis" if tangkis and _limbung <= 0.0 else "siap_pukul"
	if t != null:
		me.hadap = t.global_position
		me.tatap = t.kepala()
	if _nanti != "" and _serang.is_empty() and me.action_t <= 0.06 and _limbung <= 0.0:
		_coba(_nanti)
	if not _serang.is_empty():
		_serang["t"] -= dt
		if _serang["t"] <= 0.0:
			_kena_lawan(_serang["klip"])
			_serang = {}
	for p in lawan:
		_lawan(p, dt)
	if g.darah_muka > 0.0:
		g.tenaga = maxf(g.tenaga, 0.0)
	if g.tenaga <= 0.0:
		return "kalah"
	if t == null:
		_habis += dt
		return "menang" if _habis > 1.4 else ""
	if g.flat_dist(t.global_position, me.global_position) > 9.5:
		return "kabur"
	return ""

func _kena_lawan(k: String) -> void:
	var me = g.me
	for p in lawan:
		if p.kalah:
			continue
		var j: Vector3 = p.global_position - me.global_position
		j.y = 0
		if j.length() > JURUS[k][1] or me.facing.angle_to(j.normalized()) > 0.95:
			continue
		var siaga: bool = p.serang.is_empty() and p.limbung <= 0.0
		var tahan: bool = siaga and (p.beruntun >= _oleng and k != "dorong_kaki" or _r.randf() < float(_mutu["tangkis"]) * (0.5 if k == "dorong_kaki" else 1.0))
		var s: float = 9.0 * float(JURUS[k][2])
		if tahan:
			p.hp -= s * 0.15
			p.aksi("tahan")
			p.sentak(j.normalized() * 0.06)
			p.serang_t = minf(p.serang_t, 0.12)      # habis menangkis langsung membalas
			_giliran = p
			Suara.main("sentuh", 1.0, 0.7, p.global_position)
			continue
		if p.limbung > 0.0:
			s *= 1.6
		_pukul(p, p.kepala() if k != "dorong_kaki" else p.global_position + Vector3(0, 1.1, 0), j.normalized(), s, k)
		p.hp -= s
		p.sentak(j.normalized() * float(JURUS[k][3]))
		p.beruntun += 1
		p.beruntun_t = 1.6
		if p.hp <= 0.0:
			p.roboh()
		elif p.serang.is_empty() or p.beruntun <= _oleng and k != "jab":
			p.aksi("kena")
			p.serang = {}
			p.serang_t = maxf(p.serang_t, 0.4)
		return
	if _serang.get("klip", "") == k:
		Suara.main("oper", 0.25, 1.7, me.global_position)

func _pukul(p, di: Vector3, arah: Vector3, sakit: float, k: String) -> void:
	var keras := clampf(sakit / 16.0, 0.2, 1.0)
	Fx.pukulan(g, di + arah * -0.12, arah, keras if k != "dorong_kaki" else 0.0, Settings.darah)
	Suara.main("jatuh" if k == "dorong_kaki" else "tendang", 0.55 + 0.4 * keras, _r.randf_range(0.72, 0.85), di)
	g.guncang = maxf(g.guncang, 0.35 + 0.5 * keras)
	g.beku = 0.045 + 0.04 * keras
	if k != "dorong_kaki":
		if p == g.me:
			g.set_darah(1.0 - g.tenaga / 100.0)
		else:
			p.set_darah(1.0 - maxf(p.hp - sakit, 0.0) / p.hp_penuh)

# ------------------------------------------------------------------ lawan
func _lawan(p, dt: float) -> void:
	if p.kalah:
		return
	var me = g.me
	var j: Vector3 = me.global_position - p.global_position
	j.y = 0
	var d := j.length()
	p.hadap = me.global_position
	p.tatap = me.global_position + Vector3(0, 1.6, 0)
	p.lapis_lengan = "siap_pukul"
	p.base_speed = 2.7
	p.limbung = maxf(0.0, p.limbung - dt)
	p.beruntun_t -= dt
	if p.beruntun_t <= 0.0:
		p.beruntun = 0
	if p.limbung > 0.0:
		return
	if not p.serang.is_empty():
		p.serang["t"] -= dt
		if p.serang["t"] <= 0.0:
			_kena_kita(p, p.serang["klip"])
			p.serang = {}
			p.serang_t = float(_mutu["jeda"]) * _r.randf_range(0.7, 1.35)
			_giliran = null
		return
	if _giliran == null or _giliran.kalah or _giliran.limbung > 0.0:
		_giliran = p
	var arah := j.normalized()
	if _giliran != p:      # mengitari sambil menunggu
		p.move_dir = (arah.rotated(Vector3.UP, PI * 0.5) * 0.6 + arah * clampf(d - 2.3, -1.0, 1.0)).limit_length(1.0) * 0.6
		return
	p.serang_t -= dt
	if d > 1.02:
		p.move_dir = arah * clampf((d - 0.9) * 1.6, 0.35, 1.0)
	elif d < 0.72:
		p.move_dir = -arah * 0.4
	if p.serang_t <= 0.0 and d < 1.25 and p.action_t <= 0.0:
		var k: String = ["jab", "silang", "dorong_kaki"][_r.rand_weighted(PackedFloat32Array([0.45, 0.33, 0.22]))]
		var ancang: float = float(_mutu["ancang"]) * (1.25 if k == "dorong_kaki" else 1.0)
		p.serang = {"klip": k, "t": ancang, "lama": ancang}
		p.aksi(k, -1.0, clampf(float(JURUS[k][0]) / ancang, 0.35, 1.3))
	elif p.serang_t <= 0.0:
		p.serang_t = 0.1

func _kena_kita(p, k: String) -> void:
	var me = g.me
	var j: Vector3 = me.global_position - p.global_position
	j.y = 0
	if j.length() > float(JURUS[k][1]) + 0.08 or p.facing.angle_to(j.normalized()) > 0.9:
		return
	var sakit: float = float(_mutu["sakit"]) * float(JURUS[k][2])
	if tangkis and _limbung <= 0.0 and k != "dorong_kaki":
		if _tangkis_t < 0.24:      # tepat waktu
			p.limbung = 1.3
			p.aksi("kena", -1.0, 0.7)
			napas = minf(100.0, napas + 20.0)
			g.hud.sentil("Tepat!")
			Suara.main("tepis", 0.8, 1.2, me.global_position)
			return
		napas -= 20.0
		me.aksi("tahan")
		me.sentak(j.normalized() * 0.08)
		Suara.main("sentuh", 1.0, 0.7, me.global_position)
		if napas > 0.0:
			g.tenaga -= sakit * 0.12
			return
		napas = 0.0      # tangkisan jebol
	g.tenaga -= sakit
	tangkis = false
	_serang = {}
	_nanti = ""
	_limbung = 0.32
	_pukul(me, me.global_position + Vector3(0, 1.58 if k != "dorong_kaki" else 1.1, 0), j.normalized(), sakit, k)
	me.aksi("kena" if g.tenaga > 0.0 else "roboh")
	me.sentak(j.normalized() * float(JURUS[k][3]))

func bubar() -> void:
	for p in lawan:
		p.ribut = false
		p.serang = {}
		if not p.kalah:
			p.lapis_lengan = ""
	g.me.lapis_lengan = ""
