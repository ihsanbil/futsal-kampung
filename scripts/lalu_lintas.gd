extends Node3D
## Kehidupan di luar Gang 27: angkot dan pikap di jalan sungguhan, pengendara motor, pejalan kaki, petani, tetangga yang
## mengobrol di depan rumah, dan anak-anak. Orangnya hanya beberapa; yang sudah jauh tertinggal pindah ke depan pemain,
## selalu di luar jangkauan pandang, jadi satu kecamatan terasa berpenghuni tanpa memberatkan HP.

const Jalur = preload("res://scripts/jalur.gd")
const Tetangga = preload("res://scripts/tetangga.gd")
const Motor = preload("res://scripts/motor.gd")
const Topi = preload("res://scripts/topi.gd")
const WargaLuar = preload("res://scripts/warga_luar.gd")
const Daerah = preload("res://scripts/daerah.gd")
const JAUH := [58.0, 72.0, 92.0]            # orang di luar gang digambar sampai sejauh ini
const JAUH_MOTOR := [85.0, 105.0, 125.0]
const PERAN := [["motor", "jalan", "rumah", "rumah", "petani", "motor"], ["motor", "jalan", "rumah", "rumah", "petani", "motor", "anak", "anak"],
	["motor", "jalan", "rumah", "rumah", "petani", "motor", "anak", "anak", "jalan", "motor", "petani"]]
const WARNA_MOTOR := [Color("c22a2e"), Color("2a5d9c"), Color("e8e6df"), Color("23262b"), Color("d99a22")]

var g                           # jelajah.gd
var d                           # daerah.gd
var orang := []
var mobil := []                 # kendaraan.gd, termasuk yang dibuat ramai.gd
var _r := RandomNumberGenerator.new()
var _t := 0.0
var _giliran := 0
var _lalu := Vector2.INF
var _arah := Vector2.ZERO       # ke mana pemain sedang pergi

func siap(jelajah, daerah) -> void:
	g = jelajah
	d = daerah
	_r.randomize()
	d.ada_inti()
	mobil = g.ramai.akar.get_children().filter(func(n) -> bool: return n.has_method("_acak"))
	for m in mobil:
		m.lain = mobil
		m.jalur = Jalur.new(_r)
		m.jalur.maks = 2
	for i in mobil.size():
		if i < 2 and d.ada_inti():      # angkot selalu ada di sekitar Jalan Raya kampung
			_masuk_inti(mobil[i], 90.0, i == 0)
		else:
			_tempatkan_mobil(mobil[i], 60.0)
	var hitung := {}
	for peran in PERAN[Settings.quality]:
		var n: int = hitung.get(peran, 0)
		hitung[peran] = n + 1
		_orang(peran, n)
	var rumahan := orang.filter(func(p) -> bool: return p.get_meta("peran") == "rumah")
	for i in range(0, rumahan.size() - 1, 2):
		rumahan[i].teman = rumahan[i + 1]
		rumahan[i + 1].teman = rumahan[i]
	for p in orang:
		_tempatkan(p, true)

func _orang(peran: String, i: int) -> void:
	var o: Dictionary = WargaLuar.orang(peran, i + {"jalan": 0, "rumah": 4, "petani": 8, "motor": 12, "anak": 0}[peran], _r)
	var p = Tetangga.new()
	g.add_child(p)
	p.siap_warga(g, o["baju"], 101 + orang.size() * 13)
	p.batas = Vector2(1e5, 1e5)
	p.nama = o["nama"]
	p.jenis = {"jalan": "susur", "rumah": "tetangga", "petani": "petani", "motor": "motor", "anak": "anak"}[peran]
	p.sapaan = o["sapaan"]
	p.obrolan = o["obrolan"]
	p.set_meta("peran", peran)
	p.jauh_tampak = (JAUH_MOTOR if peran == "motor" else JAUH)[Settings.quality]
	if peran == "petani":
		Topi.caping(p.model)
	elif peran == "motor":
		if not o["baju"].get("tudung", false):
			Topi.helm(p.model, Topi.HELM[i % Topi.HELM.size()])
		var m = Motor.new()
		g.add_child(m)
		if i % 3 == 1:
			m.siap(WARNA_MOTOR[(i * 2 + 1) % WARNA_MOTOR.size()])
		else:
			m.siap_bebek(i + 1)
		m.naiki(p)
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	orang.append(p)

