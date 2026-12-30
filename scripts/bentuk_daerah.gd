extends RefCounted
## Bentuk dasar bangunan dan pohon untuk peta daerah (hampar.gd): dibuat sekali, lalu ditempel ribuan kali dengan ukuran dan cat berbeda.
##
## Satu bentuk dipecah per cat (tembok, cat bawah, genteng, warna kedua) supaya tiap rumah punya warnanya sendiri tanpa membuat bentuk baru.

const Lapangan = preload("res://scripts/field.gd")
const Tukang = Lapangan.Tukang
const Kampung = preload("res://scripts/kampung.gd")
const Desa = preload("res://scripts/desa.gd")
enum { TETAP, TEMBOK, BAWAH, ATAP }
const KUNCI := [Color.BLACK, Color(1, 0, 1), Color(0, 1, 1), Color(1, 1, 0)]      # warna penanda; diganti cat sungguhan saat ditempel
const CAT_TEMBOK := [Color("f0e6cf"), Color("ece3d6"), Color("f0d488"), Color("9fd0b2"), Color("f0b590"), Color("9cc6df"), Color("e8aaa4"), Color("d9d4c6"), Color("cfe0b0"), Color("f3efe4"), Color("b9a58c"), Color("c9b6d6"), Color("e9c89a"), Color("a9b7b0")]
const CAT_BAWAH := [Color("8c3b2e"), Color("a8562f"), Color("2f6b4a"), Color("2f5a86"), Color("5d6a5c"), Color("7d3440"), Color("8a8378"), Color("6a5a48"), Color("4a7a8a")]
const CAT_ATAP := [Color("a9552f"), Color("98492b"), Color("b2603a"), Color("8a4730"), Color("9c5a3a"), Color("7a4434"), Color("a0654a")]
const CAT_SENG := [Color("8f979b"), Color("7f8fa0"), Color("9a8a78"), Color("6f8f7f"), Color("8a5a48")]
const CAT_TOKO := [Color("2f6f8c"), Color("a5262c"), Color("1f7a4d"), Color("d98a1f"), Color("5a3f7a"), Color("23456b"), Color("c2452a")]
const CAT_PAPAN := [Color("f2c230"), Color("f4f1ea"), Color("ffffff"), Color("ffe9b8"), Color("e8f0f4")]

## Tukang yang memisahkan hasilnya menurut warna penanda, dan bisa membuat atap limasan.
class Pemilah extends Lapangan.Tukang:
	var bagian := []
	var limas := false
	var landai := 0.54
	func _init() -> void:
		for i in 4:
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			bagian.append(s)
		st = bagian[0]
	func _pilih(w: Color) -> Color:
		for i in [1, 2, 3]:
			if w.is_equal_approx(KUNCI[i]):
				st = bagian[i]
				return Color.WHITE
		st = bagian[0]
		return w
	func segi(a: Vector3, b: Vector3, c: Vector3, d: Vector3, w1: Color, w2 := Color(0, 0, 0, 0)) -> void:
		var k := w2 if w2.a > 0.0 else w1
		var q := _pilih(k)
		super(a, b, c, d, w1 if st == bagian[0] else q, w2 if st == bagian[0] else Color(0, 0, 0, 0))
		st = bagian[0]
	func tiga(a: Vector3, b: Vector3, c: Vector3, w: Color) -> void:
		var q := _pilih(w)
		super(a, b, c, q)
		st = bagian[0]
	func atap(pos: Vector3, lebar: float, dalam: float, _tinggi: float, w: Color) -> void:
		var hx := lebar * 0.5
		var hz := dalam * 0.5
		var t := hz * landai
		var lama := bahan
		bahan = 2
		var b := maxf(hx - hz * 0.92, 0.0) if limas else hx      # setengah panjang bubungan
		for s in [-1.0, 1.0]:
			var k := [Vector3(-hx * s, 0, hz * s), Vector3(hx * s, 0, hz * s), Vector3(b * s, t, 0), Vector3(-b * s, t, 0)]
			segi(pos + k[0], pos + k[1], pos + k[2], pos + k[3], w)
			if limas:
				tiga(pos + Vector3(hx * s, 0, hz * s), pos + Vector3(hx * s, 0, -hz * s), pos + Vector3(b * s, t, 0), w)
		benda(2, Vector3(maxf(b, 0.12) * 2.0, 0.12, 0.26), pos + Vector3(0, t + 0.02, 0), w.darkened(0.2) if w != KUNCI[3] else w)
		bahan = 0
		if not limas:
			for s in [-1.0, 1.0]:
				tiga(pos + Vector3(s * (hx - 0.3), 0, hz * 0.85 * s), pos + Vector3(s * (hx - 0.3), 0, -hz * 0.85 * s), pos + Vector3(s * (hx - 0.3), t * 0.88, 0), KUNCI[1])
		bahan = lama
	func hasil() -> Array:
		return bagian.map(func(s: SurfaceTool): return larik(s))
	static func larik(s: SurfaceTool):
		var a := s.commit_to_arrays()
		if a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			return null
		s.index()
		return s.commit_to_arrays()

