extends RefCounted
## Peta daerah asli: satu paket .f27 per kecamatan, dibuat tools/daerah/bikin_paket.py dari data terbuka
## (OpenStreetMap, Microsoft, Google, lewat Overture Maps). Isinya letak rumah, jalan, kali, rel, sawah, dan tempat umum.
## Satuannya meter; titik nolnya Lapangan Gang, jadi kampung cerita (denah.gd) menempel pas di jalan yang sungguhan.
##
## Berkas ini cuma membaca dan menjawab pertanyaan. Yang membangun bentuknya hampar.gd, yang mengunduh unduh_daerah.gd.

const BAWAAN := "00.00.27"      # Kampung 27: peta karangan sendiri (tools/daerah/rancang.py), tempat cerita utama
const IKUT := [BAWAAN, "32.15.16"]      # yang ada di dalam game tanpa mengunduh; selebihnya kecamatan tambahan
const GANG := Rect2(-92, -112, 172, 178)      # kampung cerita; di sini peta dibiarkan kosong
const S := 0.25                 # satuan simpanan: seperempat meter
const PER_RUMAH := 9

var kepala := {}
var nama := ""
var sel := 64.0
var jalan := []                 # {kelas, lebar, nama, titik: PackedVector2Array, kotak: Rect2}
var air := []                   # {lebar, titik, kotak}
var rel := []                   # {cepat, titik, kotak}
var kolam := []                 # PackedVector2Array
var tempat := []                # [jenis, nama, Vector2]
var desa := []                  # [nama, Vector2]
var batas := PackedVector2Array()
var kotak := Rect2()
var gambar_petak: Image
var miring := 0.0               # diputar sekian supaya utara yang sebenarnya di atas; dunianya mengikuti Jalan Raya Gang 27
var _petak := PackedByteArray()
var _rumah := PackedByteArray()
var _awal := PackedInt32Array()      # nomor rumah pertama tiap sel
var _g := []                    # [sel, i0, j0, ni, nj]
var _isi := {}                  # sel -> {jalan: [], air: [], rel: [], kolam: []}
var _bintang: AStar2D = null
var _lewat := {}                # pasangan simpul -> nomor jalan
var _ujung: Array[Vector2i] = []      # simpul di pangkal dan ujung tiap jalan
var _cabang := {}               # simpul -> nomor jalan yang bertemu di sana; -1 = Jalan Raya di dalam kampung cerita
var _inti := Vector2i(-1, -1)

var kode := ""                  # kode kecamatannya, misalnya 32.15.16
static var aktif = null         # daerah yang sedang dipakai Jelajah

static func berkas(kode: String) -> String:
	var a := "res://assets/daerah/%s.f27" % kode
	return a if FileAccess.file_exists(a) else "user://daerah/%s.f27" % kode

static func ada(kode: String) -> bool:
	return FileAccess.file_exists(berkas(kode))

## Membaca satu paket. Hasilnya null kalau berkasnya tidak ada atau rusak.
static func buka(kode: String):
	var b := FileAccess.get_file_as_bytes(berkas(kode))
	var d = new()
	d.kode = kode
	return d if d.baca(b) else null

