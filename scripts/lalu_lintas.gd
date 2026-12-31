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
const Kendaraan = preload("res://scripts/kendaraan.gd")
const JAUH := [58.0, 72.0, 92.0]            # orang di luar gang digambar sampai sejauh ini
const JAUH_MOTOR := [85.0, 105.0, 125.0]
## Mobil tambahan di jalan raya, menurut kualitas.
const MOBIL := [["taksi"], ["taksi", "mobil_perak"], ["taksi", "mobil_perak", "bus", "mobil_merah"]]
const OJOL := 1                 # pengendara motor ke sekian yang jadi ojol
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
	for jns in MOBIL[Settings.quality]:
		var m = Kendaraan.new()
		g.ramai.akar.add_child(m)
		m.siap(g, jns, 0.0, 1.0)
		mobil.append(m)
	for m in mobil:
		m.lain = mobil
		m.jalur = Jalur.new(_r)
		m.jalur.maks = _kelas(m)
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
	var ojol := peran == "motor" and i == OJOL
	if ojol:
		o["baju"].merge({"baju": Color("12806f"), "aksen": Color("f0c22b"), "motif": 3, "lengan": true, "wanita": false, "tua": false}, true)
		o["obrolan"] = ["Mau diantar? Buka peta, pasang penanda, lalu pilih ojol.", "Dari pagi muter terus, alhamdulillah ramai.", "Bintang lima, ya, jangan lupa."]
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
		if ojol:
			Topi.helm(p.model, "ojol")
			p.set_meta("ojol", true)
		elif not o["baju"].get("tudung", false):
			Topi.helm(p.model, Topi.HELM[i % Topi.HELM.size()])
		var m = Motor.new()
		g.add_child(m)
		if i % 3 == 1 and not ojol:
			m.siap(WARNA_MOTOR[(i * 2 + 1) % WARNA_MOTOR.size()])
		else:
			m.siap_bebek(i + 1)
		m.naiki(p)
	p.hadir = false            # belum punya tempat, lihat _tempatkan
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
		if (not dalam or p.jenis == "motor") and (not p.hadir or j > float(p.jauh_tampak) + 18.0 or p.jalur_kita != null and p.jalur_kita.habis and j > float(p.jauh_tampak) + 2.0) and not p.diajak and p.get_meta("sewa", false) == false:
			_tempatkan(p)
	if not mobil.is_empty():
		var m = mobil[_giliran % mobil.size()]
		var j := _dua(m.global_position).distance_to(aku)
		if (j > 400.0 or m.jalur.habis and (j > 152.0 or j > 45.0 and g.cam.is_position_behind(m.global_position))) and not m.sewa:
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
		if not m.sewa:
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
	for n in 5:      # jangan ditaruh di atas kendaraan lain
		if d.ada_inti() and Daerah.GANG.grow(30.0).has_point(pemain()) and _r.randf() < 0.8:
			_masuk_inti(m, dekat + n * 12.0, _r.randf() < 0.5)
		else:
			var r := cari_jalan(dekat, 320.0, _kelas(m), n)
			if r.is_empty():
				return
			m.jalur = _jalur_di(r, _kelas(m))
			_letakkan(m)
		if _lowong(m):
			return

## Tidak ada kendaraan lain yang menempel di tempatnya sekarang.
func _lowong(w) -> bool:
	var p := _dua(w.global_position)
	for m in mobil:
		if m != w and _dua(m.global_position).distance_to(p) < 13.0:
			return false
	for o in orang:
		if o != w and o.hadir and o.naik != null and _dua(o.global_position).distance_to(p) < 9.0:
			return false
	return true

