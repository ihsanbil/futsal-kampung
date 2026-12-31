extends RefCounted
## Kampung di luar gang pertama: jalan, rumah, tempat-tempat, kali, dan sawah, dibangun dari denah.gd.
##
## Supaya ringan di HP: rumah dibuat dari delapan bentuk. Badannya (tembok, atap, pintu, jendela) digabung per petak 32 meter,
## jadi satu petak satu kali gambar dan terlihat sampai jauh. Rinciannya (teralis, tirai, sandal, sangkar) hanya digambar dari dekat.

const Lapangan = preload("res://scripts/field.gd")
const Tukang = Lapangan.Tukang
const Kampung = preload("res://scripts/kampung.gd")
const Denah = preload("res://scripts/denah.gd")
const Barang = preload("res://scripts/barang.gd")
const AIR := preload("res://shaders/air.gdshader")
const PETAK := 32.0
const LEBAR := [7.0, 6.6, 7.2, 6.8, 7.1, 6.5, 7.2, 6.9]      # lebar delapan bentuk rumah
const JAUH_RINCI := 40.0
enum { PLESTER, SEMEN, GENTENG, KAYU, SENG, KAIN, TANAH, BESI }

var akar: Node3D
var dinding: Node3D
var bahan: ShaderMaterial
var _badan := {}                 # petak -> Tukang
var _rinci := {}
var _daun := {}
var _pelepah := {}
var _purwa := []                 # [badan, rinci] tiap bentuk rumah
var _r := RandomNumberGenerator.new()
var _brg = Barang.new()

static func bangun(parent: Node3D, dinding_: Node3D) -> Node3D:
	var d = new()
	d.akar = Node3D.new()
	d.akar.name = "Desa"
	parent.add_child(d.akar)
	d.dinding = dinding_
	d._semua()
	return d.akar

func _semua() -> void:
	_r.seed = 27
	bahan = bahan_bangunan()
	for j in Denah.jalan():
		if j[4] == "aspal":
			_aspal(j)
		elif j[4] != "ada":
			_ruas(j)
	_bentuk_rumah()
	_rumah_rumah()
	_tempat()
	_kali()
	_sawah()
	_tanaman()
	_perabot()
	_pagar_batas()
	_brg.akar = akar
	_brg.jadi()
	var jauh := 430.0 if Denah.luas() else 190.0
	for k in _badan:
		_jadi(_badan[k], jauh, true)
	for k in _rinci:
		_jadi(_rinci[k], JAUH_RINCI + 24.0, false)
	for it in [[_daun, Lapangan.G_DAUN], [_pelepah, Lapangan.G_PELEPAH]]:
		for k in it[0]:
			Lapangan._jadi_daun(akar, it[0][k], it[1])
			(akar.get_child(-1) as MeshInstance3D).visibility_range_end = jauh - 20.0

# ------------------------------------------------------------------ alat
static func _isi(d: Dictionary, x: float, z: float) -> Tukang:
	var k := Vector2i(floori(x / PETAK), floori(z / PETAK))
	if not d.has(k):
		d[k] = Tukang.new()
	return d[k]

func _b(x: float, z: float) -> Tukang:
	return _isi(_badan, x, z)

func _rc(x: float, z: float) -> Tukang:
	return _isi(_rinci, x, z)

func _jadi(tk: Tukang, jauh: float, membayang: bool) -> void:
	var mi := MeshInstance3D.new()
	tk.st.index()
	mi.mesh = tk.st.commit()
	mi.material_override = bahan
	mi.visibility_range_end = jauh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if membayang:
		Lapangan._membayang(mi)
	akar.add_child(mi)

static func hadapan(hadap: int) -> Basis:
	return Basis(Vector3.UP, [0.0, PI * 0.5, PI, -PI * 0.5][hadap])

static func _t(p: Vector2, hadap: int) -> Transform3D:
	return Transform3D(hadapan(hadap), Vector3(p.x, 0, p.y))

func _tempel(b: Tukang, r: Tukang, t: Transform3D) -> void:
	_b(t.origin.x, t.origin.z).st.append_from(b.st.commit(), 0, t)
	var isi := r.st.commit() if r != null else null
	if isi != null and isi.get_surface_count() > 0:
		_rc(t.origin.x, t.origin.z).st.append_from(isi, 0, t)

func _padat(uk: Vector3, pos: Vector3, putar := 0.0, bola := true) -> void:
	Kampung._padat(dinding, uk, pos, putar, bola)

func _label(t: String, tf: Transform3D, di: Vector3, tinggi: float, w: Color, tepi := Color(0, 0, 0, 0)) -> void:
	var l: Label3D = Lapangan.tulis(akar, t, tf * di, tinggi, w, tepi)
	l.basis = tf.basis
	l.visibility_range_end = 60.0

# ------------------------------------------------------------------ jalan
static func _di_jalan_lain(p: Vector2, sendiri: Array) -> bool:
	for j in Denah.jalan():
		if j != sendiri and p.distance_to(Geometry2D.get_closest_point_to_segment(p, j[1], j[2])) < float(j[3]) * 0.5 + 0.35:
			return true
	return false

func _ruas(j: Array) -> void:
	var a: Vector2 = j[1]
	var b: Vector2 = j[2]
	var u := (b - a).normalized()
	var L := a.distance_to(b)
	var lebar: float = j[3]
	var ns := absf(u.y) > 0.5
	var s := Vector2(-u.y, u.x)
	var y := -0.008 if ns else -0.012
	var bs := Basis(Vector3.UP, 0.0 if ns else PI * 0.5)      # panjangnya di sumbu z setempat
	if j[4] == "kayu":
		return
	var d := 0.0
	while d < L - 0.01:
		var p := minf(3.0, L - d)
		var c := a + u * (d + p * 0.5)
		var t := _b(c.x, c.y)
		if j[4] == "tanah":
			t.benda(TANAH, Vector3(lebar, 0.12, p), Vector3(c.x, -0.02, c.y), Color("8a6d4a").lerp(Color("9b7d56"), _r.randf()), bs, 0.8)
			d += p
			continue
		t.benda(SEMEN, Vector3(lebar, 0.05, p - 0.03), Vector3(c.x, y, c.y), Color("8f897f").lerp(Color("a59e92"), _r.randf()), bs, 1.0)
		for k in [-1.0, 1.0]:
			var g: Vector2 = c + s * k * (lebar * 0.5 + 0.16)
			if _di_jalan_lain(g, j):
				continue
			t.benda(SEMEN, Vector3(0.3, 0.02, p), Vector3(g.x, 0.0, g.y), Color("2e2c2a"), bs, 1.0)
			var q: Vector2 = c + s * k * (lebar * 0.5 + 0.35)
			t.benda(SEMEN, Vector3(0.09, 0.12, p), Vector3(q.x, 0.03, q.y), Color("938c81"), bs)
			if _r.randf() < 0.4:
				t.benda(SEMEN, Vector3(0.46, 0.07, 1.1), Vector3(g.x, 0.03, g.y), Color("a79f93"), bs)
		d += p

func _aspal(j: Array) -> void:
	var x: float = j[1].x
	var z: float = j[1].y
	while x < j[2].x:
		var l := minf(8.0, j[2].x - x)
		var c := x + l * 0.5
		var t := _b(c, z)
		t.benda(SEMEN, Vector3(l, 0.05, 9.0), Vector3(c, -0.010, z), Color("4b4a49").lerp(Color("565452"), _r.randf()), Basis.IDENTITY, 1.0)
		t.benda(SEMEN, Vector3(minf(3.6, l), 0.01, 0.14), Vector3(c, 0.014, z), Color("d9d4c6"), Basis.IDENTITY, 1.0)
		for s in [-1.0, 1.0]:
			t.benda(SEMEN, Vector3(l, 0.01, 0.1), Vector3(c, 0.014, z + s * 4.25), Color("c9c4b6"), Basis.IDENTITY, 1.0)
			for i in int(l):      # kanstin hitam putih, lalu trotoar
				t.benda(SEMEN, Vector3(0.98, 0.14, 0.16), Vector3(x + 0.5 + i, 0.02, z + s * 4.6), Color("e2ddd0") if i % 2 == 0 else Color("33312f"))
			for i in int(l / 2.0):
				t.benda(SEMEN, Vector3(1.97, 0.05, 1.9), Vector3(x + 1.0 + i * 2.0, 0.0, z + s * 5.65), Color("a08d7c").lerp(Color("8f7c6c"), _r.randf()), Basis.IDENTITY, 1.0)
		x += 8.0

# ------------------------------------------------------------------ rumah
static func bahan_bangunan() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Lapangan.BANGUNAN
	m.set_shader_parameter("warna_bahan", Lapangan.WARNA_BAHAN)
	m.set_shader_parameter("noda", Lapangan.WARNA_BAHAN)
	m.set_shader_parameter("rupa_bahan", Lapangan.RUPA_BAHAN)
	return m

## Papan nama keluarga di halaman: papan kayu beratap genting kecil di dua tiang, dengan pot bunga di kakinya. Muka ke +z.
static func papan_rumah(t: String) -> Node3D:
	var o := Node3D.new()
	var b := Tukang.new()
	var kayu := Color("7a5134")
	for s in [-1.0, 1.0]:
		b.benda(KAYU, Vector3(0.10, 1.75, 0.10), Vector3(s * 0.78, 0.875, 0), kayu)
	b.benda(KAYU, Vector3(1.72, 0.62, 0.05), Vector3(0, 1.28, 0.02), Color("5d3a22"), Basis.IDENTITY, 1.0)
	b.benda(KAYU, Vector3(1.60, 0.50, 0.03), Vector3(0, 1.28, 0.05), Color("a8764a"), Basis.IDENTITY, 1.0)
	for s in [-1.0, 1.0]:
		b.benda(GENTENG, Vector3(1.96, 0.05, 0.34), Vector3(0, 1.83, s * 0.13), Color("a4482e"), Basis(Vector3.RIGHT, s * 0.62), 1.0)
	for i in 5:
		var x := -0.62 + i * 0.31
		b.benda(SEMEN, Vector3(0.20, 0.18, 0.20), Vector3(x, 0.09, 0.22), Color("b3623c") if i % 2 == 0 else Color("e0d8c6"))
		for k in 4:
			var a := TAU * k / 4.0 + i
			b.benda(KAIN, Vector3(0.11, 0.13, 0.11), Vector3(x + cos(a) * 0.06, 0.26 + 0.05 * (k % 2), 0.22 + sin(a) * 0.06), Color("4d7a34"), Basis(Vector3.UP, a))
		b.benda(KAIN, Vector3(0.09, 0.08, 0.09), Vector3(x, 0.38, 0.22), [Color("e4574c"), Color("f2b632"), Color("e88fb0")][i % 3], Basis(Vector3.UP, 0.7))
	var mi := MeshInstance3D.new()
	mi.mesh = b.st.commit()
	mi.material_override = bahan_bangunan()
	mi.visibility_range_end = 90.0
	o.add_child(mi)
	var l: Label3D = Lapangan.tulis(o, t, Vector3(0, 1.28, 0.075), 0.2, Color("fff4dc"))
	l.pixel_size *= minf(1.0, 11.0 / maxf(1.0, t.length()))
	l.visibility_range_end = 40.0
	return o

