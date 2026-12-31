extends RefCounted
## Otak komputer: siapa menekan, siapa menutup ruang, ke mana lari tanpa bola,
## dan apa yang dilakukan pembawa bola (tembak, oper, terobos, giring).
## Kekuatan tim mengubah kecepatan berpikir dan ketelitian, bukan peluang undian.

var _kedua := [null, null]      # orang kedua yang sedang ikut menekan, per tim: jangan gampang berganti orang
var m                              # match.gd
var _tugas := [{}, {}]             # pemain -> titik jaga, dihitung ulang beberapa kali per detik
var _tugas_t := [0.0, 0.0]
var _ruang := {}                   # pemain -> geseran mencari ruang kosong
var _ruang_t := {}
var _lari := {}                    # pemain -> [sisa detik, titik]: lari setelah mengoper
var _pegang_t := 0.0
var _pemegang = null
var _bantu := {}                   # pemain -> [berlaku sampai, titik]: menjemput operan kawan yang terjepit
var _menyerang := 0                 # tim yang bentuknya sedang menyerang
var _pindah_t := 0.0
var _janji := {}                   # pemain -> [titik, terakhir dipakai, laju geser]: lihat _menetap
var _sabar := {}                   # pemain -> berapa lama bola sudah terbuka di depannya

var _gilir_t := 0.0                # kapan kawan berikutnya diminta bergerak saat bola ditahan lama
var _geser := {}                   # pemain -> [sisa detik, geseran, lari, terakhir dipakai]: lihat menunggu
var _berdiri := {}                 # pemain -> berapa lama ia sudah berdiri

const RUANG_BOLA := 3.2                   # meter

func _init(laga) -> void:
	m = laga

const MAJU := [-3.0, 0.0, 3.5]      # garis bertahan dalam, sedang, maju

func gawang(t: int) -> Vector3:
	return Vector3(-m.HX * m.attack_sign(t), 0, 0)

func langkah(dt: float) -> void:
	# siapa yang menyerang: bola harus jelas berpindah dulu, sentuhan sesaat tidak mengubah rencana satu tim
	var kini := 0 if m.has_possession(0) else (1 if m.has_possession(1) else _menyerang)
	if kini == _menyerang or m.state != "play":
		_menyerang = kini
		_pindah_t = 0.0
	else:
		_pindah_t += dt
		if _pindah_t > (0.12 if m.ball.in_hands else 0.32):
			_menyerang = kini
			_pindah_t = 0.0
	if m.ball.holder != _pemegang:
		_pemegang = m.ball.holder
		_pegang_t = 0.0
	_pegang_t += dt
	for p in _lari.keys():
		_lari[p][0] -= dt
		if _lari[p][0] <= 0.0 or not m.has_possession(p.team):
			_lari.erase(p)
	_gerakkan(_menyerang, dt)
	for t in 2:
		_tugas_t[t] -= dt
		if _tugas_t[t] <= 0.0:
			_tugas_t[t] = lerpf(0.42, 0.14, m.nalar(t))      # tim lemah telat membaca permainan, tapi tidak melamun
			_bagi_tugas(t)

## Dipanggil setiap operan lepas: pengoper langsung lari ke depan minta bola lagi (satu-dua).
func habis_oper(p, kawan) -> void:
	if p.role == 0 or kawan == null or m.mode != "laga":
		return
	var s: float = m.attack_sign(p.team)
	var pos: Vector3 = p.global_position
	if p.satu_dua:      # L1 + oper: lari sungguhan ke ruang di depan
		p.satu_dua = false
		_lari[p] = [2.8, Vector3(clampf(pos.x * s + 11.0, -18.0, 16.5) * s, 0, clampf(lerpf(pos.z, kawan.global_position.z, 0.2), -7.5, 7.5))]
		return
	if p.role == 1 and pos.x * s < -2.0 and m.rng.randf() < 0.6:
		return
	var tuju := Vector3(clampf(pos.x * s + 7.5, -18.0, 16.0) * s, 0, clampf(lerpf(pos.z, kawan.global_position.z, 0.35), -7.5, 7.5))
	_lari[p] = [1.9, tuju]

## Bola ditahan lama oleh satu orang: makin lama makin berani direbut, 0 sampai 1. Tanpa ini penekan berhenti
## selangkah di luar jangkauan kakinya dan menonton orang berjalan membawa bola sampai babak habis.
func gerah(t: int) -> float:
	var c = m.ball.holder
	if c == null or c.team == t or c.role == 0 or m.state != "play":
		return 0.0
	return clampf((_pegang_t - lerpf(3.4, 1.8, m.nalar(t))) / 3.0, 0.0, 1.0)

## Kawan pembawa bola tidak menonton. Begitu bola ditahan lebih dari sekejap, bergiliran satu orang yang paling lama
## berdiri berlari membuka diri ke ruang kosong, lalu kembali ke tempatnya dan disusul yang lain.
func _gerakkan(t: int, dt: float) -> void:
	for p in m.team_players[t]:
		_berdiri[p] = _berdiri.get(p, 0.0) + dt if p.flat_speed() < 0.8 else 0.0
	var c = m.ball.holder
	if m.mode != "laga" or m.state != "play" or c == null or c.team != t or c.role == 0 or m.ball.in_hands or _pegang_t < 1.1:
		_gilir_t = 0.25
		return
	_gilir_t -= dt
	if _gilir_t > 0.0:
		return
	_gilir_t = m.rng.randf_range(0.9, 1.5) * lerpf(1.4, 0.9, m.nalar(t))
	var q = null
	for p in m.team_players[t]:
		if p.role == 0 or p == c or m.dikendali(p) or _lari.has(p) or p.stun > 0.0 or p == m.pass_target:
			continue
		if q == null or _berdiri[p] > _berdiri[q]:
			q = p
	if q == null:
		return
	var s: float = m.attack_sign(t)
	var b: Vector3 = m.ball.global_position
	var pos: Vector3 = q.global_position
	var best := Vector3.INF
	var bs := -99.0
	for i in 16:
		var a := TAU * (i % 8) / 8.0
		var titik := pos + Vector3(cos(a), 0, sin(a)) * (4.0 if i < 8 else 6.5)
		if absf(titik.x) > 17.0 or absf(titik.z) > 8.6 or m.flat_dist(titik, b) < RUANG_BOLA + 0.4:
			continue
		if q.role == 1 and titik.x * s > b.x * s - 1.5:      # yang paling belakang tidak meninggalkan gawangnya
			continue
		var rapat := false
		for k in m.team_players[t]:
			if k != q and k.role != 0 and m.flat_dist(titik, _lari[k][1] if _lari.has(k) else k.global_position) < 3.0:
				rapat = true
				break
		if rapat:
			continue
		var n: float = minf(m.openness(titik, t), 4.0) * 0.6 + minf(m.lane_free(b, titik, t), 2.5) * 0.9 + (titik.x - pos.x) * s * 0.07 - absf(m.flat_dist(titik, b) - 7.0) * 0.08 + m.rng.randf() * 0.8
		if n > bs:
			bs = n
			best = titik
	if best != Vector3.INF:
		var cepat: bool = (best.x - pos.x) * s > 2.0 or m.rng.randf() < 0.3
		_lari[q] = [m.flat_dist(pos, best) / (5.5 if cepat else 3.8) + 0.4, best, cepat]

