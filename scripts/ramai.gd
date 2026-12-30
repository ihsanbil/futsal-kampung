extends RefCounted
## Yang bergerak di kampung selain orang: sepeda yang boleh dipakai siapa saja, angkot dan pikap di jalan raya, ayam di kebun.
## Orang di luar gang pertama (penghuni.gd) juga ditambahkan dari sini.

const Sepeda = preload("res://scripts/sepeda.gd")
const Motor = preload("res://scripts/motor.gd")
const Kendaraan = preload("res://scripts/kendaraan.gd")
const Ayam = preload("res://scripts/ayam.gd")
const Penghuni = preload("res://scripts/penghuni.gd")
const JANGKAU := 1.7
## [tempat, arah hadap, warna]
const SEPEDA := [
	[Vector3(-64.2, 0, 8.7), 0.3, Color("c22a2e")], [Vector3(-6.4, 0, 46.8), 1.2, Color("1f7a4d")], [Vector3(-6.2, 0, 30.5), 2.9, Color("2f6fb8")],
	[Vector3(45.9, 0, 4.7), 0.2, Color("e2b22c")], [Vector3(36.4, 0, 47.0), 0.1, Color("7a3f8c")], [Vector3(-57.0, 0, -17.2), 1.7, Color("d9730d")],
	[Vector3(60.6, 0, 9.5), 3.0, Color("2c8a78")], [Vector3(6.2, 0, -52.2), 0.4, Color("c22a2e")],
]
## Motor pinjaman: di depan rumah, dan di pangkalan ojek Jalan Raya.
const MOTOR := [[Vector3(-60.6, 0, 9.0), 0.15, 0], [Vector3(-14.5, 0, 46.9), -1.2, 2]]
## Andre berkeliling kampung lewat sisi kiri jalan.
const KELILING := [Vector3(64.6, 0, -50.9), Vector3(67.0, 0, -48.0), Vector3(67.0, 0, 26.2), Vector3(64.8, 0, 28.8), Vector3(-78.4, 0, 28.8), Vector3(-81.0, 0, 26.4), Vector3(-81.0, 0, -48.4), Vector3(-78.8, 0, -50.9)]

var g
var akar: Node3D
var sepeda := []
var motor := []
var ayam := []
var _milik := {}                # nama orang -> sepedanya sendiri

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
	for m in MOTOR:
		var b = Motor.new()
		akar.add_child(b)
		b.siap_bebek(m[2])
		b.transform = Transform3D(Basis(Vector3.UP, m[1]) * Basis(Vector3.RIGHT, -0.09), m[0])
		motor.append(b)
	for p in g.orang:
		if p.has_meta("cat"):
			var b = _sepeda(p.rumah + Vector3(0.75, 0, 0), 0.2, p.get_meta("cat"))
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

func _sepeda(di: Vector3, putar: float, w: Color):
	var b = Sepeda.new()
	akar.add_child(b)
	b.siap(w)
	b.transform = Transform3D(Basis(Vector3.UP, putar) * Basis(Vector3.RIGHT, -0.12), di)
	sepeda.append(b)
	return b

func sepeda_milik(p):
	return _milik.get(p.nama, null)

## Sepeda untuk balapan: yang kosong dan paling jauh dipindahkan ke garis mulai.
func pinjam(di: Vector3, hadap: Vector3):
	var pilih = null
	for b in sepeda:
		if b.orang == null and (pilih == null or b.global_position.distance_to(g.me.global_position) > pilih.global_position.distance_to(g.me.global_position)):
			pilih = b
	pilih.global_transform = Transform3D(Basis(Vector3.UP, atan2(-hadap.z, hadap.x)), di)
	return pilih

## Motor pertama menunggu di halaman rumah pilihan pemain.
func parkir(p: Vector2, hadap: Vector2) -> void:
	if motor[0].orang == null:
		motor[0].transform = Transform3D(Basis(Vector3.UP, atan2(-hadap.y, hadap.x)) * Basis(Vector3.RIGHT, -0.09), Vector3(p.x, 0, p.y))

## Sepeda atau motor kosong yang terjangkau tangan. Selagi bermisi motornya ditinggal.
func dekat():
	var pilih = null
	var jarak := JANGKAU
	for b in sepeda + (motor if g.misi == null else []):
		var j: float = g.flat_dist(b.global_position, g.me.global_position) if b.orang == null else 99.0
		if j < jarak:
			jarak = j
			pilih = b
	return pilih

func tampil(ya: bool) -> void:
	akar.visible = ya
	akar.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
