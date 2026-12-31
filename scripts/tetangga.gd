extends "res://scripts/player.gd"
## Satu warga di Jelajah Kampung. Badannya badan pemain (rekaman gerak yang sama), pakaiannya dari warga.gd,
## dan kelakuannya di sini: menoleh ke yang lewat, menyapa, mengobrol, jalan sore, main bola, minta dioper.

const Warga = preload("res://scripts/warga.gd")
const Jalur = preload("res://scripts/jalur.gd")

var jenis := "tetangga"         # tetangga, jalan (mondar-mandir), anak, penantang, preman
var rumah := Vector3.ZERO       # tempatnya kalau sedang tidak ada apa-apa
var rumah_asal := Vector3.ZERO
var ujian := ""                 # ujian yang diberikan orang ini: lihat perjalanan.gd
var pencuri := false            # ujian menggiring: anak ini mengejar dan merebut
var pos_jaga := Vector3.ZERO
# berantem, diatur ribut.gd
var ribut := false
var kalah := false
var hp := 0.0
var hp_penuh := 1.0
var serang := {}
var serang_t := 0.0
var limbung := 0.0
var beruntun := 0
var beruntun_t := 0.0
var _kalah_t := 0.0
var arah_rumah := Vector3.FORWARD
var arah_asal := Vector3.FORWARD
var rute := []                  # titik yang didatangi bergantian (jenis jalan)
var jalur := []                 # pengendara sepeda: titik yang dilewati berputar
var tugas := {}                 # dari misi.gd: {"j": "jalur"|"ikut"|"balap", ...}
var hadir := true               # orang cerita baru muncul di babnya
var _bel_t := 0.0
var _lirik_t := 6.0
var _minggir_t := 0.0
# orang di luar gang, diatur lalu_lintas.gd
var rem := false                 # penumpangnya minta turun
const BUNTU := 1.2             # sekian detik berhenti berhadapan sebelum menyelip
var _buntu_t := 0.0
var jalur_kita = null           # jalur.gd: jalan yang sedang disusuri
var jauh_tampak := 0.0          # digambar sampai sejauh ini; 0 = ikut aturan warga gang
var _klakson_t := 0.0
var _bagi := [0.0, 99.0, false, false]      # lalu_lintas.berbagi
var _geser := 0.0
var _santai := 0.8              # kebiasaan lajunya
var teman = null                # lawan bicaranya sehari-hari
var sapaan := ["Halo!"]
var obrolan := []               # yang dikatakan kalau diajak bicara, bergantian
var bicara := ""                # sedang diucapkan, digambar hud di atas kepala
var bicara_t := 0.0
var diajak := false             # sedang diajak bicara pemain
var _urut := 0
var _sapa_t := 0.0
var _ganti_t := 2.0
var _titik := 0
var _tunggu_t := 0.0
var _kejar_t := 0.0
var _main_ke := Vector3.ZERO
var _tendang_t := -1.0
var _kaget_t := 0.0
var _gerak_ke := 0
var _tonton := ""               # gaya pemain yang sedang ditonton, dan sisa waktunya
var _tonton_t := 0.0
var _tanggap_t := -1.0
var _mulut_t := 0.0
var _r := RandomNumberGenerator.new()

func siap_warga(g, o: Dictionary, benih_: int) -> void:
	wasit = true
	setup(g, 1, 1, {"Jersey": o.get("baju", Color("c6c6c6")), "Aksen": Color("8a8a8a"), "Celana": Color("26272c"), "Kaos kaki": Color("26272c"), "Motif": 0, "Tampil": {}}, benih_)
	pakai_luwes()
	Warga.dandani(model, o.merged({"benih": benih_}))
	ukuran = model.scale.y
	batas = Vector2(200, 200)
	collision_layer = 0
	collision_mask = 8
	base_speed = 1.35
	sprint_speed = 4.6 if o.get("anak", false) else 4.2
	_r.seed = benih_ * 77 + 5
	_ganti_t = _r.randf_range(1.0, 7.0)

func kepala() -> Vector3:
	return global_position + Vector3(0, 1.62 * ukuran, 0)

func kata(t: String, lama := 0.0) -> void:
	bicara = t
	bicara_t = lama if lama > 0.0 else clampf(1.4 + t.length() * 0.055, 1.8, 5.0)

