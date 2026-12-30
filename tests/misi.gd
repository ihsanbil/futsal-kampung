extends "res://tests/jelajah.gd"
## Robot memainkan semua misi cerita dan kerja sampingan sampai selesai.
## Langkah berwaktu, balapan, mengejar, mengikuti, dan mengawal dijalani sungguhan lewat stik; yang lain didatangi langsung.
## BAGIAN=0..5 satu bab, "kerja" kerja sampingan, "alur" urutan bab, kartu emas, angkot, dan laga di GOR.

const Denah = preload("res://scripts/denah.gd")
const Cerita = preload("res://scripts/cerita.gd")

var _rute := PackedVector2Array()
var _rute_ke := Vector2.INF
var _ulang := 0
var _tikung := 1
var _macet := 0
var _maju := [INF, 0]      # [jarak terdekat ke belokan berikutnya, lama tidak mendekat]
var _di := Vector3.ZERO

func _ready() -> void:
	Data.awal_selesai = true
	Data.jelajah = {}
	j = Jelajah.new()
	add_child(j)
	j.hud.set_process(false)
	await _tunggu(20)
	var b := OS.get_environment("BAGIAN")
	if b == "" or b.is_valid_int():
		for i in (range(6) if b == "" else [int(b)]):
			await _uji_bab(i)
	if b in ["", "kerja"]:
		await _uji_kerja()
	if b in ["", "alur"]:
		await _uji_alur()
	print("SELESAI gagal=%d" % gagal)
	get_tree().quit(int(gagal > 0))

func _uji_bab(b: int) -> void:
	var hanya := OS.get_environment("NOMOR")
	for n in 5:
		if hanya != "" and int(hanya) != n:
			continue
		Data.jelajah = {"bab": b, "laga": n, "cerita": n, "preman": b + 1}
		for p in j.orang:
			p.hadir = b >= int(p.get_meta("sejak"))
		var m: Dictionary = Perjalanan.misi()
		var dari = j.cari(m["dari"])
		_dekati(dari)
		await _tunggu(4)
		_cek(j.hud.rupa_tombol("bicara")[2] == j.hud.KUNING, "%s: tombolnya kuning di dekat %s" % [m["judul"], m["dari"]])
		j._tekan("bicara")
		await _main(m["judul"], 60 * int(OS.get_environment("DETIK") if OS.get_environment("DETIK") != "" else "240"))
		_cek(Perjalanan.cerita() == n + 1, "%s: tercatat selesai" % m["judul"])

func _uji_kerja() -> void:
	Data.jelajah = {"preman": 1}
	for k in Cerita.KERJA:
		for tingkat in [0, 7]:
			Data.jelajah["kerja"] = {k: tingkat}
			var p = j.cari(Cerita.KERJA[k][1])
			Data.jelajah["cerita"] = 1
			_dekati(p)
			await _tunggu(3)
			j.bicara_dengan(p)
			_cek(j.pilihan.any(func(x: Array) -> bool: return x[1] == "kerja_" + k), "%s menawarkan kerja %s" % [p.nama, k])
			j.pilih("kerja_" + k)
			await _main("kerja %s tingkat %d" % [k, tingkat + 1], 60 * 420)
			_cek(int(Data.jelajah["kerja"][k]) == tingkat + 1, "tingkat kerja %s naik" % k)