func _bentuk_rumah() -> void:
	for i in 8:
		var b := Tukang.new()
		var r := Tukang.new()
		var w: float = LEBAR[i]
		var h: float = [3.0, 3.25, 3.1, 3.4, 3.0, 3.2, 3.35, 3.1][i]
		Kampung._rumah(b, Vector3.ZERO, w, h, Denah.DALAM_RUMAH, 1.0, [1, 4, 0, 3, 5, 2, 4, 0][i], Kampung.GENTENG[(i * 3) % 4], Kampung.KUSEN[(i + 1) % 4], null, r)
		b.benda(SEMEN, Vector3(w * 0.94, 0.1, 1.35), Vector3(0, 0, Denah.DALAM_RUMAH * 0.5 + 0.65), Color("a39c90"))
		_purwa.append([b.st.commit(), _indeks(r)])

static func _indeks(tk: Tukang) -> ArrayMesh:
	tk.st.index()
	return tk.st.commit()

func _rumah_rumah() -> void:
	var lalu = null
	for h in Denah.rumah():
		var p: Vector2 = h[0]
		var t := _t(p, h[1])
		_b(p.x, p.y).st.append_from(_purwa[h[2]][0], 0, t)
		if absf(p.x) < 118.0:
			var mi := MeshInstance3D.new()
			mi.mesh = _purwa[h[2]][1]
			mi.material_override = bahan
			mi.transform = t
			mi.visibility_range_end = JAUH_RINCI
			mi.visibility_range_end_margin = 3.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			akar.add_child(mi)
		# pagar tembok di sela dua rumah sederet
		if lalu != null and lalu[1] == h[1] and p.distance_to(lalu[0]) < 10.5:
			var c := _t((p + lalu[0]) * 0.5, h[1])
			var tb := _b(p.x, p.y)
			var lb: float = p.distance_to(lalu[0]) - 6.6
			tb.kotak(Vector3(lb, 1.5, 0.14), c * Vector3(0, 0.75, 2.5), Color("c2b8a2"), c.basis)
			tb.benda(SEMEN, Vector3(lb + 0.04, 0.08, 0.22), c * Vector3(0, 1.53, 2.5), Color("8d877b"), c.basis)
		lalu = h
	for d in Denah.DERET:
		var x: bool = d[0] == "x"
		var dari: float = d[1]
		var ke: float = d[2]
		if Denah.luas():
			var g := Denah.Daerah.GANG
			dari = maxf(dari, g.position.x if x else g.position.y)
			ke = minf(ke, g.end.x if x else g.end.y)
			if ke - dari < 6.0:
				continue
		var L := ke - dari
		var m := (dari + ke) * 0.5
		_padat(Vector3(L, 3.2, 5.4) if x else Vector3(5.4, 3.2, L), Vector3(m, 1.6, d[3]) if x else Vector3(d[3], 1.6, m))

# ------------------------------------------------------------------ tempat
func _tempat() -> void:
	for t in Denah.TEMPAT:
		var tf := _t(t[4], t[6])
		_brg.tempat(t[0], tf)
		var b := Tukang.new()
		var r := Tukang.new()
		match t[0]:
			"warung":
				_warung(b, r, tf)
			"pos":
				_pos(b, tf, "POS RONDA RT 27")
			"bengkel":
				_toko(b, r, Color("2f6f8c"), Color("f2c230"))
				_isi_bengkel(r)
				_label("BENGKEL SEPEDA JAYA", tf, Vector3(0, 3.18, 3.02), 0.42, Color("16202b"))
			"toko":
				_toko(b, r, Color("a5262c"), Color("f4f1ea"))
				_isi_toko(r)
				_label("BINTANG OLAHRAGA", tf, Vector3(0, 3.18, 3.02), 0.46, Color("a5262c"))
			"dealer":
				_dealer(b, r)
				_label("MELATI MOTOR", tf, Vector3(-1.6, 4.02, 3.62), 0.66, Color("fdfaf4"))
			"pasar":
				_pasar(b, r)
				_label("PASAR MELATI", tf, Vector3(0, 4.02, 4.5), 0.62, Color("fff4dc"))
			"sekolah":
				_sekolah(b, r, tf)
			"balai":
				_balai(b, r)
				_label("BALAI WARGA RW 05", tf, Vector3(0, 3.02, 4.36), 0.36, Color("fff4dc"))
			"musholla":
				_musholla(b, r)
				_label("MUSHOLLA AL-IKHLAS", tf, Vector3(0, 2.92, 4.62), 0.26, Color("f7f3e6"))
			"halte":
				_halte(b, tf)
			"kebun":
				_kebun()
				continue
			"saung":
				_pos(b, tf, "")
			_:
				continue
		_tempel(b, r, tf)

func _kotak_padat(tf: Transform3D, uk: Vector3, di: Vector3) -> void:
	_padat(uk if absf(tf.basis.z.z) > 0.5 else Vector3(uk.z, uk.y, uk.x), tf * di)

## Ruko satu lantai: rolling door terbuka, isinya kelihatan, papan nama di atasnya.
static func _toko(b: Tukang, _r2: Tukang, cat: Color, papan: Color) -> void:
	var w := 7.6
	var d := 5.4
	var f := d * 0.5
	for s in [-1.0, 1.0]:
		b.kotak(Vector3(0.24, 3.4, d), Vector3(s * (w * 0.5 - 0.12), 1.7, 0), Color("e9e2d2"), Basis.IDENTITY, 0.9)
		b.kotak(Vector3(0.5, 3.4, 0.3), Vector3(s * (w * 0.5 - 0.25), 1.7, f - 0.1), cat, Basis.IDENTITY, 0.9)
	b.kotak(Vector3(w, 3.4, 0.2), Vector3(0, 1.7, -f + 0.1), Color("ded6c4"), Basis.IDENTITY, 0.9)
	b.kotak(Vector3(w - 0.4, 0.02, d - 0.2), Vector3(0, 0.06, 0), Color("b9b0a0"), Basis.IDENTITY, 1.0)
	b.kotak(Vector3(w, 0.9, d), Vector3(0, 3.1, 0), cat, Basis.IDENTITY, 0.95)
	b.kotak(Vector3(w - 0.5, 0.05, d - 0.3), Vector3(0, 2.63, 0), Color("8f8778"), Basis.IDENTITY, 1.0)
	b.kotak(Vector3(w * 0.94, 0.72, 0.1), Vector3(0, 3.18, f + 0.24), papan, Basis.IDENTITY, 0.96)
	b.benda(BESI, Vector3(w - 1.0, 0.34, 0.28), Vector3(0, 2.52, f - 0.12), Color("9aa0a3"))      # gulungan rolling door
	b.kotak(Vector3(w + 0.1, 0.14, d + 0.1), Vector3(0, 3.6, 0), Color("cfc7b6"), Basis.IDENTITY, 0.9)
	b.kotak(Vector3(w * 0.96, 0.1, 1.5), Vector3(0, 0.0, f + 0.75), Color("a39c90"), Basis.IDENTITY, 0.9)
	b.benda(SENG, Vector3(w, 0.05, 1.3), Vector3(0, 2.72, f + 0.62), cat.darkened(0.15), Basis(Vector3.RIGHT, 0.2))

static func _isi_toko(r: Tukang) -> void:
	# rak sepatu di belakang, jersey digantung, etalase kaca, bola dalam jaring
	for y in 4:
		r.benda(KAYU, Vector3(6.2, 0.05, 0.4), Vector3(0, 0.6 + y * 0.48, -2.3), Color("d9cbb0"))
		for i in 13:
			var w: Color = [Color("e8e4da"), Color("1c1d22"), Color("c22a2e"), Color("2f6fb8"), Color("e2b22c")][(i * 3 + y) % 5]
			r.kotak(Vector3(0.11, 0.09, 0.27), Vector3(-2.88 + i * 0.48, 0.68 + y * 0.48, -2.24), w)
			r.kotak(Vector3(0.10, 0.09, 0.12), Vector3(-2.88 + i * 0.48, 0.76 + y * 0.48, -2.31), w.darkened(0.1))
	for s in [-1.0, 1.0]:
		for i in 6:
			var w2: Color = [Color("c22a2e"), Color("f0ede4"), Color("1f7a4d"), Color("2f62a8"), Color("16181d"), Color("e0a02c")][(i + (3 if s > 0.0 else 0)) % 6]
			var p := Vector3(s * 3.3, 1.9, -1.4 + i * 0.52)
			r.bahan = KAIN
			r.kotak(Vector3(0.05, 0.62, 0.40), p, w2, Basis.IDENTITY, 0.9)
			r.kotak(Vector3(0.05, 0.2, 0.62), p + Vector3(0, 0.2, 0), w2, Basis.IDENTITY, 0.95)
			r.bahan = PLESTER
	r.kotak(Vector3(3.4, 0.9, 0.7), Vector3(-1.2, 0.5, 1.5), Color("dfd7c6"))
	r.benda(BESI, Vector3(3.42, 0.06, 0.74), Vector3(-1.2, 0.98, 1.5), Color("7f8a90"))
	for i in 5:
		r.bola(Vector3(1.6 + (i % 3) * 0.26, 0.19 + 0.2 * (i / 3), 2.0 + 0.1 * (i % 2)), Vector3.ONE * 0.12, Color("f4f2ea") if i % 2 == 0 else Color("e8a020"), 9, 7)

