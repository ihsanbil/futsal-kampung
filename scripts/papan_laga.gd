extends "res://scripts/layar/dasar.gd"
## Papan di atas lapangan selama laga: jeda, turun minum, dan hasil akhir. Skor di atas, statistik di kiri,
## pergantian pemain atau pemain terbaik di tengah, tombol dan hadiah di kanan.

const Jalan = preload("res://scripts/jalan.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Potret = preload("res://scripts/potret.gd")
const Panggung = preload("res://scripts/panggung.gd")
const Piala = preload("res://scripts/piala.gd")
const Latihan = preload("res://scripts/latihan.gd")
const Bagikan = preload("res://scripts/bagikan.gd")
const LayarLatihan = preload("res://scripts/layar/latihan.gd")
const STAT := [["Tembakan (ke gawang)", "tembak", "ke_gawang"], ["Operan sampai", "oper_sampai", "oper"], ["Gocekan berhasil", "kecele", ""], ["Rebutan", "rebut_semua", ""],
	["Penyelamatan", "tepis_semua", ""], ["Tendangan sudut", "sudut", ""], ["Pelanggaran", "langgar", ""], ["Kartu kuning (merah)", "kuning", "merah"]]

var m                          # match.gd
var jenis := "jeda"            # jeda, turun, hasil
var info := {}                 # hasil: judul, baris, koin, xp, bintang dari main.gd
var tab_hasil := 0
var _tim := 0                  # tim yang sedang diatur pergantiannya
var _pilih := -1               # pemain yang sudah diketuk, menunggu pasangannya
var _tengah_: Control
var _kanan_: Control
var _kabar: Label
var _bagikan: Control
var _panggung_
var _waktu := 0.0
var _hitung := []              # [panggilan, mulai, lama]: angka dan bilah yang naik pelan

class Skor extends Control:
	var tim := []
	var tengah := "0 - 0"
	var atas := ""
	var bawah := ""
	func _draw() -> void:
		var r := Rect2(0, 30, size.x, 74)
		var g = Kaca.buat({"tepi": UI.KUNYIT, "tepi2": UI.CABAI, "tebal": 2.5, "pijar": 7.0, "miring": -22.0, "atas": Color(0.06, 0.13, 0.21, 0.95), "bawah": Color(0.05, 0.09, 0.15, 0.95), "sudut": [4.0, 4.0, 4.0, 4.0]})
		var c := size.x * 0.5
		if atas != "":
			var lb := maxf(240.0, UI.JUDUL.get_string_size(atas, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 60)
			draw_style_box(Kaca.buat({"miring": 14.0, "tepi": UI.KUNYIT, "atas": Color(0.05, 0.16, 0.24, 0.95), "bawah": Color(0.06, 0.13, 0.21, 0.95), "sudut": [4.0, 4.0, 0.0, 0.0]}), Rect2(c - lb * 0.5, 0, lb, 32))
			draw_string(UI.JUDUL, Vector2(c - lb * 0.5, 24), atas, HORIZONTAL_ALIGNMENT_CENTER, lb, 21, UI.KUNYIT)
		draw_style_box(g, r)
		var y := r.position.y + 50
		draw_string(UI.JUDUL, Vector2(c - 90, y + 4), tengah, HORIZONTAL_ALIGNMENT_CENTER, 180, 46, UI.KAIN)
		for s in 2:
			var t: Dictionary = tim[s]
			var lx := 58.0 if s == 0 else size.x - 58.0
			Logo.draw_logo(self, Vector2(lx, r.get_center().y), 66.0, t)
			var lb := c - 100.0 - 108.0
			var n := String(t["nama"]).to_upper()
			var sz := 30
			while sz > 15 and UI.JUDUL.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > lb:
				sz -= 1
			draw_string(UI.JUDUL, Vector2(104.0 if s == 0 else c + 100.0, y - 2), n, HORIZONTAL_ALIGNMENT_RIGHT if s == 0 else HORIZONTAL_ALIGNMENT_LEFT, lb, sz, UI.KAIN)
		if bawah != "":
			draw_string(UI.badan(600), Vector2(-120, 128), bawah, HORIZONTAL_ALIGNMENT_CENTER, size.x + 240, 16, Color(UI.KAIN, 0.85))

class Banding extends Control:
	var kiri := 0.0
	var kanan := 0.0
	func _draw() -> void:
		var n := kiri + kanan
		var u := kiri / n if n > 0.0 else 0.5
		var x := clampf(u * size.x, 6.0, size.x - 6.0)
		draw_rect(Rect2(0, 0, x - 1.5, size.y), UI.KUNYIT)
		draw_rect(Rect2(x + 1.5, 0, size.x - x - 1.5, size.y), UI.CABAI)

class Orang extends Button:
	var papan
	var i := 0
	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		add_to_group("pilihan")
		var t: Dictionary = papan.m.teams[papan._tim]
		var p: Dictionary = t["pemain"][i]
		var ini: bool = papan._pilih == i
		var saran: bool = papan._saran().has(i)
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			var g = Kaca.buat({"sudut": [7.0, 7.0, 7.0, 7.0], "atas": Color(0.07, 0.15, 0.23, 0.95), "bawah": Color(0.04, 0.09, 0.15, 0.95)})
			if ini or saran:
				g.tepi = UI.KUNYIT if ini else UI.DAUN
				g.tebal = 2.0
				g.pijar = 6.0 if ini else 0.0
			add_theme_stylebox_override(k, g)
		var f := Potret.new()
		f.bulat = false
		f.latar = Color(0, 0, 0, 0)
		f.tepi = Color(0, 0, 0, 0)
		f.position = Vector2(4, 4)
		f.size = Vector2(size.y - 8, size.y - 8)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.pasang(papan._kit(papan._tim, i), int(p.get("wajah", papan.m._benih(papan._tim, i))))
		add_child(f)
		pressed.connect(func() -> void: papan._ketuk(i))
	func _draw() -> void:
		var p: Dictionary = papan.m.teams[papan._tim]["pemain"][i]
		var peran: int = i if i < 5 else int(p["posisi"])
		var x := size.y + 2
		draw_string(UI.badan(700), Vector2(x, 23), "%d  %s" % [int(p["nomor"]), p["nama"]], HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 44, 16, UI.KAIN)
		draw_string(UI.JUDUL, Vector2(size.x - 44, 27), str(Skuad.nilai(p, peran)), HORIZONTAL_ALIGNMENT_CENTER, 40, 23, UI.KAIN)
		var s: float = papan.m.segar[papan._tim][i]
		var col: Color = UI.DAUN if s > 0.6 else (UI.EMAS if s > 0.35 else UI.CABAI)
		if papan.m.kartu != null and (papan.m.kartu.kena_merah(papan._tim, i) or papan.m.kartu.kena_kuning(papan._tim, i)):
			draw_rect(Rect2(size.x - 58, 7, 11, 16), Color(0.04, 0.06, 0.10, 0.8))
			draw_rect(Rect2(size.x - 57, 8, 9, 14), Color("e0182d") if papan.m.kartu.kena_merah(papan._tim, i) else Color("ffd21a"))
		draw_string(UI.badan(600), Vector2(x, 42), Skuad.PERAN[int(p["posisi"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.SAMAR)
		var lb := size.x - x - 54.0
		var y := size.y - 13.0
		var n := 16
		for k in n:
			draw_rect(Rect2(x + lb * k / n, y, lb / n - 2.0, 7), col if float(k) / n < s else Color(UI.GARIS, 0.4))
		draw_string(UI.badan(700), Vector2(size.x - 48, y + 9), "%d%%" % roundi(s * 100), HORIZONTAL_ALIGNMENT_CENTER, 46, 14, col)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = get_viewport_rect().size
	w = size.x
	h = size.y
	_tim = m.timku
	_susun()
	UI.masuk([_tengah_, _kanan_].filter(func(c) -> bool: return c != null), Vector2(0, 40))

func _susun() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_panggung_ = null
	_hitung.clear()
	_tengah_ = null
	_kanan_ = null
	var lt := ColorRect.new()
	lt.color = Color(0.01, 0.03, 0.06, 0.55 if jenis == "hasil" else 0.72)
	lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(lt, Vector2.ZERO, size)
	var laga: bool = m.mode == "laga"
	var y := 176.0
	if laga:
		var s := Skor.new()
		s.tim = m.teams
		s.tengah = "%d - %d" % [m.score[0], m.score[1]]
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.atas = {"jeda": "JEDA", "turun": "TURUN MINUM", "hasil": String(info.get("judul", "Selesai")).to_upper().trim_suffix("!")}[jenis]
		s.bawah = _pencetak()
		if m.pen_kicks[0] > 0:
			s.bawah = "Adu penalti %d - %d%s" % [m.pen[0], m.pen[1], "     " + s.bawah if s.bawah != "" else ""]
		var ls := minf(860.0, w - 160.0)
		taruh(s, Vector2((w - ls) * 0.5, 22), Vector2(ls, 134))
	else:
		var j := tulisan(String(Latihan.JENIS.get(m.mode, {}).get("nama", {"tutorial": "Belajar main", "santai": "Main bebas"}.get(m.mode, "Latihan"))).to_upper(), 44, UI.KAIN, true)
		taruh(j, Vector2(0, 60), Vector2(w, 60))
		j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var x := maxf(TEPI, (w - 1440.0) * 0.5)
	var lk := 344.0
	var tinggi := h - y - 28.0
	var lt_ := w - x * 2.0 - lk * 2.0 - 32.0
	if laga and jenis == "hasil" and not info.has("baris_latihan"):
		_stat(Rect2(x, y, lk, tinggi))
		_tengah_ = _hasil_tengah(Rect2(x + lk + 16, y, lt_, tinggi)) if m.satu == null or tab_hasil == 1 else _aku(Rect2(x + lk + 16, y, lt_, tinggi))
		_kanan_ = _hadiah(Rect2(w - x - lk, y, lk, tinggi))
	elif laga and m.jar == "":
		_stat(Rect2(x, y, lk, tinggi))
		_tengah_ = _ganti(Rect2(x + lk + 16, y, lt_, tinggi)) if m.satu == null else _aku(Rect2(x + lk + 16, y, lt_, tinggi))
		_kanan_ = _menu(Rect2(w - x - lk, y, lk, tinggi))
	elif jenis == "hasil":
		_tengah_ = _hadiah(Rect2((w - 480) * 0.5, y, 480, 0))
	else:
		_tengah_ = _menu(Rect2((w - lk) * 0.5, y, lk, 0))
	_kabar = tulisan("", 19, UI.EMAS)
	_kabar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(_kabar, Vector2(0, h - 28), Vector2(w, 26))

func kabari(t: String) -> void:
	if _kabar != null:
		_kabar.text = t

func _pencetak() -> String:
	var dua := []
	for t in 2:
		var urut := []
		var kapan := {}
		for g in m.daftar_gol:
			if g[0] == t:
				if not kapan.has(g[1]):
					kapan[g[1]] = []
					urut.append(g[1])
				kapan[g[1]].append("%d'" % int(g[2]))
		dua.append("   ".join(urut.map(func(n: String) -> String: return "%s %s" % [n, " ".join(kapan[n])])))
	return "     |     ".join(dua.filter(func(x: String) -> bool: return x != ""))

# ------------------------------------------------------------------ statistik
func _angka_stat(k: String, t: int) -> int:
	var c: Dictionary = m.catatan
	match k:
		"rebut_semua":
			var n := 0
			for j in ["rebut_bersih", "rebut_colek", "sapu_bersih", "intersep", "blok", "bahu_menang"]:
				n += int(c.get(j, [0, 0])[t])
			return n
		"tepis_semua":
			return int(c.get("tepis", [0, 0])[t]) + int(c.get("sambar", [0, 0])[t])
	return int(c.get(k, [0, 0])[t])

func _stat(r: Rect2) -> void:
	var v := panel(r, "", {}, 0)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	var a := baris(8)
	for s in 2:
		var l := Logo.new()
		l.data = m.teams[s]
		l.custom_minimum_size = Vector2(38, 38)
		a.add_child(l)
		if s == 0:
			var j := tulisan("STATISTIK" if jenis != "turun" else "BABAK PERTAMA", 21, UI.KAIN, true)
			j.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			a.add_child(j)
	v.add_child(a)
	var n: float = maxf(0.01, m.kuasa[0] + m.kuasa[1])
	var k0 := roundi(m.kuasa[0] / n * 100.0) if m.kuasa[0] + m.kuasa[1] > 1.0 else 50
	_baris_stat(v, "Penguasaan bola", k0, 100 - k0, "%d%%" % k0, "%d%%" % (100 - k0))
	for s in STAT:
		var x := [_angka_stat(s[1], 0), _angka_stat(s[1], 1)]
		var t := [str(x[0]), str(x[1])]
		if s[1] == "tembak":
			for i in 2:
				t[i] = "%d (%d)" % [x[i], mini(x[i], _angka_stat(s[2], i))]
		elif s[1] == "kuning":
			for i in 2:
				t[i] = "%d (%d)" % [x[i], _angka_stat("merah", i)]
		elif s[1] == "oper_sampai":
			for i in 2:
				x[i] = roundi(100.0 * minf(1.0, float(x[i]) / maxf(1.0, _angka_stat("oper", i))))
				t[i] = "%d%%" % x[i]
		_baris_stat(v, s[0], x[0], x[1], t[0], t[1])

func _baris_stat(v: Control, nama: String, a: float, b: float, ta: String, tb: String) -> void:
	var k := kolom(1)
	k.size_flags_vertical = Control.SIZE_EXPAND_FILL
	k.alignment = BoxContainer.ALIGNMENT_CENTER
	var j := tulisan(nama, 15, UI.SAMAR)
	j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.add_child(j)
	var h_ := baris(10)
	for i in 2:
		var l := tulisan(ta if i == 0 else tb, 20, UI.KAIN, true)
		l.custom_minimum_size.x = 62
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		h_.add_child(l)
		if i == 0:
			var g := Banding.new()
			g.kiri = a
			g.kanan = b
			g.custom_minimum_size = Vector2(0, 7)
			g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h_.add_child(g)
	k.add_child(h_)
	v.add_child(k)

# ------------------------------------------------------------------ ganti pemain
func _kit(t: int, i: int) -> Dictionary:
	var d: Dictionary = m.teams[t]
	var gk: bool = i == 0 or (i >= 5 and int(d["pemain"][i].get("posisi", 4)) == 0)
	return preload("res://scripts/rupa.gd").seragam(d, i, gk)

## Pasangan yang disarankan: yang paling lelah dan cadangan terbaik untuk tempatnya.
func _saran() -> Array:
	var r := -1
	for i in range(1, 5):
		if m.role_of(_tim, i) != null and m.segar[_tim][i] < 0.72 and (r < 0 or m.segar[_tim][i] < m.segar[_tim][r]):
			r = i
	if r < 0:
		return []
	var j: int = m.saran_ganti(_tim, r)
	return [r, j] if j >= 0 and m.segar[_tim][j] > m.segar[_tim][r] + 0.15 else []

func _ganti(r: Rect2) -> Control:
	var v := panel(r, "", {}, 8)
	var a := baris(8)
	a.add_child(tulisan("GANTI PEMAIN", 21, UI.KAIN, true))
	a.add_child(sela())
	if m.berdua and m.tim2 != m.timku:
		for i in 2:
			var b := UI.button("P%d" % (i + 1), [UI.KUNYIT, UI.CABAI][i] if [m.timku, m.tim2][i] == _tim else Color.WHITE, Vector2(58, 44), 17)
			b.pressed.connect(func() -> void:
				_tim = [m.timku, m.tim2][i]
				_pilih = -1
				_susun())
			a.add_child(b)
	v.add_child(a)
	var dua := baris(12)
	dua.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(dua)
	var saran := _saran()
	var tinggi := (r.size.y - 28.0 - 48.0 - 30.0 - 26.0 - 4 * 6.0) / 5.0
	for s in 2:
		var k := kolom(6)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.add_child(tulisan(["Di lapangan", "Cadangan"][s], 15, UI.SAMAR))
		for i in 5:
			if s * 5 + i >= (m.teams[_tim]["pemain"] as Array).size():
				break
			var o := Orang.new()
			o.papan = self
			o.i = s * 5 + i
			o.custom_minimum_size = Vector2(0, minf(66.0, tinggi))
			o.size = Vector2((r.size.x - 48) * 0.5, minf(66.0, tinggi))
			o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			k.add_child(o)
		dua.add_child(k)
	var teks := "Ketuk satu pemain, lalu penggantinya."
	if _pilih >= 0:
		teks = "Sekarang ketuk %s." % ("penggantinya" if _pilih < 5 else "yang keluar")
	elif not saran.is_empty():
		var d: Array = m.teams[_tim]["pemain"]
		teks = "%s sudah lelah. Saran: ganti dengan %s." % [d[saran[0]]["nama"], d[saran[1]]["nama"]]
	v.add_child(tulisan(teks, 16, UI.DAUN if not saran.is_empty() and _pilih < 0 else UI.SAMAR))
	return v.get_parent()

func _ketuk(i: int) -> void:
	Suara.main("klik", 0.5)
	if _pilih < 0 or _pilih == i:
		_pilih = -1 if _pilih == i else i
	else:
		var d: Array = m.teams[_tim]["pemain"]
		var merah := [i, _pilih].filter(func(x: int) -> bool: return m.kartu != null and m.kartu.kena_merah(_tim, x))
		if not merah.is_empty():
			_pilih = -1
			_susun()
			kabari("%s kena kartu merah, tidak boleh main lagi" % d[merah[0]]["nama"])
			return
		var bawa = m.ball.holder
		if jenis == "jeda" and bawa != null and bawa.team == _tim and bawa.role in [i, _pilih]:
			_pilih = -1
			_susun()
			kabari("%s sedang membawa bola" % bawa.nama)
			return
		if (int(d[i].get("posisi", 4)) == 0) != (int(d[_pilih].get("posisi", 4)) == 0) and mini(i, _pilih) < 5:
			_pilih = i
			_susun()
			kabari("Kiper hanya bisa ditukar dengan kiper")
			return
		m.tukar_urutan(_tim, i, _pilih)
		Suara.main("peluit", 0.25)
		_pilih = -1
	_susun()

# ------------------------------------------------------------------ tombol
func _menu(r: Rect2) -> Control:
	var v := panel(r, "", {}, 9)
	var isi_ := []
	if m.jar != "":
		v.add_child(tulisan("Laga tetap berjalan", 17, UI.SAMAR))
	v.add_child(tombol_utama("Lanjut" if jenis != "turun" else "Mulai babak 2", "", m.lanjutkan, 72))
	if m.jar == "":
		# Kecepatan bisa diganti di tengah laga, lalu tekan Lanjut untuk langsung merasakan pasnya.
		v.add_child(tulisan("Kecepatan permainan", 16, UI.SAMAR))
		var kb := baris(6)
		for i in 5:
			var t := UI.button(["-2", "-1", "0", "+1", "+2"][i], UI.KUNYIT if Settings.kecepatan == i - 2 else Color.WHITE, Vector2(0, 50), 19)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.pressed.connect(func() -> void:
				m.atur_kecepatan(i - 2)
				_susun())
			kb.add_child(t)
		v.add_child(kb)
	if m.mode == "laga" and m.jar == "" and m.satu == null:
		isi_.append(["Taktik", m._atur_taktik])
	if jenis == "turun" and m.jar != "tamu" and m.ulangan != null and m.ulangan.simpanan.size() > 0:
		isi_.append(["Tayangan ulang gol", m.putar_semua])
	isi_.append_array([["Kamera", m._atur_kamera], ["Letak tombol", m._atur_tombol]])
	if m.jar == "" and jenis == "jeda" and m.satu == null:
		isi_.append(["Mulai ulang", m._restart])
	for it in isi_:
		var b := UI.button(it[0], Color.WHITE, Vector2(0, 50), 19)
		b.pressed.connect(it[1])
		v.add_child(b)
	v.add_child(sela())
	var k := UI.button("Keluar", UI.CABAI, Vector2(0, 50), 19)
	k.pressed.connect(m._quit)
	v.add_child(k)
	return v.get_parent()

# ------------------------------------------------------------------ karier pemain
## Penampilanmu di laga ini: nilai, hitungan, dan tugas pelatih.
func _aku(r: Rect2) -> Control:
	var akar := Control.new()
	akar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(akar, Vector2.ZERO, size)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"tepi": UI.KUNYIT, "tebal": 2.0, "pijar": 5.0, "sudut": [16.0, 16.0, 16.0, 16.0]}).isian(18, 14))
	p.position = r.position
	p.custom_minimum_size = r.size
	p.size = r.size
	akar.add_child(p)
	var v := kolom(8)
	p.add_child(v)
	if jenis == "hasil":
		var t := baris(8)
		for i in 2:
			var b := UI.button(["Penampilanmu", "Nilai pemain"][i], UI.KUNYIT if i == 0 else Color.WHITE, Vector2(160, 44), 17)
			b.pressed.connect(func() -> void:
				tab_hasil = i
				_susun())
			t.add_child(b)
		v.add_child(t)
	var o = m.satu.aku
	v.add_child(sela(0, r.size.y * (0.05 if jenis == "hasil" else 0.02)))
	v.add_child(tulisan(m.teams[0]["nama"], 17, UI.SAMAR))
	v.add_child(tulisan("%d  %s" % [o.number, String(o.nama).to_upper()], 34, UI.KAIN, true))
	v.add_child(tulisan(Skuad.PERAN[o.role], 18, UI.KUNYIT))
	var nb := baris(12)
	var kn := PanelContainer.new()
	var n: float = m.satu.nilai()
	kn.add_theme_stylebox_override("panel", Kaca.buat({"tepi": UI.DAUN if n >= 7.0 else UI.KUNYIT, "tebal": 2.5, "pijar": 7.0}).isian(16, 4))
	var angka := tulisan("%.1f" % n, 44, UI.KAIN, true)
	kn.add_child(angka)
	if jenis == "hasil":
		_hitung.append([func(u: float) -> void: angka.text = "%.1f" % lerpf(5.0, n, u), 0.2, 0.8])
	nb.add_child(kn)
	nb.add_child(tulisan("nilai", 20, UI.SAMAR))
	v.add_child(nb)
	v.add_child(sela(0, 4))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 8)
	for it in [["gol", "Gol"], ["umpan_gol", "Umpan gol"], ["ke_gawang", "Tembakan"], ["oper", "Operan"], ["kecele", "Gocekan"], ["rebut", "Rebutan"]]:
		var k := kolom(-3)
		k.add_child(tulisan(str(m.rapor.berapa(o, it[0])), 26, UI.KAIN, true))
		k.add_child(tulisan(it[1], 14, UI.SAMAR))
		g.add_child(k)
	v.add_child(g)
	v.add_child(sela())
	if not m.satu.tugas.is_empty():
		var maju: int = m.satu.maju()
		var sasaran := int(m.satu.tugas["sasaran"])
		v.add_child(tulisan("Tugas dari pelatih", 15, UI.SAMAR))
		var b := baris(10)
		b.add_child(tulisan(m.satu.Legenda.teks_tugas(m.satu.tugas), 20, UI.DAUN if maju >= sasaran else UI.KAIN))
		b.add_child(tulisan("Selesai" if maju >= sasaran else ("Belum" if jenis == "hasil" and sasaran == 1 else "%d/%d" % [maju, sasaran]), 18, UI.DAUN if maju >= sasaran else UI.SAMAR))
		v.add_child(b)
	# kamu berdiri di kanan panel
	_panggung_ = Panggung.new()
	akar.add_child(_panggung_)
	_panggung_.ukur(size, Vector2(get_window().size))
	var gb := TextureRect.new()
	gb.texture = _panggung_.get_texture()
	gb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gb.size = size
	gb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	akar.add_child(gb)
	var tg := minf(r.size.y * 1.04, r.size.x * 0.98)
	_panggung_.pajang(0, o.kit, o.benih, Vector2(r.end.x - tg * 0.27, r.end.y - 10), tg, -14.0, "g/pinggang", false)
	return akar

# ------------------------------------------------------------------ hasil akhir
func _hasil_tengah(r: Rect2) -> Control:
	var akar := Control.new()
	akar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(akar, Vector2.ZERO, size)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"tepi": UI.KUNYIT, "tebal": 2.0, "pijar": 5.0, "sudut": [16.0, 16.0, 16.0, 16.0]}).isian(18, 14))
	p.position = r.position
	p.custom_minimum_size = r.size
	p.size = r.size
	akar.add_child(p)
	var v := kolom(8)
	p.add_child(v)
	if m.nilai_akhir.is_empty():
		return akar
	var t := baris(8)
	for i in 2:
		var b := UI.button(["Pemain terbaik" if m.satu == null else "Penampilanmu", "Nilai pemain"][i], UI.KUNYIT if i == tab_hasil else Color.WHITE, Vector2(160, 44), 17)
		b.pressed.connect(func() -> void:
			tab_hasil = i
			_susun())
		t.add_child(b)
	v.add_child(t)
	if tab_hasil == 1:
		_daftar_nilai(v)
		return akar
	var baik = m.semua[m.nilai_akhir[1]]
	var x: Array = m.nilai_akhir[0][m.nilai_akhir[1]]
	v.add_child(sela(0, r.size.y * 0.10))
	v.add_child(tulisan(m.teams[baik.team]["nama"], 17, UI.SAMAR))
	v.add_child(tulisan("%d  %s" % [baik.number, String(baik.nama).to_upper()], 34, UI.KAIN, true))
	v.add_child(tulisan(Skuad.PERAN[baik.role], 18, UI.KUNYIT))
	var nb := baris(12)
	var kn := PanelContainer.new()
	kn.add_theme_stylebox_override("panel", Kaca.buat({"tepi": UI.KUNYIT, "tebal": 2.5, "pijar": 7.0}).isian(16, 4))
	var angka := tulisan("%.1f" % x[0], 44, UI.KAIN, true)
	kn.add_child(angka)
	_hitung.append([func(u: float) -> void: angka.text = "%.1f" % lerpf(5.0, x[0], u), 0.2, 0.8])
	nb.add_child(kn)
	nb.add_child(tulisan("nilai", 20, UI.SAMAR))
	v.add_child(nb)
	v.add_child(sela(0, 4))
	var ds := baris(20)
	var isi_ := [[x[1], "Gol"], [x[2], "Umpan"]]
	for it in [["kecele", "Gocekan"], ["rebut", "Rebutan"], ["tepis", "Tepisan"]]:
		var n: int = m.rapor.berapa(baik, it[0])
		if n > 0 and isi_.size() < 4:
			isi_.append([n, it[1]])
	for it in isi_:
		var k := kolom(-2)
		var a := tulisan(str(it[0]), 27, UI.KAIN, true)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(a)
		k.add_child(tulisan(it[1], 14, UI.SAMAR))
		ds.add_child(k)
	v.add_child(ds)
	# pemain terbaik memegang piala, berdiri di kanan panel
	_panggung_ = Panggung.new()
	akar.add_child(_panggung_)
	_panggung_.ukur(size, Vector2(get_window().size))
	var g := TextureRect.new()
	g.texture = _panggung_.get_texture()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.size = size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	akar.add_child(g)
	var tg := minf(r.size.y * 1.10, r.size.x * 0.98)
	var badan: Node3D = _panggung_.pajang(0, baik.kit, baik.benih, Vector2(r.end.x - tg * 0.24, r.end.y - 8), tg, -14.0, "g/pinggang", false)
	var pl := Piala.buat(4)
	badan.add_child(pl)
	pl.scale = Vector3.ONE * 0.62
	pl.position = Vector3(-0.62, 0, 0.28)
	Piala.langit(_panggung_.lingkungan)
	return akar