func _uji_alur() -> void:
	Data.jelajah = {"preman": 1}
	var ujang = j.cari("Bang Ujang")
	_dekati(ujang)
	await _tunggu(3)
	j.bicara_dengan(ujang)
	_cek(not j.pilihan.any(func(x: Array) -> bool: return x[1] == "tantang") and Perjalanan.tujuan().contains("Dodo"), "laga pertama menunggu cerita pertama")
	j.pilih("tutup")
	# meninggalkan misi, lalu memulainya lagi
	j.mulai_misi(Perjalanan.misi())
	await _tunggu(5)
	j.misi.batal()
	await _tunggu(5)
	_cek(j.misi == null and Perjalanan.cerita() == 0, "misi bisa ditinggal dan tidak tercatat selesai")
	# kartu emas
	var di: Vector2 = Cerita.KARTU[3]
	j.me.taruh(Vector3(di.x, 0, di.y), Vector3(0, 0, 1))
	await _tunggu(2)
	await get_tree().process_frame
	await get_tree().process_frame
	_cek(Data.jelajah.get("kartu", []) == [3], "kartu emas terambil dan tersimpan")
	# angkot
	Data.jelajah["angkot"] = 1
	Data.koin = maxi(Data.koin, 50)
	var togar = j.cari("Bang Togar")
	_dekati(togar)
	await _tunggu(3)
	Data.jelajah["cerita"] = 1
	j.bicara_dengan(togar)
	_cek(j.pilihan.any(func(x: Array) -> bool: return x[1] == "angkot"), "Bang Togar menawarkan tumpangan")
	j.pilih("angkot")
	j.pilih("ke_saung")
	await _gelap()
	_cek(j.flat_dist(j.me.global_position, Vector3(Denah.tempat("saung")[3].x, 0, Denah.tempat("saung")[3].y)) < 0.5, "angkot sampai di sawah")
	# simpanan yang dirapikan tidak kehilangan apa-apa
	Data.jelajah = {"bab": 5, "laga": 2, "cerita": 3, "kartu": [1, 2, 26, 99], "kerja": {"antar": 4, "ngawur": 2}, "angkot": 1, "preman": 6}
	var r: Dictionary = Perjalanan.rapikan(Data.jelajah)
	_cek(r["bab"] == 5 and r["cerita"] == 3 and r["kartu"] == [1, 2, 26] and r["kerja"].size() == 1 and r["angkot"] == 1, "simpanan cerita tetap utuh (%s)" % [r])
	# bab Kota dan Nasional: laga dijalankan di luar kampung
	for b in [4, 5]:
		Data.jelajah = {"bab": b, "laga": 0, "cerita": 1, "preman": b + 1}
		var minta := []
		var tangkap := func(t: String) -> void: minta.append(t)
		j.keluar.connect(tangkap)
		_dekati(ujang)
		await _tunggu(3)
		j.bicara_dengan(ujang)
		j.pilih("tantang")
		await _gelap()
		await _tunggu(20)
		j.keluar.disconnect(tangkap)
		_cek(minta == ["laga_luar"] and j.laga_luar["lapangan"] == ["gor", "arena"][b - 4] and j.laga == null, "bab %s main di %s" % [Perjalanan.nama_bab(), Perjalanan.lapangan()])
		j.state = "play"
		_hitam()
	var h: Dictionary = Jelajah.hasil_laga({"skor": [2, 0], "timku": 0, "stats": {}}, Perjalanan.lawan())
	_cek(h.has("koin") and not Perjalanan.kabar.is_empty(), "hasil laga di luar kampung tercatat")
	Perjalanan.kabar = {}
	for t in 6:
		_cek(Cerita.TUTUP[t].size() > 0, "bab %d punya penutup" % (t + 1))

# ------------------------------------------------------------------ robotnya
func _dekati(p) -> void:
	if p.naik != null:
		p.naik.laju = 0.0
	j.turun()
	var d: Vector3 = p.facing
	if p.global_position.distance_to(p.rumah_asal) < 0.5:
		d = p.arah_rumah
	j.me.taruh(p.global_position + d * 1.4, -d)

func _hitam() -> void:
	if j.hud._hitam_cb.is_valid():
		j.hud._hitam = 1.0
		j.hud._process(0.0)
		j.hud._hitam = 0.0
		j.hud._hitam_ke = 0.0