# ------------------------------------------------------------------ tanpa bola
func tempat(p) -> Vector3:
	if _menyerang == p.team:
		return _serang(p)
	return _tugas[p.team].get(p, _dasar_bertahan(p))

func _dasar_bertahan(p) -> Vector3:
	var s: float = m.attack_sign(p.team)
	var d: Vector2 = m.tempat_jaga(p.team, p.role) + Vector2(MAJU[m.taktik(p.team, "garis")], 0)
	var b: Vector3 = m.ball.global_position
	return Vector3(clampf(d.x + b.x * s * 0.38, -17.5, 8.0) * s, 0, clampf(d.y + b.z * 0.3, -8.8, 8.8))

## Bertahan: satu menekan, satu menutup jalur ke gawang, sisanya mengawal lawan paling berbahaya.
func _bagi_tugas(t: int) -> void:
	var lama: Dictionary = _tugas[t]
	var baru := {}
	var s: float = m.attack_sign(t)
	var g := gawang(t)
	var b: Vector3 = m.ball.global_position
	var bebas := []
	var penekan := pengejar(t)
	for p in m.team_players[t]:
		if p.role != 0 and not p in penekan and not m.dikendali(p):
			bebas.append(p)
	var rapat: bool = m.taktik(t, "garis") == 0
	# penutup: di belakang penekan, di garis bola ke gawang
	var ke := g - b
	ke.y = 0
	var jauh := ke.length()
	if jauh > 5.0 and bebas.size() > 0:
		var mundur := clampf(jauh * 0.4, 2.6, 5.0)
		if rapat and b.x * s > 2.0:
			mundur = minf(jauh - 2.0, 7.5)
		var tutup := b + ke / jauh * mundur + Vector3(0, 0, -signf(b.z) * 0.9)
		var q = _terdekat(bebas, tutup, lama)
		baru[q] = tutup
		bebas.erase(q)
	var lawan := []
	for o in m.team_players[1 - t]:
		if o.role != 0 and o != m.ball.holder:
			lawan.append(o)
	lawan.sort_custom(func(x, y) -> bool: return m.flat_dist(x.global_position, g) < m.flat_dist(y.global_position, g))
	for o in lawan:
		if bebas.is_empty():
			break
		var op: Vector3 = o.global_position
		var arah := g - op
		arah.y = 0
		var renggang: float = lerpf(0.9, 2.6, clampf(m.flat_dist(op, b) / 14.0, 0.0, 1.0)) + 0.9 * (1.0 - m.nalar(t))
		if m.taktik(t, "tekanan") == 2:
			renggang *= 0.8
		var jaga := op + arah.normalized() * renggang + (b - op).normalized() * 0.5
		var batas: float = [-3.0, 4.0, 9.0][m.taktik(t, "garis")]
		jaga.x = minf(jaga.x * s, batas) * s
		var q = _terdekat(bebas, jaga, lama)
		baru[q] = jaga
		bebas.erase(q)
	for p in bebas:
		baru[p] = _dasar_bertahan(p)
	for p in baru:
		var x: Vector3 = baru[p]
		baru[p] = Vector3(clampf(x.x, -18.3, 18.3), 0, clampf(x.z, -9.0, 9.0))
	_tugas[t] = baru

func _terdekat(arr: Array, titik: Vector3, lama: Dictionary):
	var best = arr[0]
	var bd := 999.0
	for p in arr:
		var d: float = m.flat_dist(p.global_position, titik)
		# setia pada tugas tadi supaya dua pemain tidak bertukar terus
		if lama.has(p) and m.flat_dist(lama[p], titik) < 2.0:
			d -= 1.5
		if d < bd:
			bd = d
			best = p
	return best

## Siapa yang mengejar bola: yang paling cepat sampai.
func penekan_bola(t: int):
	var best = null
	var bw := 999.0
	var liar: bool = m.ball.holder == null
	var g := gawang(t)
	var b: Vector3 = m.ball.global_position
	for p in m.team_players[t]:
		if p.role == 0 or p.stun > 0.3:
			continue
		var w: float
		if liar:
			var titik: Vector3 = m._intercept(p)
			w = m.flat_dist(p.global_position, titik) / p.sprint_speed + m.flat_dist(b, titik) * 0.01
		else:
			w = m.flat_dist(p.global_position, b) / p.sprint_speed
			# yang sudah tertinggal di belakang bola kurang berguna
			if m.flat_dist(p.global_position, g) > m.flat_dist(b, g) + 1.0:
				w += 0.35
		# pemain yang dipegang orang hanya dihitung kalau memang sedang mengejar
		if m.dikendali(p):
			w += -0.45 if mengejar(p) else 0.9
		if w < bw:
			bw = w
			best = p
	return best

