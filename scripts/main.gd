extends Node
## Aplikasi: beranda, karier, tanding cepat, latihan, tim saya, atur, lalu pertandingan.
## Konsep: "Dari Gang ke Arena Nasional", bawa tim kampung dari Piala antar-RT sampai Piala nasional.

const Match = preload("res://scripts/match.gd")
const Pemain = preload("res://scripts/player.gd")
const Lapangan = preload("res://scripts/field.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const Logo = preload("res://scripts/logo.gd")
const UI = preload("res://scripts/ui.gd")

const PERAN := ["Kiper", "Fixo", "Ala kiri", "Ala kanan", "Pivo"]
const LAPANGAN_NAMA := {"gang": "Lapangan gang", "gor": "GOR", "arena": "Arena nasional", "jalanan": "Lapangan jalanan"}

var _bg: Node3D = null
var _bg_venue := ""
var _bg_model: Node3D = null
var _layer: CanvasLayer = null
var _screen: Control = null
var _match: Node = null
var _toast_t := 0.0
var _toast: Label = null
var _cepat := {"lawan": 0, "lapangan": 0}
var _last_cfg := {}
var _last_screen := "beranda"

func _ready() -> void:
	get_tree().quit_on_go_back = false
	get_viewport().size_changed.connect(_on_resize)
	show_screen("beranda")

## Tombol kembali Android: jeda saat main, kembali ke beranda di layar lain, keluar dari beranda.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _match != null:
		if _match.state != "end":
			_match.toggle_pause()
	elif _last_screen != "beranda":
		show_screen("beranda")
	else:
		Data.simpan()
		get_tree().quit()

func _process(dt: float) -> void:
	if _toast != null and _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)

func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size

func _on_resize() -> void:
	if _screen != null and _match == null and _last_screen != "tim":
		show_screen(_last_screen)

# ------------------------------------------------------------------ latar 3D
func _ensure_bg() -> void:
	var venue: String = Data.TINGKAT[clampi(int(Data.karier.get("tingkat", 1)), 1, 5) - 1]["lapangan"]
	if _bg != null and _bg_venue == venue:
		_paint_bg()
		return
	if _bg != null:
		_bg.queue_free()
	_bg = Node3D.new()
	add_child(_bg)
	_bg_venue = venue
	Lapangan.build(_bg, Settings.quality, venue)
	var cam := Camera3D.new()
	cam.fov = 38.0
	_bg.add_child(cam)
	cam.position = Vector3(-2.2, 1.6, 5.2)
	cam.look_at(Vector3(-0.6, 1.05, 0), Vector3.UP)
	cam.current = true
	_bg_model = Pemain.MODEL.instantiate() as Node3D
	_bg.add_child(_bg_model)
	_bg_model.position = Vector3(0.6, 0, 0)
	_bg_model.rotation.y = deg_to_rad(-25)
	var ap := Pemain.find_anim(_bg_model)
	Pemain.prepare_anims(ap)
	if ap != null and ap.has_animation("diam"):
		ap.play("diam")
	_paint_bg()

func _paint_bg() -> void:
	if _bg_model == null:
		return
	var t := Data.tim_laga(Data.tim)
	Pemain.paint(_bg_model, {"Jersey": t["jersey"], "Kaos kaki": t["kaos"], "Celana": t["celana"]})

# ------------------------------------------------------------------ layar
func _clear_screen() -> void:
	if _layer != null:
		_layer.queue_free()
	_layer = CanvasLayer.new()
	add_child(_layer)
	_screen = Control.new()
	_screen.size = _vs()
	_layer.add_child(_screen)
	_toast = UI.label("", 26, Color.WHITE)
	_toast.position = Vector2(0, _vs().y - 90)
	_toast.size = Vector2(_vs().x, 40)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0

func toast(t: String) -> void:
	if _toast == null:
		return
	_toast.text = t
	_toast_t = 2.2
	_toast.move_to_front()

func show_screen(n: String) -> void:
	get_tree().paused = false
	Data.simpan()
	if _match != null:
		_match.queue_free()
		_match = null
	_last_screen = n
	_ensure_bg()
	_clear_screen()
	match n:
		"karier":
			_scr_karier()
		"cepat":
			_scr_cepat()
		"latihan":
			_scr_latihan()
		"tim":
			_scr_tim()
		"atur":
			_scr_atur()
		_:
			_scr_beranda()
	_screen.add_child(_toast)