func _main(judul: String, lama: int) -> void:
	_ulang = 0
	var sebelum := ""
	var i := 0
	while j.misi != null and i < lama:
		i += 1
		_hitam()
		var m = j.misi
		if m == null:
			break
		var kini := "%d %s" % [m.ke, m.L.get("j", "")]
		if kini != sebelum:
			sebelum = kini
			_rute_ke = Vector2.INF
			_tikung = 1
			j.hud._down["lari"] = false
			j.hud.joy = Vector2.ZERO
		if m.gagal != "":
			_ulang += 1
			print("    gagal di langkah %s: %s" % [kini, m.gagal])
			if _ulang > 6:
				break
			j.hud.joy = Vector2.ZERO
			await _tunggu(5)
			j.pilih("misi_ulang")
			_tikung = 1
			await _tunggu(3)
			continue
		if j.ngobrol != null:
			j.hud.joy = Vector2.ZERO
			if i % 6 == 0:
				j.pilih(j.pilihan[-1 if i % 4 == 0 else 0][1])
		elif j.ribut != null:
			_berkelahi(i)
		elif j.ujian != null:
			_ujian_robot(i)
		elif not m._sibuk and j.state == "play":
			_langkah_robot(m, i)
		if i % 300 == 0 and OS.get_environment("CERITAKAN") != "":
			print("ok    .. %d detik langkah %s maju %d dari %d, aku %s, bola %s, naik %s, sibuk %s, %s" % [i / 60, kini, m.maju, m.perlu, j.me.global_position, j.ball.global_position, j.me.naik != null, m._sibuk, j.state])
		await get_tree().physics_frame
	j.hud.joy = Vector2.ZERO
	j.hud._down["lari"] = false
	_cek(j.misi == null, "%s: bisa ditamatkan (%d detik, %d kali mengulang)%s" % [judul, i / 60, _ulang, "" if j.misi == null else " macet di langkah " + sebelum])
	if j.misi != null:
		j.misi.batal()
		await _tunggu(5)
	if j.ngobrol != null:
		j.selesai_bicara()