func baca(b: PackedByteArray) -> bool:
	if b.size() < 16 or b.slice(0, 4).get_string_from_ascii() != "F27D":
		return false
	var besar := b.decode_u32(4)
	if besar < 64 or besar > 64 * 1024 * 1024:
		return false
	var m := b.slice(8).decompress(besar, FileAccess.COMPRESSION_DEFLATE)
	if m.size() != besar:
		return false
	var pj := m.decode_u32(0)
	if pj + 4 > besar:
		return false
	var j = JSON.parse_string(m.slice(4, 4 + pj).get_string_from_utf8())
	if not (j is Dictionary) or int(j.get("versi", 0)) != 1:
		return false
	kepala = j
	nama = String(j["nama"])
	var u: Array = j.get("utara", [0, -1])
	miring = Vector2(u[0], u[1]).angle_to(Vector2(0, -1))
	var bagian: Array = j["bagian"]
	var o := 4 + pj
	var potong := []
	for n in bagian:
		if o + int(n) > besar:
			return false
		potong.append(m.slice(o, o + int(n)))
		o += int(n)
	_rumah = potong[0]
	var g: Array = j["sel"]
	sel = float(g[0])
	_g = [sel, int(g[1]), int(g[2]), int(g[3]), int(g[4])]
	_awal.resize(int(g[3]) * int(g[4]) + 1)
	var jumlah := 0
	for i in _awal.size() - 1:
		_awal[i] = jumlah
		jumlah += potong[6].decode_u16(i * 2)
	_awal[-1] = jumlah
	if jumlah * PER_RUMAH != _rumah.size():
		return false
	for r in _garis(potong[1], int(j["jumlah"][1]), 4):
		var a: int = r[0]
		jalan.append({"kelas": potong[1].decode_u8(a), "lebar": potong[1].decode_u8(a + 1) * 0.1, "nama": j["jalan"][potong[1].decode_u16(a + 2)], "titik": r[1], "kotak": r[2]})
	for r in _garis(potong[2], int(j["jumlah"][2]), 2):
		air.append({"lebar": potong[2].decode_u16(r[0]) * 0.1, "titik": r[1], "kotak": r[2]})
	for r in _garis(potong[3], int(j["jumlah"][3]), 2):
		rel.append({"cepat": potong[3].decode_u16(r[0]) == 1, "titik": r[1], "kotak": r[2]})
	for r in _garis(potong[4], int(j["jumlah"][4]), 0):
		kolam.append(r[1])
	_petak = potong[5]
	for t in j["tempat"]:
		tempat.append([t[0], t[1], Vector2(t[2], t[3])])
	for t in j.get("desa", []):
		desa.append([t[0], Vector2(t[1], t[2])])
	for p in j["sudut"]:
		batas.append(Vector2(p[0], p[1]))
	kotak = Rect2(j["batas"][0], j["batas"][1], j["batas"][2] - j["batas"][0], j["batas"][3] - j["batas"][1])
	gambar_petak = Image.create_from_data(int(j["petak"][3]), int(j["petak"][4]), false, Image.FORMAT_R8, _petak)
	_daftar_isi()
	return true

## [letak kepalanya, titik-titiknya, kotaknya] untuk tiap garis.
static func _garis(b: PackedByteArray, n: int, kepala_garis: int) -> Array:
	var h := []
	var o := 0
	for i in n:
		var banyak := b.decode_u16(o + kepala_garis)
		var t := PackedVector2Array()
		t.resize(banyak)
		var q := o + kepala_garis + 2
		var r := Rect2(b.decode_s16(q) * S, b.decode_s16(q + 2) * S, 0, 0)
		for k in banyak:
			var v := Vector2(b.decode_s16(q + k * 4) * S, b.decode_s16(q + k * 4 + 2) * S)
			t[k] = v
			r = r.expand(v)
		h.append([o, t, r])
		o = q + banyak * 4
	return h

func sel_di(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / sel), floori(p.y / sel))

func kotak_sel(k: Vector2i) -> Rect2:
	return Rect2(Vector2(k) * sel, Vector2(sel, sel))

## Garis mana saja yang lewat di tiap sel, dengan sela setengah lebarnya.
func _daftar_isi() -> void:
	for it in [["jalan", jalan], ["air", air], ["rel", rel]]:
		for i in it[1].size():
			var t: PackedVector2Array = it[1][i]["titik"]
			var tepi: float = float(it[1][i].get("lebar", 5.0)) * 0.5 + 2.0
			var sudah := {}
			for k in t.size() - 1:
				var a := t[k]
				var L := a.distance_to(t[k + 1])
				var n := maxi(1, ceili(L / (sel * 0.25)))
				for q in n + 1:
					var p := a.lerp(t[k + 1], float(q) / n)
					var s0 := sel_di(p - Vector2(tepi, tepi))
					var s1 := sel_di(p + Vector2(tepi, tepi))
					for x in range(s0.x, s1.x + 1):
						for y in range(s0.y, s1.y + 1):
							sudah[Vector2i(x, y)] = true
			for s in sudah:
				_masuk(s, it[0], i)
	for i in kolam.size():
		var r := Rect2(kolam[i][0], Vector2.ZERO)
		for p in kolam[i]:
			r = r.expand(p)
		var s0 := sel_di(r.position)
		var s1 := sel_di(r.end)
		for x in range(s0.x, s1.x + 1):
			for y in range(s0.y, s1.y + 1):
				_masuk(Vector2i(x, y), "kolam", i)