## Ruang pamer motor: lantai keramik mengilap, depannya terbuka lebar, papan nama merah menyala di atasnya.
static func _dealer(b: Tukang, r: Tukang) -> void:
	var w := 13.8
	var d := 6.4
	var f := d * 0.5
	var putih := Color("f3f1ea")
	var merah := Color("b81f28")
	var gelap := Color("1d2026")
	b.rapi = 1.0
	r.rapi = 1.0
	b.kotak(Vector3(w, 0.10, d + 1.6), Vector3(0, 0.0, 0.8), Color("d9d7d0"), Basis.IDENTITY, 0.98)
	for i in 9:      # garis keramik
		b.kotak(Vector3(0.02, 0.012, d + 1.5), Vector3(-w * 0.5 + (i + 1) * w / 10.0, 0.052, 0.8), Color("b7b4ab"), Basis.IDENTITY, 1.0)
	for i in 5:
		b.kotak(Vector3(w - 0.1, 0.012, 0.02), Vector3(0, 0.052, -f + 1.0 + i * 1.4), Color("b7b4ab"), Basis.IDENTITY, 1.0)
	b.kotak(Vector3(w, 4.4, 0.2), Vector3(0, 2.2, -f + 0.1), putih, Basis.IDENTITY, 0.9)
	for s in [-1.0, 1.0]:
		b.kotak(Vector3(0.24, 4.4, d), Vector3(s * (w * 0.5 - 0.12), 2.2, 0), putih, Basis.IDENTITY, 0.9)
		b.kotak(Vector3(0.6, 3.5, 0.34), Vector3(s * (w * 0.5 - 0.3), 1.75, f - 0.1), gelap, Basis.IDENTITY, 0.9)
	for s in [-1.0, 1.0]:
		b.benda(BESI, Vector3(0.14, 3.4, 0.14), Vector3(s * 2.35, 1.7, f - 0.16), Color("aeb3b6"))
	b.kotak(Vector3(w - 0.4, 0.06, d - 0.2), Vector3(0, 3.42, 0), Color("e6e4dc"), Basis.IDENTITY, 0.95)
	for i in 4:      # lampu plafon
		b.kotak(Vector3(2.2, 0.04, 0.16), Vector3(-5.1 + i * 3.4, 3.37, 0.4), Color("fffdf4"), Basis.IDENTITY, 1.0)
	b.kotak(Vector3(w + 0.16, 1.24, d + 0.5), Vector3(0, 4.04, 0.12), merah, Basis.IDENTITY, 0.92)
	b.kotak(Vector3(w + 0.2, 0.10, d + 0.56), Vector3(0, 3.40, 0.13), Color("fdfaf4"), Basis.IDENTITY, 1.0)
	b.kotak(Vector3(w + 0.2, 0.07, d + 0.56), Vector3(0, 4.69, 0.13), gelap, Basis.IDENTITY, 0.95)
	# dinding belakang: garis merah, poster, dan rak helm
	r.kotak(Vector3(w - 0.6, 0.34, 0.04), Vector3(0, 1.0, -f + 0.22), merah, Basis.IDENTITY, 1.0)
	for i in 3:
		r.kotak(Vector3(1.5, 0.95, 0.04), Vector3(-5.2 + i * 1.95, 2.15, -f + 0.22), [Color("23395c"), Color("2b2d33"), Color("7a1f24")][i], Basis.IDENTITY, 0.85)
		r.kotak(Vector3(0.9, 0.10, 0.05), Vector3(-5.4 + i * 1.95, 1.86, -f + 0.23), Color("f2c230"), Basis.IDENTITY, 1.0)
	for y in 2:
		r.benda(BESI, Vector3(3.4, 0.04, 0.42), Vector3(4.5, 1.55 + y * 0.58, -f + 0.40), Color("9aa0a3"))
		for i in 7:
			var h: Color = [Color("1c1d22"), Color("c22a2e"), Color("f0ede4"), Color("2f62a8")][(i * 3 + y) % 4]
			r.bola(Vector3(3.05 + i * 0.48, 1.72 + y * 0.58, -f + 0.42), Vector3(0.135, 0.14, 0.155), h, 12, 9)
			r.kotak(Vector3(0.19, 0.09, 0.05), Vector3(3.05 + i * 0.48, 1.72 + y * 0.58, -f + 0.56), Color("0d0e11"), Basis.IDENTITY, 0.9)
	# meja penjual
	r.kotak(Vector3(1.9, 0.94, 0.62), Vector3(4.9, 0.52, -0.9), putih)
	r.benda(KAYU, Vector3(2.02, 0.06, 0.74), Vector3(4.9, 1.02, -0.9), Color("8a5f3c"))
	r.kotak(Vector3(1.92, 0.16, 0.64), Vector3(4.9, 0.62, -0.89), merah)
	r.kotak(Vector3(0.44, 0.30, 0.03), Vector3(5.2, 1.24, -1.0), gelap, Basis(Vector3.UP, 0.2))
	# keset motor yang dipajang
	for i in 3:
		r.benda(KAIN, Vector3(2.3, 0.015, 1.1), Vector3(-4.9 + i * 2.9, 0.062, 1.0), Color("2a2c31"), Basis(Vector3.UP, PAJANG[i]))
	b.rapi = 0.0
	r.rapi = 0.0

## Arah tiap motor yang dipajang di Melati Motor; motornya sendiri dipasang ramai.gd.
const PAJANG := [0.55, 0.55, 0.55]

static func _isi_bengkel(r: Tukang) -> void:
	for i in 7:      # ban dan pelek digantung di dinding
		var c := Vector3(-2.7 + i * 0.9, 2.0, -2.5)
		_cincin(r, c, 0.31, 0.03, Color("1d1d20"))
		if i % 2 == 0:
			_cincin(r, c, 0.26, 0.012, Color("b9bdc0"))
	r.benda(KAYU, Vector3(2.6, 0.08, 0.8), Vector3(1.9, 0.86, -1.6), Color("8a5f3c"))
	for s in [-1.0, 1.0]:
		r.benda(KAYU, Vector3(0.09, 0.84, 0.7), Vector3(1.9 + s * 1.15, 0.42, -1.6), Color("6c4629"))
	for i in 6:
		r.kotak(Vector3(0.22, 0.16, 0.18), Vector3(1.0 + i * 0.34, 0.98, -1.7), [Color("c22a2e"), Color("33506b"), Color("d9a02c")][i % 3])
	r.tabung(Vector3(-3.0, 0.05, 1.2), Vector3(-3.0, 0.75, 1.2), 0.17, 0.17, Color("c9502c"), 12)      # kompresor
	r.tali(Vector3(-3.0, 0.7, 1.2), Vector3(-1.4, 0.12, 2.6), 0.2, Color("1c1c1e"), 0.014, 10)

static func _cincin(tk: Tukang, c: Vector3, jari: float, tebal: float, w: Color, sumbu := Basis.IDENTITY, n := 16) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		tk.tabung(c + sumbu * Vector3(cos(a0), sin(a0), 0) * jari, c + sumbu * Vector3(cos(a1), sin(a1), 0) * jari, tebal, tebal, w, 5)

## Sepeda kampung berdiri diam; x = depan. Yang dinaiki ada di sepeda.gd dan memakai rangka yang sama.
static func _sepeda_diam(tk: Tukang, t: Transform3D, w: Color) -> void:
	rangka_sepeda(tk, t, w)
	for x in [-0.52, 0.54]:
		roda_sepeda(tk, t * Transform3D(Basis.IDENTITY, Vector3(x, 0.33, 0)))

static func roda_sepeda(tk: Tukang, t: Transform3D) -> void:
	tk.bahan = BESI
	_cincin(tk, t.origin, 0.315, 0.021, Color("1b1b1e"), t.basis, 22)
	_cincin(tk, t.origin, 0.285, 0.010, Color("c3c7ca"), t.basis, 18)
	tk.tabung(t * Vector3(0, 0, -0.045), t * Vector3(0, 0, 0.045), 0.026, 0.026, Color("8f9498"), 8)
	for i in 14:
		var a := TAU * i / 14.0
		tk.tabung(t * Vector3(0, 0, 0.03 if i % 2 == 0 else -0.03), t * (Vector3(cos(a), sin(a), 0) * 0.285), 0.0022, 0.0022, Color("c9cdd0"), 3)
	tk.bahan = PLESTER

