extends Node
## Berangkat ke kecamatan lain. Adegan pendek di dunia yang sedang dimainkan: angkot atau bus lewat di Jalan Raya, kereta
## melintas di relnya, atau pesawat lepas landas di atas sawah. Ketuk untuk melewati; sesudahnya jelajah.gd dibuka di tujuan.

const Denah = preload("res://scripts/denah.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Unduh = preload("res://scripts/unduh_daerah.gd")
const Kendaraan = preload("res://scripts/kendaraan.gd")
const Jauh = preload("res://scripts/kendaraan_jauh.gd")
const Jalur = preload("res://scripts/jalur.gd")
const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")

const TEKS := {"angkot": "Naik angkot", "bus": "Naik bus", "kereta": "Naik kereta", "pesawat": "Naik pesawat"}
const LAMA := {"angkot": 5.0, "bus": 5.2, "kereta": 6.2, "pesawat": 6.4}

var g                           # jelajah.gd
var kode := ""
var jenis := ""
var _t := 0.0
var _sudah := false
var _cam: Camera3D
var _papan: Control
var _mobil = null
var _rangkaian := []
var _garis := PackedVector2Array()
var _pesawat: MeshInstance3D = null
var _asal := Vector3.ZERO
var _arah := Vector3.RIGHT
var _bidik := Vector3.ZERO

## Kendaraan yang masuk akal dari satu kecamatan ke kecamatan lain, dari nomor wilayahnya.
static func moda(dari: String, ke: String) -> String:
	if dari.left(2) == "00" or ke.left(2) == "00":      # dari dan ke peta utama selalu naik bus
		return "bus"
	if dari.left(5) == ke.left(5):
		return "angkot"
	if _pulau(dari) != _pulau(ke):
		return "pesawat"
	return "kereta" if _pulau(dari) == "3" and dari.left(2) != ke.left(2) else "bus"

static func _pulau(k: String) -> String:
	var p := k.left(2)
	return {"21": "1", "51": "bali", "52": "ntb", "53": "ntt", "94": "9"}.get(p, p.left(1))

func siap(jelajah, tujuan: String) -> void:
	g = jelajah
	kode = tujuan
	process_mode = Node.PROCESS_MODE_ALWAYS
	var d = Daerah.aktif
	jenis = moda(d.kode, kode) if d != null else "bus"
	var rel := _cari_rel() if jenis == "kereta" else PackedVector2Array()
	if jenis == "kereta" and rel.is_empty():      # tidak ada rel di sini: ke stasiunnya naik bus
		jenis = "bus"
	g.tumpangan.batal()
	g.turun()
	g.hud.visible = false
	g.hud.process_mode = Node.PROCESS_MODE_DISABLED
	g.set_process(false)
	_cam = Camera3D.new()
	_cam.near = 0.15
	_cam.far = 900.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_cam)
	_papan = Control.new()
	_papan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_papan.mouse_filter = Control.MOUSE_FILTER_STOP
	_papan.draw.connect(_gambar)
	g._lapis.add_child(_papan)
	Suara.musik("")
	g.set_physics_process(false)
	set_process(false)
	for i in 2:      # layar sudah gelap dulu, baru tempat adegannya disiapkan
		await get_tree().process_frame
	_cam.current = true
	match jenis:
		"kereta":
			_siap_kereta(rel)
		"pesawat":
			_siap_pesawat()
		_:
			_siap_mobil()
	g.me.visible = false
	set_process(true)

## Memindahkan pemain (tidak terlihat) ke tempat adegan; tanah, rumah, dan padinya ditunggu sampai jadi.
func _pindah(p: Vector2, hadap: Vector2) -> void:
	if g.hampar != null:
		g.hampar.siapkan(p, true)
	g.pindah(p, hadap)

# ------------------------------------------------------------------ menyiapkan adegan
func _siap_mobil() -> void:
	_pindah(Vector2(2.0, 57.0), Vector2.LEFT)
	for m in g.lalin.mobil if g.lalin != null else []:
		m.visible = false
		m.process_mode = Node.PROCESS_MODE_DISABLED
	_mobil = Kendaraan.new()
	g.ramai.akar.add_child(_mobil)
	_mobil.siap(g, "bus" if jenis == "bus" else "angkot", -34.0, 1.0)
	_mobil.sewa = true
	_mobil.singgah = false
	_mobil.taruh(Vector2(-34.0, 49.9), Vector2.RIGHT)
	_mobil.laju = 9.0
	_cam.fov = 48.0
	_cam.global_position = Vector3(3.0, 1.45, 54.4)
	_bidik = _mobil.global_position + Vector3(0, 1.4, 0)
	Suara.main("klakson", 0.8, 0.72 if jenis == "bus" else 1.0)