func _daftar_nilai(v: Control) -> void:
	var dua := baris(18)
	dua.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for t in 2:
		var k := kolom(4)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.add_child(tulisan(m.teams[t]["nama"], 17, [UI.KUNYIT, UI.CABAI][t]))
		for it in m.nilai_tim(t):
			var b := baris(6)
			var n := tulisan("%d  %s" % [it["nomor"], it["nama"]], 18)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.clip_text = true
			b.add_child(n)
			var ket := []
			if it["gol"] > 0:
				ket.append("%d gol" % it["gol"])
			if it["umpan"] > 0:
				ket.append("%d umpan" % it["umpan"])
			b.add_child(tulisan(" ".join(ket), 14, UI.SAMAR))
			var a := tulisan("%.1f" % it["nilai"], 23, UI.DAUN if it["nilai"] >= 7.0 else (UI.CABAI if it["nilai"] < 5.5 else UI.KAIN), true)
			a.custom_minimum_size.x = 48
			a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.add_child(a)
			k.add_child(b)
		dua.add_child(k)
	v.add_child(dua)

func _hadiah(r: Rect2) -> Control:
	var v := panel(r, "Hadiah" if m.mode == "laga" else "", {}, 9)
	if info.has("huruf"):
		var a := baris(16)
		a.alignment = BoxContainer.ALIGNMENT_CENTER
		var l := LayarLatihan.Lencana.new()
		l.huruf = info["huruf"]
		l.custom_minimum_size = Vector2(120, 120)
		a.add_child(l)
		var p := tulisan("0", 50, UI.KAIN, true)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.custom_minimum_size.x = 130
		var n: int = info["poin"]
		_hitung.append([func(u: float) -> void: p.text = str(roundi(n * u)), 0.2, 0.9])
		a.add_child(p)
		v.add_child(a)
	var isi_: Array = info.get("baris", [])
	for i in range(0 if m.mode != "laga" else 1, isi_.size()):
		if String(isi_[i]).begins_with("Adu penalti"):
			continue
		var l := paragraf(isi_[i], 20 if m.mode != "laga" else 19, UI.EMAS)
		v.add_child(l)
	if info.has("xp"):
		_xp(v, info["xp"])
	if info.has("legenda"):
		_kepercayaan(v, info["legenda"])
	if info.has("melatih"):
		_pengurus(v, info["melatih"])
	if info.has("klubku"):
		_kas(v, info["klubku"])
	if int(info.get("koin", 0)) > 0:
		var b := baris(10)
		var kn := UI.coin_row(0, 30, UI.EMAS)
		var jml: int = info["koin"]
		var lb: Label = kn.find_children("*", "Label", true, false)[0] if not kn.find_children("*", "Label", true, false).is_empty() else null
		if lb != null:
			_hitung.append([func(u: float) -> void: lb.text = "+%d" % roundi(jml * u), 0.5, 0.9])
		b.add_child(kn)
		b.add_child(tulisan("koin", 18, UI.SAMAR))
		v.add_child(b)
	if info.has("bintang"):
		# it = [syarat, bintang dimiliki babak ini, baru didapat di laga ini]
		for it in info["bintang"]:
			var b := baris(10)
			b.add_child(UI.icon("bintang", 34, UI.EMAS if it[1] else UI.GARIS))
			b.add_child(paragraf(it[0], 17, UI.KAIN if it[1] else UI.SAMAR))
			if it.size() > 2 and bool(it[2]):
				b.add_child(tulisan("baru", 15, UI.EMAS, true))
			v.add_child(b)
	if int(info.get("runtun", 0)) > 1:
		var b := PanelContainer.new()
		b.add_theme_stylebox_override("panel", Kaca.buat({"atas": Color(UI.EMAS, 0.10), "bawah": Color(UI.EMAS, 0.20), "tepi": Color(UI.EMAS, 0.6)}).isian(12, 6))
		b.add_child(tulisan("Menang %d kali beruntun" % info["runtun"], 18, UI.EMAS))
		v.add_child(b)
	v.add_child(sela())
	var ada_gol: bool = m.ulangan != null and m.ulangan.simpanan.size() > 0
	if ada_gol and m.jar != "tamu":
		var u := UI.button("Tayangan ulang gol", Color.WHITE, Vector2(0, 46), 18)
		u.pressed.connect(m.putar_semua)
		v.add_child(u)
	if m.mode == "laga":
		var u := UI.button("Bagikan video gol" if ada_gol and Bagikan.Cuplikan.bisa() else "Bagikan gambar", Color.WHITE, Vector2(0, 46), 18)
		u.pressed.connect(bagikan)
		v.add_child(u)
	var karier := bool(m.cfg.get("karier", false))
	if not karier and m.jar != "tamu" and m.kursi.is_empty():
		var u := UI.button("Main lagi", Color.WHITE, Vector2(0, 46), 18)
		u.pressed.connect(m._restart)
		v.add_child(u)
	v.add_child(tombol_utama("Lanjut" if m.kursi.is_empty() else "Kembali ke ruang", "Berikutnya: " + Jalan.nama_berikut() if m.cfg.get("kembali", "") == "jalan" else "", m._lanjut, 66))
	return v.get_parent()

