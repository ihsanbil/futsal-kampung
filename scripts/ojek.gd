extends RefCounted
## Ngojek dengan motor sendiri: menjemput warga, memboncengnya ke tempat yang ia mau, lalu dibayar menurut jaraknya.
## Penumpang yang senang memberi tip; yang diajak menabrak atau terlalu lama tidak. Mulainya dari Bang Togar di pangkalan.

const Tetangga = preload("res://scripts/tetangga.gd")
const WargaLuar = preload("res://scripts/warga_luar.gd")
const Tumpangan = preload("res://scripts/tumpangan.gd")
const Jalur = preload("res://scripts/jalur.gd")
const Motor = preload("res://scripts/motor.gd")
const Naik = preload("res://scripts/naik.gd")
const Topi = preload("res://scripts/topi.gd")
const Denah = preload("res://scripts/denah.gd")
const RAIH := 3.4
const SABAR := 45.0             # turun dari motor selama ini: berhenti ngojek
const LAJU := 6.5               # laju wajar, meter per detik; lebih lambat dari ini penumpangnya gelisah
const MACAM := ["jalan", "rumah"]

var g                           # jelajah.gd
var tahap := ""                 # motor, jemput, antar, jeda; kosong: tidak sedang ngojek
var orang = null                # penumpangnya
var senang := 100.0
var ongkos := 0
var dapat := 0                  # koin dan penumpang selama ngojek kali ini
var antaran := 0
var _asal := Vector2.ZERO
var _asal_nama := ""
var _ke := Vector2.ZERO
var _ke_nama := ""
var _waktu := 0.0
var _batas := 0.0
var _turun_t := 0.0
var _bonceng = null
var _pulang := []               # [orang, sisa detik]: yang sudah diantar, menghilang setelah tidak kelihatan
var _no := 0

func siap(jelajah) -> void:
	g = jelajah

func mulai() -> void:
	tahap = "motor"
	dapat = 0
	antaran = 0
	_turun_t = 0.0
	g.hud.pesan("Ngojek", "Naik motormu. Turun lama berarti selesai")

func jalan() -> bool:
	return tahap != ""

func _motor() -> bool:
	return g.me.naik is Motor and g.me.naik.has_meta("milik")

