extends RefCounted
## Pemilih gerak: dari tiga menit lebih rekaman orang asli (klip "bebas"), cari bingkai yang jalur ke depannya
## dan letak kakinya paling cocok dengan yang sedang dilakukan pemain. Mulai lari, rem, belok, dan putar balik
## jadi memakai gerak yang memang direkam begitu, bukan satu siklus lari yang diputar-putar.
## Ciri tiap bingkai dihitung tools/bake_gerakan.gd; perpindahan antarpotongan dihaluskan lembut.gd.

const FPS := 30.0
const JARAK := [0.2, 0.4, 0.7]            # detik ke depan, sama dengan 6, 12, 21 bingkai di alat pembuat klip
const BOBOT := [Vector4(3.0, 3.0, 2.4, 2.4), Vector4(1.5, 1.5, 2.4, 2.6), Vector4(3.0, 3.0, 1.6, 2.4),
	Vector4(12.0, 12.0, 12.0, 12.0), Vector4(1.1, 1.1, 14.0, 14.0)]
const SELA := 0.12                         # paling cepat sekian detik sesudah pindah
const LONGGAR := 0.85                      # cabang yang paling banter 15 persen lebih cocok tidak dibuka. Di bawah ini ayunan kaki mulai kasar (tests/ulangan)
const DAUN := 8                            # bingkai per daun pohon pencari
const BEDA_JENIS := 1.2                   # kuda-kuda dipilih saat bertahan, badan tegap saat menyerang
const BEDA_FASE := 9.0                    # pindah ke langkah dengan kaki tumpu yang sama; beda jauh membuat kaki berpapasan di udara
const BEDA_LEBAR := 16.0                   # kaki terbuka melebihi langkah wajar, atau dua-duanya lepas dari lantai, hanya dipilih kalau tidak ada yang lain
const RAPAT := 9.0                         # kuda-kuda di tempat: kaki lebih rapat dari selebar bahu dihindari
const LAYANG := 3.0                        # satu sentimeter melayang seburuk tiga sentimeter kelewat lebar
const LAJU_REKAM := 4.9                    # di atas ini gerak diputar lebih cepat

static var _siap := false
static var _bingkai_cari := -1
static var _batas := PackedInt32Array()
static var _laju := PackedVector3Array()
static var _fase := PackedFloat32Array()
static var _c0 := PackedVector4Array()
static var _c1 := PackedVector4Array()
static var _c2 := PackedVector4Array()
static var _c3 := PackedVector4Array()
static var _c4 := PackedVector4Array()
static var _jenis := PackedByteArray()     # tiap potongan: 1 = kuda-kuda bertahan
static var _klip_ke := PackedInt32Array()
static var _lebar := PackedFloat32Array()    # tiap bingkai: kelebihan bukaan kaki dan tinggi melayangnya sepertiga detik ke depan, meter
static var _rapat := PackedFloat32Array()    # tiap bingkai: jarak samping kedua kaki kurang atau lebih dari kuda-kuda yang wajar, meter
static var _akhir := PackedInt32Array()    # tiap bingkai: bingkai terakhir yang masih boleh diputar dari sini
static var _santai := PackedInt32Array()   # pasangan awal dan akhir rekaman orang berdiri tenang
# pohon pencari, disusun menurut urutan dibuka: anak kiri selalu tepat sesudah induknya
static var _p_lewat := PackedInt32Array()  # tiap cabang: cabang berikutnya kalau yang ini tidak dibuka
static var _p_daun := PackedInt32Array()   # awal isinya di _urut, -1 kalau bukan daun
static var _p_isi := PackedInt32Array()    # banyaknya
static var _pb0 := PackedVector4Array()    # batas bawah dan atas ciri 0, 1, dan 3 di bawah cabang itu
static var _pa0 := PackedVector4Array()
static var _pb1 := PackedVector4Array()
static var _pa1 := PackedVector4Array()
static var _pb3 := PackedVector4Array()
static var _pa3 := PackedVector4Array()
static var _pt := [PackedFloat32Array(), PackedFloat32Array()]     # denda paling ringan di bawah cabang itu, untuk menyerang dan bertahan
static var _urut := PackedInt32Array()     # bingkai menurut urutan daun, dan salinan cirinya supaya dibaca berurutan
static var _u0 := PackedVector4Array()
static var _u1 := PackedVector4Array()
static var _u2 := PackedVector4Array()
static var _u3 := PackedVector4Array()
static var _u4 := PackedVector4Array()
static var _ut := PackedFloat32Array()
static var _uj := PackedByteArray()

