extends RefCounted
## Kartu wasit menurut aturan futsal: siapa yang dihukum, siapa yang keluar, dan kapan timnya boleh lengkap lagi.
##   Kuning: menyapu dari belakang dengan keras, menghentikan serangan berbahaya, melanggar berulang kali.
##   Merah: menggagalkan peluang gol yang sudah jelas, atau kuning kedua. Di kotak penalti cukup kuning, karena sudah penalti.
##   Yang kena merah tidak boleh main lagi. Timnya bermain dengan empat orang selama dua menit atau sampai kebobolan
##   selagi kalah jumlah; sesudah itu cadangan boleh masuk.

const LAMA := 120.0            # detik waktu laga; babak yang pendek: paling lama separuh babak
const ULANG := 3               # pelanggaran ke sekian oleh orang yang sama berbuah kartu
const SOROT := 1.4             # detik sesudah pelanggaran, kamera pindah ke wasit
const KERAS := 4.5             # beda laju badan (meter per detik)
const PALING_SEDIKIT := 3      # orang satu tim, dengan kipernya

var m                          # match.gd
var kuning := {}               # "tim/urutan di skuad" -> true
var merah := {}
var keluar := []               # {"p": badan yang keluar, "sisa": detik}
var kini := {}                 # kartu yang sedang diperlihatkan: {"p", "jenis", "alasan", "arah", "sisi"}
var sisa_tamu := [0, 0]        # HP tamu: hitungan dari tuan rumah
var _langgar := {}

func _init(laga) -> void:
	m = laga

func _k(t: int, i: int) -> String:
	return "%d/%d" % [t, i]

func punya_kuning(p) -> bool:
	return kuning.has(_k(p.team, p.no_skuad))

## Orang di urutan ke-i daftar tim t sudah kena kartu merah.
func kena_merah(t: int, i: int) -> bool:
	return not merah.is_empty() and i < m.skuad[t].size() and merah.has(_k(t, m.skuad[t].find(m.teams[t]["pemain"][i])))

func kena_kuning(t: int, i: int) -> bool:
	return not kuning.is_empty() and i < m.skuad[t].size() and kuning.has(_k(t, m.skuad[t].find(m.teams[t]["pemain"][i])))

## Detik tersisa sampai tim t boleh menambah orang; 0 kalau lengkap.
func sisa(t: int) -> int:
	if m.jar == "tamu":
		return sisa_tamu[t]
	var n := 0
	for k in keluar:
		if k["p"].team == t and k["sisa"] < 9000.0:
			n = ceili(k["sisa"]) if n == 0 else mini(n, ceili(k["sisa"]))
	return n

## Lama adegan kartu; kuning kedua memperlihatkan kuning lalu merah.
func lama() -> float:
	return SOROT + (4.6 if kini.get("jenis", "") == "kedua" else 3.1)

# ------------------------------------------------------------------ keputusan
## Lawan (selain kiper dan pelanggarnya) yang masih berdiri di antara pembawa bola dan gawang.
func _penghalang(p, c) -> int:
	var s: float = m.attack_sign(c.team)
	var a: Vector3 = c.global_position
	var n := 0
	for o in m.team_players[p.team]:
		if o == p or o.role == 0:
			continue
		var b: Vector3 = o.global_position
		var u := clampf((b.x - a.x) * s / maxf(1.0, m.HX - a.x * s), 0.0, 1.0)
		if (b.x - a.x) * s > -0.6 and absf(b.z - lerpf(a.z, 0.0, u)) < 4.0:
			n += 1
	return n