## Kemudi (garpu, setang, slebor depan) boleh dipisah supaya bisa berbelok.
static func rangka_sepeda(tk: Tukang, t: Transform3D, w: Color, depan: Tukang = null) -> void:
	var kd := tk if depan == null else depan
	tk.bahan = BESI
	kd.bahan = BESI
	var p := func(x: float, y: float, z := 0.0) -> Vector3: return t * Vector3(x, y, z)
	var gir: Vector3 = p.call(-0.08, 0.29)
	var jok: Vector3 = p.call(-0.24, 0.74)
	var kemudi: Vector3 = p.call(0.33, 0.80)
	tk.tabung(gir, jok, 0.019, 0.019, w, 9)
	tk.tabung(jok, kemudi, 0.018, 0.018, w, 9)
	tk.tabung(gir, p.call(0.36, 0.72), 0.022, 0.022, w, 9)
	kd.tabung(p.call(0.375, 0.67), p.call(0.31, 0.88), 0.022, 0.022, w.darkened(0.15), 9)
	for z in [-0.055, 0.055]:
		tk.tabung(gir + t.basis * Vector3(0, 0, z * 0.4), p.call(-0.52, 0.33, z), 0.011, 0.010, w, 7)
		tk.tabung(jok + t.basis * Vector3(0, -0.02, z * 0.4), p.call(-0.52, 0.33, z), 0.010, 0.010, w, 7)
		kd.tabung(p.call(0.385, 0.66, z), p.call(0.54, 0.33, z), 0.014, 0.011, Color("c3c7ca"), 7)
	kd.benda(BESI, Vector3(0.05, 0.03, 0.15), p.call(0.38, 0.665), Color("c3c7ca"), t.basis)
	tk.tabung(jok, p.call(-0.27, 0.86), 0.013, 0.013, Color("c3c7ca"), 8)
	tk.benda(KAIN, Vector3(0.25, 0.055, 0.15), p.call(-0.28, 0.885), Color("1c1c1f"), t.basis)
	tk.benda(KAIN, Vector3(0.12, 0.05, 0.07), p.call(-0.12, 0.89), Color("1c1c1f"), t.basis)
	kd.tabung(p.call(0.31, 0.88), p.call(0.30, 1.0), 0.013, 0.013, Color("c3c7ca"), 8)
	kd.tabung(p.call(0.30, 1.0, -0.12), p.call(0.30, 1.0, 0.12), 0.013, 0.013, Color("c3c7ca"), 8)
	for z in [-1.0, 1.0]:
		kd.tabung(p.call(0.30, 1.0, z * 0.12), p.call(0.20, 1.03, z * 0.27), 0.012, 0.012, Color("c3c7ca"), 8)
		kd.tabung(p.call(0.20, 1.03, z * 0.25), p.call(0.10, 1.03, z * 0.29), 0.018, 0.018, Color("222226"), 8)
	# slebor, boncengan, dan rantai
	for it in [[-0.52, 0.45, 2.6], [0.54, 0.75, 2.3]]:
		for i in 7:
			var a0: float = lerpf(it[1], it[2], i / 7.0)
			var a1: float = lerpf(it[1], it[2], (i + 1) / 7.0)
			for z in [-0.028, 0.0]:
				(tk if it[0] < 0.0 else kd).segi(p.call(it[0] + cos(a0) * 0.355, 0.33 + sin(a0) * 0.355, z), p.call(it[0] + cos(a0) * 0.355, 0.33 + sin(a0) * 0.355, z + 0.028),
					p.call(it[0] + cos(a1) * 0.355, 0.33 + sin(a1) * 0.355, z + 0.028), p.call(it[0] + cos(a1) * 0.355, 0.33 + sin(a1) * 0.355, z), w.darkened(0.2))
	for z in [-0.06, 0.0, 0.06]:
		tk.tabung(p.call(-0.36, 0.71, z), p.call(-0.74, 0.71, z), 0.006, 0.006, Color("55585c"), 5)
	for z in [-0.06, 0.06]:
		tk.tabung(p.call(-0.70, 0.71, z), p.call(-0.52, 0.34, z), 0.006, 0.006, Color("55585c"), 5)
	for y in [-0.045, 0.045]:
		tk.tabung(gir + t.basis * Vector3(0, y * 1.6, 0.05), p.call(-0.52, 0.33 + y * 0.6, 0.05), 0.005, 0.005, Color("6a5a48"), 4)
	tk.bahan = PLESTER
	kd.bahan = PLESTER

func _warung(b: Tukang, r: Tukang, tf: Transform3D) -> void:
	Lapangan._warung(b, r, -1.2, 0.2)
	b.kotak(Vector3(7.4, 0.08, 5.2), Vector3(0, 0.0, 0.6), Color("a39c90"), Basis.IDENTITY, 0.9)
	# terpal samping dengan meja dan bangku panjang
	b.bahan = KAIN
	for i in 6:
		var x0 := 1.4 + i * 0.42
		var w := Color("2f62a8") if i % 2 == 0 else Color("f1ece0")
		b.segi(Vector3(x0, 2.05, 3.0), Vector3(x0 + 0.42, 2.05, 3.0), Vector3(x0 + 0.42, 2.7, -1.2), Vector3(x0, 2.7, -1.2), w)
	b.bahan = PLESTER
	for x in [1.45, 3.88]:
		b.benda(KAYU, Vector3(0.07, 2.05, 0.07), Vector3(x, 1.02, 2.95), Color("8a7355"))
	b.kotak(Vector3(2.6, 2.6, 0.14), Vector3(2.65, 1.3, -1.25), Color("d9c9a4"), Basis.IDENTITY, 0.9)
	r.benda(KAYU, Vector3(1.9, 0.06, 0.7), Vector3(2.65, 0.74, 0.9), Color("a9713f"))
	for x in [-0.8, 0.8]:
		r.benda(KAYU, Vector3(0.07, 0.72, 0.6), Vector3(2.65 + x, 0.36, 0.9), Color("7c4f2b"))
	for z in [0.25, 1.55]:
		r.benda(KAYU, Vector3(1.9, 0.05, 0.26), Vector3(2.65, 0.44, z), Color("99663a"))
		for x in [-0.8, 0.8]:
			r.benda(KAYU, Vector3(0.06, 0.42, 0.22), Vector3(2.65 + x, 0.21, z), Color("7c4f2b"))
	for i in 4:      # gelas dan toples
		r.tabung(Vector3(2.0 + i * 0.4, 0.77, 0.86 + 0.12 * (i % 2)), Vector3(2.0 + i * 0.4, 0.90, 0.86 + 0.12 * (i % 2)), 0.036, 0.042, [Color("c98a3c"), Color("d8b06a")][i % 2], 9)
	b.kotak(Vector3(3.4, 0.62, 0.08), Vector3(-1.2, 3.02, 1.35), Color("1f7a4d"), Basis.IDENTITY, 0.95)
	_label("WARUNG MAK YATI", tf, Vector3(-1.2, 3.02, 1.41), 0.27, Color("fff4dc"))

func _pos(b: Tukang, tf: Transform3D, nama: String) -> void:
	Lapangan._pos_ronda(akar, b, b, Vector3.ZERO)
	var l := akar.get_child(-1)      # tulisannya dibuat di tempat yang salah oleh pos di lapangan; dipindah ke sini
	if nama == "":
		l.queue_free()
	else:
		(l as Label3D).text = nama
		(l as Label3D).pixel_size *= 0.62
		(l as Label3D).transform = tf * Transform3D(Basis.IDENTITY, Vector3(0, 2.52, 1.82))
	_kotak_padat(tf, Vector3(3.6, 1.6, 3.6), Vector3(0, 0.8, 0))

func _pasar(b: Tukang, r: Tukang) -> void:
	b.kotak(Vector3(24.0, 0.07, 9.2), Vector3(0, 0.0, 0.4), Color("9a948a"), Basis.IDENTITY, 1.0)
	for x in [-11.6, -5.8, 0.0, 5.8, 11.6]:
		for z in [-3.4, 4.3]:
			b.benda(BESI, Vector3(0.14, 3.4, 0.14), Vector3(x, 1.7, z), Color("2f6b4a"))
	b.benda(SENG, Vector3(24.4, 0.06, 5.2), Vector3(0, 3.72, -1.6), Color("9a6a52"), Basis(Vector3.RIGHT, -0.16))
	b.benda(SENG, Vector3(24.4, 0.06, 4.4), Vector3(0, 3.76, 2.9), Color("8f6049"), Basis(Vector3.RIGHT, 0.2))
	b.kotak(Vector3(8.4, 0.86, 0.1), Vector3(0, 4.02, 4.42), Color("1f7a4d"), Basis.IDENTITY, 0.95)
	b.kotak(Vector3(24.0, 2.4, 0.16), Vector3(0, 1.2, -3.6), Color("d9c9a4"), Basis.IDENTITY, 0.85)
	for i in 8:
		var x := -10.4 + i * 2.97
		var z := 1.9 if i % 2 == 0 else -1.6
		b.benda(KAYU, Vector3(2.2, 0.08, 1.2), Vector3(x, 0.72, z), Color("a9713f"), Basis(Vector3.RIGHT, 0.14))
		for s in [-1.0, 1.0]:
			b.benda(KAYU, Vector3(0.08, 0.72, 1.0), Vector3(x + s * 1.0, 0.36, z), Color("7c4f2b"))
		b.bahan = KAIN      # payung terpal berwarna
		b.segi(Vector3(x - 1.4, 2.0, z + 1.1), Vector3(x + 1.4, 2.0, z + 1.1), Vector3(x + 1.4, 2.6, z - 0.9), Vector3(x - 1.4, 2.6, z - 0.9), [Color("2f62a8"), Color("e0a02c"), Color("c23a34"), Color("2c8a78")][i % 4])
		b.bahan = PLESTER
	for i in 5:      # karung
		r.bola(Vector3(-11.0 + i * 5.3, 0.3, -2.9), Vector3(0.34, 0.36, 0.3), Color("cdb98d"), 10, 7)

