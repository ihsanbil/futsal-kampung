extends Control
## Roda pilihan isi tas di Jelajah Kampung. Tombol TAS ditahan: waktu melambat, arahkan jari, stik, atau tetikus, lalu lepas.
## Diketuk sebentar: rodanya tetap terbuka dan tinggal diketuk pilihannya. Bekerja menurut waktu nyata, bukan waktu yang melambat.

const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")
const Toko = preload("res://scripts/toko.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
const Hidup = preload("res://scripts/hidup.gd")
const KUNING := Color("ffc21a")
const DALAM := 98.0             # jari-jari petak, dikali hud.k()
const LUAR := 226.0
const KETUK := 0.24             # lebih singkat dari ini dan tanpa arah: diketuk, bukan ditahan
const GAYA := [["g_lambai", "Lambai", "lambai"], ["g_joget", "Joget", "joget"], ["g_samba", "Samba", "samba"], ["g_salto", "Salto", "salto"], ["g_bangga", "Bangga", "bangga"], ["g_tinju", "Tinju", "tinju"]]

var hud
var game
var terbuka := false
var tahan := false              # tombolnya masih ditahan
var isi := []                   # [{id, ikon, nama, ket, bisa, warna, jumlah, buka}]
var pilih := -1
var cabang := ""                # "" isi tas, "gaya", "baju", "ucap", "kendaraan"
var _lama := 0.0
var _buka := Vector2.ZERO       # [nilai, laju] pegas
var _petak := []                # pegas munculnya tiap petak
var _panas := []                # pegas petak yang sedang ditunjuk
var _jarum := Vector2.ZERO
var _jarum_ke := Vector2.ZERO
var _kilat := -1
var _kilat_t := 0.0
var _tenaga := 100.0
var _buka_kali := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func buka() -> void:
	if terbuka:
		return
	terbuka = true
	tahan = true
	visible = true
	_lama = 0.0
	_buka_kali += 1
	hud._judul_t = minf(hud._judul_t, 0.3)
	_tenaga = game.tenaga
	_ganti_isi("")
	Suara.main("klik", 0.55, 0.72)

func tutup() -> void:
	terbuka = false
	tahan = false

func _ganti_isi(c: String) -> void:
	cabang = c
	isi = {"": _isi_tas, "gaya": _isi_gaya, "baju": _isi_baju, "ucap": _isi_ucap, "kendaraan": _isi_kendaraan}[c].call()
	pilih = -1
	_kilat = -1
	_jarum_ke = Vector2.ZERO
	_petak = []
	_panas = []
	for i in isi.size():
		_petak.append(Vector2(0.0 if not Settings.kurangi_gerak else 1.0, 0.0))
		_panas.append(Vector2.ZERO)
	_lama = 0.0

func _isi_tas() -> Array:
	var es := int(Data.jelajah.get("es", 0))
	var main: bool = game.me.lintas in ["angkat", "juggling"]
	var punya := Hidup.garasi()
	return [
		{"id": "bola", "ikon": "bola", "label": "Bola", "nama": "Keluarkan bola" if game.di_tas else "Simpan bola", "ket": "Ada di dalam tas" if game.di_tas else "Masukkan lagi ke tas"},
		{"id": "es", "ikon": "es", "label": "Es teh", "nama": "Es teh", "jumlah": es, "bisa": es > 0 and game.tenaga < 99.5,
			"ket": "Habis. Beli di Bu Ratna" if es <= 0 else ("Tenagamu masih penuh" if game.tenaga >= 99.5 else "Tenaga tambah 50")},
		{"id": "gaya", "ikon": "g_joget", "label": "Gaya", "nama": "Gaya", "ket": "Joget, salto, lambai", "buka": true},
		{"id": "jalan", "ikon": "piala", "label": "Perjalanan", "nama": Perjalanan.nama_bab(), "ket": game.tujuan() if game != null else Perjalanan.tujuan()},
		{"id": "baju", "ikon": "baju", "label": "Baju", "nama": "Baju", "ket": "Baju dari toko" if Toko.pakai("ganti") == 1 else Perjalanan.BAJU[Perjalanan.baju()], "buka": true, "warna": _warna_baju(Perjalanan.baju())},
		{"id": "juggling", "ikon": "g_juggling", "label": "Juggling", "nama": "Berhenti juggling" if main else "Juggling", "ket": "Tahan bola di udara"},
	] + ([{"id": "kendaraan", "ikon": "motor" if punya.any(func(x: Array) -> bool: return not Hidup.roda_dua(x[0])) else "sepeda", "label": "Kendaraan", "nama": "Kendaraan", "ket": "Panggil ke sini", "buka": true}] if not punya.is_empty() else []) \
		+ ([{"id": "ucap", "ikon": "chat", "label": "Sapa", "nama": "Sapa pemain", "ket": "%d pemain online di sini" % game.online.banyak(), "buka": true}] if game.online.tersambung and game.online.banyak() > 0 else [])

func _isi_ucap() -> Array:
	var u: Array = game.online.UCAP
	return range(u.size()).map(func(i: int) -> Dictionary: return {"id": "ucap:%d" % i, "ikon": "chat", "label": u[i], "nama": u[i], "ket": ""})

func _isi_gaya() -> Array:
	return GAYA.map(func(g: Array) -> Dictionary: return {"id": "gaya:" + g[2], "ikon": g[0], "label": g[1], "nama": g[1], "ket": ""})

func _isi_baju() -> Array:
	var o := []
	for i in Perjalanan.BAJU.size():
		var ada: bool = i <= Perjalanan.bab()
		var dipakai: bool = i == Perjalanan.baju() and Toko.pakai("ganti") != 1
		o.append({"id": "baju:%d" % i, "ikon": "baju" if ada else "kunci", "label": Perjalanan.BAJU[i], "nama": Perjalanan.BAJU[i], "bisa": ada and not dipakai,
			"ket": "Tamatkan bab %d dulu" % i if not ada else ("Sedang dipakai" if dipakai else "Ganti sekarang"), "warna": _warna_baju(i) if ada else Color.WHITE})
	if Toko.punya_baju():
		var pakai: bool = Toko.pakai("ganti") == 1
		o.append({"id": "baju:toko", "ikon": "belanja", "label": "Dari toko", "nama": "Baju dari toko", "bisa": not pakai, "ket": "Sedang dipakai" if pakai else "Beli di Ko Hendra, pakai di sini"})
	return o

func _isi_kendaraan() -> Array:
	return Hidup.garasi().map(func(x: Array) -> Dictionary:
		var k: Dictionary = Hidup.KENDARAAN[x[0]]
		return {"id": "kendaraan:" + x[0], "ikon": k["ikon"], "label": k["nama"], "nama": k["nama"], "ket": "Panggil ke sini", "warna": Hidup.warna(x[0], x[1]).lerp(Color.WHITE, 0.2)})

func _warna_baju(i: int) -> Color:
	return Color(Perjalanan.berbaju(game.tim, i)["jersey"]).lerp(Color.WHITE, 0.15)

# ------------------------------------------------------------------ masukan
## Arah dari jari, stik, atau tetikus; panjang 1 berarti penuh. Kalau dilepas ke tengah, pilihan terakhir tetap kecuali batal = true.
func arah(v: Vector2, batal := false) -> void:
	if not terbuka:
		return
	if v.length() < 0.34:
		if batal:
			_tunjuk(-1)
			_jarum_ke = v
		return
	_jarum_ke = v.limit_length(1.0)
	_tunjuk(_di_arah(v))

func _di_arah(v: Vector2) -> int:
	var langkah := TAU / isi.size()
	return posmod(roundi((v.angle() + PI * 0.5) / langkah), isi.size())

func _tunjuk(i: int) -> void:
	if i == pilih:
		return
	pilih = i
	if i >= 0:
		Suara.main("klik", 0.34, 1.15 + 0.05 * i)
		Pad.getar(-1, 0.25, 0.0, 0.03)

## Tombol TAS dilepas.
func lepas() -> void:
	if not terbuka or not tahan:
		return
	tahan = false
	if pilih >= 0:
		ambil()
	elif _lama > KETUK:
		tutup()

## Yang ditunjuk dipakai.
func ambil() -> void:
	if not terbuka or pilih < 0:
		return
	var o: Dictionary = isi[pilih]
	if not o.get("bisa", true):      # tidak bisa: petaknya menggeleng, rodanya tetap terbuka
		_panas[pilih] = Vector2(_panas[pilih].x, -16.0)
		Suara.main("klik", 0.5, 0.6)
		return
	if o.get("buka", false):
		Suara.main("klik", 0.6, 0.9)
		_ganti_isi(String(o["id"]))
		return
	_kilat = pilih
	_kilat_t = 0.22
	Suara.main("klik", 0.75, 1.0)
	Pad.getar(-1, 0.5, 0.2, 0.06)
	tutup()
	game.pakai(String(o["id"]))

func mundur() -> void:
	if cabang != "":
		Suara.main("klik", 0.5, 0.8)
		_ganti_isi("")
	else:
		tutup()

func sentuh(di: Vector2, tekan: bool) -> void:
	if not terbuka or tahan:
		return
	var v := di - _pusat()
	var j: float = v.length() / hud.k()
	if j < DALAM - 6.0:
		if tekan:
			mundur()
	elif j > LUAR + 34.0:
		if tekan:
			tutup()
	elif tekan:
		_jarum_ke = v.normalized()
		_tunjuk(_di_arah(v))
	else:
		ambil()

## Jari digeser di atas roda yang sudah terbuka: hanya mengganti yang ditunjuk.
func geser(di: Vector2) -> void:
	var v := di - _pusat()
	if terbuka and v.length() > (DALAM - 6.0) * hud.k():
		_jarum_ke = v.normalized()
		_tunjuk(_di_arah(v))

func tetikus(di: Vector2) -> void:
	var v := di - _pusat()
	if v.length() > DALAM * 0.6 * hud.k():
		arah(v.normalized())

func _pusat() -> Vector2:
	return size * 0.5

# ------------------------------------------------------------------ gerak
static func _pegas(p: Vector2, ke: float, kaku: float, redam: float, dt: float) -> Vector2:
	if Settings.kurangi_gerak:
		return Vector2(lerpf(p.x, ke, 1.0 - exp(-dt * 18.0)), 0.0)
	var v := p.y + ((ke - p.x) * kaku - p.y * redam) * dt
	return Vector2(p.x + v * dt, v)

func _process(dt: float) -> void:
	if not visible:
		return
	var nyata := minf(dt / maxf(0.02, Engine.time_scale), 0.05)
	if terbuka and not game.boleh_tas():
		tutup()
	_lama += nyata
	_kilat_t = maxf(0.0, _kilat_t - nyata)
	var n := ceili(nyata / 0.009)
	for q in n:
		var d := nyata / n
		_buka = _pegas(_buka, 1.0 if terbuka else 0.0, 460.0 if terbuka else 620.0, 28.0 if terbuka else 48.0, d)
		for i in _petak.size():
			if _lama > 0.024 * i or not terbuka:
				_petak[i] = _pegas(_petak[i], 1.0, 520.0, 27.0, d)
			_panas[i] = _pegas(_panas[i], 1.0 if i == pilih or i == _kilat and _kilat_t > 0.0 else 0.0, 640.0, 30.0, d)
	_jarum = _jarum.lerp(_jarum_ke, 1.0 - exp(-nyata * 24.0))
	_tenaga = lerpf(_tenaga, game.tenaga, 1.0 - exp(-nyata * 9.0))
	if not terbuka and _buka.x < 0.02 and _kilat_t <= 0.0:
		visible = false
		_buka = Vector2.ZERO
	queue_redraw()

# ------------------------------------------------------------------ gambar
func _busur(c: Vector2, r0: float, r1: float, a0: float, a1: float, sela: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 17:
		p.append(c + Vector2.from_angle(lerpf(a0 + sela / r1, a1 - sela / r1, i / 16.0)) * r1)
	for i in 13:
		p.append(c + Vector2.from_angle(lerpf(a1 - sela / r0, a0 + sela / r0, i / 12.0)) * r0)
	return p

func _draw() -> void:
	var kk: float = hud.k()
	var c := _pusat()
	var b := _buka.x
	var a := clampf(b, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.5 * a))
	if isi.is_empty():
		return
	var langkah := TAU / isi.size()
	for i in isi.size():
		var o: Dictionary = isi[i]
		var s: float = _petak[i].x * (0.55 + 0.45 * b)
		var h: float = clampf(_panas[i].x, -0.4, 1.3)
		var h1 := clampf(h, 0.0, 1.0)
		var ha := clampf(_petak[i].x, 0.0, 1.0) * a
		if ha < 0.05 or s < 0.3:
			continue
		var bisa: bool = o.get("bisa", true)
		var t := -PI * 0.5 + i * langkah - (1.0 - s) * 0.5
		var arah_ := Vector2.from_angle(t)
		var r0 := (DALAM + 6.0 * h) * kk * s
		var r1 := (LUAR + 18.0 * h) * kk * s
		var p := _busur(c + arah_ * 5.0 * h * kk, r0, r1, t - langkah * 0.5, t + langkah * 0.5, 3.5 * kk)
		var latar := Color(0.055, 0.075, 0.105, 0.84).lerp(KUNING if bisa else Color(0.30, 0.33, 0.38, 0.94), h1)
		if i == _kilat and _kilat_t > 0.0:
			latar = latar.lerp(Color.WHITE, _kilat_t / 0.22)
		draw_colored_polygon(p, Color(latar, latar.a * ha))
		p.append(p[0])
		draw_polyline(p, Color(1, 1, 1, (0.14 + 0.3 * h1) * ha), 1.6 * kk, true)
		var ti := c + arah_ * (lerpf(r0, r1, 0.5) + 5.0 * h * kk)
		var w := Color(o.get("warna", Color.WHITE))
		if o.has("warna"):
			w = w.lerp(UI.TINTA, 0.12 * h1)
		else:
			w = w.lerp(UI.TINTA, h1 if bisa else 0.0)
		var ka := (1.0 if bisa else 0.42) * ha
		var ik := (58.0 + 12.0 * h) * kk * s
		if o.has("warna"):      # baju berwarna perlu tepi supaya terbaca di latar gelap maupun kuning
			Ikon.draw(self, o["ikon"], ti + Vector2(0, -9 * kk), ik * 1.12, Color(UI.TINTA, 0.55 * ka))
		Ikon.draw(self, o["ikon"], ti + Vector2(0, -9 * kk), ik, Color(w, ka))
		_tengah(String(o["label"]), ti + Vector2(0, 37 * kk * s), int(15 * kk), Color(Color.WHITE.lerp(UI.TINTA, h1 if bisa else 0.0), (0.92 if bisa else 0.5) * ha), 700)
		if o.has("jumlah"):
			var q := ti + Vector2(27, -34) * kk * s
			draw_circle(q, 14.0 * kk * s, Color(Color("3ecf6c") if int(o["jumlah"]) > 0 else Color("e3262e"), ha), true, -1.0, true)
			_tengah(str(o["jumlah"]), q, int(17 * kk), Color(1, 1, 1, ha), 800)
	_gambar_pusat(c, kk, b, a)

## Di tengah roda: apa yang sedang ditunjuk, dan lingkar tenaga.
func _gambar_pusat(c: Vector2, kk: float, b: float, a: float) -> void:
	var r := (DALAM - 12.0) * kk * (0.6 + 0.4 * b)
	draw_circle(c, r, Color(0.03, 0.045, 0.07, 0.88 * a), true, -1.0, true)
	var t0 := -PI * 0.5
	var u := clampf(_tenaga / 100.0, 0.0, 1.0)
	draw_arc(c, r - 5 * kk, 0.0, TAU, 72, Color(1, 1, 1, 0.13 * a), 6 * kk, true)
	if u > 0.01:
		draw_arc(c, r - 5 * kk, t0, t0 + TAU * u, 72, Color(Color("ff5a4d") if u < 0.3 else Color("3ecf6c"), a), 6 * kk, true)
	if pilih >= 0 and isi[pilih]["id"] == "es" and isi[pilih]["bisa"]:      # sebanyak ini tambahannya
		draw_arc(c, r - 5 * kk, t0 + TAU * u, t0 + TAU * minf(1.0, u + 0.5), 48, Color(KUNING, a * (0.55 + 0.35 * sin(_lama * 9.0))), 6 * kk, true)
	if _jarum.length() > 0.12:
		var d := _jarum.normalized()
		var g := c + d * (DALAM - 1.0) * kk
		var s := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([g + d * 9 * kk, g + s * 9 * kk - d * 5 * kk, g - s * 9 * kk - d * 5 * kk]), Color(KUNING, a * clampf(_jarum.length() * 1.4, 0.0, 1.0)))
	if pilih < 0:
		Ikon.draw(self, "tas" if cabang == "" else {"gaya": "g_joget", "baju": "baju", "kendaraan": "motor"}.get(cabang, "chat"), c + Vector2(0, -8 * kk), 54 * kk, Color(1, 1, 1, 0.9 * a))
		if _buka_kali <= 4 or not tahan:
			_tengah("Geser, lalu lepas" if tahan else ("Pilih satu" if cabang == "" else "Ketuk untuk kembali"), c + Vector2(0, 40 * kk), int(14 * kk), Color(1, 1, 1, 0.66 * a), 600)
		return
	var o: Dictionary = isi[pilih]
	var h: float = clampf(_panas[pilih].x, 0.0, 1.15)
	var nama := _baris(String(o["nama"]), int(23 * kk * (0.86 + 0.14 * h)), 800, r * 1.62)
	var ket := _baris(String(o["ket"]), int(15 * kk), 600, r * 1.5)
	var y := c.y - (nama.size() * 25.0 + ket.size() * 18.0) * 0.5 * kk + 12 * kk
	for l in nama:
		_tengah(l, Vector2(c.x, y), int(23 * kk * (0.86 + 0.14 * h)), Color(1, 1, 1, a), 800)
		y += 25 * kk
	y -= 1.0 * kk
	for l in ket:
		_tengah(l, Vector2(c.x, y), int(15 * kk), Color(1, 0.88, 0.5, a), 600)
		y += 18 * kk

func _baris(t: String, sz: int, tebal: int, lebar: float) -> Array:
	var f := UI.badan(tebal)
	var o := []
	var kini := ""
	for w in t.split(" ", false):
		var coba := w if kini == "" else kini + " " + w
		if kini != "" and f.get_string_size(coba, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > lebar:
			o.append(kini)
			kini = w
		else:
			kini = coba
	if kini != "":
		o.append(kini)
	return o

func _tengah(t: String, c: Vector2, sz: int, w: Color, tebal: int) -> void:
	var f := UI.badan(tebal)
	var l := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(f, c + Vector2(-l * 0.5, sz * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, w)