static func _dua(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func pemain() -> Vector2:
	return _dua(g.badan().global_position)

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.12 or g.laga != null:
		return
	_t = 0.0
	var aku := pemain()
	if _lalu != Vector2.INF and aku.distance_squared_to(_lalu) < 100.0:
		_arah = _arah.lerp((aku - _lalu) / 0.12, 0.2)
	_lalu = aku
	# di tengah kampung sudah ada warganya sendiri; yang di luar pagar tidak perlu digambar
	var dalam: bool = Daerah.GANG.grow(-14.0).has_point(aku)
	for p in orang:
		if p.jenis != "motor":
			p.jauh_tampak = 34.0 if dalam else JAUH[Settings.quality]
	# satu orang dan satu mobil tiap giliran
	_giliran += 1
	if not orang.is_empty():
		var p = orang[_giliran % orang.size()]
		var j := _dua(p.global_position).distance_to(aku)
		if (not dalam or p.jenis == "motor") and (j > float(p.jauh_tampak) + 18.0 or p.jalur_kita != null and p.jalur_kita.habis and j > float(p.jauh_tampak) + 2.0) and not p.diajak and p.get_meta("sewa", false) == false:
			_tempatkan(p)
	if not mobil.is_empty():
		var m = mobil[_giliran % mobil.size()]
		var j := _dua(m.global_position).distance_to(aku)
		if (j > 400.0 or m.jalur.habis and j > 152.0) and not m.diam and m.tujuan < 0.0:
			_tempatkan_mobil(m)

## Pemain baru dipindah jauh dan layarnya masih gelap: isi sekelilingnya sekarang juga.
func segarkan() -> void:
	_lalu = Vector2.INF
	_arah = Vector2.ZERO
	for p in orang:
		if not p.diajak and not p.get_meta("sewa", false):
			p.jauh_tampak = (JAUH_MOTOR if p.jenis == "motor" else JAUH)[Settings.quality]
			_tempatkan(p, true)
	for m in mobil:
		if not m.diam and m.tujuan < 0.0:
			_tempatkan_mobil(m, 60.0)

# ------------------------------------------------------------------ mencari tempat
## Petak-petak yang menyentuh cincin itu di sekeliling pemain, diacak; yang searah perjalanannya lebih dulu.
func _petak(dekat: float, jauh: float) -> Array:
	var aku := pemain()
	var condong := _arah.limit_length(12.0) / 12.0
	var a: Vector2i = d.sel_di(aku - Vector2.ONE * jauh)
	var b: Vector2i = d.sel_di(aku + Vector2.ONE * jauh)
	var isi := []
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var r: Rect2 = d.kotak_sel(Vector2i(x, y))
			if aku.clamp(r.position, r.end).distance_to(aku) > jauh or maxf(aku.distance_to(r.position), aku.distance_to(r.end)) < dekat * 0.7:
				continue
			isi.append([_r.randf() - (r.get_center() - aku).normalized().dot(condong) * 0.8, Vector2i(x, y)])
	isi.sort_custom(func(p, q) -> bool: return p[0] < q[0])
	return isi.map(func(p): return p[1])

## Satu ruas jalan acak dalam jarak itu dari pemain: [nomor jalan, meter dari pangkal, titik, arah], atau kosong.
func cari_jalan(dekat: float, jauh: float, maks: int, lewati := 0) -> Array:
	var aku := pemain()
	for k in _petak(dekat, jauh):
		var isi: Array = Array(d.isi(k)["jalan"]).duplicate()
		isi.shuffle()
		var kotak: Rect2 = d.kotak_sel(k)
		var p := kotak.position + Vector2(_r.randf(), _r.randf()) * kotak.size
		for i in isi:
			if int(d.jalan[i]["kelas"]) > maks:
				continue
			var t: PackedVector2Array = d.jalan[i]["titik"]
			var L := 0.0
			var pilih := []
			var terdekat := 1e9
			for n in t.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, t[n], t[n + 1])
				if q.distance_to(p) < terdekat and t[n].distance_squared_to(t[n + 1]) > 0.01:
					terdekat = q.distance_to(p)
					pilih = [i, L + q.distance_to(t[n]), q, (t[n + 1] - t[n]).normalized()]
				L += t[n].distance_to(t[n + 1])
			if pilih.is_empty():
				continue
			var j: float = aku.distance_to(pilih[2])
			if j >= dekat and j <= jauh and not Daerah.GANG.has_point(pilih[2]):
				if lewati > 0:
					lewati -= 1
					break
				return pilih
	return []