func _sekolah(b: Tukang, r: Tukang, tf: Transform3D) -> void:
	var w := 24.0
	var d := 6.6
	var f := d * 0.5
	var krem := Color("f0e4c2")
	var hijau := Color("2f7a55")
	b.kotak(Vector3(w, 3.4, d), Vector3(0, 1.7, 0), krem, Basis.IDENTITY, 0.92)
	b.kotak(Vector3(w + 0.04, 1.0, d + 0.04), Vector3(0, 0.5, 0), hijau, Basis.IDENTITY, 0.85)
	b.atap(Vector3(0, 3.35, 0.5), w + 1.2, d + 3.0, 2.2, Color("9c4a2a"))
	b.kotak(Vector3(w, 0.16, 2.0), Vector3(0, 0.02, f + 1.0), Color("b5aa97"), Basis.IDENTITY, 0.9)
	for i in 9:
		b.kotak(Vector3(0.2, 3.1, 0.2), Vector3(-w * 0.5 + 0.2 + i * (w - 0.4) / 8.0, 1.55, f + 1.8), Color("efe8d8"), Basis.IDENTITY, 0.9)
	for k in 3:
		var x := -8.0 + k * 8.0
		b.benda(KAYU, Vector3(1.1, 2.2, 0.08), Vector3(x - 2.6, 1.1, f + 0.03), Color("7a4a28"))
		r.benda(KAYU, Vector3(0.7, 0.24, 0.03), Vector3(x - 2.6, 2.42, f + 0.05), Color("f4f1ea"))
		for i in 3:
			var u := x - 0.7 + i * 1.45
			b.benda(BESI, Vector3(1.2, 1.1, 0.05), Vector3(u, 1.75, f + 0.02), Color("27343c"), Basis.IDENTITY, 0.7)
			b.benda(KAYU, Vector3(1.32, 0.08, 0.1), Vector3(u, 2.34, f + 0.04), Color("f4f1ea"))
			b.benda(KAYU, Vector3(1.32, 0.08, 0.1), Vector3(u, 1.16, f + 0.04), Color("f4f1ea"))
			for q in 5:
				r.benda(KAYU, Vector3(0.04, 1.1, 0.07), Vector3(u - 0.56 + q * 0.28, 1.75, f + 0.05), Color("f4f1ea"))
		_label("KELAS %s" % ["IV", "V", "VI"][k], tf, Vector3(x - 2.6, 2.42, f + 0.075), 0.15, Color("20352b"))
	# halaman semen dengan lapangan kecil dan tiang bendera
	var h := tf.origin + Vector3(0, 0, 12.6)
	var t := _b(h.x, h.z)
	for i in 5:
		for k in 3:
			t.benda(SEMEN, Vector3(5.16, 0.05, 5.3), Vector3(h.x - 10.4 + i * 5.2, -0.006, h.z - 5.35 + k * 5.35), Color("9d978c").lerp(Color("aca598"), _r.randf()), Basis.IDENTITY, 1.0)
	for it in [[Vector2(20, 0.09), Vector2(0, -6)], [Vector2(20, 0.09), Vector2(0, 6)], [Vector2(0.09, 12), Vector2(-10, 0)], [Vector2(0.09, 12), Vector2(10, 0)], [Vector2(0.09, 12), Vector2(0, 0)]]:
		t.benda(SEMEN, Vector3(it[0].x, 0.01, it[0].y), Vector3(h.x + it[1].x, 0.02, h.z + it[1].y), Color("e9e2cf"), Basis.IDENTITY, 1.0)
	for s in [-1.0, 1.0]:
		var g := Vector3(h.x + s * 10.0, 0, h.z)
		for z in [-1.5, 1.5]:
			t.tabung(g + Vector3(0, 0, z), g + Vector3(0, 2.0, z), 0.045, 0.045, Color("e9e5da"), 8)
			t.tabung(g + Vector3(0, 2.0, z), g + Vector3(s * 0.9, 0.02, z), 0.03, 0.03, Color("e9e5da"), 6)
			_padat(Vector3(0.14, 2.0, 0.14), g + Vector3(0, 1.0, z))
		t.tabung(g + Vector3(0, 2.0, -1.5), g + Vector3(0, 2.0, 1.5), 0.045, 0.045, Color("e9e5da"), 8)
	var tg := Vector3(h.x + 11.6, 0, h.z - 7.4)
	t.kotak(Vector3(1.4, 0.3, 1.4), tg + Vector3(0, 0.15, 0), Color("c23a34"))
	t.tabung(tg, tg + Vector3(0, 7.0, 0), 0.05, 0.035, Color("e4e2dc"), 8)
	Lapangan._bendera(t, Transform3D(Basis.IDENTITY, tg + Vector3(0.8, 6.3, 0)), 1.5, 1.0)
	_padat(Vector3(1.4, 1.0, 1.4), tg + Vector3(0, 0.5, 0))
	# pagar depan dan gerbang
	for it in [[37.0, 47.4], [52.6, 62.4]]:
		var L: float = it[1] - it[0]
		var m: float = (it[0] + it[1]) * 0.5
		t.kotak(Vector3(L, 0.6, 0.18), Vector3(m, 0.3, 3.4), krem)
		for i in int(L / 0.24):
			t.tabung(Vector3(it[0] + 0.12 + i * 0.24, 0.6, 3.4), Vector3(it[0] + 0.12 + i * 0.24, 1.55, 3.4), 0.014, 0.014, hijau, 5)
		t.benda(BESI, Vector3(L, 0.05, 0.05), Vector3(m, 1.45, 3.4), hijau)
		_padat(Vector3(L, 1.6, 0.24), Vector3(m, 0.8, 3.4))
	for x in [47.4, 52.6]:
		t.kotak(Vector3(0.5, 2.9, 0.5), Vector3(x, 1.45, 3.4), hijau)
	t.kotak(Vector3(5.8, 0.7, 0.2), Vector3(50.0, 3.2, 3.4), Color("f4f1ea"), Basis.IDENTITY, 0.95)
	for s in [0.0, PI]:
		var l: Label3D = Lapangan.tulis(akar, "SD NEGERI 27", Vector3(50.0, 3.2, 3.4 + (0.12 if s == 0.0 else -0.12)), 0.42, Color("20563e"), Color(0, 0, 0, 0), s)
		l.visibility_range_end = 60.0

static func _balai(b: Tukang, r: Tukang) -> void:
	var w := 11.6
	var f := 3.3
	b.kotak(Vector3(w, 0.14, 8.0), Vector3(0, 0.03, 0.6), Color("b98f6a"), Basis.IDENTITY, 0.9)
	b.kotak(Vector3(w, 3.2, 0.2), Vector3(0, 1.6, -f), Color("efe6cf"), Basis.IDENTITY, 0.9)
	for s in [-1.0, 1.0]:
		b.kotak(Vector3(0.2, 3.2, 4.0), Vector3(s * (w * 0.5 - 0.1), 1.6, -1.3), Color("efe6cf"), Basis.IDENTITY, 0.9)
	for x in [-5.5, -1.9, 1.9, 5.5]:
		b.benda(KAYU, Vector3(0.22, 3.1, 0.22), Vector3(x, 1.6, 4.1), Color("6a4426"))
		b.kotak(Vector3(0.42, 0.4, 0.42), Vector3(x, 0.25, 4.1), Color("8d877b"))
	b.atap(Vector3(0, 3.2, 0.4), w + 1.6, 10.0, 2.6, Color("98492b"))
	b.kotak(Vector3(5.6, 0.62, 0.08), Vector3(0, 3.02, 4.3), Color("7a1f24"), Basis.IDENTITY, 0.95)
	b.benda(KAYU, Vector3(6.0, 0.4, 2.0), Vector3(0, 0.3, -2.1), Color("9a7048"))      # panggung kecil
	for i in 5:      # deretan piala di lemari
		var p := Vector3(-1.6 + i * 0.8, 1.28, -3.0)
		r.kotak(Vector3(0.16, 0.12, 0.16), p, Color("2a1d14"))
		r.tabung(p + Vector3(0, 0.06, 0), p + Vector3(0, 0.22, 0), 0.02, 0.03, Color("e0b43c"), 7)
		r.tabung(p + Vector3(0, 0.22, 0), p + Vector3(0, 0.42 + 0.05 * (i % 2), 0), 0.05, 0.11, Color("f0c64a"), 10)
	r.benda(KAYU, Vector3(4.4, 1.0, 0.5), Vector3(0, 0.72, -3.0), Color("7a5334"))
	for i in 6:
		for k in 2:
			Lapangan._bangku_plastik(r, Vector3(-3.4 + i * 1.36, 0.1, 1.2 + k * 1.3), [Color("2f62a8"), Color("b8322c")][k])

static func _musholla(b: Tukang, r: Tukang) -> void:
	var putih := Color("f2efe4")
	var hijau := Color("2c7a58")
	b.kotak(Vector3(8.4, 3.3, 5.6), Vector3(0, 1.65, -0.8), putih, Basis.IDENTITY, 0.92)
	b.kotak(Vector3(8.6, 0.16, 7.8), Vector3(0, 0.06, 0.2), Color("cfd6cd"), Basis.IDENTITY, 0.9)
	b.kotak(Vector3(9.0, 0.24, 8.6), Vector3(0, 3.38, 0.2), putih, Basis.IDENTITY, 0.95)
	b.kotak(Vector3(9.06, 0.1, 8.66), Vector3(0, 3.5, 0.2), hijau, Basis.IDENTITY, 0.95)
	b.tabung(Vector3(0, 3.5, -0.6), Vector3(0, 4.1, -0.6), 1.75, 1.7, putih, 20)
	for j in 6:      # kubah
		var t0 := PI * 0.5 * j / 6.0
		var t1 := PI * 0.5 * (j + 1) / 6.0
		b.tabung(Vector3(0, 4.1 + 1.75 * sin(t0), -0.6), Vector3(0, 4.1 + 1.75 * sin(t1), -0.6), 1.72 * cos(t0), 1.72 * cos(t1) + 0.01, hijau, 20)
	b.tabung(Vector3(0, 5.8, -0.6), Vector3(0, 6.5, -0.6), 0.05, 0.02, Color("e0b43c"), 8)
	b.bola(Vector3(0, 6.05, -0.6), Vector3.ONE * 0.13, Color("e0b43c"), 10, 8)
	for x in [-3.9, -1.3, 1.3, 3.9]:
		b.tabung(Vector3(x, 0.1, 4.1), Vector3(x, 3.3, 4.1), 0.13, 0.13, putih, 12)
	b.kotak(Vector3(3.8, 0.46, 0.1), Vector3(0, 2.92, 4.54), hijau, Basis.IDENTITY, 0.96)
	b.benda(KAYU, Vector3(1.5, 2.3, 0.08), Vector3(0, 1.25, 2.02), Color("6a4426"))
	for x in [-2.6, 2.6]:
		b.benda(BESI, Vector3(1.2, 1.3, 0.05), Vector3(x, 1.7, 2.02), Color("2c4a44"), Basis.IDENTITY, 0.8)
		b.kotak(Vector3(1.4, 0.1, 0.1), Vector3(x, 2.4, 2.04), hijau)
		for i in 5:
			r.benda(BESI, Vector3(0.03, 1.3, 0.05), Vector3(x - 0.5 + i * 0.25, 1.7, 2.06), Color("e9e5da"))
	# menara dengan pengeras suara
	b.kotak(Vector3(1.0, 6.4, 1.0), Vector3(-3.4, 3.2, -3.0), putih, Basis.IDENTITY, 0.94)
	b.kotak(Vector3(1.3, 0.14, 1.3), Vector3(-3.4, 6.45, -3.0), hijau)
	for s in [-1.0, 1.0]:
		b.tabung(Vector3(-3.4 + s * 0.3, 6.9, -3.0), Vector3(-3.4 + s * 0.75, 6.9, -3.0), 0.06, 0.24, Color("c9ccd0"), 12)
	b.tabung(Vector3(-3.4, 6.5, -3.0), Vector3(-3.4, 7.6, -3.0), 0.04, 0.03, Color("8f9498"), 7)

func _halte(b: Tukang, tf: Transform3D) -> void:
	for x in [-1.6, 1.6]:
		b.benda(BESI, Vector3(0.09, 2.5, 0.09), Vector3(x, 1.25, -0.4), Color("2f5a86"))
	b.benda(SENG, Vector3(4.0, 0.06, 1.7), Vector3(0, 2.52, 0.0), Color("2f62a8"), Basis(Vector3.RIGHT, 0.1))
	b.benda(KAYU, Vector3(3.0, 0.07, 0.4), Vector3(0, 0.46, -0.35), Color("a9713f"))
	for x in [-1.2, 1.2]:
		b.benda(BESI, Vector3(0.06, 0.46, 0.34), Vector3(x, 0.23, -0.35), Color("44484c"))
	b.kotak(Vector3(2.6, 0.42, 0.06), Vector3(0, 2.2, 0.72), Color("f2c230"), Basis.IDENTITY, 0.96)
	_label("ANGKOT 27", tf, Vector3(0, 2.2, 0.76), 0.28, Color("16202b"))
	_kotak_padat(tf, Vector3(3.4, 1.0, 0.5), Vector3(0, 0.5, -0.35))

