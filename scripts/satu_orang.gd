extends RefCounted
## Laga karier pemain: hanya satu orang yang kamu kendalikan. Kawan, kiper, dan pergantian diurus komputer; kamu bisa minta bola.
## Dibuat match.gd bila cfg punya "satu": {peran, mulai (babak), skor, gol, tugas}.

const Legenda = preload("res://scripts/legenda.gd")
const MINTA := 2.4                # detik permintaan bola berlaku
const DIAM := 0.8                 # stik lepas selama ini: badan jalan sendiri ke tempatnya

var m                             # match.gd
var aku = null
var tugas := {}
var usai := false                 # diusir wasit: sisa laga dihitung
var tuju := Vector3.INF           # tempat yang diminta pelatih, untuk lingkaran di lantai
var _minta := {}                  # {"t", "depan"}
var _diam_t := 0.0
var _usir_t := 0.0
var _tugas_lalu := 0
var _lingkar: MeshInstance3D

func _init(laga) -> void:
	m = laga
	tugas = m.cfg["satu"].get("tugas", {})

## Sesudah badan pemain dibuat. Yang masuk di babak kedua melanjutkan skor babak pertama.
func mulai() -> void:
	aku = m.role_of(0, int(m.cfg["satu"]["peran"]))
	m.human = aku
	_lingkar = m._ring(Color(1, 1, 1, 0.5), 0.62)
	_lingkar.visible = false
	var c: Dictionary = m.cfg["satu"]
	if int(c.get("mulai", 1)) == 2:
		m.half = 2
		m.score = (c["skor"] as Array).duplicate()
		for g in c.get("gol", []):
			m.daftar_gol.append([int(g[0]), String(m.teams[int(g[0])]["pemain"][_penggol(g)]["nama"]), int(g[2])])
			m.rapor.catat(m.role_of(int(g[0]), _penggol(g)), "gol")

## Gol babak pertama tidak mungkin milikmu: kamu masih di bangku cadangan.
func _penggol(g: Array) -> int:
	return int(g[1]) if int(g[0]) != 0 or int(g[1]) != aku.role else (4 if aku.role != 4 else 3)

# ------------------------------------------------------------------ minta bola
## Kawan sedang membawa bola dan kamu bisa menerimanya.
func bisa_minta() -> bool:
	return not usai and m.state in ["play", "setpiece", "ambil"] and m.has_possession(aku.team) and m.ball.holder != aku and m.pass_target != aku

func minta(depan: bool) -> bool:
	if not bisa_minta() or aku.stun > 0.0:
		return false
	_minta = {"t": m._t, "depan": depan}
	m.hud.sorot("KE DEPAN!" if depan else "OPER!", aku, Color.WHITE)
	Suara.main("decit", 0.35)
	return true

func diminta() -> bool:
	return not _minta.is_empty() and m._t - float(_minta["t"]) < MINTA

## Dipanggil otak setiap kali kawan yang membawa bola berpikir. true: bolanya sudah dikirim ke kamu.
func layani(p) -> bool:
	if p.team != aku.team or p == aku or not diminta() or aku.stun > 0.0 or aku.keluar:
		return false
	var pos: Vector3 = p.global_position
	var kp: Vector3 = aku.global_position
	var d: float = m.flat_dist(pos, kp)
	if d < 1.8:
		return false
	var jalur: float = m.lane_free(pos, kp, p.team)
	var arah := (kp - pos).normalized()
	if bool(_minta["depan"]):
		var titik := titik_depan()
		if m.lane_free(pos, titik, p.team) > 0.8:
			_minta = {}
			m.do_pass(p, titik - pos, "terobos", aku, titik)
			return true
		if d > 5.0 and m.openness(titik, p.team) > 1.8:
			_minta = {}
			m.do_pass(p, titik - pos, "lambung", aku, titik)
			return true
	if jalur > 0.75:
		_minta = {}
		m.do_pass(p, arah, "biasa", aku)
		return true
	if d > 7.0 and m.openness(kp, p.team) > 1.8:
		_minta = {}
		m.do_pass(p, arah, "lambung", aku)
		return true
	return false

## Ke ruang di depanmu: arah stik, atau arah gawang bila stiknya diam.
func titik_depan() -> Vector3:
	var s: float = m.attack_sign(aku.team)
	var a: Vector3 = m.arah_stik()
	a.y = 0
	a = (a.normalized() * 0.7 + Vector3(s, 0, 0) * 0.5) if a.length() > 0.3 else Vector3(s, 0, 0)
	var q: Vector3 = aku.global_position + a.normalized() * 5.0
	return Vector3(clampf(q.x, -m.HX + 1.5, m.HX - 1.5), 0, clampf(q.z, -m.HZ + 1.0, m.HZ - 1.0))

