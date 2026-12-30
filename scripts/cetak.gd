extends RefCounted
## Gambar nomor, nama, dan tulisan dada untuk dicetak di kain jersey (shaders/cetak.gdshaderinc).
## Hurufnya diambil langsung dari berkas huruf tanpa kartu grafis, jadi siap di bingkai yang sama dan sama di semua HP.
const Logo = preload("res://scripts/logo.gd")
const HURUF := [preload("res://assets/font/BowlbyOne-Regular.ttf"), preload("res://assets/font/barlow-semi-condensed-latin-800-italic.woff2"), preload("res://assets/font/barlow-latin-700-normal.woff2")]
const LUAS := 0.4            # meter; selebar ini punggung yang digambar
const ATAS := 1.50
const BATAS := 0.864         # di gambar: di atas ini punggung, di bawahnya dada; sama dengan di shader
const TURUN_DADA := 0.14     # tulisan dada digambar sejauh ini di bawah letak aslinya
static var _jadi := {}       # isi -> ImageTexture
static var _logo := {}

## Isi pengaturan shader untuk satu pemain dari data seragamnya (Rupa.seragam).
static func isi(w: Dictionary) -> Dictionary:
	var jersey: Color = w.get("Jersey", Color.RED)
	var gelap := jersey.get_luminance() < 0.55
	var h := clampi(int(w.get("Huruf", 0)), 0, 2)
	var tinta := Color.WHITE if gelap else Color("1d1a2b")
	var tepi := Color("1d1a2b") if gelap else Color.WHITE
	if h == 1:
		tepi = w.get("Aksen", tepi)
	var polos := int(w.get("Polos", 0))      # Jelajah Kampung: 1 kaos polos, 2 nomor saja
	var no := int(w.get("Nomor", 0)) if polos != 1 else 0
	var nomor := str(no) if no > 0 else ""
	var nama := String(w.get("Nama", "")).to_upper() if polos == 0 else ""
	var teks := String(w.get("Teks", "")).to_upper()
	var logo: Dictionary = w.get("Logo", {})
	return {"cetak": _tulis(nomor, nama, teks, h), "cetak_isi": tinta, "cetak_tepi": tepi, "cetak_ada": 1.0 if nomor + nama + teks != "" else 0.0,
		"logo": null if logo.is_empty() else _cetak_logo(logo), "logo_ada": 0.0 if logo.is_empty() else 1.0}

static func _tulis(nomor: String, nama: String, teks: String, h: int) -> Texture2D:
	if nomor + nama + teks == "":
		return null
	var sisi := 256 if Settings.grafis == 0 else 512
	var kunci := "%s|%s|%s|%d|%d" % [nomor, nama, teks, h, sisi]
	if _jadi.has(kunci):
		return _jadi[kunci]
	if _jadi.size() > 40:
		_jadi.clear()
	var img := Image.create_empty(sisi * 2, sisi, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	var besar := 1.0 if h == 0 else 1.22
	var tebal := 0.156 if h != 2 else 0.25
	_baris(img, nomor, HURUF[h], 1.264, 0.215 * [1.0, 1.15, 1.12][h], 0.30, tebal)      # kakinya di atas BATAS, supaya tidak ikut tercetak di dada
	_baris(img, nama, HURUF[h], 1.408, 0.062 * besar, 0.29, tebal)
	_baris(img, teks, HURUF[1 if h == 1 else 2], 1.265 - TURUN_DADA, 0.052, 0.27, 0.24)
	img.convert(Image.FORMAT_L8)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_jadi[kunci] = t
	return t

## Satu baris huruf, tengahnya di ketinggian y (meter dari lantai). ukuran dan lebar juga dalam meter.
static func _baris(img: Image, teks: String, font: FontFile, y: float, ukuran: float, lebar: float, tebal: float) -> void:
	if teks == "":
		return
	var sisi := img.get_height()
	var per_m := sisi / LUAS
	var ts := TextServerManager.get_primary_interface()
	var px := maxi(8, int(ukuran * per_m))
	var kotak := _susun(ts, teks, font, px, 0)
	if kotak[1].size.x > lebar * per_m:
		px = maxi(8, int(px * lebar * per_m / kotak[1].size.x))
		kotak = _susun(ts, teks, font, px, 0)
	var geser: Vector2 = Vector2(sisi * 0.5, (ATAS - y) * per_m) - (kotak[1] as Rect2).get_center()
	for lapis in 2:
		var garis := 0 if lapis == 0 else int(px * tebal)
		if lapis == 1 and garis == 0:
			break
		var daun := {}
		for g in (kotak if lapis == 0 else _susun(ts, teks, font, px, garis))[0]:
			var ki := "%s %d" % [g[0], g[1]]
			if not daun.has(ki):
				var d := ts.font_get_texture_image(g[0], Vector2i(px, garis), g[1])
				d = d.duplicate()
				if d.has_mipmaps():
					d.clear_mipmaps()
				d.convert(Image.FORMAT_RGBA8)
				daun[ki] = d
			img.blend_rect(daun[ki], Rect2i(g[2]), Vector2i((g[3] + geser).round()) + Vector2i(sisi * lapis, 0))

## [[huruf, lembar, kotak di lembar, letak], ...] dan kotak yang memuat semuanya.
static func _susun(ts: TextServer, teks: String, font: FontFile, px: int, garis: int) -> Array:
	var s := ts.create_shaped_text()
	ts.shaped_text_add_string(s, teks, font.get_rids(), px)
	var x := 0.0
	var isi_ := []
	var semua := Rect2()
	for g in ts.shaped_text_get_glyphs(s):
		var f: RID = g["font_rid"]
		var uk := Vector2i(px, garis)
		if f.is_valid():
			ts.font_render_glyph(f, uk, g["index"])
			var lembar := ts.font_get_glyph_texture_idx(f, uk, g["index"])
			var besar := ts.font_get_glyph_size(f, uk, g["index"])
			if lembar >= 0 and besar.x > 0.0:
				var letak: Vector2 = Vector2(x, 0) + g["offset"] + ts.font_get_glyph_offset(f, uk, g["index"])
				isi_.append([f, lembar, ts.font_get_glyph_uv_rect(f, uk, g["index"]), letak])
				semua = Rect2(letak, besar) if isi_.size() == 1 else semua.merge(Rect2(letak, besar))
		x += float(g["advance"])
	ts.free_rid(s)
	return [isi_, semua]

## Logo digambar sekali di kartu grafis lalu disimpan sebagai gambar berjenjang, supaya halus dari jauh.
static func _cetak_logo(d: Dictionary) -> Texture2D:
	var kunci := var_to_str(d)
	if _logo.has(kunci):
		return _logo[kunci]
	if _logo.size() > 24:
		_logo.clear()
	var t := ImageTexture.create_from_image(Image.create_empty(4, 4, true, Image.FORMAT_RGBA8))
	_logo[kunci] = t
	if DisplayServer.get_name() != "headless":
		_isi_logo(t, d)
	return t

static func _isi_logo(t: ImageTexture, d: Dictionary) -> void:
	var v := Logo.gambar(d)
	for i in 2:
		await RenderingServer.frame_post_draw
	var img := v.get_image()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	t.set_image(img)