func _masuk(s: Vector2i, jenis: String, i: int) -> void:
	if not _isi.has(s):
		_isi[s] = {"jalan": PackedInt32Array(), "air": PackedInt32Array(), "rel": PackedInt32Array(), "kolam": PackedInt32Array()}
	_isi[s][jenis].append(i)

const KOSONG := {"jalan": [], "air": [], "rel": [], "kolam": []}
func isi(s: Vector2i) -> Dictionary:
	return _isi.get(s, KOSONG)

## Rumah di satu sel: [tengah, lebar, dalam, putaran, nomor]. Lebarnya di sisi muka; mukanya menghadap jalan (+z setempat).
func rumah(s: Vector2i) -> Array:
	var i := s.x - int(_g[1])
	var j := s.y - int(_g[2])
	if i < 0 or j < 0 or i >= int(_g[3]) or j >= int(_g[4]):
		return []
	var h := []
	var k := j * int(_g[3]) + i
	for n in range(_awal[k], _awal[k + 1]):
		var o := n * PER_RUMAH
		h.append([Vector2(_rumah.decode_s16(o), _rumah.decode_s16(o + 2)) * S, _rumah.decode_u16(o + 4) * S, _rumah.decode_u16(o + 6) * S, _rumah.decode_u8(o + 8) * TAU / 256.0, n])
	return h

## Banyaknya rumah di satu sel, tanpa membacanya satu per satu.
func banyak_rumah(s: Vector2i) -> int:
	var i := s.x - int(_g[1])
	var j := s.y - int(_g[2])
	if i < 0 or j < 0 or i >= int(_g[3]) or j >= int(_g[4]):
		return 0
	return _awal[j * int(_g[3]) + i + 1] - _awal[j * int(_g[3]) + i]

## Rumah yang melingkupi atau paling dekat dengan satu titik; kosong kalau tidak ada dalam jarak itu.
func rumah_dekat(p: Vector2, jauh := 12.0) -> Array:
	var o := []
	var s := sel_di(p)
	for x in range(s.x - 1, s.x + 2):
		for y in range(s.y - 1, s.y + 2):
			for h in rumah(Vector2i(x, y)):
				var d := _luar(h, p)
				if d < jauh:
					jauh = d
					o = h
	return o

## Jarak satu titik ke dinding rumah; 0 di dalamnya.
static func _luar(h: Array, p: Vector2) -> float:
	var v: Vector2 = (p - (h[0] as Vector2)).rotated(float(h[3]))
	return Vector2(maxf(0.0, absf(v.x) - float(h[1]) * 0.5), maxf(0.0, absf(v.y) - float(h[2]) * 0.5)).length()

## Tempat berdiri di depan rumah: [titik, arah keluar]. Kalau muka rumahnya tertutup rumah lain, dicoba sisi lainnya.
func depan(h: Array) -> Array:
	var pilih := []
	var lega := -1.0
	for i in 4:
		var a: float = float(h[3]) + [0.0, PI * 0.5, -PI * 0.5, PI][i]
		var arah := Vector2(sin(a), cos(a))
		var p: Vector2 = h[0] + arah * (float(h[2] if i in [0, 3] else h[1]) * 0.5 + 1.7)
		var l := 9.0
		for x in range(-1, 2):
			for y in range(-1, 2):
				for q in rumah(sel_di(p) + Vector2i(x, y)):
					if q[4] != h[4]:
						l = minf(l, _luar(q, p))
		if l > 1.2:
			return [p, arah]
		if l > lega:
			lega = l
			pilih = [p, arah]
	return pilih

