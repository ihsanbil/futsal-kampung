extends RefCounted
## Denah Jelajah Kampung. Satu sumber untuk bangunannya (desa.gd), radar dan peta besar (peta.gd), dan penunjuk jalan.
## Satuan meter. Vector2.x = x dunia (timur), Vector2.y = z dunia (selatan). Lapangan gang di titik nol.

const Daerah = preload("res://scripts/daerah.gd")
const BATAS := Rect2(-84, -108, 154, 167)      # yang bisa didatangi kalau peta daerahnya tidak ada
const GAMBAR := Rect2(-128, -128, 240, 240)    # yang digambar di peta

## [nama, dari, ke, lebar, bahan]. "ada": sudah dibangun kampung.gd dan field.gd.
const JALAN := [
	["Gang 27", Vector2(-66.6, 7), Vector2(-24.4, 7), 4.4, "ada"],
	["Gang 27", Vector2(24.4, 7), Vector2(66, 7), 4.4, "beton"],
	["Gang Mangga", Vector2(-54.9, -28), Vector2(66, -28), 3.6, "beton"],
	["Gang Melati", Vector2(-80, 28), Vector2(66, 28), 3.6, "beton"],
	["Gang Kenanga", Vector2(-54.9, -50), Vector2(-54.9, 4.6), 3.0, "beton"],
	["Gang Sempit", Vector2(-46.2, 9.4), Vector2(-46.2, 28), 1.7, "beton"],
	["Gang Pasar", Vector2(-4, 28), Vector2(-4, 47.5), 3.6, "beton"],
	["Jalan Pinggir Kali", Vector2(-80, -50), Vector2(66, -50), 4.4, "beton"],
	["Jalan Cempaka", Vector2(-80, -50), Vector2(-80, 47.5), 5.0, "beton"],
	["Jalan Balai Warga", Vector2(66, -50), Vector2(66, 47.5), 5.0, "beton"],
	["Jalan Jembatan", Vector2(4, -28), Vector2(4, -54.4), 3.6, "beton"],
	["Jembatan Kali", Vector2(4, -54.4), Vector2(4, -70), 3.0, "kayu"],
	["Jalan Raya", Vector2(-170, 52), Vector2(170, 52), 9.0, "aspal"],
	["Sawah", Vector2(4, -70), Vector2(4, -104), 1.8, "tanah"],
	["Sawah", Vector2(-52, -84), Vector2(56, -84), 1.5, "tanah"],
]
const KALI := Rect2(-170, -68, 340, 12)
const SAWAH := Rect2(-54, -106, 112, 36)
const LEBAR_RUMAH := 7.2
const DALAM_RUMAH := 5.4

## Arah hadap: 0 selatan (+z), 1 timur (+x), 2 utara, 3 barat.
## [sumbu, dari, sampai, garis tengah rumah, hadap, jarak pilihan]
const DERET := [
	["x", -52.5, 1.2, -34.2, 0], ["x", 6.8, 62.5, -34.2, 0],
	["x", -76.5, -57.2, -43.3, 2], ["x", -52.5, 1.2, -43.3, 2], ["x", 6.8, 62.5, -43.3, 2],
	["x", -52.5, -36.0, -21.8, 2],
	["z", -39.5, -0.6, -73.2, 3], ["z", -39.5, -4.2, -60.7, 1], ["z", -18.8, -11.0, -49.1, 3],
	["z", -52.0, 47.0, -86.8, 1], ["z", -52.0, 47.0, 72.8, 3],
	["x", -76.5, -47.8, 21.8, 0], ["x", -44.6, -36.4, 21.8, 0], ["x", 36.4, 62.5, 21.8, 0],
	["x", -76.5, -6.8, 34.2, 2], ["x", -1.2, 62.5, 34.2, 2],
	["x", -76.5, -6.8, 42.6, 0], ["x", -1.2, 62.5, 42.6, 0],
	["x", 36.8, 46.2, 13.7, 2],
	["x", -152.0, 152.0, 61.4, 2], ["x", -152.0, -90.5, 42.6, 0], ["x", 76.5, 152.0, 42.6, 0],
]