## Kalimat berikutnya waktu diajak bicara.
func jawab() -> String:
	if obrolan.is_empty():
		return sapaan[0]
	_urut += 1
	return obrolan[(_urut - 1) % obrolan.size()]

## Diajak bicara: tangannya langsung ikut bicara, tidak menunggu giliran gerak.
func mulai_bicara() -> void:
	_ganti_t = 0.12

## Pemain bergaya di dekatnya: menoleh, lalu menanggapi.
func tonton(klip: String) -> void:
	if kalah or ribut or diajak or pencuri or _tendang_t >= 0.0:
		return
	_tonton = klip
	_tonton_t = 3.4
	_tanggap_t = _r.randf_range(0.5, 1.5)
	_sapa_t = maxf(_sapa_t, 8.0)

func _tanggapi(dt: float) -> void:
	if _tanggap_t < 0.0:
		return
	_tanggap_t -= dt
	if _tanggap_t >= 0.0 or action_t > 0.0:
		return
	var salam := _tonton == "lambai"
	match jenis:
		"anak":
			aksi("lambai" if salam else ["sorak", "joget"][_r.randi_range(0, 1)], 1.9, 1.15)
			kata(["Hai, Bang!", "Dadah, Bang!"][_r.randi_range(0, 1)] if salam else ["Keren, Bang!", "Lagi, Bang, lagi!", "Ajarin, dong!", "Hahaha!"][_r.randi_range(0, 3)], 2.0)
		"preman":
			aksi("geleng")
			kata(["Gaya doang.", "Sok jago.", "Heh, norak."][_r.randi_range(0, 2)], 1.9)
		_:
			aksi("lambai" if salam else ["angguk", "obrol_b"][_r.randi_range(0, 1)], 1.6)
			kata(["Halo juga!", "Eh, iya, halo!"][_r.randi_range(0, 1)] if salam else ["Haha, ada-ada saja.", "Lincah juga kamu.", "Awas keseleo, ya.", "Boleh juga gayanya."][_r.randi_range(0, 3)], 2.2)

func set_darah(n: float) -> void:
	Warga.lumuri(model, clampf(n, 0.0, 1.0) if Settings.darah else 0.0)

func roboh() -> void:
	kalah = true
	_kalah_t = 0.0
	serang = {}
	lapis_lengan = ""
	raut = "kaget"
	aksi("roboh")
	Suara.main("jatuh", 0.8, 0.9, global_position)

func langkah_warga(dt: float) -> void:
	if kalah:
		move_dir = Vector3.ZERO
		_kalah_t += dt
		if _kalah_t > 1.04 and aksi_nama != "pusing":
			aksi("pusing")
		if _kalah_t > 7.0 and not ribut:
			kalah = false
			hentikan_aksi()
			raut = ""
			set_darah(0.35)
			kata("Ampun, Bang. Silakan lewat.", 3.0)
			_sapa_t = 20.0
		return
	if ribut:
		move_dir = Vector3.ZERO
		sprinting = false
		raut = "garang" if limbung <= 0.0 else "kaget"
		return
	_sapa_t = maxf(0.0, _sapa_t - dt)
	_kaget_t = maxf(0.0, _kaget_t - dt)
	bicara_t = maxf(0.0, bicara_t - dt)
	if bicara_t <= 0.0:
		bicara = ""
	move_dir = Vector3.ZERO
	sprinting = false
	hadap = null
	lapis_lengan = ""
	_raut_muka(dt)
	var aku: Vector3 = game.me.global_position
	var d := Vector2(aku.x - global_position.x, aku.z - global_position.z).length()
	var lihat: Vector3 = game.me.global_position + Vector3(0, 1.62, 0)
	if naik != null:
		_bersepeda(dt, d)
		return
	if not tugas.is_empty() and not diajak:
		_bertugas(dt, d)
		return
	if diajak:
		tatap = lihat
		hadap = aku
		_gerak_bicara(dt)
		return
	if _tendang_t >= 0.0:
		_ayun(dt)
		return
	# yang lewat dekat selalu dilirik; yang lebih dekat disapa
	tatap = lihat if d < 7.0 and (d < 3.5 or facing.dot((aku - global_position).normalized()) > -0.2) else null
	if d < 4.6 and _sapa_t <= 0.0 and _kaget_t <= 0.0 and game.boleh_sapa(self):
		_sapa_t = 26.0 + _r.randf() * 14.0
		kata(sapaan[_r.randi_range(0, sapaan.size() - 1)])
		if action_t <= 0.0 and flat_speed() < 2.0:
			aksi("lambai", 1.9, 1.15)
	if _kena_bola():
		return
	if _tonton_t > 0.0 and not pencuri and game.ribut == null:
		_tonton_t -= dt
		hadap = aku
		tatap = lihat
		_tanggapi(dt)
		return
	if pencuri:
		_mencuri(dt, d)
		return
	if d < 9.0 and game.menunggu(self):      # sedang dicari pemain: berhenti dan menghadap
		hadap = aku
		tatap = lihat
		return
	if game.ribut != null and d < 14.0:      # ada yang berantem: menepi, lalu menonton
		hadap = aku
		tatap = lihat
		raut = "kaget"
		if d < 3.6:
			var a: Vector3 = global_position - aku
			if absf(a.x) < 0.6:
				a.x = 1.0 if benih % 2 == 0 else -1.0
			move_dir = Vector3(signf(a.x), 0, a.z * 0.12).normalized()
			hadap = null
		return
	if _minggir_t > 0.0:      # kena bel sepeda: menyingkir dari jalurnya
		_minggir_t -= dt
		var a: Vector3 = global_position - aku
		var ke: Vector3 = game.me.facing.cross(Vector3.UP)
		move_dir = ke * (1.0 if ke.dot(a) >= 0.0 else -1.0)
		hadap = aku
		tatap = lihat
		return
	match jenis:
		"anak":
			_main_bola(dt, d)
		"jalan":
			_jalan_sore(dt, d)
		"susur":
			_susur(dt, d, aku)
		"petani":
			_bertani(dt, d, aku)
		_:
			_di_tempat(dt, d, aku)
	if tatap == null:
		tatap = _pandangan()