## Pengumpul akhir satu petak: menempel bentuk dasar dengan perintah massal, bukan titik demi titik.
class Rakit:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var x := PackedInt32Array()
	func tempel(a, t: Transform3D, cat = null) -> void:
		if a == null:
			return
		var dari := v.size()
		var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		v.append_array(t * av)
		n.append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		if cat == null:
			c.append_array(a[Mesh.ARRAY_COLOR])
		else:
			var k := PackedColorArray()
			k.resize(av.size())
			k.fill((cat as Color).srgb_to_linear())
			c.append_array(k)
		u.append_array(a[Mesh.ARRAY_TEX_UV])
		var ai: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var o := x.size()
		x.resize(o + ai.size())
		for i in ai.size():
			x[o + i] = ai[i] + dari
	func tukang(tk) -> void:
		tempel(Pemilah.larik(tk.st), Transform3D.IDENTITY)
	func kosong() -> bool:
		return x.is_empty()
	func jadi() -> ArrayMesh:
		if x.is_empty():
			return null
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_INDEX] = x
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

const UKURAN := [Vector2(5.4, 5.6), Vector2(6.8, 6.4), Vector2(8.4, 7.2), Vector2(6.6, 9.4), Vector2(10.4, 8.6)]
var rumah := []                 # [ukuran, tinggi, bagian[4], rinci: ArrayMesh]
var toko := []
var tingkat := []
var sedang := []                # rumah dilihat dari sedang: pelana dan limasan, ukuran 1x1x1, atap dipisah
var kecil: Array
var jauh := []
var asia := {}                  # nama -> cetakan dari Asia 3D Assets (tools/aset_asia.py), bentuknya sama dengan isi `rumah`
var pohon := []                 # [batang, daun, batang sedang, daun sedang, jenis daun, jari-jari]

func siapkan() -> void:
	for i in UKURAN.size():
		for l in 2:
			var b := Pemilah.new()
			b.limas = l == 1
			var r := Tukang.new()
			var h: float = [3.0, 3.2, 3.35, 3.15, 3.5][i]
			_rumah(b, r, UKURAN[i].x, h, UKURAN[i].y, i * 2 + l)
			rumah.append([UKURAN[i], h, b.hasil(), Desa._indeks(r)])
	for i in 2:
		var b := Pemilah.new()
		var r := Tukang.new()
		Desa._toko(b, r, KUNCI[1], KUNCI[2])
		if i == 0:
			Desa._isi_toko(r)
		else:
			Desa._isi_bengkel(r)
		toko.append([Vector2(7.6, 5.4), 3.6, b.hasil(), Desa._indeks(r)])
	for uk in [Vector2(7.0, 7.0), Vector2(9.0, 9.0)]:
		tingkat.append(_tingkat(uk.x, uk.y))
	_muat_asia()
	for l in 2:
		sedang.append(_sedang(l == 1))
	var k := Pemilah.new()
	k.kotak(Vector3.ONE, Vector3(0, 0.5, 0), KUNCI[1])
	k.benda(Lapangan.SENG, Vector3(1.08, 0.03, 1.12), Vector3(0, 1.03, 0), KUNCI[3], Basis(Vector3.RIGHT, 0.06))
	k.benda(Lapangan.KAYU, Vector3(0.3, 0.78, 0.02), Vector3(-0.1, 0.39, 0.505), Color("6a4a30"))
	kecil = k.hasil()
	for l in 2:
		jauh.append(_jauh(l == 1))
	_pohon_pohon()