## Ruas rel biasa (bukan rel layang) yang terdekat dari kampung, diluruskan sepanjang adegan.
func _cari_rel() -> PackedVector2Array:
	var d = Daerah.aktif
	var pilih := PackedVector2Array()
	var dekat := 1e12
	for j in d.rel:
		if j["cepat"]:
			continue
		var t: PackedVector2Array = j["titik"]
		if d.panjang(t) < 260.0:
			continue
		for i in t.size():
			var q: float = t[i].length() + (0.0 if d.di_dalam(t[i], 60.0) else 1e6)      # di luar batas kecamatan tidak ada padinya
			if q < dekat and i > 0:
				dekat = q
				pilih = t
	return pilih

func _siap_kereta(t: PackedVector2Array) -> void:
	_garis = t
	# titik tontonan: di tengah garis yang paling jauh dari rumah
	var L: float = Daerah.panjang(t)
	var dekat := 0.0      # meter ke titik rel yang paling dekat dari kampung
	var kini := 0.0
	var jd := 1e12
	for i in t.size():
		var q: float = t[i].length() + (0.0 if Daerah.aktif.di_dalam(t[i], 60.0) else 1e6)
		if q < jd:
			jd = q
			dekat = kini
		if i < t.size() - 1:
			kini += t[i].distance_to(t[i + 1])
	var pilih := clampf(dekat, 110.0, maxf(110.0, L - 60.0))
	var lega := -1e9
	var sisi := 1.0
	for i in 9:
		var s := clampf(dekat + (i - 4) * 90.0, 110.0, maxf(110.0, L - 60.0))
		var p := Jauh._di(t, s)
		var u := (Jauh._di(t, s + 5.0) - p).normalized()
		for e in [-1.0, 1.0]:
			var q: Vector2 = p + Jalur.kiri(u) * e * 10.5
			var h: Array = Daerah.aktif.rumah_dekat(q, 40.0)
			var j: float = 40.0 if h.is_empty() else q.distance_to(h[0]) - 5.0
			if g.lalin != null and g.lalin._basah(q, 1.0):
				j = minf(j, 1.0)
			j -= 0.0 if Daerah.aktif.di_dalam(q, 20.0) else 60.0
			j += 12.0 if Daerah.aktif.lahan(q) == 0 else 0.0
			if j > lega:
				lega = j
				pilih = s
				sisi = e
	var p := Jauh._di(t, pilih)
	var u := (Jauh._di(t, pilih + 5.0) - p).normalized()
	_arah = Vector3(pilih, 0, 0)
	_pindah(p + Jalur.kiri(u) * sisi * 10.5, u)
	_rangkaian = Jauh.susun(g, 6)
	for m in _rangkaian:
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 52.0
	var c := p + Jalur.kiri(u) * sisi * 10.5 + u * 5.0
	_cam.global_position = Vector3(c.x, 2.3, c.y)
	Suara.main("kereta", 1.0)

func _siap_pesawat() -> void:
	var q := _lapang()
	var f := Vector3(1, 0, -0.30).normalized()      # melintas di utara, kena cahaya sore dari barat daya
	_arah = f
	_pindah(q, Vector2(0, -1))
	var p := Vector3(q.x, 0, q.y)
	_asal = p - f.cross(Vector3.UP) * 105.0
	_pesawat = MeshInstance3D.new()
	_pesawat.mesh = Jauh.pesawat()
	_pesawat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in _pesawat.mesh.get_surface_count():
		(_pesawat.mesh.surface_get_material(i) as BaseMaterial3D).disable_fog = true
	g.add_child(_pesawat)
	_cam.fov = 46.0
	_cam.global_position = p + Vector3(0, 2.1, 0)
	Suara.main("pesawat", 1.0)

