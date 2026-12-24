extends RefCounted
## Dua wasit futsal, satu di tiap pinggir lapangan. Badannya sama dengan pemain, jadi langkahnya memakai rekaman yang sama.
## Wasit pertama di sisi seberang kamera; dia yang masuk lapangan memperlihatkan kartu.

const Pemain = preload("res://scripts/player.gd")
const WARNA := [Color("d9f03a"), Color("17191f"), Color("2fc3ea"), Color("f0702c")]
const PINGGIR := 0.8           # meter di luar garis samping

var m                          # match.gd
var orang := []
var _kartu: MeshInstance3D
var _bahan: StandardMaterial3D
var _depan := 0.0              # -1..1: tim mana yang sedang menyerang, berubah pelan
var _urutan := []              # [detik, panggilan] selama adegan kartu

func _init(laga) -> void:
	m = laga
	var baju := kit(m.teams)
	for i in 1 if Settings.quality == 0 else 2:
		var p = Pemain.new()
		p.wasit = true
		m.add_child(p)
		p.setup(m, 0, 1, baju, [17, 31][i])
		p.base_speed = 4.6
		p.collision_layer = 0
		p.collision_mask = 0
		orang.append(p)
	_kartu = selembar()
	_bahan = _kartu.material_override
	_kartu.visible = false
	var a := BoneAttachment3D.new()
	(orang[0].model.find_children("*", "Skeleton3D", true, false)[0] as Node).add_child(a)
	a.bone_name = "hand_r"
	a.add_child(_kartu)
	mulai()

## Kartu di tangan kanan, dijepit jempol di sisi telunjuk. Letaknya dicetak oleh tools/bake_jepit.gd.
static func selembar() -> MeshInstance3D:
	var k := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.075, 0.108, 0.0012)
	k.mesh = b
	var h := StandardMaterial3D.new()
	h.roughness = 0.5
	k.material_override = h
	k.position = Vector3(0.017455, 0.141304, -0.029544)
	k.quaternion = Quaternion(0.064901, 0.964793, 0.031741, -0.252892)
	return k

static func kit(tim: Array) -> Dictionary:
	var w := _warna(tim)
	return {"Jersey": w, "Kaos kaki": w, "Celana": Color("15181d"), "Aksen": Color("15181d") if w.get_luminance() > 0.15 else Color("e8ecf2"), "Motif": 0, "Tampil": {}}

## Warna baju wasit harus beda dari kedua tim dan kedua kiper.
static func _warna(tim: Array) -> Color:
	var baik: Color = WARNA[0]
	var jauh := -1.0
	for w in WARNA:
		var d := 9.0
		for t in tim:
			for n in ["jersey", "gk"]:
				var c: Color = t.get(n, Color.WHITE)
				d = minf(d, Vector3(w.r - c.r, w.g - c.g, w.b - c.b).length())
		if d > jauh + 0.12:
			jauh = d
			baik = w
	return baik

func _sisi(i: int) -> float:
	return -1.0 if i == 0 else 1.0

func mulai() -> void:
	for i in orang.size():
		orang[i].taruh(Vector3(-1.6 if i == 0 else 4.5, 0, _sisi(i) * (m.HZ + PINGGIR)), Vector3(0, 0, -_sisi(i)))

## Peluit bola mati: menunjuk ke arah serangan tim yang mendapat bola.
func tunjuk(arah: float) -> void:
	Mabar.kabar("wasit", [arah])
	for w in orang:
		if w.action_t <= 0.0:
			w.aksi("tunjuk_ki" if w.kiri().x * arah > 0.0 else "tunjuk_ka")
		if m.flat_dist(w.global_position, m.ball.global_position) < 9.0:
			break