var f := 0.0                               # bingkai yang sedang tampil
var rasio := 1.0                           # cepatnya diputar
var segar := true                          # baru datang dari gerak lain: letak kaki lama tidak dihitung
var sigap := 6.0                           # secepat apa badan mengejar kecepatan yang dituju, per detik
var hemat := false                         # jauh atau di luar layar: mencari lebih jarang
var _fase_tuju := -1.0                      # pindah berikutnya harus di fase langkah ini
var _tunggu := 0.0
var _sejak := 0.0
var _niat := Vector2.ZERO
var _yaw := 0.0
var _siaga := false
var _santai_akhir := -1                   # sedang memutar rekaman berdiri tenang sampai bingkai ini
var _santai_lalu := -1
var _selera := PackedFloat32Array()         # beda tiap pemain dan tiap kali berdiri, supaya tidak seragam

static func siapkan(a: Animation) -> void:
	if _siap:
		return
	_siap = true
	_batas = a.get_meta("batas")
	_laju = a.get_meta("laju")
	_fase = a.get_meta("fase")
	_jenis = a.get_meta("jenis")
	var c: Array = a.get_meta("ciri")
	var letak: PackedVector4Array = c[3]
	var tinggi_: PackedVector4Array = c[4]
	_lebar.resize(letak.size())
	_rapat.resize(letak.size())
	for i in letak.size():
		var lebih := 0.0
		var layang := 0.0
		var akhir := mini(i + 10, letak.size())
		for j in range(i, akhir):
			var k3 := letak[j]
			var lj := Vector2(_laju[j].x, _laju[j].y).length()
			lebih = maxf(lebih, Vector2(k3.x - k3.z, k3.y - k3.w).length() - 0.70 - 0.09 * lj)
			layang += maxf(0.0, minf(tinggi_[j].z, tinggi_[j].w) - lerpf(0.052, 0.10, smoothstep(2.2, 4.6, lj)))
		var buka := absf(letak[i].x - letak[i].z)
		_rapat[i] = maxf(0.0, 0.38 - buka) + maxf(0.0, buka - 0.62)
		_lebar[i] = lebih + LAYANG * layang / float(akhir - i)
	var isi := []
	for k in 5:
		var p: PackedVector4Array = c[k]
		p = p.duplicate()
		var w: Vector4 = BOBOT[k]
		for i in p.size():
			p[i] = p[i] * w
		isi.append(p)
	_c0 = isi[0]
	_c1 = isi[1]
	_c2 = isi[2]
	_c3 = isi[3]
	_c4 = isi[4]
	var n := _c0.size()
	_klip_ke.resize(n)
	for k in _batas.size() - 1:
		for i in range(_batas[k], _batas[k + 1]):
			_klip_ke[i] = k
	# ekor potongan tidak boleh dipilih: jalurnya ke depan tidak diketahui
	for k in _batas.size() - 1:
		var ekor := _laju[_batas[k + 1] - 1]
		var buang := 12 if Vector2(ekor.x, ekor.y).length() > 1.5 else 22
		for i in range(maxi(_batas[k + 1] - buang, _batas[k]), _batas[k + 1]):
			_c0[i] = Vector4(900, 900, 900, 900)
	_akhir.resize(n)
	for i in n:
		_akhir[i] = _batas[_klip_ke[i] + 1] - 2
	# gerak tangan yang bukan milik pemain futsal tidak dipilih, dan pemutaran berhenti sebelum sampai ke sana
	var buang_: PackedInt32Array = a.get_meta("buang", PackedInt32Array())
	for q in range(0, buang_.size(), 2):
		for i in range(maxi(buang_[q] - 9, _batas[_klip_ke[buang_[q]]]), buang_[q + 1]):
			_c0[i] = Vector4(900, 900, 900, 900)
		for i in range(_batas[_klip_ke[buang_[q]]], buang_[q]):
			_akhir[i] = mini(_akhir[i], buang_[q] - 1)
	_cari_santai(n)
	_tanam(n)

## Pohon pencari: bingkai yang ciri-cirinya mirip dikumpulkan sedaun, dan tiap cabang tahu batas ciri di bawahnya.
## Cabang yang batasnya saja sudah kalah tidak perlu dibuka, jadi dari sepuluh ribu bingkai cukup puluhan yang dihitung.
static func _tanam(n: int) -> void:
	var isi := PackedInt32Array()
	for i in range(0, n, 2):
		if _c0[i].x < 800.0:
			isi.append(i)
	_belah(isi)

