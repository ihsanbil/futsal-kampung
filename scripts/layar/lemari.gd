extends "res://scripts/layar/dasar.gd"
## Lemari piala: piala 3D di lemari kaca, rekor klub, riwayat laga, pemain hebat, dan target klub.

const Klub = preload("res://scripts/klub.gd")
const Piala3D = preload("res://scripts/piala3d.gd")
const Skuad = preload("res://scripts/skuad.gd")
const TAB := ["Lemari piala", "Target klub", "Riwayat lokal", "Pemain hebat"]
const HASIL := {"M": Color("35e0a0"), "S": Color("8fa3b5"), "K": Color("ff6a4a")}

static var _kini := 0
static var _piala := -1

func isi() -> void:
	kepala("Lemari piala", String(Data.tim.get("nama", "")))
	tab(TAB, _kini, func(i: int) -> void:
		_kini = i
		ulang())
	match _kini:
		0:
			var lk := minf(340.0, w * 0.265)
			_rekor(Rect2(TEPI, 150, lk, h - 150 - 24))
			_kaca(Rect2(TEPI + lk + 14, 150, w - TEPI * 2.0 - lk * 2.0 - 28.0, h - 150 - 24))
			_samping(Rect2(w - TEPI - lk, 150, lk, h - 150 - 24))
		1: _target()
		2: _riwayat()
		3: _hebat()
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["B", "Kembali"]])

# ------------------------------------------------------------------ kiri: rekor sepanjang masa
func _rekor(r: Rect2) -> void:
	var c: Dictionary = Data.klub["catatan"]
	var main := int(c["main"])
	var v := panel(r, "Rekor klub", {}, 0)
	var besar: Dictionary = c["besar"]
	var top := _terbanyak("gol")
	var isi_ := [
		["bola", "Laga dimainkan", str(main)],
		["piala", "Menang, seri, kalah", "%d - %d - %d" % [int(c["menang"]), int(c["seri"]), int(c["kalah"])]],
		["bintang", "Persen menang", "%d%%" % roundi(100.0 * int(c["menang"]) / maxf(1.0, main))],
		["bola", "Gol dicetak", "%d  (%.1f tiap laga)" % [int(c["gol"]), float(c["gol"]) / maxf(1.0, main)]],
		["piala", "Menang terbesar", "%d - %d  %s" % [int(besar["skor"][0]), int(besar["skor"][1]), besar["lawan"]] if not besar.is_empty() else "-"],
		["lari", "Menang beruntun", "%d laga" % int(c["runtun_maks"])],
		["baju", "Pencetak gol terbanyak", "%s, %d gol" % [top["nama"], int(top["rapor"]["gol"])] if not top.is_empty() else "-"],
		["kunci", "Tanpa kebobolan", "%d laga" % int(c["nirbobol"])]]
	for i in isi_.size():
		var b := baris(12)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.alignment = BoxContainer.ALIGNMENT_BEGIN
		var ik: Control = UI.icon(isi_[i][0], 28, UI.KUNYIT)
		ik.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(ik)
		var k := kolom(-4)
		k.alignment = BoxContainer.ALIGNMENT_CENTER
		k.add_child(tulisan(isi_[i][1], 14, UI.SAMAR))
		var n := tulisan(isi_[i][2], 19, UI.KAIN, true)
		k.add_child(n)
		pas(n, r.size.x - 90)
		b.add_child(k)
		v.add_child(b)
		if i < isi_.size() - 1:
			v.add_child(garis())

static func _terbanyak(sifat: String) -> Dictionary:
	var a: Array = (Data.tim["pemain"] as Array).filter(func(p: Dictionary) -> bool: return int(p.get("rapor", {}).get(sifat, 0)) > 0)
	a.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["rapor"][sifat]) > float(y["rapor"][sifat]))
	return {} if a.is_empty() else a[0]

