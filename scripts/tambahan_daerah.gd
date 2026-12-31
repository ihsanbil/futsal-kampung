extends RefCounted
## Bangunan yang tidak tercatat di peta tetapi selalu ada di kampung sungguhan: pos ronda di mulut gang, saung di pematang
## sawah, pom bensin di jalan besar, gerobak bakso, becak. Letaknya dihitung dari petanya sendiri, jadi selalu sama untuk satu
## kecamatan, dan hanya di tanah yang benar-benar kosong. hampar.gd yang membangunnya.

const Daerah = preload("res://scripts/daerah.gd")
const Kampung3d = preload("res://scripts/kampung3d.gd")
const SAWAH := Vector2(52.0, 26.0)
## jenis: [lebar, dalam, sela dari tepi jalan, jarak antarsesamanya, jarak bebas ke rumah]
const UKURAN := {"pos_ronda": [3.0, 2.8, 0.9, 380.0, 0.8], "pom": [22.0, 15.0, 3.0, 2400.0, 2.5], "becak": [2.7, 1.2, 0.5, 620.0, 0.6]}
## Karya chalidade: [sela dari tepi jalan, jarak antarsesamanya, jarak bebas ke rumah]. Ukurannya dari denah modelnya.
const LAPAK := {"bakso": [0.6, 420.0, 0.5], "gorengan": [0.6, 420.0, 0.5], "es_teh": [0.6, 480.0, 0.5], "martabak": [0.6, 700.0, 0.5], "sate": [0.7, 700.0, 0.5], "angkringan": [0.9, 520.0, 0.6],
	"pecel_lele": [1.0, 640.0, 0.8], "sepeda_kopi": [0.5, 520.0, 0.4], "tambal_ban": [0.6, 560.0, 0.5], "bensin": [0.6, 420.0, 0.5], "warung_madura": [1.0, 520.0, 0.8], "warung_kelontong": [1.0, 460.0, 0.8],
	"warteg": [1.2, 760.0, 0.8], "cukur": [1.0, 760.0, 0.7], "bengkel_ban": [1.4, 900.0, 0.8], "halte": [0.5, 900.0, 0.6], "jemuran": [2.6, 170.0, 0.7], "sumur": [3.0, 420.0, 0.8], "toren_menara": [3.4, 260.0, 0.6],
	"pohon_mangga": [2.0, 120.0, 0.2], "pohon_nangka": [2.4, 170.0, 0.2], "pohon_pisang": [2.0, 90.0, 0.1], "pohon_pepaya": [1.8, 130.0, 0.2]}
const DI_JALAN_BESAR := ["warteg", "tambal_ban", "pecel_lele", "bensin", "warung_madura", "halte", "martabak", "bengkel_ban", "es_teh", "angkringan", "pohon_mangga", "bakso", "cukur", "sate"]
const DI_JALAN_DESA := ["jemuran", "pohon_pisang", "warung_kelontong", "pohon_mangga", "gorengan", "toren_menara", "pohon_pepaya", "bakso", "jemuran", "sumur", "pohon_nangka", "bensin", "sepeda_kopi", "pohon_pisang", "angkringan", "warung_madura", "cukur", "es_teh"]
const LAPANG := Vector2(28.0, 18.0)      # lapangan desa sampai pinggirannya; garisnya 24 x 14
const BANYAK_LAPANG := 6
## Bagian yang padat di dalam pom bensin: [tengah, ukuran]
const PADAT_POM := [[Vector3(-4.25, 0.8, 0), Vector3(1.1, 1.6, 4.6)], [Vector3(4.25, 0.8, 0), Vector3(1.1, 1.6, 4.6)], [Vector3(7.0, 1.5, -5.5), Vector3(4.2, 3.0, 3.2)], [Vector3(-9.4, 1.5, 6.25), Vector3(1.9, 3.0, 0.7)]]

var d
var isi := {}                  # sel 64 m -> [[jenis, tengah, putaran, lebar, dalam, nomor]]
var pom := []                  # titik pom bensin, untuk peta
var lapang := []               # lapangan desa, dari yang paling dekat ke Gang 27: [tengah, putaran (muka +z ke jalan), nama desa]
var _c := 1.0
var _s := 0.0
var _acak: PackedByteArray