func minggir() -> void:
	if naik == null and not diajak and not kalah and not ribut and not pencuri and _tendang_t < 0.0:
		_minggir_t = 0.8
		if _r.randf() < 0.4:
			kata(["Eh, iya, iya!", "Hati-hati, Nak!", "Silakan lewat."][_r.randi_range(0, 2)], 1.6)

## Berkeliling naik sepeda: membunyikan bel dan menghindar kalau ada orang di depannya.
func _bersepeda(dt: float, d: float) -> void:
	if tugas.get("j") == "balap":
		_balap(dt)
		return
	if jalur_kita != null or jenis == "motor":
		_berkendara(dt, d)
		return
	_bel_t = maxf(0.0, _bel_t - dt)
	var j: Vector3 = jalur[_titik] - global_position if not jalur.is_empty() else Vector3.ZERO
	j.y = 0
	if j.length() < 3.0 and not jalur.is_empty():
		_titik = (_titik + 1) % jalur.size()
	var mau := j.normalized() * 0.9
	var aku: Vector3 = game.me.global_position - global_position
	aku.y = 0
	if d < 7.0 and facing.dot(aku.normalized()) > 0.6:
		if _bel_t <= 0.0:
			_bel_t = 3.0
			Suara.main("bel", 0.8, 1.08, global_position)
		var s: Vector3 = facing.cross(Vector3.UP)
		mau = (mau - s * (0.8 if s.dot(aku) >= 0.0 else -0.8)).normalized() * (0.3 if d < 2.4 else 0.7)
	if d < 26.0 and game.menunggu(self):
		mau = Vector3.ZERO
	naik.kayuh(Vector3.ZERO if diajak else mau, false, dt)