## Layar gambar gol dan skor. Isi papan disembunyikan dulu supaya stik hanya memilih tombol di layar itu.
func bagikan() -> void:
	if _bagikan != null:
		return
	var lain := get_children().filter(func(c: Node) -> bool: return c is Control and c.visible)
	for c in lain:
		c.visible = false
	_bagikan = Bagikan.new()
	_bagikan.m = m
	_bagikan.tutup.connect(func() -> void:
		_bagikan.queue_free()
		_bagikan = null
		for c in lain:
			c.visible = true)
	add_child(_bagikan)

## Karier pemain: kepercayaan pelatih sebelum dan sesudah laga, lalu poin latihan.
func _kepercayaan(v: Control, x: Dictionary) -> void:
	var L = m.satu.Legenda
	var naik: bool = int(x["status"]) > int(x["status0"])
	var a := baris(6)
	a.add_child(tulisan("Kepercayaan pelatih", 17, UI.SAMAR))
	a.add_child(sela())
	var st := tulisan(L.STATUS[int(x["status0"])], 19, UI.KAIN, true)
	a.add_child(st)
	v.add_child(a)
	var b := batang(float(x["percaya0"]) / 100.0, UI.DAUN if float(x["percaya"]) >= float(x["percaya0"]) else UI.CABAI, 12)
	v.add_child(b)
	_hitung.append([func(u: float) -> void:
		b.value = lerpf(float(x["percaya0"]), float(x["percaya"]), u) / 100.0
		if u >= 1.0:
			st.text = L.STATUS[int(x["status"])]
			if naik:
				st.add_theme_color_override("font_color", UI.DAUN), 0.4, 1.2])
	var c := baris(6)
	c.add_child(tulisan("Poin latihan", 17, UI.SAMAR))
	c.add_child(sela())
	c.add_child(tulisan("+%d" % int(x["poin"]), 24, UI.KUNYIT, true))
	v.add_child(c)
	if x.has("gaji"):
		var d := baris(6)
		d.add_child(tulisan("Gaji", 17, UI.SAMAR))
		d.add_child(sela())
		d.add_child(tulisan("+%d koin" % int(x["gaji"]), 21, UI.KUNYIT, true))
		if int(x.get("nama", 0)) != 0:
			d.add_child(tulisan("   Nama %+d" % int(x["nama"]), 21, UI.DAUN if int(x["nama"]) > 0 else UI.CABAI, true))
		v.add_child(d)

