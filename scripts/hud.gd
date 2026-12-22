extends Control
## Tampilan pertandingan: skor, waktu, peta mini, stik kiri, empat tombol ikon kanan.
## Semua sentuhan dibaca di sini (bisa banyak jari sekaligus).

signal aksi_tekan(nama: String)
signal aksi_lepas(nama: String, lama: float)
signal jeda_ditekan

const Ikon = preload("res://scripts/icons.gd")
const Logo = preload("res://scripts/logo.gd")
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

const BTN := {
	"tendang": {"col": Color("d81e3c"), "icon": "bola", "r": 82.0, "off": Vector2(150, 150)},
	"oper": {"col": Color("1f7ae0"), "icon": "oper", "r": 60.0, "off": Vector2(330, 105)},
	"terobos": {"col": Color("8a3ad6"), "icon": "terobos", "r": 60.0, "off": Vector2(300, 285)},
	"lari": {"col": Color("f2b705"), "icon": "lari", "r": 54.0, "off": Vector2(125, 340)},
}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func k() -> float:
	return Settings.button_scale * clampf(size.y / 720.0, 0.75, 1.6)

func btn_center(n: String) -> Vector2:
	var b: Dictionary = BTN[n]
	var off: Vector2 = b["off"]
	return Vector2(size.x, size.y) - off * k()

func btn_radius(n: String) -> float:
	var b: Dictionary = BTN[n]
	return float(b["r"]) * k()

func pause_rect() -> Rect2:
	var s := 64.0 * k()
	return Rect2(Vector2(size.x - 250.0 * k() - s - 14.0, 18), Vector2(s, s))

func joy_home() -> Vector2:
	return Vector2(185.0 * k(), size.y - 185.0 * k())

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

