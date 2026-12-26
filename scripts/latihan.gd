extends Node3D
## Latihan di lapangan: kerucut, sasaran, pagar, kucing-kucingan, belajar gocekan, main bebas, dan tutorial.
## match.gd memegang bola dan pemain; di sini hanya aturan tiap latihan.

const Gaya = preload("res://scripts/gaya.gd")
const Efek = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")

## batas: skor untuk nilai C, B, A, S di tingkat Mudah. naik: kemampuan yang bertambah saat pertama dapat A lalu S.
const JENIS := {
	"giring": {"nama": "Giring zig-zag", "ikon": "sepatu", "arti": "Bawa bola melewati lingkaran di samping kerucut. 45 detik.", "satuan": "lingkaran", "batas": [6, 10, 14, 18], "naik": ["gocek", "lari"]},
	"tembak": {"nama": "Tembak sasaran", "ikon": "bola", "arti": "10 tembakan. Gol bernilai 1, kena sasaran bernilai 3.", "satuan": "poin", "batas": [6, 10, 15, 20], "naik": ["tembak"]},
	"bebas": {"nama": "Tendangan bebas", "ikon": "latihan", "arti": "5 tendangan bebas melewati pagar pemain dan kiper.", "satuan": "gol", "batas": [1, 2, 3, 4], "naik": ["tembak", "oper"]},
	"penalti": {"nama": "Adu penalti", "ikon": "sarung", "arti": "5 penalti lawan kiper.", "satuan": "gol", "batas": [2, 3, 4, 5], "naik": ["tembak"]},
	"rondo": {"nama": "Kucing-kucingan", "ikon": "oper", "arti": "Oper terus, jangan sampai direbut. 60 detik.", "satuan": "operan", "batas": [8, 14, 20, 27], "naik": ["oper"]},
	"gocek": {"nama": "Belajar gocekan", "ikon": "gocek", "arti": "Ikuti gocekan yang diminta. Ada 29 gerakan. 60 detik.", "satuan": "gocekan", "batas": [4, 8, 12, 16], "naik": ["gocek"]},
}
const TINGKAT := ["Mudah", "Sedang", "Sulit"]
const KALI := [1.0, 1.25, 1.5]
const HURUF := ["C", "B", "A", "S"]
const WARNA := {"-": Color("6d8296"), "C": Color("b9c6d6"), "B": Color("4aa8ff"), "A": Color("35e0a0"), "S": Color("ff9a3a")}
const HADIAH := [30, 60, 100, 200]      # koin, sekali untuk tiap nilai di tiap latihan
const TUTORIAL := [
	["gerak", "Gerak", "Dorong stik kiri ke lingkaran.", "Dorong stik kiri ke lingkaran."],
	["lari", "Lari", "Tahan tombol LARI sambil bergerak ke lingkaran.", "Tahan %s sambil bergerak ke lingkaran."],
	["oper", "Oper", "Arahkan ke teman, ketuk OPER.", "Arahkan ke teman, tekan %s."],
	["terobos", "Terobos", "Ketuk TEROBOS supaya teman lari menyambut bola.", "Tahan %s sebentar, lalu lepas."],
	["tembak", "Tembak", "Tahan TEMBAK, arahkan ke gawang, lalu lepas. Cetak gol.", "Tahan %s, arahkan ke gawang, lalu lepas. Cetak gol."],
	["gocek", "Gocek", "Ketuk GOCEK, atau geser jari di tombolnya.", "Tekan %s, atau dorong stik kanan."],
	["jurus", "Jurus", "Ketuk JURUS: Sodok Lewat. Tahan JURUS: Congkel Putar.", "Ketuk %s: Sodok Lewat. Tahan %s: Congkel Putar."],
	["ganti", "Ganti pemain", "Lawan pegang bola. Ketuk GANTI.", "Lawan pegang bola. Tekan %s."],
	["rebut", "Rebut bola", "Dekati lawan, ketuk REBUT.", "Dekati lawan, tahan %s."]]