func _top_bar(title: String, back := true) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.position = Vector2(24, 18)
	bar.size = Vector2(_vs().x - 48, 72)
	bar.add_theme_constant_override("separation", 16)
	if back:
		var b = IconButton.new()
		b.kind = "kembali"
		b.bg = Color("3a4a6b")
		b.custom_minimum_size = Vector2(68, 68)
		b.pressed.connect(func() -> void: show_screen("beranda"))
		bar.add_child(b)
	var lg := Logo.new()
	lg.data = Data.tim_laga(Data.tim)
	lg.custom_minimum_size = Vector2(64, 64)
	bar.add_child(lg)
	var t := UI.label(title, 40, Color.WHITE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	var coins := UI.panel(Color(0.05, 0.08, 0.16, 0.85), 30, 12)
	coins.add_child(UI.coin_row(Data.koin, 30))
	bar.add_child(coins)
	_screen.add_child(bar)
	return bar

func _card(parent: Node, kind: String, caption: String, col: Color, size: Vector2, cb: Callable) -> Button:
	var b = IconButton.new()
	b.kind = kind
	b.caption = caption
	b.round_shape = false
	b.bg = col
	b.caption_size = 22
	b.custom_minimum_size = size * Settings.button_scale
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# ------------------------------------------------------------------ beranda
func _scr_beranda() -> void:
	var vs := _vs()
	var bar := _top_bar(String(Data.tim.get("nama", "Tim")), false)
	var title := UI.label("FUTSAL KAMPUNG", 30, Color("ffe14a"))
	bar.add_child(title)
	bar.move_child(title, 2)
	var col := VBoxContainer.new()
	col.position = Vector2(40, 110)
	col.add_theme_constant_override("separation", 18)
	_screen.add_child(col)
	# kartu karier
	var t: int = int(Data.karier.get("tingkat", 1))
	var info := UI.panel(Color(0.55, 0.04, 0.12, 0.92), 22, 18)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	info.add_child(iv)
	iv.add_child(UI.label("Tingkat %d dari 5" % t, 20, Color(1, 1, 1, 0.8)))
	iv.add_child(UI.label(String(Data.TINGKAT[t - 1]["nama"]), 34, Color.WHITE))
	iv.add_child(UI.label(_karier_status(), 22, Color("ffe14a")))
	var play := UI.button("Main karier", Color("c8102e"), Vector2(300, 70), 30)
	play.pressed.connect(func() -> void: show_screen("karier"))
	iv.add_child(play)
	col.add_child(info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	_card(row, "main", "Tanding cepat", Color("1f7ae0"), Vector2(170, 130), func() -> void: show_screen("cepat"))
	_card(row, "latihan", "Latihan", Color("1fa34a"), Vector2(170, 130), func() -> void: show_screen("latihan"))
	_card(row, "piala", "Tim saya", Color("8a3ad6"), Vector2(170, 130), func() -> void: show_screen("tim"))
	_card(row, "atur", "Atur", Color("3a4a6b"), Vector2(170, 130), func() -> void: show_screen("atur"))
	# laga jalanan: kandang, bola memantul, gocek mengisi meteran gaya
	var jp := UI.panel(Color(0.85, 0.38, 0.05, 0.92), 18, 14)
	var jh := HBoxContainer.new()
	jh.add_theme_constant_override("separation", 18)
	jp.add_child(jh)
	var jv := VBoxContainer.new()
	jv.add_child(UI.label("Jalanan", 30, Color.WHITE))
	jv.add_child(UI.label("Kandang, tanpa bola keluar. Gocek isi meteran gaya,\npenuh = tembakan jurus.", 18, Color(1, 1, 1, 0.9)))
	jh.add_child(jv)
	var jb := UI.button("Main jalanan", Color("1b1b20"), Vector2(220, 64), 26)
	jb.pressed.connect(_main_jalanan)
	jh.add_child(jb)
	col.add_child(jp)
	# misi harian di kanan
	var mp := _misi_panel()
	mp.position = Vector2(vs.x - 470, 110)
	mp.custom_minimum_size = Vector2(440, 0)
	_screen.add_child(mp)

func _karier_status() -> String:
	var f: String = Data.karier.get("fase", "grup")
	match f:
		"juara":
			return "Juara! Turnamen berikutnya terbuka"
		"runner":
			return "Runner-up. Coba lagi untuk juara"
		"gugur":
			return "Tersingkir. Coba lagi tingkat ini"
	var idx := Data.laga_berikut()
	if idx < 0:
		return ""
	var l: Dictionary = Data.karier["laga"][idx]
	var o: int = l["b"] if l["a"] == 0 else l["a"]
	var nama_fase := {"grup": "Grup laga %d" % int(l["ronde"]), "semi": "Semifinal", "final": "Final"}
	return "%s: lawan %s" % [nama_fase.get(l["fase"], ""), String(Data.tim_karier(o).get("nama", ""))]

func _misi_panel() -> PanelContainer:
	Data.segarkan_misi()
	var p := UI.panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("Misi harian", 28, Color.WHITE))
	var daftar: Array = Data.misi.get("daftar", [])
	for i in daftar.size():
		var m: Dictionary = daftar[i]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var top := HBoxContainer.new()
		var lab := UI.label(String(m["teks"]), 19, Color.WHITE)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.custom_minimum_size = Vector2(250, 0)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(lab)
		var done: bool = int(m["progres"]) >= int(m["target"])
		if m["diambil"]:
			top.add_child(UI.label("Selesai", 18, Color("34c759")))
		elif done:
			var b := UI.button("Ambil %d" % int(m["hadiah"]), Color("f2b705"), Vector2(120, 44), 18)
			b.pressed.connect(func() -> void:
				var got := Data.ambil_misi(i)
				show_screen(_last_screen)
				toast("Dapat %d koin" % got))
			top.add_child(b)
		else:
			top.add_child(UI.coin_row(int(m["hadiah"]), 20))
		row.add_child(top)
		var bar := ProgressBar.new()
		bar.max_value = float(m["target"])
		bar.value = float(m["progres"])
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		bar.add_theme_stylebox_override("background", UI.style(Color(1, 1, 1, 0.15), 6, 0))
		bar.add_theme_stylebox_override("fill", UI.style(Color("34c759"), 6, 0))
		row.add_child(bar)
		v.add_child(row)
	return p

# ------------------------------------------------------------------ karier
func _scr_karier() -> void:
	var vs := _vs()
	var t: int = int(Data.karier.get("tingkat", 1))
	_top_bar("%s · %s" % [String(Data.TINGKAT[t - 1]["nama"]), LAPANGAN_NAMA[Data.TINGKAT[t - 1]["lapangan"]]])
	var body := HBoxContainer.new()
	body.position = Vector2(24, 104)
	body.add_theme_constant_override("separation", 16)
	_screen.add_child(body)
	var groups := VBoxContainer.new()
	groups.add_theme_constant_override("separation", 12)
	body.add_child(groups)
	for g in 2:
		groups.add_child(_tabel_grup(g))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.custom_minimum_size = Vector2(vs.x - 24 - 16 - 560 - 24, 0)
	body.add_child(right)
	right.add_child(_bagan())
	var act := UI.panel(Color(0.55, 0.04, 0.12, 0.92), 18, 16)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 10)
	act.add_child(av)
	right.add_child(act)
	var fase: String = Data.karier.get("fase", "grup")
	if Data.karier_selesai():
		var msg := {"juara": "Kamu juara! Hadiah %d koin sudah masuk." % int(Data.TINGKAT[t - 1]["hadiah"]),
			"runner": "Runner-up. Main lagi untuk merebut piala.", "gugur": "Tersingkir. Main lagi tingkat ini."}
		var ml := UI.label(String(msg.get(fase, "")), 24, Color.WHITE)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		av.add_child(ml)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		av.add_child(hb)
		if fase == "juara" and t < 5:
			var nb := UI.button("Tingkat %d: %s" % [t + 1, String(Data.TINGKAT[t]["nama"])], Color("1fa34a"), Vector2(360, 64), 22)
			nb.pressed.connect(func() -> void:
				Data.mulai_karier(t + 1)
				Data.simpan()
				_bg_venue = ""
				show_screen("karier"))
			hb.add_child(nb)
		var rb := UI.button("Main lagi tingkat ini", Color("1f7ae0"), Vector2(280, 64), 22)
		rb.pressed.connect(func() -> void:
			Data.mulai_karier(t)
			Data.simpan()
			show_screen("karier"))
		hb.add_child(rb)
	else:
		var idx := Data.laga_berikut()
		var l: Dictionary = Data.karier["laga"][idx]
		var o: int = l["b"] if l["a"] == 0 else l["a"]
		var opp := Data.tim_karier(o)
		var vsrow := HBoxContainer.new()
		vsrow.add_theme_constant_override("separation", 14)
		var l1 := Logo.new()
		l1.data = Data.tim_laga(Data.tim)
		l1.custom_minimum_size = Vector2(70, 70)
		vsrow.add_child(l1)
		vsrow.add_child(UI.label("lawan", 22, Color(1, 1, 1, 0.8)))
		var l2 := Logo.new()
		l2.data = Data.tim_laga(opp)
		l2.custom_minimum_size = Vector2(70, 70)
		vsrow.add_child(l2)
		var nm := UI.label(String(opp.get("nama", "")), 28, Color.WHITE)
		vsrow.add_child(nm)
		av.add_child(vsrow)
		av.add_child(UI.label(_karier_status(), 20, Color("ffe14a")))
		var pb := UI.button("Main", Color("c8102e"), Vector2(240, 70), 32)
		pb.pressed.connect(func() -> void: _main_karier())
		av.add_child(pb)

