extends RefCounted
## Jalan yang sedang ditempuh satu kendaraan atau pejalan: titik-titik jalan sungguhan (daerah.gd) yang disambung terus
## ke depan, dengan pilihan acak di tiap simpang. Yang menyusurinya bertanya "titik sekian meter di depan ada di mana".

const KIRI := 0.25              # Indonesia berjalan di kiri: seperempat lebar jalan dari garis tengahnya

var d                           # daerah.gd; null = garis lurus yang berhenti di ujungnya
var titik := PackedVector2Array()
var lebar := PackedFloat32Array()      # lebar jalan mulai dari titik itu
var maks := 3                   # kelas jalan paling kecil yang mau dilewati (0 besar .. 4 setapak)
var lewat_inti := false         # di mulut kampung selalu memilih masuk ke Jalan Raya kampung
var tetap := false              # rute yang sudah pasti, tidak disambung
var habis := false
var ekor := 0.0                 # rute pasti: garisnya diteruskan sekian meter lewat tempat berhentinya, supaya setirnya tetap lurus
var putar_balik := false        # di jalan buntu berbalik arah (motor, pejalan kaki)
var k := 0
var u := 0.0
var _r: RandomNumberGenerator
var _jalan := -9
var _simpul := -1

func _init(rng: RandomNumberGenerator) -> void:
	_r = rng

## Mulai di satu jalan, sekian meter dari pangkalnya. balik: dari ujung ke pangkal.
func mulai(daerah, i: int, balik: bool, jarak := 0.0) -> void:
	d = daerah
	titik = d.titik_jalan(i, balik)
	lebar.resize(titik.size())
	lebar.fill(d.lebar_jalan(i))
	_jalan = i
	var g: Vector2i = d.ujung(i)
	_simpul = g.x if balik else g.y
	k = 0
	u = 0.0
	habis = false
	tetap = false
	ekor = 0.0
	_maju(jarak)

## Rute yang sudah jadi (daerah.rute), atau garis lurus.
func pakai(t: PackedVector2Array, l: float) -> void:
	titik = t
	lebar.resize(t.size())
	lebar.fill(l)
	k = 0
	u = 0.0
	tetap = true
	habis = false
	ekor = 0.0

func _ruas(i: int) -> float:
	return titik[i].distance_to(titik[i + 1])

func sisa() -> float:
	var L := -u - ekor
	for i in range(k, titik.size() - 1):
		L += _ruas(i)
	return L

func _maju(ds: float) -> void:
	u += ds
	while k < titik.size() - 1 and u >= _ruas(k):
		if k >= titik.size() - 2 and not _sambung():
			u = _ruas(k)
			habis = true
			return
		u -= _ruas(k)
		k += 1
	if k > 48:
		titik = titik.slice(k - 4)
		lebar = lebar.slice(k - 4)
		k = 4

## Mencocokkan letaknya dengan badan kendaraan yang sebenarnya.
func ikut(p: Vector2) -> void:
	var dekat := 1e12
	var pk := k
	var pu := u
	for i in range(maxi(0, k - 1), mini(titik.size() - 1, k + 6)):
		var q := Geometry2D.get_closest_point_to_segment(p, titik[i], titik[i + 1])
		# dibandingkan dengan lajurnya, bukan garis tengahnya: di jalan buntu perginya dan pulangnya lewat garis yang sama
		var j := (q + kiri((titik[i + 1] - titik[i]).normalized()) * lebar[i] * KIRI).distance_squared_to(p) + (0.0 if i >= k else 4.0)
		if j < dekat - 0.0001:
			dekat = j
			pk = i
			pu = q.distance_to(titik[i])
	k = pk
	u = pu
	if k >= titik.size() - 2:
		if u >= _ruas(k) - 0.05 and not _sambung():
			habis = true

## [titik di tengah jalan, arahnya, lebar jalannya] sekian meter di depan.
func di(jarak: float) -> Array:
	var i := k
	var s := u + jarak
	while true:
		if i >= titik.size() - 1:
			if not _sambung():
				var e := titik.size() - 1
				return [titik[e], (titik[e] - titik[e - 1]).normalized(), lebar[e]]
		var L := _ruas(i)
		if s <= L:
			return [titik[i].lerp(titik[i + 1], s / maxf(L, 0.001)), (titik[i + 1] - titik[i]).normalized(), lebar[i]]
		s -= L
		i += 1
	return []

## Titik di lajur kirinya. kanan: sekian meter ke kanan dari lajurnya, sedang menyalip.
func lajur(jarak: float, lebar_badan := 1.7, kanan := 0.0) -> Vector2:
	var a := di(jarak)
	return a[0] + kiri(a[1]) * (tengah_lajur(a[2], lebar_badan) - kanan)

## Jarak lajur itu dari garis tengah jalan. Motor di jalan lebar lebih ke tepi, supaya mobil bisa lewat.
static func tengah_lajur(lebar_jalan: float, lebar_badan: float) -> float:
	var bagian := 0.36 if lebar_badan < 1.0 and lebar_jalan > 5.0 else KIRI
	return clampf(lebar_jalan * bagian, 0.0, maxf(0.0, lebar_jalan * 0.5 - lebar_badan * 0.5 - 0.15))

static func kiri(arah: Vector2) -> Vector2:
	return Vector2(arah.y, -arah.x)

## Ruas berikutnya di simpang itu, diacak; lebih suka yang lurus dan yang besar. -9: tidak ada.
func _pilih(asal: Vector2, batas: int) -> int:
	var jumlah := 0.0
	var pilih := -9
	for i in d.cabang(_simpul):
		if i == _jalan or i >= 0 and int(d.jalan[i]["kelas"]) > batas:
			continue
		if i == -1 and lewat_inti:
			pilih = i
			break
		var g: Vector2i = d.ujung(i)
		var t: PackedVector2Array = d.titik_jalan(i, g.x != _simpul)
		var lurus := asal.dot((t[1] - t[0]).normalized())
		if lurus < -0.8:
			continue
		var b := 0.6 + 2.4 * maxf(0.0, lurus) + maxf(0.0, 3.0 - (int(d.jalan[i]["kelas"]) if i >= 0 else 1))
		if d.cabang(g.y if g.x == _simpul else g.x).size() < 2:      # buntu
			b *= 0.03
		jumlah += b
		if _r.randf() * jumlah < b:
			pilih = i
	return pilih

func _sambung() -> bool:
	if d == null or tetap or titik.size() < 2:
		return false
	var asal := (titik[-1] - titik[-2]).normalized()
	var pilih := -9
	for batas in [maks, 3] if maks < 3 else [maks]:      # jalan besarnya habis: terpaksa lewat jalan kecil
		pilih = _pilih(asal, batas)
		if pilih != -9:
			break
	if pilih == -9:
		if not putar_balik:
			return false
		pilih = _jalan
	var g: Vector2i = d.ujung(pilih)
	var balik: bool = g.x != _simpul
	var t: PackedVector2Array = d.titik_jalan(pilih, balik)
	lebar[-1] = d.lebar_jalan(pilih)
	for i in range(1, t.size()):
		titik.append(t[i])
		lebar.append(d.lebar_jalan(pilih))
	if titik[-1].distance_squared_to(titik[-2]) < 0.0001:
		titik.remove_at(titik.size() - 1)
		lebar.remove_at(lebar.size() - 1)
	_simpul = g.x if balik else g.y
	_jalan = pilih
	return true
