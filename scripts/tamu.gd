extends RefCounted
## Keadaan laga dalam sekitar 200 bait. Tuan rumah membungkusnya tiap langkah fisika; tablet tamu menampilkannya
## sedikit terlambat (JEDA) supaya dua potret selalu tersedia untuk dihaluskan, juga saat WiFi tersendat.

const STATUS := ["kickoff", "play", "setpiece", "ambil", "goal", "half", "end", "adu_jeda", "adu_siap", "adu_tendang", "adu_hasil", "siap_penalti", "tendangan", "reset", "ulang", "kartu"]
const MATI := ["", "gawang", "sudut", "samping", "bebas", "penalti", "sepuluh"]
const JEDA := 0.06

var m                       # match.gd
var _antre := []            # potret yang belum lewat, urut waktu
var _kabar := []            # [waktu, jenis, isi]
var waktu := -1.0
var _lalu := {}             # posisi terakhir tiap pemain, untuk kecepatan dan condong badan

func _init(laga) -> void:
	m = laga

static func _s(b: StreamPeerBuffer, v: float, skala: float) -> void:
	b.put_16(clampi(roundi(v * skala), -32767, 32767))

func _no(p) -> int:
	return m.semua.find(p) if p != null else -1

# ------------------------------------------------------------------ tuan rumah
func bungkus() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	var ball = m.ball
	b.put_float(m._t)
	b.put_u8(maxi(0, STATUS.find(m.state)))
	b.put_float(m.state_t)
	b.put_float(m.clock)
	b.put_u8(m.half)
	for t in 2:
		b.put_u8(m.score[t])
		b.put_u8(m.langgar[t])
		b.put_u8(int(m.semangat[t] * 255.0))
	b.put_u8(int(m.geledek_pakai[0]) | int(m.geledek_pakai[1]) << 1 | int(m._geledek_t > 0.0) << 2 | int(ball.in_hands) << 3 | int(m.penalti_t > 0.0) << 4 | int(m.kiper.power[0]) << 5 | int(m.kiper.power[1]) << 6)
	for t in 2:
		b.put_u8(clampi(ceili(m.kiper._power_cd[t] * 10.0), 0, 255))
	for p in [m.orang2, m.setpiece_taker, m.celebrate_p, ball.holder]:
		b.put_8(_no(p))
	b.put_8(ball.last_team)
	b.put_float(m.charge2)
	b.put_u8(maxi(0, MATI.find(m._jenis_mati)))
	_s(b, m._tujuan_mati.x, 1000.0)
	_s(b, m._tujuan_mati.z, 1000.0)
	b.put_u8(int(clampf(Engine.time_scale, 0.0, 1.0) * 255.0))
	var bp: Vector3 = ball.global_position
	var bv: Vector3 = ball.linear_velocity
	for v in [bp.x, bp.y, bp.z]:
		_s(b, v, 1000.0)
	for v in [bv.x, bv.y, bv.z]:
		_s(b, v, 200.0)
	for t in 2:
		b.put_u8(mini(m.kartu.sisa(t), 255) if m.kartu != null else 0)
	b.put_u8(m.semua.size())
	for p in m.semua:
		_s(b, p.global_position.x, 1000.0)
		_s(b, p.global_position.z, 1000.0)
		_s(b, p.velocity.x, 1000.0)
		_s(b, p.velocity.z, 1000.0)
		_s(b, wrapf(p.rotation.y, -PI, PI), 10000.0)
		b.put_u8(int(p.stamina * 255.0))
		b.put_u8(int(clampf(p.tegang, 0.0, 1.0) * 255.0))
		b.put_u16(int(p.siap) | int(p.slide_t > 0.0) << 1 | int(p.dive_t > 0.0) << 2 | int(p.stun > 0.3) << 3 | int(p.rebut_t > 0.0) << 4 | int(p.kebal_t > 0.0) << 5
			| int(p.gocek_cool > 0.0) << 6 | int(p.lapis_lengan == "pegang") << 7 | int(p.lapis_lengan == "pesawat") << 8 | int(p.sprinting) << 9 | int(p.stun > 0.0) << 10 | int(p.lintas in ["angkat", "juggling"]) << 11 | int(p.rantai_t > 0.0) << 12 | (p.rantai & 3) << 13)
		b.put_u8(int(p.keluar) | int(p.visible) << 1)
	if not m.kursi.is_empty():      # 2 lawan 2: siapa memegang siapa, dan tenaga tembakannya
		var orang: Array = m.pengendali()
		for i in 4:
			b.put_8(_no(orang[i]))
			b.put_u8(roundi(clampf(m.tenaga_kursi(i), 0.0, 1.0) * 254.0) + 1 if m.tenaga_kursi(i) >= 0.0 else 0)
	return b.data_array

