extends Control
## Layar pelatih di pinggir lapangan: empat teriakan, lima pemain dengan tenaganya, tempo, time-out, dan pertanyaan singkat.
## Digambar dengan alat hud.gd dan disentuh lewat hud.gd juga, jadi berjalan dan menekan bisa bersamaan. Aturannya di pinggir.gd.

const UI = preload("res://scripts/ui.gd")
const Ikon = preload("res://scripts/icons.gd")
const Potret = preload("res://scripts/potret.gd")
const Pemain = preload("res://scripts/player.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Melatih = preload("res://scripts/melatih.gd")
## Letaknya sama dengan empat tombol muka stik: atas, kanan, bawah, kiri.
const LETAK := {"tekan": Vector2(0, -1), "mundur": Vector2(1, 0), "sabar": Vector2(0, 1), "tembak": Vector2(-1, 0)}
const HURUF := {"tekan": ["Y", "L"], "mundur": ["B", "I"], "sabar": ["A", "K"], "tembak": ["X", "J"]}
const PERAN_TOMBOL := {"tekan": 4, "tembak": 2, "mundur": 3, "sabar": 1}      # saat memilih siapa yang diganti: bentuknya seperti formasi

var p                              # pinggir.gd
var pilih := -1                    # pemain yang kartunya terbuka
var memilih := false               # memilih yang diganti dengan stik atau papan ketik
var _foto := {}
var _t := 0.0
var _kilat := 0.0
var _kejap := {}                   # tombol -> sisa detik tampak tertekan
var _daerah := []                  # [Rect2, perintah], dihitung waktu menggambar
var _masuk := 0.0                  # papan time-out dan pertanyaan meluncur masuk

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func tampil() -> bool:
	return p.m.hud.visible and p.m.state in ["play", "ambil", "setpiece", "kickoff", "timeout"]

func _process(dt: float) -> void:
	var nyata := dt / maxf(0.2, Engine.time_scale)
	_kilat = maxf(0.0, _kilat - nyata)
	for k in _kejap.keys():
		_kejap[k] -= nyata
		if _kejap[k] <= 0.0:
			_kejap.erase(k)
	var ada: bool = not p.tanya.is_empty() or p.m.state == "timeout" and p.m.state_t >= 0.0
	_masuk = move_toward(_masuk, 1.0, nyata * 5.0) if ada else 0.0
	if not p.ganti.is_empty():
		pilih = -1
	if visible != tampil():
		visible = tampil()
	if size != p.m.hud.size:
		size = p.m.hud.size
	_t += nyata
	if _t > 0.04:
		_t = 0.0
		queue_redraw()

func kilat() -> void:
	_kilat = 0.7

func buka_ganti(n: int) -> void:
	memilih = n >= 0 and p.ganti.is_empty()
	pilih = -1
	Suara.main("klik", 0.4)

func pilih_tombol(a: String) -> void:
	memilih = false
	var r: int = PERAN_TOMBOL[a]
	p.minta_ganti(r, p.m.saran_ganti(0, r))

func ketuk_pidato(i: int) -> void:
	if i >= 0 and i < p.PIDATO.size() and p.m.state_t > 0.5:
		p.pilih_pidato(p.PIDATO.keys()[i])

## Dipanggil hud.gd saat layar disentuh. true: sentuhannya untuk papan ini.
func sentuh(di: Vector2) -> bool:
	if not visible:
		return false
	for i in range(_daerah.size() - 1, -1, -1):
		var d: Array = _daerah[i]
		if (d[0] as Rect2).has_point(di):
			_jalankan(d[1])
			return true
	if pilih >= 0 or memilih:
		pilih = -1
		memilih = false
	return false

func _jalankan(a: Array) -> void:
	_kejap[str(a)] = 0.16
	match a[0]:
		"teriak":
			if not p.tanya.is_empty() and p.m.hud.pakai_pad():
				return
			p.teriak(a[1])
		"cepat":
			p.alih_cepat()
		"waktu":
			p.minta_waktu()
		"orang":
			pilih = -1 if pilih == a[1] else a[1]
			memilih = false
			Suara.main("klik", 0.4)
		"masuk":
			p.minta_ganti(pilih, a[1])
			pilih = -1
		"jawab":
			p.jawab(a[1])
		"pidato":
			ketuk_pidato(a[1])

# ------------------------------------------------------------------ gambar
func _draw() -> void:
	var h = p.m.hud
	h._ci = self
	_daerah.clear()
	var kk: float = h.k()
	if p.m.state == "timeout":
		if p.m.state_t > 0.5:
			_pidato(h, kk)
	else:
		_aku(h, kk)
		_teriakan(h, kk)
		_atas(h, kk)
		_deret(h, kk)
		if not p.tanya.is_empty():
			_pertanyaan(h, kk)
	h._ci = h

## Panah kecil di atas kepalamu: di pinggir lapangan ada lebih dari satu orang.
func _aku(h, kk: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or p.orang == null:
		return
	var di: Vector3 = p.orang.get_global_transform_interpolated().origin + Vector3(0, 2.05, 0)
	if cam.is_position_behind(di):
		return
	var c := cam.unproject_position(di) + Vector2(0, -3.0 * absf(sin(Time.get_ticks_msec() * 0.003))) * kk
	for b in [[13.0, UI.TINTA], [9.5, UI.KUNYIT]]:
		var r: float = b[0] * kk
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(0, r * 0.7)]), b[1])