# ------------------------------------------------------------------ berbagi jalan
## Yang ada di jalan di sekitar w, dan cara menghadapinya: [geser ke kanan (meter), laju paling besar, terhalang pemain, berhadapan].
## Yang lambat disalip dari kanan kalau jalannya cukup lebar dan lawan arahnya kosong; kalau tidak, diikuti dari belakang.
func berbagi(w, p: Vector2, laju: float, ingin: float, jalur) -> Array:
	var motor: bool = w is Tetangga
	var sl: float = 0.35 if motor else w.lebar * 0.5
	var sp: float = 1.0 if motor else w.panjang * 0.5
	var a: Array = jalur.di(0.0)
	var muka: Vector2 = a[1]
	var tengah: float = Jalur.tengah_lajur(a[2], 0.7 if motor else w.lebar + 0.15)
	var geser: float = tengah - (p - (a[0] as Vector2)).dot(Jalur.kiri(muka))      # sekarang sudah sekian meter di kanan lajurnya
	var batas: float = tengah + float(a[2]) * 0.5 - sl - 0.3
	if absf(muka.angle_to(jalur.di(18.0)[1])) > 0.45:      # tidak menyalip di tikungan
		batas = 0.0
	var isi := []      # [node, hadapnya, lajunya, setengah lebar, setengah panjang]
	for m in mobil:
		if m != w and m.visible:
			isi.append([m, m.depan(), m.laju, m.lebar * 0.5, m.panjang * 0.5])
	for o in orang:
		if o == w or not o.visible:
			continue
		if o.naik != null:
			isi.append([o, _dua(o.facing), o.naik.laju, 0.4, 1.0])
		elif o.jenis == "susur":
			isi.append([o, _dua(o.facing), 1.0, 0.3, 0.3])
	if g.me.naik != null and not g.tumpangan.menumpang():
		isi.append([g.me, _dua(g.me.facing), g.me.naik.laju, 0.4, 1.0])
	var perlu := 0.0
	var kiri := 0.0             # yang menghalangi ada di sebelah kanan: cukup menepi sedikit
	var ruang: float = float(a[2]) * 0.5 - tengah - sl - 0.1
	var samping := false
	var di_depan := []
	var nanti := []             # sudah dilewati dari samping, tapi masih di depan
	var sela := 99.0
	for o in isi:
		var q: Vector2 = _dua(o[0].global_position) - p
		var m := q.dot(muka)
		var pj: float = sp + float(o[4])
		if m < -pj - 0.8 or m > 80.0:
			continue
		var x := q.cross(muka)      # kiri positif
		var lb: float = sl + float(o[3])
		if (o[1] as Vector2).dot(muka) < -0.3:
			if m < 14.0 + (ingin + float(o[2])) * 3.4:
				batas = minf(batas, geser - x - lb - 0.3)
			if m > 0.0 and absf(x) < lb + 0.2:
				di_depan.append([maxf(1.2 if geser > 0.3 and m > pj + 1.5 else 0.0, (m - pj - 2.0) * 0.9), o[0], true])
			continue
		if m > pj + 8.0 + ingin * 1.6 or absf(x - geser) > lb + 0.4:
			continue
		if not motor and o[0].has_method("depan") and float(o[2]) > 0.5:      # mobil di belakang mobil: urusan kendaraan.gd
			continue
		if float(o[2]) < (laju if m < pj else ingin * 0.8):
			if x - geser < -0.3 and lb + 0.25 + x - geser <= ruang:
				kiri = maxf(kiri, lb + 0.25 + x - geser)
			else:
				perlu = maxf(perlu, lb + 0.4 - (x - geser))
				samping = samping or m < pj and absf(x) > lb
		var ikut := [maxf(0.0, float(o[2]) + (m - pj - 2.4) * 0.9), o[0], false]
		if m > 0.0 and absf(x) < lb + 0.15:
			di_depan.append(ikut)
		elif m > 0.0:
			nanti.append(ikut)
			sela = minf(sela, m - pj)
	if perlu > batas and not samping:      # tidak jadi menyalip: mundur ke belakangnya dulu, baru kembali ke lajur
		perlu = geser if sela < 2.0 and geser > 0.3 else 0.0
		di_depan.append_array(nanti)
	var paling := 99.0
	var aku := false
	var muka_lawan := false
	for o in di_depan:
		if o[0] < paling:
			paling = o[0]
			aku = o[1] == g.me
			muka_lawan = o[2]
	return [perlu if perlu > 0.0 else -kiri, paling, aku, muka_lawan and not aku]

## Jalan terkecil yang dilewati kendaraan itu: bus hanya di jalan besar.
static func _kelas(m) -> int:
	return 1 if m.jenis == "bus" else 2

# ------------------------------------------------------------------ disewa tumpangan.gd
func sewa(jns: String):
	if jns == "ojol":
		for p in orang:
			if p.has_meta("ojol") and not p.diajak:
				p.set_meta("sewa", true)
				p.hadir = true
				p.jauh_tampak = 420.0      # yang tidak tampak tidak bergerak
				return p
	else:
		for m in mobil:
			if m.jenis == jns:
				m.sewa = true
				return m
	return null

## Selesai disewa: kembali menyusuri jalan dari tempatnya sekarang. jeda: detik sebelum berangkat.
func lepas(w, jeda := 0.0) -> void:
	var motor: bool = w is Tetangga
	var maks: int = 3 if motor else _kelas(w)
	var q := _dua(w.global_position)
	var muka: Vector2 = Vector2(w.facing.x, w.facing.z) if motor else w.depan()
	if jeda > 0.0:
		await get_tree().create_timer(jeda, false, true).timeout
		if not is_instance_valid(w) or w == g.tumpangan.wahana:
			return
	var j = _sambung(q, muka, maks)
	if motor:
		w.rem = false
		w.jalur_kita = j
		w.set_meta("sewa", false)
		w.jauh_tampak = JAUH_MOTOR[Settings.quality]
	else:
		w.jalur = j
		w.diam = false
		w.tujuan = -1.0
		w.sewa = false

## Jalur baru dari titik itu, searah hadapnya.
func _sambung(q: Vector2, muka: Vector2, maks: int) -> RefCounted:
	var i := -1
	if not Daerah.GANG.has_point(q):
		var r: Dictionary = d.jalan_dekat(q, 60.0)
		if r.is_empty():
			return Jalur.new(_r)
		i = r["i"]
	var t: PackedVector2Array = d.titik_jalan(i)
	var L := 0.0
	var pas := 0.0
	var dekat := 1e9
	var searah := true
	for k in t.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(q, t[k], t[k + 1])
		if c.distance_to(q) < dekat:
			dekat = c.distance_to(q)
			pas = L + c.distance_to(t[k])
			searah = (t[k + 1] - t[k]).dot(muka) >= 0.0
		L += t[k].distance_to(t[k + 1])
	var j = Jalur.new(_r)
	j.maks = maks
	j.mulai(d, i, not searah, pas if searah else L - pas)
	j.putar_balik = true
	return j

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
	var n := L + maxf(6.0, dekat - 85.0) + _r.randf_range(0.0, 60.0)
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
## Tidak ketemu tempat: yang sudah ada tetap di tempatnya, yang belum pernah ditaruh tetap tidak hadir.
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
	p.hadir = true
	p.taruh(Vector3(q.x, 0, q.y), Vector3(hadap.x, 0, hadap.y))
	p._sapa_t = 0.0
	p.bicara = ""
	p._geser = 0.0
	p.reset_physics_interpolation()