func _panjang(i: int) -> float:
	return Daerah.panjang(d.jalan[i]["titik"])

## Jalur di ruas itu, menghadap ke arah pemain datang kalau bisa.
func _jalur_di(r: Array, maks: int) -> RefCounted:
	var j = Jalur.new(_r)
	j.maks = maks
	var ke: Vector2 = pemain() + _arah * 4.0 - r[2]
	var balik: bool = ke.dot(r[3]) < 0.0
	if _r.randf() < 0.2:
		balik = not balik
	j.mulai(d, r[0], balik, (_panjang(r[0]) - float(r[1])) if balik else float(r[1]))
	j.lewat_inti = _r.randf() < 0.6
	j.putar_balik = maks > 2
	return j

func _tempatkan_mobil(m, dekat := 156.0) -> void:
	if d.ada_inti() and Daerah.GANG.grow(30.0).has_point(pemain()) and _r.randf() < 0.8:
		_masuk_inti(m, dekat, _r.randf() < 0.5)
		return
	var r := cari_jalan(dekat, 320.0, 2)
	if r.is_empty():
		return
	m.jalur = _jalur_di(r, 2)
	_letakkan(m)

func _letakkan(m) -> void:
	var a: Array = m.jalur.di(0.0)
	m.taruh(m.jalur.lajur(0.0, 1.75), a[1])
	m.laju = m.cepat * 0.7
	m._henti_t = 0.0

## Datang dari luar menuju mulut kampung, lalu lewat Jalan Raya di dalamnya. timur: berjalan ke timur, jadi masuk dari barat.
func _masuk_inti(m, dekat: float, timur: bool) -> void:
	if not d.ada_inti():
		return
	var luar = Jalur.new(_r)      # dari mulut kampung ke luar, nanti dibalik
	luar.maks = 2
	luar.mulai(d, -1, timur)
	var inti: int = luar.titik.size()
	var L: float = luar.sisa()
	var n := L + maxf(6.0, dekat - 85.0 + _r.randf_range(0.0, 60.0))
	luar.di(n)
	var t := PackedVector2Array()
	var l := PackedFloat32Array()
	var sisa := n
	for i in luar.titik.size() - 1:
		t.append(luar.titik[i])
		l.append(luar.lebar[i])
		var p: float = luar._ruas(i)
		if sisa <= p or i == luar.titik.size() - 2:
			t.append(luar.titik[i].lerp(luar.titik[i + 1], clampf(sisa / maxf(p, 0.01), 0.05, 1.0)))
			break
		sisa -= p
	t.reverse()
	l.reverse()
	m.jalur = Jalur.new(_r)
	m.jalur.maks = 2
	m.jalur.mulai(d, -1, not timur)
	var titik: PackedVector2Array = t.slice(0, t.size() - inti)
	var lebar: PackedFloat32Array = l.slice(0, titik.size())
	titik.append_array(m.jalur.titik)
	lebar.append_array(m.jalur.lebar)
	m.jalur.titik = titik
	m.jalur.lebar = lebar
	_letakkan(m)