func _tanda_tombol(h, a: String, c: Vector2, r: float) -> void:
	if h.pakai_pad():
		Pad.lambang(self, HURUF[a][0], c, r)
	elif h.pakai_ketik():
		h._kotak(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Color("e9edf3"), r * 0.4, 0)
		h._tengah(HURUF[a][1], c, int(r * 1.3), Color("141a24"))

func _teriakan(h, kk: float) -> void:
	var o := size - Vector2(178, 176) * kk
	for a: String in LETAK:
		var c: Vector2 = o + (LETAK[a] as Vector2) * 90.0 * kk
		var r := 52.0 * kk
		var d: Dictionary = p.PERINTAH[a]
		var ini: bool = p.perintah == a
		var tekan: bool = _kejap.has(str(["teriak", a]))
		h._kaca_bulat(c, r * (0.95 if tekan else 1.0), kk, UI.KUNYIT if ini else Color.WHITE, 0.62 if ini else (0.4 if tekan else 0.10))
		if memilih:
			var orang = p.m.role_of(0, PERAN_TOMBOL[a])
			if orang != null:
				Potret.lukis(self, Rect2(c - Vector2(r, r) * 0.86, Vector2(r, r) * 1.72), _wajah(PERAN_TOMBOL[a]), p.m.teams[0]["jersey"], true, UI.EMAS)
		else:
			h._isi_tombol(d["ikon"], d["nama"], c, r, UI.TINTA if ini else Color.WHITE)
		if ini:
			draw_arc(c, r + 6.0 * kk, -PI / 2, -PI / 2 + TAU * clampf(p.sisa / p.LAMA, 0.0, 1.0), 48, UI.KUNYIT, 5.0 * kk, true)
		_tanda_tombol(h, a, c + Vector2(r * 0.74, -r * 0.74), 13.0 * kk)
		_daerah.append([Rect2(c - Vector2(r, r) * 1.05, Vector2(r, r) * 2.1), ["teriak", a]])

## Di bawah peta: tempo dan time-out.
func _atas(h, kk: float) -> void:
	var x := size.x - 206.0 * kk
	var y := 122.0 * kk
	var a := Rect2(x, y, 90.0 * kk, 44.0 * kk)
	var b := Rect2(x + 98.0 * kk, y, 90.0 * kk, 44.0 * kk)
	h._kaca(a, 9 * kk, Color(UI.KUNYIT, 0.55) if p.cepat else Color(0.10, 0.14, 0.20, 0.55))
	Ikon.draw(self, "cepat", a.position + Vector2(24, 22) * kk, 26 * kk, Color.WHITE)
	h._tengah("2x" if p.laju > 1.5 else ("1x" if not p.cepat else "1x"), a.position + Vector2(62, 22) * kk, int(19 * kk), Color.WHITE)
	var bisa: bool = p.bisa_waktu()
	h._kaca(b, 9 * kk, Color(UI.EMAS, 0.6) if p.minta else Color(0.10, 0.14, 0.20, 0.55 if bisa else 0.3))
	Ikon.draw(self, "waktu", b.position + Vector2(24, 22) * kk, 28 * kk, Color(1, 1, 1, 1.0 if bisa or p.minta else 0.35))
	h._tengah("Jeda", b.position + Vector2(62, 22) * kk, int(17 * kk), Color(1, 1, 1, 1.0 if bisa or p.minta else 0.35))
	_daerah.append([a.grow(6 * kk), ["cepat"]])
	_daerah.append([b.grow(6 * kk), ["waktu"]])

