extends Node3D
## Membangun daerah sungguhan (daerah.gd) sepotong demi sepotong di sekitar pemain.
##
## Daerahnya dibagi petak 64 meter. Yang dekat rinci dan padat, yang sedang cukup bentuknya, yang jauh tinggal dinding dan atap;
## di luar itu kabut. Bentuk tiap petak dirakit di benang lain, jadi gambar tidak tersendat waktu pemain berjalan.

const Lapangan = preload("res://scripts/field.gd")
const Tukang = Lapangan.Tukang
const Kampung = preload("res://scripts/kampung.gd")
const Desa = preload("res://scripts/desa.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Tambahan = preload("res://scripts/tambahan_daerah.gd")
const Kampung3d = preload("res://scripts/kampung3d.gd")
const MODEL := {"becak": "res://assets/asia/becak.gltf"}
const Bentuk = preload("res://scripts/bentuk_daerah.gd")
const HAMPARAN := preload("res://shaders/hamparan.gdshader")
const PADI_SHADER := preload("res://shaders/padi.gdshader")
const AIR := preload("res://shaders/air.gdshader")
enum { JAUH, SEDANG, DEKAT }
const JARAK := [420.0, 190.0, 46.0]      # sejauh apa tiap tingkat dipakai, dari tepi petak
const PADI := 16.0
const JAUH_PADI := 72.0
const PUTAR_SAWAH := 0.31
const KABUT := [70.0, 420.0]
const WARNA_JALAN := [Color("4e4d4b"), Color("565452"), Color("6b6863"), Color("9a9389"), Color("8a6d4a"), Color("8a6d4a")]
const TINGGI_JALAN := [0.030, 0.026, 0.022, 0.018, 0.012, 0.012]

var d                           # daerah.gd
var bentuk
var tambahan                    # tambahan_daerah.gd: pos ronda, saung, pom bensin, gerobak
var _model := {}                # nama -> PackedScene
var pusat := Vector2(1e9, 0)
var bahan: ShaderMaterial
var bahan_daun: ShaderMaterial
var bahan_pelepah: ShaderMaterial
var bahan_air: ShaderMaterial
var bahan_padi: ShaderMaterial
var acak := PackedByteArray()
var _petak := {}                # sel -> {tingkat, simpul}
var _padi := {}                 # sel 16 m -> [dekat, jauh]
var _kerja := {}                # kunci -> nomor kerja benang
var _hasil := []
var _kunci := Mutex.new()
var _jeda := 0.0
var _rumpun: ArrayMesh
var _lembar: ArrayMesh
var _ilalang: ArrayMesh
var _khusus := {}               # nomor rumah -> [jenis, nama]
var _tutup := false

func siap(daerah) -> void:
	name = "Hampar"
	d = daerah
	bentuk = Bentuk.new()
	bentuk.siapkan()
	bahan = ShaderMaterial.new()
	bahan.shader = Lapangan.BANGUNAN
	bahan.set_shader_parameter("warna_bahan", Lapangan.WARNA_BAHAN)
	bahan.set_shader_parameter("noda", Lapangan.WARNA_BAHAN)
	bahan.set_shader_parameter("rupa_bahan", Lapangan.RUPA_BAHAN)
	bahan_daun = _daun(Lapangan.G_DAUN)
	bahan_pelepah = _daun(Lapangan.G_PELEPAH)
	bahan_padi = ShaderMaterial.new()
	bahan_padi.shader = PADI_SHADER
	bahan_air = ShaderMaterial.new()
	bahan_air.shader = AIR
	bahan_air.set_shader_parameter("langit", Lapangan.LANGIT_SORE)
	bahan_air.set_shader_parameter("riak", Lapangan.T_SEMEN["halus_n"])
	bahan_air.set_shader_parameter("warna_dalam", Color("5c5236"))
	bahan_air.set_shader_parameter("arus", 0.7)
	_tempat_umum()
	_lantai()
	_bibit_padi()
	tambahan = Tambahan.new()
	tambahan.susun(d, PUTAR_SAWAH, acak)
	if not d.tempat.any(func(t) -> bool: return t[0] == "pom"):
		for p in tambahan.pom:
			d.tempat.append(["pom", "Pom bensin", p])
	for l in tambahan.lapang:
		if not d.tempat.any(func(t) -> bool: return t[0] == "lapangan" and (t[2] as Vector2).distance_to(l[0]) < 30.0):
			d.tempat.append(["lapangan", "Lapangan " + l[2], l[0]])
	for n in MODEL:
		_model[n] = load(MODEL[n])
	Kampung3d.siapkan(Tambahan.LAPAK.keys())

static func _daun(g: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Lapangan.DAUN
	m.set_shader_parameter("gambar", g)
	return m

## Tempat umum dipasangkan ke bangunan sungguhan yang paling dekat dan cukup besar.
func _tempat_umum() -> void:
	for t in d.tempat:
		if not t[0] in ["musholla", "sekolah", "balai", "puskesmas", "pasar", "stasiun"]:
			continue
		var p: Vector2 = t[2]
		var s: Vector2i = d.sel_di(p)
		var pilih := -1
		var nilai := 1e9
		for x in range(s.x - 1, s.x + 2):
			for y in range(s.y - 1, s.y + 2):
				for r in d.rumah(Vector2i(x, y)):
					var j: float = p.distance_to(r[0]) - minf(float(r[1]) * float(r[2]), 300.0) * 0.12
					if p.distance_to(r[0]) < 55.0 and j < nilai and not _khusus.has(r[4]) and float(r[1]) > 5.0 and float(r[2]) > 5.0:
						nilai = j
						pilih = r[4]
		if pilih >= 0:
			_khusus[pilih] = [t[0], t[1]]

## Empat bidang mengelilingi kampung cerita, selebar kecamatan. Cukup satu bahan, tidak perlu dimuat bertahap.
func _lantai() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2703
	acak.resize(4096)
	for i in 4096:
		acak[i] = rng.randi() & 255
	var m := ShaderMaterial.new()
	m.shader = HAMPARAN
	var im: Image = d.gambar_petak
	m.set_shader_parameter("petak", ImageTexture.create_from_image(im))
	m.set_shader_parameter("acak", ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_R8, acak)))
	var g: Array = d.kepala["petak"]
	m.set_shader_parameter("petak_di", Vector4(g[1], g[2], 1.0 / (float(g[0]) * im.get_width()), 1.0 / (float(g[0]) * im.get_height())))
	m.set_shader_parameter("putar_sawah", Vector2(cos(PUTAR_SAWAH), sin(PUTAR_SAWAH)))
	m.set_shader_parameter("halus_a", Lapangan.T_SEMEN["halus_a"])
	m.set_shader_parameter("retak", Lapangan.T_SEMEN["retak"])
	m.set_shader_parameter("langit", Lapangan.LANGIT_SORE)
	var b: Rect2 = d.kotak.grow(600.0)
	var k := Daerah.GANG
	for r in [Rect2(b.position, Vector2(b.size.x, k.position.y - b.position.y)), Rect2(Vector2(b.position.x, k.end.y), Vector2(b.size.x, b.end.y - k.end.y)),
			Rect2(Vector2(b.position.x, k.position.y), Vector2(k.position.x - b.position.x, k.size.y)), Rect2(Vector2(k.end.x, k.position.y), Vector2(b.end.x - k.end.x, k.size.y))]:
		var pm := PlaneMesh.new()
		pm.size = r.size
		pm.subdivide_width = maxi(0, int(r.size.x / 256.0))
		pm.subdivide_depth = maxi(0, int(r.size.y / 256.0))
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.position = Vector3(r.get_center().x, 0.0, r.get_center().y)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _bibit_padi() -> void:
	var a := Tukang.new()
	var b := Tukang.new()
	for i in 9:
		var s := TAU * i / 9.0
		var u := Vector3(cos(s), 0, sin(s))
		var sm := Vector3(-u.z, 0, u.x) * 0.020
		var kaki := u * 0.05
		var p1 := u * (0.10 + 0.05 * (i % 2)) + Vector3(0, 0.30 + 0.04 * (i % 3), 0)
		var p2 := u * (0.26 + 0.11 * (i % 3)) + Vector3(0, 0.44 + 0.09 * (i % 2) - 0.05 * (i % 3), 0)
		a.bahan = Lapangan.KAIN
		a.segi(kaki - sm, kaki + sm, p1 + sm, p1 - sm, Color("33561f"), Color("668f34"))
		a.tiga(p1 - sm, p1 + sm, p2, Color("86a045"))
	b.bahan = Lapangan.KAIN
	for i in 3:
		var s := PI / 3.0 * i + 0.4
		var u := Vector3(cos(s), 0, sin(s))
		b.segi(u * -0.12, u * 0.12, u * 0.36 + Vector3(0, 0.46, 0), u * -0.36 + Vector3(0, 0.46, 0), Color("33561f"), Color("7d9a40"))
	_rumpun = Desa._indeks(a)
	_lembar = Desa._indeks(b)
	# rumput liar: pendek, rebah ke samping, helainya tidak sama panjang
	var c := Tukang.new()
	c.bahan = Lapangan.KAIN
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 15:
		var s := TAU * i / 15.0 + rng.randf_range(-0.25, 0.25)
		var u := Vector3(cos(s), 0, sin(s))
		var sm := Vector3(-u.z, 0, u.x) * rng.randf_range(0.005, 0.009)
		var kaki := u * rng.randf_range(0.0, 0.10) + Vector3(-u.z, 0, u.x) * rng.randf_range(-0.05, 0.05)
		var t := rng.randf_range(0.04, 0.12)
		var luar := rng.randf_range(0.04, 0.13)
		var p1 := kaki + u * luar * 0.45 + Vector3(0, t * 0.8, 0)
		var w := Color("4a5a2a").lerp(Color("6b6a35"), rng.randf())
		c.segi(kaki - sm, kaki + sm, p1 + sm * 0.8, p1 - sm * 0.8, w.darkened(0.35), w)
		c.tiga(p1 - sm * 0.8, p1 + sm * 0.8, kaki + u * luar + Vector3(0, t, 0), w.lightened(0.12))
	_ilalang = Desa._indeks(c)