## Naik motor menyusuri jalan sungguhan di lajur kiri. Ada orang di depannya: klakson, pelan, lalu menghindar.
func _berkendara(dt: float, d: float) -> void:
	if jalur_kita == null or diajak or jalur_kita.habis:
		naik.kayuh(Vector3.ZERO, false, dt)
		return
	var p := Vector2(global_position.x, global_position.z)
	jalur_kita.ikut(p)
	var laju: float = naik.laju
	var muka := Vector2(facing.x, facing.z)
	var puncak: float = naik.sifat()["ngebut" if jalur_kita.tetap else "santai"]
	if game.lalin != null:
		if (Engine.get_physics_frames() + get_index()) % 4 == 0:
			_bagi = game.lalin.berbagi(self, p, laju, puncak * _santai, jalur_kita)
		_geser = move_toward(_geser, _bagi[0], dt * clampf(laju * 0.4, 0.3, 2.4))
	# berhadapan dan dua-duanya menunggu (misalnya habis berputar arah): motor yang menyelip ke lajurnya sendiri
	var buntu: bool = laju < 0.4 and float(_bagi[1]) < 0.4 and _bagi[3] and not rem
	_buntu_t = _buntu_t + dt if buntu or _buntu_t > BUNTU else 0.0
	if _buntu_t > BUNTU + 3.0:
		_buntu_t = 0.0
	var selip := _buntu_t > BUNTU
	var ke: Vector2 = jalur_kita.lajur(1.2 if selip else 3.0 + laju * 0.6, 0.7, _geser) - p
	var tikung := absf(muka.angle_to(jalur_kita.di(4.0 + laju * 1.4)[1]))
	var gas := _santai * lerpf(1.0, 0.36, clampf((tikung - 0.15) / 1.0, 0.0, 1.0))
	var mau := Vector3(ke.x, 0, ke.y).normalized()
	_klakson_t = maxf(0.0, _klakson_t - dt)
	var aku: Vector3 = game.me.global_position - global_position
	aku.y = 0
	if d < 11.0 and facing.dot(aku.normalized()) > 0.8 and game.me.naik == null:
		if _klakson_t <= 0.0:
			_klakson_t = _r.randf_range(2.2, 4.0)
			Suara.main("klakson", 0.55, 1.35, global_position)
		var s: Vector3 = facing.cross(Vector3.UP)
		mau = (mau - s * (0.5 if s.dot(aku) >= 0.0 else -0.5)).normalized()
		gas = minf(gas, 0.18 if d < 3.0 else 0.5)
	gas = minf(gas, maxf(float(_bagi[1]), 1.5 if selip else 0.0) / puncak)
	if jalur_kita.tetap:      # mengantar penumpang: lebih laju, dan berhenti halus di tujuannya
		gas = minf(minf(gas * 0.92, 0.80), sqrt(maxf(0.0, 3.4 * (jalur_kita.sisa() - 0.4))) / puncak)
		naik.kayuh(mau * (0.11 if rem and laju > 1.2 else (0.0 if rem or gas < 0.05 else maxf(gas, 0.11))), true, dt)
		return
	naik.kayuh(mau * gas, false, dt)

## Titik di tepi kiri jalan, sekian meter di depan: tempat orang berjalan kaki.
func tepi(jarak: float) -> Vector2:
	var a: Array = jalur_kita.di(jarak)
	return a[0] + Jalur.kiri(a[1]) * (float(a[2]) * 0.5 + (0.45 if float(a[2]) > 4.5 else -0.5))

## Berjalan kaki di tepi jalan; berhenti sebentar waktu berpapasan.
func _susur(dt: float, d: float, aku: Vector3) -> void:
	if d < 2.6 and _tunggu_t <= 0.0 and _sapa_t > 24.0:
		_tunggu_t = 2.4
	if _tunggu_t > 0.0:
		_tunggu_t -= dt
		if d < 4.0:
			hadap = aku
		return
	if jalur_kita == null:
		return
	jalur_kita.ikut(Vector2(global_position.x, global_position.z))
	if jalur_kita.habis:
		return
	var t := tepi(1.6)
	_ke(Vector3(t.x, 0, t.y), 1.0)
	if move_dir.length() > 0.1:
		move_dir = move_dir.normalized() * 0.96

## Di sawah: membungkuk mengurus padinya, sesekali berdiri meluruskan pinggang.
func _bertani(dt: float, d: float, aku: Vector3) -> void:
	_di_tempat(dt, d, aku)
	if d < 3.4 or action_t > 0.0 or move_dir != Vector3.ZERO:
		return
	_tunggu_t -= dt
	if _tunggu_t <= 0.0:
		_tunggu_t = _r.randf_range(0.2, 1.1) if _r.randf() < 0.75 else _r.randf_range(2.5, 5.0)
		aksi("pungut", 1.5, _r.randf_range(0.62, 0.8))