## Orang yang memegang p sungguh sedang mendatangi bola.
func mengejar(p) -> bool:
	var ke: Vector3 = m.ball.global_position - p.global_position
	ke.y = 0
	var d := ke.length()
	return d < 1.6 or p in m.titip or (d < 7.0 and p.move_dir.length() > 0.3 and p.move_dir.normalized().dot(ke / d) > 0.55)

## Yang menekan bola, terdekat lebih dulu. Biasanya satu; dua kalau diminta, kalau taktiknya mengejar terus, atau lawan level Sulit.
func pengejar(t: int) -> Array:
	# kick off baru ditendang, atau bola di tangan kiper lawan: jaga bentuk dulu, jangan menyerbu
	if m._kick_tim == 1 - t and m._t - m._mulai_t < m.JEDA_KICKOFF:
		return []
	if m.ball.in_hands and m.ball.holder != null and m.ball.holder.team != t:
		return []
	var satu = penekan_bola(t)
	if satu == null:
		return []
	var c = m.ball.holder
	var out := [satu]
	if c == null or c.team == t or c.role == 0:
		return out
	var b: Vector3 = m.ball.global_position
	var s: float = m.attack_sign(t)
	var wilayah: bool = b.x * s < 0.0
	var dua: bool = m.bantu_tekan[t] or m.taktik(t, "tekanan") == 2 and (wilayah or m.nalar(t) > 0.7) or m.teams[t].get("sulit", false) and (wilayah or absf(b.z) > 6.0) or gerah(t) > 0.6
	if not dua and not (m.dikendali(satu) and m.flat_dist(satu.global_position, b) > 4.0):
		return out
	var best = null
	var bd: float = 14.0 if m.bantu_tekan[t] else 10.5
	var bn := INF
	for p in m.team_players[t]:
		if p.role == 0 or p == satu or m.dikendali(p) or p.stun > 0.3:
			continue
		if m.flat_dist(p.global_position, b) > bd:
			continue
		# yang paling cepat memotong jalan penggiring, bukan yang sekarang kebetulan paling dekat tapi tertinggal di belakangnya
		var d: float = m.flat_dist(p.global_position, _nanti(c, p)) - (0.8 if _kedua[t] == p else 0.0)
		if d < bn:
			bn = d
			best = p
	_kedua[t] = best
	if best != null:
		out.append(best)
	return out

## Tempat penggiring akan berada saat pemain ini sampai. Yang baru menerima bola dianggap akan maju ke gawang.
func _nanti(c, p) -> Vector3:
	var b: Vector3 = m.ball.global_position
	var maju: Vector3 = gawang(p.team) - b
	maju.y = 0
	var laju := Vector3(c.velocity.x, 0, c.velocity.z).lerp(maju.normalized() * 4.0, clampf(1.0 - c.flat_speed() / 3.0, 0.0, 1.0))
	var db: float = m.flat_dist(p.global_position, b)
	return b + laju * clampf(db / p.sprint_speed, 0.18 if db < 2.0 else 0.3, 1.1)

## Menyerang: bentuk dasar, lalu tiap pemain bergeser ke ruang yang kosong.
func _serang(p) -> Vector3:
	var s: float = m.attack_sign(p.team)
	if _lari.has(p):
		return _lari[p][1]
	var b: Vector3 = m.ball.global_position
	var bx := b.x * s
	var gk = m.ball.holder
	if p.role != 0 and gk != null and gk.role == 0 and gk.team == p.team and bx < -10.0:
		return _keluar_dari_kiper(p, s, bx)
	if p.role != 0:
		var bantu := _bantu_pembawa(p)
		if bantu != Vector3.INF:
			return bantu
	var sisi := -1.0 if p.role == 2 else 1.0
	var x := 0.0
	var z := 0.0
	match p.role:
		0:
			return p.global_position
		1:
			x = bx - 6.0
			z = b.z * 0.35
			var pg = m.ball.holder
			if pg != null and pg.role in [2, 3] and bx > 6.0:
				x = bx - 5.0
				z = b.z * 0.15
		2, 3:
			x = bx + 3.5
			z = sisi * 6.6
			if m.ball.holder != null and m.ball.holder.role == 1 and bx > 1.0:
				x = bx - 4.0 if b.z * sisi < 0.0 else bx + 3.0
			elif bx > 7.0 and b.z * sisi < -1.5:
				# bola di sayap seberang: menyusup ke tiang jauh
				x = 17.6
				z = sisi * 1.9
			elif bx > 7.0 and absf(b.z) <= 1.5:
				x = bx + 3.0
				z = sisi * 4.6
		4:
			x = clampf(bx + 8.0, 1.0, 14.8)
			z = clampf(b.z * 0.45, -3.6, 3.6)
			if bx > 9.0:
				x = 14.5
				z = -signf(b.z) * 0.6
	match m.taktik(p.team, "formasi"):
		"2-2":
			if p.role == 3:      # bek kedua, sejajar fixo di sisi seberangnya
				x = bx - 5.0
				z = 3.4 if b.z < 2.0 else -1.0
			elif p.role == 1:
				z = -3.4 if b.z > -2.0 else 1.0
			elif p.role == 4 and bx < 9.0:
				z = 5.2 if b.z < 3.0 else 0.0
		"3-1":
			if p.role in [2, 3] and bx < 8.0:
				x = minf(x, bx - 1.0)
		"4-0":
			if p.role == 4 and bx < 9.0:
				# datang menjemput bola, dan ruang di belakangnya dimasuki bergantian
				x = bx + 1.5
				z = -signf(b.z + 0.01) * 2.2
			elif p.role in [2, 3] and bx < 7.0 and int(m._t / 4.0) % 2 == p.role - 2:
				x = bx + 7.0
				z = sisi * 4.0
	if m.taktik(p.team, "garis") == 2 and p.role == 1:
		x += 2.0
	x += sin(m._t * 0.7 + p.role * 2.1 + p.team) * 0.9
	z += sin(m._t * 0.55 + p.role * 1.3 + p.team * 2.0) * 0.8
	var dasar := Vector3(clampf(x, -17.0, 18.0) * s, 0, clampf(z, -8.7, 8.7))
	return dasar + _cari_ruang(p, dasar)