var m                          # match.gd
var tingkat := 0
var langkah_ke := 0            # tutorial
var minta := ""                # gocekan yang diminta
var isyarat := ""
var waktu := 45.0
var runtun := 0
var _titik := Vector3.ZERO
var _cincin: Array[MeshInstance3D] = []
var _kerucut: Array[Vector3] = []
var _ke := 0
var _arah := 1
var _jeda := 0.0
var _teks: Label
var _judul: Label
var _bilah: Control
var _curi := 0.0
var _pagar := []
var _kena := false
var _urut := []

static func ada(mode: String) -> bool:
	return mode in ["giring", "bebas", "rondo", "gocek", "santai", "tutorial"]

static func peran(mode: String, t: int, tingkat_ := 0) -> Array:
	match mode:
		"tembak", "penalti":
			return [4] if t == 0 else [0]
		"oper":
			return [1, 2, 3, 4] if t == 0 else []
		"giring", "gocek":
			return [4] if t == 0 else []
		"bebas":
			return [4] if t == 0 else [0, 1, 2, 3]
		"rondo":
			return [1, 2, 3, 4] if t == 0 else ([2] if tingkat_ == 0 else [2, 3])
		"santai":
			return [1, 2, 3, 4] if t == 0 else [0]
		"tutorial":
			return [2, 3, 4] if t == 0 else [0, 2]
	return [0, 1, 2, 3, 4]

## Nilai huruf dari skor mentah; tingkat sulit memberi poin lebih banyak.
static func poin(skor: int, tingkat_: int) -> int:
	return roundi(skor * 100 * KALI[tingkat_])

static func huruf(jenis: String, p: int) -> String:
	var h := "-"
	if JENIS.has(jenis):
		for i in 4:
			if p >= int(JENIS[jenis]["batas"][i]) * 100:
				h = HURUF[i]
	return h

func _ready() -> void:
	tingkat = int(m.cfg.get("sulit", 0))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	match m.mode:
		"giring":
			waktu = 45.0
			for i in 7:
				_kerucut.append(Vector3(-13.5 + i * 4.5, 0, 0))
				_buat_kerucut(_kerucut[-1])
		"tembak":
			for i in 2:
				_cincin.append(_buat_cincin(Color("ff9a3a"), 0.36))
				_cincin[-1].rotation_degrees.z = 90
		"rondo":
			waktu = 60.0
		"gocek":
			waktu = 60.0
			_urut = Gaya.DAFTAR.keys()
			var tahu: Dictionary = Data.klub.get("gocek", {})
			_urut.sort_custom(func(a, b) -> bool: return int(tahu.get(a, 0)) < int(tahu.get(b, 0)))
	if m.mode in ["giring", "tutorial"]:
		_cincin.append(_buat_cincin(Color("2fe0ff"), 0.85 if tingkat < 2 else 0.65))
	if m.mode in ["gocek", "tutorial"]:
		_buat_papan()

func mulai() -> void:
	m.state = "play"
	m.state_t = 0.0
	match m.mode:
		"giring":
			_ke = 0
			_arah = 1
			m.ball.place(Vector3(-17.0, 0, 0))
			_pegang(m.human, Vector3(-17.5, 0, 0))
			_pasang_titik()
		"rondo":
			_rondo()
		"gocek":
			_pegang(m.human, Vector3(-8, 0, 0))
			_minta_baru()
		"santai":
			_santai()
		"tutorial":
			_tahap()

func _pegang(p, pos: Vector3, arah := Vector3(1, 0, 0)) -> void:
	m._antre.clear()
	p.siap = false
	p.taruh(pos, arah)
	m.ball.place(pos + arah * 0.55)
	m._give(p)