# ------------------------------------------------------------------ memuat dan melepas
func _process(dt: float) -> void:
	_jeda -= dt
	if _jeda <= 0.0:
		_jeda = 0.2
		_atur()
	_terima(2)

## Pindah jauh (naik angkot, mulai main): petak dekatnya ditunggu sampai jadi, supaya tidak jatuh di tanah kosong.
func siapkan(p: Vector2, semua := false) -> void:
	pusat = p
	_atur(999)
	for k in _kerja.keys():
		if _kerja[k] >= 0 and (semua or (k is Vector2i and _jarak_petak(k, 64.0) < JARAK[DEKAT] + 20.0)):
			WorkerThreadPool.wait_for_task_completion(_kerja[k])
			_kerja[k] = -1
	_terima(9999)

func _jarak_petak(k: Vector2i, sisi: float) -> float:
	var r := Rect2(Vector2(k) * sisi, Vector2(sisi, sisi))
	return pusat.distance_to(pusat.clamp(r.position, r.end))

func _mau(j: float, kini: int) -> int:
	for t in [DEKAT, SEDANG, JAUH]:
		if j < JARAK[t] + (10.0 if kini >= t else 0.0):      # sedikit sela supaya tidak bolak-balik di garis batas
			return t
	return -1

func _atur(kerja_maks := 3) -> void:
	if pusat.x > 1e8:
		return
	for k in _petak.keys():
		var kini: int = _petak[k]["tingkat"]
		if _mau(_jarak_petak(k, 64.0), kini) < 0:
			_lepas(_petak[k])
			_petak.erase(k)
	for k in _padi.keys():
		if _jarak_petak(k, PADI) > JAUH_PADI + 6.0:
			for n in _padi[k]:
				n.queue_free()
			_padi.erase(k)
	if _kerja.size() >= kerja_maks:
		return
	var perlu := []
	var s: Vector2i = d.sel_di(pusat)
	var r := ceili(float(JARAK[JAUH]) / 64.0)
	for x in range(s.x - r, s.x + r + 1):
		for y in range(s.y - r, s.y + r + 1):
			var k := Vector2i(x, y)
			var j := _jarak_petak(k, 64.0)
			var kini: int = _petak[k]["tingkat"] if _petak.has(k) else -1
			var t := _mau(j, kini)
			if t >= 0 and t != kini and not _kerja.has(k):
				perlu.append([j if t > kini else j + 1000.0, k, t])
	s = Vector2i((pusat / PADI).floor())
	r = ceili(JAUH_PADI / PADI)
	for x in range(s.x - r, s.x + r + 1):
		for y in range(s.y - r, s.y + r + 1):
			var k := Vector2i(x, y)
			var kk := Vector3i(x, y, 1)
			var j := _jarak_petak(k, PADI)
			if j < JAUH_PADI and not _padi.has(k) and not _kerja.has(kk):
				perlu.append([j + 20.0, kk, 0])
	perlu.sort_custom(func(a, b): return a[0] < b[0])
	for it in perlu.slice(0, kerja_maks - _kerja.size()):
		_kerja[it[1]] = WorkerThreadPool.add_task(_rakit.bind(it[1], it[2]), false, "petak daerah")

func _rakit(k, t: int) -> void:
	if _tutup:
		return
	var h: Dictionary = _rakit_padi(k) if k is Vector3i else _rakit_petak(k, t)
	h["k"] = k
	_kunci.lock()
	_hasil.append(h)
	_kunci.unlock()

func _terima(maks: int) -> void:
	for i in maks:
		_kunci.lock()
		var h = _hasil.pop_front()
		_kunci.unlock()
		if h == null:
			return
		var k = h["k"]
		if _kerja.has(k):
			if _kerja[k] >= 0:
				WorkerThreadPool.wait_for_task_completion(_kerja[k])
			_kerja.erase(k)
		if k is Vector3i:
			_pasang_padi(Vector2i(k.x, k.y), h)
		else:
			if _petak.has(k):
				_lepas(_petak[k])
			_petak[k] = _pasang(k, h)

func _lepas(p: Dictionary) -> void:
	if p["simpul"] != null:
		p["simpul"].queue_free()

func _exit_tree() -> void:
	_tutup = true
	for k in _kerja:
		if _kerja[k] >= 0:
			WorkerThreadPool.wait_for_task_completion(_kerja[k])
	_kerja.clear()

func sibuk() -> bool:
	return not _kerja.is_empty()