## Bola di kiper sendiri: menyebar supaya ada tiga pilihan operan, tidak ada yang berdiri di depan hidungnya. Bek menjemput di satu sudut,
## sayap menepi, pivot menunggu di tengah lapangan pada sisi seberangnya.
func _keluar_dari_kiper(p, s: float, bx: float) -> Vector3:
	var bek = m.role_of(p.team, 1)
	var sudut := 1.0 if bek == null or bek.global_position.z >= 0.0 else -1.0
	var q: Vector2
	match p.role:
		1:
			q = Vector2(bx + 5.6, sudut * 5.2)
		4:
			q = Vector2(bx + 17.0, -sudut * 2.4)
		_:
			var sisi := -1.0 if p.role == 2 else 1.0
			q = Vector2(bx + (11.5 if sisi == sudut else 8.0), sisi * 7.3)
	q += Vector2(sin(m._t * 0.7 + p.role * 2.1 + p.team) * 0.8, sin(m._t * 0.55 + p.role * 1.3 + p.team * 2.0) * 0.7)
	var dasar := Vector3(clampf(q.x, -15.5, 18.0) * s, 0, clampf(q.y, -8.7, 8.7))
	return dasar + _cari_ruang(p, dasar)

## Pembawa bola terjepit: kawan terdekat mendekat dan membuka diri untuk dioper.
func _bantu_pembawa(p) -> Vector3:
	var c = m.ball.holder
	if c == null or c.team != p.team or c == p or m.state != "play" or m.openness(c.global_position, p.team) > 2.3:
		return Vector3.INF
	var cp: Vector3 = c.global_position
	for k in m.team_players[p.team]:
		if k.role != 0 and k != c and k != p and not m.dikendali(k) and m.flat_dist(k.global_position, cp) < m.flat_dist(p.global_position, cp):
			return Vector3.INF
	if _bantu.get(p, [0.0])[0] > m._t:
		return _bantu[p][1]
	var s: float = m.attack_sign(p.team)
	var best := Vector3.INF
	var bs := -99.0
	for i in 8:
		var a := TAU * i / 8.0
		var q := cp + Vector3(cos(a), 0, sin(a)) * 5.0
		if absf(q.x) > 18.3 or absf(q.z) > 9.0:
			continue
		var n: float = minf(m.lane_free(cp, q, p.team), 2.5) + minf(m.openness(q, p.team), 3.5) * 0.7 - m.flat_dist(p.global_position, q) * 0.22 + cos(a) * s * 0.2
		if n > bs:
			bs = n
			best = q
	_bantu[p] = [m._t + 0.35, best]
	return best

func _cari_ruang(p, dasar: Vector3) -> Vector3:
	if _ruang_t.get(p, 0.0) > m._t:
		return _ruang.get(p, Vector3.ZERO)
	_ruang_t[p] = m._t + m.rng.randf_range(0.5, 0.8)
	var b: Vector3 = m.ball.global_position
	var best := Vector3.ZERO
	var bs := -99.0
	for off in [Vector3.ZERO, Vector3(2.4, 0, 0), Vector3(-2.4, 0, 0), Vector3(0, 0, 2.2), Vector3(0, 0, -2.2)]:
		var q: Vector3 = dasar + off
		if absf(q.z) > 9.0 or absf(q.x) > 18.3:
			continue
		var n: float = minf(m.openness(q, p.team), 4.0) * 0.6 + minf(m.lane_free(b, q, p.team), 2.5) * 0.8
		if off == _ruang.get(p, Vector3.ZERO):
			n += 0.4
		if n > bs:
			bs = n
			best = off
	_ruang[p] = best
	return best

# ------------------------------------------------------------------ satu pemain
## urut: ke berapa ia menekan bola, -1 kalau bukan tugasnya.
func pemain(p, berpikir: bool, urut: int) -> void:
	var ball = m.ball
	if m.is_locked(p):
		p.move_dir = Vector3.ZERO
		if m.state_t > 1.1 and berpikir and m.state != "adu_siap":
			bola_mati(p)
		return
	if m.state == "kickoff":
		menunggu(p, m.tempat_kickoff(p), 0.6)
		return
	if m.state == "setpiece":
		menunggu(p, _jauhi_kawan(p, m.tempat_mati(p)), 0.85)
		return
	if ball.holder == p:
		if not p.siap:
			if berpikir:
				pembawa(p)
			_giring(p, m.get_physics_process_delta_time())
		return
	if m.pass_target == p and ball.holder == null:
		m.go_to(p, m._intercept(p), 1.0, true)
		return
	if not m.has_possession(p.team) and urut >= 0:
		_tekan(p, urut)
		return
	# operan lawan lewat di dekatnya: potong kalau ia sampai lebih dulu
	if ball.holder == null and m.pass_target != null and m.pass_target.team != p.team and m.state == "play" and m.nalar(p.team) > 0.5:
		var titik: Vector3 = m._intercept(p)
		var d: float = m.flat_dist(p.global_position, titik)
		if d < 4.5 and d < m.flat_dist(m.pass_target.global_position, titik) * m.nalar(p.team):
			m.go_to(p, titik, 1.0, true)
			return
	var tuju := tempat(p)
	var s: float = m.attack_sign(p.team)
	var lari: bool = _lari.has(p) and (_lari[p].size() < 3 or _lari[p][2])
	if _menyerang != p.team:
		# bola sudah melewati kita: lari pulang
		lari = p.global_position.x * s > ball.global_position.x * s + 0.5 or m.flat_dist(p.global_position, tuju) > 4.5
	elif tuju.x * s > 16.0:
		lari = true
	tuju = _menetap(p, _beri_ruang(p, tuju), m.get_physics_process_delta_time())
	m.go_to(p, _jauhi_kawan(p, tuju), 0.95 if lari else 0.78, lari)