func susun(daerah, putar_sawah: float, acak: PackedByteArray) -> void:
	d = daerah
	_c = cos(putar_sawah)
	_s = sin(putar_sawah)
	_acak = acak
	_lapangan_desa()
	var penuh := {}
	# dari jalan terbesar dulu, supaya pom bensin tidak keduluan di jalan kecil
	for kelas in [0, 1, 2, 3]:
		for i in d.jalan.size():
			var j: Dictionary = d.jalan[i]
			if int(j["kelas"]) != kelas:
				continue
			if kelas <= 1:
				_susuri(penuh, "pom", j, 36.0, 40.0)
			var h := hash(Vector2i(i, kelas))
			if kelas >= 2 and h % 3 == 0:
				_susuri(penuh, "pos_ronda", j, 7.0, 1e9)
			if kelas <= 3 and h % 8 == 5:
				_susuri(penuh, "becak", j, 22.0, 1e9)

	_lapak(penuh)

## Gerobak, warung, sumur, jemuran, dan pohon buah di sepanjang jalan yang ada rumahnya.
func _lapak(penuh: Dictionary) -> void:
	for i in d.jalan.size():
		var j: Dictionary = d.jalan[i]
		if int(j["kelas"]) > 3:
			continue
		var daftar: Array = DI_JALAN_BESAR if int(j["kelas"]) <= 1 else DI_JALAN_DESA
		var t: PackedVector2Array = j["titik"]
		var jarak: float = 8.0 + i % 11
		var ke: int = i
		for k in t.size() - 1:
			var L := t[k].distance_to(t[k + 1])
			var arah := (t[k + 1] - t[k]) / maxf(L, 0.001)
			while jarak < L:
				var p: Vector2 = t[k] + arah * jarak
				ke += 1
				jarak += 19.0 + hash(Vector2i(i, ke)) % 13
				if d.banyak_rumah(d.sel_di(p)) < 4:
					continue
				var n: String = daftar[ke % daftar.size()]
				var a: Array = LAPAK[n]
				var petak := Vector2i((p / float(a[1])).floor())
				if penuh.has([n, petak]):
					continue
				var u := Kampung3d.tapak(n).size
				for sisi: float in [1.0, -1.0] if ke % 2 == 0 else [-1.0, 1.0]:
					var m := Vector2(arah.y, -arah.x) * sisi
					var q: Vector2 = p + m * (float(j["lebar"]) * 0.5 + float(a[0]) + u.y * 0.5)
					var putar := atan2(-m.x, -m.y)
					if _kena_lain(q, u) or not bebas(q, putar, u.x, u.y, a[2], float(a[0]) - 0.25):
						continue
					penuh[[n, petak]] = true
					_masuk([n, q, putar, u.x, u.y, ke & 0xffff])
					break
			jarak -= L

## Tidak menumpuk dengan tambahan lain.
func _kena_lain(q: Vector2, u: Vector2) -> bool:
	var s: Vector2i = d.sel_di(q)
	for x in range(s.x - 1, s.x + 2):
		for y in range(s.y - 1, s.y + 2):
			for b in isi.get(Vector2i(x, y), []):
				if (b[1] as Vector2).distance_to(q) < (u.length() + Vector2(b[3], b[4]).length()) * 0.5 + 0.6:
					return true
	return false

## Satu lapangan di tiap desa terdekat. Peta karangan sendiri sudah menyediakan tempatnya; di peta sungguhan dicari tanah kosong
## di tepi jalan, paling jauh satu setengah kilometer dari Gang 27 supaya masih terjangkau.
func _lapangan_desa() -> void:
	var desa: Array = d.desa.duplicate()
	desa.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Vector2).length_squared() < (b[1] as Vector2).length_squared())
	if d.kepala.has("lapang"):
		for q in d.kepala["lapang"]:
			var p := Vector2(q[0], q[1])
			lapang.append([p, float(q[2]), d.desa_di(p)])
		lapang.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).length_squared() < (b[0] as Vector2).length_squared())
	else:
		for t in desa:
			if lapang.size() >= BANYAK_LAPANG:
				break
			var c: Vector2 = t[1]
			var q := _cari_lapang(c.normalized() * clampf(c.length(), 350.0, 1500.0))
			if not q.is_empty():
				lapang.append(q + [t[0]])
	for i in lapang.size():
		_masuk(["lapang", lapang[i][0], lapang[i][1], LAPANG.x, LAPANG.y, i])