func _tabel_grup(g: int) -> PanelContainer:
	var p := UI.panel()
	p.custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(UI.label("Grup %s" % ["A", "B"][g], 22, Color("ffe14a")))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 18)
	v.add_child(grid)
	for h in ["Tim", "M", "S", "K", "SG", "Poin"]:
		grid.add_child(UI.label(h, 16, Color(1, 1, 1, 0.6), false))
	var rows := Data.klasemen(g)
	for k in rows.size():
		var r: Dictionary = rows[k]
		var tm := Data.tim_karier(int(r["i"]))
		var me: bool = int(r["i"]) == 0
		var col := Color("ffe14a") if me else Color.WHITE
		var nm := HBoxContainer.new()
		nm.add_theme_constant_override("separation", 8)
		var lg := Logo.new()
		lg.data = Data.tim_laga(tm)
		lg.custom_minimum_size = Vector2(28, 28)
		nm.add_child(lg)
		var name_l := UI.label(String(tm.get("nama", "")), 18, col, false)
		name_l.custom_minimum_size = Vector2(230, 0)
		name_l.clip_text = true
		nm.add_child(name_l)
		grid.add_child(nm)
		for val in [int(r["menang"]), int(r["seri"]), int(r["kalah"]), int(r["gm"]) - int(r["gk"]), int(r["poin"])]:
			grid.add_child(UI.label(str(val), 18, col, false))
	return p