func _kebun() -> void:
	# bedengan sayur, kandang ayam, dan pagar bambu di pinggir gang
	var d := _isi(_daun, -42.0, -10.0)
	for i in 4:
		var x := -44.6 + i * 2.1
		var t := _b(x, -14.6)
		t.benda(TANAH, Vector3(1.2, 0.18, 6.4), Vector3(x, 0.05, -14.9), Color("5a4129"))
		for k in 9:
			_perdu(d, Vector3(x + 0.18 * (1 if k % 2 == 0 else -1), 0.12, -17.7 + k * 0.7), 0.30 + 0.05 * (k % 3), k + i * 9)
		_padat(Vector3(1.1, 0.5, 6.3), Vector3(x, 0.25, -14.9), 0.0, false)
	var b := Tukang.new()
	b.benda(KAYU, Vector3(2.4, 0.08, 1.6), Vector3(0, 0.55, 0), Color("8a5f3c"))
	for x in [-1.1, 1.1]:
		for z in [-0.7, 0.7]:
			b.benda(KAYU, Vector3(0.08, 1.7, 0.08), Vector3(x, 0.85, z), Color("6c4629"))
	for i in 15:
		for z in [-0.72, 0.72]:
			b.tabung(Vector3(-1.05 + i * 0.15, 0.58, z), Vector3(-1.05 + i * 0.15, 1.6, z), 0.014, 0.014, Color("b98f4e"), 4)
	b.atap(Vector3(0, 1.6, 0), 3.0, 2.4, 0.6, Color("98492b"))
	b.benda(KAYU, Vector3(0.5, 0.05, 1.2), Vector3(0.6, 0.3, 1.2), Color("9a7048"), Basis(Vector3.RIGHT, 0.45))
	_tempel(b, null, Transform3D(Basis(Vector3.UP, 0.12), Vector3(-39.4, 0, -6.0)))
	_padat(Vector3(2.5, 1.4, 1.7), Vector3(-39.4, 0.7, -6.0))
	for it in [[Vector3(-52.9, 0, -10.9), Vector3(-52.9, 0, -9.0)], [Vector3(-52.9, 0, -5.8), Vector3(-52.9, 0, -3.6)]]:
		Lapangan._pagar_bambu(_b(-52.9, -8.0), it[0], it[1], 5)
		_padat(Vector3(0.2, 1.2, absf(it[1].z - it[0].z)), (it[0] + it[1]) * 0.5 + Vector3(0, 0.6, 0))

static func _perdu(d: Tukang, p: Vector3, r: float, benih: int) -> void:
	var lama: Tukang = Lapangan._daun
	Lapangan._daun = d
	Kampung._perdu(p, r, benih)
	Lapangan._daun = lama

# ------------------------------------------------------------------ kali dan sawah
func _kali() -> void:
	var k: Rect2 = Denah.kali()
	var x := k.position.x
	while x < k.end.x - 0.1:
		var t := _b(x + 5.0, k.position.y - 1.0)
		var t2 := _b(x + 5.0, k.end.y + 1.0)
		var w := Color("857f74").lerp(Color("9a9386"), _r.randf())
		# talud batu kali miring ke air
		t2.bahan = SEMEN
		t.bahan = SEMEN
		t2.segi(Vector3(x + 10, -1.5, k.end.y - 1.4), Vector3(x, -1.5, k.end.y - 1.4), Vector3(x, 0.02, k.end.y), Vector3(x + 10, 0.02, k.end.y), w.darkened(0.4), w)
		t.segi(Vector3(x, -1.5, k.position.y + 1.4), Vector3(x + 10, -1.5, k.position.y + 1.4), Vector3(x + 10, 0.02, k.position.y), Vector3(x, 0.02, k.position.y), w.darkened(0.4), w)
		t.bahan = PLESTER
		t2.bahan = PLESTER
		for it in [[t2, k.end.y + 0.12], [t, k.position.y - 0.12]]:
			(it[0] as Tukang).benda(SEMEN, Vector3(9.98, 0.1, 0.5), Vector3(x + 5.0, 0.02, it[1]), Color("a39c90"))
		x += 10.0
	var air := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(k.size.x, k.size.y - 1.0)
	air.mesh = pm
	air.position = Vector3(k.get_center().x, -0.95, k.get_center().y)
	var m := ShaderMaterial.new()
	m.shader = AIR
	m.set_shader_parameter("langit", Lapangan.LANGIT_SORE)
	m.set_shader_parameter("riak", Lapangan.T_SEMEN["halus_n"])
	air.material_override = m
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	akar.add_child(air)
	if Denah.luas():      # kalinya masuk gorong-gorong di dua ujung kampung
		for s in [-1.0, 1.0]:
			var ux := k.position.x if s < 0.0 else k.end.x
			var g := _b(ux, -62.0)
			g.kotak(Vector3(0.6, 2.5, 13.0), Vector3(ux - s * 0.3, -0.75, -62.0), Color("a39c90"))
			g.benda(SEMEN, Vector3(0.8, 0.14, 13.4), Vector3(ux - s * 0.3, 0.55, -62.0), Color("8d877b"))
			for z in [-65.0, -62.0, -59.0]:
				g.tabung(Vector3(ux - s * 0.58, -0.75, z), Vector3(ux - s * 0.70, -0.75, z), 1.05, 1.05, Color("bdb6a8"), 18)
				g.tabung(Vector3(ux - s * 0.60, -0.75, z), Vector3(ux - s * 0.71, -0.75, z), 0.86, 0.86, Color("14181a"), 18)
			_padat(Vector3(0.8, 3.2, 13.4), Vector3(ux - s * 0.3, 0.0, -62.0))
	# pagar besi di pinggir kali, terbuka di jembatan
	for z in [k.end.y + 0.4, k.position.y - 0.4]:
		var utara: bool = z < k.position.y
		for it in [[-92.0, 2.2], [5.8, 80.0]]:
			if not utara:
				var a: float = it[0]
				while a < it[1]:
					var t := _b(a, z)
					t.kotak(Vector3(0.16, 1.0, 0.16), Vector3(a, 0.5, z), Color("d8d2c4"))
					t.benda(BESI, Vector3(minf(2.6, it[1] - a), 0.07, 0.07), Vector3(a + minf(2.6, it[1] - a) * 0.5, 0.92, z), Color("2f5a86"))
					t.benda(BESI, Vector3(minf(2.6, it[1] - a), 0.05, 0.05), Vector3(a + minf(2.6, it[1] - a) * 0.5, 0.52, z), Color("2f5a86"))
					a += 2.6
			_padat(Vector3(it[1] - it[0], 1.2, 0.3), Vector3((it[0] + it[1]) * 0.5, 0.6, z))
	# jembatan papan dengan rangka besi
	var j := _b(4.0, -62.0)
	var z0 := -54.6
	var i := 0
	while z0 > -69.6:
		j.benda(KAYU, Vector3(3.0, 0.08, 0.27), Vector3(4.0, -0.02, z0), Color("8d6a45").lerp(Color("a07c54"), _r.randf()), Basis(Vector3.UP, _r.randf_range(-0.012, 0.012)))
		z0 -= 0.29
	for s in [-1.0, 1.0]:
		var x2: float = 4.0 + s * 1.6
		j.benda(BESI, Vector3(0.14, 0.3, 15.4), Vector3(x2, -0.12, -62.1), Color("7a3b2c"))
		j.benda(BESI, Vector3(0.08, 0.08, 15.4), Vector3(x2, 1.05, -62.1), Color("8c4632"))
		j.benda(BESI, Vector3(0.05, 0.05, 15.4), Vector3(x2, 0.55, -62.1), Color("8c4632"))
		i = 0
		while i < 9:
			var zz := -54.6 - i * 1.88
			j.benda(BESI, Vector3(0.09, 1.1, 0.09), Vector3(x2, 0.52, zz), Color("7a3b2c"))
			if i < 8:
				j.tabung(Vector3(x2, 0.05, zz), Vector3(x2, 1.02, zz - 1.88), 0.02, 0.02, Color("7a3b2c"), 5)
			i += 1
		_padat(Vector3(0.2, 1.3, 15.8), Vector3(x2, 0.65, -62.0))
	for z in [-58.4, -65.6]:
		for s in [-1.0, 1.0]:
			j.kotak(Vector3(0.5, 2.0, 0.6), Vector3(4.0 + s * 1.2, -1.0, z), Color("8f887c"))