## p melanggar c. Hasilnya "", "kuning", "kedua", atau "merah", dan sebabnya.
func putuskan(p, c, penalti: bool) -> Array:
	var k := _k(p.team, p.no_skuad)
	_langgar[k] = int(_langgar.get(k, 0)) + 1
	var cadangan: int = m.saran_ganti(p.team, p.role)
	var s: float = m.attack_sign(c.team)
	var maju: bool = c.facing.x * s > 0.2 or c.velocity.x * s > 1.0
	var halang := _penghalang(p, c)
	var jarak: float = m.flat_dist(c.global_position, Vector3(m.HX * s, 0, 0))
	var jenis := ""
	var alasan := ""
	if maju and halang == 0 and jarak < 14.0:
		jenis = "kuning" if penalti else "merah"
		alasan = "Menggagalkan peluang gol"
	elif m.dari_belakang(p, c) and (p.velocity - c.velocity).length() > KERAS:
		jenis = "kuning"
		alasan = "Menyapu dari belakang"
	elif maju and halang <= 1 and jarak < 17.0 and not penalti:
		jenis = "kuning"
		alasan = "Menghentikan serangan"
	elif _langgar[k] >= ULANG:
		jenis = "kuning"
		alasan = "Pelanggaran berulang"
	if jenis == "kuning" and kuning.has(k):
		jenis = "kedua"
		alasan = "Kartu kuning kedua"
	if jenis in ["kedua", "merah"] and cadangan < 0 and (p.role == 0 or m.team_players[p.team].size() <= PALING_SEDIKIT):
		jenis = "" if kuning.has(k) else "kuning"      # tidak ada kiper cadangan, atau timnya tidak bisa lagi bertanding
	if jenis == "kuning":
		_langgar[k] = 0
	return [jenis, alasan]

func catat(p, jenis: String) -> void:
	var k := _k(p.team, p.no_skuad)
	if jenis != "merah":
		kuning[k] = true
	if jenis != "kuning":
		merah[k] = true

func beri(p, jenis: String, alasan: String) -> void:
	catat(p, jenis)
	for n in (["kuning", "merah"] if jenis == "kedua" else [jenis]):
		m.catat_laga(n, p.team)
		m.rapor.catat(p, n)
	kini = {"p": p, "jenis": jenis, "alasan": alasan}
	Mabar.kabar("kartu", [m.semua.find(p), jenis, alasan])
	m._amati("kartu", p.team, p, jenis)

# ------------------------------------------------------------------ adegan kartu
## Dari mana wasit berdiri dan dari sisi mana kamera melihat, supaya tidak terhalang orang lain dan tidak menembus papan.
func pilih_sudut(p) -> Array:
	var a: Vector3 = p.global_position
	var baik := [Vector3(0, 0, -1), 1.0]
	var skor := -99.0
	for i in 12:
		var arah := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
		var w := a + arah * JARAK
		if absf(w.x) > 19.0 or absf(w.z) > 9.6:
			continue
		for sisi in [1.0, -1.0]:
			var kam: Vector3 = letak_kamera(a, arah, sisi)[0]
			var n := 0.0
			if absf(kam.x) > 18.6 or absf(kam.z) > 10.4:
				n -= 4.0
			n += (kam.z - a.z) * 0.12       # menghadap tribun yang ramai
			for o in m.players:
				if o == p:
					continue
				var q: Vector2 = Vector2(o.global_position.x, o.global_position.z)
				for uj in [a, w]:
					var d := Geometry2D.get_closest_point_to_segment(q, Vector2(kam.x, kam.z), Vector2(uj.x, uj.z)).distance_to(q)
					n -= 2.0 * (1.0 - smoothstep(0.45, 0.9, d))
			if n > skor:
				skor = n
				baik = [arah, sisi]
	return baik

const JARAK := 1.35            # wasit dan yang dihukum
const RUANG := 4.2
static func letak_kamera(a: Vector3, arah: Vector3, sisi: float, t := 0.0) -> Array:
	var tengah := a + arah * JARAK * 0.5
	var samping := Vector3(-arah.z, 0, arah.x) * sisi
	var jauh := 3.5 - 0.12 * clampf(t, 0.0, 4.0)
	# sedikit dari belakang pemain, supaya wajah wasit dan kartunya terlihat
	return [tengah + (samping - arah * 0.55).normalized() * jauh + Vector3(0, 1.62, 0), tengah + arah * 0.12 + Vector3(0, 1.68, 0), 39.0]

func adegan() -> void:
	var p = kini["p"]
	var t: float = m.state_t
	if t > SOROT and not kini.has("arah"):
		var s := pilih_sudut(p)
		sorot(s[0], s[1])
		Mabar.kabar("sudut", s)
	if t > 0.55 and m.flat_dist(m.ball.global_position, m._tujuan_mati) > 0.1:
		m.ball.place(m._tujuan_mati)
	for o in m.players:
		if o == p:
			continue
		if t < 0.5 or o.stun > 0.0 or kini.has("arah"):
			o.move_dir = Vector3.ZERO
			o.sprinting = false
			if kini.has("arah"):
				o.face_toward(p.global_position)
		elif o.role != 0:
			m.go_to(o, _beri_ruang(m._tujuan_mati - m._arah_mati() * 0.5 if o == m.setpiece_taker else m.tempat_mati(o), p.global_position), 0.8)
	p.move_dir = Vector3.ZERO
	p.sprinting = false
	if kini.has("arah"):
		p.face_toward(p.global_position + kini["arah"] * 3.0)
	if t > lama():
		selesai()