## Laga sebagai pelatih atau asisten: seberapa percaya pengurusnya, gaji, Nama, dan akhir musim.
func _pengurus(v: Control, x: Dictionary) -> void:
	var a := baris(6)
	a.add_child(tulisan("Pelatih kepala percaya" if m.pinggir.asisten else "Pengurus percaya", 17, UI.SAMAR))
	a.add_child(sela())
	var n := tulisan(str(roundi(float(x["percaya0"]))), 21, UI.KAIN, true)
	a.add_child(n)
	v.add_child(a)
	var b := batang(float(x["percaya0"]) / 100.0, UI.DAUN if float(x["percaya"]) >= float(x["percaya0"]) else UI.CABAI, 12)
	v.add_child(b)
	_hitung.append([func(u: float) -> void:
		b.value = lerpf(float(x["percaya0"]), float(x["percaya"]), u) / 100.0
		n.text = str(roundi(b.value * 100.0)), 0.4, 1.2])
	for d in [["Gaji", "+%d koin" % int(x["gaji"]), UI.KUNYIT], ["Nama", "%+d" % int(x["nama"]), UI.DAUN if int(x["nama"]) >= 0 else UI.CABAI]]:
		if d[0] == "Nama" and int(x["nama"]) == 0:
			continue
		var c := baris(6)
		c.add_child(tulisan(d[0], 17, UI.SAMAR))
		c.add_child(sela())
		c.add_child(tulisan(d[1], 21, d[2], true))
		v.add_child(c)
	if x.get("dipecat", false):
		v.add_child(tulisan("Pengurus mencari pelatih lain", 19, UI.CABAI))
	elif x.has("musim"):
		v.add_child(tulisan("Juara %s!" % x["liga"] if x["juara"] else "Musim selesai di peringkat %d" % int(x["musim"]), 20, UI.EMAS, true))