func _muat_asia() -> void:
	var f := FileAccess.get_file_as_bytes("res://assets/asia/bangunan.bin")
	if f.size() < 16 or f.slice(0, 4).get_string_from_ascii() != "F27B":
		push_error("assets/asia/bangunan.bin tidak terbaca")
		return
	var d := f.slice(8).decompress(f.decode_u32(4), FileAccess.COMPRESSION_DEFLATE)
	var n := d.decode_u32(0)
	var awal := ceili((4 + n) / 4.0) * 4
	var baca := func(q):
		if q == null:
			return null
		var o: int = awal + int(q[0])
		var v := int(q[1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d.slice(o, o + v * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = d.slice(o + v * 12, o + v * 24).to_vector3_array()
		a[Mesh.ARRAY_COLOR] = d.slice(o + v * 24, o + v * 40).to_color_array()
		a[Mesh.ARRAY_TEX_UV] = d.slice(o + v * 40, o + v * 48).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = d.slice(o + v * 48, o + v * 48 + int(q[2]) * 4).to_int32_array()
		return a
	for q in JSON.parse_string(d.slice(4, 4 + n).get_string_from_utf8())["isi"]:
		var m := ArrayMesh.new()
		if q["rinci"] != null:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baca.call(q["rinci"]))
		var badan: Array = q["badan"].map(baca)
		if q["nama"] == "pom":      # warna ungu bawaannya diganti hijau toska, warna angkutan di game ini
			for a in badan:
				if a == null:
					continue
				var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
				for i in c.size():
					if c[i].b > c[i].g * 1.3 and c[i].b > 0.15:
						c[i] = Color(0.006, 0.20, 0.15)
				a[Mesh.ARRAY_COLOR] = c
		asia[q["nama"]] = [Vector2(q["lebar"], q["dalam"]), float(q["tinggi"]), badan, m]

## Rumah kampung dari kampung.gd, diberi cat penanda. Ukurannya sesuai denah sungguhan, bukan satu cetakan.
static func _rumah(b: Pemilah, r: Tukang, w: float, h: float, d: float, no: int) -> void:
	Kampung._rumah(b, Vector3.ZERO, w, h, d, 1.0, no % 6, KUNCI[3], Kampung.KUSEN[no % 4], null, r, KUNCI[1], KUNCI[2])
	b.benda(Lapangan.SEMEN, Vector3(w * 0.94, 0.1, 1.35), Vector3(0, 0, d * 0.5 + 0.65), Color("a39c90"))
	# samping dan belakang tidak polos: jendela kecil dan pintu dapur
	for s in [-1.0, 1.0]:
		for z in [-d * 0.22, d * 0.2]:
			b.benda(Lapangan.BESI, Vector3(0.03, 0.8, 0.8), Vector3(s * (w * 0.5 + 0.01), 1.7, z), Color("26333c"), Basis.IDENTITY, 0.7)
			for q in [-1.0, 1.0]:
				b.benda(Lapangan.KAYU, Vector3(0.08, 0.92, 0.06), Vector3(s * (w * 0.5 + 0.02), 1.7, z + q * 0.42), Color("6a4a30"))
				b.benda(Lapangan.KAYU, Vector3(0.08, 0.06, 0.9), Vector3(s * (w * 0.5 + 0.02), 1.7 + q * 0.43, z), Color("6a4a30"))
	b.benda(Lapangan.KAYU, Vector3(0.84, 1.96, 0.04), Vector3(w * 0.2, 1.0, -d * 0.5 - 0.015), Color("7a5a3c"), Basis.IDENTITY, 0.9)
	b.benda(Lapangan.BESI, Vector3(0.7, 0.6, 0.03), Vector3(-w * 0.2, 1.75, -d * 0.5 - 0.01), Color("26333c"), Basis.IDENTITY, 0.7)

static func _tingkat(w: float, d: float) -> Array:
	var b := Pemilah.new()
	var r := Tukang.new()
	b.limas = true
	var h := 6.3
	var f := d * 0.5
	b.kotak(Vector3(w, h, d), Vector3(0, h * 0.5, 0), KUNCI[1])
	b.kotak(Vector3(w + 0.03, 0.9, d + 0.03), Vector3(0, 0.45, 0), KUNCI[2])
	b.atap(Vector3(0, h - 0.06, 0), w + 1.1, d + 1.1, 0.0, KUNCI[3])
	b.kotak(Vector3(w * 0.96, 0.16, 1.7), Vector3(0, 3.12, f + 0.8), Color("ded6c4"))      # balkon
	b.kotak(Vector3(w * 0.94, 0.1, 1.6), Vector3(0, 0.0, f + 0.75), Color("a39c90"))
	for s in [-1.0, 1.0]:
		b.kotak(Vector3(0.26, 3.1, 0.26), Vector3(s * w * 0.43, 1.55, f + 1.42), Color("efe8d8"))
		b.kotak(Vector3(0.05, 0.9, 1.5), Vector3(s * w * 0.46, 3.65, f + 0.85), Color("8d9294"))
	b.kotak(Vector3(w * 0.94, 0.07, 0.07), Vector3(0, 4.1, f + 1.58), Color("8d9294"))
	for i in int(w / 0.3):
		b.kotak(Vector3(0.03, 0.86, 0.03), Vector3(-w * 0.46 + 0.15 + i * 0.3, 3.66, f + 1.58), Color("8d9294"))
	for lt in 2:
		var y := 1.6 + lt * 3.1
		for u in [-0.3, 0.3]:
			b.benda(Lapangan.BESI, Vector3(1.5, 1.2, 0.04), Vector3(w * u, y, f + 0.015), Color("26333c"), Basis.IDENTITY, 0.75)
			for s in [-1.0, 0.0, 1.0]:
				b.benda(Lapangan.KAYU, Vector3(0.07, 1.34, 0.1), Vector3(w * u + s * 0.76, y, f + 0.03), Color("efe8d8"))
			for s in [-1.0, 1.0]:
				b.benda(Lapangan.KAYU, Vector3(1.6, 0.07, 0.1), Vector3(w * u, y + s * 0.64, f + 0.03), Color("efe8d8"))
		b.benda(Lapangan.KAYU, Vector3(0.95, 2.1, 0.05), Vector3(0, 1.12 + lt * 3.1, f + 0.02), Color("5d3b22"), Basis.IDENTITY, 0.9)
		for s in [-1.0, 1.0]:
			for z in [-0.25, 0.22]:
				b.benda(Lapangan.BESI, Vector3(0.04, 0.95, 0.9), Vector3(s * (w * 0.5 + 0.015), y, d * z), Color("26333c"), Basis.IDENTITY, 0.75)
	r.kotak(Vector3(0.72, 0.02, 0.42), Vector3(0, 0.06, f + 0.4), Color("7d2f2c"))
	return [Vector2(w, d), h, b.hasil(), Desa._indeks(r)]

## Rumah sedang jauh: dinding, dua jendela, pintu, atap teras. Ukuran satuan; atapnya di atas y = 1.
static func _sedang(limas: bool) -> Array:
	var b := Pemilah.new()
	var a := Pemilah.new()
	b.kotak(Vector3.ONE, Vector3(0, 0.5, 0), KUNCI[1])
	for q in [[Vector3(-0.505, 0, 0.505), Vector3(0.505, 0, 0.505)], [Vector3(0.505, 0, 0.505), Vector3(0.505, 0, -0.505)], [Vector3(-0.505, 0, -0.505), Vector3(-0.505, 0, 0.505)], [Vector3(0.505, 0, -0.505), Vector3(-0.505, 0, -0.505)]]:
		b.segi(q[0], q[1], q[1] + Vector3(0, 0.3, 0), q[0] + Vector3(0, 0.3, 0), KUNCI[2])
	for u in [-0.36, 0.24]:
		b.bahan = Lapangan.BESI
		b.segi(Vector3(u - 0.09, 0.36, 0.508), Vector3(u + 0.09, 0.36, 0.508), Vector3(u + 0.09, 0.7, 0.508), Vector3(u - 0.09, 0.7, 0.508), Color("26333c"))
		b.bahan = 0
	b.segi(Vector3(-0.2, 0.02, 0.508), Vector3(-0.05, 0.02, 0.508), Vector3(-0.05, 0.69, 0.508), Vector3(-0.2, 0.69, 0.508), Color("6a4a30"))
	b.bahan = Lapangan.SENG
	b.segi(Vector3(-0.46, 0.74, 0.7), Vector3(0.46, 0.74, 0.7), Vector3(0.46, 0.82, 0.5), Vector3(-0.46, 0.82, 0.5), Color("8a7468"))
	_atap_satuan(a, limas)
	return [b.hasil(), a.hasil()]

## Atap 1x1 (tinggi 1) tanpa rincian.
static func _atap_satuan(a: Pemilah, limas: bool) -> void:
	a.bahan = 2
	var b := 0.17 if limas else 0.5
	for s in [-1.0, 1.0]:
		a.segi(Vector3(-0.5 * s, 0, 0.5 * s), Vector3(0.5 * s, 0, 0.5 * s), Vector3(b * s, 1, 0), Vector3(-b * s, 1, 0), KUNCI[3])
		if limas:
			a.tiga(Vector3(0.5 * s, 0, 0.5 * s), Vector3(0.5 * s, 0, -0.5 * s), Vector3(b * s, 1, 0), KUNCI[3])
		else:
			a.bahan = 0
			a.tiga(Vector3(0.46 * s, 0, 0.42 * s), Vector3(0.46 * s, 0, -0.42 * s), Vector3(0.46 * s, 0.86, 0), KUNCI[1])
			a.bahan = 2

static func _jauh(limas: bool) -> Array:
	var b := Pemilah.new()
	var a := Pemilah.new()
	for q in [[Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)], [Vector3(0.5, 0, 0.5), Vector3(0.5, 0, -0.5)], [Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, -0.5)], [Vector3(-0.5, 0, -0.5), Vector3(-0.5, 0, 0.5)]]:
		b.segi(q[0], q[1], q[1] + Vector3.UP, q[0] + Vector3.UP, KUNCI[1])
	_atap_satuan(a, limas)
	return [b.hasil(), a.hasil()]

