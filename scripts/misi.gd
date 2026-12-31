extends RefCounted
## Mesin misi Jelajah Kampung. Naskahnya di cerita.gd: satu misi = beberapa langkah, satu langkah = satu tujuan.
## Gagal mengulang dari langkah itu. Selama misi, kampungnya tetap bebas dijelajahi kecuali langkahnya berwaktu.
## Orang yang dipindah misi pulang sendiri ke tempatnya saat tidak kelihatan (jelajah.gd, _pulangkan_warga).

const Denah = preload("res://scripts/denah.gd")
const Cerita = preload("res://scripts/cerita.gd")
const Ujian = preload("res://scripts/ujian.gd")
const Ribut = preload("res://scripts/ribut.gd")
const Sepeda = preload("res://scripts/sepeda.gd")
const Pernik = preload("res://scripts/pernik.gd")
const KUNING := Color("ffc21a")
const LAJU_KABUR := 2.0          # buru: tambahan laju di awal dan saat hampir tertangkap

var g                           # jelajah.gd
var misi := {}
var ke := -1                    # nomor langkah
var L := {}                     # langkah yang sedang jalan
var maju := 0
var perlu := 0
var sisa := -1.0                # detik tersisa; di bawah nol berarti tidak berwaktu
var penuh := 1.0
var curiga := 0.0               # ikuti: 1 berarti ketahuan
var gagal := ""                 # menunggu pilihan "coba lagi"
var hasil := ""                 # "selesai" atau "batal"
var tunggu := 0.0               # aba-aba balapan
var _t := 0.0
var _sibuk := false             # adegan atau layar gelap sedang jalan
var _awal := []                 # tempat dan arah saat langkah ini dimulai
var _benda := []                # [simpul, titik, sudah]
var _cincin := []
var _sisa_orang := []           # tanya: yang belum didatangi
var _lawan = null
var _bawaan: Node3D = null
var _sp = null                  # sepeda balap kita
var _r := RandomNumberGenerator.new()
var _jauh_t := 0.0
var _kabur_t := 0.0
var _kabur_n := 0
var _bola_lalu := Vector3.ZERO

func mulai(jelajah, isi: Dictionary) -> void:
	g = jelajah
	misi = isi
	_r.randomize()
	_lanjut()

func orang(n: String):
	return g.cari(n)

static func v3(p) -> Vector3:
	return Vector3(p.x, 0, p.y) if p is Vector2 else p

# ------------------------------------------------------------------ langkah
func _lanjut() -> void:
	ke += 1
	_bersih()
	if ke >= misi["langkah"].size():
		hasil = "selesai"
		return
	L = misi["langkah"][ke]
	_mulai()