static func _dua(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

# ------------------------------------------------------------------ pesanan
## Semua tempat bernama yang bisa dijemput dan dituju: [nama, titik di tepi jalan, arah jalannya].
func _tempat() -> Array:
	var o := []
	for t in Denah.TEMPAT:
		if t[0] != "kebun" and t[0] != "saung":
			o.append([t[1] if t[0] != "rumah" else "Gapura Gang 27", t[3], Vector2.RIGHT])
	if g.hampar != null:
		var d = Denah.Daerah.aktif
		var aku := _dua(g.me.global_position)
		for t in d.tempat:
			if String(t[1]).length() < 3 or aku.distance_to(t[2]) > 1600.0:
				continue
			var j: Dictionary = d.jalan_dekat(t[2], 90.0, false, 6)
			if j.is_empty() or Denah.di_kampung(j["titik"]):
				continue
			var sisi: Vector2 = Jalur.kiri(j["arah"])
			var lebar := float(d.jalan[j["i"]].get("lebar", 4.0))
			o.append([t[1], j["titik"] + sisi * (lebar * 0.5 + 0.7) * signf((t[2] - j["titik"]).dot(sisi) + 0.001), j["arah"]])
	return o

func _pesanan() -> bool:
	var aku := _dua(g.me.global_position)
	var semua := _tempat()
	var jemput := semua.filter(func(t: Array) -> bool: return aku.distance_to(t[1]) > 30.0)
	jemput.sort_custom(func(a: Array, b: Array) -> bool: return aku.distance_squared_to(a[1]) < aku.distance_squared_to(b[1]))
	if jemput.is_empty():
		return false
	var dari: Array = jemput[g._r.randi_range(0, mini(4, jemput.size() - 1))]
	var tujuan := semua.filter(func(t: Array) -> bool: return (dari[1] as Vector2).distance_to(t[1]) > 110.0 and dari[1].distance_to(t[1]) < 950.0)
	if tujuan.is_empty():
		return false
	var ke: Array = tujuan[g._r.randi_range(0, tujuan.size() - 1)]
	_asal = dari[1]
	_asal_nama = dari[0]
	_ke = ke[1]
	_ke_nama = ke[0]
	_no += 1
	var o: Dictionary = WargaLuar.orang(MACAM[_no % 2], g._r.randi_range(0, 40), g._r)
	var p = Tetangga.new()
	g.add_child(p)
	p.siap_warga(g, o["baju"], 700 + _no * 17)
	p.batas = Vector2(1e5, 1e5)
	p.nama = o["nama"]
	p.sapaan = ["Ojek! Sini, sini!"]
	p.obrolan = ["Ke %s, ya." % _ke_nama]
	p.rumah = Vector3(_asal.x, 0, _asal.y)
	p.rumah_asal = p.rumah
	var hadap: Vector2 = (aku - _asal).normalized()
	p.arah_rumah = Vector3(hadap.x, 0, hadap.y)
	p.arah_asal = p.arah_rumah
	p.set_meta("sejak", 0)
	p.jauh_tampak = 90.0
	p.taruh(p.rumah, p.arah_rumah)
	g.orang.append(p)
	g.pasang_bayang()
	orang = p
	senang = 100.0
	tahap = "jemput"
	Suara.main("koin", 0.5, 1.4)
	g.hud.sentil("Jemput %s" % p.nama)
	return true

# ------------------------------------------------------------------ jalan
func langkah(dt: float) -> void:
	_bersihkan(dt)
	if tahap == "":
		return
	if g.misi != null or g.ribut != null:
		selesai()
		return
	var di_motor := _motor()
	_turun_t = 0.0 if di_motor else _turun_t + dt
	if _turun_t > SABAR:
		selesai()
		return
	match tahap:
		"motor":
			if di_motor and not _pesanan():
				selesai()
		"jeda":
			_waktu -= dt
			if _waktu <= 0.0 and di_motor and not _pesanan():
				selesai()
		"jemput":
			var p: Vector3 = orang.global_position
			if di_motor and g.flat_dist(p, g.me.global_position) < RAIH and g.me.naik.laju < 0.7:
				_naikkan()
		"antar":
			if not di_motor:      # pengemudinya turun di tengah jalan
				_turunkan(false)
				return
			_ikut()
			_waktu += dt
			if _waktu > _batas:
				senang = maxf(0.0, senang - 1.6 * dt)
			if _dua(g.me.global_position).distance_to(_ke) < 7.0 and g.me.naik.laju < 0.7:
				_turunkan(true)

## Motornya menabrak sesuatu.
func benturan() -> void:
	if tahap == "antar":
		senang = maxf(0.0, senang - 28.0)
		orang.kata(["Astaga! Pelan-pelan!", "Aduh, hati-hati, dong!", "Bang, saya punya anak!"][g._r.randi_range(0, 2)], 2.2)

func _naikkan() -> void:
	var p = orang
	g.orang.erase(p)
	p.visible = true
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.hentikan_aksi()
	p.lapis_lengan = ""
	p.collision_layer = 0
	_bonceng = Tumpangan.Bonceng.new()
	_bonceng.orang = p
	_bonceng.motor = g.me.naik
	p.naik = _bonceng
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	var n := Naik.new()
	n.sepeda = _bonceng
	sk.add_child(n)
	sk.move_child(n, p.lembut.get_index() + 1)
	n.influence = 0.0
	_bonceng.badan = n
	p.create_tween().tween_property(n, "influence", 1.0, 0.34).set_trans(Tween.TRANS_SINE)
	Topi.helm(p.model, "putih")
	_ikut()
	p.reset_physics_interpolation()
	tahap = "antar"
	var jarak := _asal.distance_to(_ke) * 1.3
	ongkos = 6 + roundi(jarak / 34.0)
	_batas = 10.0 + jarak / LAJU
	_waktu = 0.0
	Suara.main("klik", 0.5, 0.8)
	p.kata("Ke %s, ya." % _ke_nama, 2.6)

func _ikut() -> void:
	var m = _bonceng.motor
	_bonceng.laju = m.laju
	_bonceng.stang = m.stang
	orang.global_position = g.me.global_position
	orang.face_dir(g.me.facing)
	orang.model.rotation = Vector3(0, PI, m.miring)

func _turunkan(sampai: bool) -> void:
	var p = orang
	orang = null
	_bonceng.badan.active = false
	_bonceng.badan.queue_free()
	_bonceng = null
	Topi.lepas(p.model)
	p.naik = null
	p.model.rotation.z = 0.0
	var f: Vector3 = g.me.facing
	var kiri: Vector3 = f.cross(Vector3.UP) * -1.0
	p.taruh(g.me.global_position + kiri * 0.95 - f * 0.2, kiri)
	p.reset_physics_interpolation()
	p.rumah = p.global_position
	p.rumah_asal = p.rumah
	p.arah_rumah = -kiri
	p.arah_asal = p.arah_rumah
	p._sapa_t = 30.0
	g.orang.append(p)
	_pulang.append([p, 6.0])
	if not sampai:
		p.kata("Lho, kok berhenti di sini?", 3.0)
		p.aksi("geleng")
		tahap = "jeda"
		_waktu = 3.0
		return
	var tip := roundi(ongkos * 0.5 * senang / 100.0) if senang >= 60.0 else 0
	Data.koin += ongkos + tip
	Data.jelajah["ojek"] = int(Data.jelajah.get("ojek", 0)) + 1
	Data.simpan()
	dapat += ongkos + tip
	antaran += 1
	Suara.main("koin", 0.9)
	p.kata("Mantap, bintang lima!" if tip > 0 else ("Makasih, ya." if senang >= 30.0 else "Lain kali saya jalan kaki saja."), 3.0)
	p.aksi("lambai" if senang >= 30.0 else "geleng", 1.6)
	g.hud.sentil("+%d koin%s" % [ongkos + tip, ", tip %d" % tip if tip > 0 else ""])
	tahap = "jeda"
	_waktu = 3.5

func selesai() -> void:
	if tahap == "antar" and _bonceng != null:
		_turunkan(false)
	elif orang != null:
		_pulang.append([orang, 0.0])
		orang = null
	var sudah := antaran > 0
	tahap = ""
	g.hud.peta.hapus()
	g.hud.pesan("Selesai ngojek", "%d penumpang, %d koin" % [antaran, dapat] if sudah else "Datang lagi ke pangkalan kapan saja")

func _bersihkan(dt: float) -> void:
	for x in _pulang.duplicate():
		x[1] -= dt
		var p = x[0]
		if x[1] <= 0.0 and not p.diajak and (not p.visible or not p.tampak or g.flat_dist(p.global_position, g.me.global_position) > 60.0):
			_pulang.erase(x)
			g.orang.erase(p)
			g.pasang_bayang()
			p.queue_free()

# ------------------------------------------------------------------ keterangan
func tujuan() -> Array:
	match tahap:
		"jemput":
			return [_asal, "Jemput " + orang.nama]
		"antar":
			return [_ke, _ke_nama]
	return []

func teks() -> String:
	var aku := _dua(g.me.global_position)
	match tahap:
		"motor":
			return "Naik motormu"
		"jemput":
			return "Jemput %s di %s" % [orang.nama, _asal_nama]
		"antar":
			return "Antar ke %s, %d m" % [_ke_nama, roundi(aku.distance_to(_ke) / 10.0) * 10]
	return "Menunggu pesanan"