## Tempat yang ada gunanya: [kunci, nama, ikon di peta, titik di depannya, tengah bangunan, ukuran, hadap].
## Rumah biasa yang tertindih bangunannya tidak dibangun.
const TEMPAT := [
	["rumah", "Rumahmu", "rumah", Vector2(-63.4, 7), Vector2(-72.4, 7), Vector2(9.0, 6.0), 1],
	["lapangan", "Lapangan Gang", "bola", Vector2(-20.4, 7), Vector2(0, 0), Vector2(0, 0), 0],
	["warung", "Warung Mak Yati", "es", Vector2(-10.8, 30.4), Vector2(-10.8, 34.4), Vector2(7.6, 5.4), 2],
	["pos", "Pos Ronda", "perisai", Vector2(-72.4, 30.4), Vector2(-72.4, 33.6), Vector2(5.0, 5.0), 2],
	["bengkel", "Bengkel Sepeda Jaya", "sepeda", Vector2(-10.8, 46.2), Vector2(-10.8, 42.6), Vector2(7.8, 5.4), 0],
	["toko", "Toko Olahraga Bintang", "sepatu", Vector2(2.9, 46.2), Vector2(2.9, 42.6), Vector2(7.8, 5.4), 0],
	["pasar", "Pasar Melati", "belanja", Vector2(23.0, 46.4), Vector2(23.0, 41.8), Vector2(24.0, 8.0), 0],
	["dealer", "Melati Motor", "motor", Vector2(46.0, 46.4), Vector2(46.0, 42.0), Vector2(14.0, 6.6), 0],
	["sekolah", "SDN 27", "buku", Vector2(50.0, 4.0), Vector2(50.0, -20.4), Vector2(24.0, 6.6), 0],
	["balai", "Balai Warga", "piala", Vector2(55.6, 9.8), Vector2(55.6, 14.6), Vector2(12.0, 6.6), 2],
	["musholla", "Musholla Al-Ikhlas", "kubah", Vector2(-56.6, -21.8), Vector2(-61.6, -21.8), Vector2(8.6, 7.6), 1],
	["halte", "Pangkalan Angkot", "angkot", Vector2(-20.5, 47.0), Vector2(-20.5, 46.6), Vector2(0, 0), 0],
	["kebun", "Kebun Pak Darmo", "ayam", Vector2(-52.4, -7.4), Vector2(-42.4, -10.6), Vector2(0, 0), 3],
	["saung", "Saung Sawah", "sawah", Vector2(6.8, -84), Vector2(10.4, -87.4), Vector2(3.4, 3.4), 0],
]

## Gerobak, pohon, dan perabot karya chalidade di gang utama: [nama, tengah tapaknya, hadap]. Letaknya sudah dicari yang kosong.
const LAPAK := [
	["bakso", Vector2(-29.0, 57.1), 2], ["gorengan", Vector2(13.0, 57.1), 2], ["sepeda_kopi", Vector2(-52.0, 57.1), 2], ["es_teh", Vector2(45.0, 0.0), 0], ["gorengan", Vector2(60.0, 2.0), 3],
	["sepeda_kopi", Vector2(28.5, 11.4), 3], ["bakso", Vector2(37.0, 2.0), 1], ["bensin", Vector2(-38.0, 46.6), 0], ["angkringan", Vector2(-68.5, 0.0), 1], ["payung", Vector2(56.5, 0.0), 0],
	["toren_menara", Vector2(-32.5, -38.7), 0], ["toren_menara", Vector2(44.5, -38.7), 0], ["toren_menara", Vector2(-40.0, 38.5), 0], ["toren", Vector2(9.5, 38.4), 0], ["sumur", Vector2(-66.0, -38.2), 0], ["sumur", Vector2(26.0, -38.7), 0],
	["pohon_mangga", Vector2(51.5, 0.0), 0], ["pohon_nangka", Vector2(-67.5, -21.0), 1], ["pohon_pepaya", Vector2(-50.0, -4.5), 0], ["pohon_pepaya", Vector2(58.0, -10.0), 2],
]