func _benda(induk: Node3D, m: Mesh, b: Material, bayang := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = b
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bayang:
		Lapangan._membayang(mi)
	induk.add_child(mi)
	return mi

func _pasang(k: Vector2i, h: Dictionary) -> Dictionary:
	if h["kosong"]:
		return {"tingkat": h["tingkat"], "simpul": null}
	var n := Node3D.new()
	n.position = Vector3((k.x + 0.5) * 64.0, 0, (k.y + 0.5) * 64.0)
	add_child(n)
	var dekat: bool = h["tingkat"] == DEKAT
	for it in [["badan", bahan], ["daun", bahan_daun], ["pelepah", bahan_pelepah], ["air", bahan_air]]:
		if h[it[0]] != null:
			_benda(n, h[it[0]], it[1], dekat and it[0] != "air")
	for r in h["rinci"]:
		var mi := _benda(n, r[0], bahan)
		mi.transform = r[1]
		mi.visibility_range_end = 38.0
		mi.visibility_range_end_margin = 3.0
	for m in h["model"]:
		var s: Node3D = _model[m[0]].instantiate()
		s.transform = m[1]
		n.add_child(s)
		for x: GeometryInstance3D in s.find_children("*", "GeometryInstance3D", true, false):
			x.visibility_range_end = 55.0
			x.visibility_range_end_margin = 3.0
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in h["kampung"]:
		var s := Kampung3d.simpul(m[0], m[1])
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if dekat:
			Lapangan._membayang(s)
		n.add_child(s)
	for l in h["tulisan"]:
		var t: Label3D = Lapangan.tulis(n, l[0], l[1].origin, l[2], l[3], l[4])
		t.basis = l[1].basis
		t.visibility_range_end = 80.0 if l[2] > 0.4 else 45.0
	if not h["padat"].is_empty():
		var b := StaticBody3D.new()
		b.collision_mask = 0
		b.collision_layer = Kampung.LAPIS | 1
		b.set_meta("bunyi", "papan")
		n.add_child(b)
		for q in h["padat"]:
			var s := BoxShape3D.new()
			s.size = q[1]
			var o := b.create_shape_owner(b)
			b.shape_owner_set_transform(o, q[0])
			b.shape_owner_add_shape(o, s)
	n.reset_physics_interpolation()
	return {"tingkat": h["tingkat"], "simpul": n}

# ------------------------------------------------------------------ merakit satu petak (di benang lain)
func _rakit_petak(k: Vector2i, tingkat: int) -> Dictionary:
	var isi: Dictionary = d.isi(k)
	var rumah: Array = d.rumah(k)
	var h := {"tingkat": tingkat, "kosong": true, "badan": null, "daun": null, "pelepah": null, "air": null, "rinci": [], "tulisan": [], "padat": [], "model": [], "kampung": []}
	if isi["jalan"].is_empty() and isi["air"].is_empty() and isi["rel"].is_empty() and isi["kolam"].is_empty() and rumah.is_empty() and tingkat == JAUH:
		return h
	var r: Rect2 = d.kotak_sel(k)
	var o := Vector3(r.get_center().x, 0, r.get_center().y)
	var b := Bentuk.Rakit.new()
	var air := Bentuk.Rakit.new()
	var tk := Tukang.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var ruas := []                 # [a, b, setengah lebar, kelas] potongan jalan di petak ini, untuk dijauhi rumah dan pohon
	for i in isi["jalan"]:
		_jalan(tk, d.jalan[i], r, o, tingkat, ruas, rng)
	for i in isi["rel"]:
		_rel(tk, d.rel[i], r, o, tingkat, h, ruas)
	for i in isi["air"]:
		_kali(tk, air, d.air[i], r, o, tingkat, h, ruas)
	for i in isi["kolam"]:
		_kolam(air, d.kolam[i], r, o)
	var kotak_rumah := []
	for q in rumah:
		_rumah(b, tk, q, o, tingkat, h, ruas, kotak_rumah, rng)
	for q in tambahan.di(k, r):
		_tambahan(b, tk, q, o, tingkat, h)
		kotak_rumah.append([q[1], Basis(Vector3.UP, q[2]), float(q[3]) * 0.5 + 0.8, float(q[4]) * 0.5 + 0.8])
	for l in tambahan.lapang:      # lapangan desa bisa melewati batas petak: pohon petak sebelah juga harus menjauh
		if r.grow(20.0).has_point(l[0]) and not r.has_point(l[0]):
			kotak_rumah.append([l[0], Basis(Vector3.UP, l[1]), Tambahan.LAPANG.x * 0.5 + 0.8, Tambahan.LAPANG.y * 0.5 + 0.8])
	var daun := Bentuk.Rakit.new()
	var pelepah := Bentuk.Rakit.new()
	_pohon(b, daun, pelepah, k, r, o, tingkat, ruas, kotak_rumah, rng)
	if tingkat >= SEDANG:
		_tiang(tk, isi["jalan"], r, o, tingkat, h)
	b.tukang(tk)
	h["badan"] = b.jadi()
	h["daun"] = daun.jadi()
	h["pelepah"] = pelepah.jadi()
	h["air"] = air.jadi()
	h["kosong"] = b.kosong() and daun.kosong() and air.kosong()
	return h

## Bagian ruas a-b yang ada di dalam kotak, atau kosong.
static func _potong(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
	var t0 := 0.0
	var t1 := 1.0
	var u := b - a
	for q in [[-u.x, a.x - r.position.x], [u.x, r.end.x - a.x], [-u.y, a.y - r.position.y], [u.y, r.end.y - a.y]]:
		if is_zero_approx(q[0]):
			if q[1] < 0.0:
				return PackedVector2Array()
		else:
			var t: float = q[1] / q[0]
			if q[0] < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
	return PackedVector2Array([a + u * t0, a + u * t1]) if t1 > t0 else PackedVector2Array()

static func _pita(tk: Tukang, a: Vector2, b: Vector2, s0: float, s1: float, y: float, o: Vector3, w: Color) -> void:
	var u := (b - a).normalized()
	var s := Vector2(-u.y, u.x)
	var q := [a + s * s0, b + s * s0, b + s * s1, a + s * s1]
	tk.segi(Vector3(q[0].x, y, q[0].y) - o, Vector3(q[3].x, y, q[3].y) - o, Vector3(q[2].x, y, q[2].y) - o, Vector3(q[1].x, y, q[1].y) - o, w)

static func _bulat(tk: Tukang, p: Vector2, jari: float, y: float, o: Vector3, w: Color) -> void:
	var c := Vector3(p.x, y, p.y) - o
	for i in 8:
		var a0 := TAU * i / 8.0
		var a1 := TAU * (i + 1) / 8.0
		tk.tiga(c, c + Vector3(cos(a1), 0, sin(a1)) * jari, c + Vector3(cos(a0), 0, sin(a0)) * jari, w)

func _jalan(tk: Tukang, j: Dictionary, r: Rect2, o: Vector3, tingkat: int, ruas: Array, rng: RandomNumberGenerator) -> void:
	var kl: int = j["kelas"]
	if kl > 5 or (tingkat == JAUH and kl >= 4):
		return
	var t: PackedVector2Array = j["titik"]
	var l: float = float(j["lebar"]) * 0.5
	var y: float = float(TINGGI_JALAN[kl]) + (0.12 if tingkat == JAUH else 0.0)
	var w: Color = WARNA_JALAN[kl]
	for i in t.size() - 1:
		var g := _potong(t[i], t[i + 1], r)
		if g.is_empty():
			continue
		ruas.append([g[0], g[1], l, kl])
		tk.bahan = Lapangan.TANAH
		if tingkat > JAUH and kl < 4:      # bahu jalan tanah
			_pita(tk, g[0], g[1], -l - 0.55, l + 0.55, 0.006, o, Color("7c7050"))
		tk.bahan = Lapangan.SEMEN if kl < 4 else Lapangan.TANAH
		_pita(tk, g[0], g[1], -l, l, y, o, w)
		if r.has_point(t[i]):
			_bulat(tk, t[i], l, y, o, w)
		if r.has_point(t[i + 1]) and i == t.size() - 2:
			_bulat(tk, t[i + 1], l, y, o, w)
		if tingkat < SEDANG:
			continue
		var u := g[1] - g[0]
		var L := u.length()
		u /= maxf(L, 0.001)
		if kl <= 1:      # garis putus-putus dan garis tepi
			var a := 1.5
			while a < L - 2.0:
				_pita(tk, g[0] + u * a, g[0] + u * (a + 2.4), -0.06, 0.06, y + 0.008, o, Color("d9d4c6"))
				a += 6.0
			if kl == 0:
				for s in [-1.0, 1.0]:
					_pita(tk, g[0], g[1], s * (l - 0.35) - 0.05, s * (l - 0.35) + 0.05, y + 0.008, o, Color("c9c4b6"))
		elif kl == 3 and tingkat == DEKAT:      # sambungan cor beton tiap tiga meter
			var a := 0.0
			while a < L:
				_pita(tk, g[0] + u * a, g[0] + u * (a + 0.03), -l, l, y + 0.004, o, Color("4a453e"))
				a += 3.0
	tk.bahan = Lapangan.PLESTER

## Rel dan jalan layang kereta cepat.
func _rel(tk: Tukang, j: Dictionary, r: Rect2, o: Vector3, tingkat: int, h: Dictionary, ruas: Array) -> void:
	var t: PackedVector2Array = j["titik"]
	var naik := 9.0 if j["cepat"] else 0.0
	for i in t.size() - 1:
		var g := _potong(t[i], t[i + 1], r)
		if g.is_empty():
			continue
		var u := g[1] - g[0]
		var L := u.length()
		u /= maxf(L, 0.001)
		ruas.append([g[0], g[1], 3.0, 0])
		if j["cepat"]:
			var c := (g[0] + g[1]) * 0.5
			var bs := Basis(Vector3.UP, atan2(-u.y, u.x))
			tk.kotak(Vector3(L + 0.1, 1.4, 5.4), Vector3(c.x, naik, c.y) - o, Color("c9c4b8"), bs, 0.8)
			for s in [-1.0, 1.0]:
				tk.kotak(Vector3(L + 0.1, 1.0, 0.25), Vector3(c.x, naik + 1.2, c.y) - o + bs * Vector3(0, 0, s * 2.6), Color("d8d4c8"), bs, 0.9)
			var a := 16.0
			while a < L:
				var p := g[0] + u * a
				tk.kotak(Vector3(1.6, naik - 0.6, 2.4), Vector3(p.x, (naik - 0.6) * 0.5, p.y) - o, Color("b5afa2"), bs, 0.7)
				h["padat"].append([Transform3D(bs, Vector3(p.x, 2.0, p.y) - o), Vector3(1.6, 4.0, 2.4)])
				a += 32.0
			continue
		tk.bahan = Lapangan.TANAH
		_pita(tk, g[0], g[1], -2.0, 2.0, 0.05, o, Color("6f665c"))
		tk.bahan = Lapangan.BESI
		if tingkat == JAUH:
			continue
		var bs := Basis(Vector3.UP, atan2(-u.y, u.x))
		var c := (g[0] + g[1]) * 0.5
		for s in [-1.0, 1.0]:
			tk.kotak(Vector3(L, 0.14, 0.07), Vector3(c.x, 0.16, c.y) - o + bs * Vector3(0, 0, s * 0.54), Color("8f7a68"), bs)
		if tingkat == DEKAT:
			tk.bahan = Lapangan.SEMEN
			var a := 0.3
			while a < L:
				var p := g[0] + u * a
				tk.kotak(Vector3(0.22, 0.1, 2.0), Vector3(p.x, 0.08, p.y) - o, Color("a39c90"), bs)
				a += 0.62
	tk.bahan = Lapangan.PLESTER

## Kali dan saluran: air di antara dua tanggul. Tanggulnya terputus di jalan, dan di situ ada jembatan bersandaran.
func _kali(tk: Tukang, air, j: Dictionary, r: Rect2, o: Vector3, tingkat: int, h: Dictionary, ruas: Array) -> void:
	var t: PackedVector2Array = j["titik"]
	var l: float = float(j["lebar"]) * 0.5
	var ta := Tukang.new()
	var jl := ruas.duplicate()
	for i in t.size() - 1:
		var g := _potong(t[i], t[i + 1], r)
		if g.is_empty():
			continue
		_pita(ta, g[0], g[1], -l, l, 0.010, o, Color.WHITE)
		if r.has_point(t[i]):
			_bulat(ta, t[i], l, 0.010, o, Color.WHITE)
		if tingkat == JAUH:
			continue
		var u := g[1] - g[0]
		var L := u.length()
		u /= maxf(L, 0.001)
		var s := Vector2(-u.y, u.x)
		var putus := []
		for q in jl:
			var x = Geometry2D.segment_intersects_segment(g[0] - u, g[1] + u, q[0], q[1])
			if x == null:
				continue
			var uj: Vector2 = (q[1] - q[0]).normalized()
			var lb: float = float(q[2]) / maxf(absf(uj.cross(u)), 0.35)
			var a: float = (x - g[0]).dot(u)
			putus.append(Vector2(a - lb - 0.3, a + lb + 0.3))
			if q[3] < 5:
				for sj in [-1.0, 1.0]:      # sandaran jembatan
					var tj: Vector2 = Vector2(-uj.y, uj.x) * sj * (float(q[2]) + 0.12)
					var pj := (l + 1.0) / maxf(absf(uj.cross(u)), 0.35)
					var c: Vector2 = x + tj
					if _di_jalan(c - uj * pj, c + uj * pj, -0.05):      # pertigaan tepat di atas kali: jangan melintang di jalan sebelahnya
						continue
					var bs := Basis(Vector3.UP, atan2(-uj.y, uj.x))
					tk.kotak(Vector3(pj * 2.0, 0.7, 0.18), Vector3(c.x, 0.35, c.y) - o, Color("d8d2c2"), bs, 0.7)
					tk.kotak(Vector3(pj * 2.0 + 0.1, 0.1, 0.28), Vector3(c.x, 0.72, c.y) - o, Color("b8322c") if int(x.x) % 2 == 0 else Color("2f62a8"), bs)
					h["padat"].append([Transform3D(bs, Vector3(c.x, 0.5, c.y) - o), Vector3(pj * 2.0, 1.0, 0.2)])
		putus.sort_custom(func(a, b): return a.x < b.x)
		var a := 0.0
		putus.append(Vector2(L, L))
		for q in putus:
			var sampai := minf(q.x, L)
			if sampai - a > 0.3:
				_tanggul(tk, g[0] + u * a, g[0] + u * sampai, s, l, o, tingkat, h)
			a = maxf(a, q.y)
	air.tukang(ta)

static func _tanggul(tk: Tukang, a: Vector2, b: Vector2, s: Vector2, l: float, o: Vector3, tingkat: int, h: Dictionary) -> void:
	tk.bahan = Lapangan.TANAH
	var t := 0.55 if l > 3.0 else 0.28
	var lb := 1.0 if l > 3.0 else 0.5
	var rumput := Color("6d7a3a")
	for k in [-1.0, 1.0]:
		var g := []
		for q in [[l - 0.1, 0.0], [l + 0.25, t], [l + 0.25 + lb, t], [l + 0.8 + lb * 1.6, 0.0]]:
			g.append([a + s * k * float(q[0]), b + s * k * float(q[0]), float(q[1])])
		for i in 3:
			var p0 := Vector3(g[i][0].x, g[i][2], g[i][0].y) - o
			var p1 := Vector3(g[i][1].x, g[i][2], g[i][1].y) - o
			var p2 := Vector3(g[i + 1][1].x, g[i + 1][2], g[i + 1][1].y) - o
			var p3 := Vector3(g[i + 1][0].x, g[i + 1][2], g[i + 1][0].y) - o
			var w := Color("9a8a6a") if i == 0 else rumput
			if k > 0.0:
				tk.segi(p0, p1, p2, p3, w)
			else:
				tk.segi(p1, p0, p3, p2, w)
	if tingkat == DEKAT:
		var c := (a + b) * 0.5
		var u := (b - a).normalized()
		h["padat"].append([Transform3D(Basis(Vector3.UP, atan2(-u.y, u.x)), Vector3(c.x, 0.7, c.y) - o), Vector3(a.distance_to(b), 1.4, l * 2.0 + 0.9)])
	tk.bahan = Lapangan.PLESTER

func _kolam(air, p: PackedVector2Array, r: Rect2, o: Vector3) -> void:
	var ta := Tukang.new()
	for q in Geometry2D.intersect_polygons(p, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])):
		var x := Geometry2D.triangulate_polygon(q)
		for i in range(0, x.size(), 3):
			var v := [q[x[i]], q[x[i + 1]], q[x[i + 2]]]
			if (v[1] - v[0]).cross(v[2] - v[0]) > 0.0:
				v = [v[0], v[2], v[1]]
			ta.tiga(Vector3(v[0].x, 0.011, v[0].y) - o, Vector3(v[1].x, 0.011, v[1].y) - o, Vector3(v[2].x, 0.011, v[2].y) - o, Color.WHITE)
	air.tukang(ta)