# ------------------------------------------------------------------ tengah: lemari kaca
class Kaca3 extends Control:
	var alas := []          # [Rect2, dipilih]
	func _draw() -> void:
		var s := size
		var atas := 54.0
		draw_rect(Rect2(0, 0, s.x, atas), Color(0.05, 0.10, 0.15, 0.97))
		draw_rect(Rect2(0, atas, s.x, 5), Color(UI.KUNYIT, 0.75))
		# cahaya dari lampu lemari
		draw_polygon(PackedVector2Array([Vector2(8, atas + 5), Vector2(s.x - 8, atas + 5), Vector2(s.x - 8, s.y - 22), Vector2(8, s.y - 22)]), PackedColorArray([Color(0.35, 0.75, 0.95, 0.42), Color(0.35, 0.75, 0.95, 0.42), Color(0.03, 0.08, 0.13, 0.82), Color(0.03, 0.08, 0.13, 0.82)]))
		for i in 3:
			var x := s.x * (0.2 + 0.3 * i)
			draw_polygon(PackedVector2Array([Vector2(x - 22, atas + 5), Vector2(x + 22, atas + 5), Vector2(x + 90, s.y * 0.8), Vector2(x - 90, s.y * 0.8)]), PackedColorArray([Color(0.8, 0.95, 1.0, 0.22), Color(0.8, 0.95, 1.0, 0.22), Color(0.8, 0.95, 1.0, 0.0), Color(0.8, 0.95, 1.0, 0.0)]))
		for it in alas:
			var r: Rect2 = it[0]
			draw_rect(r, Color(0.05, 0.10, 0.15, 0.96))
			draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), Color("ffb25a") if it[1] else Color(UI.KUNYIT, 0.6))
			draw_rect(r, Color(UI.GARIS, 0.7), false, 1.5)
		draw_rect(Rect2(0, s.y - 22, s.x, 22), Color(0.05, 0.10, 0.15, 0.97))
		draw_rect(Rect2(0, 0, s.x, s.y), Color(UI.KUNYIT, 0.7), false, 2.0)
		for x in [8.0, s.x - 10.0]:
			draw_line(Vector2(x, atas + 5), Vector2(x, s.y - 22), Color(0.7, 0.95, 1.0, 0.35), 2.0)

func _kaca(r: Rect2) -> void:
	var piala: Dictionary = Data.klub["piala"]
	if _piala < 0:
		_piala = 4
		for i in 5:
			if int(piala.get(str(i + 1), 0)) > 0:
				_piala = i
	var k := Kaca3.new()
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(k, r.position, r.size)
	var j := tulisan("%d PIALA" % Klub.jumlah_piala(), 24, UI.KAIN, true)
	j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(j, r.position + Vector2(0, 11), Vector2(r.size.x, 34))
	# yang dipilih di tengah depan, empat lainnya di sisi
	var urut := range(5).filter(func(i: int) -> bool: return i != _piala)
	urut.insert(2, _piala)
	var x := [0.11, 0.29, 0.5, 0.71, 0.89]
	var kaki := [0.66, 0.56, 0.72, 0.56, 0.66]
	var tg := [0.40, 0.36, 0.60, 0.36, 0.40]
	for s in [1, 3, 0, 4, 2]:
		var i: int = urut[s]
		var n := int(piala.get(str(i + 1), 0))
		var lb: float = r.size.x * (0.24 if s == 2 else 0.17)
		var dasar: float = r.size.y * kaki[s]
		var tp: float = r.size.y * tg[s]
		k.alas.append([Rect2(r.size.x * x[s] - lb * 0.5, dasar, lb, r.size.y - 22 - dasar), s == 2])
		var p := Piala3D.new(i, n == 0)
		p.laju = 0.6 if s == 2 else 0.25
		taruh(p, r.position + Vector2(r.size.x * x[s] - tp * 0.5, dasar - tp * 0.945), Vector2(tp, tp))
		var t := paragraf(Data.TINGKAT[i]["nama"], 18 if s == 2 else 14, UI.KAIN if n > 0 else UI.SAMAR)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(t, r.position + Vector2(r.size.x * x[s] - lb * 0.5 + 4, dasar + 12), Vector2(lb - 8, 40))
		var q := tulisan("x%d" % n if n > 0 else "Belum", 22 if s == 2 else 16, UI.EMAS if n > 0 else UI.SAMAR, true)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(q, r.position + Vector2(r.size.x * x[s] - lb * 0.5, minf(r.size.y - 56, dasar + (62.0 if s == 2 else maxf(56.0, 14.0 + 2.5 * UI.ukuran(14))))), Vector2(lb, 28))
		if s != 2:
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.add_to_group("pilihan")
			b.pressed.connect(func() -> void:
				Suara.main("klik", 0.5)
				_piala = i
				ulang())
			taruh(b, r.position + Vector2(r.size.x * x[s] - lb * 0.5, dasar - tp), Vector2(lb, tp + 90))