func _wajah(i: int) -> Texture2D:
	var d: Dictionary = p.m.teams[0]["pemain"][i]
	var k := int(d.get("nomor", i))
	if not _foto.has(k):
		var f := Potret.new()
		f.visible = false
		add_child(f)
		f.pasang(Pemain.Rupa.seragam(p.m.teams[0], i, int(d["posisi"]) == 0), p.m._benih(0, i))
		_foto[k] = f
	return _foto[k].gambar

func _orang(h, kk: float, i: int, c: Vector2, r: float, terang: bool) -> void:
	var d: Dictionary = p.m.teams[0]["pemain"][i]
	var s := float(p.m.segar[0][i])
	var warna: Color = UI.DAUN if s > 0.6 else (UI.EMAS if s > 0.4 else UI.CABAI)
	h._bulat(c, r + 5.0 * kk, Color(0.05, 0.09, 0.14, 0.72))
	Potret.lukis(self, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), _wajah(i), p.m.teams[0]["jersey"], true, Color(1, 1, 1, 0.0))
	draw_arc(c, r + 3.0 * kk, 0, TAU, 40, Color(1, 1, 1, 0.18), 4.0 * kk, true)
	draw_arc(c, r + 3.0 * kk, -PI / 2, -PI / 2 + TAU * s, 40, warna, 4.5 * kk, true)
	if terang:
		draw_arc(c, r + 8.0 * kk, 0, TAU, 40, Color(UI.KUNYIT, 0.95), 3.0 * kk, true)
	var n := String(d["nama"])
	h._text("%d %s" % [int(d["nomor"]), n], Vector2(c.x - 60.0 * kk, c.y + r + 22.0 * kk), int(14 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120.0 * kk)
	if d.has("hati"):
		Ikon.wajah(self, c + Vector2(r * 0.78, r * 0.70), 10.0 * kk, Melatih.wajah_hati(float(d["hati"])))

## Kelima pemain di bawah tengah; diketuk, cadangannya muncul di atasnya.
func _deret(h, kk: float) -> void:
	var y := size.y - 66.0 * kk
	var jarak := 84.0 * kk
	var x0 := size.x * 0.5 - jarak * 2.0 - 10.0 * kk
	for r in 5:
		var c := Vector2(x0 + jarak * r, y)
		var orang = p.m.role_of(0, r)
		if orang == null:
			h._bulat(c, 29.0 * kk, Color(0.05, 0.09, 0.14, 0.5))
			Ikon.draw(self, "silang", c, 24 * kk, Color(1, 1, 1, 0.4))
			continue
		var keluar: bool = not p.ganti.is_empty() and int(p.ganti["r"]) == r
		_orang(h, kk, r, c, 27.0 * kk, pilih == r or _kilat > 0.0 and int(_kilat * 9.0) % 2 == 1)
		if keluar:
			h._bulat(c, 27.0 * kk, Color(0.05, 0.09, 0.14, 0.62))
			Ikon.draw(self, "ganti", c, 30 * kk, UI.EMAS)
		if p.m.kartu != null and p.m.kartu.punya_kuning(orang):
			h._gambar_kartu(c + Vector2(-22, -20) * kk, 16.0 * kk, false)
		_daerah.append([Rect2(c - Vector2(40, 38) * kk, Vector2(80, 92) * kk), ["orang", r]])
	if pilih < 0:
		return
	var calon := []
	for j in range(5, (p.m.teams[0]["pemain"] as Array).size()):
		if p.bisa_ganti(pilih, j):
			calon.append(j)
	calon.sort_custom(func(a: int, b: int) -> bool: return Skuad.nilai(p.m.teams[0]["pemain"][a], pilih) > Skuad.nilai(p.m.teams[0]["pemain"][b], pilih))
	calon.resize(mini(4, calon.size()))
	var w := maxf(1.0, calon.size()) * 86.0 * kk + 14.0 * kk
	var kotak := Rect2(clampf(x0 + jarak * pilih - w * 0.5, 12.0, size.x - w - 12.0), y - 150.0 * kk, w, 104.0 * kk)
	h._kaca(kotak, 12 * kk, Color(0.05, 0.09, 0.14, 0.86))
	if calon.is_empty():
		h._tengah("Tidak ada", kotak.get_center(), int(15 * kk), UI.SAMAR)
	for i in calon.size():
		var c: Vector2 = kotak.position + Vector2(50.0 + 86.0 * i, 42.0) * kk
		_orang(h, kk, calon[i], c, 27.0 * kk, false)
		h._bulat(c + Vector2(-23, -20) * kk, 14.0 * kk, UI.TINTA)
		h._tengah(str(Skuad.nilai(p.m.teams[0]["pemain"][calon[i]], pilih)), c + Vector2(-23, -20) * kk, int(15 * kk), UI.EMAS)
		_daerah.append([Rect2(c - Vector2(42, 40) * kk, Vector2(84, 96) * kk), ["masuk", calon[i]]])

func _pertanyaan(h, kk: float) -> void:
	var u := 1.0 - pow(1.0 - _masuk, 3.0)
	var w := 520.0 * kk
	var r := Rect2(size.x * 0.5 - w * 0.5 - 10.0 * kk, size.y - 262.0 * kk + (1.0 - u) * 40.0 * kk, w, 112.0 * kk)
	draw_set_transform(Vector2.ZERO)
	h._kaca(r, 14 * kk, Color(0.04, 0.08, 0.13, 0.90 * u))
	h._tengah(p.tanya["teks"], Vector2(r.get_center().x, r.position.y + 25.0 * kk), int(20 * kk), Color.WHITE)
	var n: int = p.tanya["opsi"].size()
	for i in n:
		var o: Array = p.tanya["opsi"][i]
		var b := Rect2(r.position + Vector2(14.0 + i * (w / kk - 18.0) / n, 46.0) * kk, Vector2((w / kk - 38.0) / n, 50.0) * kk)
		h._kotak(b, Color(UI.KUNYIT if i == 0 else Color("33475c"), u), 10.0 * kk, 0)
		var f: Color = UI.TINTA if i == 0 else Color.WHITE
		var tw := UI.badan(800).get_string_size(o[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * kk)).x
		var tengah := b.get_center()
		Ikon.draw(self, o[1], tengah - Vector2(tw * 0.5 + 6.0 * kk, 0), 28 * kk, f)
		h._tengah(o[0], tengah + Vector2(16.0 * kk, 0), int(20 * kk), f)
		_tanda_tombol(h, "sabar" if i == 0 else "mundur", Vector2(b.end.x - 20.0 * kk, tengah.y), 13.0 * kk)
		_daerah.append([b, ["jawab", i]])
	var sisa: float = clampf(float(p.tanya["t"]) / float(p.tanya["lama"]), 0.0, 1.0)
	draw_rect(Rect2(r.position + Vector2(14.0 * kk, r.size.y - 9.0 * kk), Vector2((w - 28.0 * kk) * sisa, 3.0 * kk)), Color(UI.EMAS, u))

## Time-out: tiga pilihan kata untuk tim yang berkumpul.
func _pidato(h, kk: float) -> void:
	var u := 1.0 - pow(1.0 - _masuk, 3.0)
	var lebar := 236.0 * kk
	var x0 := size.x * 0.5 - lebar * 1.5 - 14.0 * kk
	var y := size.y - 172.0 * kk + (1.0 - u) * 60.0 * kk
	var i := 0
	for k in p.PIDATO:
		var d: Dictionary = p.PIDATO[k]
		var b := Rect2(x0 + i * (lebar + 14.0 * kk), y, lebar, 132.0 * kk)
		h._kaca(b, 14 * kk, Color(0.04, 0.08, 0.13, 0.88 * u))
		h._bulat(b.position + Vector2(52, 66) * kk, 36.0 * kk, Color(UI.KUNYIT, 0.95 * u))
		Ikon.draw(self, d["ikon"], b.position + Vector2(52, 66) * kk, 42 * kk, UI.TINTA)
		h._text(d["nama"], b.position + Vector2(100, 62) * kk, int(21 * kk), Color(1, 1, 1, u), HORIZONTAL_ALIGNMENT_LEFT, 132.0 * kk, false)
		h._text(d["arti"], b.position + Vector2(100, 86) * kk, int(15 * kk), Color(UI.SAMAR, u), HORIZONTAL_ALIGNMENT_LEFT, 132.0 * kk, false)
		_tanda_tombol(h, ["tembak", "sabar", "mundur"][i], b.position + Vector2(lebar / kk - 22.0, 22.0) * kk, 14.0 * kk)
		_daerah.append([b, ["pidato", i]])
		i += 1