func _bagan() -> PanelContainer:
	var p := UI.panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.label("Babak gugur", 22, Color("ffe14a")))
	var any := false
	for l in Data.karier["laga"]:
		if l["fase"] == "grup":
			continue
		any = true
		var txt := "%s  %s  %s" % [_nama_pendek(l["a"]), _skor_teks(l), _nama_pendek(l["b"])]
		var col := Color("ffe14a") if (l["a"] == 0 or l["b"] == 0) else Color.WHITE
		v.add_child(UI.label(("Semifinal: " if l["fase"] == "semi" else "Final: ") + txt, 20, col, false))
	if not any:
		v.add_child(UI.label("Juara dan runner-up grup lolos ke semifinal:\nA1 lawan B2, B1 lawan A2, lalu final.", 18, Color(1, 1, 1, 0.8), false))
	return p

func _nama_pendek(i) -> String:
	return String(Data.tim_karier(int(i)).get("kode", "?"))

func _skor_teks(l: Dictionary) -> String:
	if l["skor"] == null:
		return "vs"
	var s := "%d - %d" % [int(l["skor"][0]), int(l["skor"][1])]
	if l["pen"] != null:
		s += " (pen %d-%d)" % [int(l["pen"][0]), int(l["pen"][1])]
	return s

static func _beda_warna(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)

func _siapkan_lawan(me: Dictionary, opp: Dictionary) -> Dictionary:
	if _beda_warna(me["jersey"], opp["jersey"]) < 0.45:
		var alt := Color("f4f4f4") if _beda_warna(me["jersey"], Color("f4f4f4")) > 0.6 else Color("1b1b20")
		opp["jersey"] = alt
		opp["kaos"] = alt
	return opp

func _main_karier(extra := {}) -> void:
	Data.siapkan_ronde()
	var idx := Data.laga_berikut()
	if idx < 0:
		return
	var l: Dictionary = Data.karier["laga"][idx]
	var o: int = l["b"] if l["a"] == 0 else l["a"]
	var t: int = int(Data.karier["tingkat"])
	var me := Data.tim_laga(Data.tim)
	var opp := _siapkan_lawan(me, Data.tim_laga(Data.tim_karier(o)))
	var cfg := {"mode": "laga", "tim": [me, opp], "lapangan": Data.TINGKAT[t - 1]["lapangan"],
		"gugur": l["fase"] != "grup", "karier": true, "hasil_cb": _hasil_karier}
	cfg.merge(extra, true)
	start_match(cfg)

func _catat_laga(res: Dictionary) -> void:
	var st: Dictionary = res["stats"]
	for k in ["gol", "gol_jauh", "oper", "rebut"]:
		Data.catat(k, int(st.get(k, 0)))
	var s: Array = res["skor"]
	var menang: bool = s[0] > s[1] or (res["pen"] != null and res["pen"][0] > res["pen"][1])
	if menang:
		Data.catat("menang", 1)
		if s[1] == 0:
			Data.catat("nirbobol", 1)

