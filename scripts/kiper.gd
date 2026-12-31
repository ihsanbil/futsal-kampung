extends RefCounted
## Kiper. Tidak ada undian: tembakan ditepis bila tangan atau badannya memang sampai ke bola.
## Kiper kalah karena sebab yang terlihat: ditembak dari dekat, bola ke pojok, pandangan tertutup,
## salah langkah, atau bola terlalu tinggi.

const LAMA_TERBANG := 0.42
const G := 9.8
# Tengah kedua bahu dan panggul saat terulur di tiap klip terbang: (ke samping dari kaki, tinggi). Diukur dari tools/bake_gerakan.gd.
const BAHU := {"dekat": Vector2(0.45, 1.25), "bawah": Vector2(0.61, 0.36), "atas": Vector2(0.49, 1.55), "": Vector2(0.61, 0.81)}
const PANGGUL := {"dekat": 0.83, "bawah": 0.42, "atas": 1.18, "": 0.79}
const ULUR := 0.54          # jarak bahu ke bola yang dituju: lengan hampir lurus
const JANGKAU := 0.72       # paling jauh, ujung jari

var m                       # match.gd
var _bola_lalu := Vector3.ZERO
var maju := [false, false]  # diminta orang yang memegang timnya: keluar menutup pembawa bola
var power := [false, false] # powerplay: kiper ikut menyerang jadi pemain kelima
var _power_cd := [0.0, 0.0] # jeda sesudah powerplay mati, supaya tidak nyala mati berulang
var _power_cek := 0.0       # AI menilai keadaan powerplay berkala, bukan tiap tick
var _t := [{}, {}]          # keadaan tiap kiper: tembakan mana yang sedang dibaca
var _iseng := [6.0, 9.0]    # bola jauh: sekian detik lagi menepuk sarung tangan atau mengatur kawan

func _init(laga) -> void:
	m = laga

func _baru(id: int) -> Dictionary:
	return {"id": id, "t": 0.0, "reaksi": 0.2, "terbang": false, "tebak": 0.0, "selesai": false, "sebab": "", "silang": false, "silang_titik": Vector3.ZERO}

## 0 sampai 1. Latihan kiper menaikkan milik tim kamu.
func _mutu(t: int) -> float:
	var gk = m.gk_of(t)
	var k: float = m.mutu(gk, "tahan") if gk != null else m.strength(t)
	return clampf(k + (0.09 * m.latih("kiper") + (0.12 if m.jurus(0, "sarung") else 0.0) if t == 0 else 0.0), 0.0, 1.0)

## Powerplay boleh dinyalakan hanya saat bola hidup, tim sedang menguasai
## bola, dan bukan penalti atau bola mati. Mematikan selalu boleh.
func boleh_power(t: int) -> bool:
	return _power_cd[t] <= 0.0 and m.mode in ["laga", "santai"] and m.state == "play" and not m.sedang_penalti() \
		and m.has_possession(t) and m.gk_of(t) != null and not m.ball.in_hands

## Nyalakan atau matikan powerplay tim t. Mengembalikan keadaan barunya,
## atau keadaan lama bila menyalakan belum boleh.
func alih_power(t: int) -> bool:
	if power[t]:
		power[t] = false
		_power_cd[t] = 4.0
		return false
	if not boleh_power(t):
		return false
	power[t] = true
	return true

## Titik dukung kiper powerplay: di belakang bola secukupnya, bergeser ke
## sisi yang lebih kosong, paling jauh sedikit melewati garis tengah.
## Tidak pernah menempel gawang lawan, jadi pulang masih sempat.
func titik_power(t: int) -> Vector3:
	var s: float = m.attack_sign(t)
	var gx: float = -m.HX * s
	var b: Vector3 = m.ball.global_position
	var jarak := clampf((b.x - gx) * s - 4.5, 7.0, 25.0)
	return Vector3(gx + s * jarak, 0, clampf(-b.z * 0.35, -4.0, 4.0))

## Tim ini dipegang komputer, bukan orang di HP ini atau teman mabar.
func _tim_ai(t: int) -> bool:
	return m.auto or (t != m.timku and t != m.tim2) or t == 0 and m.pinggir != null and m.pinggir.asisten

