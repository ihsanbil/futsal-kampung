extends RefCounted
## Empat ujian di gang: juggling pas irama, oper-operan, tembak sasaran di tembok, giring bola dikejar anak-anak.
## Aturan tiap bab ada di perjalanan.gd (SOAL).

const Perjalanan = preload("res://scripts/perjalanan.gd")
const Pemain = preload("res://scripts/player.gd")
const ANAK := ["Dodo", "Rian", "Sari"]
const TEMBOK_Z := 3.06
const GARIS_Z := 5.4          # garis kapur di depan tembok: menembaknya dari belakang garis ini
const TITIK := [Vector3(-56.5, 0, 5.7), Vector3(-51.0, 0, 8.3), Vector3(-45.6, 0, 5.7), Vector3(-40.2, 0, 8.2), Vector3(-34.8, 0, 5.8), Vector3(-28.6, 0, 7.4)]

var g
var jenis := ""
var soal := {}
var maju := 0
var sisa := 0.0
var alasan := ""
var _wajib := -1.0           # juggling: detik bola menyentuh kaki yang belum diketuk
var _dini := false
var _waktu := 0.0
var _oper := false           # bola sudah ditendang anak-anak dan sedang menuju kita
var _tanda := []
var _vz := 0.0
var _lepas_t := 0.0
var bidik := Vector2.ZERO     # tembok: titik yang diincar, x di dunia dan tingginya
var _tuju: MeshInstance3D = null
var _garis: MeshInstance3D = null
var _bidik_t := 0.0
var _r := RandomNumberGenerator.new()

## soal_ dari misi menggantikan soal ujian bab ini.
func mulai(jelajah, j: String, soal_ := {}) -> void:
	g = jelajah
	jenis = j
	soal = Perjalanan.soal(j) if soal_.is_empty() else soal_
	sisa = float(soal.get("detik", 0.0))
	_r.randomize()
	g.keluarkan_bola(true)
	match j:
		"juggling":
			g.me.mulai_juggling()
		"tembok":
			g.me.taruh(Vector3(-33.6, 0, 7.6), Vector3(0, 0, -1))
			g.arahkan_kamera(Vector3(0, 0, -1))
			g.ball.holder = g.me
			_pasang_sasaran()
			_tuju = _cincin(0.2, Color("ffc21a"))
			_tuju.rotation.x = PI * 0.5
			_tuju.visible = false
			_garis = MeshInstance3D.new()
			var kapur := PlaneMesh.new()
			kapur.size = Vector2(5.6, 0.07)
			_garis.mesh = kapur
			var putih := StandardMaterial3D.new()
			putih.albedo_color = Color(1, 1, 1, 0.85)
			putih.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			putih.roughness = 1.0
			_garis.material_override = putih
			_garis.position = Vector3(-33.0, 0.03, GARIS_Z - 0.25)
			_garis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(_garis)
		"giring":
			g.me.taruh(Vector3(-61.5, 0, 7.0), Vector3(1, 0, 0))
			g.arahkan_kamera(Vector3(1, 0, 0))
			g.ball.holder = g.me
			_tanda = [_cincin(0.85, Color("ffc21a")), _cincin(0.6, Color(1, 1, 1))]
			_pasang_titik()
			var anak: Array = ANAK.map(g.cari)
			for i in anak.size():
				if i < int(soal["pencuri"]):
					var t: Vector3 = (TITIK[1 + i] + TITIK[2 + i]) * 0.5
					anak[i].taruh(Vector3(t.x, 0, 7.0), Vector3(-1, 0, 0))
					anak[i].pos_jaga = anak[i].global_position
					anak[i].pencuri = true
		"oper":
			var anak: Array = ANAK.map(g.cari)
			for i in anak.size():
				anak[i].taruh(g.me.global_position + Vector3(5.0 + 0.4 * i, 0, 0).rotated(Vector3.UP, 0.0) * Vector3(1, 0, 1) + Vector3(0, 0, -1.4 + 1.4 * i), Vector3(-1, 0, 0))
				anak[i].rumah = anak[i].global_position
			g.me.taruh(g.me.global_position, Vector3(1, 0, 0))
			g.arahkan_kamera(Vector3(1, 0, 0))

func judul() -> String:
	return Perjalanan.NAMA_UJIAN[jenis]