## Lawan balapan: makin kuat makin kencang, dan tidak pernah tertinggal atau meninggalkan terlalu jauh.
func _balap(dt: float) -> void:
	var j: Array = tugas["jalur"]
	var n: int = tugas["n"]
	if not tugas["jalan"] or n >= j.size():
		naik.kayuh(Vector3.ZERO, false, dt)
		tugas["usai"] = n >= j.size()
		return
	var v: Vector3 = j[n] - global_position
	v.y = 0
	if v.length() < 1.9:
		tugas["n"] = n + 1
	var kuat: float = tugas["kuat"]
	var laju := lerpf(6.0, 8.0, kuat)
	if game.misi != null:
		var d: float = game.flat_dist(global_position, game.me.global_position)
		laju += minf(d * 0.05, 1.1) if game.misi.urutan() == 1 else -minf(d * 0.06, 1.3 * (1.0 - 0.6 * kuat))
	naik.kayuh(v.normalized() * clampf(laju / 8.4, 0.3, 1.0), true, dt)

## Tugas dari misi: menyusuri jalur sambil sesekali menengok ke belakang, atau ikut berjalan bersama pemain.
func _bertugas(dt: float, d: float) -> void:
	var laju: float = tugas["laju"]
	base_speed = laju
	if tugas["j"] == "jalur":
		var j: Array = tugas["jalur"]
		var n: int = tugas["n"]
		if n >= j.size():
			tugas["usai"] = true
			return
		if tugas.get("lirik", false):
			_lirik_t -= dt
			if _lirik_t < 0.0:
				if _lirik_t > -2.4:      # berhenti, lalu menoleh ke belakang
					if _lirik_t + dt >= 0.0:
						kata("Hmm?", 1.4)
					if _lirik_t < -0.7:
						hadap = global_position - (j[n] - global_position) * Vector3(1, 0, 1)
					return
				_lirik_t = _r.randf_range(7.0, 12.0)
		var v: Vector3 = j[n] - global_position
		v.y = 0
		if v.length() < clampf(laju * 0.33, 0.8, 2.2):      # yang lari sudah membelok sebelum sampai
			tugas["n"] = n + 1
		move_dir = (v.normalized() + game.hindar(self) * 0.5).limit_length(1.0)
		tatap = global_position + facing * 6.0 + Vector3(0, 1.4 * ukuran, 0)
		return
	# ikut: sedikit di belakang samping pemain, lari kalau tertinggal
	var ke: Vector3 = game.me.global_position - game.me.facing * 1.1 + game.me.kiri() * 0.8
	var v2 := ke - global_position
	v2.y = 0
	if d > 13.0 and not tampak:
		taruh(game.me.global_position - game.me.facing * 5.0, game.me.facing)
	if v2.length() > 0.7:
		base_speed = clampf(1.0 + v2.length() * 1.2, 1.2, laju)
		move_dir = (v2.normalized() + game.hindar(self) * 0.6).limit_length(1.0)
	elif game.me.flat_speed() < 0.5:
		hadap = game.me.global_position
	if bicara == "" and _sapa_t <= 0.0:
		_sapa_t = 14.0

func _pandangan() -> Vector3:
	if teman != null:
		return teman.kepala()
	var bl: Vector3 = game.ball.global_position
	if not game.di_tas and game.ball.linear_velocity.length() > 2.0 and bl.distance_to(global_position) < 9.0:
		return bl
	return global_position + facing.rotated(Vector3.UP, 0.5 * sin(game.waktu * 0.31 + benih)) * 6.0 + Vector3(0, 1.3 * ukuran, 0)

## Mulut dan raut berganti-ganti selama bicara, jadi mukanya tidak beku.
func _raut_muka(dt: float) -> void:
	if _kaget_t > 0.0:
		raut = "kaget"
	elif bicara != "":
		_mulut_t -= dt
		if _mulut_t <= 0.0:
			_mulut_t = _r.randf_range(0.09, 0.2)
			raut = ["senang", "ramah", "teriak" if jenis == "anak" else "senang", "biasa"][_r.randi_range(0, 3)]
	elif diajak or tatap != null and _sapa_t > 20.0:
		raut = "ramah"
	else:
		raut = ""

