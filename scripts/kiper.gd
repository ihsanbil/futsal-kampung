extends RefCounted
## Kiper. Tidak ada undian: tembakan ditepis bila tangan atau badannya memang sampai ke bola.
## Kiper kalah karena sebab yang terlihat: ditembak dari dekat, bola ke pojok, pandangan tertutup,
## salah langkah, atau bola terlalu tinggi.

const LAMA_TERBANG := 0.42
const G := 9.8

var m                       # match.gd
var _bola_lalu := Vector3.ZERO
var maju := [false, false]  # diminta orang yang memegang timnya: keluar menutup pembawa bola
var _t := [{}, {}]          # keadaan tiap kiper: tembakan mana yang sedang dibaca

func _init(laga) -> void:
	m = laga

func _baru(id: int) -> Dictionary:
	return {"id": id, "t": 0.0, "reaksi": 0.2, "terbang": false, "tebak": 0.0, "selesai": false, "sebab": ""}

## 0 sampai 1. Latihan kiper menaikkan milik tim kamu.
func _mutu(t: int) -> float:
	var gk = m.gk_of(t)
	var k: float = m.mutu(gk, "tahan") if gk != null else m.strength(t)
	return clampf(k + (0.09 * m.latih("kiper") + (0.12 if m.jurus(0, "sarung") else 0.0) if t == 0 else 0.0), 0.0, 1.0)

func langkah(dt: float) -> void:
	for t in 2:
		var gk = m.gk_of(t)
		if gk != null and not (m.state == "ambil" and gk == m.setpiece_taker):
			_satu(gk, t, dt)
	_bola_lalu = m.ball.global_position

## Titik bola saat melewati bidang x tertentu: Vector3(waktu, tinggi, z). Waktu negatif berarti tidak sampai.
func ramal(b: Vector3, v: Vector3, x: float) -> Vector3:
	if absf(v.x) < 1.0 or (x - b.x) * v.x <= 0.0:
		return Vector3(-1, 0, 0)
	var d: float = m.ball.linear_damp
	var sisa := 1.0 - (x - b.x) * d / v.x
	if sisa <= 0.05:
		return Vector3(-1, 0, 0)
	var t := -log(sisa) / d
	var f := (1.0 - exp(-t * d)) / d
	var y := b.y + v.y * f - 0.5 * G * t * t
	if y < 0.11:
		y = 0.11 + absf(fposmod(-y, 0.6)) * 0.3
	return Vector3(t, y, b.z + v.z * f)

func _satu(gk, t: int, dt: float) -> void:
	var s: float = m.attack_sign(t)
	var gx: float = -m.HX * s
	var ball = m.ball
	var b: Vector3 = ball.global_position
	var bv: Vector3 = ball.linear_velocity
	gk.tegang = 0.0 if ball.holder == gk else clampf(1.5 - m.flat_dist(gk.global_position, b) / 26.0, 0.35, 1.0)
	gk.lapis_lengan = "pegang" if ball.holder == gk and ball.in_hands else ""
	if ball.holder == gk:
		if m.dikendali(gk) and not m.auto:
			m.hitung_kiper(gk, dt)
		else:
			_pegang(gk, s, dt)
		return
	var k: Dictionary = _t[t]
	if k.is_empty() or k["id"] != ball.shot_id:
		k = _baru(ball.shot_id)
		_t[t] = k
		k["reaksi"] = _waktu_reaksi(gk, t, b, bv)
	var penalti: bool = m.sedang_penalti()
	var ancam := false
	if ball.holder == null and bv.x * s < -4.0:
		var di_gawang := ramal(b, bv, gx)
		if di_gawang.x >= 0.0 and di_gawang.x < 1.6 and absf(di_gawang.z) < m.GOAL_HW + 0.35 and di_gawang.y < m.GOAL_H + 0.3:
			ancam = true
			_hadang(gk, t, s, k, b, bv, penalti, dt)
	if ancam:
		return
	if gk.dive_t > 0.0 or gk.stun > 0.0:
		return
	if penalti:
		geser(gk, Vector3(gx + s * 0.35, 0, 0), 0.6, false)
		gk.face_toward(b)
		return
	# lawan sudah mengayun kaki: berhenti dan pasang badan
	if ball.holder != null and ball.holder.team != t and ball.holder.siap and m.flat_dist(b, Vector3(gx, 0, 0)) < 15.0:
		gk.move_dir = gk.move_dir * 0.5
		gk.face_toward(b)
		return
	# bola liar di daerahnya: ambil kalau sampai lebih dulu daripada lawan
	if ball.holder == null and m.in_area(b, t) and bv.length() < 9.0:
		var aku: float = m.flat_dist(gk.global_position, b)
		if aku < m.openness(b, t) + 0.6 and aku < 5.0:
			geser(gk, b, 1.0, true)
			return
	# satu lawan satu: maju menutup sudut, sambar bola yang lepas dari kaki
	if ball.holder != null and ball.holder.team != t and m.state == "play":
		var c = ball.holder
		var d: float = m.flat_dist(gk.global_position, b)
		if d < 1.05 and m.flat_dist(c.global_position, b) > 0.5 and not c.siap:
			c.stun = 0.35
			m.catat_laga("sambar", t)
			m.rapor.catat(gk, "sambar")
			m.rapor.catat(c, "direbut")
			m._keeper_hold(gk)
			return
		if d < 5.0 and m.in_area(b, t) and not _ada_kawan_menutup(t, b, gx):
			geser(gk, b + (Vector3(gx, 0, 0) - b).normalized() * 0.9, 1.0, false)
			gk.face_toward(b)
			return
	var sasaran := _tempat(b, gx, s)
	if maju[t] and m.state == "play" and (ball.holder == null or ball.holder.team != t):
		sasaran = b + (Vector3(gx, 0, 0) - b).normalized() * 1.1
		sasaran.x = gx + s * clampf((sasaran.x - gx) * s, 0.5, 5.6)      # tetap di daerahnya, supaya boleh memakai tangan
		sasaran.z = clampf(sasaran.z, -5.5, 5.5)
	geser(gk, sasaran, 1.0, m.flat_dist(sasaran, gk.global_position) > 1.6)
	gk.face_toward(b)