static func _dekat_ruas(p: Vector2, ruas: Array, sela: float) -> bool:
	for q in ruas:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, q[0], q[1])) < float(q[2]) + sela:
			return true
	return false

## Pagar atau tiang yang akan dipasang di garis a-b ini berdiri di badan jalan? Dilihat ke peta, bukan ke ruas petak ini saja,
## karena jalan di petak sebelah juga bisa mepet.
## Tinggi jalan yang diinjak di titik itu; di luar jalan 0. Dipakai medan.gd.
func alas(p: Vector2) -> float:
	var y := 0.0
	for k in d.isi(d.sel_di(p))["jalan"]:
		var j: Dictionary = d.jalan[k]
		if j["kelas"] > 5 or TINGGI_JALAN[j["kelas"]] <= y:
			continue
		var t: PackedVector2Array = j["titik"]
		var l := float(j["lebar"]) * 0.5
		for s in t.size() - 1:
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, t[s], t[s + 1])) < l * l:
				y = TINGGI_JALAN[j["kelas"]]
				break
	return y

func _di_jalan(a: Vector2, b: Vector2, sela := 0.2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 1.2))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		for k in d.isi(d.sel_di(p))["jalan"]:
			var j: Dictionary = d.jalan[k]
			if j["kelas"] > 5:
				continue
			var t: PackedVector2Array = j["titik"]
			for s in t.size() - 1:
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, t[s], t[s + 1])) < float(j["lebar"]) * 0.5 + sela:
					return true
	return false

func _rumah(b, tk: Tukang, q: Array, o: Vector3, tingkat: int, h: Dictionary, ruas: Array, kotak_rumah: Array, rng: RandomNumberGenerator) -> void:
	var p: Vector2 = q[0]
	var w: float = q[1]
	var dl: float = q[2]
	var no: int = q[4]
	var acak_ := rand_from_seed(no * 7919 + 13)[0]
	var bs := Basis(Vector3.UP, q[3])
	var t := Transform3D(bs, Vector3(p.x, 0, p.y) - o)
	kotak_rumah.append([p, bs, w * 0.5, dl * 0.5])
	var tembok: Color = Bentuk.CAT_TEMBOK[acak_ % Bentuk.CAT_TEMBOK.size()]
	var bawah: Color = Bentuk.CAT_BAWAH[(acak_ >> 5) % Bentuk.CAT_BAWAH.size()]
	var genteng: Color = Bentuk.CAT_ATAP[(acak_ >> 9) % Bentuk.CAT_ATAP.size()]
	var limas := int((acak_ >> 13) & 3 == 0 or w / dl > 1.5)
	var khusus: Array = _khusus.get(no, [])
	var tinggi := 3.2
	# jarak muka rumah ke tepi jalan, dan kelas jalannya
	var muka := p + Vector2(bs.z.x, bs.z.z) * dl * 0.5
	var halaman := 99.0
	var kelas := 9
	for s in ruas:
		var j: float = muka.distance_to(Geometry2D.get_closest_point_to_segment(muka, s[0], s[1])) - float(s[2])
		if j < halaman:
			halaman = j
			kelas = s[3]
	var besar := w * dl > 190.0 or maxf(w, dl) > 17.0
	if khusus.is_empty() and minf(w, dl) < 3.7 and not besar:
		var ku := bs.scaled_local(Vector3(w, 2.5, dl))
		if tingkat == JAUH:
			return
		_bagian(b, bentuk.kecil, Transform3D(ku, t.origin), tembok.darkened(0.12), bawah, Bentuk.CAT_SENG[acak_ % 5])
		tinggi = 2.5
	elif tingkat == JAUH or (tingkat == SEDANG and not besar and khusus.is_empty()):
		var dua: bool = not besar and w > 6.0 and dl > 6.0 and (acak_ >> 16) % 11 == 0
		tinggi = 6.3 if dua else (4.6 if besar else 3.2)
		if besar:
			genteng = Bentuk.CAT_SENG[acak_ % 5]
		var pr: Array = (bentuk.jauh if tingkat == JAUH else bentuk.sedang)[limas]
		_bagian(b, pr[0], Transform3D(bs.scaled_local(Vector3(w, tinggi, dl)), t.origin), tembok, bawah, genteng)
		var ad := dl + 1.2
		_bagian(b, pr[1], Transform3D(bs.scaled_local(Vector3(w + 0.9, minf(ad * 0.30, 3.4) if not besar else ad * 0.16, ad)), t * Vector3(0, tinggi - 0.06, 0)), tembok, bawah, genteng)
	elif not khusus.is_empty():
		tinggi = _bangunan_umum(b, t, w, dl, khusus, h)
	elif besar:
		tinggi = _besar(b, t, w, dl, tembok, bawah, Bentuk.CAT_SENG[acak_ % 5], w / dl > 2.2 and dl < 13.0)
	elif w > 6.0 and dl > 6.0 and (acak_ >> 16) % 11 == 0:
		if (acak_ >> 18) & 1 and _muat("perumahan", w, dl):
			_cetakan(b, h, bentuk.asia["perumahan"], t, w, dl, tembok, bawah, Bentuk.CAT_ATAP[(acak_ >> 9) % 7].lerp(Color("55565a"), 0.6))
		else:
			_cetakan(b, h, bentuk.tingkat[0 if w < 8.2 else 1], t, w, dl, tembok, bawah, genteng)
		tinggi = 6.3
	elif kelas <= 2 and halaman < 8.0 and (acak_ >> 20) % 10 < 5 and _usaha(b, h, t, w, dl, kelas, acak_, tembok, bawah):
		pass
	elif kelas <= 2 and halaman < 7.0 and w < 10.0 and (acak_ >> 20) % 10 < 5:
		var c: Color = Bentuk.CAT_TOKO[(acak_ >> 9) % Bentuk.CAT_TOKO.size()]
		_cetakan(b, h, bentuk.toko[acak_ & 1], t, w, dl, c, Bentuk.CAT_PAPAN[(acak_ >> 5) % 5], c)
		var tulis: String = ["WARUNG KOPI", "SEMBAKO", "TOKO KELONTONG", "WARUNG NASI", "PULSA", "BENGKEL", "AIR GALON", "PANGKAS RAMBUT", "WARUNG SAYUR", "TOKO BANGUNAN"][(acak_ >> 11) % 10]
		h["tulisan"].append([tulis, Transform3D(bs, t * Vector3(0, 3.18, dl * 0.5 + 0.32)), 0.36, Color("20242c"), Color(0, 0, 0, 0)])
	elif (acak_ >> 15) % 5 < 2 and _muat("rumah", w, dl):
		_cetakan(b, h, bentuk.asia["rumah"], t, w, dl, tembok, bawah, genteng)
	else:
		var pilih := 0
		var beda := 1e9
		for i in Bentuk.UKURAN.size():
			var u: Vector2 = Bentuk.UKURAN[i]
			var s: float = absf(log(w / u.x)) + absf(log(dl / u.y))
			if s < beda:
				beda = s
				pilih = i
		_cetakan(b, h, bentuk.rumah[pilih * 2 + limas], t, w, dl, tembok, bawah, genteng)
	if tingkat < DEKAT:
		return
	if not h.get("bebas", false):
		h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0)), Vector3(w, 3.4, dl)])
	h.erase("bebas")
	# pagar depan dengan celah pintu, kalau halamannya cukup
	if khusus.is_empty() and not besar and halaman > 2.4 and halaman < 9.0 and (acak_ >> 24) % 5 < 2:
		var z := dl * 0.5 + minf(halaman - 0.5, 4.2)
		for s in [-1.0, 1.0]:
			var lb := (w - 1.6) * 0.5 + 0.4
			var c := Vector3(s * (0.8 + lb * 0.5), 0.45, z)
			var u0: Vector3 = t * Vector3(s * 0.7, 0, z) + o
			var u1: Vector3 = t * Vector3(s * (0.8 + lb), 0, z) + o
			if _di_jalan(Vector2(u0.x, u0.z), Vector2(u1.x, u1.z)):
				continue
			tk.kotak(Vector3(lb, 0.9, 0.14), t * c, tembok.darkened(0.1), bs)
			tk.benda(Lapangan.SEMEN, Vector3(lb + 0.06, 0.07, 0.22), t * (c + Vector3(0, 0.47, 0)), Color("8d877b"), bs)
			tk.kotak(Vector3(0.28, 1.25, 0.28), t * Vector3(s * 0.8, 0.62, z), bawah, bs)
			h["padat"].append([t * Transform3D(Basis.IDENTITY, c + Vector3(0, 0.2, 0)), Vector3(lb, 1.3, 0.2)])
	if halaman > 2.0 and khusus.is_empty() and not besar:
		var u := -w * 0.36
		tk.tabung(t * Vector3(u, 0.05, dl * 0.5 + 1.1), t * Vector3(u, 0.37, dl * 0.5 + 1.1), 0.14, 0.2, [Color("a4552f"), Color("d9d3c6"), Color("3a5f4a")][no % 3], 8)
		if (acak_ >> 27) % 6 == 0:
			var mt := Tukang.new()
			Lapangan._motor(mt, Vector3.ZERO, [Color("a81f24"), Color("202226"), Color("2c5a94"), Color("bfc3c6")][no % 4], 0.0)
			b.tempel(Bentuk.Pemilah.larik(mt.st), t * Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.3, 0.3)), Vector3(w * 0.3, 0, dl * 0.5 + 1.7)))