func _gerak_bicara(dt: float) -> void:
	_ganti_t -= dt
	if bicara != "" and _ganti_t <= 0.0 and action_t <= 0.0:
		_ganti_t = _r.randf_range(1.9, 3.2)
		var g: Array = {"anak": ["sorak", "obrol_b", "obrol_a"], "preman": ["obrol_c", "geleng", "tunjuk_ka"], "penantang": ["obrol_c", "obrol_a", "bangga"]}.get(jenis, ["obrol_a", "obrol_b", "obrol_c"])
		_gerak_ke = (_gerak_ke + 1 + _r.randi_range(0, 1)) % 3
		aksi(g[_gerak_ke], 1.3 if g[_gerak_ke] in ["sorak", "bangga", "tunjuk_ka"] else -1.0, _r.randf_range(0.92, 1.08))
	if jenis in ["penantang", "preman", "kapten"] and action_t <= 0.0:
		lapis_lengan = "pinggang"

func _di_tempat(dt: float, d: float, aku: Vector3) -> void:
	var pulang := rumah - global_position
	pulang.y = 0
	if pulang.length() > 0.5:
		_ke(rumah, 0.9)
		return
	if d < 3.4:
		hadap = aku
	elif teman != null and teman != game.me:
		hadap = teman.global_position
	else:
		hadap = global_position + arah_rumah * 3.0
	_ganti_t -= dt
	if jenis in ["penantang", "preman", "kapten"] and action_t <= 0.0:
		lapis_lengan = "pinggang"
	if _ganti_t <= 0.0 and action_t <= 0.0:
		_ganti_t = _r.randf_range(4.0, 10.0)
		if teman != null and d > 5.0:      # mengobrol dengan tetangganya
			aksi(["obrol_a", "obrol_b", "obrol_c"][_r.randi_range(0, 2)])
			if game.dekat_kamera(self, 14.0):
				kata(["Iya, betul itu.", "Masa sih?", "Harga cabai naik lagi.", "Nanti malam ronda, ya."][_r.randi_range(0, 3)], 2.4)

func _jalan_sore(dt: float, d: float) -> void:
	if d < 2.6 and _tunggu_t <= 0.0 and _sapa_t > 24.0:
		_tunggu_t = 2.4      # berhenti sebentar waktu menyapa
	if _tunggu_t > 0.0:
		_tunggu_t -= dt
		if d < 4.0:
			hadap = game.me.global_position
		return
	if rute.is_empty():
		return
	if _ke(rute[_titik], 1.0):
		_titik = (_titik + 1) % rute.size()
		_tunggu_t = _r.randf_range(0.6, 3.5)

## Berjalan ke titik itu; laju 1 = jalan biasa. Benar kalau sudah sampai.
func _ke(p: Vector3, laju: float, lari := false) -> bool:
	var j := p - global_position
	j.y = 0
	if j.length() < 0.35:
		return true
	var arah: Vector3 = j.normalized() + game.hindar(self)
	move_dir = arah.limit_length(1.0) * laju * clampf(j.length() / 0.8, 0.45, 1.0)
	sprinting = lari and j.length() > 1.2
	return false

## Bola mengenai atau hampir mengenai: kaget, lalu bolanya dikembalikan.
func _kena_bola() -> bool:
	var b = game.ball
	if b.holder != null or _kaget_t > 0.0 or game.di_tas or game._simpan_t >= 0.0:
		return false
	var j: Vector3 = b.global_position - global_position
	var v: Vector3 = b.linear_velocity
	var dekat := Vector2(j.x, j.z).length()
	if dekat < 1.0 and j.y < 1.7 and v.length() > 5.5 and jenis != "anak":
		_kaget_t = 1.0
		kata(["Eh, awas!", "Waduh!", "Hampir kena!"][_r.randi_range(0, 2)], 1.6)
		aksi("kecewa", 0.8, 1.6)
		if dekat < 0.55:
			b.linear_velocity = v * -0.22 + Vector3(0, 0.6, 0)
		return true
	if dekat < 0.85 and v.length() < 2.5 and _r.randf() < 0.08:
		tendang(game.me.global_position)
		return true
	return false