## Berdiri di garis bola ke tengah gawang; maju untuk mempersempit sudut.
func _tempat(b: Vector3, gx: float, s: float) -> Vector3:
	var g := Vector3(gx, 0, 0)
	var ke := b - g
	ke.y = 0
	var d := ke.length()
	var maju := lerpf(0.7, 1.7, smoothstep(2.5, 9.0, d)) + 1.0 * smoothstep(14.0, 24.0, d)
	var p := g + ke / maxf(d, 0.1) * maju
	p.x = gx + s * maxf(0.45, (p.x - gx) * s)
	p.z = clampf(p.z, -1.25, 1.25)
	return p

func _ada_kawan_menutup(t: int, b: Vector3, gx: float) -> bool:
	for p in m.team_players[t]:
		if p.role != 0 and m.flat_dist(p.global_position, b) < 1.8 and absf(p.global_position.x - gx) < absf(b.x - gx) + 0.2:
			return true
	return false

func _waktu_reaksi(gk, t: int, b: Vector3, v: Vector3) -> float:
	var r: float = lerpf(0.27, 0.13, _mutu(t)) * m.rng.randf_range(0.8, 1.2)
	# pandangan tertutup: ada badan di antara bola dan kiper
	var a := Vector2(b.x, b.z)
	var c := Vector2(gk.global_position.x, gk.global_position.z)
	for p in m.players:
		if p == gk or p == m.ball.last_touch:
			continue
		var q := Vector2(p.global_position.x, p.global_position.z)
		if Geometry2D.get_closest_point_to_segment(q, a, c).distance_to(q) < 0.45 and q.distance_to(c) > 1.2:
			r += 0.09
			_t[t]["sebab"] = "pandangan tertutup"
			break
	# salah langkah: sedang bergerak ke arah yang berlawanan
	var ke := ramal(b, v, gk.global_position.x)
	if ke.x > 0.0 and gk.velocity.z * (ke.z - gk.global_position.z) < -0.6:
		r += 0.07
		_t[t]["sebab"] = "salah langkah"
	return r