# ------------------------------------------------------------------ tamu
func terima(isi: PackedByteArray) -> void:
	if isi.size() < 60:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = isi
	var k := {"t": b.get_float(), "state": STATUS[mini(b.get_u8(), STATUS.size() - 1)], "state_t": b.get_float(), "clock": b.get_float(), "half": b.get_u8(),
		"score": [0, 0], "langgar": [0, 0], "semangat": [0.0, 0.0]}
	for t in 2:
		k["score"][t] = b.get_u8()
		k["langgar"][t] = b.get_u8()
		k["semangat"][t] = b.get_u8() / 255.0
	k["tanda"] = b.get_u8()
	k["power_cd"] = [b.get_u8() / 10.0, b.get_u8() / 10.0]
	k["siapa"] = [b.get_8(), b.get_8(), b.get_8(), b.get_8()]
	k["last_team"] = b.get_8()
	k["charge"] = b.get_float()
	k["mati"] = MATI[mini(b.get_u8(), MATI.size() - 1)]
	k["tujuan"] = Vector3(b.get_16() / 1000.0, 0, b.get_16() / 1000.0)
	k["laju_waktu"] = b.get_u8() / 255.0
	k["bola"] = Vector3(b.get_16(), b.get_16(), b.get_16()) / 1000.0
	k["bola_v"] = Vector3(b.get_16(), b.get_16(), b.get_16()) / 200.0
	k["sisa"] = [b.get_u8(), b.get_u8()]
	var n := b.get_u8()
	if n != m.semua.size() or b.get_available_bytes() < n * 15:
		return
	var orang := []
	for i in n:
		orang.append([Vector3(b.get_16() / 1000.0, 0, b.get_16() / 1000.0), Vector3(b.get_16() / 1000.0, 0, b.get_16() / 1000.0), b.get_16() / 10000.0, b.get_u8() / 255.0, b.get_u8() / 255.0, b.get_u16(), b.get_u8()])
	k["orang"] = orang
	if b.get_available_bytes() >= 8:
		k["kursi"] = []
		for i in 4:
			k["kursi"].append([b.get_8(), b.get_u8()])
	if not _antre.is_empty() and k["t"] <= _antre[-1]["t"]:
		return
	_antre.append(k)
	if _antre.size() > 90:
		_antre.pop_front()

func terima_kabar(t: float, jenis: String, isi: Array) -> void:
	_kabar.append([t, jenis, isi])

func langkah(dt: float) -> void:
	if _antre.is_empty():
		return
	var tuju: float = _antre[-1]["t"] - JEDA
	if waktu < 0.0 or absf(tuju - waktu) > 0.4:
		waktu = tuju
	else:
		waktu += dt + (tuju - waktu) * 0.06
	while _antre.size() > 2 and _antre[1]["t"] <= waktu:
		_antre.pop_front()
	var a: Dictionary = _antre[0]
	var c: Dictionary = _antre[1] if _antre.size() > 1 else a
	var u := clampf((waktu - a["t"]) / maxf(0.001, c["t"] - a["t"]), 0.0, 1.0)
	_umum(a)
	while not _kabar.is_empty() and _kabar[0][0] <= waktu + 0.001:
		var k: Array = _kabar.pop_front()
		m.kabar_tamu(k[1], k[2])
	if m.ulangan != null and (m.state == "ulang" or m.ulangan.dipinjam):      # layar sedang memutar rekamannya sendiri
		return
	for i in m.semua.size():
		_pemain(m.semua[i], a["orang"][i], c["orang"][i], u, dt)
	var bp: Vector3 = (a["bola"] as Vector3).lerp(c["bola"], u)
	var ball = m.ball
	var loncat: bool = ball.global_position.distance_to(bp) > 2.5
	ball.laju = a["bola_v"]
	ball.global_position = bp
	if loncat:
		ball.reset_physics_interpolation()
	var bv: Vector3 = a["bola_v"]
	var poros := Vector3(bv.z, 0, -bv.x)
	if poros.length() > 0.05:
		ball.global_basis = Basis(poros.normalized(), poros.length() / ball.R * dt) * ball.global_basis.orthonormalized()

