extends "res://scripts/layar/dasar.gd"
## Turnamen: laga berikutnya, sasaran, bagan, klasemen, dan pencetak gol.

const Klub = preload("res://scripts/klub.gd")
const Piala3D = preload("res://scripts/piala3d.gd")
const FASE := {"grup": "Fase grup", "semi": "Semifinal", "final": "Final"}
static var _kini := 0

func isi() -> void:
	var k: Dictionary = Data.karier
	var t := int(k["tingkat"])
	kepala("Turnamen", String(Data.TINGKAT[t - 1]["nama"]), null, "jalan" if app._dari_jalan else "beranda")
	tab(["Bagan", "Klasemen", "Pencetak gol", "Pilih piala"], _kini, func(i: int) -> void:
		_kini = i
		ulang())
	_berikut(Rect2(TEPI, 150, 352, 300))
	_target(Rect2(TEPI, 462, 352, h - 462 - 52), t)
	var r := Rect2(TEPI + 366, 150, w - TEPI * 2.0 - 366, h - 150 - 52)
	match _kini:
		0: _bagan(r, t)
		1: _klasemen(r)
		2: _orang(r)
		3: _pilih(r, t)
	_catatan_kaki()
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["B", "Kembali"]])

# ------------------------------------------------------------------ kiri
func _berikut(r: Rect2) -> void:
	if Data.karier_selesai():
		_selesai(r)
		return
	var l: Dictionary = Data.karier["laga"][Data.laga_berikut()]
	var lawan: Dictionary = app._lawan_karier()
	var v := panel(r, "Laga berikutnya", {}, 7)
	var b := baris(6)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	for x in [Data.tim, null, lawan]:
		if x == null:
			var vs := tulisan("VS", 34, UI.KUNYIT, true)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.add_child(vs)
			continue
		var c := kolom(2)
		c.custom_minimum_size.x = 134
		var lg: Control = app._logo(Data.tim_laga(x), 78)
		lg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(lg)
		var n := tulisan(String(x["nama"]).to_upper(), 18, UI.KAIN, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pas(n, 134)
		c.add_child(n)
		b.add_child(c)
	v.add_child(b)
	var tempat: String = {"gang": "Gang kampung", "gang_malam": "Gang kampung malam", "gor": "GOR kecamatan", "arena": "Arena nasional"}.get(Data.TINGKAT[int(Data.karier["tingkat"]) - 1]["lapangan"], "")
	var k := tulisan("%s, %s" % [FASE[l["fase"]] + (" laga %d" % int(l["ronde"]) if l["fase"] == "grup" else ""), tempat], 17, UI.SAMAR)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(k)
	var g := String(lawan.get("gaya", ""))
	if Data.GAYA.has(g):
		var s := tulisan(String(Data.GAYA[g]["nama"]), 17, UI.CABAI)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
	v.add_child(sela())
	v.add_child(tombol_utama("Main", "", func() -> void: app.buka_vs("karier"), 66.0))

func _selesai(r: Rect2) -> void:
	var t := int(Data.karier["tingkat"])
	var fase := String(Data.karier["fase"])
	var v := panel(r, {"juara": "Juara!", "runner": "Juara dua", "gugur": "Tersingkir"}[fase], {"tepi": UI.EMAS, "tebal": 2.0} if fase == "juara" else {}, 8)
	v.add_child(paragraf({"juara": "Pialanya sudah masuk lemari.", "runner": "Tinggal selangkah. Coba rebut lagi pialanya.", "gugur": "Benahi susunan dan latih timmu, lalu coba lagi."}[fase], 18))
	v.add_child(sela())
	if t < 5 and Data.tingkat_terbuka > t:
		v.add_child(tombol_utama("Lanjut", String(Data.TINGKAT[t]["nama"]), _mulai.bind(t + 1), 74.0))
	var u := UI.button("Main lagi piala ini", Color.WHITE, Vector2(0, 52), 19)
	u.pressed.connect(_mulai.bind(t))
	v.add_child(u)

func _mulai(t: int) -> void:
	Data.mulai_karier(t)
	Data.simpan()
	_kini = 0
	ulang()

func _target(r: Rect2, t: int) -> void:
	var v := panel(r, "Sasaran", {}, 5)
	for x in Klub.target(t):
		var n := mini(Klub.maju_target(Data.karier, x[0]), x[2])
		var b := baris(8)
		var beres: bool = n >= x[2]
		var l := tulisan(x[1], 17, UI.DAUN if beres else UI.KAIN)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(l)
		b.add_child(tulisan("Tercapai" if beres else "%d/%d" % [n, x[2]], 16, UI.DAUN if beres else UI.SAMAR))
		v.add_child(b)
		v.add_child(batang(float(n) / x[2], UI.DAUN if beres else UI.KUNYIT, 5))
	v.add_child(sela())
	var h_: Array = Klub.hadiah_target(t)
	var c := baris(10)
	c.add_child(tulisan("Tiap sasaran", 16, UI.SAMAR))
	c.add_child(sela())
	c.add_child(tulisan("+%d XP" % h_[0], 17, UI.KUNYIT))
	c.add_child(UI.coin_row(h_[1], 17, UI.EMAS))
	v.add_child(c)

# ------------------------------------------------------------------ bagan
class Bagan extends Control:
	const L = preload("res://scripts/logo.gd")
	var app
	var kotak := []            # [Rect2, tim (-1 kosong), nilai, sorot, redup]
	var garis := []            # [dari, ke, terang]
	var judul := []            # [posisi, tulisan]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in kotak:
			if k[1] >= 0:
				var lg: Control = app._logo(Data.tim_laga(Data.tim_karier(k[1])), 30)
				lg.position = k[0].position + Vector2(9, (k[0].size.y - 30) * 0.5)
				if k[4]:
					lg.modulate.a = 0.45
				add_child(lg)
	func _draw() -> void:
		for g in garis:
			var x: float = (g[0].x + g[1].x) * 0.5
			var p := PackedVector2Array([g[0], Vector2(x, g[0].y), Vector2(x, g[1].y), g[1]])
			draw_polyline(p, UI.KUNYIT if g[2] else Color(UI.GARIS, 0.9), 3.0 if g[2] else 1.5, true)
		for j in judul:
			draw_string(UI.badan(700), j[0], j[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.SAMAR)
		for k in kotak:
			var r: Rect2 = k[0]
			var g := Kaca.buat({"sudut": [6.0, 6.0, 6.0, 6.0], "tepi": UI.KUNYIT if k[3] else UI.GARIS, "tebal": 2.0 if k[3] else 1.2, "atas": Color(0.05, 0.2, 0.3, 0.95) if k[3] else Color(0.07, 0.12, 0.18, 0.92), "bawah": Color(0.04, 0.12, 0.19, 0.95), "pijar": 5.0 if k[3] else 0.0})
			draw_style_box(g, r)
			var a := 0.45 if k[4] else 1.0
			var nm: String = "Menunggu" if k[1] < 0 else String(Data.tim_karier(k[1]).get("nama", ""))
			draw_string(UI.badan(700 if k[1] >= 0 else 500), Vector2(r.position.x + (47 if k[1] >= 0 else 14), r.get_center().y + 6), nm, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 95, 17, Color(UI.KAIN if k[1] >= 0 else UI.SAMAR, a))
			draw_string(UI.JUDUL, Vector2(r.end.x - 48, r.get_center().y + 7), k[2], HORIZONTAL_ALIGNMENT_RIGHT, 36, 20, Color(UI.KAIN, a))

func _bagan(r: Rect2, t: int) -> void:
	panel(r, "Bagan turnamen")
	var b := Bagan.new()
	b.app = app
	var kx := r.position.x + 18
	var lebar := clampf((r.size.x - 834.0) / 320.0, 0.0, 1.0)      # HP panjang: bagannya melebar
	var lk := lerpf(262.0, 310.0, lebar)
	var fase: String = Data.karier["fase"]
	var semi: Array = Data.karier["laga"].filter(func(l: Dictionary) -> bool: return l["fase"] == "semi")
	var fin: Array = Data.karier["laga"].filter(func(l: Dictionary) -> bool: return l["fase"] == "final")
	var tb := (r.size.y - 94.0) / 2.0
	var tk := minf(40.0, (tb - 34.0) / 4.0 - 5.0)
	var tengah := [[], []]
	for g in 2:
		var y := r.position.y + 48 + g * (tb + 10.0)
		b.judul.append([Vector2(kx, y + 15), "GRUP %s" % ["A", "B"][g]])
		var baris_: Array = Data.klasemen(g)
		for i in 4:
			var o: Dictionary = baris_[i]
			var kt := Rect2(kx, y + 24 + i * (tk + 5.0), lk, tk)
			b.kotak.append([kt, int(o["i"]), str(int(o["poin"])), int(o["i"]) == 0, fase != "grup" and i > 1])
			tengah[g].append([int(o["i"]), kt.get_center().y])
	var sx := kx + lk + lerpf(62.0, 84.0, lebar)
	var ls := lerpf(236.0, 280.0, lebar)
	var yf := r.position.y + 30.0 + r.size.y * 0.5
	var ys := []
	for s in 2:
		var y: float = r.position.y + 48 + s * (tb + 10.0) + tb * 0.5 - 24.0
		b.judul.append([Vector2(sx, y - 9), "SEMIFINAL"])
		var l = semi[s] if s < semi.size() else null
		for x in 2:
			var kt := Rect2(sx, y + x * (tk + 5.0), ls, tk)
			var i: int = -1 if l == null else int(l[["a", "b"][x]])
			var kalah: bool = l != null and l["skor"] != null and Data.pemenang(l) != i
			b.kotak.append([kt, i, _skor(l, x), i == 0, kalah])
			# garis dari grup asalnya
			for g in 2:
				for q in tengah[g]:
					if q[0] == i:
						b.garis.append([Vector2(kx + lk, q[1]), Vector2(sx, kt.get_center().y), i == 0])
			if l == null:
				var g2 := s if x == 0 else 1 - s
				b.garis.append([Vector2(kx + lk, tengah[g2][x][1]), Vector2(sx, kt.get_center().y), false])
		ys.append(y + tk + 2.5)
	var fx := sx + ls + lerpf(56.0, 84.0, lebar)
	var lf := minf(330.0, r.end.x - 18.0 - fx)
	b.judul.append([Vector2(fx, yf - 9), "FINAL"])
	for x in 2:
		var kt := Rect2(fx, yf + x * (tk + 5.0), lf, tk)
		var l = fin[0] if not fin.is_empty() else null
		var i := -1 if l == null else int(l[["a", "b"][x]])
		b.kotak.append([kt, i, _skor(l, x), i == 0, l != null and l["skor"] != null and Data.pemenang(l) != i])
		b.garis.append([Vector2(sx + ls, ys[x]), Vector2(fx, kt.get_center().y), i == 0])
	var pl := Piala3D.new(t - 1)
	var ty := yf - 40.0 - r.position.y
	taruh(pl, Vector2(fx + lf * 0.5 - ty * 0.45, r.position.y + 8), Vector2(ty * 0.9, ty))
	taruh(b, Vector2.ZERO, Vector2(w, h))
	var hd := baris(8)
	hd.add_child(tulisan("Hadiah juara", 17, UI.SAMAR))
	hd.add_child(UI.coin_row(int(Data.TINGKAT[t - 1]["hadiah"]), 19, UI.EMAS))
	taruh(hd, Vector2(fx, yf + tk * 2.0 + 14.0))
	var v := kolom(2)
	for o in Klub.teratas(Data.karier, "gol", 3):
		var x := baris(8)
		x.add_child(app._logo(Data.tim_laga(Data.tim_karier(int(o["tim"]))), 24))
		var n := tulisan(String(o["nama"]), 17, UI.KUNYIT if int(o["tim"]) == 0 else UI.KAIN)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		x.add_child(n)
		x.add_child(tulisan("%d gol" % int(o["gol"]), 17, UI.SAMAR))
		v.add_child(x)
	taruh(v, Vector2(fx, yf + tk * 2.0 + 48.0), Vector2(lf, 0))

func _skor(l, x: int) -> String:
	if l == null or l["skor"] == null:
		return ""
	return str(int(l["skor"][x])) + ("(%d)" % int(l["pen"][x]) if l["pen"] != null else "")

# ------------------------------------------------------------------ klasemen
func _klasemen(r: Rect2) -> void:
	var tg := (r.size.y - 12.0) / 2.0
	for g in 2:
		var v := panel(Rect2(r.position + Vector2(0, g * (tg + 12.0)), Vector2(r.size.x, tg)), "", {}, 4)
		var kp := _garis_klasemen(["Grup %s" % ["A", "B"][g], "Main", "M", "S", "K", "Gol", "Selisih", "Poin"], UI.SAMAR, -1)
		v.add_child(kp)
		v.add_child(garis())
		var n := 0
		for o in Data.klasemen(g):
			var sl := int(o["gm"]) - int(o["gk"])
			v.add_child(_garis_klasemen(["", o["main"], o["menang"], o["seri"], o["kalah"], "%d-%d" % [int(o["gm"]), int(o["gk"])], ("+%d" % sl) if sl > 0 else str(sl), o["poin"]], UI.KAIN, int(o["i"]), n < 2))
			n += 1
		if g == 0:
			v.add_child(sela())
			v.add_child(tulisan("Dua teratas lolos ke semifinal", 16, UI.DAUN))

func _garis_klasemen(isi_: Array, col: Color, tim: int, lolos := false) -> Control:
	var b := baris(0)
	var kiri := baris(10)
	kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tim >= 0:
		var tanda := ColorRect.new()
		tanda.color = UI.DAUN if lolos else Color(0, 0, 0, 0)
		tanda.custom_minimum_size = Vector2(4, 34)
		kiri.add_child(tanda)
		var t := Data.tim_karier(tim)
		kiri.add_child(app._logo(Data.tim_laga(t), 32))
		kiri.add_child(tulisan(String(t["nama"]), 19, UI.KUNYIT if tim == 0 else UI.KAIN))
	else:
		kiri.add_child(tulisan(String(isi_[0]).to_upper(), 20, UI.KAIN, true))
	b.add_child(kiri)
	for i in range(1, isi_.size()):
		var x = isi_[i]
		var l := tulisan(str(int(x)) if x is float else str(x), 20 if i == 7 and tim >= 0 else 17, UI.KUNYIT if tim == 0 else col)
		l.custom_minimum_size.x = 74 if i >= 5 else 54
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
	return b

# ------------------------------------------------------------------ pencetak gol
func _orang(r: Rect2) -> void:
	var lb := (r.size.x - 12.0) / 2.0
	for s in 2:
		var v := panel(Rect2(r.position + Vector2(s * (lb + 12.0), 0), Vector2(lb, r.size.y)), ["Pencetak gol", "Pemberi umpan"][s], {}, 8)
		var d := Klub.teratas(Data.karier, ["gol", "umpan"][s], 7)
		if d.is_empty():
			v.add_child(paragraf("Belum ada. Mainkan laga pertamamu.", 18))
		for i in d.size():
			var o: Dictionary = d[i]
			var tm := Data.tim_karier(int(o["tim"]))
			var b := baris(10)
			var n := tulisan(str(i + 1), 20, UI.EMAS if i == 0 else UI.SAMAR, true)
			n.custom_minimum_size.x = 22
			b.add_child(n)
			b.add_child(app._logo(Data.tim_laga(tm), 34))
			var k := kolom(-3)
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			k.add_child(tulisan("%d  %s" % [int(o["nomor"]), o["nama"]], 19, UI.KUNYIT if int(o["tim"]) == 0 else UI.KAIN))
			k.add_child(tulisan(String(tm["nama"]), 15, UI.SAMAR))
			b.add_child(k)
			b.add_child(tulisan(str(int(o[["gol", "umpan"][s]])), 26, UI.KAIN, true))
			v.add_child(b)
			v.add_child(garis())

# ------------------------------------------------------------------ pilih piala
func _pilih(r: Rect2, kini: int) -> void:
	var lb := (r.size.x - 40.0) / 5.0
	for i in 5:
		var buka: bool = i + 1 <= Data.tingkat_terbuka
		var v := panel(Rect2(r.position + Vector2(i * (lb + 10.0), 0), Vector2(lb, r.size.y)), "", {"tepi": UI.KUNYIT, "tebal": 2.5} if i + 1 == kini else {}, 6)
		var p := Piala3D.new(i, not buka)
		p.custom_minimum_size = Vector2(0, r.size.y * 0.46)
		p.laju = 0.5 if i + 1 == kini else 0.25
		v.add_child(p)
		var n := tulisan(String(Data.TINGKAT[i]["nama"]).to_upper(), 19, UI.KAIN if buka else UI.SAMAR, true)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.custom_minimum_size.y = 50
		v.add_child(n)
		var c := UI.coin_row(int(Data.TINGKAT[i]["hadiah"]), 19, UI.EMAS)
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(c)
		var d := int(Data.klub["piala"].get(str(i + 1), 0))
		var j := tulisan("Diraih %d kali" % d if d > 0 else ("Belum diraih" if buka else "Juarai yang sebelumnya"), 16, UI.DAUN if d > 0 else UI.SAMAR)
		j.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(j)
		v.add_child(sela())
		if i + 1 == kini and not Data.karier_selesai():
			var s := tulisan("Sedang jalan", 17, UI.KUNYIT)
			s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(s)
		elif buka:
			var b := UI.button("Mulai", UI.KUNYIT, Vector2(0, 50), 19)
			b.pressed.connect(func() -> void:
				if Data.karier_selesai():
					_mulai(i + 1)
				else:
					tanya("Tinggalkan turnamen sekarang?", "Hasil %s akan hilang." % Data.TINGKAT[kini - 1]["nama"], "Mulai baru", _mulai.bind(i + 1)))
			v.add_child(b)

func _catatan_kaki() -> void:
	var b := baris(6)
	b.add_child(tulisan("5 laga terakhir", 16, UI.SAMAR))
	var r: Array = Data.klub["riwayat"]
	if r.is_empty():
		b.add_child(tulisan("belum ada", 16, UI.SAMAR))
	for i in range(mini(5, r.size()) - 1, -1, -1):
		var hs := String(r[i]["hasil"])
		b.add_child(tulisan(hs, 19, {"M": UI.DAUN, "S": UI.EMAS, "K": UI.CABAI}[hs], true))
	add_child(b)
	b.reset_size()
	b.position = Vector2(w - TEPI - b.get_combined_minimum_size().x, h - 40)