func _langkah_robot(m, i: int) -> void:
	var L: Dictionary = m.L
	var buru_buru: bool = m.sisa >= 0.0
	match L["j"]:
		"temui", "tanya":
			var p = j.cari(L["o"]) if L["j"] == "temui" else j.cari(m._sisa_orang[0])
			if L["j"] == "tanya":      # yang terdekat dulu
				for n in m._sisa_orang:
					if j.flat_dist(j.cari(n).global_position, j.me.global_position) < j.flat_dist(p.global_position, j.me.global_position):
						p = j.cari(n)
			if j.flat_dist(p.global_position, j.me.global_position) < (3.0 if j.me.naik != null else 2.0):
				j.hud.joy = Vector2.ZERO
				if i % 10 == 0:
					j._tekan("bicara")
			elif buru_buru:
				var sp = j.ramai.dekat() if L.get("sepeda", false) and j.me.naik == null else null
				if sp != null:
					j.naiki(sp)
				_lari_ke(p.global_position if sp != null or j.me.naik != null or not L.get("sepeda", false) else _sepeda_terdekat())
			else:
				_dekati(p)
		"ke":
			_lari_ke(m.v3(L["ke"])) if buru_buru else j.me.taruh(m.v3(L["ke"]), Vector3(0, 0, 1))
		"keliling":
			_lari_ke(m.v3(L["titik"][m.maju]))
		"ambil":
			for k in m._benda.size():
				if not m._benda[k][2] and (not L.get("urut", false) or k == m.maju):
					if buru_buru:
						_lari_ke(m._benda[k][1])
					elif i % 30 == 0:
						j.me.taruh(m._benda[k][1] + Vector3(0.8, 0, 0), Vector3(-1, 0, 0))
					break
		"ayam":
			var baik = null
			for a in j.ramai.ayam:
				if not a.tertangkap and (baik == null or j.flat_dist(a.global_position, j.me.global_position) < j.flat_dist(baik.global_position, j.me.global_position)):
					baik = a
			if j.flat_dist(baik.global_position, j.me.global_position) > 12.0:
				j.me.taruh(baik.global_position + Vector3(3.0, 0, 0), Vector3(-1, 0, 0))
			_stik(baik.global_position, true)
		"sasaran":
			_menendang(m, i)
		"ikuti":
			var o = j.cari(L["o"])
			var d: float = j.flat_dist(o.global_position, j.me.global_position)
			j.hud._down["lari"] = false
			if d > 24.0:
				j.me.taruh(o.global_position - o.facing * 8.0, o.facing)
			elif d > 8.0 and o.move_dir.length() > 0.1:
				_stik(o.global_position, false, 0.8)
			else:
				j.hud.joy = Vector2.ZERO
		"buru":
			var o = j.cari(L["o"])
			if i % 30 == 0 and OS.get_environment("CERITAKAN") != "":
				print("ok    .. %.1f detik: jarak %.1f, lajunya %.1f, di %s menuju titik %d" % [m._t, j.flat_dist(o.global_position, j.me.global_position), o.flat_speed(), o.global_position, o.tugas.get("n", -1)])
			if j.flat_dist(o.global_position, j.me.global_position) < 6.0:
				_stik(o.global_position + o.velocity * 0.2, true)
			else:
				_lari_ke(o.global_position)
		"kawal":
			var o = j.cari(L["o"])
			if j.flat_dist(o.global_position, j.me.global_position) > 7.0:
				j.hud.joy = Vector2.ZERO
			elif j.flat_dist(m._titik_kawal(), j.me.global_position) > 3.0:
				_lari_ke(m._titik_kawal(), false)
			else:
				j.hud.joy = Vector2.ZERO
		"balap":
			if m.tunggu > 0.0:
				j.hud.joy = Vector2.ZERO
			else:
				if m._lawan != null and m.maju == m.perlu - 1 and i % 40 == 0:
					print("ok    .. balap %s: lawan di titik %d dari %d, jaraknya %.0f m" % [L["o"], m._lawan.tugas["n"], m.perlu, j.flat_dist(m._lawan.global_position, j.me.global_position)])
				# menikung di tikungannya, tidak memotong lewat rumah
				var jl: Array = Cerita.JALUR[L["jalur"]]
				var t: Vector3 = m.v3(jl[_tikung])
				if j.flat_dist(t, j.me.global_position) < 2.0 or _tikung < m.maju - 1:
					_tikung += 1
				_stik(m.v3(jl[mini(_tikung, jl.size() - 1)]), true)

func _sepeda_terdekat() -> Vector3:
	var b: Array = j.ramai.sepeda.filter(func(x) -> bool: return x.orang == null).map(func(x) -> Vector3: return x.global_position)
	b.sort_custom(func(x: Vector3, y: Vector3) -> bool: return j.flat_dist(x, j.me.global_position) < j.flat_dist(y, j.me.global_position))
	return b[0]

## Mendorong stik ke arah itu.
func _stik(t: Vector3, lari: bool, kuat := 1.0) -> void:
	var a: Vector3 = t - j.me.global_position
	a.y = 0
	a = a.normalized()
	var maju := Vector3(-sin(j._putar), 0, -cos(j._putar))
	var kanan := Vector3(-maju.z, 0, maju.x)
	j.hud.joy = Vector2(a.dot(kanan), -a.dot(maju)) * kuat
	j.hud._down["lari"] = lari