# ------------------------------------------------------------------ benda di lapangan
func _buat_kerucut(pos: Vector3) -> void:
	var n := Node3D.new()
	for it in [[0.0, 0.17, 0.02, 0.46, Color("ff6a1a")], [0.17, 0.125, 0.075, 0.13, Color("f4f4f4")]]:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.bottom_radius = it[1] + (0.004 if it[0] > 0.0 else 0.0)
		c.top_radius = it[2] + (0.004 if it[0] > 0.0 else 0.0)
		c.height = it[3]
		c.radial_segments = 16
		c.rings = 1
		mi.mesh = c
		var b := StandardMaterial3D.new()
		b.albedo_color = it[4]
		b.roughness = 0.6
		mi.material_override = b
		mi.position.y = it[0] + it[3] * 0.5 + 0.02
		n.add_child(mi)
	var alas := MeshInstance3D.new()
	var k := BoxMesh.new()
	k.size = Vector3(0.4, 0.035, 0.4)
	alas.mesh = k
	var ab := StandardMaterial3D.new()
	ab.albedo_color = Color("d9540f")
	alas.material_override = ab
	alas.position.y = 0.018
	n.add_child(alas)
	n.position = pos
	add_child(n)

func _buat_cincin(col: Color, r: float) -> MeshInstance3D:
	var mi: MeshInstance3D = m._ring(col, r)
	mi.get_parent().remove_child(mi)
	add_child(mi)
	return mi

func _pasang_titik() -> void:
	var c: Vector3 = _kerucut[_ke]
	_titik = c + Vector3(0, 0, (1.0 if _ke % 2 == 0 else -1.0) * [1.5, 1.9, 2.3][tingkat])
	_cincin[0].global_position = _titik + Vector3(0, 0.04, 0)

func pasang_sasaran() -> void:
	var pojok := [Vector2(0.42, -1.1), Vector2(0.42, 1.1), Vector2(1.55, -1.1), Vector2(1.55, 1.1)]
	pojok.shuffle()
	for i in 2:
		_cincin[i].visible = i == 0 or tingkat < 2
		_cincin[i].global_position = Vector3(m.HX - 0.05, pojok[i].x, pojok[i].y)

## Nilai bola yang masuk gawang di titik ini.
func nilai_tembak(b: Vector3) -> int:
	for c in _cincin:
		if c.visible and Vector2(c.global_position.y - b.y, c.global_position.z - b.z).length() < 0.62:
			return 3
	return 1

# ------------------------------------------------------------------ tendangan bebas
func bebas() -> void:
	var sudut: float = m.rng.randf_range(-0.75, 0.75)
	var gawang := Vector3(m.HX, 0, 0)
	var pos: Vector3 = gawang - Vector3(cos(sudut), 0, sin(sudut)) * m.rng.randf_range(8.5, 11.0)
	var ke := (gawang - pos).normalized()
	var sisi := Vector3(-ke.z, 0, ke.x)
	m.ball.place(pos)
	m.human.taruh(pos - ke * 0.5, ke)
	m._give(m.human)
	_kena = false
	_pagar.clear()
	var n: int = [2, 2, 3][tingkat]
	for i in 3:
		var p = m.role_of(1, i + 1)
		if i < n:
			p.taruh(pos + ke * 4.0 + sisi * ((i - (n - 1) * 0.5) * 0.62 + (0.35 if sudut > 0.0 else -0.35)), -ke)
			_pagar.append(p)
		else:
			p.taruh(Vector3(m.HX - 5.0, 0, 5.5 if sudut < 0.0 else -5.5), -ke)

## Kamera di belakang penendang.
func kamera_bebas() -> Array:
	return arah_kamera(m._pos(m.ball) if m.state == "siap_penalti" else m.human.global_position, m.HX)

static func arah_kamera(bola: Vector3, gx: float) -> Array:
	var ke := Vector3(gx, 0, 0) - bola
	ke.y = 0
	ke = ke.normalized()
	var sisi := Vector3(-ke.z, 0, ke.x)
	return [Vector3(bola.x, 0, bola.z) - ke * 5.6 + sisi * 1.3 + Vector3(0, 2.7, 0), Vector3(gx, 0.7, 0) - ke * 2.0]