## Bentuk tajuk: [tinggi batang, [gumpalan: tengah, jari-jari], warna, warna]
const TAJUK := [
	[2.6, [[Vector3(0, 4.6, 0), Vector3(2.3, 1.7, 2.2)], [Vector3(1.7, 4.0, 0.6), Vector3(1.5, 1.2, 1.4)], [Vector3(-1.5, 4.2, -0.9), Vector3(1.6, 1.3, 1.5)], [Vector3(-0.3, 5.7, 0.4), Vector3(1.5, 1.1, 1.4)]], Color(0.86, 0.95, 0.72)],
	[3.4, [[Vector3(0, 6.4, 0), Vector3(1.7, 2.1, 1.7)], [Vector3(0.9, 4.9, 0.8), Vector3(1.5, 1.2, 1.4)], [Vector3(-1.0, 5.2, -0.4), Vector3(1.4, 1.4, 1.3)], [Vector3(0.2, 8.0, -0.2), Vector3(1.1, 1.2, 1.1)]], Color(0.72, 0.84, 0.62)],
	[4.2, [[Vector3(-1.9, 6.4, 0.6), Vector3(2.3, 1.1, 2.0)], [Vector3(1.9, 6.7, -0.7), Vector3(2.4, 1.1, 2.1)], [Vector3(0.1, 7.3, 0.3), Vector3(2.5, 1.2, 2.4)], [Vector3(0.4, 5.9, 2.0), Vector3(1.7, 0.9, 1.5)], [Vector3(-0.6, 6.1, -2.0), Vector3(1.8, 0.9, 1.5)]], Color(0.95, 0.98, 0.70)],
]

