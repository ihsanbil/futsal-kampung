extends Node
## Menumpang kendaraan umum. Ojol dan taksi dipesan dari peta besar: pengemudi yang sedang lewat dijemputkan, menunggu di
## tepi jalan, lalu mengantar sampai jalan terdekat dari penandanya. Angkot disetop di jalan dan ikut trayeknya sendiri.

const Denah = preload("res://scripts/denah.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Jalur = preload("res://scripts/jalur.gd")
const Topi = preload("res://scripts/topi.gd")
const Naik = preload("res://scripts/naik.gd")

## nama, ongkos naik, ongkos tiap kilometer, kelas jalan terkecil yang dilewati, ikon
const JENIS := {"ojol": ["Ojol", 3, 2.0, 4, "motor"], "taksi": ["Taksi", 6, 3.0, 3, "taksi"], "angkot": ["Angkot", 3, 0.0, 2, "angkot"]}
const SABAR := 75.0             # pengemudi menunggu selama ini
const RAIH := 3.4               # sedekat ini baru bisa naik

var g                           # jelajah.gd
var jenis := ""                 # kosong: tidak ada pesanan
var tahap := ""                 # datang, tunggu, antar
var wahana = null               # ojol: orangnya (tetangga.gd); taksi dan angkot: kendaraan.gd
var ke := Vector2.ZERO
var nama := ""
var ongkos := 0
var _henti := Vector2.ZERO      # tempat kendaraannya berhenti di tahap ini
var _tunggu := 0.0
var _cek := 0.0
var _macet := 0.0
var _kiri := false              # minta turun
var _bonceng = null

## Duduk di belakang pengemudi: tubuhnya diatur naik.gd, sama seperti yang memegang setang.
class Bonceng extends RefCounted:
	var orang
	var motor = null
	var engkol := 0.0
	var tenaga_kayuh := 0.0
	var berdiri := 0.0
	var stang := 0.0
	var laju := 0.0
	var badan: Naik = null
	func ke_kerangka() -> Transform3D:
		return motor.ke_kerangka()
	func tempat_duduk() -> Vector3:
		return motor.tempat_duduk() + Vector3(-0.34, 0.045, 0)
	func condong() -> float:
		return 0.10 + 0.05 * clampf(laju / 12.0, 0.0, 1.0)
	func gagang(sisi: float) -> Vector3:
		return motor.tempat_duduk() + Vector3(0.02, 0.23, sisi * 0.195)
	func arah_jari(sisi: float) -> Vector3:
		return Vector3(0.93, -0.12, -sisi * 0.34)
	func pedal(sisi: float) -> Vector3:
		return Vector3(-0.27, 0.325, sisi * 0.215)
	func berpedal() -> bool:
		return false

func siap(jelajah) -> void:
	g = jelajah
	process_physics_priority = 5      # sesudah mobilnya bergerak

## Pemain sedang di atas atau di dalam kendaraannya.
func menumpang() -> bool:
	return tahap == "antar"

func ikon() -> String:
	return JENIS[jenis][4] if jenis != "" else ""

func di() -> Vector2:
	return Vector2(wahana.global_position.x, wahana.global_position.z)

func _laju() -> float:
	return wahana.naik.laju if jenis == "ojol" else wahana.laju

func _jalur():
	return wahana.jalur_kita if jenis == "ojol" else wahana.jalur

## Sisa jalannya, untuk tulisan di layar.
func sisa() -> float:
	return _jalur().sisa() if wahana != null else 0.0

## Kalimat pendek di bawah layar.
func teks() -> String:
	match tahap:
		"datang":
			return "%s menuju kamu, %s" % [JENIS[jenis][0], g.hud.peta.jarak_teks(sisa())]
		"tunggu":
			return "%s sudah menunggu" % JENIS[jenis][0]
		"antar":
			return "Naik angkot" if jenis == "angkot" else "%s, %s" % [nama, g.hud.peta.jarak_teks(sisa())]
	return ""

# ------------------------------------------------------------------ memesan
## Jalan terdekat dari titik itu yang boleh dilewati kendaraannya.
static func tepi_jalan(p: Vector2, maks: int) -> Vector2:
	if Denah.di_kampung(p):
		return Vector2(clampf(p.x, -84.0, 72.0), 52.0)
	for jauh in [60.0, 300.0]:
		var j: Dictionary = Daerah.aktif.jalan_dekat(p, jauh, false, maks)
		if not j.is_empty():
			return j["titik"]
	return Daerah.aktif.jalan_dekat(p, 600.0).get("titik", p)

func harga(jns: String, tujuan: Vector2) -> int:
	var lurus: float = Vector2(g.me.global_position.x, g.me.global_position.z).distance_to(tujuan)
	return int(JENIS[jns][1]) + ceili(lurus * 1.3 / 1000.0 * float(JENIS[jns][2]))

func _aku() -> Vector2:
	return Vector2(g.me.global_position.x, g.me.global_position.z)

## Memesan ojol atau taksi ke titik di peta. Mengembalikan alasan kalau tidak bisa, atau kosong.
func pesan(jns: String, tujuan: Vector2, nm: String) -> String:
	if g.lalin == null:
		return "Belum ada %s di sini" % String(JENIS[jns][0]).to_lower()
	if g.misi != null and g.misi.genting():
		return "Selesaikan misinya dulu"
	if menumpang() and jenis == jns:      # sudah di atasnya: ganti tujuan di tengah jalan
		ke = tujuan
		nama = nm
		ongkos = maxi(ongkos, harga(jns, tujuan))
		_antar()
		return ""
	if Data.koin < harga(jns, tujuan):
		return "Koinmu kurang"
	if _aku().distance_to(tujuan) < 60.0:
		return "Dekat, jalan kaki saja"
	batal()
	var w = g.lalin.sewa(jns)
	if w == null:
		return "Belum ada %s yang lewat" % String(JENIS[jns][0]).to_lower()
	jenis = jns
	wahana = w
	ke = tujuan
	nama = nm
	ongkos = harga(jns, tujuan)
	tahap = "datang"
	_jemput(true)
	return ""

func batal() -> void:
	if menumpang():
		turun()
	elif wahana != null:
		g.lalin.lepas(wahana)
		_kosong()

func _kosong() -> void:
	wahana = null
	jenis = ""
	tahap = ""
	_kiri = false
	_bonceng = null

## Rute dari satu titik ke titik lain di jalan, lengkap dengan lebar tiap ruasnya.
func _pasang(dari: Vector2, sampai: Vector2) -> void:
	var t := Denah.rute(dari, sampai)
	var bersih := PackedVector2Array([t[0]])
	for p in t:
		if p.distance_squared_to(bersih[-1]) > 0.09:
			bersih.append(p)
	if bersih.size() < 2:
		bersih.append(bersih[0] + Vector2(0.5, 0))
	# dari tepi jalan langsung ikut arah jalannya, tidak menyerong ke tengah dulu
	if bersih.size() > 2 and bersih[0].distance_to(bersih[1]) < 6.0 and absf((bersih[1] - bersih[0]).angle_to(bersih[2] - bersih[1])) > 0.8:
		bersih.remove_at(0)
	_henti = bersih[-1]
	bersih.append(_henti + (_henti - bersih[-2]).normalized() * 12.0)
	var j = Jalur.new(g._r)
	j.pakai(bersih, 4.0)
	j.ekor = 12.0
	for i in bersih.size() - 2:
		var m := bersih[i].lerp(bersih[i + 1], 0.5)
		if Denah.di_kampung(m):
			j.lebar[i] = 8.6
		else:
			var r: Dictionary = Daerah.aktif.jalan_dekat(m, 5.0)
			j.lebar[i] = Daerah.aktif.lebar_jalan(r["i"]) if not r.is_empty() else (j.lebar[i - 1] if i > 0 else 4.0)
	j.lebar[-2] = j.lebar[-3]
	j.lebar[-1] = j.lebar[-3]
	if jenis == "ojol":
		wahana.jalur_kita = j
	else:
		wahana.jalur = j
		wahana.tujuan = j.sisa()

## Kendaraannya datang dari jalan di sekitar pemain, di luar pandangan.
func _jemput(baru: bool) -> void:
	var maks: int = JENIS[jenis][3]
	var sini := tepi_jalan(_aku(), maks)
	_tunggu = 0.0
	if not baru:
		_pasang(di(), sini)
		return
	var pilih := Vector2.INF
	var pendek := 1e9
	for n in 6:
		var r: Array = g.lalin.cari_jalan(75.0, 190.0, mini(maks, 3), n * 2)
		if r.is_empty():
			break
		var L := Denah.panjang(Denah.rute(r[2], sini))
		if L > 70.0 and L < pendek:
			pendek = L
			pilih = r[2]
		if pendek < 260.0:
			break
	if pilih == Vector2.INF:
		pilih = Daerah.gerbang()[0 if sini.x > 0.0 else 1] if Denah.di_kampung(sini) else sini
	_pasang(pilih, sini)
	_letakkan()

## Kendaraan ditaruh di awal jalurnya, menghadap jalannya.
func _letakkan() -> void:
	var j = _jalur()
	var a: Array = j.di(0.0)
	if jenis == "ojol":
		g.lalin._pindah(wahana, j.lajur(0.0, 0.7), a[1])
		wahana.naik.laju = 5.0
	else:
		wahana.taruh(j.lajur(0.0, 1.9), a[1])
		wahana.laju = 6.0

# ------------------------------------------------------------------ naik dan turun
## Angkot lewat di dekat pemain yang bisa disetop, atau kendaraan pesanan yang sudah menunggu.
func terjangkau():
	if g.lalin == null or menumpang() or g.me.naik != null:
		return null
	if tahap == "tunggu" and di().distance_to(_aku()) < RAIH + (0.0 if jenis == "ojol" else wahana.panjang * 0.4):
		return wahana
	if tahap != "" and jenis != "angkot":
		return null
	for m in g.lalin.mobil:
		if m.singgah and m.visible and (not m.sewa or m == wahana):
			var v: Vector2 = Vector2(m.position.x, m.position.z) - _aku()
			var laju: float = m.laju
			if laju < 0.4 and v.length() < RAIH + 1.6 or laju >= 0.4 and v.length() < 19.0 and m.depan().dot(v) < 4.0 and not m.diam:
				return m
	return null

## Tulisan ajakan untuk hud: [ikon, tulisan].
func ajakan(m) -> Array:
	if m == wahana and (jenis != "angkot" or _laju() < 0.4):
		return [ikon(), "Naik " + String(JENIS[jenis][0]).to_lower()]
	return ["angkot", "Naik angkot, 3 koin" if m.laju < 0.4 else "Setop angkot"]

## Tombol bicara ditekan di depan kendaraan itu.
func ketuk(m) -> void:
	if m == wahana and jenis != "angkot" or m == wahana and _laju() < 0.4:
		if _laju() < 1.0:
			_naik()
		return
	if m.laju >= 0.4:      # melambaikan tangan ke angkot
		jenis = "angkot"
		wahana = m
		m.sewa = true
		m.tujuan = maxf(1.5, m.depan().dot(_aku() - Vector2(m.position.x, m.position.z)) + 0.4)
		tahap = "tunggu"
		_tunggu = 0.0
		g.me.hadap = m.global_position
		g.me.aksi("lambai", 1.1, 1.3)
		return
	jenis = "angkot"
	wahana = m
	m.sewa = true
	_naik()

func _naik() -> void:
	if jenis == "angkot":
		ongkos = 3
		if Data.koin < ongkos:
			g.hud.pesan("Koinmu kurang", "Ongkosnya 3 koin")
			batal()
			return
	g.siap_naik()
	Suara.main("klik", 0.5, 0.8)
	if jenis == "ojol":
		_masuk()
		return
	g.hud.gelap(func() -> void:
		if wahana != null:
			_masuk()
		g.hud.terang())

func _masuk() -> void:
	tahap = "antar"
	_kiri = false
	var me = g.me
	_bonceng = Bonceng.new()
	_bonceng.orang = me
	me.naik = _bonceng
	if jenis == "ojol":
		_bonceng.motor = wahana.naik
		var sk: Skeleton3D = me.model.find_children("*", "Skeleton3D", true, false)[0]
		var n := Naik.new()
		n.sepeda = _bonceng
		sk.add_child(n)
		sk.move_child(n, me.lembut.get_index() + 1)
		n.influence = 0.0
		_bonceng.badan = n
		create_tween().tween_property(n, "influence", 1.0, 0.34).set_trans(Tween.TRANS_SINE)
		Topi.helm(me.model, "ojol")
		wahana.kata("Pegangan, ya!", 1.8)
	else:
		me.visible = false
		wahana.diam = false
		wahana.tujuan = -1.0
	_ikut()
	me.reset_physics_interpolation()
	if jenis == "angkot":
		wahana._henti_t = -100.0
		g.hud.pesan("Naik angkot", "Bilang kiri kalau mau turun")
	else:
		_antar()

## Berangkat ke tujuan. Mobil diputar ke arah perginya selagi layarnya gelap.
func _antar() -> void:
	_pasang(di(), tepi_jalan(ke, JENIS[jenis][3]))
	_kiri = false
	if jenis != "ojol" and g.hud._hitam > 0.8:
		_letakkan()
		wahana.laju = 0.0

## Minta turun: kendaraannya berhenti dulu.
func turun() -> void:
	_kiri = true
	if jenis == "angkot":
		g.hud.sentil("Kiri, Bang!")

## Dilewati: langsung ke beberapa puluh meter sebelum tujuan.
func lewati() -> void:
	if not menumpang() or jenis == "angkot" or _kiri or sisa() < 160.0:
		return
	g.hud.gelap(func() -> void:
		if menumpang():
			var j = _jalur()
			var a: Vector2 = j.di(maxf(0.0, j.sisa() - 60.0))[0]
			g.hampar.siapkan(a)
			_pasang(a, _henti)
			_letakkan()
			_ikut()
			g.sesudah_pindah()
		g.hud.terang())

func _selesai() -> void:
	var me = g.me
	var w = wahana
	var muka: Vector2 = Vector2(me.facing.x, me.facing.z)
	var kiri := Jalur.kiri(muka)
	var p: Vector2 = di() + kiri * (0.85 if jenis == "ojol" else w.lebar * 0.5 + 0.75)
	if _bonceng.badan != null:
		_bonceng.badan.active = false
		_bonceng.badan.queue_free()
		Topi.lepas(me.model)
	me.naik = null
	me.model.rotation.z = 0.0
	me.visible = true
	me.taruh(Vector3(p.x, 0, p.y), Vector3(kiri.x, 0, kiri.y) if jenis != "ojol" else me.facing)
	me.reset_physics_interpolation()
	Data.koin = maxi(0, Data.koin - ongkos)
	Data.simpan()
	Suara.main("koin", 0.5, 0.8)
	Suara.main("klik", 0.5, 0.7)
	if jenis == "ojol":
		w.kata(["Makasih, ya. Bintang lima, dong!", "Sampai. Hati-hati, Bang!"][g._r.randi_range(0, 1)], 2.6)
	g.hud.pesan("Sampai" if not _kiri else "Turun", "%d koin" % ongkos)
	g.lalin.lepas(w, 3.0)
	_kosong()

## Pemain menempel di kendaraannya.
func _ikut() -> void:
	var me = g.me
	_bonceng.laju = _laju()
	if jenis == "ojol":
		var m = wahana.naik
		_bonceng.stang = m.stang
		me.global_position = wahana.global_position
		me.face_dir(wahana.facing)
		me.model.rotation = Vector3(0, PI, m.miring)
	else:
		var f: Vector2 = wahana.depan()
		me.global_position = wahana.global_position
		me.face_dir(Vector3(f.x, 0, f.y))

func _physics_process(_dt: float) -> void:
	if tahap == "antar" and jenis != "ojol" and g.laga == null:
		_ikut()

## Dipanggil jelajah.gd tiap langkah fisika, sesudah warga bergerak.
func langkah(dt: float) -> void:
	if tahap == "":
		return
	if not is_instance_valid(wahana):
		_kosong()
		return
	_cek -= dt
	_macet = _macet + dt if tahap != "tunggu" and not _kiri and _laju() < 0.3 else 0.0
	if _macet > 5.0 and jenis != "ojol":
		_macet = 0.0
		wahana.terobos = 5.0
	match tahap:
		"datang":
			var dekat: float = di().distance_to(_aku()) - (0.0 if jenis == "ojol" else wahana.panjang * 0.5)
			if _laju() < 0.3 and (sisa() < 3.5 or dekat < 4.5 or _macet > 3.0 and dekat < 22.0):
				tahap = "tunggu"
				_tunggu = 0.0
				Suara.main("klakson", 0.7, 1.35 if jenis == "ojol" else 1.0, wahana.global_position)
				g.hud.sentil("%s sudah sampai" % JENIS[jenis][0])
				if jenis == "ojol":
					wahana.kata("Atas nama %s?" % g.namaku(), 3.0)
			else:
				_kejar()
		"tunggu":
			_tunggu += dt
			if jenis == "angkot":
				if wahana.tujuan < 0.6 and _laju() < 0.4:
					wahana.diam = true
				if di().distance_to(_aku()) > 24.0 or _tunggu > 14.0:
					batal()
				return
			_kejar()
			if _tunggu > SABAR:
				g.hud.pesan("%s pergi" % JENIS[jenis][0], "Terlalu lama menunggu")
				batal()
		"antar":
			if jenis == "ojol":
				_ikut()
				wahana.rem = _kiri
			else:
				wahana.diam = _kiri
			if _laju() < 0.35 and (_kiri or jenis != "angkot" and sisa() < 3.5):
				_selesai()
			elif jenis == "angkot" and _jalur().habis and _laju() < 0.35:
				_kiri = true

## Pemain pindah tempat sebelum dijemput: pengemudinya menyusul.
func _kejar() -> void:
	if _cek > 0.0:
		return
	_cek = 2.5
	if tepi_jalan(_aku(), JENIS[jenis][3]).distance_to(_henti) > 22.0 and g.me.naik == null:
		tahap = "datang"
		_jemput(false)