static var _rumah := []
static var _rumah_luas := false

## Dengan peta daerah, kampung ini berhenti di tepi Daerah.GANG; selebihnya jalan, kali, dan rumah yang sungguhan.
static func luas() -> bool:
	return Daerah.aktif != null

static func batas() -> Rect2:
	return Daerah.aktif.kotak.grow(-12.0) if luas() else BATAS

static func kali() -> Rect2:
	return Rect2(Daerah.GANG.position.x, KALI.position.y, Daerah.GANG.size.x, KALI.size.y) if luas() else KALI

static func di_kampung(p: Vector2, sela := 0.0) -> bool:
	return not luas() or Daerah.GANG.grow(-sela).has_point(p)

## JALAN, dengan Jalan Raya dipotong di tepi kampung kalau di luarnya sudah ada jalan sungguhan.
static func jalan() -> Array:
	if not luas():
		return JALAN
	var o := []
	for j in JALAN:
		if j[4] == "aspal":
			j = j.duplicate()
			j[1] = Vector2(Daerah.GANG.position.x, j[1].y)
			j[2] = Vector2(Daerah.GANG.end.x, j[2].y)
		o.append(j)
	return o

## Semua rumah: [tengah, hadap, nomor bentuk]. Urutannya selalu sama.
static func rumah() -> Array:
	if not _rumah.is_empty() and _rumah_luas == luas():
		return _rumah
	_rumah = []
	_rumah_luas = luas()
	var no := 0
	for d in DERET:
		var n := maxi(1, roundi((float(d[2]) - float(d[1])) / 8.4))
		var jarak := (float(d[2]) - float(d[1])) / n
		for i in n:
			var s: float = float(d[1]) + (i + 0.5) * jarak
			var p := Vector2(s, d[3]) if d[0] == "x" else Vector2(d[3], s)
			no += 1
			if not _tertindih(p, d[4]) and di_kampung(p, 3.4):
				_rumah.append([p, d[4], (no * 5 + no / 3) % 8])
	return _rumah

static func kotak(tengah: Vector2, lebar: float, dalam: float, hadap: int) -> Rect2:
	var u := Vector2(lebar, dalam) if hadap % 2 == 0 else Vector2(dalam, lebar)
	return Rect2(tengah - u * 0.5, u)

static func _tertindih(p: Vector2, hadap: int) -> bool:
	var r := kotak(p, LEBAR_RUMAH + 0.4, DALAM_RUMAH, hadap)
	for t in TEMPAT:
		if (t[5] as Vector2).x > 0.0 and r.intersects(kotak(t[4], t[5].x, t[5].y, t[6])):
			return true
	return false

static func tempat(k: String) -> Array:
	for t in TEMPAT:
		if t[0] == k:
			return t
	return []

## Nama jalan atau tempat di titik itu, untuk tulisan di bawah radar.
static func nama_di(p: Vector2) -> String:
	if not di_kampung(p):
		return Daerah.aktif.nama_di(p)
	if absf(p.x) < 24.4 and absf(p.y) < 13.0:
		return "Lapangan Gang"
	if Rect2(36.5, -16.6, 27.0, 20.0).has_point(p):
		return "Halaman SDN 27"
	if Rect2(-51.6, -11.0, 15.4, 7.6).has_point(p) or Rect2(-46.0, -18.6, 9.8, 15.2).has_point(p):
		return "Kebun Pak Darmo"
	var pilih := ""
	var dekat := 9.0
	for j in JALAN:
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, j[1], j[2])) - float(j[3]) * 0.5
		if d < dekat:
			dekat = d
			pilih = j[0]
	return pilih

# ------------------------------------------------------------------ penunjuk jalan
static var _bintang: AStar2D = null
static var _ruas := []           # [titik a, titik b, nomor a, nomor b]