## Cetakan Asia 3D Assets cukup dekat dengan ukuran bangunan sungguhannya, jadi tidak perlu ditarik sampai gepeng?
func _muat(nama: String, w: float, dl: float, batas := 0.36) -> bool:
	var u: Vector2 = bentuk.asia[nama][0]
	return absf(log(w / u.x)) < batas and absf(log(dl / u.y)) < batas

## Tempat usaha di tepi jalan ramai: ruko, swalayan, warung, kios. Bentuk dipilih yang pas dengan denahnya; false kalau tidak ada yang pas.
func _usaha(b, h: Dictionary, t: Transform3D, w: float, dl: float, kelas: int, no: int, tembok: Color, bawah: Color) -> bool:
	var pas: Array = ["ruko", "swalayan", "warung", "kios_tutup", "kios_kopi"].filter(func(n): return _muat(n, w, dl, 0.42) and (n != "ruko" or kelas <= 1))
	if pas.is_empty():
		return false
	var n: String = pas[(no >> 22) % pas.size()]
	_cetakan(b, h, bentuk.asia[n], t, w, dl, tembok, bawah, bawah)
	var u: Vector2 = bentuk.asia[n][0]
	var papan := {"ruko": [["TOKO KELONTONG", "TOKO BUAH", "FOTOKOPI", "TOKO KAIN", "APOTEK"], Vector3(0, 3.2, u.y * 0.5 - 0.30), 0.36], "swalayan": [["SWALAYAN 27", "KAMPUNG MART"], Vector3(0, 3.4, u.y * 0.5 - 0.60), 0.62],
		"kios_kopi": [["KOPI GANG 27", "KOPI SUSU"], Vector3(0, 3.26, u.y * 0.5 - 0.94), 0.34]}
	if papan.has(n):
		var q: Array = papan[n]
		var s := Vector3(w / u.x, 1.0, dl / u.y)
		h["tulisan"].append([q[0][(no >> 11) % q[0].size()], Transform3D(t.basis, t * (q[1] * s)), q[2], Color("fff6e0"), Color(0, 0, 0, 0)])
	return true

static func _bagian(b, isi: Array, t: Transform3D, tembok: Color, bawah: Color, genteng: Color) -> void:
	b.tempel(isi[0], t)
	b.tempel(isi[1], t, tembok)
	b.tempel(isi[2], t, bawah)
	b.tempel(isi[3], t, genteng)

## Menempel cetakan rumah: melar sedikit ke ukuran sungguhannya, tingginya tetap.
static func _cetakan(b, h: Dictionary, c: Array, t: Transform3D, w: float, dl: float, tembok: Color, bawah: Color, genteng: Color) -> void:
	var u: Vector2 = c[0]
	var q := Transform3D(t.basis.scaled_local(Vector3(w / u.x, 1.0, dl / u.y)), t.origin)
	_bagian(b, c[2], q, tembok, bawah, genteng)
	h["rinci"].append([c[3], q])

## Bangunan besar: gudang beratap seng, atau deretan ruang berselasar (sekolah, kontrakan, kantor).
static func _besar(b, t: Transform3D, w: float, dl: float, tembok: Color, bawah: Color, seng: Color, deret: bool) -> float:
	var p := Bentuk.Pemilah.new()
	var tinggi := 3.4 if deret else clampf(minf(w, dl) * 0.32, 4.2, 7.5)
	if deret and dl > 5.5:      # selasarnya di dalam denah, tidak menjorok ke jalan
		dl -= 1.8
		t = t * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.9))
	var f := dl * 0.5
	p.kotak(Vector3(w, tinggi, dl), Vector3(0, tinggi * 0.5, 0), tembok)
	p.kotak(Vector3(w + 0.04, 1.0, dl + 0.04), Vector3(0, 0.5, 0), bawah)
	p.limas = deret
	p.landai = 0.55 if deret else 0.28
	p.atap(Vector3(0, tinggi - 0.05, 0), w + 1.0, dl + (3.2 if deret else 1.0), 0.0, Bentuk.CAT_ATAP[0] if deret else seng)
	var n := maxi(2, int(w / (3.4 if deret else 6.0)))
	for i in n:
		var u := -w * 0.5 + (i + 0.5) * w / n
		if deret:
			p.benda(Lapangan.KAYU, Vector3(0.95, 2.1, 0.06), Vector3(u - 0.8, 1.1, f + 0.02), Color("5a4a78") if i % 2 == 0 else Color("4a6a5a"))
			p.benda(Lapangan.BESI, Vector3(1.3, 1.0, 0.05), Vector3(u + 0.6, 1.75, f + 0.02), Color("26333c"))
			for s in [-1.0, 1.0]:
				p.benda(Lapangan.KAYU, Vector3(1.4, 0.07, 0.1), Vector3(u + 0.6, 1.75 + s * 0.53, f + 0.03), Color("efe8d8"))
			p.kotak(Vector3(0.2, 2.9, 0.2), Vector3(-w * 0.5 + i * w / n + 0.1, 1.45, f + 1.5), Color("efe8d8"))
		else:
			p.benda(Lapangan.BESI, Vector3(w / n * 0.7, 0.7, 0.05), Vector3(u, tinggi - 1.0, f + 0.02), Color("3a4a52"))
			p.benda(Lapangan.BESI, Vector3(w / n * 0.7, 0.7, 0.05), Vector3(u, tinggi - 1.0, -f - 0.02), Color("3a4a52"))
	if deret:
		p.kotak(Vector3(w, 0.16, 1.8), Vector3(0, 0.06, f + 0.9), Color("b1a998"))
	else:
		p.benda(Lapangan.SENG, Vector3(4.0, 3.2, 0.08), Vector3(0, 1.6, f + 0.03), Color("7f8fa0"))
	_bagian(b, p.hasil(), t, tembok, bawah, seng)
	return tinggi