## AI memakai powerplay seperti tim futsal sungguhan: saat tertinggal,
## atau akhir babak kedua belum unggul. Tidak saat sudah unggul, tidak
## saat bola masih di daerah sendiri.
func _ai_power(dt: float) -> void:
	for t in 2:
		_power_cd[t] = maxf(0.0, _power_cd[t] - dt)
	_power_cek -= dt
	if _power_cek > 0.0:
		return
	_power_cek = 1.5
	for t in 2:
		if power[t] or not _tim_ai(t) or _power_cd[t] > 0.0 or not boleh_power(t):
			continue
		var s: float = m.attack_sign(t)
		if m.ball.global_position.x * s < 1.0:
			continue      # bola belum masuk daerah lawan
		var tertinggal: bool = m.score[t] < m.score[1 - t]
		var akhir: bool = m.half >= 2 and m.clock < 75.0 and m.score[t] <= m.score[1 - t]
		if tertinggal or akhir:
			power[t] = true

func langkah(dt: float) -> void:
	_ai_power(dt)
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
	# Bola hilang atau permainan berhenti: powerplay mati sendiri dan
	# kiper pulang ke gawangnya. Ini pengaman utamanya.
	if power[t] and (m.state != "play" or m.sedang_penalti() or (ball.holder != null and ball.holder.team != t)):
		power[t] = false
		_power_cd[t] = 6.0
	if ball.holder == gk:
		if m.dikendali(gk) and not m.auto:
			m.hitung_kiper(gk, dt)
		else:
			_pegang(gk, t, s, dt)
		return
	if power[t] and m.has_possession(t):
		var titik := titik_power(t)
		geser(gk, titik, 1.0, m.flat_dist(titik, gk.global_position) > 3.0)
		gk.face_toward(b)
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
		# Bola lambung dari jauh melayang lebih dari 1,6 detik: tetap ancaman sejak awal kalau
		# lintasannya masuk mulut gawang dan akan lewat di atas bahu kiper yang sedang maju.
		# Tanpa ini kiper diam di depan lalu bola melambung melewati kepalanya.
		var di_kiper := ramal(b, bv, gk.global_position.x)
		var lambung: bool = di_kiper.x >= 0.0 and di_kiper.y > 1.5
		var jendela := 3.2 if lambung and not penalti else 1.6
		if di_gawang.x >= 0.0 and di_gawang.x < jendela and absf(di_gawang.z) < m.GOAL_HW + 0.35 and di_gawang.y < m.GOAL_H + 0.3:
			ancam = true
			_hadang(gk, t, s, k, b, bv, penalti, dt)
	if ancam:
		return
	if gk.dive_t > 0.0 or gk.stun > 0.0:
		return
	if not penalti and _umpan_silang(gk, t, s, k, b, bv, dt):
		return
	if penalti:
		geser(gk, Vector3(gx + s * 0.35, 0, 0), 0.6, false)
		gk.face_toward(b)
		return
	# lawan sudah mengayun kaki: berhenti dan pasang badan
	if ball.holder != null and ball.holder.team != t and ball.holder.siap and m.flat_dist(b, Vector3(gx, 0, 0)) < 15.0:
		gk.move_dir = gk.move_dir * 0.5
		if not k.get("loncat", false):      # loncatan kecil membuka kaki, tepat saat bola akan ditendang
			k["loncat"] = true
			if gk.action_t <= 0.0:
				gk.aksi("loncat_siap", -1.0, 1.25)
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
	# pulang dengan berlari hanya kalau jauh sekali dari gawangnya dan tidak sedang diincar
	geser(gk, sasaran, 1.0, m.flat_dist(sasaran, gk.global_position) > (3.5 if (sasaran.x - gk.global_position.x) * s < 0.0 else 1.6))
	gk.face_toward(b)
	_iseng[t] -= dt
	if _iseng[t] <= 0.0:
		_iseng[t] = randf_range(9.0, 18.0)
		if m.state == "play" and m.flat_dist(gk.global_position, b) > 17.0 and gk.flat_speed() < 0.5 and gk.action_t <= 0.0:
			gk.aksi("tepuk_sarung" if randf() < 0.5 else "atur_kawan")