func _judul(res: Dictionary) -> String:
	var s: Array = res["skor"]
	if s[0] > s[1] or (res["pen"] != null and res["pen"][0] > res["pen"][1]):
		return "Menang!"
	if s[0] < s[1] or res["pen"] != null:
		return "Kalah"
	return "Seri"

func _hasil_karier(res: Dictionary) -> Dictionary:
	_catat_laga(res)
	var s: Array = res["skor"]
	var koin := Data.hasil_karier(int(s[0]), int(s[1]), res["pen"])
	var baris := ["%s %d - %d %s" % [Data.tim.get("kode", ""), int(s[0]), int(s[1]), _lawan_kode()]]
	if res["pen"] != null:
		baris.append("Adu penalti %d - %d" % [int(res["pen"][0]), int(res["pen"][1])])
	match String(Data.karier.get("fase", "")):
		"semi":
			baris.append("Lolos ke semifinal")
		"final":
			baris.append("Lolos ke final")
		"juara":
			baris.append("Juara %s!" % String(Data.TINGKAT[int(Data.karier["tingkat"]) - 1]["nama"]))
		"runner":
			baris.append("Runner-up")
		"gugur":
			baris.append("Tersingkir dari turnamen")
	Data.simpan()
	return {"judul": _judul(res), "baris": baris, "koin": koin}

func _lawan_kode() -> String:
	if _match != null and _match.teams.size() > 1:
		return String(_match.teams[1].get("kode", ""))
	return ""

# ------------------------------------------------------------------ tanding cepat
func _daftar_lawan() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	for t in range(1, Data.tingkat_terbuka + 1):
		for i in 8:
			rng.seed = t * 100 + i
			out.append(Data.lawan(t, i, rng))
	return out

func _daftar_lapangan() -> Array:
	var out := ["gang"]
	if Data.tingkat_terbuka >= 3:
		out.append("gor")
	if Data.tingkat_terbuka >= 5:
		out.append("arena")
	return out

func _scr_cepat() -> void:
	_top_bar("Tanding cepat")
	var lawan := _daftar_lawan()
	var lap := _daftar_lapangan()
	_cepat["lawan"] = clampi(int(_cepat["lawan"]), 0, lawan.size() - 1)
	_cepat["lapangan"] = clampi(int(_cepat["lapangan"]), 0, lap.size() - 1)
	var p := UI.panel()
	p.position = Vector2(60, 120)
	_screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	p.add_child(v)
	var opp: Dictionary = lawan[_cepat["lawan"]]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	var me := Logo.new()
	me.data = Data.tim_laga(Data.tim)
	me.custom_minimum_size = Vector2(110, 110)
	row.add_child(me)
	row.add_child(UI.label("lawan", 26, Color(1, 1, 1, 0.8)))
	var prev = IconButton.new()
	prev.kind = "kembali"
	prev.bg = Color("3a4a6b")
	prev.custom_minimum_size = Vector2(64, 64)
	prev.pressed.connect(func() -> void:
		_cepat["lawan"] = (int(_cepat["lawan"]) - 1 + lawan.size()) % lawan.size()
		show_screen("cepat"))
	row.add_child(prev)
	var ol := Logo.new()
	ol.data = Data.tim_laga(opp)
	ol.custom_minimum_size = Vector2(110, 110)
	row.add_child(ol)
	var nxt = IconButton.new()
	nxt.kind = "oper"
	nxt.bg = Color("3a4a6b")
	nxt.custom_minimum_size = Vector2(64, 64)
	nxt.pressed.connect(func() -> void:
		_cepat["lawan"] = (int(_cepat["lawan"]) + 1) % lawan.size()
		show_screen("cepat"))
	row.add_child(nxt)
	var nv := VBoxContainer.new()
	nv.add_child(UI.label(String(opp["nama"]), 30, Color.WHITE))
	nv.add_child(UI.label("Kekuatan %d dari 100" % int(float(opp["kekuatan"]) * 100), 20, Color(1, 1, 1, 0.75)))
	row.add_child(nv)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 12)
	lrow.add_child(UI.label("Lapangan", 24, Color.WHITE))
	for i in lap.size():
		var b := UI.button(LAPANGAN_NAMA[lap[i]], Color("1f7ae0") if i == int(_cepat["lapangan"]) else Color("3a4a6b"), Vector2(200, 56), 22)
		b.pressed.connect(func() -> void:
			_cepat["lapangan"] = i
			show_screen("cepat"))
		lrow.add_child(b)
	if lap.size() < 3:
		lrow.add_child(UI.label("Lapangan lain terbuka lewat karier", 18, Color(1, 1, 1, 0.6)))
	v.add_child(lrow)
	var go := UI.button("Main", Color("c8102e"), Vector2(260, 72), 32)
	go.pressed.connect(func() -> void:
		var mine := Data.tim_laga(Data.tim)
		var o2 := _siapkan_lawan(mine, Data.tim_laga(opp))
		start_match({"mode": "laga", "tim": [mine, o2], "lapangan": lap[int(_cepat["lapangan"])], "hasil_cb": _hasil_cepat}))
	v.add_child(go)

