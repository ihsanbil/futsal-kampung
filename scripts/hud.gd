extends Control
## Tampilan pertandingan: skor, waktu, peta mini, stik kiri, lima tombol ikon kanan.
## Semua sentuhan dibaca di sini (bisa banyak jari sekaligus).

signal aksi_tekan(nama: String)
signal aksi_lepas(nama: String, lama: float)
signal jeda_ditekan

const Jenjang = preload("res://scripts/jenjang.gd")
const Ikon = preload("res://scripts/icons.gd")
const Logo = preload("res://scripts/logo.gd")
const UI = preload("res://scripts/ui.gd")
const ROLE_NAMES := ["Kiper", "Fixo", "Ala kiri", "Ala kanan", "Pivo"]

var game = null
var joy := Vector2.ZERO
var joy_active := false
var _joy_touch := -1
var _joy_center := Vector2.ZERO
var _btn_touch := {}      # index sentuhan -> nama tombol
var _btn_start := {}      # nama tombol -> waktu mulai
var _down := {}
var _msg := ""
var _msg_col := Color.WHITE
var _msg_t := 0.0
var _clock := 0.0
var _fps_t := 0.0
var _fps := 0
var _gol := {}
var _sorot := []
var _gol_t := -1.0
var _tirai_t := -1.0
var _tirai_cb := Callable()
var _skor_t := 0.0
var _skor_lama := [0, 0]

const BTN := {
	"tendang": {"col": Color("e3262e"), "icon": "bola", "teks": "TEMBAK", "r": 78.0, "off": Vector2(132, 128)},
	"oper": {"col": Color("1c6fc4"), "icon": "oper", "teks": "OPER", "r": 56.0, "off": Vector2(296, 88)},
	"terobos": {"col": Color("1b9a45"), "icon": "terobos", "teks": "TEROBOS", "r": 56.0, "off": Vector2(272, 226)},
	"lari": {"col": Color("ffc21a"), "icon": "lari", "teks": "LARI", "r": 52.0, "off": Vector2(118, 294)},
	"gocek": {"col": Color("7a3fb8"), "icon": "gocek", "teks": "GOCEK", "r": 52.0, "off": Vector2(238, 352)},
}
const BERTAHAN := {"tendang": ["sepatu", "REBUT"], "oper": ["ganti", "GANTI"], "terobos": ["sapu", "SAPU"], "lari": ["lari", "LARI"]}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func k() -> float:
	return Settings.button_scale * clampf(size.y / 720.0, 0.75, 1.6)

## Tombol gocek hanya ada saat pemain membawa bola.
func ada_gocek() -> bool:
	return game != null and game.mode in ["laga", "oper"] and game.human != null and game.ball.holder == game.human and not game.sedang_penalti()

## Tulisan kecil yang melayang di atas seorang pemain.
func sorot(t: String, p, col: Color) -> void:
	_sorot.append({"t": t, "p": p, "col": col, "u": 0.0})

func btn_center(n: String) -> Vector2:
	var b: Dictionary = BTN[n]
	var off: Vector2 = b["off"]
	return Vector2(size.x, size.y) - off * k()

func btn_radius(n: String) -> float:
	var b: Dictionary = BTN[n]
	return float(b["r"]) * k()

func pause_rect() -> Rect2:
	var s := 58.0 * k()
	return Rect2(Vector2(size.x - 206.0 * k() - s - 16.0, 16), Vector2(s, s))

func joy_home() -> Vector2:
	return Vector2(172.0 * k(), size.y - 168.0 * k())

func is_down(n: String) -> bool:
	return _down.get(n, false)

func held(n: String) -> float:
	if not _down.get(n, false):
		return 0.0
	return _clock - float(_btn_start.get(n, _clock))

func show_msg(t: String, col := Color.WHITE, dur := 2.2) -> void:
	_msg = t
	_msg_col = col
	_msg_t = dur