## Berlari lewat jalan di denah, seperti pemain yang mengikuti garis di radar.
func _lari_ke(t: Vector3, lari := true) -> void:
	var p: Vector3 = j.me.global_position
	if _rute_ke.distance_to(Vector2(t.x, t.z)) > 4.0:
		_rute_ke = Vector2(t.x, t.z)
		_rute = Denah.rute(Vector2(p.x, p.z), _rute_ke)
	while _rute.size() > 1 and _rute[0].distance_to(Vector2(p.x, p.z)) < 1.6:
		_rute.remove_at(0)
		_maju = [INF, 0]
	var sisa: float = _rute[0].distance_to(Vector2(p.x, p.z)) if _rute.size() > 1 else 0.0
	_maju = [sisa, 0] if sisa < _maju[0] - 0.3 or _rute.size() < 2 else [_maju[0], _maju[1] + 1]
	if _maju[1] > 150:      # berputar-putar di pojok rumah: cari jalan lagi dari sini, seperti orang melihat radar
		_maju = [INF, 0]
		_rute = Denah.rute(Vector2(p.x, p.z), _rute_ke)
	if p.distance_to(_di) < 0.012:
		_macet += 1
	else:
		_macet = maxi(0, _macet - 1)
	_di = p
	var ke := Vector3(_rute[0].x, 0, _rute[0].y) if _rute.size() > 1 else t
	if _macet > 30:      # tersangkut tiang atau orang: menyisih dulu
		var a := (ke - p).normalized()
		ke = p + a.rotated(Vector3.UP, 1.5 if int(p.x * 3.0) % 2 == 0 else -1.5)
		if _macet > 60:
			_macet = 0
	_stik(ke, lari)

func _menendang(m, i: int) -> void:
	var s = null
	for b in m._benda:
		if not b[2]:
			s = b[1]
			break
	if s == null:
		return
	if j.di_tas and j._ambil_t < 0.0:
		j.keluarkan_bola(true)
	var tuju := Vector3(s.x, 0, s.z)
	var arah: Vector3 = tuju - Vector3(_awal_tendang(m, tuju))
	arah.y = 0
	arah = arah.normalized()
	if i % 150 == 5:
		j.me.taruh(tuju - arah * 5.5, arah)
		j.arahkan_kamera(arah)
		j.ball.place(j.me.global_position + arah * 0.4)
		j.ball.linear_velocity = Vector3.ZERO
		j.ball.holder = j.me
		j.hud.joy = Vector2.ZERO
	elif i % 150 == 30:
		j.me.face_dir(arah)
		j._tekan("bola")
	elif i % 150 == 55:
		j._lepas("bola", 0.4)

func _awal_tendang(m, tuju: Vector3) -> Vector3:
	if m.L.has("dari"):
		return m.L["dari"]
	return m._awal[0] if m._awal[0].distance_to(tuju) > 1.0 else tuju + Vector3(0, 0, 4)

func _ujian_robot(i: int) -> void:
	var u = j.ujian
	match u.jenis:
		"juggling":
			if j.me.lintas == "juggling" and u.berikut() < 0.05 and not u._dini:
				j._tekan("bola")
		"oper":
			if j.ball.holder == j.me and not j.me.siap and i % 20 == 0:
				j.me.face_dir((_orang("Rian").global_position - j.me.global_position).normalized())
				j.tendang_bola(0.1)
			elif j.ball.holder == null and j.ball.last_touch != j.me and j.flat_dist(j.ball.global_position, j.me.global_position) > 0.8:
				_stik(j.ball.global_position, false)
			else:
				j.hud.joy = Vector2.ZERO

func _berkelahi(i: int) -> void:
	var t = j.ribut.terdekat()
	if t == null:
		return
	var a: Vector3 = t.global_position - j.me.global_position
	a.y = 0
	var bahaya: bool = t.serang.get("klip", "") == "dorong_kaki"
	var ancam: bool = j.ribut.lawan.any(func(p) -> bool: return not p.serang.is_empty() and p.serang["klip"] != "dorong_kaki" and p.serang["t"] < 0.2)
	if bahaya and t.serang["t"] < 0.5:
		_stik(j.me.global_position - a, false)
	elif a.length() > 1.0:
		_stik(t.global_position, false)
	else:
		j.hud.joy = Vector2.ZERO
	if ancam:
		if not j.ribut.tangkis:
			j._tekan("lari")
	elif j.ribut.tangkis:
		j._lepas("lari", 0.1)
	elif a.length() < 1.1 and t.serang.is_empty() and j.ribut.napas > 30.0 and i % 8 == 0:
		j._tekan("bola")