## Menunggu bola mati bukan mematung: sesudah sampai di tempatnya tiap pemain bergeser satu dua langkah di waktunya sendiri,
## dan kawan yang akan dioper sesekali lari pendek membuka diri.
func menunggu(p, tuju: Vector3, cepat: float, lari := false) -> void:
	var g = _geser.get(p)
	if g == null or m._t - float(g[3]) > 0.4:
		g = [m.rng.randf_range(0.1, 0.8), Vector3.ZERO, false, m._t]
		_geser[p] = g
	g[3] = m._t
	var pagar: bool = m._jenis_mati == "bebas" and m.state != "kickoff" and p.team != m.setpiece_taker.team and p.role in [1, 4]      # pagar betis tetap rapat
	if pagar or m.flat_dist(p.global_position, tuju) > 2.6 and g[1] == Vector3.ZERO:
		m.go_to(p, tuju, cepat, lari)
		return
	g[0] -= m.get_physics_process_delta_time()
	if g[0] <= 0.0:
		var serang: bool = m.setpiece_taker != null and p.team == m.setpiece_taker.team
		var baru := Vector3.ZERO
		if g[1] == Vector3.ZERO or m.rng.randf() < 0.35:
			g[2] = serang and m.state != "kickoff" and m.rng.randf() < 0.4
			baru = Vector3.RIGHT.rotated(Vector3.UP, m.rng.randf() * TAU) * (m.rng.randf_range(1.8, 2.6) if g[2] else m.rng.randf_range(0.7, 1.15))
			if not _boleh_geser(p, tuju + baru, serang):
				baru = Vector3.ZERO
		else:
			g[2] = false
		g[1] = baru
		g[0] = m.rng.randf_range(0.7, 1.5)
		if m.flat_dist(p.global_position, tuju + baru) > 0.35:
			p.tunggu = false
	m.go_to(p, tuju + g[1], 0.95 if g[2] else 0.55)

func _boleh_geser(p, q: Vector3, serang: bool) -> bool:
	if absf(q.x) > m.HX - 0.6 or absf(q.z) > m.HZ - 0.4:
		return false
	if m.state == "kickoff":
		return q.x * m.attack_sign(p.team) < -0.5 and (serang or Vector2(q.x, q.z).length() > 3.4)
	if m.flat_dist(q, m._tujuan_mati) < (2.2 if serang else 4.3):
		return false
	if m._jenis_mati in ["penalti", "sepuluh"] and (m._tujuan_mati.x - q.x) * m.attack_sign(m.setpiece_taker.team) < 0.8:
		return false
	for k in m.players:
		if k != p and m.flat_dist(k.global_position, q) < 0.9:
			return false
	return true

## Rencana pemain tanpa bola tidak melompat-lompat. Titik tujuannya bergeser secepat orang berlari, dan perubahan kecil
## diabaikan; tanpa ini pembagian tugas yang berganti beberapa kali per detik membuat pemain mondar-mandir di tempat.
func _menetap(p, tuju: Vector3, dt: float) -> Vector3:
	var j = _janji.get(p)
	if j == null or m._t - j[1] > 0.3:      # baru saja sibuk hal lain (mengejar, mengoper): mulai dari rencana baru
		_janji[p] = [tuju, m._t, Vector3.ZERO]
		return tuju
	j[1] = m._t
	var beda: Vector3 = tuju - j[0]
	beda.y = 0
	var d := beda.length()
	# selisih yang tidak berarti dibiarkan; dekat bola lebih teliti
	var longgar := clampf(m.flat_dist(p.global_position, m.ball.global_position) * 0.09, 0.35, 1.2)
	var mau := Vector3.ZERO
	if d > longgar:
		mau = beda / d * minf((d - longgar) * 2.6, 5.5)
	j[2] = (j[2] as Vector3).lerp(mau, 1.0 - exp(-dt * 6.0))
	j[0] += j[2] * dt
	return j[0]

## Bola sudah diurus kawan: jangan ikut mengerumuni, tetap di luar lingkaran RUANG_BOLA.
func _beri_ruang(p, tuju: Vector3) -> Vector3:
	if m.state != "play":
		return tuju
	var b: Vector3 = m.ball.global_position
	b.y = 0
	var ada := false
	for k in m.team_players[p.team]:
		if k != p and k.role != 0 and m.flat_dist(k.global_position, b) < m.flat_dist(p.global_position, b):
			ada = true
			break
	if not ada:
		return tuju
	var ke: Vector3 = tuju - b
	ke.y = 0
	var d := ke.length()
	if d < RUANG_BOLA:
		# keluar lewat sisi tempat ia berada sekarang, bukan menembus kerumunan
		var arah: Vector3 = ke if d > 0.8 else p.global_position - b
		arah.y = 0
		tuju = b + (arah.normalized() if arah.length() > 0.1 else Vector3(0, 0, 1)) * RUANG_BOLA
		tuju.x = clampf(tuju.x, -18.5, 18.5)
		tuju.z = clampf(tuju.z, -9.2, 9.2)
	return tuju

## Jangan menumpuk dengan kawan sendiri.
func _jauhi_kawan(p, tuju: Vector3) -> Vector3:
	for k in m.team_players[p.team]:
		if k == p or k.role == 0:
			continue
		var geser: Vector3 = p.global_position - k.global_position
		geser.y = 0
		var d := geser.length()
		if d < 2.4:
			tuju += (geser / d if d > 0.05 else Vector3(0, 0, 1.0 if p.role % 2 == 0 else -1.0)) * (2.4 - d) * 1.3
	return tuju

## Menempel pembawa bola tanpa merebut; rebutannya tetap keputusan orang yang memegangnya.
func tempel(p) -> void:
	var c = m.ball.holder
	var b: Vector3 = m.ball.global_position
	var ke := gawang(p.team) - b
	ke.y = 0
	m.go_to(p, b + ke.normalized() * 1.0 + Vector3(c.velocity.x, 0, c.velocity.z) * 0.18, 1.0, m.flat_dist(p.global_position, b) > 2.6)