func _process(dt: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	_clock += dt
	_msg_t = maxf(0.0, _msg_t - dt)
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
		var map := {KEY_J: "tendang", KEY_K: "oper", KEY_L: "terobos", KEY_SHIFT: "lari"}
		if map.has(ke.physical_keycode):
			var n: String = map[ke.physical_keycode]
			var idx := 1000 + int(ke.physical_keycode)
			if ke.pressed:
				_press(n, idx)
			else:
				_release_idx(idx)
		elif ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			jeda_ditekan.emit()

func _text(t: String, pos: Vector2, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, pos, t, align, w, sz, int(sz * 0.18), Color(0, 0, 0, 0.55 * col.a))
	draw_string(f, pos, t, align, w, sz, col)

func _draw() -> void:
	if game == null:
		return
	var kk := k()
	# ---- skor dan waktu
	var x0 := 18.0
	var y0 := 18.0
	var h := 56.0 * kk
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.05, 0.08, 0.16, 0.82)
	panel.set_corner_radius_all(int(12 * kk))
	if game.practice:
		var dw := 400.0 * kk
		draw_style_box(panel, Rect2(x0, y0, dw, h))
		Ikon.draw(self, "latihan", Vector2(x0 + 30 * kk, y0 + h * 0.5), 32 * kk, Color(1, 1, 1, 0.85))
		_text(game.drill_text(), Vector2(x0 + 56 * kk, y0 + h * 0.68), int(26 * kk), Color.WHITE)
	else:
		var w := 360.0 * kk
		draw_style_box(panel, Rect2(x0, y0, w, h))
		for t in 2:
			var td: Dictionary = game.teams[t]
			var bx := x0 + (32.0 if t == 0 else 328.0) * kk
			Logo.draw_logo(self, Vector2(bx, y0 + h * 0.5), 44 * kk, td)
			var lx := x0 + (60.0 if t == 0 else 242.0) * kk
			_text(String(td.get("kode", "")), Vector2(lx, y0 + h * 0.66), int(22 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 58 * kk)
		var sc := "%d - %d" % [game.score[0], game.score[1]]
		_text(sc, Vector2(x0 + 112 * kk, y0 + h * (0.6 if game.pen_kicks[0] > 0 else 0.72)), int(34 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 136 * kk)
		if game.pen_kicks[0] > 0:
			_text("pen %d - %d" % [game.pen[0], game.pen[1]], Vector2(x0 + 112 * kk, y0 + h * 0.95), int(16 * kk), Color("ffe14a"), HORIZONTAL_ALIGNMENT_CENTER, 136 * kk)
		var tbox := Rect2(x0 + w + 8, y0, 120 * kk, h)
		draw_style_box(panel, tbox)
		var c := maxf(0.0, game.clock)
		var txt := "%d:%02d" % [int(c) / 60, int(c) % 60]
		draw_rect(Rect2(tbox.position.x + 10 * kk, y0 + 14 * kk, 8 * kk, h - 28 * kk), Color("f2b705") if game.half == 2 else Color(1, 1, 1, 0.5))
		_text(txt, Vector2(tbox.position.x + 24 * kk, y0 + h * 0.7), int(28 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, tbox.size.x - 24 * kk)
	# ---- tombol jeda dan peta mini
	var pr := pause_rect()
	draw_circle(pr.get_center(), pr.size.x * 0.5, Color(0.05, 0.08, 0.16, 0.82))
	Ikon.draw(self, "jeda", pr.get_center(), pr.size.x * 0.55, Color.WHITE)
	var mm := Rect2(size.x - 236.0 * kk, 18, 220.0 * kk, 110.0 * kk)
	draw_style_box(panel, mm)
	var inner := mm.grow(-8 * kk)
	draw_rect(inner, Color("2b5fb4"))
	draw_rect(inner, Color(1, 1, 1, 0.7), false, 1.5)
	draw_line(Vector2(inner.get_center().x, inner.position.y), Vector2(inner.get_center().x, inner.end.y), Color(1, 1, 1, 0.6), 1.5)
	for p in game.players:
		var mp := _map(inner, p.global_position)
		var pc: Color = game.teams[p.team]["jersey"] if p.role != 0 else game.teams[p.team]["gk"]
		if p == game.oper_target:
			draw_circle(mp, 9.0 * kk, Color(0.2, 0.95, 1.0, 0.8))
		draw_circle(mp, 5.0 * kk if p != game.human else 7.0 * kk, pc)
		if p == game.human:
			draw_arc(mp, 8.0 * kk, 0, TAU, 16, Color("ffe14a"), 2.0)
	draw_circle(_map(inner, game.ball.global_position), 3.5 * kk, Color.WHITE)
	# ---- stik
	var jc := _joy_center if joy_active else joy_home()
	var jr := 100.0 * kk
	draw_circle(jc, jr, Color(1, 1, 1, 0.1))
	draw_arc(jc, jr, 0, TAU, 48, Color(1, 1, 1, 0.45), 3.0, true)
	draw_circle(jc + joy * jr, 44.0 * kk, Color(1, 1, 1, 0.55 if joy_active else 0.35))
	# ---- tombol aksi
	var bertahan: bool = game.human != null and game.ball.holder != game.human
	for n in BTN:
		var c := btn_center(n)
		var r := btn_radius(n)
		var b: Dictionary = BTN[n]
		var col: Color = b["col"]
		var a := 0.95 if is_down(n) else 0.78
		draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.25))
		draw_circle(c, r * (0.94 if is_down(n) else 1.0), Color(col, a))
		draw_arc(c, r - 2, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
		var icon: String = b["icon"]
		if bertahan:
			icon = {"tendang": "kaki", "oper": "ganti", "terobos": "sapu", "lari": "lari"}[n]
		_action_icon(icon, c, r * 1.15)
		if game.wants_action_hint() and (n == "oper" or n == "tendang"):
			var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
			draw_arc(c, r + 8 * kk + pulse * 6 * kk, 0, TAU, 48, Color(1, 1, 1, 0.4 + 0.4 * pulse), 4.0, true)
	# meteran tenaga tembakan melingkari tombol tendang
	if game.charge >= 0.0:
		var c2 := btn_center("tendang")
		draw_arc(c2, btn_radius("tendang") + 12 * kk, -PI / 2, -PI / 2 + TAU * game.charge, 48, Color("ffe14a"), 10.0 * kk, true)
		if game.human != null:
			var hp: Vector2 = game.screen_pos(game.human.global_position + Vector3(0, 2.4, 0))
			draw_rect(Rect2(hp + Vector2(-40, -8) * kk, Vector2(80, 12) * kk), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(hp + Vector2(-38, -6) * kk, Vector2(76 * game.charge, 8) * kk), Color("ffe14a").lerp(Color("ff3b30"), game.charge))
	# ---- nomor dan stamina pemain aktif
	if game.human != null:
		var sw := 260.0 * kk
		var sp := Vector2(size.x * 0.5 - sw * 0.5, size.y - 46.0 * kk)
		var nm: String = game.human.nama if game.human.nama != "" else ROLE_NAMES[game.human.role]
		_text("%d  %s" % [game.human.number, nm], sp + Vector2(0, -8 * kk), int(20 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, sw)
		draw_rect(Rect2(sp, Vector2(sw, 12 * kk)), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(sp + Vector2(2, 2), Vector2((sw - 4) * game.human.stamina, 8 * kk)), Color("34c759").lerp(Color("ff9f0a"), 1.0 - game.human.stamina))
	# ---- pesan besar
	if _msg_t > 0.0:
		var a2 := clampf(_msg_t / 0.4, 0.0, 1.0)
		var sz := int(96 * kk)
		_text(_msg, Vector2(0, size.y * 0.42), sz, Color(_msg_col, a2), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if Settings.show_fps:
		_text("%d fps" % _fps, Vector2(x0, y0 + h + 34 * kk), int(18 * kk), Color(1, 1, 1, 0.8))

func _action_icon(icon: String, c: Vector2, s: float) -> void:
	match icon:
		"kaki":
			Ikon.draw(self, "bola", c + Vector2(0.12, 0.1) * s, s * 0.55, Color.WHITE)
			draw_line(c + Vector2(-0.4, -0.35) * s, c + Vector2(-0.05, 0.05) * s, Color.WHITE, 0.12 * s, true)
		"ganti":
			Ikon.draw(self, "ulang", c, s, Color.WHITE)
		"sapu":
			draw_line(c + Vector2(-0.4, 0.25) * s, c + Vector2(0.35, 0.25) * s, Color.WHITE, 0.12 * s, true)
			Ikon.draw(self, "terobos", c + Vector2(0, -0.1) * s, s * 0.7, Color.WHITE)
		_:
			Ikon.draw(self, icon, c, s, Color.WHITE)

func _map(r: Rect2, p: Vector3) -> Vector2:
	return Vector2(r.position.x + (p.x + 20.0) / 40.0 * r.size.x, r.position.y + (p.z + 10.0) / 20.0 * r.size.y)