func _main_jalanan(extra := {}) -> void:
	var lawan := _daftar_lawan()
	var mine := Data.tim_laga(Data.tim)
	var opp := _siapkan_lawan(mine, Data.tim_laga(lawan[randi() % lawan.size()]))
	var cfg := {"mode": "laga", "jalanan": true, "tim": [mine, opp], "lapangan": "jalanan", "hasil_cb": _hasil_jalanan}
	cfg.merge(extra, true)
	start_match(cfg)

func _hasil_jalanan(res: Dictionary) -> Dictionary:
	_catat_laga(res)
	var s: Array = res["skor"]
	var trik: Array = res.get("trik", [0, 0])
	var koin := 10 + int(s[0]) * 5 + int(trik[0]) * 2
	if s[0] > s[1]:
		koin += 50
	elif s[0] == s[1]:
		koin += 20
	Data.koin += koin
	Data.simpan()
	return {"judul": _judul(res), "baris": ["%s %d - %d %s" % [Data.tim.get("kode", ""), int(s[0]), int(s[1]), String(res.get("lawan_kode", ""))],
		"Gocek berhasil: %d (lawan %d)" % [int(trik[0]), int(trik[1])]], "koin": koin}

func _hasil_cepat(res: Dictionary) -> Dictionary:
	_catat_laga(res)
	var s: Array = res["skor"]
	var koin := 10 + int(s[0]) * 5
	if s[0] > s[1]:
		koin += 50
	elif s[0] == s[1]:
		koin += 20
	Data.koin += koin
	Data.simpan()
	return {"judul": _judul(res), "baris": ["%s %d - %d %s" % [Data.tim.get("kode", ""), int(s[0]), int(s[1]), _lawan_kode()]], "koin": koin}

# ------------------------------------------------------------------ latihan
func _scr_latihan() -> void:
	var vs := _vs()
	_top_bar("Latihan")
	var row := HBoxContainer.new()
	row.position = Vector2(40, 120)
	row.add_theme_constant_override("separation", 18)
	_screen.add_child(row)
	var items := [["tembak", "latihan", "Menembak", "10 tembakan, pojok gawang bernilai 2", Color("c8102e")],
		["oper", "oper", "Mengoper", "60 detik, oper ke rekan yang bercahaya", Color("1f7ae0")],
		["penalti", "bola", "Adu penalti", "5 penalti lawan kiper", Color("8a3ad6")]]
	for it in items:
		var p := UI.panel(Color(0.05, 0.08, 0.16, 0.9), 18, 16)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		p.add_child(v)
		var jenis: String = it[0]
		_card(v, it[1], it[2], it[4], Vector2(220, 150), func() -> void: _main_latihan(jenis))
		var d := UI.label(it[3], 18, Color(1, 1, 1, 0.8))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(220, 0)
		v.add_child(d)
		v.add_child(UI.label("Rekor: %d" % int(Data.rekor.get(jenis, 0)), 22, Color("ffe14a")))
		row.add_child(p)
	var mp := _misi_panel()
	if vs.x >= 1380:
		mp.position = Vector2(vs.x - 470, 120)
		mp.custom_minimum_size = Vector2(440, 0)
	else:
		mp.position = Vector2(40, 470)
		mp.custom_minimum_size = Vector2(minf(vs.x - 80, 800), 0)
	_screen.add_child(mp)

func _main_latihan(jenis: String, extra := {}) -> void:
	var me := Data.tim_laga(Data.tim)
	var gk := Data.tim_laga(Data.lawan(1, 0, RandomNumberGenerator.new()))
	gk = _siapkan_lawan(me, gk)
	var cfg := {"mode": jenis, "tim": [me, gk], "lapangan": _bg_venue if _bg_venue != "" else "gang"}
	cfg.merge(extra, true)
	cfg["hasil_cb"] = func(res: Dictionary) -> Dictionary:
		var skor: int = int(res["skor_latihan"])
		var lama: int = int(Data.rekor.get(jenis, 0))
		Data.catat("latihan_" + jenis, skor)
		var bonus := Data.rekor_latihan(jenis, skor)
		var baris := ["Skor %d" % skor]
		baris.append("Rekor baru!" if skor > lama else "Rekor %d" % lama)
		return {"judul": "Latihan selesai", "baris": baris, "koin": bonus}
	start_match(cfg)

