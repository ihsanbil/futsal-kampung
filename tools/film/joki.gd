extends RefCounted
## Memainkan laga lewat tombol yang sama seperti orang: mendorong stik, lari, mengocek, dan menembak.
## Dipakai perekam trailer supaya laganya sungguhan dimainkan, bukan pose yang diatur.
var m
var gocekan := ["stepover", "elastico", "putar", "panna"]
var sentuh := false              # jempol di layar: stik dan tombolnya tampak ditekan
var jarak_tembak := 8.5
var catatan := []                # [bingkai, apa]
var _i := 0
var _g := 0
var _tembak := -1
var _lepas := {}
var _arah := Vector3.ZERO
var _jeda := 0
var _sisi := 1.0
var _pegang := 0

func _init(laga) -> void:
	m = laga

func tekan(n: String, lama := 6) -> void:
	if n == "gocek":
		m.hud._mulai_gocek(40, m.hud.btn_center("gocek"))
	else:
		m.hud._press(n, 41 + ["tendang", "oper", "terobos", "lari"].find(n))
	_lepas[n] = _i + lama
	catatan.append([_i, n])

func _angkat() -> void:
	for n in _lepas.keys():
		if _i >= _lepas[n]:
			if n == "gocek":
				m.hud._lepas_gocek(40)
			else:
				m.hud._release_idx(41 + ["tendang", "oper", "terobos", "lari"].find(n))
			_lepas.erase(n)

func _stik(v: Vector3) -> void:
	_arah = _arah.lerp(v, 0.22)
	var j: Vector2 = m._ke_layar(_arah)
	m.hud.joy = j.limit_length(1.0)
	if sentuh:
		m.hud._joy_center = m.hud.joy_home()
		m.hud.joy_active = _arah.length() > 0.1

func langkah() -> void:
	_i += 1
	_angkat()
	if m.human == null:
		return
	if m.state in ["kickoff", "setpiece"] and m.setpiece_taker == m.human:
		_stik(Vector3(0.3, 0, 0.9))
		if _i - _jeda > 45:
			_jeda = _i
			tekan("oper")
		return
	if m.state != "play":
		_stik(Vector3.ZERO)
		return
	var p = m.human
	var s: float = m.attack_sign(p.team)
	var pos: Vector3 = p.global_position
	if m.ball.holder != p:
		_pegang = 0
		_tembak = -1
		if m.has_possession(p.team) or m.pass_target != null and m.pass_target.team == p.team:
			_stik(Vector3.ZERO)
		else:
			var ke: Vector3 = m.ball.global_position + m.ball.linear_velocity * 0.25 - pos
			ke.y = 0
			_stik(ke.normalized())
			if m.ball.holder != null and ke.length() < 1.7 and _i - _jeda > 40:
				_jeda = _i
				tekan("tendang")
			elif ke.length() > 3.0 and not _lepas.has("lari"):
				tekan("lari", 20)
		return
	_pegang += 1
	var gawang := Vector3(20.0 * s, 0, 0)
	var jauh := gawang.distance_to(Vector3(pos.x, 0, pos.z))
	if _tembak >= 0:
		_stik(Vector3(s, 0, _sisi * 0.62).normalized())
		if _i >= _tembak:
			_tembak = -1
		return
	# lawan terdekat di depan
	var ancam = null
	var dekat := 99.0
	var tolak := Vector3.ZERO
	for o in m.team_players[1 - p.team]:
		if o.role == 0 or o.stun > 0.0:
			continue
		var d: Vector3 = o.global_position - pos
		d.y = 0
		if d.x * s > -0.6:
			tolak -= d.normalized() * clampf(4.2 - d.length(), 0.0, 4.2) * 0.34
		if d.x * s > -0.3 and d.length() < dekat:
			dekat = d.length()
			ancam = o
	if jauh < jarak_tembak and absf(pos.z) < 6.0 and _pegang > 12 and p.gocek_t <= 0.0:
		var kp = m.gk_of(1 - p.team)
		_sisi = -1.0 if kp != null and kp.global_position.z > 0.0 else 1.0
		tekan("tendang", 24)
		_tembak = _i + 26
		return
	var tuju := Vector3(15.5 * s, 0, clampf(pos.z * 0.35, -3.0, 3.0)) - pos
	tuju.y = 0
	tuju = tuju.normalized() + tolak
	if absf(pos.z) > 7.5:
		tuju.z -= signf(pos.z) * 0.8
	_stik(tuju.limit_length(1.0))
	if ancam != null and dekat < 2.5 and _i - _jeda > 34 and p.gocek_t <= 0.0:
		_jeda = _i
		m.teams[p.team]["gocekan"] = {"depan": gocekan[_g % gocekan.size()], "samping": gocekan[_g % gocekan.size()], "belakang": gocekan[_g % gocekan.size()], "dua": gocekan[(_g + 1) % gocekan.size()], "tiga": gocekan[(_g + 2) % gocekan.size()]}
		_g += 1
		tekan("gocek", 5)
	elif dekat > 2.8 and not _lepas.has("lari") and jauh > jarak_tembak:
		tekan("lari", 14)