## Spanduk gol turun dari atas layar.
func gol(tim: Dictionary, nama: String, no: int, geledek: bool, cara := "") -> void:
	_gol = {"tim": tim, "nama": nama, "no": no, "geledek": geledek, "cara": cara}
	_gol_t = 0.0

## Terpal bergaris menutup layar; isi ditata ulang di baliknya, lalu terpal dibuka lagi.
func tirai(cb: Callable) -> void:
	_tirai_cb = cb
	_tirai_t = 0.0

func _process(dt: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	_clock += dt
	for s in _sorot:
		s["u"] += dt
	_sorot = _sorot.filter(func(s) -> bool: return s["u"] < 0.9 and is_instance_valid(s["p"]))
	_msg_t = maxf(0.0, _msg_t - dt)
	_skor_t = maxf(0.0, _skor_t - dt)
	if _gol_t >= 0.0:
		_gol_t += dt / maxf(0.2, Engine.time_scale)
		if _gol_t > 4.3:
			_gol_t = -1.0
	if _tirai_t >= 0.0:
		_tirai_t += dt
		if _tirai_t > 0.42 and _tirai_cb.is_valid():
			var cb := _tirai_cb
			_tirai_cb = Callable()
			cb.call()
		if _tirai_t > 0.95:
			_tirai_t = -1.0
	if game != null and _skor_lama != game.score:
		_skor_lama = game.score.duplicate()
		_skor_t = 0.6
	_fps_t += dt
	if _fps_t > 0.5:
		_fps_t = 0.0
		_fps = Engine.get_frames_per_second()
	queue_redraw()

func _press(n: String, idx: int) -> void:
	_btn_touch[idx] = n
	_down[n] = true
	_btn_start[n] = _clock
	aksi_tekan.emit(n)

func _release_idx(idx: int) -> void:
	if not _btn_touch.has(idx):
		return
	var n: String = _btn_touch[idx]
	_btn_touch.erase(idx)
	var lama := _clock - float(_btn_start.get(n, _clock))
	_down[n] = false
	aksi_lepas.emit(n, lama)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		if e.pressed:
			if pause_rect().grow(10).has_point(e.position):
				jeda_ditekan.emit()
				get_viewport().set_input_as_handled()
				return
			if get_tree().paused:
				return
			for n in BTN:
				if n == "gocek" and not ada_gocek():
					continue
				if e.position.distance_to(btn_center(n)) < btn_radius(n) * 1.25:
					_press(n, e.index)
					return
			if e.position.x < size.x * 0.48 and e.position.y > size.y * 0.3 and _joy_touch == -1:
				_joy_touch = e.index
				_joy_center = e.position
				joy_active = true
				joy = Vector2.ZERO
		else:
			if e.index == _joy_touch:
				_joy_touch = -1
				joy_active = false
				joy = Vector2.ZERO
			_release_idx(e.index)
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == _joy_touch:
			var r := 100.0 * k()
			var off := d.position - _joy_center
			if off.length() > r:
				_joy_center = d.position - off.normalized() * r
				off = d.position - _joy_center
			var raw := off / r
			var m := raw.length()
			# zona mati kecil lalu kurva halus: dorongan kecil untuk jalan, penuh untuk lari
			if m < 0.1:
				joy = Vector2.ZERO
			else:
				var mm := clampf((m - 0.1) / 0.85, 0.0, 1.0)
				joy = raw / m * pow(mm, 1.35)
	elif event is InputEventKey:
		var ke: InputEventKey = event
		if ke.echo:
			return
		var map := {KEY_J: "tendang", KEY_K: "oper", KEY_L: "terobos", KEY_I: "gocek", KEY_SHIFT: "lari"}
		if map.has(ke.physical_keycode):
			var n: String = map[ke.physical_keycode]
			var idx := 1000 + int(ke.physical_keycode)
			if ke.pressed:
				_press(n, idx)
			else:
				_release_idx(idx)
		elif ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			jeda_ditekan.emit()

func _text(t: String, pos: Vector2, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, tepi := true) -> void:
	var f := UI.badan(800)
	if tepi:
		draw_string_outline(f, pos, t, align, w, sz, int(sz * 0.3), Color(UI.TINTA, 0.85 * col.a))
	draw_string(f, pos, t, align, w, sz, col)

func _kotak(r: Rect2, col: Color, radius := 8.0, tepi := 3) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.border_color = UI.TINTA
	sb.set_border_width_all(tepi)
	draw_style_box(sb, r)

func _draw() -> void:
	if game == null:
		return
	var kk := k()
	if game.state != "end":
		_papan_skor(kk)
		_peta(kk)
	if game.state != "goal" and game.state != "end":
		_gambar_sorot(kk)
		_stik(kk)
		_tombol(kk)
		if game.kiperku_dijajal() and game.state != "play":
			_petunjuk_kiper(kk)
		else:
			_pemain(kk)
	_pesan(kk)
	if Settings.show_fps:
		_text("%d fps   skrip %.0f   fisika %.0f   gpu %.0f ms   gambar %d%%" % [_fps, game.lancar.skrip, game.lancar.fisika, game.lancar.gpu, roundi(game.lancar.skala * 100)], Vector2(18, 124 * kk), int(16 * kk), Color(1, 1, 1, 0.8))
	_gambar_tirai()

## Penalti lawan: stik memilih ke mana kiper terbang. Pilihan yang sedang ditahan diberi warna.
func _petunjuk_kiper(kk: float) -> void:
	var vs := get_viewport_rect().size
	var w := 420.0 * kk
	var h := 58.0 * kk
	var r := Rect2((vs.x - w) * 0.5, vs.y - h - 18.0 * kk, w, h)
	_kotak(r, UI.KAIN)
	var ke: float = game.pilihan_kiper()
	for s in [-1.0, 1.0]:
		var c := Vector2(r.position.x + (34.0 * kk if s < 0.0 else w - 34.0 * kk), r.get_center().y)
		var q := 13.0 * kk
		draw_colored_polygon(PackedVector2Array([c + Vector2(s * q, 0), c + Vector2(-s * q * 0.7, -q), c + Vector2(-s * q * 0.7, q)]), UI.CABAI if ke == s else UI.TINTA)
	_text("Tahan stik: arah kiper terbang", Vector2(r.position.x + 62.0 * kk, r.position.y + h * 0.63), int(20 * kk), UI.TINTA, HORIZONTAL_ALIGNMENT_CENTER, w - 124.0 * kk, false)

func _gambar_sorot(kk: float) -> void:
	for s in _sorot:
		var u: float = s["u"] / 0.9
		var p: Vector2 = game.screen_pos(s["p"].global_position + Vector3(0, 2.1 + 0.5 * u, 0))
		var col: Color = s["col"]
		col.a = clampf((1.0 - u) * 3.0, 0.0, 1.0)
		var sz := int(26 * kk * (1.0 + 0.5 * maxf(0.0, 1.0 - u * 7.0)))
		_text(s["t"], p - Vector2(150 * kk, 0), sz, col, HORIZONTAL_ALIGNMENT_CENTER, 300 * kk)

func _papan_skor(kk: float) -> void:
	var x := 18.0
	var y := 16.0
	var h := 50.0 * kk
	if game.practice:
		_kotak(Rect2(x, y, 372 * kk, h), UI.KAIN)
		Ikon.draw(self, "latihan", Vector2(x + 28 * kk, y + h * 0.5), 32 * kk, UI.CABAI)
		_text(game.drill_text(), Vector2(x + 54 * kk, y + h * 0.66), int(22 * kk), UI.TINTA, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		return
	# [warna tim][KODE][skor][KODE][warna tim][waktu]
	var w := 312.0 * kk
	_kotak(Rect2(x, y, w, h), UI.KAIN)
	for t in 2:
		var td: Dictionary = game.teams[t]
		var pita := Rect2(x + (3.0 if t == 0 else w - 3.0 - 14.0 * kk), y + 3, 14.0 * kk, h - 6)
		draw_rect(pita, td["jersey"])
		Logo.draw_logo(self, Vector2(x + (38.0 if t == 0 else 274.0) * kk, y + h * 0.5), 34 * kk, td)
		_text(String(td.get("kode", "")), Vector2(x + (56.0 if t == 0 else 200.0) * kk, y + h * 0.65), int(20 * kk), UI.TINTA, HORIZONTAL_ALIGNMENT_CENTER, 56 * kk, false)
	var besar := 1.0 + 0.35 * sin(PI * clampf(_skor_t / 0.6, 0.0, 1.0))
	draw_rect(Rect2(x + 112 * kk, y, 88 * kk, h), UI.TINTA)
	var fs := int(28 * kk * besar)
	draw_string(UI.JUDUL, Vector2(x + 102 * kk, y + h * 0.5 + fs * 0.36), "%d-%d" % [game.score[0], game.score[1]], HORIZONTAL_ALIGNMENT_CENTER, 108 * kk, fs, UI.KUNYIT)
	var c := maxf(0.0, game.clock)
	_kotak(Rect2(x + w + 6, y, 92 * kk, h), UI.TINTA)
	_text("%d:%02d" % [int(c) / 60, int(c) % 60], Vector2(x + w + 6, y + h * 0.52), int(22 * kk), UI.KAIN, HORIZONTAL_ALIGNMENT_CENTER, 92 * kk, false)
	_text("Babak %d" % game.half if not game.cfg.has("babak") else "Tantangan", Vector2(x + w + 6, y + h * 0.86), int(12 * kk), UI.KUNYIT, HORIZONTAL_ALIGNMENT_CENTER, 92 * kk, false)
	# pelanggaran babak ini: tiga titik; yang keempat berbuah tendangan 10 meter
	for t in 2:
		for i in game.BATAS_LANGGAR:
			var titik := Vector2(x + (20.0 + i * 17.0 if t == 0 else w / kk - 20.0 - i * 17.0) * kk, y + h + 12.0 * kk)
			draw_circle(titik, 7.5 * kk, UI.TINTA)
			draw_circle(titik, 5.2 * kk, UI.CABAI if game.langgar[t] > i else Color(UI.KAIN, 0.7))
	if game.cfg.has("babak"):
		_syarat(kk, Vector2(x, y + h + 26.0 * kk))
	if game.pen_kicks[0] > 0:
		_kotak(Rect2(x + 96 * kk, y + h - 2, 120 * kk, 30 * kk), UI.KUNYIT)
		_text("Penalti %d-%d" % [game.pen[0], game.pen[1]], Vector2(x + 96 * kk, y + h + 19 * kk), int(15 * kk), UI.TINTA, HORIZONTAL_ALIGNMENT_CENTER, 120 * kk, false)

## Tiga syarat bintang babak tantangan dengan kemajuannya.
func _syarat(kk: float, pos: Vector2) -> void:
	var b: Dictionary = Jenjang.BABAK[game.cfg["babak"]]
	draw_style_box(UI.style(Color(UI.TINTA, 0.62), int(10 * kk), 0), Rect2(pos - Vector2(6, 5) * kk, Vector2(262, 84) * kk))
	for i in 3:
		var s: Array = b["syarat"][i]
		var m := Jenjang.maju(s, game.score, game.stats, b["skor"])
		var beres: bool = m[0] >= m[1]
		var c := pos + Vector2(12 * kk, (12 + i * 25) * kk)
		draw_circle(c, 12.5 * kk, Color(UI.TINTA, 0.75))
		Ikon.draw(self, "bintang", c, 20 * kk, UI.KUNYIT if beres else Color(UI.KAIN, 0.45))
		var t := Jenjang.teks(s)
		if m[1] > 1:
			t += "  %d/%d" % [m[0], m[1]]
		_text(t, c + Vector2(20, 6) * kk, int(16 * kk), UI.KUNYIT if beres else UI.KAIN)

func _peta(kk: float) -> void:
	var pr := pause_rect()
	draw_circle(pr.get_center() + Vector2(0, 5), pr.size.x * 0.48, UI.TINTA)
	draw_circle(pr.get_center(), pr.size.x * 0.48, UI.TINTA)
	draw_circle(pr.get_center(), pr.size.x * 0.48 - 3, UI.KAIN)
	Ikon.draw(self, "jeda", pr.get_center(), pr.size.x * 0.5, UI.TINTA)
	if game.practice and game.mode != "oper":
		return
	var mm := Rect2(size.x - 206.0 * kk, 16, 188.0 * kk, 96.0 * kk)
	_kotak(mm, Color(UI.TINTA, 0.62), 8, 0)
	var inner := mm.grow(-7 * kk)
	draw_rect(inner, Color(UI.KAIN, 0.55), false, 1.5)
	draw_line(Vector2(inner.get_center().x, inner.position.y), Vector2(inner.get_center().x, inner.end.y), Color(UI.KAIN, 0.45), 1.5)
	for p in game.players:
		var mp := _map(inner, p.global_position)
		var pc: Color = game.teams[p.team]["jersey"] if p.role != 0 else game.teams[p.team]["gk"]
		if p == game.oper_target:
			draw_circle(mp, 9.0 * kk, Color(0.2, 0.95, 1.0, 0.8))
		draw_circle(mp, 6.6 * kk if p == game.human else 5.6 * kk, UI.KUNYIT if p == game.human else Color(UI.KAIN, 0.9))
		draw_circle(mp, 4.4 * kk, pc)
	draw_circle(_map(inner, game.ball.global_position), 3.0 * kk, Color.WHITE)

func _stik(kk: float) -> void:
	var jc := _joy_center if joy_active else joy_home()
	var jr := 92.0 * kk
	draw_circle(jc, jr, Color(UI.TINTA, 0.2))
	draw_arc(jc, jr, 0, TAU, 48, Color(UI.KAIN, 0.6 if joy_active else 0.38), 3.0, true)
	draw_circle(jc + joy * jr * 0.72, 40.0 * kk, Color(UI.TINTA, 0.35))
	draw_circle(jc + joy * jr * 0.72, 37.0 * kk, Color(UI.KAIN, 0.9 if joy_active else 0.5))

func _tombol(kk: float) -> void:
	var bertahan: bool = game.human != null and game.ball.holder != game.human
	var siap: bool = game.geledek_siap(0)
	var rebut: String = game.nilai_rebut(game.human) if bertahan else ""
	var penalti: bool = game.sedang_penalti()
	var kiperku: bool = game.kiperku_dijajal()
	var lawan = game.ball.holder
	var rawan: bool = bertahan and lawan != null and lawan.team == 1 and not game.ball.in_hands and \
		game.flat_dist(game.human.global_position, lawan.global_position) < 3.0 and game.dari_belakang(game.human, lawan)
	for n in BTN:
		if n == "gocek" and not ada_gocek():
			continue
		var c := btn_center(n)
		var r := btn_radius(n)
		var b: Dictionary = BTN[n]
		var tekan := is_down(n)
		var col: Color = b["col"]
		var fg: Color = UI.TINTA if n == "lari" else UI.KAIN
		var icon: String = BERTAHAN[n][0] if bertahan and BERTAHAN.has(n) else b["icon"]
		var teks: String = BERTAHAN[n][1] if bertahan and BERTAHAN.has(n) else b["teks"]
		if bertahan and (n == "tendang" or n == "terobos"):
			# tombol memberi tahu kapan rebutan akan berhasil, jadi gagal selalu ada sebabnya
			if n == "tendang" and rebut in ["bersih", "colek"]:
				col = UI.KUNYIT if rebut == "bersih" else Color("f07a1a")
				fg = UI.TINTA if rebut == "bersih" else UI.KAIN
				draw_circle(c, r + (9.0 + 4.0 * sin(_clock * 16.0)) * kk, Color(UI.KAIN, 0.85))
			elif n == "tendang" and rebut == "tertutup":
				teks = "TERTUTUP"
			elif n == "terobos" and rawan:
				teks = "RAWAN"
				col = Color("8a8f8c")
		var mati: bool = penalti and (n != "tendang" or kiperku)
		if n == "gocek" and (game.human.gocek_cool > 0.0 or game.human.stamina < game.NAPAS_GOCEK):
			mati = true
		if mati:
			col = Color("6d716f")
			fg = Color(UI.KAIN, 0.5)
		if n == "tendang" and siap and not bertahan:
			col = UI.CABAI.lerp(Color("ff8a00"), 0.5 + 0.5 * sin(_clock * 9.0))
			teks = "GELEDEK"
		var turun := Vector2(0, 5 * kk) if tekan else Vector2.ZERO
		draw_circle(c + Vector2(0, 6 * kk), r, Color(UI.TINTA, 0.75))
		draw_circle(c + turun, r, Color(UI.TINTA, 0.9))
		draw_circle(c + turun, r - 3.0 * kk, Color(col, 0.98 if tekan else 0.86))
		Ikon.draw(self, icon, c + turun + Vector2(0, -r * 0.16), r * 0.82, fg)
		_text(teks, c + turun + Vector2(-r, r * 0.62), int(r * (0.25 if teks.length() > 6 else 0.29)), fg, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, false)
		if game.wants_action_hint() and not mati and (n == "oper" or n == "tendang"):
			var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
			draw_arc(c, r + 8 * kk + pulse * 6 * kk, 0, TAU, 48, Color(UI.KAIN, 0.5 + 0.4 * pulse), 4.0, true)
	# semangat warga mengelilingi tombol tembak
	var ct := btn_center("tendang")
	var rt := btn_radius("tendang") + 11 * kk
	if game.mode == "laga":
		draw_arc(ct, rt, 0, TAU, 56, Color(UI.TINTA, 0.55), 11.0 * kk, true)
		if game.semangat[0] > 0.01:
			# sesudah geledek terpakai, sorakan tetap menambah napas pemain
			draw_arc(ct, rt, -PI / 2, -PI / 2 + TAU * game.semangat[0], 56, UI.KUNYIT if not game.geledek_pakai[0] else Color("3ecf6e"), 7.0 * kk, true)
	if game.charge >= 0.0 and game.human != null:
		_bidikan(kk)
		var hp: Vector2 = game.screen_pos(game.human.global_position + Vector3(0, 2.5, 0))
		var br := Rect2(hp + Vector2(-46, -10) * kk, Vector2(92, 16) * kk)
		_kotak(br, UI.TINTA, 6, 0)
		draw_rect(Rect2(br.position + Vector2(3, 3) * kk, Vector2(86 * game.charge, 10) * kk), UI.KUNYIT.lerp(UI.CABAI, game.charge))
		# lewat garis ini bola melambung di atas mistar
		draw_rect(Rect2(br.position + Vector2(3 + 86 * 0.93, 1) * kk, Vector2(2.5, 14) * kk), UI.KAIN)

## Titik jatuh tembakan di mulut gawang: kiri kanan mengikuti stik, tinggi mengikuti tenaga.
func _bidikan(kk: float) -> void:
	var t: Vector3 = game.titik_bidik()
	if game.cam.is_position_behind(t):
		return
	var p: Vector2 = game.screen_pos(t)
	if not get_viewport_rect().has_point(p):
		return
	var masuk: bool = t.y < game.GOAL_H - 0.1
	var col: Color = UI.KUNYIT if masuk else UI.CABAI
	draw_arc(p, 15.0 * kk, 0, TAU, 32, UI.TINTA, 8.0 * kk, true)
	draw_arc(p, 15.0 * kk, 0, TAU, 32, col, 4.0 * kk, true)
	draw_circle(p, 4.0 * kk, col)

func _pemain(kk: float) -> void:
	if game.human == null:
		return
	var sw := 190.0 * kk
	var sp := Vector2(size.x * 0.5 - sw * 0.5, size.y - 30.0 * kk)
	var nm: String = game.human.nama if game.human.nama != "" else ROLE_NAMES[game.human.role]
	_text("%d  %s" % [game.human.number, nm], sp + Vector2(0, -9 * kk), int(19 * kk), UI.KAIN, HORIZONTAL_ALIGNMENT_CENTER, sw)
	_kotak(Rect2(sp, Vector2(sw, 13 * kk)), UI.TINTA, 6, 0)
	draw_rect(Rect2(sp + Vector2(3, 3) * kk, Vector2((sw - 6 * kk) * game.human.stamina, 7 * kk)), Color("3ecf6e").lerp(Color("ff8a00"), 1.0 - game.human.stamina))

func _pesan(kk: float) -> void:
	if _gol_t >= 0.0:
		var t := _gol_t
		var masuk := 1.0 - pow(1.0 - clampf(t / 0.45, 0.0, 1.0), 3.0)
		var pantul := sin(clampf((t - 0.35) / 0.5, 0.0, 1.0) * PI * 2.0) * 10.0 * (1.0 - clampf((t - 0.35) / 0.5, 0.0, 1.0))
		var keluar := pow(clampf((t - 3.8) / 0.5, 0.0, 1.0), 2.0)
		var w := 620.0 * kk
		var h := 178.0 * kk
		var y := lerpf(-h - 60.0, 74.0 * kk, masuk) + pantul - keluar * (h + 160.0 * kk)
		var r := Rect2((size.x - w) * 0.5, y, w, h)
		var tim: Dictionary = _gol["tim"]
		UI.gambar_spanduk(self, r, UI.KAIN, 12.0 * kk, _clock * 3.0, 200.0 * kk)
		UI.tulis_judul(self, "GOL!" if not _gol["geledek"] else "GOL GELEDEK!", Vector2(r.position.x, y + (112.0 if not _gol["geledek"] else 98.0) * kk), w, int((96 if not _gol["geledek"] else 58) * kk), UI.KUNYIT if (tim["jersey"] as Color).get_luminance() > 0.6 else tim["jersey"])
		_text("%d  %s   ·   %s" % [_gol["no"], _gol["nama"], String(_gol["cara"]).capitalize() if _gol["cara"] != "" and not _gol["geledek"] else tim["nama"]], Vector2(r.position.x, y + 158 * kk), int(25 * kk), UI.TINTA, HORIZONTAL_ALIGNMENT_CENTER, w, false)
	elif _msg_t > 0.0:
		var a := clampf(_msg_t / 0.3, 0.0, 1.0)
		var sz := int((58 if _msg.length() > 9 else 84) * kk)
		UI.tulis_judul(self, _msg, Vector2(0, size.y * 0.36), size.x, sz, Color(_msg_col, a), Color(UI.TINTA, a))

func _gambar_tirai() -> void:
	if _tirai_t < 0.0:
		return
	var t := _tirai_t
	var n := 12
	var w := size.x / n
	for i in n:
		# tiap lajur sedikit menyusul lajur sebelumnya
		var a := clampf((t - i * 0.012) / 0.26, 0.0, 1.0)
		var b := clampf((t - 0.52 - i * 0.012) / 0.28, 0.0, 1.0)
		var turun := (1.0 - pow(1.0 - a, 3.0)) * (size.y + 50.0)
		var naik := b * b * (size.y + 60.0)
		var y1 := turun - naik
		if y1 <= 0.0:
			continue
		var col := UI.CABAI if i % 2 == 0 else UI.KAIN
		draw_rect(Rect2(i * w, 0, w + 1.0, y1), col)
		draw_circle(Vector2((i + 0.5) * w, y1), w * 0.5, col)

func _map(r: Rect2, p: Vector3) -> Vector2:
	return Vector2(r.position.x + (p.x + 20.0) / 40.0 * r.size.x, r.position.y + (p.z + 10.0) / 20.0 * r.size.y)