func petunjuk() -> String:
	return {"juggling": "Ketuk tombol bola pas bola kena kaki", "oper": "Oper ke anak-anak, jangan sampai lama", "tembok": "Tahan tombol bola, arahkan lingkaran kuning ke sasaran, lalu lepas",
		"giring": "Lewati semua lingkaran, jangan sampai bolanya direbut"}[jenis]

func bersihkan() -> void:
	for t in _tanda:
		t.queue_free()
	_tanda = []
	if _tuju != null:
		_tuju.queue_free()
	if _garis != null:
		_garis.queue_free()
	for p in g.orang:
		if p.jenis == "anak":
			p.pencuri = false
			if g.misi == null:
				p.rumah = p.rumah_asal
	if g.me.lintas != "":
		g.me.selesai_juggling()

## "" masih berjalan, "lulus", atau "gagal".
func langkah(dt: float) -> String:
	_waktu += dt
	if maju >= int(soal["n"]):
		return "lulus"
	if jenis != "juggling":
		sisa -= dt
		if sisa <= 0.0:
			alasan = "Kelamaan" if jenis == "oper" else "Waktu habis"
			return "gagal"
	match jenis:
		"juggling":
			if _wajib >= 0.0 and _waktu - _wajib > float(soal["pas"]):
				alasan = "Telat, bolanya jatuh"
				return "gagal"
			if g.me.lintas == "":
				alasan = "Bolanya jatuh"
				return "gagal"
		"oper":
			if g.ball.last_touch != null and g.ball.last_touch != g.me and g.ball.holder == null:
				_oper = true
			if g.ball.holder == g.me and _oper:
				_oper = false
				maju += 1
				sisa = float(soal["detik"])
				Suara.main("koin", 0.5, 1.0 + 0.03 * maju)
		"tembok":
			_membidik(dt)
			if g.me.global_position.z < GARIS_Z:
				g.me.sentak(Vector3(0, 0, GARIS_Z - g.me.global_position.z))
			if not _tanda.is_empty() and float(soal["geser"]) > 0.0:
				_tanda[0].position.x = -33.0 + 1.75 * sin(_waktu * float(soal["geser"]) + 1.3 * maju)
			var b: Vector3 = g.ball.global_position
			var vz: float = g.ball.linear_velocity.z
			if g.ball.holder == null and _vz < -2.0 and vz > -0.5 and b.z < 3.9 and not _tanda.is_empty():
				var s: Vector3 = _tanda[0].position
				if Vector2(b.x - s.x, b.y - s.y).length() < float(soal["besar"]) + 0.08:
					maju += 1
					Suara.main("koin", 0.8)
					g.hud.sentil("Kena!")
					if maju < int(soal["n"]):
						_pasang_sasaran()
				else:
					g.hud.sentil("Meleset")
				_pulangkan(6.5)
				vz = 0.0
			# melewati tembok atau lari sepanjang gang: anak-anak melemparnya balik, waktunya tidak habis buat mengejar
			_lepas_t = 0.0 if g.ball.holder != null or g.me.siap else _lepas_t + dt
			if _lepas_t > 1.5 and (b.z < GARIS_Z - 0.4 or g.flat_dist(b, g.me.global_position) > 1.8):
				_pulangkan(9.0)
			_vz = vz
		"giring":
			_lepas_t = 0.0 if g.ball.holder == g.me else _lepas_t + dt
			if _lepas_t > 2.2:
				alasan = "Bolanya lepas"
				return "gagal"
			if g.ball.holder == g.me and g.flat_dist(g.me.global_position, TITIK[maju]) < 0.95:
				maju += 1
				Suara.main("koin", 0.7, 1.0 + 0.05 * maju)
				if maju < TITIK.size():
					_pasang_titik()
	return ""