# ------------------------------------------------------------------ kucing-kucingan
const RONDO := {1: Vector2(-8.5, 0), 2: Vector2(-2.5, -5.2), 3: Vector2(-2.5, 5.2), 4: Vector2(3.5, 0)}
func _rondo() -> void:
	for p in m.team_players[0]:
		p.taruh(Vector3(RONDO[p.role].x, 0, RONDO[p.role].y), (Vector3(-2.5, 0, 0) - Vector3(RONDO[p.role].x, 0, RONDO[p.role].y)).normalized())
	for i in m.team_players[1].size():
		m.team_players[1][i].taruh(Vector3(-2.5 + i * 1.4, 0, 0.4 - i), Vector3(1, 0, 0))
	var a = m.role_of(0, 4)
	_pegang(a, Vector3(RONDO[4].x, 0, 0), Vector3(-1, 0, 0))
	runtun = 0
	_curi = 0.0
	_jeda = 0.8

## Operan sampai ke teman.
func operan() -> void:
	if m.mode == "rondo":
		runtun += 1
		m.drill_score += 1
		if runtun % 5 == 0:
			m.drill_score += 1
			m.hud.show_msg("%d beruntun  +1" % runtun, UI.EMAS, 1.0)
	elif m.mode == "tutorial":
		beres("oper")

func dapat(p) -> void:
	if m.mode == "rondo" and p.team == 1:
		_direbut()
	elif m.mode == "tutorial" and p.team == 0 and _tugas() == "rebut":
		beres("rebut")

func _direbut() -> void:
	m.hud.show_msg("Direbut!", Color("ff7a5a"), 0.9)
	Suara.main("peluit", 0.3)
	_rondo()

# ------------------------------------------------------------------ gocekan
func _minta_baru() -> void:
	minta = _urut[_ke % _urut.size()]
	var t := ["depan", "samping", "belakang", "atas", "bawah", "geser"]
	isyarat = t[_ke % 6]
	_ke += 1
	var pilih: Dictionary = Gaya.sah(m.teams[0].get("gocekan"))
	pilih[isyarat] = minta
	m.teams[0]["gocekan"] = pilih
	_jeda = 0.0
	if minta == "tembok" or absf(m.human.global_position.x) > 13.0 or absf(m.human.global_position.z) > 6.5:
		_pegang(m.human, Vector3(-4, 0, -m.HZ + 1.6) if minta == "tembok" else Vector3(-8, 0, 0))
	_judul.text = String(Gaya.DAFTAR[minta]["nama"])
	_teks.text = {"depan": "Ketuk GOCEK sambil dorong stik ke depan", "samping": "Ketuk GOCEK sambil dorong stik ke samping", "belakang": "Ketuk GOCEK sambil tarik stik ke belakang",
		"atas": "Geser tombol GOCEK ke atas", "bawah": "Geser tombol GOCEK ke bawah", "geser": "Geser tombol GOCEK ke samping"}[isyarat]
	if Pad.aktif:
		var g: String = Pad.nama_tombol(Settings.pad_tombol["gocek"])
		_teks.text = {"depan": g + " + stik kiri ke depan", "samping": g + " + stik kiri ke samping", "belakang": g + " + stik kiri ke belakang",
			"atas": "Stik kanan ke atas", "bawah": "Stik kanan ke bawah", "geser": "Stik kanan ke samping"}[isyarat]

func digocek(jenis: String) -> void:
	if m.mode == "tutorial":
		beres("gocek")
	elif m.mode == "gocek" and _jeda <= 0.0:
		if jenis != minta:
			m.hud.show_msg("Itu %s" % String(Gaya.DAFTAR.get(jenis, {}).get("nama", "lain")).get_slice(" (", 0), Color.WHITE, 0.8)
			return
		m.drill_score += 1
		var tahu: Dictionary = Data.klub.get("gocek", {})
		tahu[jenis] = int(tahu.get(jenis, 0)) + 1
		Data.klub["gocek"] = tahu
		m.hud.show_msg("Bagus!", UI.EMAS, 0.8)
		Efek.kick_flash(m, m.human.global_position + Vector3(0, 1.0, 0))
		_jeda = 1.1