func _mulai() -> void:
	_bersih()
	maju = 0
	perlu = 0
	_t = 0.0
	curiga = 0.0
	_jauh_t = 0.0
	sisa = -1.0
	_awal = [g.me.global_position, g.me.facing]
	for n in L.get("taruh", {}):
		pindah(orang(n), v3(L["taruh"][n][0]), v3(L["taruh"][n][1]))
	for n in _nama_orang():
		orang(n).hadir = true
	_bawa(L.get("bawa", ""))
	if L.get("sepeda", false) and g.me.naik == null and not g.ramai.sepeda.any(func(b) -> bool: return b.orang == null and g.flat_dist(b.global_position, g.me.global_position) < 6.0):
		var d := _lapang(g.me.global_position, -g.me.facing)
		g.ramai.pinjam(g.me.global_position + d * 1.6, d.cross(Vector3.UP))
	match L["j"]:
		"temui":
			_waktu([orang(L["o"]).global_position])
		"tanya":
			_sisa_orang = (L["o"] as Array).duplicate()
			perlu = _sisa_orang.size()
			_waktu(_sisa_orang.map(func(n: String) -> Vector3: return orang(n).global_position))
		"ke":
			_waktu([v3(L["ke"])])
			_cincin = [_lingkar(v3(L["ke"]), float(L.get("r", 2.0)))]
		"ambil":
			perlu = L["di"].size()
			_waktu(L["di"])
			for d in L["di"]:
				var b: Node3D = Pernik.benda(L.get("benda", ""))
				g.add_child(b)
				b.position = d
				b.rotation.y = _r.randf() * TAU
				_benda.append([b, d, false])
		"keliling":
			perlu = L["titik"].size()
			_waktu(L["titik"].map(v3))
			_cincin = [_lingkar(v3(L["titik"][0]), 1.6)]
		"sasaran":
			perlu = L["di"].size()
			_waktu([])
			for d in L["di"]:
				var b: Node3D = Pernik.sasaran(L["benda"], d, L.get("dari", g.me.global_position))
				g.add_child(b)
				_benda.append([b, d, false])
			g.keluarkan_bola(true)
			_bola_lalu = g.ball.global_position
		"ayam":
			perlu = int(L["n"])
			_waktu([])
			for a in g.ramai.ayam:
				a.lepas_semua()
				a.lari = true
		"juggling", "oper":
			_ujian()
		"lawan":
			_layar(func() -> void: _mulai_ribut())
		"ikuti", "buru":
			var p = orang(L["o"])
			perlu = 0
			p.tugas = {"j": "jalur", "jalur": L["jalur"].map(v3), "n": 0, "laju": float(L["laju"]), "lirik": L["j"] == "ikuti"}
			_waktu([])
			if L["j"] == "buru":      # mendorong dulu, baru lari: selisih awalnya tidak bisa ditutup seketika
				g.me.aksi("kena")
				Suara.main("rebut", 0.8, 1.0, g.me.global_position)
				p.tugas["laju"] += LAJU_KABUR
				_kabur_t = 4.5
				_kabur_n = 2
		"kawal":
			var p = orang(L["o"])
			p.tugas = {"j": "ikut", "laju": float(L.get("laju", 4.2))}
			_waktu([])
		"balap":
			_layar(func() -> void: _garis_mulai())
		"adegan":
			_adegan(orang(L["o"]), L["k"])
		"gelap":
			_sibuk = true
			g.hud.gelap(func() -> void:
				g.turun()
				g.me.taruh(v3(L["aku"][0]), v3(L["aku"][1]))
				g.arahkan_kamera(v3(L["aku"][1]))
				g.hud.pesan(L["t"])
				g.pulangkan_warga(true)
				g.hud.terang()
				_sibuk = false
				_lanjut())
	if ke == 0 and L["j"] == "temui" and g.flat_dist(orang(L["o"]).global_position, g.me.global_position) < 4.0:
		bicara(orang(L["o"]))      # baru saja diajak bicara: langsung ke ceritanya

func _nama_orang() -> Array:
	var o = L.get("o", [])
	var a: Array = o.duplicate() if o is Array else ([o] if o != "" else [])
	if L.has("lihat"):
		a.append(L["lihat"])
	if L.get("ke") is String:
		a.append(L["ke"])
	return a

## Batas waktu dari jarak jalan sungguhan: tiap titik didatangi dari yang terdekat, ditambah beberapa detik napas.
func _waktu(titik: Array) -> void:
	if L.has("detik") and L["j"] != "oper":
		sisa = float(L["detik"])
	elif L.has("laju") and not titik.is_empty():
		var p := titik.duplicate()
		var di: Vector3 = g.me.global_position
		var m := 0.0
		while not p.is_empty():
			if L["j"] != "keliling":
				p.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(di) < b.distance_to(di))
			var t: Vector3 = p.pop_front()
			m += Denah.panjang(Denah.rute(Vector2(di.x, di.z), Vector2(t.x, t.z)))
			di = t
		sisa = m / float(L["laju"]) + 4.0 + 2.5 * (titik.size() - 1)
	penuh = maxf(sisa, 0.1)