func _sawah() -> void:
	var s: Rect2 = Denah.SAWAH
	# petak sawah dipisah pematang; padinya rumpun-rumpun dalam satu MultiMesh tiap petak
	var rumpun := Tukang.new()
	for i in 7:
		var a := TAU * i / 7.0
		var d := Vector3(cos(a), 0, sin(a))
		var sm := Vector3(-d.z, 0, d.x) * 0.016
		var p1 := d * 0.05 + Vector3(0, 0.3, 0)
		var p2 := d * (0.13 + 0.05 * (i % 2)) + Vector3(0, 0.47 + 0.05 * (i % 3), 0)
		rumpun.bahan = KAIN
		rumpun.segi(-sm, sm, p1 + sm, p1 - sm, Color("4f7a2c"), Color("7da03c"))
		rumpun.tiga(p1 - sm, p1 + sm, p2, Color("b7b04c"))
	var bentuk := rumpun.st.commit()
	var lembar := Tukang.new()
	lembar.bahan = KAIN
	for i in 2:
		var d := Vector3(cos(PI * 0.5 * i + 0.4), 0, sin(PI * 0.5 * i + 0.4))
		for m in [d]:
			lembar.segi(m * -0.07, m * 0.07, m * 0.21 + Vector3(0, 0.5, 0), m * -0.21 + Vector3(0, 0.5, 0), Color("4f7a2c"), Color("99a849"))
	var jauh := lembar.st.commit()
	var dekat: float = [20.0, 28.0, 36.0][Settings.quality]
	var air := ShaderMaterial.new()
	air.shader = AIR
	air.set_shader_parameter("langit", Lapangan.LANGIT_SORE)
	air.set_shader_parameter("riak", Lapangan.T_SEMEN["halus_n"])
	air.set_shader_parameter("warna_dalam", Color("4d4630"))
	air.set_shader_parameter("arus", 0.15)
	var lebar := s.size.x / 4.0
	for i in 4:
		for k in 2:
			var a := Vector2(s.position.x + i * lebar + 0.6, s.position.y + 0.6 if k == 0 else -83.0)
			var b := Vector2(s.position.x + (i + 1) * lebar - 0.6, -85.0 if k == 0 else s.end.y - 1.4)
			if a.x < 4.0 and b.x > 4.0:
				b.x = 2.8 if 4.0 - a.x > b.x - 4.0 else b.x
				a.x = a.x if 4.0 - a.x > b.x - 4.0 else 5.2
			var c := (a + b) * 0.5
			var t := _b(c.x, c.y)
			var genang := MeshInstance3D.new()      # sawah yang baru ditanami selalu berair
			var gm := PlaneMesh.new()
			gm.size = Vector2(b.x - a.x, b.y - a.y)
			genang.mesh = gm
			genang.position = Vector3(c.x, 0.03, c.y)
			genang.material_override = air
			genang.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			akar.add_child(genang)
			for q in [[Vector3(b.x - a.x + 0.7, 0.2, 0.35), Vector3(c.x, 0.04, a.y - 0.1)], [Vector3(b.x - a.x + 0.7, 0.2, 0.35), Vector3(c.x, 0.04, b.y + 0.1)], [Vector3(0.35, 0.2, b.y - a.y), Vector3(a.x - 0.1, 0.04, c.y)], [Vector3(0.35, 0.2, b.y - a.y), Vector3(b.x + 0.1, 0.04, c.y)]]:
				t.benda(TANAH, q[0], q[1], Color("8a7a4c"))
			# tiap petak dibagi enam supaya yang di belakang rumah dan di belakang kamera tidak ikut digambar;
			# rumpun yang jauh cukup dua lembar bersilang
			for bg in 6:
				var u := Vector2((b.x - a.x) / 3.0, (b.y - a.y) / 2.0)
				var a2 := a + Vector2(bg % 3, bg / 3) * u
				var nx := maxi(1, roundi(u.x / 0.62))
				var nz := maxi(1, roundi(u.y / 0.62))
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = bentuk
				mm.instance_count = nx * nz
				var mm2 := MultiMesh.new()
				mm2.transform_format = MultiMesh.TRANSFORM_3D
				mm2.mesh = jauh
				mm2.instance_count = nx * nz
				for n in nx * nz:
					var p := a2 + Vector2((n % nx + 0.5) * u.x / nx, (n / nx + 0.5) * u.y / nz) + Vector2(_r.randf_range(-0.12, 0.12), _r.randf_range(-0.12, 0.12))
					var tf := Transform3D(Basis(Vector3.UP, _r.randf() * TAU).scaled(Vector3.ONE * _r.randf_range(0.95, 1.35)), Vector3(p.x, 0.02, p.y))
					mm.set_instance_transform(n, tf)
					mm2.set_instance_transform(n, tf)
				for it in [[mm, 0.0, dekat], [mm2, dekat, 75.0]]:
					var mi := MultiMeshInstance3D.new()
					mi.multimesh = it[0]
					mi.material_override = bahan
					mi.visibility_range_begin = it[1]
					mi.visibility_range_end = it[2]
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					akar.add_child(mi)
	# orang-orangan sawah
	for p in [Vector3(-18, 0, -78), Vector3(33, 0, -95)]:
		var t := _b(p.x, p.z)
		t.tabung(p, p + Vector3(0, 1.9, 0), 0.035, 0.03, Color("8a6a45"), 6)
		t.tabung(p + Vector3(-0.75, 1.45, 0), p + Vector3(0.75, 1.45, 0), 0.028, 0.028, Color("8a6a45"), 6)
		t.bahan = KAIN
		t.kotak(Vector3(0.62, 0.66, 0.16), p + Vector3(0, 1.2, 0), Color("b8322c"))
		for q in [-1.0, 1.0]:
			t.kotak(Vector3(0.44, 0.2, 0.14), p + Vector3(q * 0.5, 1.44, 0), Color("b8322c"))
		t.bola(p + Vector3(0, 1.72, 0), Vector3(0.15, 0.17, 0.15), Color("d9c08a"), 10, 8)
		t.tabung(p + Vector3(0, 1.8, 0), p + Vector3(0, 2.02, 0), 0.34, 0.03, Color("c9a45c"), 12)
		t.bahan = PLESTER

# ------------------------------------------------------------------ tanaman dan perabot jalan
func _pohon(x: float, z: float, r: float) -> void:
	if not Denah.di_kampung(Vector2(x, z), 1.0):
		return
	Lapangan._daun = _isi(_daun, x, z)
	Lapangan._pohon(_b(x, z), Vector3(x, 0, z), r)

func _kelapa(x: float, z: float, t: float, c: float) -> void:
	Lapangan._pelepah = _isi(_pelepah, x, z)
	Lapangan._kelapa(_b(x, z), Vector3(x, 0, z), t, c)

func _tanaman() -> void:
	var lama := [Lapangan._daun, Lapangan._pelepah]
	# kebun belakang di antara dua deret rumah
	for x in [-47.0, -30.0, -13.0, 14.0, 31.0, 49.0]:
		_pohon(x, -38.7 + 0.4 * sin(x), 1.0 + 0.15 * absf(sin(x * 3.0)))
	for it in [[-38.0, -39.0, 8.4, 0.7], [-6.0, -38.4, 9.2, -0.8], [22.0, -38.8, 8.6, 0.8], [58.0, -38.6, 9.4, -0.7], [-67.0, -31.0, 9.0, 0.8], [-66.2, -12.0, 8.2, -0.7], [-37.8, -14.0, 8.8, -0.8], [-62.0, 17.8, 8.6, 0.6], [40.0, 38.4, 8.8, 0.7], [-34.0, 38.2, 9.0, -0.6], [39.5, 17.6, 8.4, 0.7]]:
		_kelapa(it[0], it[1], it[2], it[3])
	for it in [[-66.6, -22.0, 1.25], [-67.4, -5.6, 1.0], [-37.6, 21.2, 0.9], [-60.0, 38.4, 1.0], [-46.0, 38.6, 1.05], [-22.0, 38.4, 1.0], [12.0, 38.3, 0.95], [27.0, 38.4, 1.0], [54.0, 38.3, 1.05], [38.6, -15.4, 1.05], [61.6, -15.2, 1.1], [61.8, 0.6, 0.95], [38.2, 0.8, 0.95]]:
		_pohon(it[0], it[1], it[2])
	for it in [[-69.0, -35.0, 2.6], [-65.0, -16.0, 2.4], [-38.4, -17.6, 2.6], [-45.6, -5.0, 2.5], [-37.6, -9.0, 2.4], [-70.0, 18.0, 2.6], [-52.0, 17.8, 2.5], [8.6, -56.0 + 1.2, 2.2], [57.0, 17.8, 2.6], [-28.0, -38.4, 2.4], [41.0, -38.4, 2.5]]:
		Lapangan._pisang(_b(it[0], it[1]), Vector3(it[0], 0, it[1]), it[2], int(it[0] * 7.0 + it[1]))
	# deretan pohon di seberang kali, di ujung sawah, dan menutup kaki langit
	var x := -150.0
	while x < 150.0:
		_pohon(x + _r.randf_range(-2.0, 2.0), -112.0 - _r.randf() * 8.0, 1.5 + 0.5 * _r.randf())
		if absf(x) > 58.0:
			_pohon(x + _r.randf_range(-3.0, 3.0), -76.0 - _r.randf() * 18.0, 1.2 + 0.4 * _r.randf())
		x += 9.0
	for z in [-40.0, -22.0, -4.0, 14.0, 32.0]:
		_pohon(-94.0 - 3.0 * _r.randf(), z, 1.6)
		_pohon(80.0 + 3.0 * _r.randf(), z + 6.0, 1.6)
	for i in 16:
		_pohon(-146.0 + i * 19.5, 70.0 + 4.0 * (i % 2), 1.6)
	for it in [[-24.0, -71.6, 8.8, 0.8], [18.0, -72.0, 9.4, -0.8], [44.0, -71.4, 9.0, 0.7], [-47.0, -71.6, 8.4, -0.6]]:
		_kelapa(it[0], it[1], it[2], it[3])
	Lapangan._daun = lama[0]
	Lapangan._pelepah = lama[1]

func _tiang(p: Vector2, ns: bool) -> Vector3:
	var q := Vector3(p.x, 0, p.y)
	var t := _b(p.x, p.y)
	t.tabung(q, q + Vector3(0, 6.8, 0), 0.12, 0.085, Color("8b8378"), 9)
	t.benda(KAYU, Vector3(1.3, 0.1, 0.1) if ns else Vector3(0.1, 0.1, 1.3), q + Vector3(0, 6.4, 0), Color("5f5143"))
	_padat(Vector3(0.26, 3.0, 0.26), q + Vector3(0, 1.5, 0))
	return q