static func _tajuk(i: int, n_lembar: int, ukuran: float):
	var tk := Tukang.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + i
	var g: Array = TAJUK[i][1]
	var w: Color = TAJUK[i][2]
	var bawah := 99.0
	var atas := 0.0
	for q in g:
		bawah = minf(bawah, q[0].y - q[1].y)
		atas = maxf(atas, q[0].y + q[1].y)
	for k in n_lembar:
		var q: Array = g[k % g.size()]
		var arah := Vector3(rng.randfn(), rng.randfn() * 0.85 + 0.12, rng.randfn()).normalized()
		var luar := rng.randf_range(0.62, 1.0)
		var c: Vector3 = q[0] + arah * (q[1] as Vector3) * luar
		# lembarnya condong menghadap keluar, jadi tajuknya penuh dilihat dari mana pun
		var m := (arah + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.45).normalized()
		var x := m.cross(Vector3.UP if absf(m.y) < 0.9 else Vector3.RIGHT).normalized().rotated(m, rng.randf() * TAU)
		var y := m.cross(x)
		var h := rng.randf_range(0.75, 1.15) * ukuran
		var naik := (c.y - bawah) / (atas - bawah)
		var t := clampf(0.30 + 0.62 * naik + 0.18 * (luar - 0.8), 0.22, 1.05)
		var n := []
		var v := []
		for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var o: Vector3 = (x * e.x + y * e.y) * h
			v.append(c + o)
			n.append((arah * 1.3 + o * 0.5 + Vector3(0, 0.35, 0)).normalized())
		tk.lembar(v[0], v[1], v[2], v[3], n, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], Color(w.r * t, w.g * t, w.b * t, 1.0))
	return Pemilah.larik(tk.st)