## Yang lain menunggu di luar lingkaran wasit dan pemain yang dihukum, dan tidak di depan kamera.
func _beri_ruang(tuju: Vector3, a: Vector3) -> Vector3:
	var arah: Vector3 = kini.get("arah", Vector3.ZERO)
	var pusat: Vector3 = a + arah * JARAK * 0.5
	var ke := tuju - pusat
	ke.y = 0.0
	if ke.length() < RUANG:
		ke = (ke.normalized() if ke.length() > 0.2 else Vector3(0, 0, -1)) * RUANG
	if arah != Vector3.ZERO:
		var kam: Vector3 = letak_kamera(a, arah, kini["sisi"])[0] - pusat
		kam.y = 0.0
		var maju := ke.dot(kam.normalized())
		if maju > -0.5 and (ke - kam.normalized() * maju).length() < maju * 0.6 + 1.8:
			ke -= kam.normalized() * (2.0 * maxf(maju, 0.0) + 1.0)      # pindah ke seberang, jadi latar belakang
	tuju = pusat + ke
	return Vector3(clampf(tuju.x, -19.0, 19.0), 0, clampf(tuju.z, -9.4, 9.4))

## Kamera dan wasit pindah ke pemain yang dihukum. Di HP tamu dipanggil oleh kabar tuan rumah.
func sorot(arah: Vector3, sisi: float) -> void:
	if kini.is_empty():
		return
	var p = kini["p"]
	kini["arah"] = arah
	kini["sisi"] = sisi
	kini["mulai"] = m._t
	if m.jar != "tamu":
		p.taruh(p.global_position, arah)
		# kamera berpindah pada saat yang sama, jadi perpindahan mereka tidak terlihat
		for o in m.players:
			if o != p and o.role != 0:
				var ke := _beri_ruang(o.global_position, p.global_position)
				if m.flat_dist(ke, o.global_position) > 0.3:
					o.taruh(ke, (p.global_position - ke).normalized())
	m.wasit.tunjukkan(p, kini["jenis"], arah)
	m._seru("cemooh" if p.team == m.timku and not m.berdua else "tepuk", 0.7)
	m._update_camera(100.0)

func selesai() -> void:
	var p = kini.get("p")
	var usir: bool = kini.get("jenis", "") in ["kedua", "merah"]
	bubar()
	if usir:
		_usir(p)
	m.state = "ambil"
	m.state_t = 0.0

## Adegan selesai: kamera dan wasit kembali ke tempatnya.
func bubar() -> void:
	var tadi := kini.has("arah")
	if kini.has("p"):
		kini["p"].tatap = null
	kini = {}
	if tadi:
		m.wasit.kembali()
		m._update_camera(100.0)

# ------------------------------------------------------------------ HP tamu
## Kabar dari tuan rumah diperiksa dulu bentuknya.
func kabar_tamu(jenis: String, isi: Array) -> void:
	if jenis == "kartu":
		if isi.size() != 3 or not isi[0] is int or isi[0] < 0 or isi[0] >= m.semua.size() or not isi[1] in ["kuning", "kedua", "merah"] or not isi[2] is String:
			return
		var p = m.semua[isi[0]]
		catat(p, isi[1])
		kini = {"p": p, "jenis": isi[1], "alasan": (isi[2] as String).left(40)}
	elif isi.size() == 2 and isi[0] is Vector3 and isi[1] is float and isi[0].is_finite():
		var arah := Vector3(isi[0].x, 0, isi[0].z)
		if arah.length() > 0.1:
			sorot(arah.normalized(), 1.0 if isi[1] > 0.0 else -1.0)

func langkah_tamu() -> void:
	if m.state == "kartu":
		kini["tampil"] = true
	elif kini.has("tampil"):
		bubar()