## Tiap langkah fisika.
func langkah(dt: float) -> void:
	if hasil != "" or gagal != "" or _sibuk or g.state != "play":
		return
	_t += dt
	for i in _cincin.size():
		_cincin[i].rotation.y += dt * 0.8
	if tunggu > 0.0:
		_aba(dt)
		return
	if sisa >= 0.0 and g.ngobrol == null:
		sisa -= dt
		if sisa <= 0.0:
			_kalah(L.get("gagal", "Waktu habis"))
			return
		if sisa < 5.0 and int(sisa) != int(sisa + dt):
			Suara.main("klik", 0.7, 1.6)
	var p: Vector3 = g.me.global_position
	match L["j"]:
		"ke":
			if g.flat_dist(p, v3(L["ke"])) < float(L.get("r", 2.0)) and g.ngobrol == null:
				if L.has("gerak"):
					g.me.aksi(L["gerak"])
				Suara.main("koin", 0.7)
				_lanjut()
		"ambil":
			for i in _benda.size():
				var b: Array = _benda[i]
				if b[2] or L.get("urut", false) and i != maju or g.flat_dist(p, b[1]) > 1.05 or g.me.naik != null:
					continue
				b[2] = true
				var kt: Array = L.get("kata", [])
				g.me.aksi("pungut")
				var s: Node3D = b[0]
				s.create_tween().tween_property(s, "scale", Vector3.ONE * 0.01, 0.25).set_delay(0.35)
				Suara.main("koin", 0.7, 1.0 + 0.06 * maju)
				if maju < kt.size():
					g.hud.pesan("", kt[maju])
				maju += 1
				if maju >= perlu:
					_jeda(1.1)
				break
		"keliling":
			if g.flat_dist(p, v3(L["titik"][maju])) < 2.0:
				maju += 1
				Suara.main(L.get("bunyi", "koin"), 0.9, 1.0, g.me.global_position)
				g.hud.sentil("%d/%d" % [maju, perlu])
				if maju >= perlu:
					_lanjut()
				else:
					_cincin[0].position = v3(L["titik"][maju])
		"sasaran":
			_kena_sasaran()
		"ayam":
			for a in g.ramai.ayam:
				if not a.tertangkap and maju < perlu and g.flat_dist(p, a.global_position) < 0.72 and g.me.naik == null:
					a.tangkap()
					maju += 1
					g.me.aksi("pungut", -1.0, 1.5)
					g.hud.sentil("Dapat %d dari %d" % [maju, perlu])
					if maju >= perlu:
						_jeda(0.9)
					break
		"ikuti":
			_mengikuti(dt)
		"buru":
			var o = orang(L["o"])
			var j: float = g.flat_dist(p, o.global_position)
			_kabur_t -= dt
			if _kabur_t <= 0.0 and _kabur_t + dt > 0.0:
				o.tugas["laju"] -= LAJU_KABUR
			if j < 2.3 and _kabur_t < -1.0 and _kabur_n > 0 and g.me.flat_speed() > 2.0:      # hampir kena: tancap gas lagi
				_kabur_n -= 1
				_kabur_t = 2.6
				o.tugas["laju"] += LAJU_KABUR
				o.kata(["Awas, minggir!", "Jangan kejar aku!", "Ampun!"][_r.randi() % 3], 1.6)
			if j < 1.15 and _t > 1.5:
				o.tugas = {}
				o.move_dir = Vector3.ZERO
				g.hud.sentil("Kena!")
				_lanjut()
			elif j > 42.0:
				_kalah("%s lolos" % L["o"])
			elif o.tugas.get("usai", false):      # jalurnya habis: berputar lagi, makin lama makin capek
				o.tugas["n"] = 0
				o.tugas["usai"] = false
				o.tugas["laju"] = maxf(4.4, float(o.tugas["laju"]) - 0.7)
		"kawal":
			var o = orang(L["o"])
			var t := _titik_kawal()
			var j: float = g.flat_dist(p, o.global_position)
			_jauh_t = _jauh_t + dt if j > 16.0 else 0.0
			if g.flat_dist(p, t) < 3.4 and g.flat_dist(o.global_position, t) < 5.5:
				o.tugas = {}
				_lanjut()
			elif _jauh_t > 6.0:
				_kalah("%s tertinggal" % L["o"])
		"balap":
			_balapan()

func _titik_kawal() -> Vector3:
	return orang(L["ke"]).global_position if L["ke"] is String else v3(L["ke"])

func _jeda(lama: float) -> void:
	_sibuk = true
	g.get_tree().create_timer(lama, false).timeout.connect(func() -> void:
		_sibuk = false
		if hasil == "":
			_lanjut())

func _layar(cb: Callable) -> void:
	_sibuk = true
	g.hud.gelap(func() -> void:
		_sibuk = false
		if hasil == "":
			cb.call()
		g.hud.terang())