func _cari_lapang(c: Vector2) -> Array:
	var calon := []
	var s: Vector2i = d.sel_di(c)
	var sudah := {}
	for x in range(s.x - 6, s.x + 7):
		for y in range(s.y - 6, s.y + 7):
			for i in d.isi(Vector2i(x, y))["jalan"]:
				var j: Dictionary = d.jalan[i]
				if sudah.has(i) or int(j["kelas"]) < 1 or int(j["kelas"]) > 3:
					continue
				sudah[i] = true
				var t: PackedVector2Array = j["titik"]
				for k in t.size() - 1:
					var L := t[k].distance_to(t[k + 1])
					if L < 8.0:
						continue
					var arah := (t[k + 1] - t[k]) / L
					for n in int(L / 16.0) + 1:
						var p := t[k] + arah * minf(8.0 + n * 16.0, L * 0.5 if L < 16.0 else L - 4.0)
						calon.append([p.distance_squared_to(c), p, arah, float(j["lebar"])])
	calon.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q in calon.slice(0, 500):
		for sisi: float in [1.0, -1.0]:
			var n := Vector2(q[2].y, -q[2].x) * sisi
			var p: Vector2 = q[1] + n * (float(q[3]) * 0.5 + 1.8 + LAPANG.y * 0.5)
			if lapang.any(func(x: Array) -> bool: return (x[0] as Vector2).distance_to(p) < 330.0):
				continue
			var putar := atan2(-n.x, -n.y)
			if bebas(p, putar, LAPANG.x, LAPANG.y, 0.8, 1.2) and not _kena_pabrik(p, putar):
				return [p, putar]
	return []

## Bangunan raksasa titik tengahnya bisa beberapa petak jauhnya, di luar yang diperiksa bebas().
func _kena_pabrik(p: Vector2, putar: float) -> bool:
	var s: Vector2i = d.sel_di(p)
	for x in range(s.x - 3, s.x + 4):
		for y in range(s.y - 3, s.y + 4):
			for h in d.rumah(Vector2i(x, y)):
				if maxf(h[1], h[2]) < 30.0:
					continue
				for a in 7:
					for b in 5:
						var q := p + Vector2(LAPANG.x * (a / 6.0 - 0.5), LAPANG.y * (b / 4.0 - 0.5)).rotated(-putar)
						if Daerah._luar(h, q) < 1.0:
							return true
	return false

## Mencoba menaruh satu bangunan di sepanjang jalan, tiap `langkah` meter mulai dari `mulai`.
func _susuri(penuh: Dictionary, jenis: String, j: Dictionary, mulai: float, langkah: float) -> void:
	var u: Array = UKURAN[jenis]
	var t: PackedVector2Array = j["titik"]
	var lebar := float(j["lebar"])
	var jarak := mulai
	for k in t.size() - 1:
		var L := t[k].distance_to(t[k + 1])
		var arah := (t[k + 1] - t[k]) / maxf(L, 0.001)
		while jarak < L:
			var p := t[k] + arah * jarak
			jarak += langkah
			var petak := Vector2i((p / float(u[3])).floor())
			if penuh.has([jenis, petak]) or jenis == "pom" and pom.any(func(x: Vector2) -> bool: return x.distance_to(p) < 1900.0):
				continue
			if jenis != "pom" and d.banyak_rumah(d.sel_di(p)) < 5:
				return
			for sisi: float in [1.0, -1.0]:
				var n := Vector2(arah.y, -arah.x) * sisi
				var q := p + n * (lebar * 0.5 + float(u[2]) + float(u[1]) * 0.5)
				var putar := atan2(-n.x, -n.y)
				if not bebas(q, putar, u[0], u[1], u[4], float(u[2]) - 0.25):
					continue
				penuh[[jenis, petak]] = true
				_masuk([jenis, q, putar, float(u[0]), float(u[1]), hash(petak) & 0xffff])
				if jenis == "pom":
					pom.append(q)
				break
		jarak -= L

func _masuk(b: Array) -> void:
	var s: Vector2i = d.sel_di(b[1])
	if not isi.has(s):
		isi[s] = []
	isi[s].append(b)