# ------------------------------------------------------------------ keluar dan masuk
func _usir(p) -> void:
	var t: int = p.team
	if m.satu != null and p == m.satu.aku:
		m.satu.diusir()
	if p.role == 0:
		# kiper dikeluarkan: kiper cadangan masuk, dan satu pemain lapangan yang mengalah
		m.tukar_urutan(t, 0, m.saran_ganti(t, 0))
		m.pasang_susunan(t)
		if m.team_players[t].size() <= PALING_SEDIKIT:
			return
		p = m.role_atau(t, 4)
		if m.satu != null and p == m.satu.aku:      # pemain karier tidak ikut ditarik
			p = m.role_atau(t, 3 if p.role != 3 else 2)
	elif m.team_players[t].size() <= PALING_SEDIKIT:
		m.tukar_urutan(t, p.role, m.saran_ganti(t, p.role))
		m.pasang_susunan(t)
		return
	p.keluar = true
	p.collision_layer = 0
	p.collision_mask = 0
	p.lapis_lengan = ""
	p.move_dir = Vector3.ZERO
	p.sprinting = false
	m.susun_tim()
	m.lepas_kendali(p)
	keluar.append({"p": p, "sisa": minf(LAMA, m.half_time * 0.5), "z": signf(p.global_position.z) if absf(p.global_position.z) > 3.0 else -1.0})

## Yang dikeluarkan berjalan ke pinggir, lalu hilang begitu tidak terlihat kamera.
func jalan_keluar() -> void:
	for k in keluar:
		var p = k["p"]
		if not p.visible:
			continue
		p.sprinting = false
		if absf(p.global_position.z) < m.HZ + 0.9:
			p.move_dir = Vector3(0, 0, k["z"]) * 0.42
		else:
			# menyusuri pinggir lapangan, menjauhi kejadian
			if not k.has("x"):
				k["x"] = 1.0 if p.global_position.x > m.ball.global_position.x else -1.0
			p.move_dir = Vector3(k["x"], 0, 0) * 0.42 if absf(p.global_position.x) < m.HX + 1.0 else Vector3.ZERO
			if not p.tampak:
				p.visible = false

## Waktu hukuman hanya berjalan selagi jam laga berjalan.
func langkah(dt: float) -> void:
	for k in keluar.duplicate():
		k["sisa"] -= dt
		if k["sisa"] <= 0.0:
			_masuk(k)

## Tim t kebobolan: kalau sedang kalah jumlah, satu orang boleh masuk.
func kebobolan(t: int) -> void:
	if m.team_players[t].size() >= m.team_players[1 - t].size():
		return
	for k in keluar:
		if k["p"].team == t and k["sisa"] < 9000.0:
			k["sisa"] = 0.0
			return

## Sebelum kick off: yang waktunya habis masuk, sisanya tidak terlihat lagi.
func kick_off() -> void:
	for k in keluar.duplicate():
		if k["sisa"] <= 0.0:
			_masuk(k)
	for k in keluar:
		k["p"].move_dir = Vector3.ZERO
		k["p"].visible = false

## Adu penalti: semua boleh menendang kecuali yang kena kartu merah.
func semua_masuk() -> void:
	for k in keluar.duplicate():
		_masuk(k)

func _masuk(k: Dictionary) -> void:
	var p = k["p"]
	var t: int = p.team
	if kena_merah(t, p.role):
		var j: int = m.saran_ganti(t, p.role)
		if j < 0:
			k["sisa"] = 9999.0      # tidak punya cadangan lagi
			return
		m.tukar_urutan(t, p.role, j)
	keluar.erase(k)
	p.keluar = false
	p.collision_layer = 2
	p.collision_mask = 2
	p.visible = true
	m.susun_tim()
	m.pasang_susunan(t)
	p.taruh(_pintu(p), Vector3(0, 0, 1))
	m.hud.show_msg("%s LENGKAP LAGI" % String(m.teams[t].get("kode", "")), Color.WHITE, 1.6)

## Masuk dari pinggir seberang, sedekat mungkin dengan daerah pergantian timnya tapi di luar layar.
func _pintu(p) -> Vector3:
	var x0: float = -7.0 * m.attack_sign(p.team)
	var baik := Vector3(x0, 0, -(m.HZ + 0.9))
	var jauh := 99.0
	for i in 17:
		var q := Vector3(-16.0 + i * 2.0, 0, -(m.HZ + 0.9))
		if absf(q.x - x0) < jauh and not m.terlihat(q + Vector3(0, 0.9, 0)):
			jauh = absf(q.x - x0)
			baik = q
	return baik