func _hadang(gk, t: int, s: float, k: Dictionary, b: Vector3, bv: Vector3, penalti: bool, dt: float) -> void:
	k["t"] += dt
	var bidang: float = gk.global_position.x + s * 0.22
	if _cek_tepis(gk, t, s, k, b, bv, bidang):
		return
	if gk.dive_t > 0.0 or gk.stun > 0.0:
		return
	var r := ramal(b, bv, bidang)
	if r.x < 0.0:
		return
	var perlu: float = r.z - gk.global_position.z
	if penalti and not k["terbang"]:
		if k["t"] < lerpf(0.16, 0.07, _mutu(t)):
			return
		_tebak_penalti(gk, t, k, perlu, r.x)
		return
	if k["t"] < k["reaksi"]:
		gk.move_dir = gk.move_dir * 0.8
		gk.face_toward(b)
		return
	if absf(perlu) < 0.42:
		gk.move_dir = Vector3.ZERO
		gk.face_toward(b)
		if r.x < 0.16 and not k["terbang"]:
			k["terbang"] = true
			gk.aksi("tangkap")
		return
	# masih ada waktu untuk melangkah; kalau tidak, terbang
	if r.x > 0.34 + 0.16 * absf(perlu):
		geser(gk, Vector3(gk.global_position.x, 0, r.z), 1.0, false)
		gk.face_toward(b)
	elif not k["terbang"]:
		_terbang(gk, k, perlu, r.x)

func _terbang(gk, k: Dictionary, perlu: float, waktu: float) -> void:
	k["terbang"] = true
	var sisi := signf(perlu) if perlu != 0.0 else 1.0
	# badan terbang menjangkau hampir semeter; jangan sampai menembus tiang
	var ke := clampf(gk.global_position.z + perlu - sisi * 0.6, -0.85, 0.85)
	var jarak := clampf((ke - gk.global_position.z) * sisi, 0.15, 1.9)
	gk.terbang(sisi, jarak)
	gk.dive_laju = clampf(jarak / clampf(waktu, 0.14, LAMA_TERBANG) * 0.8, 0.5, 4.3 if not m.sedang_penalti() else 2.6)

## Penalti: waktunya terlalu singkat untuk menunggu, jadi kiper memilih sisi. Kiper bagus lebih sering
## membaca arah badan penendang. Saat lawan yang menendang, kamu yang memilih lewat stik.
func _tebak_penalti(gk, t: int, k: Dictionary, perlu: float, waktu: float) -> void:
	k["terbang"] = true
	var sisi := 0.0
	var pegang = m.stik_kiper(t)      # null: tidak ada orang yang memegang tim ini
	if pegang != null:
		var st: Vector3 = pegang
		if absf(st.z) > 0.25:
			sisi = signf(st.z)
	else:
		var benar := signf(perlu) if absf(perlu) > 0.4 else 0.0
		if m.rng.randf() < 0.36 + 0.3 * _mutu(t) + (0.25 if benar == 0.0 else 0.0):
			sisi = benar
		elif benar == 0.0:
			sisi = 1.0 if m.rng.randf() < 0.5 else -1.0
		else:
			sisi = 0.0 if m.rng.randf() < 0.35 else -benar
	k["tebak"] = sisi
	if sisi == 0.0:
		gk.move_dir = Vector3.ZERO
		gk.aksi("tangkap")
		return
	_terbang(gk, k, sisi * (absf(perlu) if signf(perlu) == sisi else 1.1), waktu)

## Bola melewati bidang kiper di langkah ini? Kalau ya, apakah tangan atau badan ada di sana?
func _cek_tepis(gk, t: int, s: float, k: Dictionary, b: Vector3, bv: Vector3, bidang: float) -> bool:
	if k["selesai"] or (_bola_lalu.x - bidang) * s < 0.0 or (b.x - bidang) * s > 0.0:
		return false
	k["selesai"] = true
	var u := clampf((_bola_lalu.x - bidang) / maxf(0.001, _bola_lalu.x - b.x), 0.0, 1.0) if _bola_lalu.x != b.x else 0.0
	var titik := _bola_lalu.lerp(b, u)
	var dz: float = titik.z - gk.global_position.z
	var j := _jangkauan(gk, k, dz, titik.y)
	m.catat_laga("ke_gawang", 1 - t)
	if m._last_kicker != null and m._last_kicker.team != t:
		m.rapor.catat(m._last_kicker, "ke_gawang")
	if j < 0.0:
		if k["sebab"] == "":
			k["sebab"] = "terlalu tinggi" if titik.y > 1.35 else ("tidak sempat" if k["t"] < k["reaksi"] + 0.08 else ("salah sisi" if gk.dive_side * dz < 0.0 and gk.stun > 0.0 else "ke pojok"))
		m.shot_eval[k["id"]] = k["sebab"]
		return false
	m.shot_eval[k["id"]] = "ditepis"
	m.catat_laga("tepis", t)
	m.rapor.catat(gk, "tepis")
	m._komentari("tepis")
	_tepis(gk, s, titik, bv, dz, j)
	return true