## Laga klub sendiri: penonton, uang masuk, uang keluar.
func _kas(v: Control, x: Dictionary) -> void:
	var isi_ := []
	if x["kandang"]:
		isi_.append(["penonton", "%d penonton" % int(x["penonton"]), int(x["karcis"])])
	if int(x["sponsor"]) > 0:
		isi_.append(["spanduk", "Sponsor", int(x["sponsor"]) + int(x["bonus"])])
	if int(x["hadiah"]) > 0:
		isi_.append(["piala", "Hadiah peringkat %d" % int(x["musim"]), int(x["hadiah"])])
	isi_.append(["baju", "Upah tim", -int(x["upah"]) - int(x["pelatih"])])
	for d in isi_:
		var c := baris(10)
		c.add_child(lambang(d[0], 22, UI.SAMAR))
		c.add_child(tulisan(d[1], 18, UI.KAIN))
		c.add_child(sela())
		c.add_child(tulisan("%+d" % d[2], 20, UI.DAUN if d[2] > 0 else UI.CABAI, true))
		v.add_child(c)
	v.add_child(garis())
	var b := baris(10)
	b.add_child(tulisan("Kas klub", 18, UI.SAMAR))
	b.add_child(sela())
	var n := tulisan("+0", 28, UI.KUNYIT if int(x["bersih"]) >= 0 else UI.CABAI, true)
	b.add_child(n)
	v.add_child(b)
	_hitung.append([func(u: float) -> void: n.text = "%+d koin" % roundi(int(x["bersih"]) * u), 0.4, 1.2])
	if x.has("musim"):
		v.add_child(tulisan("Juara %s!" % x["liga"] if int(x["musim"]) == 1 else "Musim selesai di peringkat %d" % int(x["musim"]), 20, UI.EMAS, true))
	elif not (x["pergi"] as Array).is_empty():
		v.add_child(tulisan("Spanduk %s diturunkan" % preload("res://scripts/klubku.gd").SPONSOR[x["pergi"][0]]["nama"], 17, UI.CABAI))
	elif x.get("nunggak", false):
		v.add_child(tulisan("Upah belum lunas. Warga mulai membicarakan.", 17, UI.CABAI))