# ------------------------------------------------------------------ bicara
## Tombol bicara ditekan di dekat orang ini. Benar kalau misi yang menjawab.
func bicara(p) -> bool:
	if _sibuk or gagal != "" or hasil != "":
		return false
	if L["j"] == "temui" and p.nama == L["o"]:
		_adegan(p, L["k"])
		return true
	if L["j"] == "tanya" and p.nama in _sisa_orang:
		_sisa_orang.erase(p.nama)
		maju += 1
		_sibuk = true
		g.obrolkan(L["k"][p.nama], p, func() -> void:
			_sibuk = false
			if _sisa_orang.is_empty():
				_lanjut())
		return true
	return false

func _adegan(p, k: Array) -> void:
	_sibuk = true
	var ayo := func() -> void:
		g.obrolkan(k, p, func() -> void:
			_sibuk = false
			_lanjut())
	if g.flat_dist(p.global_position, g.me.global_position) < 4.5 and p.visible and not L.has("lihat"):
		ayo.call()
		return
	# orangnya jauh: dikumpulkan dulu selagi layar gelap
	g.hud.gelap(func() -> void:
		g.turun()
		var maju_: Vector3 = _lapang(g.me.global_position, g.me.facing)
		pindah(p, g.me.global_position + maju_ * 1.7, -maju_, true)
		if L.has("lihat"):
			pindah(orang(L["lihat"]), g.me.global_position + maju_ * 2.3 + maju_.cross(Vector3.UP) * 1.1, -maju_, true)
		g.arahkan_kamera(maju_)
		g.hud.terang()
		ayo.call())

## Arah di sekitar titik itu yang tidak terhalang tembok.
func _lapang(di: Vector3, mau: Vector3) -> Vector3:
	var ruang: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, PI]:
		var d := mau.rotated(Vector3.UP, a)
		if ruang.intersect_ray(PhysicsRayQueryParameters3D.create(di + Vector3(0, 0.6, 0), di + Vector3(0, 0.6, 0) + d * 2.8, 8)).is_empty():
			return d
	return mau

## Memindahkan orang. Kalau pemain bisa melihatnya, ia berjalan sendiri ke sana.
func pindah(p, ke_: Vector3, arah: Vector3, langsung := false) -> void:
	p.hadir = true
	p.rumah = ke_
	p.arah_rumah = arah.normalized()
	p.tugas = {}
	if langsung or g.flat_dist(p.global_position, ke_) > 6.0:
		if p.naik != null:
			p.naik.turuni()
		p.kalah = false
		p.taruh(ke_, p.arah_rumah)

# ------------------------------------------------------------------ sasaran bola
func _kena_sasaran() -> void:
	var b: Vector3 = g.ball.global_position
	var a := _bola_lalu
	_bola_lalu = b
	if g.di_tas or g.ball.holder != null or a.distance_to(b) > 3.0:
		return
	for s in _benda:
		if s[2]:
			continue
		var t := Geometry3D.get_closest_point_to_segment(s[1], a, b)
		if t.distance_to(s[1]) < (0.42 if L["benda"] == "sasaran" else 0.34):
			s[2] = true
			maju += 1
			Pernik.jatuhkan(s[0], (b - a) * 60.0)
			Suara.main("koin", 0.9, 1.0 + 0.06 * maju)
			g.hud.sentil("Kena!")
			if maju >= perlu:
				_jeda(0.9)
			return

## Tendangan dibantu ke sasaran yang ada di depan: titiknya, atau null.
func incaran(arah: Vector3):
	if L.get("j") != "sasaran":
		return null
	var pilih = null
	var baik := 0.42
	for s in _benda:
		if s[2]:
			continue
		var d: Vector3 = s[1] - g.me.global_position
		d.y = 0
		var a := arah.angle_to(d.normalized())
		if d.length() < 17.0 and a < baik:
			baik = a
			pilih = s[1]
	if pilih == null:
		return null
	# makin jauh makin mudah meleset
	var j: float = g.flat_dist(pilih, g.me.global_position)
	var m := 0.012 * maxf(0.0, j - 4.0)
	return pilih + Vector3(_r.randfn(0.0, m), _r.randfn(0.0, m), _r.randfn(0.0, m))