func _bangunan_umum(b, t: Transform3D, w: float, dl: float, k: Array, h: Dictionary) -> float:
	var nama: String = String(k[1]).to_upper()
	if k[0] == "musholla" and minf(w, dl) > 8.0:
		var m: Array = bentuk.asia["masjid"]
		var s := clampf(minf(w / m[0].x, dl / m[0].y), 0.85, 1.7)
		_bagian(b, m[2], Transform3D(t.basis.scaled_local(Vector3.ONE * s), t.origin), Color.WHITE, [Color("4f8a78"), Color("6f9a5a"), Color("5b86a4"), Color("b59a5a")][hash(nama) % 4], Color.WHITE)
		h["rinci"].append([m[3], Transform3D(t.basis.scaled_local(Vector3.ONE * s), t.origin)])
		h["tulisan"].append([nama, Transform3D(t.basis, t * (Vector3(-0.6, 4.75, 4.2) * s)), 0.42, Color("1f5b3c"), Color(0, 0, 0, 0)])
		return 5.0 * s
	if k[0] == "musholla":
		var tb := Tukang.new()
		var r := Tukang.new()
		Desa._musholla(tb, r)
		var s := clampf(minf(w / 8.6, dl / 7.6), 0.9, 1.6)
		b.tempel(Bentuk.Pemilah.larik(tb.st), Transform3D(t.basis.scaled_local(Vector3.ONE * s), t.origin))
		b.tempel(Bentuk.Pemilah.larik(r.st), Transform3D(t.basis.scaled_local(Vector3.ONE * s), t.origin))
		h["tulisan"].append([nama, Transform3D(t.basis, t * (Vector3(0, 2.92, 4.62) * s)), 0.30, Color("f7f3e6"), Color(0, 0, 0, 0)])
		return 4.0
	if k[0] == "balai" and minf(w, dl) > 7.0:      # pendopo desa beratap joglo, tiang bendera di halamannya
		var m: Array = bentuk.asia["joglo"]
		var s := clampf(minf(w / m[0].x, dl / m[0].y), 0.75, 1.5)
		var q := Transform3D(t.basis.scaled_local(Vector3.ONE * s), t.origin)
		_bagian(b, m[2], q, Color("efe8d8"), Color("6a4a2e"), Color("8a4a2c"))
		h["rinci"].append([m[3], q])
		h["tulisan"].append([nama, Transform3D(t.basis, t * Vector3(0, 2.75 * s, m[0].y * 0.5 * s + 0.1)), 0.40, Color("fff6e0"), Color("2a1c18")])
		_tiang_bendera(b, t, Vector3(w * 0.5 + 1.0, 0, dl * 0.5 + 2.0))
		return 4.0 * s
	var bawah: Color = {"sekolah": Color("8c2f2b"), "puskesmas": Color("2f6b4a")}.get(k[0], Color("2f5a86"))
	if minf(w, dl) > 17.0:
		return _tiga_sayap(b, t, w, dl, bawah, nama, k[0], h)
	var tg := _besar(b, t, w, dl, Color("f0ede2"), bawah, Color("a9552f"), true)
	h["tulisan"].append([nama, Transform3D(t.basis, t * Vector3(0, tg - 0.75, dl * 0.5 + 1.72)), 0.46, Color("fff6e0"), Color("2a1c18")])
	var p := Bentuk.Pemilah.new()
	var f := dl * 0.5
	match k[0]:
		"sekolah":      # halaman semen tempat upacara, tiang bendera di tengahnya
			p.benda(Lapangan.SEMEN, Vector3(minf(w, 22.0), 0.05, 7.0), Vector3(0, 0.02, f + 5.4), Color("a59e90"))
			_tiang_bendera(b, t, Vector3(0, 0, f + 7.6))
		"puskesmas":    # tanda tambah hijau dan kanopi tempat menurunkan pasien
			p.benda(Lapangan.SENG, Vector3(5.0, 0.14, 4.0), Vector3(0, 3.0, f + 3.4), Color("2f8a5a"))
			for s in [-1.0, 1.0]:
				p.kotak(Vector3(0.2, 3.0, 0.2), Vector3(s * 2.3, 1.5, f + 5.2), Color("efeee8"))
			for u in [Vector3(1.5, 0.5, 0.12), Vector3(0.5, 1.5, 0.12)]:
				p.benda(Lapangan.BESI, u, Vector3(-w * 0.5 + 1.6, tg + 0.5, f + 1.75), Color("1f9a5f"))
		"stasiun":      # peron beratap di kedua sisi, bangku tunggu, papan nama biru
			for s in [-1.0, 1.0]:
				p.kotak(Vector3(w + 16.0, 0.32, 3.6), Vector3(0, 0.16, s * (f + 2.0)), Color("b7b0a2"))
				p.benda(Lapangan.SEMEN, Vector3(w + 16.0, 0.03, 0.35), Vector3(0, 0.33, s * (f + 3.5)), Color("e0b23a"))
				p.benda(Lapangan.SENG, Vector3(w + 14.0, 0.12, 3.8), Vector3(0, 3.9, s * (f + 2.0)), Color("46606e"))
				for i in 6:
					p.kotak(Vector3(0.18, 3.7, 0.18), Vector3((i / 5.0 - 0.5) * (w + 12.0), 2.0, s * (f + 2.6)), Color("3c5a68"))
				for i in 3:
					p.benda(Lapangan.KAYU, Vector3(2.0, 0.08, 0.45), Vector3((i - 1) * 5.0, 0.78, s * (f + 0.8)), Color("8a5a34"))
					p.kotak(Vector3(1.7, 0.42, 0.10), Vector3((i - 1) * 5.0, 0.53, s * (f + 0.8)), Color("3a3f42"))
			for x in [-1.0, 1.0]:
				p.kotak(Vector3(0.12, 2.2, 0.12), Vector3(-w * 0.5 - 5.5 + x * 1.5, 1.4, f + 3.0), Color("d8d8d4"))
			p.benda(Lapangan.BESI, Vector3(3.6, 0.9, 0.08), Vector3(-w * 0.5 - 5.5, 2.35, f + 3.0), Color("1f4f86"))
			h["tulisan"].append([nama, Transform3D(t.basis, t * Vector3(-w * 0.5 - 5.5, 2.35, f + 3.06)), 0.34, Color("ffffff"), Color(0, 0, 0, 0)])
	_bagian(b, p.hasil(), t, Color.WHITE, Color.WHITE, Color.WHITE)
	if k[0] == "pasar":      # lapak sayur dan buah berjajar di depan bangunannya
		for i in clampi(int(w / 3.8), 2, 6):
			_bagian(b, bentuk.asia["lapak"][2], t * Transform3D(Basis.IDENTITY, Vector3((i + 0.5 - clampi(int(w / 3.8), 2, 6) * 0.5) * 3.7, 0, dl * 0.5 + 3.6)), Color.WHITE, Color.WHITE, Color.WHITE)
	return tg

## Sekolah atau kantor yang denahnya luas: tiga deret ruang mengelilingi halaman upacara, gerbang di depannya.
func _tiga_sayap(b, t: Transform3D, w: float, dl: float, bawah: Color, nama: String, jenis: String, h: Dictionary) -> float:
	const TEBAL := 8.0
	var tg := 3.4
	var krem := Color("f0ede2")
	var atap := Color("a9552f")
	var belakang := t * Transform3D(Basis.IDENTITY, Vector3(0, 0, -dl * 0.5 + TEBAL * 0.5))
	_besar(b, belakang, w, TEBAL, krem, bawah, atap, true)
	h["padat"].append([belakang * Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0)), Vector3(w, 3.4, TEBAL)])
	var sisa := dl - TEBAL - 4.0
	if sisa > 8.0 and w > 27.0:
		for s in [-1.0, 1.0]:
			var q := t * Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * (w - TEBAL) * 0.5, 0, dl * 0.5 - sisa * 0.5))
			_besar(b, q, sisa, TEBAL, krem, bawah, atap, true)
			h["padat"].append([q * Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0)), Vector3(sisa, 3.4, TEBAL)])
	var p := Bentuk.Pemilah.new()
	var lebar := maxf(8.0, minf(w - TEBAL * 2.0 - 7.0, 30.0))
	var dalam := minf(dl - TEBAL - 6.0, 24.0)
	p.benda(Lapangan.SEMEN, Vector3(lebar, 0.05, dalam), Vector3(0, 0.02, -dl * 0.5 + TEBAL + 3.0 + dalam * 0.5), Color("a59e90"))
	# gerbang: dua tiang dan papan nama di atasnya
	for s in [-1.0, 1.0]:
		p.kotak(Vector3(0.5, 4.2, 0.5), Vector3(s * 3.4, 2.1, dl * 0.5 - 0.4), bawah)
		h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(s * 3.4, 2.1, dl * 0.5 - 0.4)), Vector3(0.5, 4.2, 0.5)])
	p.benda(Lapangan.BESI, Vector3(7.6, 1.0, 0.14), Vector3(0, 4.0, dl * 0.5 - 0.4), bawah.darkened(0.25))
	_bagian(b, p.hasil(), t, Color.WHITE, Color.WHITE, Color.WHITE)
	h["tulisan"].append([nama, Transform3D(t.basis, t * Vector3(0, 4.0, dl * 0.5 - 0.31)), minf(0.52, 8.0 / maxf(1.0, nama.length())), Color("fff6e0"), Color(0, 0, 0, 0)])
	if jenis != "pasar":
		_tiang_bendera(b, t, Vector3(0, 0, -dl * 0.5 + TEBAL + 6.0))
	h["bebas"] = true      # tubuhnya sudah dipasang per sayap, halamannya bisa dimasuki
	return tg

static func _tiang_bendera(b, t: Transform3D, p: Vector3) -> void:
	var tk := Tukang.new()
	tk.tabung(p, p + Vector3(0, 7.2, 0), 0.045, 0.03, Color("dcdcd8"), 8)
	tk.kotak(Vector3(0.9, 0.3, 0.9), p + Vector3(0, 0.15, 0), Color("c9c2b2"))
	Lapangan._bendera(tk, Transform3D(Basis.IDENTITY, p + Vector3(0.78, 6.55, 0)), 1.5, 1.0)
	b.tempel(Bentuk.Pemilah.larik(tk.st), t)

## Pos ronda, saung, pom bensin, gerobak: [jenis, tengah, putaran, lebar, dalam, nomor] dari tambahan_daerah.gd.
func _tambahan(b, tk: Tukang, q: Array, o: Vector3, tingkat: int, h: Dictionary) -> void:
	var t := Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[1].x, 0, q[1].y) - o)
	if MODEL.has(q[0]):
		if tingkat == DEKAT:
			h["model"].append([q[0], t])
			h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), Vector3(float(q[3]) * 0.9, 1.2, float(q[4]) * 0.8)])
		return
	if Tambahan.LAPAK.has(q[0]):
		if tingkat >= SEDANG:
			t = t * Transform3D(Basis.IDENTITY, Kampung3d.geser(q[0]))
			h["kampung"].append([q[0], t])
			if tingkat == DEKAT:
				h["padat"].append_array(Kampung3d.padat(q[0], t))
		return
	if q[0] == "lapang":
		_lapangan_desa(tk, t, tambahan.lapang[int(q[5])][2], int(q[5]), tingkat, h)
		return
	if tingkat == JAUH and q[0] != "pom":
		return
	var m: Array = bentuk.asia[q[0]]
	var cat: Color = [Color("4f8a78"), Color("5b86a4"), Color("b5563c"), Color("c99a3a")][int(q[5]) % 4]
	if q[0] == "pom":
		cat = Color("e4e6e2")
	_bagian(b, m[2], t, cat, cat.darkened(0.35), Color("a9552f"))
	if m[3].get_surface_count() > 0:
		h["rinci"].append([m[3], t])
	match q[0]:
		"pom":
			var w: float = q[3]
			tk.lembar(t * Vector3(-w * 0.5, 0.034, 11.0), t * Vector3(w * 0.5, 0.034, 11.0), t * Vector3(w * 0.5, 0.034, -8.0), t * Vector3(-w * 0.5, 0.034, -8.0), [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [Vector2(Lapangan.SEMEN, 0), Vector2(Lapangan.SEMEN, 0), Vector2(Lapangan.SEMEN, 0), Vector2(Lapangan.SEMEN, 0)], Color("8f8a80"))
			h["tulisan"].append(["POM BENSIN 27", Transform3D(t.basis, t * Vector3(0, 5.42, 4.56)), 0.62, Color("ffffff"), Color(0, 0, 0, 0)])
			h["tulisan"].append(["27", Transform3D(t.basis, t * Vector3(-9.4, 4.5, 6.56)), 0.95, Color("12806f"), Color(0, 0, 0, 0)])
			for z in Tambahan.PADAT_POM:
				h["padat"].append([t * Transform3D(Basis.IDENTITY, z[0]), z[1]])
		"pos_ronda":
			h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)), Vector3(2.8, 2.8, 2.5)])
		_:
			h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), Vector3(2.6, 1.2, 2.2)])