static func _belah(isi: PackedInt32Array) -> void:
	var m := isi.size()
	var b0 := Vector4(INF, INF, INF, INF)
	var a0 := -b0
	var b1 := b0
	var a1 := a0
	var b3 := b0
	var a3 := a0
	var t0 := INF
	var t1 := INF
	for i in isi:
		var t := _lebar[i] * BEDA_LEBAR
		t0 = minf(t0, t + (BEDA_JENIS if _jenis[_klip_ke[i]] != 0 else 0.0))
		t1 = minf(t1, t + (BEDA_JENIS if _jenis[_klip_ke[i]] != 1 else 0.0))
		b0 = b0.min(_c0[i])
		a0 = a0.max(_c0[i])
		b1 = b1.min(_c1[i])
		a1 = a1.max(_c1[i])
		b3 = b3.min(_c3[i])
		a3 = a3.max(_c3[i])
	var ini := _p_lewat.size()
	_p_lewat.append(0)
	_p_daun.append(-1)
	_pb0.append(b0)
	_pa0.append(a0)
	_pb1.append(b1)
	_pa1.append(a1)
	_pb3.append(b3)
	_pa3.append(a3)
	_pt[0].append(t0)
	_pt[1].append(t1)
	if m <= DAUN:
		_p_daun[ini] = _urut.size()
		for i in isi:
			_urut.append(i)
			_u0.append(_c0[i])
			_u1.append(_c1[i])
			_u2.append(_c2[i])
			_u3.append(_c3[i])
			_u4.append(_c4[i])
			_ut.append(_lebar[i] * BEDA_LEBAR)
			_uj.append(_jenis[_klip_ke[i]])
		_p_lewat[ini] = _p_lewat.size()
		_p_isi.resize(_p_lewat.size())
		_p_isi[ini] = m
		return
	# dibelah di ciri yang paling melebar
	var lebar := [a0 - b0, a1 - b1, a3 - b3]
	var k := 0
	for j in 3:
		if lebar[j][lebar[j].max_axis_index()] > lebar[k][lebar[k].max_axis_index()]:
			k = j
	var sumbu: int = lebar[k].max_axis_index()
	var sumber: PackedVector4Array = [_c0, _c1, _c3][k]
	var u := PackedVector2Array()
	for i in isi:
		u.append(Vector2(sumber[i][sumbu], i))
	u.sort()
	var kiri := PackedInt32Array()
	var kanan := PackedInt32Array()
	for j in m:
		if j < m / 2:
			kiri.append(int(u[j].y))
		else:
			kanan.append(int(u[j].y))
	_belah(kiri)
	_belah(kanan)
	_p_lewat[ini] = _p_lewat.size()
	_p_isi.resize(_p_lewat.size())

static func _cari_santai(n: int) -> void:
	var mulai := -1
	for i in n + 1:
		var l := _laju[i] if i < n else Vector3(9, 9, 9)
		var tenang: bool = i < n and Vector2(l.x, l.y).length() < 0.24 and absf(l.z) < 0.55 and _jenis[_klip_ke[i]] == 0 and i < _akhir[i]
		if tenang and mulai >= 0 and _klip_ke[i] != _klip_ke[mulai]:
			tenang = false
		if tenang and mulai < 0:
			mulai = i
		elif not tenang and mulai >= 0:
			if i - mulai >= 75:
				_santai.append(mulai)
				_santai.append(i - 1)
			mulai = -1

## Berdiri: rekaman tenang yang letak kakinya paling dekat dengan yang sekarang, bergantian supaya tidak itu-itu saja.
func _pilih_santai() -> int:
	var ini := int(f)
	var terbaik := INF
	var hasil := -1
	var milik := -1
	for q in range(0, _santai.size(), 2):
		var malas := randf() * 1.2 + (4.0 if q == _santai_lalu else 0.0)
		for i in range(_santai[q], _santai[q + 1] - 60, 5):
			var c := (_c3[i] - _c3[ini]).length_squared() + (_c4[i] - _c4[ini]).length_squared() * 0.3 + malas
			if c < terbaik:
				terbaik = c
				hasil = i
				milik = q
	if hasil >= 0:
		_santai_lalu = milik
		_santai_akhir = _santai[milik + 1]
	return hasil

## Sesudah klip lain (menendang) selesai: langkah lari disambung mulai dari fase ini, bukan dari fase yang diam-diam berjalan di baliknya.
func sambung(fase_: float) -> void:
	_fase_tuju = fase_
	segar = true