## Umpan silang lambung ke tiang jauh: lintasannya tidak masuk mulut gawang,
## jadi bukan tembakan dan kiper tidak boleh mundur ke garis atau terbang
## seperti menghadap tembakan, lalu meninggalkan bola untuk penyerang tiang
## jauh. Kalau bola akan menyeberang di depan gawang pada tinggi yang bisa
## ditangkap dan kiper memang sampai, ia keluar menjemputnya. Yang terlalu
## tinggi, terlalu jauh, atau tidak sampai dibiarkan: kiper tetap di tempat
## jaga biasanya. Mengembalikan true kalau bola ini urusannya.
func _umpan_silang(gk, t: int, s: float, k: Dictionary, b: Vector3, bv: Vector3, dt: float) -> bool:
	if m.state != "play" or m.ball.holder != null or absf(bv.z) < 2.5:
		return false
	var gx: float = -m.HX * s
	var di_gawang := ramal(b, bv, gx)
	if di_gawang.x >= 0.0 and absf(di_gawang.z) < m.GOAL_HW and di_gawang.y < m.GOAL_H:
		return false      # masuk mulut gawang: itu tembakan, urusan _hadang
	var titik: Vector3 = k["silang_titik"]
	if not k["silang"]:
		# titik jemputnya dicari di sepanjang lintasan bola: tempat bola turun
		# ke tinggi yang bisa ditangkap selagi menyeberang di depan gawang
		var d: float = m.ball.linear_damp
		var ketemu := false
		for langkah in range(4, 49):
			var waktu := langkah * 0.05
			var f := (1.0 - exp(-waktu * d)) / d
			var calon := Vector3(b.x + bv.x * f, b.y + bv.y * f - 0.5 * G * waktu * waktu, b.z + bv.z * f)
			if calon.y < 0.4 or calon.y > 2.05 or (calon.x - gx) * s < 0.4 or (calon.x - gx) * s > 4.5 or absf(calon.z) > 2.6:
				continue
			# hanya keluar kalau memang sampai sebelum bola lewat; keluar lalu
			# tidak sampai meninggalkan gawang kosong untuk tiang jauh
			if m.flat_dist(gk.global_position, calon) > 4.2 * waktu + 0.2:
				continue
			titik = Vector3(calon.x, 0, calon.z)
			ketemu = true
			break
		if not ketemu:
			return false
		k["silang"] = true
		k["silang_titik"] = titik
	k["t"] += dt
	if k["t"] < k["reaksi"] * 0.7:
		gk.face_toward(b)
		return true
	# bola sudah dekat: tangkap, atau tinju menjauh kalau terlalu deras
	if m.flat_dist(gk.global_position, b) < 0.9 and b.y > 0.2 and b.y < 2.15:
		if m.umpan_balik(gk):
			m._give(gk)      # operan kawan: hanya boleh dengan kaki
		elif bv.length() < 17.0:
			m._keeper_hold(gk)
		else:
			m.catat_laga("tepis", t)
			m.rapor.catat(gk, "tepis")
			m.ball.kick(Vector3(s * 6.0, 2.5, signf(b.z) * 7.0 if b.z != 0.0 else 7.0), gk)
		return true
	geser(gk, titik, 1.0, m.flat_dist(titik, gk.global_position) > 1.2)
	gk.face_toward(b)
	return true

## Berdiri di garis bola ke tengah gawang; maju untuk mempersempit sudut.
func _tempat(b: Vector3, gx: float, s: float) -> Vector3:
	var g := Vector3(gx, 0, 0)
	var ke := b - g
	ke.y = 0
	var d := ke.length()
	# bola jauh: tetap dekat garis. Maju dari sana tidak mempersempit apa-apa, hanya membuka langit di atas kepalanya
	var maju := lerpf(0.7, 1.7, smoothstep(2.5, 9.0, d)) - 0.8 * smoothstep(10.0, 17.0, d)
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
	# bola lambung ditangkap di atas kepala, bukan di depan dada
	var bidang: float = gk.global_position.x + s * (0.02 if k.get("lambung", false) else 0.22)
	if _cek_tepis(gk, t, s, k, b, bv, bidang):
		return
	var r := ramal(b, bv, bidang)
	if r.x > 0.25:
		k["lambung"] = r.y > 1.6 and bv.y - G * r.x < -4.0
	if gk.dive_t > 0.0 and r.x >= 0.0:
		# bola yang akan lolos lewat di luar ujung tangan, bukan menembus sarung tangannya
		var j := _jangkauan_terbang(gk, r.z - gk.global_position.z - gk.sisa_terbang(r.x), r.y, r.x)
		gk.raih.kurang = 0.05 - j if j < 0.0 else 0.0
	if gk.dive_t > 0.0 or gk.stun > 0.0 or r.x < 0.0:
		return
	var perlu: float = r.z - gk.global_position.z
	if penalti and not k["terbang"]:
		if k["t"] < lerpf(0.16, 0.07, _mutu(t)):
			return
		_tebak_penalti(gk, t, k, perlu, r.x, r.y)
		return
	if k["t"] < k["reaksi"]:
		if k["t"] > 0.05 and absf(perlu) < 0.9:
			_pasang_badan(gk, k, b, bv, perlu, r)
		gk.move_dir = gk.move_dir * 0.8
		gk.face_toward(b)
		return
	# bola akan lewat di atas bahu dan masih lama sampainya: mundur ke garis gawang sambil
	# menyelaraskan badan dengan titik jatuhnya, lalu tangkap di bawah mistar
	if not penalti and r.y > 1.55 and r.x > LAMA_TERBANG:
		var garis := Vector3(-m.HX * s + s * 0.38, 0, clampf(r.z, -1.25, 1.25))
		geser(gk, garis, 1.0, false)      # mundur sambil terus melihat bola; lari berarti berbalik dan membelakanginya
		gk.face_toward(b)
		return
	if absf(perlu) < 0.42:
		gk.move_dir = Vector3.ZERO
		gk.face_toward(b)
		if r.x < (0.24 if r.y > 1.4 else 0.17) and not k["terbang"]:      # lompatan menjemput bola tinggi dimulai lebih dini
			k["terbang"] = true
			if not _pasang_badan(gk, k, b, bv, perlu, r):
				gk.tangkap(r.y)
		return
	# masih ada waktu untuk melangkah; kalau tidak, terbang
	if r.x > LAMA_TERBANG:
		geser(gk, Vector3(gk.global_position.x, 0, r.z), 1.0, false)
		gk.face_toward(b)
	elif not k["terbang"]:
		# tembakan keras dari jarak sedang ke pojok: arahnya tidak pernah terbaca persis. Dari jauh waktunya cukup
		var lama: float = k["t"] + r.x
		var ragu: float = lerpf(0.42, 0.24, _mutu(t)) * smoothstep(12.0, 23.0, bv.length()) * (1.0 - smoothstep(0.75, 1.1, lama)) * smoothstep(0.4, 1.0, absf(r.z))
		_terbang(gk, k, perlu - signf(perlu) * absf(m.rng.randfn(0.0, ragu)), r.x, r.y)