# ------------------------------------------------------------------ main bebas dan tutorial
func _santai() -> void:
	for p in m.players:
		var kp: Vector2 = m.tempat_mulai(p.team, p.role)
		p.taruh(Vector3(kp.x * m.attack_sign(p.team), 0, kp.y), Vector3(m.attack_sign(p.team), 0, 0))
	_pegang(m.role_of(0, 4), Vector3(-1, 0, 0))

func _tugas() -> String:
	return TUTORIAL[langkah_ke][0] if m.mode == "tutorial" and langkah_ke < TUTORIAL.size() else ""

func _tahap() -> void:
	var t: Array = TUTORIAL[langkah_ke]
	_jeda = 0.0
	m._last_kick_jenis = ""
	_judul.text = "%d. %s" % [langkah_ke + 1, t[1]]
	var fungsi: String = {"lari": "lari", "oper": "oper", "terobos": "terobos", "tembak": "tembak", "gocek": "gocek", "jurus": "jurus", "ganti": "ganti", "rebut": "oper"}.get(t[0], "")
	_teks.text = t[2] if not Pad.aktif else (t[3] % [Pad.nama_tombol(Settings.pad_tombol[fungsi]), Pad.nama_tombol(Settings.pad_tombol[fungsi])] if t[3].count("%s") > 1 else (t[3] % Pad.nama_tombol(Settings.pad_tombol[fungsi]) if "%s" in t[3] else t[3]))
	_bilah.queue_redraw()
	var aku = m.role_of(0, 4)
	for p in m.team_players[0]:
		if p != aku:
			p.taruh(Vector3(-1.0 if p.role == 2 else 1.0, 0, -4.0 if p.role == 2 else 4.0), Vector3(1.0 if t[0] == "terobos" else -1.0, 0, 0))
	var lawan = m.role_of(1, 2)
	lawan.taruh(Vector3(15, 0, 8.5), Vector3(-1, 0, 0))
	m._pegang_kendali(aku)
	_cincin[0].visible = t[0] in ["gerak", "lari"]
	match t[0]:
		"gerak":
			_pegang(aku, Vector3(-8, 0, 0))
			_titik = Vector3(-3, 0, 3)
		"lari":
			_pegang(aku, Vector3(-10, 0, 3))
			_titik = Vector3(3, 0, -3)
		"tembak":
			_pegang(aku, Vector3(10, 0, 1.5))
		"ganti", "rebut":
			aku.taruh(Vector3(-2, 0, 1), Vector3(1, 0, 0))
			_pegang(lawan, Vector3(2.5, 0, 0), Vector3(-1, 0, 0))
			m._pegang_kendali(aku)
			if t[0] == "ganti":
				m.human = aku
		_:
			_pegang(aku, Vector3(-7, 0, 0))
	_cincin[0].global_position = _titik + Vector3(0, 0.04, 0)

func beres(apa: String) -> void:
	if _tugas() != apa or _jeda > 0.0:
		return
	_jeda = 1.3
	m.drill_score += 1
	m.hud.show_msg("Bagus!", UI.EMAS, 1.0)
	Suara.main("naik", 0.6)