func detik() -> float:
	return f / FPS

func fase() -> float:
	var i := int(f)
	var a := _fase[i]
	return fposmod(a + wrapf(_fase[mini(i + 1, _fase.size() - 1)] - a, -0.5, 0.5) * (f - i), 1.0)

## Laju rekaman di bingkai ini, m/s.
func laju() -> float:
	var v := _laju[int(f)]
	return Vector2(v.x, v.y).length()

## Maju satu langkah waktu. Semua di ruang badan (x kiri, y maju): v kecepatan sekarang, niat kecepatan yang dituju,
## yaw belokan yang dituju dalam radian (positif ke kiri), putar laju belok sekarang.
## Hasil true berarti pindah potongan, dan peralihannya harus dihaluskan.
func langkah(dt: float, v: Vector2, niat: Vector2, yaw: float, putar: float, siaga: bool, hadap := 0.0) -> bool:
	var s := v.length()
	var tuju := 1.0
	if s > 0.5:
		tuju = clampf(s / maxf(laju(), 0.6), 0.8, 1.9)
	rasio = lerpf(rasio, tuju, 1.0 - exp(-dt * 12.0))
	f += dt * FPS * rasio
	var ujung := float(_akhir[clampi(int(f - dt * FPS * rasio), 0, _akhir.size() - 1)])
	var habis := f >= ujung
	f = minf(f, ujung)
	_tunggu -= dt
	_sejak += dt
	# berdiri tenang diputar sampai habis: orang yang menunggu tidak mengganti pose dua kali sedetik
	var berdiri := s < 0.2 and niat.length() < 0.2 and not siaga and absf(putar) < 0.5 and absf(yaw) < 0.5
	if berdiri and not segar:
		if f < _santai_akhir:
			return false
		if (habis or laju() < 0.35) and _sejak > SELA:
			var j := _pilih_santai()
			if j >= 0:
				var jauh := absf(j - f) >= 5.0
				if jauh:
					f = j
					_sejak = 0.0
				_niat = niat.rotated(-hadap)
				_yaw = yaw + hadap
				_siaga = false
				return jauh
	else:
		_santai_akhir = -1
	# dibandingkan di ruang lapangan: badan yang sedang berputar ke arah yang sama bukan niat baru
	var niat_l := niat.rotated(-hadap)
	var berubah := niat_l.distance_to(_niat) > 1.4 or absf(angle_difference(yaw + hadap, _yaw)) > 0.6
	# kaki dan badan berselisih laju, misalnya badan sudah berhenti tetapi kaki masih berlari: segera cari yang cocok
	var lk := laju()
	var meleset := (s < 0.4 and lk > 0.8) or (s < 0.2 and niat.length() < 0.2 and lk > 0.32) or (s > 1.0 and absf(s / maxf(0.1, lk * rasio) - 1.0) > 0.45)
	if not (habis or segar or _tunggu <= 0.0 or ((berubah or meleset) and _sejak > SELA) or siaga != _siaga):
		return false
	# satu pencarian biasa tiap bingkai: sepuluh pemain yang mencari berbarengan terasa sebagai sendatan
	var b := Engine.get_process_frames()
	if b == _bingkai_cari and not segar and not habis:
		return false
	_bingkai_cari = b
	_tunggu = (0.28 if s > 0.5 or niat.length() > 0.5 else (0.4 if absf(putar) > 0.4 else 1.3)) * (1.8 if hemat else 1.0)
	_niat = niat_l
	_yaw = yaw + hadap
	_siaga = siaga
	var i := _cari(v, niat, yaw, putar, habis or meleset, 1 if siaga else 0)
	segar = false
	if i < 0 or absf(i - f) < 5.0:
		return false
	f = i
	_sejak = 0.0
	return true

