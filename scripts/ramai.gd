extends RefCounted
## Yang bergerak di kampung selain orang: sepeda yang boleh dipakai siapa saja, angkot dan pikap di jalan raya, ayam di kebun.
## Orang di luar gang pertama (penghuni.gd) juga ditambahkan dari sini.

const Sepeda = preload("res://scripts/sepeda.gd")
const Motor = preload("res://scripts/motor.gd")
const Kendaraan = preload("res://scripts/kendaraan.gd")
const Ayam = preload("res://scripts/ayam.gd")
const Penghuni = preload("res://scripts/penghuni.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Denah = preload("res://scripts/denah.gd")
const Desa = preload("res://scripts/desa.gd")
const JANGKAU := 1.7
## [tempat, arah hadap, warna]
const SEPEDA := [
	[Vector3(-64.2, 0, 8.7), 0.3, Color("c22a2e")], [Vector3(-6.4, 0, 46.8), 1.2, Color("1f7a4d")], [Vector3(-6.2, 0, 30.5), 2.9, Color("2f6fb8")],
	[Vector3(45.9, 0, 4.7), 0.2, Color("e2b22c")], [Vector3(36.4, 0, 47.0), 0.1, Color("7a3f8c")], [Vector3(-57.0, 0, -17.2), 1.7, Color("d9730d")],
	[Vector3(60.6, 0, 9.5), 3.0, Color("2c8a78")], [Vector3(6.2, 0, -52.2), 0.4, Color("c22a2e")],
]
## Motor pinjaman: di depan rumah, dan di pangkalan ojek Jalan Raya.
const MOTOR := [[Vector3(-61.15, 0, 9.0), 0.15, 0], [Vector3(-14.5, 0, 46.9), -1.2, 2]]
## Andre berkeliling kampung lewat sisi kiri jalan.
const KELILING := [Vector3(64.6, 0, -50.9), Vector3(67.0, 0, -48.0), Vector3(67.0, 0, 26.2), Vector3(64.8, 0, 28.8), Vector3(-78.4, 0, 28.8), Vector3(-81.0, 0, 26.4), Vector3(-81.0, 0, -48.4), Vector3(-78.8, 0, -50.9)]

var g
var akar: Node3D
var sepeda := []
var motor := []
var ayam := []
var pajangan := []              # motor di ruang pamer Melati Motor
var milik := {}                 # kendaraan pemain sendiri yang sedang ada di kampung: id -> simpulnya
var _milik := {}                # nama orang -> sepedanya sendiri
var _garasi := [[SEPEDA[0][0], SEPEDA[0][1]], [MOTOR[0][0], MOTOR[0][1]]]      # tempat parkir sepeda dan motor di depan rumah

## Data orang untuk jelajah.gd; mulai = nomor orang pertamanya, supaya "teman" menunjuk orang yang benar.
static func orang(nm: String, mulai: int) -> Array:
	var d: Array = Penghuni.daftar(nm)
	for i in d.size():
		if d[i].has("teman"):
			d[i]["teman"] = mulai + i + int(d[i]["teman"])
	return d + Penghuni.pesepeda()

func siap(jelajah) -> void:
	g = jelajah
	akar = Node3D.new()
	akar.name = "Ramai"
	g.add_child(akar)
	for s in SEPEDA:
		_sepeda(s[0], s[1], s[2])
	sepeda[0].set_meta("rumah", true)
	for m in MOTOR:
		var b = Motor.new()
		akar.add_child(b)
		b.siap_bebek(m[2])
		b.transform = Transform3D(Basis(Vector3.UP, m[1]) * Basis(Vector3.RIGHT, -0.09), m[0])
		motor.append(b)
	motor[0].set_meta("rumah", true)
	var toko := Denah.tempat("dealer")
	for i in 3:      # dipajang di ruang pamer; hanya untuk dilihat
		var id: String = ["skuter", "skuter_mewah", "skuter_besar"][i]
		var b = Hidup.buat(id, [1, 0, 1][i])
		akar.add_child(b)
		b.transform = Transform3D(Basis(Vector3.UP, Desa.PAJANG[i]) * Basis(Vector3.RIGHT, -0.09), Vector3(toko[4].x - 4.9 + i * 2.9, 0.07, toko[4].y + 1.0))
		b.process_mode = Node.PROCESS_MODE_DISABLED
		pajangan.append(b)
	for p in g.orang:
		if p.has_meta("cat"):
			var b = _sepeda(p.rumah + Vector3(1.45, 0, 0.1), 0.2, p.get_meta("cat"))
			_milik[p.nama] = b
			sepeda.erase(b)      # punyanya sendiri, tidak dipinjamkan
			if p.nama == "Andre":
				p.jalur = KELILING
				b.naiki(p)
	for it in [["angkot", -40.0, 1.0], ["angkot_oranye", 60.0, -1.0], ["pikap", 120.0, -1.0]]:
		var k = Kendaraan.new()
		akar.add_child(k)
		k.siap(g, it[0], it[1], it[2])
	for i in 6:
		var a = Ayam.new()
		akar.add_child(a)
		a.siap(g, i, i == 0)
		ayam.append(a)

## Sepeda dan motor pemain sendiri menunggu di depan rumahnya; yang pinjaman di tempat itu tidak perlu lagi.
func siapkan_milik() -> void:
	for motor_ in [false, true]:
		for x in Hidup.garasi():
			if Hidup.roda_dua(x[0]) != motor_:
				if not milik.has(x[0]):
					_pasang_milik(x[0])
				break

func _pasang_milik(id: String, di = null, putar := 0.0) -> Node3D:
	var motor_: bool = not Hidup.roda_dua(id)
	for lain in milik.keys():      # satu motor dan satu sepeda saja yang ada di luar garasi
		if lain != id and Hidup.roda_dua(lain) != motor_ and milik[lain].orang == null:
			milik[lain].queue_free()
			milik.erase(lain)
	var daftar: Array = motor if motor_ else sepeda
	if not daftar.is_empty() and daftar[0].has_meta("rumah"):
		if daftar[0].orang == null:
			daftar[0].queue_free()
			daftar.pop_front()
	var b
	if milik.has(id):
		b = milik[id]
	else:
		b = Hidup.buat(id, int(Hidup.garasi()[Hidup.punya(id)][1]))
		b.set_meta("milik", true)
		akar.add_child(b)
		milik[id] = b
	var t: Array = _garasi[int(motor_)] if di == null else [di, putar]
	b.transform = Transform3D(Basis(Vector3.UP, t[1]) * Basis(Vector3.RIGHT, -0.09 if motor_ else -0.12), t[0])
	b.reset_physics_interpolation()
	return b

## Kendaraan milik pemain dibawa ke titik itu.
func bawa(id: String, di: Vector3, putar: float) -> Node3D:
	return _pasang_milik(id, di, putar)

func lepas_milik(id: String) -> void:
	if milik.has(id):
		if milik[id].orang != null:
			g.turun()
		milik[id].queue_free()
		milik.erase(id)

func segarkan_milik(id: String) -> void:
	if milik.has(id) and milik[id].orang == null:
		var t: Transform3D = milik[id].transform
		lepas_milik(id)
		_pasang_milik(id).transform = t

## Kendaraan yang diparkir maupun yang lewat, untuk disembunyikan sebentar oleh etalase.
func semua_benda() -> Array:
	return sepeda + motor + milik.values() + (g.lalin.mobil if g.lalin != null else akar.get_children().filter(func(n) -> bool: return n is Kendaraan))

func _sepeda(di: Vector3, putar: float, w: Color):
	var b = Sepeda.new()
	akar.add_child(b)
	b.siap(w)
	b.transform = Transform3D(Basis(Vector3.UP, putar) * Basis(Vector3.RIGHT, -0.12), di)
	sepeda.append(b)
	return b

func sepeda_milik(p):
	return _milik.get(p.nama, null)

## Sepeda pinjaman untuk lawan balap yang tidak punya sendiri.
func sepeda_kosong(kecuali, di: Vector3, hadap: Vector3):
	for b in sepeda:
		if b.orang == null and b != kecuali:
			b.global_transform = Transform3D(Basis(Vector3.UP, atan2(-hadap.z, hadap.x)), di)
			return b
	return pinjam(di, hadap)

## Sepeda untuk balapan: punya sendiri kalau ada, atau yang kosong dan paling jauh, dipindahkan ke garis mulai.
func pinjam(di: Vector3, hadap: Vector3):
	for x in Hidup.garasi():
		if Hidup.roda_dua(x[0]) and (not milik.has(x[0]) or milik[x[0]].orang == null):
			return bawa(x[0], di, atan2(-hadap.z, hadap.x))
	var pilih = null
	for b in sepeda:
		if b.orang == null and (pilih == null or b.global_position.distance_to(g.me.global_position) > pilih.global_position.distance_to(g.me.global_position)):
			pilih = b
	pilih.global_transform = Transform3D(Basis(Vector3.UP, atan2(-hadap.z, hadap.x)), di)
	return pilih

## Motor pertama menunggu di halaman rumah pilihan pemain.
func parkir(p: Vector2, hadap: Vector2) -> void:
	var putar := atan2(-hadap.y, hadap.x)
	var luar := Vector2(-hadap.y, hadap.x)      # menjauhi pintu
	_garasi = [[Vector3(p.x - luar.x * 0.75, 0, p.y - luar.y * 0.75), putar], [Vector3(p.x, 0, p.y), putar]]
	for daftar in [sepeda, motor]:
		if not daftar.is_empty() and daftar[0].has_meta("rumah") and daftar[0].orang == null and (daftar == motor or g.rumahku().size() > 0):
			var t: Array = _garasi[int(daftar == motor)]
			daftar[0].transform = Transform3D(Basis(Vector3.UP, t[1]) * Basis(Vector3.RIGHT, -0.09), t[0])
	for id in milik:
		if milik[id].orang == null:
			_pasang_milik(id)

## Sepeda atau motor kosong yang terjangkau tangan, punya sendiri didahulukan. Selagi bermisi motornya ditinggal.
func dekat():
	var pilih = null
	var jarak := JANGKAU
	for b in milik.values() + sepeda + motor:
		if b is Motor and g.misi != null:
			continue
		var j: float = g.flat_dist(b.global_position, g.me.global_position) if b.orang == null else 99.0
		if j < jarak:
			jarak = j
			pilih = b
	return pilih

func tampil(ya: bool) -> void:
	akar.visible = ya
	akar.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