# ------------------------------------------------------------------ kanan: lima laga terakhir dan target terdekat
func _samping(r: Rect2) -> void:
	var v := panel(r, "Lima laga terakhir", {}, 7)
	var d: Array = Data.klub["riwayat"]
	if d.is_empty():
		v.add_child(paragraf("Belum ada laga. Ayo main dulu.", 18))
	for i in mini(5, d.size()):
		v.add_child(_laga(d[i], 50))
	v.add_child(sela())
	v.add_child(garis())
	v.add_child(tulisan("TARGET BERIKUTNYA", 17, UI.SAMAR, true))
	var t := Klub.tonggak_dekat()
	if t.is_empty():
		v.add_child(tulisan("Semua target tercapai!", 19, UI.EMAS))
	else:
		_tonggak(v, t[0])

func _laga(l: Dictionary, tinggi: float, lengkap := false) -> Control:
	var col: Color = HASIL.get(l["hasil"], UI.SAMAR)
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(col, 0.16)
	s.border_color = Color(col, 0.65)
	s.set_border_width_all(1)
	s.set_corner_radius_all(7)
	s.content_margin_left = 10
	s.content_margin_right = 10
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size.y = tinggi
	var b := baris(10)
	p.add_child(b)
	var hr := tulisan(l["hasil"], 21, col, true)
	hr.custom_minimum_size.x = 20
	b.add_child(hr)
	b.add_child(app._logo(l["lawan"], 36))
	var k := kolom(-4)
	k.alignment = BoxContainer.ALIGNMENT_CENTER
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pen := "  (pen %d-%d)" % [int(l["pen"][0]), int(l["pen"][1])] if l.has("pen") else ""
	var a := tulisan("%d - %d  %s%s" % [int(l["skor"][0]), int(l["skor"][1]), l["lawan"].get("nama", ""), pen], 17, UI.KAIN, true)
	a.clip_text = true
	k.add_child(a)
	var c := tulisan(l["acara"], 13, UI.SAMAR)
	c.clip_text = true
	k.add_child(c)
	b.add_child(k)
	if lengkap:
		var x := tulisan({"M": "Menang", "S": "Seri", "K": "Kalah"}.get(l["hasil"], ""), 18, col)
		b.add_child(x)
	return p

func _tonggak(v: Node, t: Dictionary) -> void:
	v.add_child(tulisan(t["teks"], 20, UI.KAIN, true))
	var a := baris(10)
	var bt := batang(float(t["kini"]) / t["sasaran"], UI.DAUN if t["siap"] else UI.KUNYIT, 10)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.add_child(bt)
	a.add_child(tulisan("%d/%d" % [t["kini"], t["sasaran"]], 17, UI.SAMAR))
	v.add_child(a)
	var b := baris(10)
	b.add_child(UI.coin_row(int(t["koin"]), 20, UI.EMAS))
	b.add_child(tulisan("+%d XP" % int(t["xp"]), 17, UI.KUNYIT))
	b.add_child(sela())
	if t["siap"]:
		var u := UI.button("Ambil", UI.KUNYIT, Vector2(110, 46), 19)
		u.pressed.connect(func() -> void:
			var h := Klub.ambil_tonggak(int(t["i"]))
			if not h.is_empty():
				Suara.main("naik", 0.8)
				app.toast("Dapat %d koin dan %d XP" % [int(h["koin"]), int(h["xp"])])
			ulang())
		b.add_child(u)
	v.add_child(b)

# ------------------------------------------------------------------ tab lain
func _target() -> void:
	var lb := (w - TEPI * 2.0 - 28.0) / 3.0
	var tg := (h - 150.0 - 24.0 - 14.0) / 2.0
	for i in Klub.TONGGAK.size():
		var t := Klub.tonggak(i)
		var r := Rect2(TEPI + (i % 3) * (lb + 14.0), 150 + (i / 3) * (tg + 14.0), lb, tg)
		var v := panel(r, "", {"tepi": UI.KUNYIT, "tebal": 2.5} if t.get("siap", false) else {}, 10)
		var a := baris(4)
		var n: int = Klub.TONGGAK[i][2].size()
		for k in n:
			a.add_child(UI.icon("bintang", 26, UI.EMAS if k < int(Data.klub["tonggak"].get(Klub.TONGGAK[i][0], 0)) else UI.GARIS))
		v.add_child(a)
		var ik: Control = UI.icon(["bola", "piala", "kunci", "main", "lari", "piala"][i], 72, Color(UI.KUNYIT, 0.55))
		ik.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(ik)
		if t.is_empty():
			v.add_child(tulisan("Semua tercapai!", 21, UI.EMAS, true))
		else:
			_tonggak(v, t)