func _tekan(p, urut := 0) -> void:
	var ball = m.ball
	var c = ball.holder
	var b: Vector3 = ball.global_position
	if c == null:
		m.go_to(p, m._intercept(p), 1.0, true)
		return
	var g := gawang(p.team)
	var s: float = m.attack_sign(p.team)
	var panas := gerah(p.team)
	if m.taktik(p.team, "tekanan") == 0 and b.x * s > 2.0 and not m.bantu_tekan[p.team] and panas <= 0.0:
		m.go_to(p, b + (g - b).normalized() * 3.4, 0.9)
		return
	var ke_gol := (g - b)
	ke_gol.y = 0
	ke_gol = ke_gol.normalized()
	var db: float = m.flat_dist(p.global_position, b)
	# datang cepat, lalu merendah di antara bola dan gawang sambil menunggu bola lepas dari kaki
	var jarak: float = 0.35 * (1.0 - m.mutu(p, "tahan")) + (0.75 if c.flat_speed() < 2.0 or c.facing.dot(ke_gol) < 0.2 else 0.95)
	jarak = lerpf(jarak, 0.6, panas)
	var peluang: String = m.nilai_rebut(p)
	var arah := ke_gol
	if panas > 0.0:
		p.tunggu = false      # maju terus sampai kakinya sampai, bukan berhenti selangkah sebelumnya
		var dari: Vector3 = p.global_position - b      # jalan terdekat ke bola
		var badan: Vector3 = c.global_position - b
		dari.y = 0
		badan.y = 0
		if dari.length() > 0.05 and badan.length() > 0.05:
			dari = dari.normalized()
			badan = badan.normalized()
			if dari.dot(badan) > 0.25:      # terhalang badan pembawanya: memutar lewat sisi yang lebih dekat
				var sisi := Vector3(-badan.z, 0, badan.x)
				dari = (sisi if sisi.dot(dari) >= 0.0 else -sisi) - badan * 0.3
			arah = ke_gol.lerp(dari.normalized(), minf(1.0, panas * 2.0)).normalized()
	var sasaran := b + arah * jarak + Vector3(c.velocity.x, 0, c.velocity.z) * lerpf(0.18, 0.3, panas)
	if urut == 1:      # orang kedua menutup sisi yang kosong, bukan berdiri di tempat yang sama
		var sisi := Vector3(-ke_gol.z, 0, ke_gol.x)
		if sisi.dot(p.global_position - b) < 0.0:
			sisi = -sisi
		# masih jauh: memotong ke tempat penggiring akan berada, bukan mengejar dari belakang
		sasaran = _nanti(c, p) + (ke_gol * 0.35 + sisi).normalized() * 0.95
	m.go_to(p, sasaran, 1.0, db > 2.6)
	if m.state != "play" or p.tackle_cool > 0.0 or p.stun > 0.0:
		return
	var dt: float = m.get_physics_process_delta_time()
	# penggiring datang lurus ke arah kita: kaki dijulurkan sebelum bola lewat
	var nanti: Vector3 = b + (c.velocity - p.velocity) * 0.16
	var datang: bool = c.flat_speed() > 3.0 and db < 2.4 and m.flat_dist(p.global_position, nanti) < 1.0 and not m.dari_belakang(p, c) and c.kebal_t <= 0.0
	if datang or peluang == "bersih" or peluang == "colek":
		_sabar[p] = _sabar.get(p, 0.0) + dt * (maxf(0.6, lerpf(0.2, 4.2, m.mutu(p, "tahan"))) if datang else (1.0 if peluang == "bersih" else maxf(0.18, lerpf(0.05, 0.85, m.mutu(p, "tahan")))) + panas * 2.5)
		var tunggu := lerpf(0.5, 0.13, m.mutu(p, "tahan")) * (1.0 - 0.4 * panas)
		if m.gaya(p.team) == "keras":
			tunggu *= 0.7
		if _sabar[p] > tunggu:
			_sabar[p] = 0.0
			m.try_tackle(p, true)
	else:
		_sabar[p] = maxf(0.0, _sabar.get(p, 0.0) - dt * 0.5)
		# menyapu: tim keras melakukannya walau dari belakang, dan itu berisiko pelanggaran
		if db > 1.2 and db < 2.4 and p.facing.dot((b - p.global_position).normalized()) > 0.85:
			var dari_belakang: bool = m.dari_belakang(p, c)
			var nafsu := 0.0
			if m.gaya(p.team) == "keras":
				nafsu = 0.5 if not dari_belakang else 0.22
			elif not dari_belakang:
				nafsu = 0.12
			elif m.flat_dist(b, g) < 9.0:
				nafsu = 0.1
			if m.kartu != null and m.kartu.punya_kuning(p):
				nafsu *= 0.0 if dari_belakang else 0.4      # sudah kena kartu kuning: hati-hati
			if m.rng.randf() < nafsu * dt:
				m.slide(p)

# ------------------------------------------------------------------ membawa bola
## Mutu peluang menembak dari titik ini, 0 sampai 1, dan pojok yang dibidik.
func peluang(pos: Vector3, t: int) -> Vector2:
	var gx: float = m.HX * m.attack_sign(t)
	var d: float = m.flat_dist(pos, Vector3(gx, 0, 0))
	if d > 17.0:
		return Vector2(0, 0)
	var gk = m.gk_of(1 - t)
	var best := Vector2(0, 0)
	for tz in [-1.22, -0.7, 0.0, 0.7, 1.22]:
		var ke := Vector3(gx, 0, tz)
		var celah := 1.0
		if gk != null:
			var u: float = clampf((gk.global_position.x - pos.x) / maxf(0.01, absf(gx - pos.x)) * signf(gx - pos.x), 0.0, 1.0)
			celah = clampf(absf(lerpf(pos.z, tz, u) - gk.global_position.z) / 1.1, 0.0, 1.0)
		var jalur := _jalur_lapangan(pos, ke, t)
		var n: float = clampf(1.05 - d * 0.05, 0.08, 0.95) * (0.3 + 0.7 * celah)
		if jalur < 0.45:
			n *= 0.12
		elif jalur < 0.8:
			n *= 0.6
		# sudut sempit di dekat garis gawang
		n *= clampf(absf(gx - pos.x) / maxf(d, 0.1) * 1.5, 0.15, 1.0)
		if n > best.x:
			best = Vector2(n, tz)
	return best