## Jaringan jalan: tiap persimpangan jadi satu titik.
static func _susun() -> void:
	_bintang = AStar2D.new()
	_ruas = []
	var garis := []
	for j in JALAN:
		garis.append([j[1], j[2]])
	garis.append([Vector2(-24.4, 7), Vector2(24.4, 7)])      # menyeberang lapangan
	garis.append([Vector2(-54.9, 4.6), Vector2(-54.9, 7)])
	garis.append([Vector2(-46.2, 7), Vector2(-46.2, 9.4)])
	for x in [-80.0, -4.0, 66.0]:
		garis.append([Vector2(x, 47.5), Vector2(x, 52)])
	for i in garis.size():
		var a: Vector2 = garis[i][0]
		var b: Vector2 = garis[i][1]
		var t := [0.0, 1.0]
		for k in garis.size():
			if k == i:
				continue
			var c: Vector2 = garis[k][0]
			var d: Vector2 = garis[k][1]
			for q in [c, d]:
				var w: Vector2 = Geometry2D.get_closest_point_to_segment(q, a, b)
				if w.distance_to(q) < 0.3:
					t.append(a.distance_to(w) / a.distance_to(b))
			var s = Geometry2D.segment_intersects_segment(a, b, c, d)
			if s != null:
				t.append(a.distance_to(s) / a.distance_to(b))
		t.sort()
		var lama := -1
		for u in t:
			var id := _titik(a.lerp(b, u))
			if lama >= 0 and id != lama:
				_bintang.connect_points(lama, id)
				_ruas.append([_bintang.get_point_position(lama), _bintang.get_point_position(id), lama, id])
			lama = id

static func _titik(p: Vector2) -> int:
	for id in _bintang.get_point_ids():
		if _bintang.get_point_position(id).distance_to(p) < 0.4:
			return id
	var baru := _bintang.get_available_point_id()
	_bintang.add_point(baru, p)
	return baru

static func _ruas_dekat(p: Vector2) -> Array:
	var pilih := []
	var dekat := 1e9
	for r in _ruas:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, r[0], r[1])
		if q.distance_to(p) < dekat:
			dekat = q.distance_to(p)
			pilih = [q, r]
	return pilih

## Jalan terpendek dari a ke b. Keluar-masuk kampung selalu lewat Jalan Raya, barat atau timur.
static func rute(a: Vector2, b: Vector2) -> PackedVector2Array:
	var da := di_kampung(a)
	var db := di_kampung(b)
	if da and db:
		return _rute_kampung(a, b)
	if not da and not db:
		return Daerah.aktif.rute(a, b)
	var baik := PackedVector2Array()
	for g in Daerah.gerbang():
		var o: PackedVector2Array = _rute_kampung(a, g) if da else Daerah.aktif.rute(a, g)
		o.append_array(Daerah.aktif.rute(g, b) if da else _rute_kampung(g, b))
		if baik.is_empty() or panjang(o) < panjang(baik):
			baik = o
	return baik

static func _rute_kampung(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _bintang == null:
		_susun()
	var ra := _ruas_dekat(a)
	var rb := _ruas_dekat(b)
	if ra[1] == rb[1] or a.distance_to(b) < 6.0:
		return PackedVector2Array([a, b]) if a.distance_to(b) < 6.0 else PackedVector2Array([a, ra[0], rb[0], b])
	var baik := PackedVector2Array()
	var pendek := 1e9
	for i in [2, 3]:
		for k in [2, 3]:
			var j := _bintang.get_point_path(ra[1][i], rb[1][k])
			if j.is_empty():
				continue
			var o := PackedVector2Array([a, ra[0]])
			o.append_array(j)
			o.append(rb[0])
			o.append(b)
			var L := panjang(o)
			if L < pendek:
				pendek = L
				baik = o
	return baik

static func panjang(r: PackedVector2Array) -> float:
	var L := 0.0
	for i in r.size() - 1:
		L += r[i].distance_to(r[i + 1])
	return L