func _perabot() -> void:
	var titik := []
	# tiang listrik dan kabel di satu sisi tiap jalan
	for j in Denah.jalan():
		if j[4] == "ada" or j[4] == "kayu" or j[4] == "tanah" or j[3] < 2.5:
			continue
		var a: Vector2 = j[1]
		var b: Vector2 = j[2]
		var u := (b - a).normalized()
		var ns := absf(u.y) > 0.5
		var s := Vector2(-u.y, u.x) * (float(j[3]) * 0.5 + (1.9 if j[4] == "aspal" else 0.62))
		var L := a.distance_to(b)
		var n := maxi(1, int(L / 20.0))
		var lalu = null
		for i in n:
			var p := a + u * (L * (i + 0.5) / n) + s
			if _di_jalan_lain(p, j):
				p += u * 4.0
			var q := _tiang(p, ns)
			if i % 2 == 1 or n == 1:
				titik.append(q + Vector3(u.x, 0, u.y) * 1.2)
			var t := _b(p.x, p.y)
			var gs := Vector3(1, 0, 0) if ns else Vector3(0, 0, 1)
			if lalu != null:
				for k in [-0.5, 0.0, 0.5]:
					t.tali(lalu + Vector3(0, 6.45, 0) + gs * k, q + Vector3(0, 6.45, 0) + gs * k, 0.5, Color("26222f"), 0.012, 8)
			if i % 2 == 0:      # lampu jalan
				var arah := Vector3(-s.x, 0, -s.y).normalized()
				t.tabung(q + Vector3(0, 5.2, 0), q + Vector3(0, 5.7, 0) + arah * 1.3, 0.03, 0.025, Color("8d9294"), 6)
				t.benda(BESI, Vector3(0.24, 0.1, 0.5) if ns == false else Vector3(0.5, 0.1, 0.24), q + Vector3(0, 5.68, 0) + arah * 1.5, Color("d9dcd8"))
			lalu = q
	_brg.jalan(titik)
	# papan nama jalan di persimpangan
	for it in [["GANG MANGGA", Vector2(-52.6, -30.4), 0], ["GANG KENANGA", Vector2(-52.8, 2.2), 1], ["GANG MELATI", Vector2(-76.9, 30.5), 0], ["GANG MELATI", Vector2(62.9, 30.5), 0], ["GANG PASAR", Vector2(-1.6, 30.5), 1], ["GANG PASAR", Vector2(-6.4, 45.6), 1],
			["JALAN CEMPAKA", Vector2(-76.8, 45.8), 1], ["JALAN CEMPAKA", Vector2(-77.0, -46.9), 1], ["JALAN BALAI WARGA", Vector2(62.8, 9.9), 1], ["JALAN BALAI WARGA", Vector2(62.8, -46.9), 1], ["JALAN PINGGIR KALI", Vector2(6.6, -47.1), 0], ["GANG MANGGA", Vector2(6.6, -30.5), 0], ["GANG 27", Vector2(62.8, 3.4), 0], ["JALAN RAYA", Vector2(-8.4, 46.6), 0]]:
		var p := Vector3(it[1].x, 0, it[1].y)
		var t := _b(p.x, p.z)
		t.tabung(p, p + Vector3(0, 2.6, 0), 0.035, 0.035, Color("9aa0a3"), 7)
		var lb: float = String(it[0]).length() * 0.115 + 0.2
		var bs := hadapan(it[2])
		t.benda(BESI, Vector3(lb, 0.3, 0.09), p + Vector3(0, 2.45, 0), Color("1f6b45"), bs, 1.0)      # kotak, tiangnya masuk di tengah
		for s in [0.0, PI]:
			var l: Label3D = Lapangan.tulis(akar, it[0], p + Vector3(0, 2.45, 0) + bs * Basis(Vector3.UP, s) * Vector3(0, 0, 0.05), 0.17, Color.WHITE)
			l.basis = bs * Basis(Vector3.UP, s)
			l.visibility_range_end = 34.0
	# gapura di mulut jalan dari Jalan Raya
	for it in [[Vector2(-80, 45.6), "KAMPUNG FUTSAL 27", 3.1], [Vector2(66, 45.6), "KAMPUNG FUTSAL 27", 3.1], [Vector2(-4, 45.4), "PASAR MELATI", 2.3]]:
		var c := Vector3(it[0].x, 0, it[0].y)
		var t := _b(c.x, c.z)
		var h: float = it[2]
		for s in [-1.0, 1.0]:
			var p := c + Vector3(s * h, 0, 0)
			t.kotak(Vector3(0.46, 3.7, 0.46), p + Vector3(0, 1.85, 0), Color("e8e2d2"))
			t.kotak(Vector3(0.56, 0.6, 0.56), p + Vector3(0, 0.3, 0), Color("9c2f27"))
			t.kotak(Vector3(0.6, 0.14, 0.6), p + Vector3(0, 3.72, 0), Color("9c2f27"))
			_padat(Vector3(0.5, 3.0, 0.5), p + Vector3(0, 1.5, 0))
		t.kotak(Vector3(h * 2.0 + 0.4, 0.8, 0.18), c + Vector3(0, 4.15, 0), Color("9c2f27"), Basis.IDENTITY, 0.92)
		t.kotak(Vector3(h * 2.0 + 0.6, 0.08, 0.24), c + Vector3(0, 4.58, 0), Color("e8e2d2"))
		for s in [0.0, PI]:
			var l: Label3D = Lapangan.tulis(akar, it[1], c + Vector3(0, 4.15, 0.1 if s == 0.0 else -0.1), 0.4 if h > 3.0 else 0.36, Color("fff4dc"), Color(0, 0, 0, 0), s)
			l.visibility_range_end = 90.0
	# barang di teras: pot, motor, bangku, jemuran, sepeda
	var motor := []
	for w in [Color("a81f24"), Color("202226"), Color("2c5a94"), Color("bfc3c6")]:
		var tk := Tukang.new()
		Lapangan._motor(tk, Vector3.ZERO, w, 0.0)
		motor.append(tk.st.commit())
	var i := 0
	for h in Denah.rumah():
		i += 1
		var p: Vector2 = h[0]
		if absf(p.x) > 112.0:
			continue
		var tf := _t(p, h[1])
		var f := Denah.DALAM_RUMAH * 0.5
		var rc := _rc(p.x, p.y)
		var q := tf * Vector3(-2.9, 0.05, f + 1.05)
		rc.tabung(q, q + Vector3(0, 0.32, 0), 0.14, 0.2, [Color("a4552f"), Color("d9d3c6"), Color("3a5f4a")][i % 3], 10)
		_perdu(_isi(_daun, p.x, p.y), q + Vector3(0, 0.33, 0), 0.32 + 0.06 * (i % 3), i * 3)
		_brg.teras(tf, LEBAR[h[2]], f, i)
		if i % 11 in [1, 6]:
			pass
		elif i % 7 == 0:
			rc.st.append_from(motor[(i / 7) % 4], 0, tf * Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.1 * (i % 5 - 2)), Vector3(3.1, 0.0, f + 2.0)))
		elif i % 5 == 1:
			Lapangan._bangku_plastik(rc, tf * Vector3(-1.9, 0.05, f + 0.8), [Color("b8322c"), Color("2c8a78"), Color("2f62a8")][i % 3])
	for it in [[-24.0, -38.8, 4.2], [8.6, -38.6, 4.4], [36.0, -38.8, 3.8], [-69.6, -26.6, 4.4], [-74.0, 38.4, 4.0], [18.0, 38.5, 4.2], [-58.0, 17.7, 3.4], [44.0, 17.8, 4.2]]:
		Lapangan._jemuran(_rc(it[0], it[1]), Vector3(it[0], 0, it[1]), it[2], int(it[0]))
	# umbul-umbul melintang di jalan kampung
	for it in [[Vector2(-40, -28), false], [Vector2(-18, -28), false], [Vector2(22, -28), false], [Vector2(48, -28), false], [Vector2(-60, 28), false], [Vector2(-28, 28), false], [Vector2(16, 28), false], [Vector2(44, 28), false], [Vector2(-54.9, -16), true], [Vector2(-54.9, -38), true], [Vector2(38, 7), false], [Vector2(57, 7), false], [Vector2(-80, 14), true], [Vector2(-80, -22), true], [Vector2(66, -12), true], [Vector2(66, 20), true], [Vector2(-4, 38), true], [Vector2(4, -40), true]]:
		var c := Vector3(it[0].x, 0, it[0].y)
		var s := Vector3(3.0, 0, 0.4) if it[1] else Vector3(0.4, 0, 3.0)
		Lapangan._umbul(_b(c.x, c.z), c - s + Vector3(0, 3.6, 0), c + s + Vector3(0, 3.6, 0), 0.32, 14, int(c.x + c.z) % 2 == 0)

# ------------------------------------------------------------------ batas yang tidak bisa dilewati
func _pagar_batas() -> void:
	_padat(Vector3(72.8, 3.2, 6.1), Vector3(0, 1.6, -21.85))      # rumah di utara dan selatan lapangan
	_padat(Vector3(72.8, 3.2, 6.1), Vector3(0, 1.6, 21.85))
	_padat(Vector3(0.3, 2.0, 27.0), Vector3(-36.0, 1.0, -10.6))
	_padat(Vector3(0.3, 2.0, 28.6), Vector3(36.3, 1.0, -10.9))
	_padat(Vector3(0.3, 2.0, 8.4), Vector3(36.2, 1.0, 20.8))
	_padat(Vector3(0.3, 2.0, 8.4), Vector3(-36.2, 1.0, 20.8))
	_padat(Vector3(24.6, 3.2, 6.8), Vector3(50.0, 1.6, -20.4))
	_padat(Vector3(1.0, 3.2, 6.8), Vector3(37.2, 1.6, -20.4))
	_padat(Vector3(1.0, 3.2, 6.8), Vector3(62.4, 1.6, -20.4))
	_padat(Vector3(24.4, 2.4, 0.4), Vector3(23.0, 1.2, 38.2))
	_padat(Vector3(12.0, 3.2, 5.0), Vector3(55.6, 1.6, 15.4))
	_padat(Vector3(6.4, 3.2, 8.8), Vector3(-61.6, 1.6, -21.8))
	_padat(Vector3(4.6, 2.6, 2.4), Vector3(-9.6, 1.3, 34.3))
	_padat(Vector3(2.0, 0.8, 1.7), Vector3(-13.4, 0.4, 33.5))
	if Denah.luas():      # keluar kampung bebas: lewat Jalan Raya, pinggir kali, atau pematang sawah
		return
	# samping dan ujung kampung
	for x in [-84.3, 70.3]:
		_padat(Vector3(0.3, 2.4, 102.0), Vector3(x, 1.2, -4.4), 0.0, true)
	for x in [-112.0, 98.0]:
		_padat(Vector3(0.3, 2.4, 16.0), Vector3(x, 1.2, 52.0))
	_padat(Vector3(68.0, 2.4, 0.3), Vector3(-118.0, 1.2, 45.4))
	_padat(Vector3(82.0, 2.4, 0.3), Vector3(111.0, 1.2, 45.4))
	_padat(Vector3(320.0, 2.4, 0.3), Vector3(0, 1.2, 58.9))
	# seberang kali
	_padat(Vector3(0.3, 2.0, 40.0), Vector3(-54.6, 1.0, -88.0))
	_padat(Vector3(0.3, 2.0, 40.0), Vector3(58.6, 1.0, -88.0))
	_padat(Vector3(114.0, 2.0, 0.3), Vector3(2.0, 1.0, -106.6))