## Kawan lebih sering mencari pemain yang sudah dipercaya. Pengali untuk nilai operan ke k.
func bobot(k) -> float:
	return 1.0 if k != aku else 1.05 + 0.25 * float(m.cfg["satu"].get("percaya", 40.0)) / 100.0

# ------------------------------------------------------------------ tiap langkah
func langkah(dt: float) -> void:
	aku.lapis_lengan = "minta" if diminta() and m._t - float(_minta["t"]) < 0.9 and m.state == "play" else ("" if aku.lapis_lengan == "minta" else aku.lapis_lengan)
	if not _minta.is_empty() and (not diminta() or m.ball.holder == aku or m.pass_target == aku or m.state == "play" and not m.has_possession(aku.team)):
		_minta = {}
	var n := maju()
	if n > _tugas_lalu and n >= int(tugas.get("sasaran", 99)):
		m.hud.show_msg("TUGAS PELATIH SELESAI", Color("ffd23a"), 1.8)
		Suara.main("naik", 0.6)
	_tugas_lalu = n
	if usai and m.state != "end":
		_usir_t -= dt
		if _usir_t <= 0.0 and m.state != "kartu":
			_hitung_sisa()

## Stik dilepas: badan berjalan sendiri ke tempat yang diminta pelatih. true bila geraknya sudah diatur di sini.
func jalan_sendiri(dir: Vector3, dt: float) -> bool:
	_diam_t = 0.0 if dir.length() > 0.12 or m.ball.holder == aku else _diam_t + dt
	tuju = Vector3.INF
	if m.state != "play" or m.ball.holder == aku or aku.stun > 0.0:
		return false
	tuju = m.otak.tempat(aku)
	if _diam_t < DIAM:
		return false
	m.otak.pemain(aku, false, -1)
	return true

func gambar() -> void:
	var a: bool = tuju != Vector3.INF and m.state == "play" and not usai and m.flat_dist(tuju, aku.global_position) > 2.6
	_lingkar.visible = a
	if a:
		var q := Vector3(tuju.x, 0.05, tuju.z)
		_lingkar.global_position = q if _lingkar.global_position.distance_to(q) > 6.0 else _lingkar.global_position.lerp(q, 0.12)

# ------------------------------------------------------------------ kamera
## Titik yang diikuti kamera: di antara bola dan kamu, sehingga keduanya selalu terlihat.
func fokus(b: Vector3) -> Vector3:
	if m.ball.holder == aku:
		return b
	return b.lerp(m._pos(aku), 0.42)

## Kamera mundur sedikit saat kamu jauh dari bola.
func lebar() -> float:
	return 1.0 + 0.24 * smoothstep(7.0, 19.0, m.flat_dist(m._pos(aku), m.ball.global_position))

# ------------------------------------------------------------------ kartu merah dan hasil
func diusir() -> void:
	usai = true
	_usir_t = 3.0
	_minta = {}
	m.hud.show_msg("LAGAMU SELESAI", Color("ff5a3c"), 2.4)

func _hitung_sisa() -> void:
	var sisa: float = (m.clock + (m.half_time if m.half == 1 else 0.0)) / (m.half_time * 2.0)
	var h := Legenda._undi(m.strength(0) - 0.12, m.strength(1), bool(m.cfg.get("gugur", false)), m.rng, sisa)
	for t in 2:
		m.score[t] += int(h[0][t])
	if bool(m.cfg.get("gugur", false)) and m.score[0] == m.score[1]:
		m.pen = h[1] if h[1] != null else [2, 3]
		m.pen_kicks = [5, 5]
	m._finish()

## Kemajuan tugas pelatih.
func maju() -> int:
	return m.rapor.berapa(aku, String(tugas.get("jenis", "")))

func nilai() -> float:
	return m.rapor.nilai(aku)

func hasil() -> Dictionary:
	var baik = m.semua[m.nilai_akhir[1]] if not (m.nilai_akhir as Array).is_empty() else null
	return {"nilai": nilai(), "gol": m.rapor.berapa(aku, "gol"), "umpan": m.rapor.berapa(aku, "umpan_gol"), "terbaik": int(baik == aku), "tugas": int(not tugas.is_empty() and maju() >= int(tugas["sasaran"])),
		"kuning": m.rapor.berapa(aku, "kuning"), "merah": int(usai), "oper": m.rapor.berapa(aku, "oper"), "rebut": m.rapor.berapa(aku, "rebut"), "kecele": m.rapor.berapa(aku, "kecele")}