func langkah(dt: float) -> void:
	for u in _urutan.duplicate():
		u[0] -= dt
		if u[0] <= 0.0:
			_urutan.erase(u)
			(u[1] as Callable).call()
	var b: Vector3 = m.ball.global_position
	var tim: int = m.ball.holder.team if m.ball.holder != null else m.ball.last_team
	_depan = move_toward(_depan, m.attack_sign(tim) if tim >= 0 else 0.0, dt * 0.5)
	for i in orang.size():
		var w = orang[i]
		if i == 0 and m.kartu.kini.has("arah"):
			w.move_dir = Vector3.ZERO
			w.face_toward(m.kartu.kini["p"].global_position)
			continue
		_ikuti(w, i, b)

func _ikuti(w, i: int, b: Vector3) -> void:
	var s := _sisi(i)
	if String(m.state).begins_with("adu"):
		# adu penalti: satu di garis gawang, satu di samping titik penalti
		var g: float = m.attack_sign(m._kick_team)
		var q := Vector3(g * (m.HX - 0.5), 0, -4.2) if i == 0 else Vector3(g * (m.HX - 6.5), 0, 6.2)
		if m.flat_dist(w.global_position, q) > 6.0:
			w.taruh(q, Vector3(0, 0, -signf(q.z)))
		m.go_to(w, q, 0.6)
		return
	# wasit seberang sedikit di belakang serangan, yang satu lagi sedikit di depannya
	var jarak := 3.0 if i == 0 else (5.5 if b.z > 1.0 else 4.0)
	var x := b.x * 0.94 + (-jarak if i == 0 else jarak) * (_depan if absf(_depan) > 0.3 or i == 0 else 0.3 * (signf(_depan) if _depan != 0.0 else 1.0))
	if m.state in ["ambil", "setpiece", "kartu"] and m._jenis_mati in ["penalti", "sepuluh", "sudut"]:
		x = signf(m._tujuan_mati.x) * (m.HX - 0.4) if (i == 1) == (m._jenis_mati != "sudut" or m._tujuan_mati.z < 0.0) else m._tujuan_mati.x * 0.75
	x = clampf(x, -m.HX + 0.3, m.HX - 0.3)
	var z: float = s * (m.HZ + PINGGIR)
	# memberi jalan kepada pemain yang sedang di garis samping
	for p in m.semua:
		if p.visible and absf(p.global_position.z - z) < 1.7 and absf(p.global_position.x - x) < 1.9:
			x = p.global_position.x + 1.9 * (1.0 if w.global_position.x > p.global_position.x else -1.0)
	var ke := Vector3(x, 0, z)
	m.go_to(w, ke, 0.7, m.flat_dist(w.global_position, ke) > 5.0)
	w.tegang = 0.0
	w.stamina = 1.0

# ------------------------------------------------------------------ kartu
func tunjukkan(p, jenis: String, arah: Vector3) -> void:
	var w = orang[0]
	w.taruh(p.global_position + arah * m.kartu.JARAK, -arah)
	w.move_dir = Vector3.ZERO
	w.tatap = p.global_position + Vector3(0, 1.62, 0)
	p.tatap = w.global_position + Vector3(0, 1.66, 0)
	_urutan = []
	var merah := jenis == "merah"
	_angkat(0.15, Color("e0182d") if merah else Color("ffd21a"))
	if jenis == "kedua":
		_angkat(1.95, Color("e0182d"))
	if jenis != "kuning" and m.jar != "tamu":
		_urutan.append([1.5 if merah else 3.2, func() -> void: p.aksi("kecewa", 1.6, 1.1)])

func _angkat(t: float, warna: Color) -> void:
	_urutan.append([t, func() -> void:
		orang[0].aksi("kartu")
		_kartu.visible = false])
	_urutan.append([t + 0.42, func() -> void:
		_bahan.albedo_color = warna
		_kartu.visible = true
		if m.jar != "tamu":
			Suara.main("peluit", 0.35)])

func kembali() -> void:
	_urutan = []
	_kartu.visible = false
	var w = orang[0]
	w.tatap = null
	w.taruh(Vector3(clampf(w.global_position.x, -17.0, 17.0), 0, -(m.HZ + PINGGIR)), Vector3(0, 0, 1))