## Tanahnya kosong: di dalam kecamatan, tidak kena rumah, jalan, kali, rel, atau kolam.
func bebas(p: Vector2, putar: float, w: float, dl: float, sela: float, sela_jalan: float) -> bool:
	if Daerah.GANG.grow(maxf(w, dl) + 8.0).has_point(p) or not d.di_dalam(p, 30.0):
		return false
	for l in lapang:
		if (l[0] as Vector2).distance_to(p) < Vector2(w, dl).length() * 0.5 + 9.0 or Rect2(-LAPANG * 0.5, LAPANG).grow(maxf(w, dl) * 0.5 + 0.4).has_point((p - (l[0] as Vector2)).rotated(float(l[1]))):
			return false
	var x := Vector2(cos(putar), -sin(putar))
	var z := Vector2(sin(putar), cos(putar))
	var jauh := Vector2(w, dl).length() * 0.5 + sela
	var a0: Vector2i = d.sel_di(p - Vector2(jauh + 16.0, jauh + 16.0))
	var a1: Vector2i = d.sel_di(p + Vector2(jauh + 16.0, jauh + 16.0))
	for sx in range(a0.x, a1.x + 1):
		for sy in range(a0.y, a1.y + 1):
			if d.banyak_rumah(Vector2i(sx, sy)) == 0:
				continue
			for h in d.rumah(Vector2i(sx, sy)):      # dua kotak miring: cukup lingkaran rumahnya terhadap kotak ini, dan sebaliknya
				var v: Vector2 = h[0] - p
				if v.length() > jauh + Vector2(h[1], h[2]).length() * 0.5:
					continue
				var hx := Vector2(cos(h[3]), -sin(h[3])) * float(h[1]) * 0.5
				var hz := Vector2(sin(h[3]), cos(h[3])) * float(h[2]) * 0.5
				var pisah := false
				for sumbu: Vector2 in [x, z, hx.normalized(), hz.normalized()]:
					var r := absf(sumbu.dot(x)) * w * 0.5 + absf(sumbu.dot(z)) * dl * 0.5 + absf(sumbu.dot(hx)) + absf(sumbu.dot(hz))
					if absf(v.dot(sumbu)) > r + sela:
						pisah = true
						break
				if not pisah:
					return false
	var nx := maxi(1, ceili(w / 5.0))
	var nz := maxi(1, ceili(dl / 5.0))
	for a in nx + 1:
		for b in nz + 1:
			var q := p + x * w * (float(a) / nx - 0.5) + z * dl * (float(b) / nz - 0.5)
			if _dekat_garis(q, "jalan", d.jalan, sela_jalan) or _dekat_garis(q, "air", d.air, 1.8) or _dekat_garis(q, "rel", d.rel, 6.0):
				return false
			for i in d.isi(d.sel_di(q))["kolam"]:
				if Geometry2D.is_point_in_polygon(q, d.kolam[i]):
					return false
	return true

func _dekat_garis(p: Vector2, jenis: String, garis: Array, sela: float) -> bool:
	for i in d.isi(d.sel_di(p))[jenis]:
		var j: Dictionary = garis[i]
		var batas := float(j.get("lebar", 5.0)) * 0.5 + sela
		if not (j["kotak"] as Rect2).grow(batas).has_point(p):
			continue
		var t: PackedVector2Array = j["titik"]
		for k in t.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, t[k], t[k + 1]).distance_to(p) < batas:
				return true
	return false

## Saung di pertemuan pematang, kira-kira satu di tiap dua puluh petak sawah. Hanya membaca, jadi aman dipanggil dari benang lain.
func saung(r: Rect2) -> Array:
	var o := []
	var q0 := Vector2(1e9, 1e9)
	var q1 := -q0
	for p in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		var q := Vector2(p.x * _c - p.y * _s, p.x * _s + p.y * _c)
		q0 = q0.min(q)
		q1 = q1.max(q)
	for baris in range(floori(q0.y / SAWAH.y), ceili(q1.y / SAWAH.y) + 1):
		var geser := _acak[63 * 64 + (baris & 63)] / 255.0
		for kolom in range(floori(q0.x / SAWAH.x + geser), ceili(q1.x / SAWAH.x + geser) + 1):
			var h := hash(Vector2i(kolom, baris))
			if h % 100 >= 5:
				continue
			var q := Vector2((kolom - geser) * SAWAH.x, baris * SAWAH.y)
			var p := Vector2(q.x * _c + q.y * _s, -q.x * _s + q.y * _c)
			if not r.has_point(p):
				continue
			var sawah := true
			for e in [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)]:
				sawah = sawah and d.lahan(p + e) == 0
			var putar := -acos(_c) + (h >> 8) % 4 * PI * 0.5
			if sawah and bebas(p, putar, 3.0, 2.8, 5.0, 1.5):
				o.append(["saung", p, putar, 3.0, 2.8, h & 0xffff])
	return o

## Semua tambahan di satu petak 64 meter.
func di(sel: Vector2i, r: Rect2) -> Array:
	return (isi.get(sel, []) as Array) + saung(r)

## Yang menyentuh satu kotak kecil, supaya padi tidak tumbuh di dalamnya.
func sekitar(r: Rect2) -> Array:
	var o := saung(r.grow(3.0))
	var a: Vector2i = d.sel_di(r.position - Vector2(16, 16))
	var b: Vector2i = d.sel_di(r.end + Vector2(16, 16))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			o.append_array(isi.get(Vector2i(x, y), []))
	return o