static func _batang(i: int, sisi: int, dahan: bool):
	var tk := Tukang.new()
	var t: float = TAJUK[i][0]
	var w := Color("6b5846") if i != 1 else Color("7b6a56")
	tk.bahan = Lapangan.TANAH
	var tengah := Vector3(0.12, t, -0.05)
	tk.tabung(Vector3.ZERO, tengah * 0.55, 0.27, 0.19, w, sisi)
	tk.tabung(tengah * 0.55, tengah, 0.19, 0.15, w, sisi)
	for q in TAJUK[i][1]:
		if dahan or q == TAJUK[i][1][0]:
			tk.tabung(tengah, (q[0] as Vector3) - Vector3(0, 0.2, 0), 0.13, 0.04, w, maxi(3, sisi - 3))
	return Pemilah.larik(tk.st)

## Rumpun bambu: batang rapat yang merunduk di pucuknya.
static func _bambu(sedang_: bool) -> Array:
	var tk := Tukang.new()
	var dn := Tukang.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in (9 if sedang_ else 18):
		var a := TAU * i / (9.0 if sedang_ else 18.0) + rng.randf() * 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * rng.randf_range(0.2, 0.9)
		var t := rng.randf_range(6.5, 9.0)
		var lalu := p
		for j in 3:
			var u := (j + 1) / 3.0
			var q := p + d * 2.1 * u * u * u + Vector3(0, t * (u - 0.12 * u * u * u), 0)
			tk.tabung(lalu, q, 0.05, 0.04, Color("8c9a4a").lerp(Color("a89a55"), rng.randf()), 3)
			if j > 0:
				for k in (2 if sedang_ else 4):
					var c := lalu.lerp(q, (k + 0.5) / (2.0 if sedang_ else 4.0)) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
					var m := (d + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.6).normalized()
					var x := m.cross(Vector3.UP).normalized() * (1.05 if sedang_ else 0.72)
					var y := m.cross(x) * 0.9
					var g := rng.randf_range(0.6, 1.0)
					var nn := (d + Vector3.UP).normalized()
					dn.lembar(c - x - y, c + x - y, c + x + y, c - x + y, [nn, nn, nn, nn], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], Color(1.0 * g, 1.02 * g, 0.62 * g, 1.0))
			lalu = q
	return [Pemilah.larik(tk.st), Pemilah.larik(dn.st)]