func _gulung(r: Rect2) -> VBoxContainer:
	var v := panel(r, "", {}, 0)
	var g := ScrollContainer.new()
	g.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(g)
	var k := kolom(7)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(k)
	return k

func _riwayat() -> void:
	var k := _gulung(Rect2(TEPI, 150, w - TEPI * 2.0, h - 150 - 24))
	var d: Array = Data.klub["riwayat"]
	if d.is_empty():
		k.add_child(tulisan("Belum ada laga", 20, UI.SAMAR))
	for l in d:
		k.add_child(_laga(l, 56, true))

func _hebat() -> void:
	var tl := Data.tim_laga(Data.tim)
	var juara := []
	for it in [["gol", "Gol terbanyak", "%d gol"], ["umpan", "Umpan terbanyak", "%d umpan"], ["terbaik", "Pemain terbaik laga", "%d kali"]]:
		juara.append([it, _terbanyak(it[0])])
	var lb := minf(420.0, w * 0.34)
	var tg := (h - 150.0 - 24.0 - 28.0) / 3.0
	for i in 3:
		var p: Dictionary = juara[i][1]
		var v := panel(Rect2(TEPI, 150 + i * (tg + 14.0), lb, tg), "", {}, 4)
		var a := baris(14)
		a.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(a)
		var u := tg - 44.0
		if not p.is_empty():
			var f: Control = app._wajah(tl, Data.tim["pemain"].find(p), u)
			f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			a.add_child(f)
		var k := kolom(0)
		k.alignment = BoxContainer.ALIGNMENT_CENTER
		k.add_child(tulisan(juara[i][0][1], 16, UI.SAMAR))
		k.add_child(tulisan(p.get("nama", "Belum ada"), 25, UI.KAIN if not p.is_empty() else UI.SAMAR, true))
		if not p.is_empty():
			k.add_child(tulisan(String(juara[i][0][2]) % int(p["rapor"][juara[i][0][0]]), 20, UI.EMAS))
		a.add_child(k)
	var g := _gulung(Rect2(TEPI + lb + 14, 150, w - TEPI * 2.0 - lb - 14, h - 150 - 24))
	var kolom_ := [["Laga", "laga", 66], ["Gol", "gol", 56], ["Umpan", "umpan", 76], ["Nilai", "nilai", 66]]
	var kep := baris(10)
	kep.add_child(sela())
	for c in kolom_:
		kep.add_child(_sel(c[0], c[2], 15, UI.SAMAR))
	g.add_child(kep)
	var urut: Array = range(Data.tim["pemain"].size())
	urut.sort_custom(func(a: int, b: int) -> bool: return int(Data.tim["pemain"][a].get("rapor", {}).get("laga", 0)) > int(Data.tim["pemain"][b].get("rapor", {}).get("laga", 0)))
	for i in urut:
		var p: Dictionary = Data.tim["pemain"][i]
		var rp: Dictionary = p.get("rapor", {})
		var n := int(rp.get("laga", 0))
		var b := baris(10)
		b.add_child(app._wajah(tl, i, 44))
		var nm := tulisan("%d  %s" % [int(p["nomor"]), p["nama"]], 19)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		b.add_child(nm)
		for c in kolom_:
			b.add_child(_sel("-" if n == 0 else ("%.1f" % (float(rp["nilai"]) / n) if c[1] == "nilai" else str(int(rp[c[1]]))), c[2], 19, UI.KUNYIT if c[1] == "nilai" else UI.KAIN))
		g.add_child(b)

func _sel(t: String, lebar: float, ukuran: int, col: Color) -> Label:
	var l := tulisan(t, ukuran, col, ukuran > 16)
	l.custom_minimum_size.x = lebar
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