## Tempat terbuka di dekat kampung: sawah, jauh dari rumah dan pohon, supaya langitnya lega.
func _lapang() -> Vector2:
	var d = Daerah.aktif
	var pilih := Vector2(g.me.global_position.x, g.me.global_position.z)
	if d == null:
		return pilih
	var nilai := -1e9
	for r in range(140, 700, 40):
		for i in 16:
			var q := Vector2.from_angle(TAU * i / 16.0) * r
			if not d.di_dalam(q, 40.0) or d.lahan(q) != 0:
				continue
			var utara := 0
			for e in [Vector2(-40, -45), Vector2(0, -45), Vector2(45, -45), Vector2(0, -95), Vector2(60, -90), Vector2(-60, -90)]:
				utara += int(d.lahan(q + e) == 0)
			var h: Array = d.rumah_dekat(q, 60.0)
			var n := utara * 20.0 - r * 0.05 - (0.0 if h.is_empty() else 60.0 - q.distance_to(h[0])) - (25.0 if d.jalan_dekat(q, 14.0).size() > 0 else 0.0)
			if n > nilai:
				nilai = n
				pilih = q
	return pilih

# ------------------------------------------------------------------ berjalan
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	var u := clampf(_t / float(LAMA[jenis]), 0.0, 1.0)
	match jenis:
		"kereta":
			Jauh.letakkan(_rangkaian, _garis, _arah.x - 70.0 + 27.0 * _t)
			var s := Jauh._di(_garis, _arah.x + lerpf(-38.0, 26.0, smoothstep(0.05, 0.9, u)))
			_bidik = Vector3(s.x, 2.2, s.y)
		"pesawat":
			var s := -165.0 + 60.0 * _t
			var naik := 16.0 + 0.10 * (s + 165.0) + 0.0005 * pow(s + 165.0, 2.0)
			_pesawat.position = _asal + _arah * s + Vector3(0, naik, 0)
			_pesawat.basis = Basis(Vector3.UP, atan2(-_arah.z, _arah.x)) * Basis(Vector3.BACK, 0.10 + 0.022 * _t) * Basis(Vector3.RIGHT, 0.05 * sin(_t * 0.9))
			_bidik = _bidik.lerp(_pesawat.position, 1.0 - exp(-dt * 9.0)) if _t > 0.1 else _pesawat.position
		_:
			_bidik = _bidik.lerp(_mobil.get_global_transform_interpolated().origin + Vector3(0, 1.35, 0), 1.0 - exp(-dt * 7.0))
	_cam.look_at(_bidik)
	_papan.queue_redraw()
	if _t >= float(LAMA[jenis]) + 0.45 and not _sudah:
		_sudah = true
		preload("res://scripts/rumah.gd").atur_daerah(kode)
		Data.jelajah["tiba"] = jenis
		Data.simpan()
		g.keluar.emit("pindah_daerah")

func _input(e: InputEvent) -> void:
	if _t > 0.5 and (e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey or e is InputEventJoypadButton) and e.is_pressed():
		_t = maxf(_t, float(LAMA[jenis]) - 0.35)
		get_viewport().set_input_as_handled()

## Bilah film di atas dan bawah, tujuannya, lalu gelap.
func _gambar() -> void:
	var s := _papan.size
	var k := clampf(s.y / 720.0, 0.75, 1.8)
	var buka := smoothstep(0.0, 0.5, _t)
	var b := s.y * 0.105 * buka
	_papan.draw_rect(Rect2(0, 0, s.x, b), Color.BLACK)
	_papan.draw_rect(Rect2(0, s.y - b, s.x, b), Color.BLACK)
	var a := smoothstep(0.25, 0.8, _t)
	var x := s.x * 0.055 + 22.0 * k * (1.0 - a)
	var y := s.y - b - 62.0 * k
	Ikon.draw(_papan, {"angkot": "angkot"}.get(jenis, jenis), Vector2(x + 24 * k, y + 6 * k), 48 * k, Color(Color("f0b429"), a))
	for it in [[UI.badan(800), String(TEKS[jenis]) + " ke " + Unduh.nama(kode), 34, 0.0, 1.0], [UI.badan(600), Unduh.di_mana(kode), 20, 28.0, 0.85]]:
		var p := Vector2(x + 62 * k, y + 8 * k + it[3] * k)
		_papan.draw_string_outline(it[0], p, it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(it[2] * k), int(7 * k), Color(0, 0, 0, 0.55 * a))
		_papan.draw_string(it[0], p, it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(it[2] * k), Color(1, 1, 1, a * it[4]))
	var gelap := maxf(1.0 - smoothstep(0.0, 0.35, _t), smoothstep(float(LAMA[jenis]) - 0.3, float(LAMA[jenis]) + 0.3, _t))
	_papan.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, gelap))