# ------------------------------------------------------------------ tim saya
func _scr_tim() -> void:
	var vs := _vs()
	_top_bar("Tim saya")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 104)
	scroll.size = Vector2(vs.x - 48, vs.y - 120)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_screen.add_child(scroll)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	scroll.add_child(body)
	# kiri: nama, logo, warna
	var lp := UI.panel()
	body.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	lp.add_child(lv)
	var preview := Logo.new()
	preview.data = Data.tim_laga(Data.tim)
	preview.custom_minimum_size = Vector2(120, 120)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(preview)
	var nv := VBoxContainer.new()
	nv.add_child(UI.label("Nama tim", 18, Color(1, 1, 1, 0.7)))
	var nama := LineEdit.new()
	nama.text = String(Data.tim.get("nama", ""))
	nama.max_length = 20
	nama.custom_minimum_size = Vector2(320, 52)
	nama.add_theme_font_size_override("font_size", 24)
	nv.add_child(nama)
	nv.add_child(UI.label("Kode 3 huruf", 18, Color(1, 1, 1, 0.7)))
	var kode := LineEdit.new()
	kode.text = String(Data.tim.get("kode", ""))
	kode.max_length = 3
	kode.custom_minimum_size = Vector2(120, 52)
	kode.add_theme_font_size_override("font_size", 24)
	nv.add_child(kode)
	top.add_child(nv)
	lv.add_child(top)
	var refresh := func() -> void:
		preview.data = Data.tim_laga(Data.tim)
		preview.queue_redraw()
		_paint_bg()
	nama.text_changed.connect(func(t: String) -> void:
		Data.tim["nama"] = t
		Data.tim["kode"] = Data.kode_dari(t)
		kode.text = Data.tim["kode"]
		refresh.call())
	kode.text_changed.connect(func(t: String) -> void:
		Data.tim["kode"] = t.to_upper()
		refresh.call())
	# bentuk logo
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 10)
	br.add_child(UI.label("Logo", 22, Color.WHITE))
	for i in 3:
		var lb := Button.new()
		lb.custom_minimum_size = Vector2(64, 64)
		lb.focus_mode = Control.FOCUS_NONE
		lb.add_theme_stylebox_override("normal", UI.style(Color(1, 1, 1, 0.25) if int(Data.tim.get("logo_bentuk", 0)) == i else Color(1, 1, 1, 0.06), 12, 4))
		var lg := Logo.new()
		var d := Data.tim_laga(Data.tim)
		d["logo_bentuk"] = i
		d["kode"] = ""
		lg.data = d
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lg.size = Vector2(64, 64)
		lb.add_child(lg)
		lb.pressed.connect(func() -> void:
			Data.tim["logo_bentuk"] = i
			Data.simpan()
			show_screen("tim"))
		br.add_child(lb)
	lv.add_child(br)
	lv.add_child(_swatches("Warna logo", "logo_warna"))
	lv.add_child(_swatches("Jersey", "jersey"))
	lv.add_child(_swatches("Celana", "celana"))
	lv.add_child(_swatches("Kaos kaki", "kaos"))
	# kanan: pemain
	var rp := UI.panel()
	body.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rp.add_child(rv)
	rv.add_child(UI.label("Pemain", 26, Color.WHITE))
	var roster: Array = Data.tim.get("pemain", [])
	for r in 5:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var rl := UI.label(PERAN[r], 18, Color(1, 1, 1, 0.7))
		rl.custom_minimum_size = Vector2(110, 0)
		h.add_child(rl)
		var ne := LineEdit.new()
		ne.text = String(roster[r].get("nama", ""))
		ne.max_length = 14
		ne.custom_minimum_size = Vector2(220, 52)
		ne.add_theme_font_size_override("font_size", 22)
		var rr := r
		ne.text_changed.connect(func(t: String) -> void: Data.tim["pemain"][rr]["nama"] = t)
		h.add_child(ne)
		var sp := SpinBox.new()
		sp.min_value = 1
		sp.max_value = 99
		sp.value = int(roster[r].get("nomor", r + 1))
		sp.custom_minimum_size = Vector2(130, 52)
		sp.get_line_edit().add_theme_font_size_override("font_size", 22)
		sp.value_changed.connect(func(x: float) -> void: Data.tim["pemain"][rr]["nomor"] = int(x))
		h.add_child(sp)
		rv.add_child(h)
	var save := UI.button("Simpan", Color("1fa34a"), Vector2(200, 64), 26)
	save.pressed.connect(func() -> void:
		Data.simpan()
		toast("Tim tersimpan"))
	rv.add_child(save)