# ------------------------------------------------------------------ mengikuti diam-diam
func _mengikuti(dt: float) -> void:
	var o = orang(L["o"])
	var d: Vector3 = g.me.global_position - o.global_position
	d.y = 0
	var j := d.length()
	if o.tugas.get("usai", false):
		o.tugas = {}
		_lanjut()
		return
	var lihat: bool = o.facing.dot(d.normalized()) > 0.25 and j < 13.0
	var naik := 0.0
	if j < 3.2:
		naik = 1.1
	elif lihat:
		naik = 0.75 if g.me.flat_speed() > 0.6 else 0.3
	elif j < 7.0 and g.me.flat_speed() > 5.0:      # lari di belakangnya kedengaran
		naik = 0.5
	curiga = clampf(curiga + (naik if naik > 0.0 else -0.35) * dt, 0.0, 1.0)
	_jauh_t = _jauh_t + dt if j > 26.0 else 0.0
	if curiga >= 1.0:
		o.tugas = {}
		o.kata("Kamu ngikutin aku?", 2.0)
		_kalah("Ketahuan")
	elif _jauh_t > 3.0:
		_kalah("Kehilangan jejak")

# ------------------------------------------------------------------ juggling, oper, berantem
func _ujian() -> void:
	g.turun()
	g.ujian = Ujian.new()
	g.ujian.mulai(g, L["j"], L)
	g.hud.pesan(g.ujian.judul(), g.ujian.petunjuk())
	_sibuk = true

## Dari jelajah.gd sesudah ujian atau berantem selesai.
func usai(lulus: bool, alasan: String) -> void:
	_sibuk = false
	if lulus:
		_lanjut()
	else:
		_kalah(alasan)

func _mulai_ribut() -> void:
	g.turun()
	if not g.di_tas:
		g.simpan_bola()
	var daftar := []
	var d := _lapang(g.me.global_position, g.me.facing)
	var a: Array = L["o"]
	for i in a.size():
		var p = orang(a[i])
		if g.flat_dist(p.global_position, g.me.global_position) > 5.0 or a.size() > 1:
			pindah(p, g.me.global_position + d * 2.6 + d.cross(Vector3.UP) * (i - 0.5 * (a.size() - 1)) * 1.8, -d, true)
		daftar.append(p)
	g.arahkan_kamera(d)
	g.ribut = Ribut.new()
	g.ribut.mulai(g, daftar, int(L.get("kuat", 1)))
	g.hud.pesan("Berantem!", "Kuning: tangkis. Merah: menghindar")
	Suara.main("peluit", 0.5)
	_sibuk = true

# ------------------------------------------------------------------ balapan
## Lintasan balapnya: dari cerita.gd, atau titik jalan desa dari cerita_daerah.gd.
func _jalur() -> Array:
	return L["titik"] if L.has("titik") else Cerita.JALUR[L["jalur"]]

func _garis_mulai() -> void:
	g.turun()
	if not g.di_tas:
		g.simpan_bola()
	var j: Array = _jalur()
	var a := v3(j[0])
	var d := (v3(j[1]) - a).normalized()
	var s := d.cross(Vector3.UP)
	_sp = g.ramai.pinjam(a - s * 0.9, d)
	g.me.taruh(a - s * 0.9, d)
	_sp.naiki(g.me)
	g.arahkan_kamera(d)
	_lawan = null
	if L["o"] != "":
		_lawan = orang(L["o"])
		_lawan.hadir = true
		_lawan.visible = true
		_lawan.process_mode = Node.PROCESS_MODE_INHERIT
		if _lawan.naik == null:
			var s2 = g.ramai.sepeda_milik(_lawan)
			if s2 == null:
				s2 = g.ramai.sepeda_kosong(_sp, a + s * 0.9, d)
			s2.naiki(_lawan)
		_lawan.taruh(a + s * 0.9, d)
		_lawan.naik.laju = 0.0
		_lawan.tugas = {"j": "balap", "jalur": j.map(v3), "n": 1, "kuat": float(L["kuat"]), "jalan": false}
	maju = 1
	perlu = j.size()
	if L.has("laju"):
		sisa = Denah.panjang(PackedVector2Array(j)) / float(L["laju"]) + 3.0
		penuh = sisa
	_cincin = [_lingkar(v3(j[1]), 2.6), _lingkar(v3(j[mini(2, j.size() - 1)]), 1.7)]
	tunggu = 3.6