func _umum(a: Dictionary) -> void:
	for n in ["state", "state_t", "clock", "half", "charge", "langgar", "semangat"]:
		m.set(n, a[n])
	if m.score != a["score"]:
		m.score = (a["score"] as Array).duplicate()
	if m.kartu != null:
		m.kartu.sisa_tamu = a["sisa"]
	var f: int = a["tanda"]
	m.geledek_pakai = [f & 1 != 0, f & 2 != 0]
	m._geledek_t = 0.1 if f & 4 != 0 else 0.0
	m.penalti_t = 0.1 if f & 16 != 0 else 0.0
	m.kiper.power = [f & 32 != 0, f & 64 != 0]
	m.kiper._power_cd = a.get("power_cd", [0.0, 0.0])
	var s := []
	for i in a["siapa"]:
		s.append(m.semua[i] if i >= 0 and i < m.semua.size() else null)
	if a.has("kursi") and not m.kursi.is_empty():
		for i in 4:
			var no: int = a["kursi"][i][0]
			m.orang_kursi[i] = m.semua[no] if no >= 0 and no < m.semua.size() else null
		s[0] = m.orang_kursi[m.kursiku]
		m.charge = (int(a["kursi"][m.kursiku][1]) - 1) / 254.0 if int(a["kursi"][m.kursiku][1]) > 0 else -1.0
	m.human = s[0]
	m.setpiece_taker = s[1]
	m.celebrate_p = s[2]
	m.ball.holder = s[3]
	m.ball.in_hands = f & 8 != 0
	m.ball.last_team = a["last_team"]
	m._jenis_mati = a["mati"]
	m._tujuan_mati = a["tujuan"]
	Engine.time_scale = clampf(a["laju_waktu"], 0.1, 1.0)

func _pemain(p, a: Array, c: Array, u: float, dt: float) -> void:
	var pos: Vector3 = (a[0] as Vector3).lerp(c[0], u)
	if (a[0] as Vector3).distance_to(c[0]) > 1.2:
		pos = c[0]
	var f: int = a[5]
	var g: int = a[6]
	p.visible = g & 2 != 0
	if p.keluar != (g & 1 != 0):
		p.keluar = g & 1 != 0
		m.susun_tim()
	p.siap = f & 1 != 0
	p.slide_t = 0.1 if f & 2 != 0 else 0.0
	p.dive_t = 0.1 if f & 4 != 0 else 0.0
	p.stun = 0.5 if f & 8 != 0 else (0.1 if f & 1024 != 0 else 0.0)
	p.rebut_t = 0.1 if f & 16 != 0 else 0.0
	p.kebal_t = 0.1 if f & 32 != 0 else 0.0
	p.gocek_cool = 0.1 if f & 64 != 0 else 0.0
	p.lintas = "juggling" if f & 2048 != 0 else ""
	p.rantai_t = 0.1 if f & 4096 != 0 else 0.0
	p.rantai = f >> 13 & 3
	p.lapis_lengan = "pegang" if f & 128 != 0 else ("pesawat" if f & 256 != 0 else "")
	p.sprinting = f & 512 != 0
	p.stamina = a[3]
	p.tegang = a[4]
	p.ikut(pos, (a[1] as Vector3).lerp(c[1], u), lerp_angle(a[2], c[2], u), dt)