## Memindahkan satu orang ke tempat baru di luar pandangan pemain. awal: boleh lebih dekat, layarnya masih tertutup.
func _tempatkan(p, awal := false) -> void:
	var peran: String = p.get_meta("peran")
	var jt: float = p.jauh_tampak
	var dekat := 14.0 if awal else jt * 0.96
	var jauh := jt * 0.75 if awal else jt + 16.0
	p.teman = p.teman if peran == "rumah" else null
	match peran:
		"motor":
			var r := cari_jalan(dekat, jauh, 3)
			if r.is_empty():
				return
			p.jalur_kita = _jalur_di(r, 3)
			var a: Array = p.jalur_kita.di(0.0)
			_pindah(p, p.jalur_kita.lajur(0.0, 0.7), a[1])
			p.naik.laju = 5.0
		"jalan":
			var r := cari_jalan(dekat, jauh, 4)
			if r.is_empty():
				return
			p.jalur_kita = _jalur_di(r, 4)
			p.jalur_kita.lewat_inti = false
			_pindah(p, p.tepi(0.0), p.jalur_kita.di(0.0)[1])
		"rumah":
			var kawan = p.teman
			if kawan != null and _dua(kawan.global_position).distance_to(pemain()) < jt + 18.0 and kawan.has_meta("depan"):
				var dp: Array = kawan.get_meta("depan")
				_berdiri(p, dp[0] + (dp[1] as Vector2).orthogonal() * 1.25 + dp[1] * 0.3, dp[1])
				return
			for h in _rumah_sekitar(dekat, jauh):
				var dp: Array = d.depan(h)
				if dp.is_empty() or _basah(dp[0], 1.0):
					continue
				p.set_meta("depan", dp)
				_berdiri(p, dp[0], dp[1])
				return
		"anak":
			for n in 9:
				var r := cari_jalan(dekat, jauh, 4, n)
				if r.is_empty():
					break
				var s: Vector2 = Jalur.kiri(r[3]) * (float(d.jalan[r[0]]["lebar"]) * 0.5 + 2.6)
				var q: Vector2 = r[2] + s
				var kawan = orang.filter(func(o) -> bool: return o != p and o.get_meta("peran") == "anak" and _dua(o.global_position).distance_to(pemain()) < jt + 10.0)
				if not kawan.is_empty():
					q = _dua(kawan[0].rumah) + Vector2(1.4, 0.8).rotated(_r.randf() * TAU)
				if d.lahan(q) == 0 and kawan.is_empty() or not _lega(q, 2.2) or _basah(q, 1.5):
					continue
				_berdiri(p, q, r[3])
				return
		"petani":
			for n in 12:
				var r := cari_jalan(dekat, jauh, 4, n)
				if r.is_empty():
					break
				var s: Vector2 = Jalur.kiri(r[3]) * (1.0 if _r.randf() < 0.5 else -1.0)
				var q: Vector2 = r[2] + s * (float(d.jalan[r[0]]["lebar"]) * 0.5 + _r.randf_range(5.0, 11.0))
				if d.lahan(q) != 0 or not _lega(q, 5.0) or _basah(q, 2.0):
					continue
				_berdiri(p, q, s.rotated(_r.randf_range(-0.6, 0.6)))
				return

## Rumah-rumah dalam cincin itu, diacak.
func _rumah_sekitar(dekat: float, jauh: float) -> Array:
	var aku := pemain()
	var isi := []
	for k in _petak(dekat, jauh):
		var r: Array = d.rumah(k).filter(func(h) -> bool: return aku.distance_to(h[0]) >= dekat and aku.distance_to(h[0]) <= jauh and not Daerah.GANG.grow(4.0).has_point(h[0]))
		r.shuffle()
		isi.append_array(r.slice(0, 3))
		if isi.size() > 11:
			break
	return isi

func _lega(p: Vector2, sela: float) -> bool:
	return d.rumah_dekat(p, sela).is_empty()

## Terlalu dekat dengan kali, kolam, atau rel.
func _basah(p: Vector2, sela: float) -> bool:
	var s: Dictionary = d.isi(d.sel_di(p))
	for jenis in ["air", "rel"]:
		for i in s[jenis]:
			var j: Dictionary = (d.air if jenis == "air" else d.rel)[i]
			var t: PackedVector2Array = j["titik"]
			for k in t.size() - 1:
				if Geometry2D.get_closest_point_to_segment(p, t[k], t[k + 1]).distance_to(p) < float(j.get("lebar", 5.0)) * 0.5 + sela:
					return true
	for i in s["kolam"]:
		if Geometry2D.is_point_in_polygon(p, d.kolam[i]):
			return true
	return false

func _berdiri(p, q: Vector2, hadap: Vector2) -> void:
	p.rumah = Vector3(q.x, 0, q.y)
	p.rumah_asal = p.rumah
	p.arah_rumah = Vector3(hadap.x, 0, hadap.y).normalized()
	p.arah_asal = p.arah_rumah
	_pindah(p, q, hadap)

func _pindah(p, q: Vector2, hadap: Vector2) -> void:
	p.taruh(Vector3(q.x, 0, q.y), Vector3(hadap.x, 0, hadap.y))
	p._sapa_t = 0.0
	p.bicara = ""
	p.reset_physics_interpolation()