## Sisa jangkauan dalam meter; negatif berarti bola lolos.
func _jangkauan(gk, k: Dictionary, dz: float, y: float) -> float:
	if gk.dive_t > 0.0:
		var maju := clampf((LAMA_TERBANG - gk.dive_t) / 0.17, 0.0, 1.0)
		var sisi: float = dz * gk.dive_side
		var ujung := 0.45 + 0.48 * maju
		if sisi < -0.3 or y > 1.9:
			return -1.0
		# makin tinggi bolanya, makin pendek jangkauan ke samping
		ujung -= 0.5 * smoothstep(0.55, 1.55, y)
		return ujung - sisi
	if gk.stun > 0.0:
		# sudah rebah: hanya bola rendah
		var sisi2: float = dz * gk.dive_side if gk.dive_side != 0.0 else absf(dz)
		return 0.95 - sisi2 if y < 0.5 and sisi2 > -0.35 else -1.0
	var sadar: bool = k["t"] >= k["reaksi"]
	if y > (2.05 if sadar else 1.75):
		return -1.0
	# belum sempat bereaksi: kalau kakinya sudah siap, badan yang melebar tetap menutup sebagian gawang
	var lebar: float = lerpf(0.6, 0.38, clampf(gk.velocity.length() / 4.0, 0.0, 1.0))
	return (0.66 if sadar else lebar) - absf(dz)

func _tepis(gk, s: float, titik: Vector3, bv: Vector3, dz: float, sisa: float) -> void:
	var laju := bv.length()
	var sisi := signf(dz) if dz != 0.0 else 1.0
	m.ball.global_position = titik
	m._tambah_semangat(gk.team, 0.05)
	Suara.main("tepis", 0.6)
	m._riuh = maxf(m._riuh, 0.5)
	m.Efek.kick_flash(m, titik)
	m.muntah_t = 2.6
	m.muntah_tim = 1 - gk.team
	if laju < 21.0 and sisa > 0.25 and gk.dive_t <= 0.0:
		if m.umpan_balik(gk):
			m._give(gk)      # operan kawan: hanya boleh dengan kaki
		else:
			m._keeper_hold(gk)
		return
	if sisa < 0.3:
		# ujung jari: bola hanya berbelok, biasanya keluar jadi tendangan sudut
		m.ball.kick(Vector3(-s * laju * 0.3, clampf(titik.y * 1.6, 0.5, 2.4), sisi * maxf(6.5, laju * 0.45)), gk)
	elif laju > 24.0 or absf(dz) < 0.35:
		# kena badan: bola mental ke depan, siapa cepat dia dapat
		m.ball.kick(Vector3(s * laju * 0.3, 1.8, sisi * m.rng.randf_range(3.0, 6.5)), gk)
	else:
		m.ball.kick(Vector3(s * laju * 0.16, 1.8, sisi * laju * 0.46), gk)

func _pegang(gk, s: float, dt: float) -> void:
	gk.face_toward(Vector3(0, 0, gk.global_position.z))
	gk.move_dir = Vector3.ZERO
	gk.hold_t += dt
	if m.practice or String(m.state).begins_with("adu"):
		return
	var tekan: bool = not m.ball.in_hands and m.openness(gk.global_position, gk.team) < 2.5
	if (gk.hold_t > (1.6 if m.state == "setpiece" else 1.1) or tekan) and gk.stun <= 0.0 and not gk.siap:
		# tunggu kawan yang jalurnya bersih; makin dekat batas 4 detik makin tidak memilih
		var kawan = m.otak.sasaran_kiper(gk, 0.0 if tekan else lerpf(1.6, 0.0, clampf((gk.hold_t - 1.6) / 1.8, 0.0, 1.0)))
		if kawan == null and gk.hold_t < 3.4 and not tekan:
			return
		var arah := Vector3(s, 0, 0)
		if kawan != null:
			arah = (kawan.global_position - gk.global_position).normalized()
		m.do_pass(gk, arah, "biasa", kawan)

## Langkah kecil yang teliti; go_to() terlalu longgar untuk kiper.
func geser(gk, tuju: Vector3, sigap: float, lari: bool) -> void:
	var to: Vector3 = tuju - gk.global_position
	to.y = 0
	var d := to.length()
	gk.sprinting = lari and d > 1.0
	if d < (0.28 if gk.tunggu else 0.1):
		gk.tunggu = true
		gk.move_dir = Vector3.ZERO
		return
	gk.tunggu = false
	gk.move_dir = gk.move_dir.lerp(to / d * clampf(d / 0.6, 0.2, 1.0) * sigap, 0.35)