## Seperti lane_free, tetapi kiper tidak dihitung.
func _jalur_lapangan(a: Vector3, b: Vector3, t: int) -> float:
	var best := 99.0
	var p := Vector2(a.x, a.z)
	var q := Vector2(b.x, b.z)
	for o in m.team_players[1 - t]:
		if o.role == 0:
			continue
		var c := Vector2(o.global_position.x, o.global_position.z)
		best = minf(best, Geometry2D.get_closest_point_to_segment(c, p, q).distance_to(c))
	return best

func _nilai_oper(p, k, titik: Vector3) -> float:
	var pos: Vector3 = p.global_position
	var d: float = m.flat_dist(pos, titik)
	if d < 2.2 or d > 20.0:
		return -1.0
	var s: float = m.attack_sign(p.team)
	var aman: float = smoothstep(0.5, 1.8, m.lane_free(pos, titik, p.team)) * clampf(m.openness(titik, p.team) / 2.6, 0.15, 1.0)
	aman *= 1.0 - 0.02 * maxf(0.0, d - 9.0)
	var maju := (titik.x - pos.x) * s
	return aman * (peluang(titik, p.team).x * 1.05 + clampf(maju, -6.0, 10.0) * 0.016 + 0.1)

func pembawa(p) -> void:
	if m.satu != null and m.satu.layani(p):
		return
	var t: int = p.team
	var s: float = m.attack_sign(t)
	var pos: Vector3 = p.global_position
	var mutu: float = m.strength(t)
	var kabur := 0.1 * (1.0 - mutu)
	var tekanan: float = m.openness(pos, t)
	var gaya: String = m.gaya(t)
	var d_gol: float = m.flat_dist(pos, Vector3(m.HX * s, 0, 0))
	var tembak := peluang(pos, t)
	var nt: float = tembak.x + m.rng.randfn(0.0, kabur)
	# menembak
	var ambang := 0.5 - minf(_pegang_t, 4.0) * 0.045
	if gaya == "jauh":
		ambang -= 0.14
	elif gaya == "oper":
		ambang += 0.04
	if m.geledek_siap(t):
		ambang -= 0.12
	if m.pinggir != null and t == 0:
		ambang += m.pinggir.ambang()
	# mengoper
	var best = null
	var jenis := "biasa"
	var no := 0.0
	for k in m.team_players[t]:
		if k == p:
			continue
		var kp: Vector3 = k.global_position
		if k.role == 0:
			var np: float = _nilai_oper(p, k, kp) * 0.35 if tekanan < 1.8 and pos.x * s < -4.0 else -1.0
			if np > no:
				no = np
				best = k
				jenis = "biasa"
			continue
		var n: float = _nilai_oper(p, k, kp) * (m.satu.bobot(k) if m.satu != null else 1.0) + m.rng.randfn(0.0, kabur * 0.6)
		if n > no:
			no = n
			best = k
			jenis = "biasa"
		# bola terobosan: ruang di depan kawan yang lebih dulu ia capai
		var depan := kp + Vector3(s * 4.0, 0, 0) + Vector3(k.velocity.x, 0, k.velocity.z) * 0.4
		if absf(depan.x) < 18.5 and absf(depan.z) < 9.0 and m.openness(depan, t) > m.flat_dist(depan, kp) * 0.8:
			var nd: float = _nilai_oper(p, k, depan) * 0.92 + m.rng.randfn(0.0, kabur * 0.6)
			if nd > no:
				no = nd
				best = k
				jenis = "terobos"
		# jalur tertutup tapi kawan bebas: angkat
		var dk: float = m.flat_dist(pos, kp)
		if dk > 7.0 and dk < 16.0 and m.lane_free(pos, kp, t) < 0.9 and m.openness(kp, t) > 2.8:
			var nl := (peluang(kp, t).x * 0.8 + 0.1) * 0.7
			if nl > no:
				no = nl
				best = k
				jenis = "lambung"
	if nt > ambang and nt > no * 0.95:
		tembak_ke(p, tembak.y, d_gol)
		return
	var butuh := 0.2
	if tekanan < 2.0:
		butuh = 0.09
	if _pegang_t > 2.6:
		butuh -= 0.06
	butuh += [0.05, 0.0, -0.05][m.taktik(t, "tempo")]
	if gaya == "oper":
		butuh -= 0.05
	if best != null and no > butuh and _pegang_t > lerpf(0.5, 0.25, mutu) * [1.5, 1.0, 0.6][m.taktik(t, "tempo")]:
		var arah: Vector3 = (best.global_position - pos).normalized()
		m.do_pass(p, arah, jenis, best)
		return
	p.sprinting = tekanan > 2.6 and p.stamina > 0.35

func tembak_ke(p, tz: float, d: float) -> void:
	var mutu: float = m.mutu(p, "tembak")
	# tim lemah sering membidik terlalu ke tengah
	var ke: float = tz * lerpf(0.72, 1.0, mutu) + m.rng.randfn(0.0, 0.2)
	var tenaga := clampf(0.42 + d * 0.03 + m.rng.randfn(0.0, 0.1), 0.35, 0.92)
	m.shoot(p, tenaga, ke, true)