func jumlah_rumah() -> int:
	return _awal[-1]

## 0 sawah, 1 pekarangan.
func lahan(p: Vector2) -> int:
	var g: Array = kepala["petak"]
	var i := int((p.x - float(g[1])) / float(g[0]))
	var j := int((p.y - float(g[2])) / float(g[0]))
	if i < 0 or j < 0 or i >= int(g[3]) or j >= int(g[4]):
		return 0
	return _petak[j * int(g[3]) + i]

func di_dalam(p: Vector2, sela := 0.0) -> bool:
	return kotak.grow(-sela).has_point(p) and Geometry2D.is_point_in_polygon(p, batas)

## Jalan terdekat dari satu titik: {i, titik, jarak, arah}. Mencari di sel sekitar saja.
func jalan_dekat(p: Vector2, jauh := 60.0, bernama := false, maks := 9) -> Dictionary:
	var pilih := {}
	var dekat := jauh
	var s := sel_di(p)
	var r := ceili(jauh / sel)
	for x in range(s.x - r, s.x + r + 1):
		for y in range(s.y - r, s.y + r + 1):
			for i in isi(Vector2i(x, y))["jalan"]:
				if bernama and String(jalan[i]["nama"]) == "" or int(jalan[i]["kelas"]) > maks:
					continue
				if not (jalan[i]["kotak"] as Rect2).grow(dekat).has_point(p):
					continue
				var t: PackedVector2Array = jalan[i]["titik"]
				for k in t.size() - 1:
					var q := Geometry2D.get_closest_point_to_segment(p, t[k], t[k + 1])
					var d := q.distance_to(p)
					if d < dekat:
						dekat = d
						pilih = {"i": i, "titik": q, "jarak": d, "arah": (t[k + 1] - t[k]).normalized()}
	return pilih

## Mulut kampung cerita di Jalan Raya: barat dan timur.
static func gerbang() -> Array:
	return [Vector2(GANG.position.x, 52), Vector2(GANG.end.x, 52)]

func desa_di(p: Vector2) -> String:
	var pilih := ""
	var dekat := 1e12
	for t in desa:
		var j := p.distance_squared_to(t[1])
		if j < dekat:
			dekat = j
			pilih = t[0]
	return pilih

## Nama tempat umum atau jalan di titik itu, untuk tulisan di bawah radar.
func nama_di(p: Vector2) -> String:
	for t in tempat:
		if p.distance_squared_to(t[2]) < 900.0:
			return t[1]
	var j := jalan_dekat(p, 14.0, true)
	if not j.is_empty():
		return jalan[j["i"]]["nama"]
	var n := desa_di(p) if not desa.is_empty() else nama
	return "Sawah " + n if lahan(p) == 0 else ("Desa " + n if not desa.is_empty() else n)

# ------------------------------------------------------------------ penunjuk jalan
func _susun() -> void:
	_bintang = AStar2D.new()
	var nomor := {}
	for i in jalan.size():
		var t: PackedVector2Array = jalan[i]["titik"]
		var ujung := []
		for p in [t[0], t[-1]]:
			var k := Vector2i((p as Vector2) * 4.0)
			if not nomor.has(k):
				nomor[k] = nomor.size()
				_bintang.add_point(nomor[k], p)
			ujung.append(nomor[k])
			if not _cabang.has(nomor[k]):
				_cabang[nomor[k]] = PackedInt32Array()
			if ujung.size() == 1 or ujung[0] != ujung[1]:
				_cabang[nomor[k]].append(i)
		_ujung.append(Vector2i(ujung[0], ujung[1]))
		if ujung[0] != ujung[1]:
			_bintang.connect_points(ujung[0], ujung[1])
			_lewat[Vector2i(ujung[0], ujung[1])] = i
			_lewat[Vector2i(ujung[1], ujung[0])] = i
	# Jalan Raya di dalam kampung cerita menyambung dua ujungnya
	var g := gerbang()
	var a := _bintang.get_closest_point(g[0])
	var b := _bintang.get_closest_point(g[1])
	if a != b and _bintang.get_point_position(a).distance_to(g[0]) < 30.0 and _bintang.get_point_position(b).distance_to(g[1]) < 30.0:
		_bintang.connect_points(a, b)
		_lewat[Vector2i(a, b)] = -1
		_lewat[Vector2i(b, a)] = -1
		_inti = Vector2i(a, b)
		_cabang[a].append(-1)
		_cabang[b].append(-1)