## Lapangan semen desa: garis, dua gawang pipa, lampu di sudut, bendera plastik, dan papan namanya. +z menghadap jalan.
static func _lapangan_desa(tk: Tukang, t: Transform3D, desa: String, no: int, tingkat: int, h: Dictionary) -> void:
	var lama := tk.bahan
	var datar := func(x0: float, z0: float, x1: float, z1: float, y: float, w: Color) -> void:
		tk.segi(t * Vector3(x0, y, z0), t * Vector3(x0, y, z1), t * Vector3(x1, y, z1), t * Vector3(x1, y, z0), w)
	var cat: Color = [Color("4c7f63"), Color("9a5a41"), Color("4a6f91"), Color("6f7f4c"), Color("8a7a5a"), Color("5b6f7a")][no % 6]
	tk.bahan = Lapangan.SEMEN
	var y := 0.04 if tingkat > JAUH else 0.14
	datar.call(-14.0, -9.0, 14.0, 9.0, y, Color("a39c8e"))
	datar.call(-12.0, -7.0, 12.0, 7.0, y + 0.012, cat)
	datar.call(-1.2, 9.0, 1.2, 11.2, y, Color("a39c8e"))      # jalan masuk dari jalan desa
	if tingkat < SEDANG:
		tk.bahan = lama
		return
	var garis := Color("ece7da")
	var l := 0.045
	for q in [[-12.0, -7.0, 12.0, -7.0], [-12.0, 7.0, 12.0, 7.0], [-12.0, -7.0, -12.0, 7.0], [12.0, -7.0, 12.0, 7.0], [0.0, -7.0, 0.0, 7.0]]:
		datar.call(q[0] - l, q[1] - l, q[2] + l, q[3] + l, y + 0.02, garis)
	var busur := func(c: Vector2, jari: float, a0: float, a1: float, n: int) -> void:
		for i in n:
			var u := Vector2.from_angle(lerpf(a0, a1, float(i) / n))
			var v := Vector2.from_angle(lerpf(a0, a1, float(i + 1) / n))
			var p := [c + u * (jari - l), c + u * (jari + l), c + v * (jari + l), c + v * (jari - l)]
			tk.segi(t * Vector3(p[0].x, y + 0.02, p[0].y), t * Vector3(p[3].x, y + 0.02, p[3].y), t * Vector3(p[2].x, y + 0.02, p[2].y), t * Vector3(p[1].x, y + 0.02, p[1].y), garis)
	busur.call(Vector2.ZERO, 2.2, 0.0, TAU, 28)
	for s: float in [-1.0, 1.0]:
		busur.call(Vector2(s * 12.0, 0), 4.6, PI * 0.5 * (1.0 + (0.0 if s > 0.0 else 2.0)), PI * (1.5 if s > 0.0 else 2.5), 18)
		# gawang: tiang putih merah, rangka belakang, jaring dari benang
		var x := s * 12.0
		var b := s * 13.0
		for z: float in [-1.5, 1.5]:
			for i in 4:
				tk.tabung(t * Vector3(x, 0.5 * i, z), t * Vector3(x, 0.5 * (i + 1), z), 0.045, 0.045, Color("c8302c") if i % 2 == 1 else Color("f0ece2"), 8)
			tk.tabung(t * Vector3(x, 2.0, z), t * Vector3(b, 0.05, z), 0.022, 0.022, Color("9aa0a4"), 5)
			h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(x, 1.0, z)), Vector3(0.14, 2.0, 0.14)])
		for i in 6:
			tk.tabung(t * Vector3(x, 2.0, -1.5 + 0.5 * i), t * Vector3(x, 2.0, -1.0 + 0.5 * i), 0.045, 0.045, Color("c8302c") if i % 2 == 1 else Color("f0ece2"), 8)
		tk.tabung(t * Vector3(b, 0.05, -1.5), t * Vector3(b, 0.05, 1.5), 0.022, 0.022, Color("9aa0a4"), 5)
		if tingkat == DEKAT:
			for i in range(1, 12):
				var z := -1.5 + 0.25 * i
				tk.tabung(t * Vector3(x, 2.0, z), t * Vector3(b, 0.05, z), 0.006, 0.006, Color("d9d6cc"), 3)
			for i in range(1, 8):
				var u := i / 8.0
				tk.tabung(t * Vector3(lerpf(x, b, u), 2.0 - 1.95 * u, -1.5), t * Vector3(lerpf(x, b, u), 2.0 - 1.95 * u, 1.5), 0.006, 0.006, Color("d9d6cc"), 3)
	# lampu sorot di sudut, bendera plastik melintang di antaranya
	var tiang := []
	for x: float in [-13.4, 13.4]:
		for z: float in [-8.4, 8.4]:
			tk.tabung(t * Vector3(x, 0, z), t * Vector3(x, 5.6, z), 0.07, 0.05, Color("7d8488"), 7)
			tk.benda(Lapangan.BESI, Vector3(0.5, 0.32, 0.16), t * Vector3(x - signf(x) * 0.14, 5.5, z - signf(z) * 0.14), Color("e9e4cf"), t.basis * Basis(Vector3.UP, atan2(-x, -z)) * Basis(Vector3.RIGHT, 0.6))
			h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(x, 1.5, z)), Vector3(0.24, 3.0, 0.24)])
			tiang.append(Vector3(x, 5.0, z))
	var bendera := [Color("d43a32"), Color("f2efe6"), Color("2f74c0"), Color("f0c22e"), Color("3a9a58")]
	for q in [[0, 2], [1, 3]]:
		var a: Vector3 = tiang[q[0]]
		var c: Vector3 = tiang[q[1]]
		var titik: Array = tk.tali(t * a, t * c, 0.9, Color("ded9cc"), 0.008, 28)
		if tingkat == DEKAT and titik.size() > 3:
			for i in range(1, titik.size() - 1):
				var p: Vector3 = titik[i]
				var u: Vector3 = t.basis.x * 0.16
				tk.tiga(p - u, p + u, p + Vector3(0, -0.34, 0), bendera[(i + no) % 5])
				tk.tiga(p + u, p - u, p + Vector3(0, -0.34, 0), bendera[(i + no) % 5])
	# bangku cadangan dan papan nama di sisi jalan
	for x: float in [-6.0, 6.0]:
		tk.benda(Lapangan.KAYU, Vector3(2.4, 0.07, 0.36), t * Vector3(x, 0.46, -8.2), Color("9a7449"), t.basis)
		for s: float in [-1.0, 1.0]:
			tk.benda(Lapangan.SEMEN, Vector3(0.12, 0.44, 0.32), t * Vector3(x + s, 0.22, -8.2), Color("b8b0a0"), t.basis)
		h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(x, 0.24, -8.2)), Vector3(2.4, 0.48, 0.36)])
	for x: float in [5.2, 8.8]:
		tk.tabung(t * Vector3(x, 0, 8.6), t * Vector3(x, 2.5, 8.6), 0.045, 0.045, Color("7d8488"), 7)
	tk.benda(Lapangan.BESI, Vector3(3.9, 0.9, 0.06), t * Vector3(7.0, 2.1, 8.6), cat.darkened(0.45), t.basis)
	h["padat"].append([t * Transform3D(Basis.IDENTITY, Vector3(7.0, 1.2, 8.6)), Vector3(3.8, 2.4, 0.16)])
	h["tulisan"].append(["LAPANGAN " + desa.to_upper(), Transform3D(t.basis, t * Vector3(7.0, 2.1, 8.64)), 0.34 if desa.length() < 10 else 0.26, Color("fff6e0"), Color(0, 0, 0, 0)])
	tk.bahan = lama

func _pohon(b, daun, pelepah, k: Vector2i, r: Rect2, o: Vector3, tingkat: int, ruas: Array, rumah: Array, rng: RandomNumberGenerator) -> void:
	var sisi := 64.0 / 5.0
	var sudah := []
	for i in 25:
		var sudut := r.position + Vector2(i % 5, i / 5) * sisi
		var pekarangan: bool = d.lahan(sudut + Vector2(sisi, sisi) * 0.5) != 0
		for u in 4:
			var p := sudut + Vector2(rng.randf(), rng.randf()) * sisi
			var jenis := rng.randf()
			var besar := rng.randf_range(0.85, 1.35)
			var putar := rng.randf() * TAU
			if not pekarangan and rng.randf() > 0.025 or Daerah.GANG.grow(2.0).has_point(p) or _dekat_ruas(p, ruas, 1.5):
				continue
			var kena := false
			for q in rumah:
				var s: Vector3 = (q[1] as Basis).transposed() * Vector3(p.x - q[0].x, 0, p.y - q[0].y)
				if absf(s.x) < float(q[2]) + 1.3 and absf(s.z) < float(q[3]) + (3.4 if s.z > 0.0 else 1.3):
					kena = true
					break
			if kena:
				continue
			var n := int(jenis * 60.0) % 3 if jenis < 0.52 else (3 + int(jenis * 60.0) % 2 if jenis < 0.68 else 5 + int(jenis * 60.0) % 2)
			if jenis > 0.97:
				n = 7
			for q in sudah:
				if p.distance_to(q) < (3.4 if n < 3 or n == 7 else 2.0):
					kena = true
					break
			if kena or (tingkat == JAUH and n in [5, 6]):
				continue
			sudah.append(p)
			var c: Array = bentuk.pohon[n]
			var t := Transform3D(Basis(Vector3.UP, putar).scaled(Vector3.ONE * besar), Vector3(p.x, 0, p.y) - o)
			var dekat := tingkat == DEKAT
			b.tempel(c[0] if dekat else c[2], t)
			(pelepah if c[4] == 1 else daun).tempel(c[1] if dekat else c[3], t)