func _cari(v: Vector2, niat: Vector2, yaw: float, putar: float, paksa: bool, siaga: int) -> int:
	# laju dan gertakan yang lebih kencang dari rekaman dicari sebagai gerak yang sama tetapi diputar lebih cepat
	var r := clampf(maxf(maxf(v.length(), niat.length()) / LAJU_REKAM, 1.0 + 0.07 * v.distance_to(niat)), 1.0, 1.7)
	var h := PackedVector3Array()
	for d in JARAK:
		var t: float = d / r
		var l := exp(-sigap * t)
		var p := niat * t + (v - niat) * (1.0 - l) / sigap
		h.append(Vector3(p.x, p.y, yaw * (1.0 - exp(-7.0 * t))))
	var q0: Vector4 = Vector4(h[1].x, h[1].y, h[2].x, h[2].y) * BOBOT[0]
	var q1: Vector4 = Vector4(v.x / r, v.y / r, h[1].z, h[2].z) * BOBOT[1]
	var q2: Vector4 = Vector4(h[0].x, h[0].y, h[0].z, clampf(putar / r, -4.0, 4.0) * 0.1) * BOBOT[2]
	var ini := int(f)
	var diam := v.length() < 0.25 and niat.length() < 0.25
	var rapat := RAPAT if diam and siaga == 1 else 0.0
	var q3 := _c3[ini]
	var q4 := _c4[ini]
	var kaki := 0.0 if segar else 1.0
	var terbaik := INF
	var hasil := -1
	if not segar and not paksa and _c0[ini].x < 800.0:
		# tetap di potongan sekarang kecuali yang lain jelas lebih cocok
		terbaik = ((_c0[ini] - q0).length_squared() + (_c1[ini] - q1).length_squared() + (_c2[ini] - q2).length_squared()) * 0.6 - 0.2 + (BEDA_JENIS if _jenis[_klip_ke[ini]] != siaga else 0.0) + _lebar[ini] * BEDA_LEBAR + _rapat[ini] * rapat
	var fase_ini := _fase[ini]
	var bobot_fase := 0.0 if segar else BEDA_FASE * smoothstep(0.8, 2.0, v.length())
	if _fase_tuju >= 0.0:
		fase_ini = _fase_tuju
		bobot_fase = BEDA_FASE * 2.0
		_fase_tuju = -1.0
	if diam and (paksa or _selera.is_empty()):
		_selera.resize(_jenis.size())
		for k in _selera.size():
			_selera[k] = randf() * 1.6
	# jalan pertama langsung turun ke daun terdekat, supaya sejak awal sudah ada yang bagus dan cabang lain cepat gugur
	var pt: PackedFloat32Array = _pt[siaga]
	var longgar := 0.5 if hemat else LONGGAR
	var x := 0
	var cabang := _p_lewat.size()
	while _p_daun[x] < 0:
		var y := _p_lewat[x + 1]
		x = x + 1 if _jauh(x + 1, q0, q1, q3, kaki) <= _jauh(y, q0, q1, q3, kaki) else y
	var dulu := x
	var j := dulu
	x = 0
	while true:
		if j < 0:
			# cabang berikutnya yang masih mungkin menang
			while x < cabang:
				var alas := (q0.clamp(_pb0[x], _pa0[x]) - q0).length_squared() + pt[x]
				if alas < terbaik * longgar:
					alas += (q1.clamp(_pb1[x], _pa1[x]) - q1).length_squared()
					if alas < terbaik * longgar and (kaki == 0.0 or alas + (q3.clamp(_pb3[x], _pa3[x]) - q3).length_squared() < terbaik * longgar):
						if _p_daun[x] >= 0 and x != dulu:
							break
						x += 1
						continue
				x = _p_lewat[x]
			if x >= cabang:
				break
			j = x
			x += 1
		for i in range(_p_daun[j], _p_daun[j] + _p_isi[j]):
			var c := (_u0[i] - q0).length_squared() + _ut[i]
			if c >= terbaik:
				continue
			c += (_u1[i] - q1).length_squared()
			if c >= terbaik:
				continue
			c += (_u2[i] - q2).length_squared()
			if kaki > 0.0:
				if c >= terbaik:
					continue
				c += (_u3[i] - q3).length_squared() + (_u4[i] - q4).length_squared()
			if _uj[i] != siaga:
				c += BEDA_JENIS
			if c >= terbaik:
				continue
			var asli := _urut[i]
			if bobot_fase > 0.0:
				c += maxf(absf(wrapf(_fase[asli] - fase_ini, -0.5, 0.5)) - 0.05, 0.0) * bobot_fase
			if rapat > 0.0:
				c += _rapat[asli] * rapat
			if diam:
				c += _selera[_klip_ke[asli]]
			if c < terbaik:
				terbaik = c
				hasil = asli
		j = -1
	return hasil

static func _jauh(x: int, q0: Vector4, q1: Vector4, q3: Vector4, kaki: float) -> float:
	return (q0.clamp(_pb0[x], _pa0[x]) - q0).length_squared() + (q1.clamp(_pb1[x], _pa1[x]) - q1).length_squared() \
		+ (q3.clamp(_pb3[x], _pa3[x]) - q3).length_squared() * kaki