## Ditembak keras dari dekat: tidak ada waktu menangkap, badan dilebarkan sambil menjatuhkan satu lutut.
func _pasang_badan(gk, k: Dictionary, b: Vector3, bv: Vector3, perlu: float, r: Vector3) -> bool:
	if k.get("blok", false):
		return true
	if m.flat_dist(gk.global_position, b) + bv.length() * k["t"] > 6.0 or bv.length() < 11.0 or r.y > 1.3:
		return false
	k["blok"] = true
	gk.aksi("blok_kiper_ki" if gk.kiri().z * (perlu if absf(perlu) > 0.05 else randf() - 0.5) > 0.0 else "blok_kiper_ka")
	return true

func _terbang(gk, k: Dictionary, perlu: float, waktu: float, tinggi: float) -> void:
	k["terbang"] = true
	var sisi := signf(perlu) if perlu != 0.0 else 1.0
	var laju := 4.3 if not m.sedang_penalti() else 2.6
	var w := clampf(waktu, 0.14, LAMA_TERBANG)
	var pilih := ""
	var jarak := 0.0
	var harga := 99.0
	for j in BAHU:
		# badan berhenti sejauh rentangan lengan dari bola, supaya tangan menjemputnya di ujung, bukan di depan muka
		var bahu: Vector2 = BAHU[j]
		var naik := tinggi - bahu.y
		var d := clampf(absf(perlu) - bahu.x - sqrt(maxf(ULUR * ULUR - naik * naik, 0.0)), -0.3, laju * gk.tempuh(w))
		var ke := clampf(gk.global_position.z + d * sisi, -0.95, 0.95)      # jangan menembus tiang
		d = (ke - gk.global_position.z) * sisi
		var sisa := Vector2(absf(perlu) - d - bahu.x, naik)
		var h := absf(sisa.length() - ULUR) + 0.4 * maxf(0.0, -sisa.x) + 0.15 * maxf(0.0, -d) + (0.04 if j == "" else 0.0)
		# badan dibawa setinggi bolanya, supaya tangan tidak merogoh ke bawah atau menggapai lurus ke atas
		h += 0.6 * maxf(0.0, -naik - 0.12) + 0.45 * maxf(0.0, naik - 0.18)
		if h < harga:
			harga = h
			pilih = j
			jarak = d
	gk.terbang(sisi, jarak, waktu, pilih)

## Penalti: waktunya terlalu singkat untuk menunggu, jadi kiper memilih sisi. Kiper bagus lebih sering
## membaca arah badan penendang. Saat lawan yang menendang, kamu yang memilih lewat stik.
func _tebak_penalti(gk, t: int, k: Dictionary, perlu: float, waktu: float, tinggi: float) -> void:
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
		gk.tangkap(tinggi)
		return
	_terbang(gk, k, sisi * (absf(perlu) if signf(perlu) == sisi else 1.1), waktu, tinggi)