## Arah giring dihitung tiap langkah fisika lalu dihaluskan, jadi lintasannya melengkung.
func _giring(p, dt: float) -> void:
	var pos: Vector3 = p.global_position
	var s: float = m.attack_sign(p.team)
	var goal := Vector3(m.HX * s, 0, 0)
	var dir := (goal - pos).normalized()
	var d_gol: float = m.flat_dist(pos, goal)
	for o in m.team_players[1 - p.team]:
		var off: Vector3 = pos - o.global_position
		off.y = 0
		var d := off.length()
		if d > 3.4 or d < 0.01 or o.role == 0:
			continue
		var n := off / d
		dir += n * (3.4 - d) * 0.4
		# lawan menyerbu dari depan: sesekali jurus tombol JURUS yang sama seperti pemain manusia,
		# makin jago makin berani; jeda dan napasnya sama, jadi tidak bisa di-spam komputer juga
		if d < 2.1 and -n.dot(p.facing) > 0.45 and p.jurus_cool <= 0.0 and p.stamina > 0.35 and m.state == "play" and o.velocity.dot(n) > 1.2:
			var mutu_j: float = m.mutu(p, "gocek")
			var kiri_j := Vector3(n.z, 0, -n.x)
			var sisi_j: Vector3 = kiri_j if m._lega(p, kiri_j) > m._lega(p, -kiri_j) else -kiri_j
			if d < 1.5 and m.rng.randf() < lerpf(0.02, 0.5, mutu_j) * dt:
				m.jurus_congkel(p, sisi_j)
			elif m.rng.randf() < lerpf(0.02, 0.7, mutu_j) * dt:
				var arah_j: Vector3 = (p.facing + sisi_j * 0.7).normalized()
				# hanya menyodok bila ruang di belakang lawan benar-benar lega
				if m.openness(pos + arah_j * 4.2, p.team) > 2.2 and absf(pos.z + arah_j.z * 4.2) < m.HZ - 1.0:
					if m.jurus_sodok(p, arah_j):
						p.move_dir = arah_j
						p.sprinting = true
						p.arah_ai = arah_j
						return
		# lawan menyerbu dari depan: gocek
		if d < 2.1 and -n.dot(p.facing) > 0.45 and p.gocek_cool <= 0.0 and p.stamina > 0.3 and m.state == "play":
			if m.rng.randf() < lerpf(0.3, 3.0, m.mutu(p, "gocek")) * dt and o.velocity.dot(n) > 1.2:
				var kiri := Vector3(n.z, 0, -n.x)
				var ke: Vector3 = kiri if m._lega(p, kiri) > m._lega(p, -kiri) else -kiri
				# makin jago makin berani bergaya
				var gaya := ""
				if m.rng.randf() < 0.45 * m.mutu(p, "gocek"):
					gaya = ["putar", "elastico", "pelangi", "chop", "hocus", "feint", "fenomeno", "palsu_tembak", "gulir", "panna"][m.rng.randi_range(0, 9)]
				m.gocek(p, ke if m.rng.randf() < 0.65 else Vector3.ZERO, gaya)
		# lawan persis di depan: lewati dari samping yang lebih lega
		if -n.dot(dir.normalized()) > 0.4:
			var samping := Vector3(-n.z, 0, n.x)
			if samping.dot(dir) < 0.0 or (absf(samping.dot(dir)) < 0.3 and pos.z * samping.z > 0.0):
				samping = -samping
			dir += samping * (3.4 - d) * 0.5
	# jangan terjebak di pojok dan garis samping
	if absf(pos.z) > 7.8:
		dir.z -= signf(pos.z) * 0.9
	if d_gol < 7.0 and absf(pos.x) > 16.5:
		dir += Vector3(-s * 1.2, 0, 0)
	p.arah_ai = p.arah_ai.lerp(dir.normalized(), 1.0 - exp(-dt * 6.0))
	p.move_dir = p.arah_ai.normalized()

# ------------------------------------------------------------------ bola mati dan kiper
func bola_mati(p) -> void:
	var pos: Vector3 = p.global_position
	var s: float = m.attack_sign(p.team)
	var d: float = m.flat_dist(pos, Vector3(m.HX * s, 0, 0))
	if m.state == "kickoff":
		m.do_pass(p, Vector3(-s, 0, m.rng.randf_range(-1.0, 1.0)).normalized(), "biasa")
		return
	if m._jenis_mati in ["penalti", "sepuluh"]:
		m.shoot(p, m.rng.randf_range(0.5, 0.85), m.rng.randf_range(0.6, 1.25) * (1.0 if m.rng.randf() < 0.5 else -1.0), true)
		return
	var tuju = m.tujuan_susunan()
	if m._jenis_mati == "bebas" and d < 13.0 and (tuju == null or m.rng.randf() < 0.35):
		var n := peluang(m.ball.global_position, p.team)
		if n.x > 0.16:
			tembak_ke(p, n.y, d)
			return
	var best = null
	var bs := -9.0
	for k in m.team_players[p.team]:
		if k == p or k.role == 0:
			continue
		var n: float = _nilai_oper(p, k, k.global_position) + m.rng.randf() * 0.08 + (0.22 if k == tuju else 0.0) + _diminta(k) * 0.4
		if n > bs:
			bs = n
			best = k
	if bs < 0.06 and m.state_t < 2.6:
		return      # tunggu kawan bergerak dulu
	m.do_pass(p, Vector3(s, 0, -signf(pos.z) * 0.5).normalized() if best == null else (best.global_position - pos).normalized(), "biasa", best)

## Kawan yang paling aman untuk dioper kiper, atau null kalau semua jalurnya tertutup.
func sasaran_kiper(gk, aman := 0.0):
	var best = null
	var bs := -9.0
	for k in m.team_players[gk.team]:
		if k.role == 0:
			continue
		var kp: Vector3 = k.global_position
		var jalur: float = m.lane_free(gk.global_position, kp, gk.team)
		if jalur < aman or m.openness(kp, gk.team) < aman * 1.3:
			continue
		var n: float = minf(m.openness(kp, gk.team), 5.0) + minf(jalur, 3.0) - absf(m.flat_dist(gk.global_position, kp) - 9.0) * 0.15 + _diminta(k) * 3.0
		if n > bs:
			bs = n
			best = k
	return best

## 1 kalau k pemain karier yang sedang minta bola.
func _diminta(k) -> float:
	return 1.0 if m.satu != null and k == m.satu.aku and m.satu.diminta() else 0.0