func _aba(dt: float) -> void:
	var lalu := ceili(tunggu)
	tunggu -= dt
	if ceili(tunggu) != lalu and tunggu > 0.0:
		g.hud.pesan(str(ceili(tunggu)))
		Suara.main("klik", 0.9, 0.9)
	if tunggu <= 0.0:
		g.hud.pesan("Jalan!")
		Suara.main("peluit", 0.8)
		if _lawan != null:
			_lawan.tugas["jalan"] = true

func _balapan() -> void:
	var j: Array = _jalur()
	if g.me.naik == null:
		_jauh_t += 1.0 / 60.0
		if _jauh_t > 8.0:
			_kalah("Kamu turun dari sepeda")
		return
	_jauh_t = 0.0
	if g.flat_dist(g.me.global_position, v3(j[maju])) < 4.0:
		maju += 1
		Suara.main("koin", 0.6, 1.0 + 0.03 * maju)
		if maju >= j.size():
			g.hud.pesan("Menang!" if _lawan != null else "Selesai!")
			Suara.main("naik", 0.8)
			_usai_balap()
			_jeda(1.4)
			return
		_cincin[0].position = v3(j[maju])
		_cincin[1].position = v3(j[mini(maju + 1, j.size() - 1)])
	if _lawan != null and _lawan.tugas.get("usai", false):
		_usai_balap()
		_kalah("%s duluan sampai" % L["o"])

func _usai_balap() -> void:
	if _lawan != null:
		if _lawan.naik != null and g.ramai.sepeda_milik(_lawan) == null:      # sepedanya pinjaman
			_lawan.naik.turuni()
		_lawan.tugas = {}
		_lawan = null

## Siapa yang di depan: 1 atau 2.
func urutan() -> int:
	if _lawan == null:
		return 1
	var n: int = _lawan.tugas.get("n", 0)
	if n != maju:
		return 1 if maju > n else 2
	var t := v3(_jalur()[mini(maju, perlu - 1)])
	return 1 if g.flat_dist(g.me.global_position, t) <= g.flat_dist(_lawan.global_position, t) else 2

# ------------------------------------------------------------------ gagal dan beres-beres
func _kalah(sebab: String) -> void:
	gagal = sebab
	sisa = -1.0
	if g.me.lintas != "":
		g.me.selesai_juggling()
	Suara.main("ooh", 0.5)
	g.me.move_dir = Vector3.ZERO
	g.hud.dialog(misi["judul"], sebab + ".", [["Coba lagi", "misi_ulang"], ["Nanti saja", "misi_batal"]])

func pilih(perintah: String) -> void:
	if gagal == "":
		return
	g.hud.dialog("", "", [])
	if perintah != "misi_ulang":
		batal()
		return
	_sibuk = true
	g.hud.gelap(func() -> void:
		gagal = ""
		_sibuk = false
		g.turun()
		g.me.taruh(_awal[0], _awal[1])
		g.arahkan_kamera(_awal[1])
		_mulai()
		g.hud.terang())

func batal() -> void:
	gagal = ""
	hasil = "batal"

func _bersih() -> void:
	for b in _benda:
		if is_instance_valid(b[0]):
			b[0].queue_free()
	_benda = []
	for c in _cincin:
		c.queue_free()
	_cincin = []
	tunggu = 0.0
	if L.get("j") == "ayam":
		for a in g.ramai.ayam:
			a.lari = false
	for n in _nama_orang() if not L.is_empty() else []:
		if n != "":
			orang(n).tugas = {}
	_usai_balap()
	_bawa("")

func bersihkan() -> void:
	_bersih()
	if g.ramai != null:
		for a in g.ramai.ayam:
			a.lepas_semua()

## Barang di tangan kanan selama langkah ini.
func _bawa(apa: String) -> void:
	if _bawaan != null:
		_bawaan.queue_free()
		_bawaan = null
	if apa == "":
		return
	var sk: Skeleton3D = g.me.model.find_children("*", "Skeleton3D", true, false)[0]
	_bawaan = BoneAttachment3D.new()
	_bawaan.bone_name = "hand_r"
	sk.add_child(_bawaan)
	_bawaan.add_child(Pernik.di_tangan(apa))

func _lingkar(di: Vector3, r: float) -> Node3D:
	var c := Pernik.lingkar(r, KUNING)
	g.add_child(c)
	c.position = di
	return c