## Bola melewati bidang kiper di langkah ini? Kalau ya, apakah tangan atau badan ada di sana?
func _cek_tepis(gk, t: int, s: float, k: Dictionary, b: Vector3, bv: Vector3, bidang: float) -> bool:
	var tadi: float = k.get("bidang", bidang)      # kiper yang sedang maju tidak boleh "melewati" bolanya di antara dua langkah
	k["bidang"] = bidang
	if k["selesai"] or (_bola_lalu.x - tadi) * s < 0.0 or (b.x - bidang) * s > 0.0:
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
	m._komentari("tepis", t)
	_tepis(gk, s, titik, bv, dz, j)
	return true

## Sisa jangkauan dalam meter; negatif berarti bola lolos.
func _jangkauan(gk, k: Dictionary, dz: float, y: float) -> float:
	# badan masih terulur sesaat sesudah layangannya habis: bola yang tiba tepat saat itu tetap kena tangan
	if gk.dive_t > 0.0 or (k.get("terbang", false) and gk.stun > 0.5 and gk.dive_side != 0.0):
		return _jangkauan_terbang(gk, dz, y, 0.0)
	if gk.stun > 0.0:
		# sudah rebah: hanya bola rendah
		var sisi2: float = dz * gk.dive_side if gk.dive_side != 0.0 else absf(dz)
		return 0.95 - sisi2 if y < 0.5 and sisi2 > -0.35 else -1.0
	var sadar: bool = k["t"] >= k["reaksi"]
	if y > ((2.3 if k.get("lambung", false) else 2.05) if sadar else 1.75):
		return -1.0
	# belum sempat bereaksi: kalau kakinya sudah siap, badan yang melebar tetap menutup sebagian gawang
	var lebar: float = lerpf(0.6, 0.38, clampf(gk.velocity.length() / 4.0, 0.0, 1.0))
	return (0.66 if sadar else lebar) - absf(dz)

## Sama, untuk kiper yang sedang terbang, nanti detik dari sekarang. Dihitung dari letak bahu dan badannya yang sebenarnya.
func _jangkauan_terbang(gk, dz: float, y: float, nanti: float) -> float:
	var atas: bool = gk.jenis_terbang == "atas"      # melompat ke pojok atas butuh waktu lebih
	var maju := smoothstep(0.0, 1.0, clampf((LAMA_TERBANG - gk.dive_t + nanti) / (gk.lama_ulur * (1.4 if atas else 1.0)), 0.0, 1.0))
	var bahu: Vector2 = Vector2(0.1, 1.2).lerp(BAHU[gk.jenis_terbang], maju)
	var panggul := Vector2(0.0, lerpf(0.72, PANGGUL[gk.jenis_terbang], maju))
	var bola := Vector2(dz * gk.dive_side, y)
	var tangan := lerpf(0.5, JANGKAU - (0.12 if atas else 0.0), maju) - bola.distance_to(bahu)
	var badan := 0.28 - bola.distance_to(Geometry2D.get_closest_point_to_segment(bola, panggul, bahu))
	var kaki := 0.55 - absf(bola.x) if y < 0.6 else -1.0      # bola rendah di dekat kaki masih tertahan kaki
	var sisa := maxf(maxf(tangan, badan), kaki)
	return sisa + 0.2 if sisa >= 0.0 else sisa

func _tepis(gk, s: float, titik: Vector3, bv: Vector3, dz: float, sisa: float) -> void:
	var laju := bv.length()
	var sisi := signf(dz) if dz != 0.0 else 1.0
	m.ball.global_position = titik
	m._tambah_semangat(gk.team, 0.05)
	Suara.main("tepis", 0.9, randf_range(0.95, 1.06), titik)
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

func _pegang(gk, t: int, s: float, dt: float) -> void:
	gk.hold_t += dt
	# Kiper powerplay yang menerima bola di kaki ikut menggiring maju
	# sebentar, lalu mengoper. Di luar kotak ia pemain biasa: kaki saja.
	if power[t] and not m.ball.in_hands and m.state == "play":
		var tekan_awal: bool = m.openness(gk.global_position, t) < 2.2
		if gk.hold_t < 2.2 and not tekan_awal and gk.global_position.x * s < 7.0:
			gk.sprinting = true
			gk.move_dir = Vector3(s, 0, clampf(-gk.global_position.z * 0.12, -0.4, 0.4)).normalized()
			gk.face_toward(gk.global_position + gk.move_dir)
			return
	gk.face_toward(Vector3(0, 0, gk.global_position.z))
	gk.move_dir = Vector3.ZERO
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