# ------------------------------------------------------------------ membidik tembok
## Bola melambung balik ke depan kaki, tidak terlalu rapat ke tembok supaya masih bisa membidik lagi.
func _pulangkan(laju: float) -> void:
	_lepas_t = 0.0
	var ke: Vector3 = g.me.global_position + Vector3(0, 0.11, -0.45)
	ke.z = clampf(ke.z, 6.0, 9.5)
	ke.x = clampf(ke.x, -36.0, -30.0)
	var b = g.ball
	var j: Vector3 = ke - b.global_position
	j.y = 0
	if j.length() > 8.0:
		b.global_position = ke - j.normalized() * 8.0 + Vector3(0, 0.9, 0)
		b.reset_physics_interpolation()
		j = j.normalized() * 8.0
	var t := maxf(0.35, j.length() / laju)
	b.angular_velocity = Vector3.ZERO
	b.linear_velocity = j / t * (1.0 + 0.5 * b.linear_damp * t) + Vector3(0, (ke.y - b.global_position.y + 4.9 * b.gravity_scale * t * t) / t, 0)

func membidik() -> bool:
	return jenis == "tembok" and g._ancang >= 0.0 and g.ball.holder == g.me

## Selama tombol ditahan, titik incaran naik turun; stik menggesernya ke kiri dan kanan.
func _membidik(dt: float) -> void:
	_tuju.visible = membidik()
	if not _tuju.visible:
		_bidik_t = 0.0
		bidik = Vector2(clampf(g.me.global_position.x, -35.4, -30.6), 0.35)
		return
	_bidik_t += dt
	bidik.x = clampf(bidik.x + g.hud.joy.x * 2.4 * dt, -35.4, -30.6)
	bidik.y = 0.35 + pingpong(_bidik_t * float(soal["naik"]) * 0.8, 1.75)
	_tuju.position = Vector3(bidik.x, bidik.y, TEMBOK_Z + 0.07)

func titik_bidik() -> Vector3:
	return Vector3(bidik.x, bidik.y, TEMBOK_Z)

# ------------------------------------------------------------------ juggling pas irama
## Berapa detik lagi bola menyentuh badan.
func berikut() -> float:
	var me = g.me
	if me.lintas == "angkat":
		return 0.85 - me.lintas_t
	for k in Pemain.LINTAS["juggling"]:
		if float(k[0]) > me.lintas_t:
			return float(k[0]) - me.lintas_t
	return 2.7 - me.lintas_t

func ketuk() -> String:
	if jenis != "juggling" or g.me.lintas == "":
		return ""
	var pas := float(soal["pas"])
	if _wajib >= 0.0 and _waktu - _wajib <= pas:
		_wajib = -1.0
		_benar()
	elif not _dini and berikut() <= pas and g.me.lintas == "juggling":
		_dini = true
	elif g.me.sentuhan > 0:
		alasan = "Kecepetan"
		return "gagal"
	return ""

func _benar() -> void:
	maju += 1
	g.hud.ketuk_benar()

func sentuh() -> void:
	if jenis != "juggling" or g.me.sentuhan <= 1:      # sentuhan pertama hanya aba-aba
		return
	if _dini:
		_dini = false
		_benar()
	else:
		_wajib = _waktu

# ------------------------------------------------------------------ tanda
func _pasang_sasaran() -> void:
	for t in _tanda:
		t.queue_free()
	var r := float(soal["besar"])
	var n := Node3D.new()
	g.add_child(n)
	n.position = Vector3(-33.0 + _r.randf_range(-1.75, 1.75), _r.randf_range(0.75, 1.75), TEMBOK_Z)
	for i in 4:
		var c := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = r * (1.0 - 0.25 * i)
		m.bottom_radius = m.top_radius
		m.height = 0.01
		m.radial_segments = 40
		c.mesh = m
		c.rotation.x = PI * 0.5
		c.position.z = 0.012 * (i + 1)
		var w := StandardMaterial3D.new()
		w.albedo_color = Color("f4f1e6") if i % 2 == 0 else Color("d6252c")
		w.roughness = 0.9
		c.material_override = w
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(c)
	_tanda = [n]

func _cincin(r: float, w: Color) -> MeshInstance3D:
	var c := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = r - 0.09
	m.outer_radius = r
	m.rings = 40
	m.ring_segments = 6
	c.mesh = m
	c.scale.y = 0.25
	var b := StandardMaterial3D.new()
	b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.albedo_color = w
	c.material_override = b
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(c)
	return c

func _pasang_titik() -> void:
	for i in 2:
		_tanda[i].visible = maju + i < TITIK.size()
		if _tanda[i].visible:
			_tanda[i].position = TITIK[maju + i] + Vector3(0, 0.04, 0)