func _pohon_pohon() -> void:
	var lama := [Lapangan._daun, Lapangan._pelepah]
	for i in 3:
		pohon.append([_batang(i, 8, true), _tajuk(i, 170, 0.62), _batang(i, 4, false), _tajuk(i, 46, 1.15), 0, 2.2])
	for i in 2:
		var tk := Tukang.new()
		Lapangan._pelepah = Tukang.new()
		var t := 8.4 + i * 1.3
		Lapangan._kelapa(tk, Vector3.ZERO, t, 0.8 - 1.5 * i)
		var s := Tukang.new()
		s.tabung(Vector3.ZERO, Vector3((0.8 - 1.5 * i) * 0.6, t, 0), 0.16, 0.1, Color("8a7355"), 4)
		pohon.append([_pindah(tk, Transform3D.IDENTITY), _pindah(Lapangan._pelepah, Transform3D.IDENTITY), _pindah(s, Transform3D.IDENTITY), _pelepah_sedang(t, 0.8 - 1.5 * i), 1, 1.2])
	for i in 2:
		var tk := Tukang.new()
		Lapangan._pisang(tk, Vector3.ZERO, 2.4 + 0.3 * i, 7 + i * 5)
		var s := Tukang.new()
		s.tabung(Vector3.ZERO, Vector3(0, 2.3, 0), 0.14, 0.09, Color("7d8a4a"), 4)
		s.bahan = Lapangan.KAIN
		for k in 7:
			var a := TAU * k / 7.0
			var d := Vector3(cos(a), 0, sin(a))
			var sm := Vector3(-d.z, 0, d.x) * 0.34
			var p0 := Vector3(0, 2.3, 0)
			var p1 := p0 + d * 1.0 + Vector3(0, 0.75, 0)
			s.segi(p0 - sm * 0.3, p0 + sm * 0.3, p1 + sm, p1 - sm, Color("6f9a3c"))
			s.segi(p1 - sm, p1 + sm, p1 + d * 0.95 + Vector3(0, -0.7, 0) + sm * 0.2, p1 + d * 0.95 + Vector3(0, -0.7, 0) - sm * 0.2, Color("7fa544"))
		pohon.append([_pindah(tk, Transform3D.IDENTITY), null, _pindah(s, Transform3D.IDENTITY), null, 0, 1.0])
	var bb := _bambu(false)
	var bs := _bambu(true)
	pohon.append([bb[0], bb[1], bs[0], bs[1], 0, 1.6])
	Lapangan._daun = lama[0]
	Lapangan._pelepah = lama[1]

static func _pindah(tk: Tukang, t: Transform3D):
	var a = Pemilah.larik(tk.st)
	if a != null and t != Transform3D.IDENTITY:
		a[Mesh.ARRAY_VERTEX] = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return a

static func _pelepah_sedang(t: float, condong: float):
	var tk := Tukang.new()
	var pucuk := Vector3(condong, t, 0)
	for i in 9:
		var a := TAU * i / 9.0 + condong
		var d := Vector3(cos(a), 0, sin(a))
		var sisi := Vector3(-d.z, 0, d.x) * 0.62
		var p1 := pucuk + d * 1.6 + Vector3(0, 0.1 + 0.4 * sin(i * 1.9), 0)
		var p2 := pucuk + d * 3.0 + Vector3(0, -1.3 + 0.5 * sin(i * 1.9), 0)
		var w := Color(0.78, 0.84, 0.73, 0.5)
		var n := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
		tk.lembar(pucuk - sisi, pucuk + sisi, p1 + sisi, p1 - sisi, n, [Vector2(0, 0), Vector2(0, 1), Vector2(0.5, 1), Vector2(0.5, 0)], w)
		tk.lembar(p1 - sisi, p1 + sisi, p2 + sisi, p2 - sisi, n, [Vector2(0.5, 0), Vector2(0.5, 1), Vector2(1, 1), Vector2(1, 0)], w)
	return Pemilah.larik(tk.st)