func ada_inti() -> bool:
	_susun_kalau_perlu()
	return _inti.x >= 0

func _susun_kalau_perlu() -> void:
	if _bintang == null:
		_susun()

func ujung(i: int) -> Vector2i:
	_susun_kalau_perlu()
	return _ujung[i] if i >= 0 else _inti

func cabang(simpul: int) -> PackedInt32Array:
	_susun_kalau_perlu()
	return _cabang.get(simpul, PackedInt32Array())

func titik_jalan(i: int, balik := false) -> PackedVector2Array:
	var t := PackedVector2Array()
	if i >= 0:
		t = jalan[i]["titik"].duplicate()
	else:
		for p in [_bintang.get_point_position(_inti.x), gerbang()[0], gerbang()[1], _bintang.get_point_position(_inti.y)]:
			if t.is_empty() or t[-1].distance_to(p) > 0.5:
				t.append(p)
	if balik:
		t.reverse()
	return t

func lebar_jalan(i: int) -> float:
	return jalan[i]["lebar"] if i >= 0 else 8.6

static func panjang(r: PackedVector2Array) -> float:
	var L := 0.0
	for i in r.size() - 1:
		L += r[i].distance_to(r[i + 1])
	return L

## Sisa satu ruas dari titik di tengahnya sampai salah satu ujungnya.
func _sisa(i: int, q: Vector2, ke_akhir: bool) -> PackedVector2Array:
	var t: PackedVector2Array = jalan[i]["titik"]
	var di := 0
	var dekat := 1e9
	for k in t.size() - 1:
		var d := Geometry2D.get_closest_point_to_segment(q, t[k], t[k + 1]).distance_to(q)
		if d < dekat:
			dekat = d
			di = k
	var h := PackedVector2Array([q])
	if ke_akhir:
		h.append_array(t.slice(di + 1))
	else:
		var balik := t.slice(0, di + 1)
		balik.reverse()
		h.append_array(balik)
	return h

## Jalan terpendek dari a ke b lewat jalan sungguhan. Kosong kalau tidak tersambung.
func rute(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _bintang == null:
		_susun()
	var ja := jalan_dekat(a, 400.0)
	var jb := jalan_dekat(b, 400.0)
	if ja.is_empty() or jb.is_empty() or (ja["i"] == jb["i"] and a.distance_to(b) < 400.0):
		return PackedVector2Array([a, b])
	var baik := PackedVector2Array()
	var pendek := 1e12
	for ua in [true, false]:
		var pa := _sisa(ja["i"], ja["titik"], ua)
		for ub in [true, false]:
			var pb := _sisa(jb["i"], jb["titik"], ub)
			pb.reverse()
			var ia := _bintang.get_closest_point(pa[-1])
			var ib := _bintang.get_closest_point(pb[0])
			var id := _bintang.get_id_path(ia, ib)
			if id.is_empty():
				continue
			var o := PackedVector2Array([a])
			o.append_array(pa)
			for k in id.size() - 1:
				var no: int = _lewat[Vector2i(id[k], id[k + 1])]
				var t: PackedVector2Array = jalan[no]["titik"].duplicate() if no >= 0 else PackedVector2Array([_bintang.get_point_position(id[k]), _bintang.get_point_position(id[k + 1])])
				if t[0].distance_squared_to(o[-1]) > t[-1].distance_squared_to(o[-1]):
					t.reverse()
				o.append_array(t)
			o.append_array(pb)
			o.append(b)
			var L := panjang(o)
			if L < pendek:
				pendek = L
				baik = o
	return baik
