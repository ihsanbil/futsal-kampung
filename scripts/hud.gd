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
var _card := ""
var _card_col := Color("ffd60a")
var _card_t := 0.0
var _trk := ""
var _trk_pts := 0
var _trk_combo := 1
var _trk_t := 0.0
var _trk_hit := false
var _clock := 0.0
var _fps_t := 0.0
var _fps := 0

const BTN := {
	"tendang": {"col": Color("d81e3c"), "icon": "bola", "label": "TENDANG", "r": 82.0, "off": Vector2(150, 150)},
	"oper": {"col": Color("1f7ae0"), "icon": "oper", "label": "OPER", "r": 60.0, "off": Vector2(330, 105)},
	"terobos": {"col": Color("8a3ad6"), "icon": "terobos", "label": "TEROBOS", "r": 60.0, "off": Vector2(300, 285)},
	"lari": {"col": Color("f2b705"), "icon": "lari", "label": "LARI", "r": 54.0, "off": Vector2(125, 340)},
	"trik": {"col": Color("ff7a1a"), "icon": "lari", "label": "GOCEK", "r": 54.0, "off": Vector2(470, 210)},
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

## Pita kartu di bawah papan skor: kotak kartu berwarna + nama pemain.
func show_card(t: String, col := Color("ffd60a"), dur := 3.2) -> void:
	_card = t
	_card_col = col
	_card_t = dur

## Nama gocek, poin gaya dan kombo, muncul sebentar di kanan atas.
func show_trick(nm: String, pts: int, cmb: int, hit: bool) -> void:
	_trk = nm
	_trk_pts = pts
	_trk_combo = cmb
	_trk_hit = hit
	_trk_t = 1.6

func _process(dt: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	_clock += dt
	_msg_t = maxf(0.0, _msg_t - dt)
	_card_t = maxf(0.0, _card_t - dt)
	_trk_t = maxf(0.0, _trk_t - dt)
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
		# papan skor gaya siaran TV: logo game, pita warna tim, skor di kotak putih, waktu di atasnya
		var by := y0 + 30 * kk
		var bh := 42 * kk
		draw_circle(Vector2(x0 + 30 * kk, by + bh * 0.5), 30 * kk, Color(0.06, 0.08, 0.14, 0.92))
		draw_arc(Vector2(x0 + 30 * kk, by + bh * 0.5), 30 * kk, 0, TAU, 40, Color("ffe14a"), 3.0 * kk, true)
		Ikon.draw(self, "bola", Vector2(x0 + 30 * kk, by + bh * 0.5), 34 * kk, Color.WHITE)
		var sx := x0 + 66 * kk
		var bw := 132 * kk
		var cw := 110 * kk
		for t in 2:
			var td: Dictionary = game.teams[t]
			var jc: Color = td["jersey"]
			var bx := sx if t == 0 else sx + bw + cw
			var sl := 12 * kk
			var pts: PackedVector2Array
			if t == 0:
				pts = PackedVector2Array([Vector2(bx + sl, by), Vector2(bx + bw, by), Vector2(bx + bw, by + bh), Vector2(bx, by + bh)])
			else:
				pts = PackedVector2Array([Vector2(bx, by), Vector2(bx + bw - sl, by), Vector2(bx + bw, by + bh), Vector2(bx, by + bh)])
			var top := jc.lightened(0.15)
			var bot := jc.darkened(0.25)
			draw_polygon(pts, PackedColorArray([top, top, bot, bot]))
			var light := jc.get_luminance() > 0.62
			var tc := Color("101420") if light else Color.WHITE
			var lgx := bx + (24 * kk if t == 0 else bw - 24 * kk)
			Logo.draw_logo(self, Vector2(lgx, by + bh * 0.5), 32 * kk, td)
			var tx := bx + (44 * kk if t == 0 else 8 * kk)
			var f := ThemeDB.fallback_font
			draw_string(f, Vector2(tx, by + bh * 0.72), String(td.get("kode", "")), HORIZONTAL_ALIGNMENT_CENTER, bw - 52 * kk, int(26 * kk), tc)
		var cx := sx + bw
		draw_rect(Rect2(cx, by - 2 * kk, cw, bh + 4 * kk), Color(0.97, 0.97, 0.98))
		var f2 := ThemeDB.fallback_font
		var sc := "%d - %d" % [game.score[0], game.score[1]]
		draw_string(f2, Vector2(cx, by + bh * 0.76), sc, HORIZONTAL_ALIGNMENT_CENTER, cw, int(32 * kk), Color("101420"))
		# waktu di atas skor
		var tw := 92 * kk
		var trect := Rect2(cx + (cw - tw) * 0.5, y0 - 4 * kk, tw, 30 * kk)
		var tp := StyleBoxFlat.new()
		tp.bg_color = Color(0.06, 0.08, 0.14, 0.94)
		tp.corner_radius_top_left = int(8 * kk)
		tp.corner_radius_top_right = int(8 * kk)
		draw_style_box(tp, trect)
		var c := maxf(0.0, game.clock)
		var txt := "%d:%02d" % [int(c) / 60, int(c) % 60]
		draw_string(f2, Vector2(trect.position.x, trect.position.y + 22 * kk), txt, HORIZONTAL_ALIGNMENT_CENTER, tw - 22 * kk, int(20 * kk), Color.WHITE)
		_text("%d" % game.half, Vector2(trect.end.x - 22 * kk, trect.position.y + 21 * kk), int(14 * kk), Color("ffe14a") if game.half == 2 else Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 18 * kk)
		if game.pen_kicks[0] > 0:
			var pr2 := Rect2(cx, by + bh + 2 * kk, cw, 24 * kk)
			draw_rect(pr2, Color(0.06, 0.08, 0.14, 0.94))
			draw_string(f2, Vector2(cx, pr2.position.y + 18 * kk), "pen %d - %d" % [game.pen[0], game.pen[1]], HORIZONTAL_ALIGNMENT_CENTER, cw, int(16 * kk), Color("ffe14a"))
	# ---- tombol jeda dan peta mini
	var pr := pause_rect()
	draw_circle(pr.get_center(), pr.size.x * 0.5, Color(0.05, 0.08, 0.16, 0.82))
	Ikon.draw(self, "jeda", pr.get_center(), pr.size.x * 0.55, Color.WHITE)
	var mm := Rect2(size.x - 236.0 * kk, 18, 220.0 * kk, 110.0 * kk)
	draw_style_box(panel, mm)
	var inner := mm.grow(-8 * kk)
	draw_rect(inner, Color("2c8a4e"))
	draw_rect(inner.grow(-4 * kk), Color("2b62b8"))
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
		if n == "trik" and game.mode != "laga":
			continue
		var c := btn_center(n)
		var r := btn_radius(n)
		var b: Dictionary = BTN[n]
		var col: Color = b["col"]
		var down := is_down(n)
		# tombol gaya acuan: lingkaran kaca gelap, cincin warna tipis, tulisan jelas
		draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.22))
		draw_circle(c, r * (0.95 if down else 1.0), Color(0.1, 0.13, 0.18, 0.72 if down else 0.5))
		draw_arc(c, r - 2, 0, TAU, 48, Color(1, 1, 1, 0.8), 3.0, true)
		draw_arc(c, r - 8 * kk, 0, TAU, 48, Color(col, 0.85), 4.0 * kk, true)
		var label: String = b["label"]
		if bertahan:
			label = {"tendang": "REBUT", "oper": "GANTI", "terobos": "SLIDING", "lari": "LARI", "trik": "GOCEK"}[n]
		var f := ThemeDB.fallback_font
		var fs := int(r * 0.34)
		while fs > 10 and f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 1.6:
			fs -= 1
		draw_string_outline(f, Vector2(c.x - r, c.y + fs * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, int(fs * 0.2), Color(0, 0, 0, 0.5))
		var la := 0.4 if (n == "trik" and bertahan) else 1.0
		draw_string(f, Vector2(c.x - r, c.y + fs * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1, 1, 1, la))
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
	if _card_t > 0.0:
		var a3 := clampf(_card_t / 0.4, 0.0, 1.0) * clampf((3.2 - _card_t) / 0.25 + 0.2, 0.0, 1.0)
		var cw := 420.0 * kk
		var ch := 54.0 * kk
		var cp := Vector2(size.x * 0.5 - cw * 0.5, size.y * 0.58)
		draw_rect(Rect2(cp, Vector2(cw, ch)), Color(0.05, 0.06, 0.09, 0.82 * a3))
		var tx0 := 18.0 * kk
		if _card_col.a > 0.01:
			var kr := Rect2(cp + Vector2(14, 7) * kk, Vector2(28, 40) * kk)
			draw_rect(kr, Color(_card_col, a3))
			draw_rect(kr, Color(0, 0, 0, 0.35 * a3), false, 2.0)
			tx0 = 56.0 * kk
		_text(_card, cp + Vector2(tx0, ch * 0.5 + 9 * kk), int(24 * kk), Color(1, 1, 1, a3), HORIZONTAL_ALIGNMENT_LEFT, cw - tx0 - 8 * kk)
	# ---- gocek: nama, poin, kombo
	if _trk_t > 0.0:
		var a4 := clampf(_trk_t / 0.35, 0.0, 1.0)
		var pop := 1.0 + 0.25 * clampf((_trk_t - 1.35) / 0.25, 0.0, 1.0)
		var tx := size.x * 0.5
		var ty := size.y * 0.27
		var tsz := int(44 * kk * pop)
		_text(_trk.to_upper(), Vector2(0, ty), tsz, Color(1.0, 0.72, 0.2, a4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var sub := "+%d" % _trk_pts
		if _trk_combo > 1:
			sub += "   KOMBO x%d" % _trk_combo
		if _trk_hit:
			sub += "   LAWAN TERKECOH"
		_text(sub, Vector2(0, ty + 40 * kk), int(24 * kk), Color(1, 1, 1, a4), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	# ---- meteran gaya (mode jalanan): penuh = tembakan jurus
	if game.jalanan:
		var gw := 300.0 * kk
		var gp := Vector2(18.0, 18.0 + 92 * kk)
		var g := clampf(float(game.gaya[0]) / 1000.0, 0.0, 1.0)
		draw_rect(Rect2(gp, Vector2(gw, 16 * kk)), Color(0, 0, 0, 0.55))
		var gc := Color("ffb21a") if not game.jurus[0] else Color("ffb21a").lerp(Color.WHITE, 0.5 + 0.5 * sin(_clock * 8.0))
		draw_rect(Rect2(gp + Vector2(2, 2), Vector2((gw - 4) * g, 12 * kk)), gc)
		_text("JURUS SIAP: tembak!" if game.jurus[0] else "GAYA", gp + Vector2(gw + 10 * kk, 15 * kk), int(18 * kk), Color.WHITE)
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