# ------------------------------------------------------------------ untuk hud dan peta
## Orang ini sedang ditunggu misi: tombolnya kuning, dan ia berhenti kalau didekati.
func menunggu(p) -> bool:
	if hasil != "" or L.is_empty():
		return false
	return L["j"] == "temui" and p.nama == L["o"] or L["j"] == "tanya" and p.nama in _sisa_orang

## Waktu berjalan atau adegan: pintasan seperti angkot dan pulang ditutup.
func genting() -> bool:
	return sisa >= 0.0 or _sibuk or gagal != "" or L.get("j", "") in ["balap", "buru", "ikuti", "kawal", "lawan"]

func diam() -> bool:
	return tunggu > 0.0 or L.get("j", "") == "buru" and _t < 1.1 or gagal != "" or _sibuk and L.get("j", "") in ["adegan", "gelap", "balap"]

func teks() -> String:
	if L.is_empty() or hasil != "":
		return ""
	if L.has("t") and L["j"] != "gelap":
		return L["t"]
	match L["j"]:
		"temui":
			return "Temui %s" % L["o"]
		"ayam":
			return "Tangkap ayamnya"
		"balap":
			return "Kalahkan %s" % L["o"] if L["o"] != "" else "Lewati semua lingkaran"
		"ikuti":
			return "Ikuti %s, jangan sampai ketahuan" % L["o"]
		"buru":
			return "Kejar %s" % L["o"]
	return ""

func hitungan() -> String:
	match L.get("j", ""):
		"balap":
			return ("%d/%d" % [maju - 1, perlu - 1]) + ("" if _lawan == null else ", urutan %d" % urutan())
		"tanya", "ambil", "keliling", "sasaran", "ayam":
			return "%d/%d" % [maju, perlu]
	return ""

## Titik tujuan sekarang: [Vector2, nama] atau [].
func tujuan() -> Array:
	if hasil != "" or L.is_empty() or L.get("sembunyi", false):
		return []
	var p: Vector3 = g.me.global_position
	var a := []
	match L["j"]:
		"temui":
			if L.get("area", false):
				return [_kabur(orang(L["o"]).global_position), teks()]
			a = [orang(L["o"]).global_position]
		"ikuti", "buru":
			a = [orang(L["o"]).global_position]
		"kawal":
			a = [_titik_kawal()]
		"tanya":
			a = _sisa_orang.map(func(n: String) -> Vector3: return orang(n).global_position)
		"ke":
			a = [v3(L["ke"])]
		"keliling":
			a = [v3(L["titik"][mini(maju, perlu - 1)])]
		"balap":
			a = [v3(_jalur()[mini(maju, perlu - 1)])] if perlu > 0 else []
		"ambil":
			for i in _benda.size():
				if not _benda[i][2] and (not L.get("urut", false) or i == maju):
					a.append(_benda[i][1])
		"sasaran":
			for b in _benda:
				if not b[2]:
					a.append(b[1])
		"ayam":
			for x in g.ramai.ayam:
				if not x.tertangkap:
					a.append(x.global_position)
	if a.is_empty():
		return []
	a.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_to(p) < y.distance_to(p))
	return [Vector2(a[0].x, a[0].z), teks()]

## Tujuan yang hanya kira-kira: tengahnya digeser, jadi pemain tetap mencari.
func _kabur(p: Vector3) -> Vector2:
	return Vector2(p.x - 6.0, p.z + 5.0)

func tanda() -> Array:
	var o := []
	if hasil != "" or L.is_empty() or L.get("sembunyi", false):
		return o
	var titik := func(p: Vector3, w: Color) -> void:
		o.append({"di": Vector2(p.x, p.z), "ikon": "", "titik": true, "warna": w, "nama": "", "kunci": "", "besar": 1.1})
	match L["j"]:
		"tanya":
			for n in _sisa_orang:
				titik.call(orang(n).global_position, KUNING)
		"ambil", "sasaran":
			for i in _benda.size():
				if not _benda[i][2] and (not L.get("urut", false) or i == maju):
					titik.call(_benda[i][1], KUNING)
		"ayam":
			for x in g.ramai.ayam:
				if not x.tertangkap:
					titik.call(x.global_position, KUNING)
		"balap":
			if _lawan != null:
				titik.call(_lawan.global_position, Color("e3262e"))
		"ikuti", "buru", "kawal":
			titik.call(orang(L["o"]).global_position, Color("4aa3ff"))
	return o