## Tiang listrik di sisi jalan yang agak lebar, kabelnya melendut dari tiang ke tiang.
func _tiang(tk: Tukang, nomor, r: Rect2, o: Vector3, tingkat: int, h: Dictionary) -> void:
	for i in nomor:
		var j: Dictionary = d.jalan[i]
		if int(j["kelas"]) > 2:
			continue
		var t: PackedVector2Array = j["titik"]
		var L: float = Daerah.panjang(t)
		var n := int(L / 38.0)
		if n < 1:
			continue
		var lalu = null
		for q in n + 1:
			var a := _di_garis(t, L * (q + 0.5) / (n + 1))
			var p: Vector2 = a[0] + a[1] * (float(j["lebar"]) * 0.5 + 0.8)
			var kini := Vector3(p.x, 0, p.y) - o
			if r.has_point(p):
				tk.tabung(kini, kini + Vector3(0, 7.4, 0), 0.13, 0.09, Color("8b8378"), 7 if tingkat == DEKAT else 4)
				tk.benda(Lapangan.BESI, Vector3(1.5, 0.09, 0.09), kini + Vector3(0, 7.0, 0), Color("6f7478"), Basis(Vector3.UP, atan2(-a[1].y, a[1].x)))
				if tingkat == DEKAT:
					h["padat"].append([Transform3D(Basis.IDENTITY, kini + Vector3(0, 1.5, 0)), Vector3(0.28, 3.0, 0.28)])
			if lalu != null and (r.has_point(p) or r.has_point(lalu[1])) and (not r.has_point(p) or r.has_point(p)):
				if r.has_point(lalu[1]):      # kabel digambar petak tempat tiang pertamanya
					for s in [-0.65, 0.0, 0.65]:
						tk.tali(lalu[0] + Vector3(lalu[2].x * s, 7.05, lalu[2].y * s), kini + Vector3(a[1].x * s, 7.05, a[1].y * s), 0.55, Color("26222f"), 0.014, 7 if tingkat == DEKAT else 3)
			lalu = [kini, p, a[1]]

## [titik, arah ke samping] di jarak tertentu sepanjang garis.
static func _di_garis(t: PackedVector2Array, jarak: float) -> Array:
	for i in t.size() - 1:
		var L := t[i].distance_to(t[i + 1])
		if jarak <= L or i == t.size() - 2:
			var u := (t[i + 1] - t[i]).normalized()
			return [t[i] + u * minf(jarak, L), Vector2(-u.y, u.x)]
		jarak -= L
	return [t[0], Vector2.RIGHT]

# ------------------------------------------------------------------ padi
## Petak sawah di titik itu, sama persis dengan hitungan di hamparan.gdshader: [jarak ke pematang, umur 0..1].
func sawah_di(p: Vector2) -> Vector2:
	var c := cos(PUTAR_SAWAH)
	var s := sin(PUTAR_SAWAH)
	var q := Vector2(p.x * c - p.y * s, p.x * s + p.y * c)
	var baris := floori(q.y / 26.0)
	var gx := q.x / 52.0 + acak[63 * 64 + (baris & 63)] / 255.0
	var kolom := floori(gx)
	var f := Vector2((gx - kolom) * 52.0, q.y - baris * 26.0)
	return Vector2(minf(minf(f.x, 52.0 - f.x), minf(f.y, 26.0 - f.y)), acak[(baris & 63) * 64 + (kolom & 63)] / 255.0)

func _rakit_padi(kk: Vector3i) -> Dictionary:
	var a := Vector2(kk.x, kk.y) * PADI
	var tengah := a + Vector2(PADI, PADI) * 0.5
	var h := {"dekat": null, "jauh": null, "liar": null}
	if Daerah.GANG.has_point(tengah) or not d.di_dalam(tengah):
		return h
	var r := Rect2(a, Vector2(PADI, PADI)).grow(6.0)
	var ruas := []
	var sudah := {}
	for q in [a, a + Vector2(PADI, 0), a + Vector2(0, PADI), a + Vector2(PADI, PADI)]:
		var s: Vector2i = d.sel_di(q)
		if sudah.has(s):
			continue
		sudah[s] = true
		var isi: Dictionary = d.isi(s)
		for it in [["jalan", d.jalan, 1.0], ["air", d.air, 2.6], ["rel", d.rel, 2.4]]:
			for i in isi[it[0]]:
				var t: PackedVector2Array = it[1][i]["titik"]
				for k in t.size() - 1:
					var g := _potong(t[k], t[k + 1], r)
					if not g.is_empty():
						ruas.append([g[0], g[1], float(it[1][i].get("lebar", 1.0)) * 0.5 + float(it[2]), it[0] == "jalan"])
	var rumah := []
	for s in sudah:
		for q in d.rumah(s):
			if (q[0] as Vector2).distance_to(tengah) < 24.0:
				rumah.append([q[0], Basis(Vector3.UP, q[3]), float(q[1]) * 0.5 + 0.15, float(q[2]) * 0.5 + 0.15])
	for q in tambahan.sekitar(r):
		rumah.append([q[1], Basis(Vector3.UP, q[2]), float(q[3]) * 0.5 + 0.5, float(q[4]) * 0.5 + (3.4 if q[0] == "pom" else 0.5)])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kk)
	var buf := PackedFloat32Array()
	var liar := PackedFloat32Array()
	var n := int(PADI / 0.68)
	for i in n * n:
		var p := a + Vector2(i % n + 0.5 + rng.randf_range(-0.2, 0.2), i / n + 0.5 + rng.randf_range(-0.2, 0.2)) * (PADI / n)
		var lahan: int = d.lahan(p)
		if lahan != 0:      # pekarangan: rumput liar bergerombol, tidak di mana-mana
			if rng.randf() < 0.55 and sin(p.x * 0.33 + 1.3) * sin(p.y * 0.41) + 0.35 * sin(p.x * 1.1 - p.y * 0.9) > 0.22 and not _dekat_ruas(p, ruas, -0.6) and not _di_rumah(p, rumah):
				_rumput(liar, p - tengah, rng)
			continue
		var s := sawah_di(p)
		if s.x < 0.6 or _dekat_ruas(p, ruas, 0.0):
			if rng.randf() < 0.5 and not _dekat_ruas(p, ruas, -0.95):
				_rumput(liar, p - tengah, rng)
			continue
		if _di_rumah(p, rumah):
			continue
		var tinggi := rng.randf_range(0.95, 1.25) * (0.5 if s.y < 0.24 else (0.9 if s.y < 0.45 else 1.2))
		var g := rng.randf() * TAU
		var c := cos(g) * tinggi
		var q := sin(g) * tinggi
		var w := Color(1.0, 1.0, 1.0).lerp(Color(1.18, 1.08, 0.86), smoothstep(0.30, 0.62, s.y))
		if s.y > 0.76:
			w = Color(2.1, 1.12, 0.62)
		var k := rng.randf_range(0.85, 1.1)
		buf.append_array(PackedFloat32Array([c, 0, q, p.x - tengah.x, 0, tinggi, 0, 0.01, -q, 0, c, p.y - tengah.y, w.r * k, w.g * k, w.b * k, 1.0]))
	# rumput di tepi jalan, supaya batas aspal dan tanahnya tidak seperti digunting
	for q in ruas:
		if not q[3]:
			continue
		var u: Vector2 = q[1] - q[0]
		var L := u.length()
		u /= maxf(L, 0.001)
		for i in int(L / 0.5):
			for sisi in [-1.0, 1.0]:
				if rng.randf() < 0.35:
					continue
				var p: Vector2 = q[0] + u * rng.randf() * L + Vector2(-u.y, u.x) * sisi * (float(q[2]) - 1.0 + rng.randf_range(0.12, 1.1))
				if Rect2(a, Vector2(PADI, PADI)).has_point(p) and not _dekat_ruas(p, ruas, -0.92) and not _di_rumah(p, rumah):
					_rumput(liar, p - tengah, rng)
	for it in [["dekat", _rumpun, buf], ["jauh", _lembar, buf], ["liar", _ilalang, liar]]:
		var isi: PackedFloat32Array = it[2]
		if isi.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = it[1]
		mm.instance_count = isi.size() / 16
		mm.buffer = isi
		h[it[0]] = mm
	return h

static func _rumput(buf: PackedFloat32Array, p: Vector2, rng: RandomNumberGenerator) -> void:
	var t := rng.randf_range(0.8, 1.7)
	var g := rng.randf() * TAU
	var c := cos(g) * t * 1.15
	var q := sin(g) * t * 1.15
	var w := Color(0.95, 1.0, 0.85).lerp(Color(1.35, 1.15, 0.8), rng.randf())
	buf.append_array(PackedFloat32Array([c, 0, q, p.x, 0, t, 0, 0.0, -q, 0, c, p.y, w.r, w.g, w.b, 1.0]))

static func _di_rumah(p: Vector2, rumah: Array) -> bool:
	for q in rumah:
		var s: Vector3 = (q[1] as Basis).transposed() * Vector3(p.x - q[0].x, 0, p.y - q[0].y)
		if absf(s.x) < float(q[2]) and absf(s.z) < float(q[3]) + (1.4 if s.z > 0.0 else 0.0):
			return true
	return false

func _pasang_padi(k: Vector2i, h: Dictionary) -> void:
	_padi[k] = []
	var dekat: float = [16.0, 22.0, 30.0][Settings.quality]
	for it in [["dekat", 0.0, dekat], ["jauh", dekat, JAUH_PADI], ["liar", 0.0, dekat + 4.0]]:
		if h[it[0]] == null:
			continue
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = h[it[0]]
		mi.material_override = bahan_padi
		mi.position = Vector3((k.x + 0.5) * PADI, 0, (k.y + 0.5) * PADI)
		mi.visibility_range_begin = it[1]
		mi.visibility_range_end = it[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_padi[k].append(mi)