func _xp(v: Control, x: Dictionary) -> void:
	var naik: bool = int(x["level1"]) > int(x["level0"])
	var a := baris(6)
	var kiri := tulisan("Level %d" % int(x["level0"]), 21, UI.KAIN, true)
	a.add_child(kiri)
	a.add_child(sela())
	a.add_child(tulisan("+%d XP" % int(x["dapat"]), 19, UI.KUNYIT))
	v.add_child(a)
	var b := batang(float(x["isi0"]), UI.KUNYIT, 12)
	v.add_child(b)
	var sudah := [false]
	_hitung.append([func(u: float) -> void:
		if not naik:
			b.value = lerpf(x["isi0"], x["isi1"], u)
		elif u < 0.5:
			b.value = lerpf(x["isi0"], 1.0, u * 2.0)
		else:
			b.value = lerpf(0.0, x["isi1"], u * 2.0 - 1.0)
			if not sudah[0]:
				sudah[0] = true
				kiri.text = "Naik ke level %d!" % int(x["level1"])
				kiri.add_theme_color_override("font_color", UI.EMAS)
				Suara.main("naik", 1.0), 0.4, 1.2])
	if naik:
		var isi_: Array = (x["terbuka"] as Array).duplicate()
		isi_.append("+%d koin" % int(x["koin"]))
		v.add_child(paragraf("   ".join(isi_), 16, UI.DAUN))

func _process(dt: float) -> void:
	super(dt)
	_waktu += dt
	for i in range(_hitung.size() - 1, -1, -1):
		var it: Array = _hitung[i]
		var u := clampf((_waktu - it[1]) / it[2], 0.0, 1.0)
		it[0].call(1.0 - pow(1.0 - u, 2.0))
		if u >= 1.0:
			_hitung.remove_at(i)

## Sekali ketuk di mana saja: semua angka langsung sampai.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_waktu += 9.0