## Ujian menggiring: menjaga petaknya, menyergap yang lewat, dan bolanya dicungkil kalau terjangkau.
func _mencuri(_dt: float, d: float) -> void:
	base_speed = 3.6
	var b = game.ball
	tatap = b.global_position
	if d < 4.6 and b.holder == game.me:
		_ke(game.me.global_position + game.me.velocity * 0.28, 1.0, d > 1.6)
		if d < 0.82 and kick_cool <= 0.0:
			kick_cool = 2.6
			aksi("rebut")
			b.kick((b.global_position - game.me.global_position).normalized().rotated(Vector3.UP, 0.9) * 6.0 + Vector3(0, 0.6, 0), self)
			game._jeda_ambil = 0.7
			kata(["Dapat!", "Kena, Bang!", "Hehehe!"][_r.randi_range(0, 2)], 1.4)
			Suara.main("sapu", 0.7, 1.1, global_position)
	else:
		_ke(pos_jaga + Vector3(0, 0, 1.3 * sin(game.waktu * 1.7 + benih)), 0.8)

# ------------------------------------------------------------------ anak-anak dan bola
func _main_bola(dt: float, d: float) -> void:
	var b = game.ball
	var jb: Vector3 = b.global_position - global_position
	jb.y = 0
	if b.holder == null and jb.length() < 11.0 and b.global_position.y < 1.6 and game.pengejar == self:
		_ke(b.global_position + b.linear_velocity * 0.25, 1.0, jb.length() > 1.6)
		move_dir = move_dir.normalized() if move_dir.length() > 0.1 else move_dir
		base_speed = 3.4
		tatap = b.global_position
		if jb.length() < 0.62 and kick_cool <= 0.0:
			tendang(game.tujuan_oper(self))
		return
	base_speed = 2.9
	if game.di_tas and d < 4.0 and bicara == "" and _sapa_t < 18.0 and _r.randf() < 0.004 and game.boleh_sapa(self):
		kata(["Bang, keluarin bolanya!", "Bolanya di tas ya, Bang?", "Main bola yuk, Bang!"][_r.randi_range(0, 2)], 2.0)
	if b.holder == game.me and d < 8.0:
		# ikut lari di samping yang membawa bola, sesekali minta dioper
		var s := 1.0 if benih % 2 == 0 else -1.0
		var ke: Vector3 = game.me.global_position + game.me.kiri() * s * (2.0 + 0.4 * (benih % 3)) + game.me.facing * 1.6
		if not _ke(ke, 1.0, d > 4.0) or d < 3.2:
			hadap = null if move_dir.length() > 0.3 else game.me.global_position
		_kejar_t -= dt
		if _kejar_t <= 0.0:
			_kejar_t = _r.randf_range(4.0, 8.0)
			kata(["Oper, Bang!", "Sini, Bang!", "Aku kosong!", "Bagi bolanya!"][_r.randi_range(0, 3)], 1.6)
		if bicara != "" and flat_speed() < 3.2:
			lapis_lengan = "minta"
		return
	# tidak ada bola: kejar-kejaran di sekitar tempat mainnya
	_ganti_t -= dt
	if _ganti_t <= 0.0 or _ke(_main_ke, 1.0, _r.randf() < 0.5):
		if _ganti_t <= 0.0:
			_ganti_t = _r.randf_range(1.6, 4.5)
			_main_ke = rumah + Vector3(_r.randf_range(-3.2, 3.2), 0, _r.randf_range(-1.5, 1.5))
			if _r.randf() < 0.25 and game.dekat_kamera(self, 16.0):
				kata(["Hahaha!", "Tangkap aku!", "Kena!"][_r.randi_range(0, 2)], 1.4)
				if flat_speed() < 1.0:
					aksi("sorak", 1.2)

## Menendang bola ke titik itu dengan ayunan kaki sungguhan; bola lepas saat kakinya sampai.
func tendang(ke: Vector3) -> void:
	_main_ke = ke
	_tendang_t = 0.13
	kick_cool = 1.2
	arah_tendang = (ke - global_position).normalized()
	aksi("oper")
	menumpu("oper", 0.13)

func _ayun(dt: float) -> void:
	hadap = _main_ke
	tatap = game.ball.global_position
	_tendang_t -= dt
	if _tendang_t > 0.0:
		return
	_tendang_t = -1.0
	var b = game.ball
	var j: Vector3 = b.global_position - global_position
	if b.holder == null and Vector2(j.x, j.z).length() < 1.1:
		var ke: Vector3 = _main_ke - b.global_position
		ke.y = 0
		b.kick(ke.normalized() * clampf(3.2 + ke.length() * 0.95, 4.0, 11.0) + Vector3(0, 0.5, 0), self)
		Suara.main("oper", 0.6, 1.1, global_position)
	_main_ke = rumah
	_ganti_t = 1.0