func _buat_papan() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"tepi": UI.KUNYIT, "sudut": [14.0, 14.0, 14.0, 14.0]}).isian(18, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	_judul = UI.judul("", 26, UI.KAIN)
	_teks = UI.label("", 19, UI.KAIN, false)
	for l in [_judul, _teks]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_bilah = Control.new()
	_bilah.custom_minimum_size = Vector2(430, 12)
	_bilah.draw.connect(func() -> void:
		if m.mode == "tutorial":
			var n := TUTORIAL.size()
			var lb := _bilah.size.x / n
			for i in n:
				_bilah.draw_rect(Rect2(i * lb + 2, 5, lb - 4, 5), UI.KUNYIT if i <= langkah_ke else Color(UI.GARIS, 0.6)))
	v.add_child(_bilah)
	m._layer.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 84
	if m.mode == "tutorial":
		var b := UI.button("Lewati", Color.WHITE, Vector2(120, 50), 18)
		b.pressed.connect(func() -> void:
			if m.state != "end" and _jeda <= 0.0:
				langkah_ke += 1
				_lanjut_tahap())
		m._layer.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		b.offset_left = 250
		b.offset_top = 96
	_papan_ui = p

var _papan_ui: Control
func _lanjut_tahap() -> void:
	if langkah_ke >= TUTORIAL.size():
		m._finish()
	else:
		_tahap()

# ------------------------------------------------------------------ dipanggil match.gd
## Pemain yang tidak dipegang. false: pakai otak biasa.
func gerak(p) -> bool:
	match m.mode:
		"rondo":
			if p.team == 0:
				p.sprinting = false
				if m.pass_target == p and m.ball.holder == null:
					m.go_to(p, m._intercept(p), 0.9)
				else:
					m.go_to(p, Vector3(RONDO[p.role].x, 0, RONDO[p.role].y), 0.6)
					if m.flat_dist(p.global_position, Vector3(RONDO[p.role].x, 0, RONDO[p.role].y)) < 0.4:
						p.move_dir = Vector3.ZERO
						p.face_toward(m.ball.global_position)
				return true
			if _jeda > 0.0:
				p.move_dir = Vector3.ZERO
				return true
			var laju: float = [0.55, 0.62, 0.78][tingkat]
			var h = m.ball.holder
			if h == null or h.team == 1:
				m.go_to(p, m._intercept(p), laju)
			elif p == m.team_players[1][0]:
				m.go_to(p, h.global_position, laju)
			else:         # yang kedua menutup jalur ke teman terdekat dari pembawa
				var dekat = null
				for t in m.team_players[0]:
					if t != h and (dekat == null or m.flat_dist(t.global_position, p.global_position) < m.flat_dist(dekat.global_position, p.global_position)):
						dekat = t
				m.go_to(p, h.global_position.lerp(dekat.global_position, 0.45), laju)
			return true
		"tutorial":
			p.sprinting = false
			p.move_dir = Vector3.ZERO
			if p.team == 0 and m.pass_target == p and m.ball.holder == null:
				m.go_to(p, m._intercept(p), 1.0, true)
			else:
				p.face_toward(m.ball.global_position)
			return true
		"bebas", "giring", "gocek":
			p.move_dir = Vector3.ZERO
			return true
	return false

## Bola keluar lapangan atau dipegang kiper.
func keluar() -> void:
	match m.mode:
		"giring":
			_pegang(m.human, Vector3(clampf(m.human.global_position.x, -17, 17), 0, clampf(m.human.global_position.z, -6, 6)))
			waktu -= 2.0
		"rondo":
			_direbut()
		"gocek":
			_pegang(m.human, Vector3(-8, 0, 0))
		"santai":
			_santai()
		"tutorial":
			if _jeda <= 0.0:
				_tahap()

func gol() -> void:
	if m.mode == "santai":
		m.drill_score += 1
		m.hud.show_msg("GOL!", UI.EMAS, 1.2)
		Efek.confetti(m, Vector3(m.HX - 2.0, 0, 0))
		Suara.main("jaring", 0.9, 1.0, m.ball.global_position)
		Suara.main("sorak", 0.6)
		_jeda = 1.2
		m.state = "reset"
		m.state_t = 0.0
	elif m.mode == "tutorial" and _tugas() == "tembak":
		beres("tembak")
		Efek.confetti(m, Vector3(m.HX - 2.0, 0, 0))
	else:
		keluar()

func langkah(dt: float) -> void:
	_jeda = maxf(0.0, _jeda - dt)
	for c in _cincin:
		var u := 1.0 + 0.10 * sin(m._t * 6.0)
		c.scale = Vector3(u, 0.05, u)
	if m.state == "tendangan" and m.mode == "bebas" and not _kena:
		var b: Vector3 = m.ball.global_position
		for p in _pagar:
			if b.y < 1.85 and m.flat_dist(p.global_position, b) < 0.42:
				_kena = true
				m.ball.linear_velocity = -m.ball.linear_velocity * 0.3 + Vector3(0, 1.5, 0)
				p.aksi("blok")
				Suara.main("jatuh", 0.8, 1.2, b)
	if m.state != "play":
		return
	if m.mode in ["giring", "rondo", "gocek"]:
		waktu -= dt
		m.clock = maxf(0.0, waktu)
		if waktu <= 0.0:
			m._finish()
			return
	var h = m.human
	match m.mode:
		"giring":
			if m.flat_dist(m.ball.global_position, _titik) < ([1.0, 0.95, 0.8][tingkat]):
				m.drill_score += 1
				Suara.main("koin", 0.7)
				Efek.kick_flash(m, _titik + Vector3(0, 0.3, 0))
				_ke += _arah
				if _ke < 0 or _ke >= _kerucut.size():
					_arah = -_arah
					_ke += _arah * 2
				_pasang_titik()
			for c in _kerucut:
				if _jeda <= 0.0 and m.flat_dist(m.ball.global_position, c) < 0.3:
					_jeda = 1.0
					waktu -= 1.0
					h.velocity *= 0.3
					m.hud.show_msg("Kena kerucut  -1 detik", Color("ff7a5a"), 0.8)
		"rondo":
			var bw = m.ball.holder
			if bw != null and bw.team == 0 and _jeda <= 0.0:
				var dekat := 9.0
				for p in m.team_players[1]:
					dekat = minf(dekat, m.flat_dist(p.global_position, bw.global_position))
				_curi = _curi + dt if dekat < 1.0 and bw.gocek_t <= 0.0 else 0.0
				if _curi > [0.7, 0.5, 0.32][tingkat]:
					_direbut()
		"gocek":
			h.stamina = 1.0
			if _jeda > 0.0 and _jeda < 0.05:
				_minta_baru()
		"tutorial":
			h.stamina = 1.0
			var t := _tugas()
			if _jeda > 0.0:
				if _jeda < 0.05:
					langkah_ke += 1
					_lanjut_tahap()
			elif t in ["gerak", "lari"]:
				if m.flat_dist(h.global_position, _titik) < 1.0:
					if t == "gerak" or _curi > 0.4:
						beres(t)
					else:
						m.hud.show_msg("Sambil lari ya", Color.WHITE, 0.9)
						_tahap()
				_curi = _curi + dt if h.sprinting else _curi
			elif t == "terobos" and m._last_kick_jenis in ["terobos", "lambung"]:
				beres(t)      # yang dinilai tendangannya; teman tidak selalu sempat menyusul
			elif t in ["oper", "gocek"] and m.ball.holder != null and m.ball.holder.team == 1:
				_tahap()
		"santai":
			if m.ball.holder != null and m.ball.holder.role == 0:
				_santai()

func habis_jeda() -> void:
	m.state = "play"
	_santai()

func diganti() -> void:
	if m.mode == "tutorial":
		beres("ganti")

func teks() -> String:
	var j: String = {"giring": "Lingkaran", "rondo": "Operan", "gocek": "Gocekan"}.get(m.mode, "")
	match m.mode:
		"bebas":
			return "Tendangan %d/5   Gol %d" % [mini(m.shots, 5), m.drill_score]
		"santai":
			return "Main bebas   Gol %d" % m.drill_score
		"tutorial":
			return "Belajar main"
	return "%d detik   %s %d" % [int(ceil(maxf(0.0, waktu))), j, m.drill_score]

func _exit_tree() -> void:
	if is_instance_valid(_papan_ui):
		_papan_ui.queue_free()