func _swatches(title: String, key: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var t := UI.label(title, 18, Color.WHITE)
	t.custom_minimum_size = Vector2(110, 0)
	h.add_child(t)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	h.add_child(grid)
	for i in Data.PALETTE.size():
		var hex: String = Data.PALETTE[i]
		var locked: bool = i >= Data.PALETTE_FREE and not Data.warna_terbuka.has(i)
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 44)
		b.focus_mode = Control.FOCUS_NONE
		var sb := UI.style(Color(hex), 22, 0)
		if String(Data.tim.get(key, "")) == hex:
			sb.border_color = Color.WHITE
			sb.set_border_width_all(4)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.add_theme_stylebox_override("hover", sb)
		if locked:
			b.text = "%d" % Data.COLOR_PRICE
			b.add_theme_font_size_override("font_size", 13)
			b.add_theme_color_override("font_color", Color.WHITE)
			b.add_theme_color_override("font_outline_color", Color.BLACK)
			b.add_theme_constant_override("outline_size", 4)
		b.pressed.connect(func() -> void:
			if locked:
				if Data.koin < Data.COLOR_PRICE:
					toast("Koin belum cukup, perlu %d" % Data.COLOR_PRICE)
					return
				Data.koin -= Data.COLOR_PRICE
				Data.warna_terbuka.append(i)
				toast("Warna baru terbuka")
			Data.tim[key] = hex
			if key == "jersey":
				Data.tim["kaos"] = hex
			Data.simpan()
			show_screen("tim"))
		grid.add_child(b)
	return h

# ------------------------------------------------------------------ atur
func _scr_atur() -> void:
	_top_bar("Atur")
	var panel := UI.panel()
	panel.position = Vector2(80, 120)
	_screen.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	_seg_row(v, "Bantuan bidik", ["Penuh", "Sedang", "Manual"], Settings.assist, func(i: int) -> void: Settings.assist = i)
	_seg_row(v, "Lama babak", ["2 menit", "3 menit", "5 menit"], [2, 3, 5].find(Settings.half_minutes), func(i: int) -> void: Settings.half_minutes = [2, 3, 5][i])
	_seg_row(v, "Grafis", ["Ringan", "Bagus"], Settings.quality, func(i: int) -> void: Settings.quality = i)
	_seg_row(v, "Suara", ["Nyala", "Mati"], 0 if Settings.sound else 1, func(i: int) -> void: Settings.sound = i == 0)
	_seg_row(v, "Tampilkan fps", ["Tidak", "Ya"], 1 if Settings.show_fps else 0, func(i: int) -> void: Settings.show_fps = i == 1)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var lab := UI.label("Ukuran tombol", 24, Color.WHITE)
	lab.custom_minimum_size = Vector2(230, 0)
	h.add_child(lab)
	var sl := HSlider.new()
	sl.min_value = 0.8
	sl.max_value = 1.4
	sl.step = 0.05
	sl.value = Settings.button_scale
	sl.custom_minimum_size = Vector2(380, 48)
	sl.value_changed.connect(func(x: float) -> void: Settings.button_scale = x)
	h.add_child(sl)
	v.add_child(h)
	var save := UI.button("Simpan", Color("1fa34a"), Vector2(200, 64), 26)
	save.pressed.connect(func() -> void:
		Settings.save_settings()
		toast("Pengaturan tersimpan"))
	v.add_child(save)

func _seg_row(parent: Node, title: String, options: Array, current: int, on_pick: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var lab := UI.label(title, 24, Color.WHITE)
	lab.custom_minimum_size = Vector2(230, 0)
	h.add_child(lab)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := Button.new()
		b.text = String(options[i])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(140, 56)
		b.add_theme_font_size_override("font_size", 22)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			on_pick.call(i)
			Settings.save_settings())
		h.add_child(b)
	parent.add_child(h)

# ------------------------------------------------------------------ pertandingan
func start_match(cfg: Dictionary) -> void:
	_last_cfg = cfg
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_screen = null
		_toast = null
	if _bg != null:
		_bg.queue_free()
		_bg = null
		_bg_model = null
		_bg_venue = ""
	if _match != null:
		_match.queue_free()
	var m = Match.new(cfg)
	m.keluar.connect(_on_keluar)
	add_child(m)
	_match = m

func _on_keluar(tujuan: String) -> void:
	match tujuan:
		"ulang":
			var c := _last_cfg
			if _match != null:
				_match.queue_free()
				_match = null
			start_match(c)
		"lanjut":
			show_screen("karier")
		_:
			show_screen("beranda")
