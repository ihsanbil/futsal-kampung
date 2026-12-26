extends Button
## Kartu menu: kaca miring dengan judul besar, tulisan kecil, dan gambar di sisi kanannya.

const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")
var judul: Array = []          # satu atau dua baris
var sub := ""
var pita := ""                 # tanda kecil di pojok
var pita_warna := UI.KUNYIT
var gambar: Texture2D
var besar := false             # kartu Main: gambar dua pemain dan VS
var panas := false             # kartu bernuansa jingga
var miring := 14.0
var ukuran_gambar := 104.0
var rendah := false            # gambar di pojok bawah, supaya tidak menimpa tulisan di kartu sempit
var ikon := ""                # ikon gambar kode bila kartu tanpa gambar
var huruf := 28                # besar huruf judul
var isi_batang := -1.0         # 0 sampai 1: batang kemajuan di bawah

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	add_to_group("pilihan")
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		var isi := {"miring": miring, "sudut": [14.0, 14.0, 14.0, 14.0]}
		if besar:
			isi.merge({"tepi": UI.KUNYIT, "tebal": 3.0, "pijar": 9.0, "atas": Color(0.04, 0.15, 0.23, 0.88), "bawah": Color(0.03, 0.09, 0.15, 0.88)}, true)
		if panas:
			isi.merge({"tepi": Color(UI.KUNYIT, 0.5), "tepi2": UI.CABAI, "tebal": 2.0, "bawah": Color(0.22, 0.09, 0.05, 0.9)}, true)
		var g = Kaca.buat(isi)
		if "pressed" in k:
			g.atas = g.atas.lightened(0.14)
			g.bawah = g.bawah.lightened(0.14)
		add_theme_stylebox_override(k, g)
	pressed.connect(func() -> void: Suara.main("klik", 0.6))

func _draw() -> void:
	var x := miring + 24.0
	var u := 32 if besar else huruf
	var y := 42.0 if besar else 38.0
	if gambar == null and ikon != "":
		var uk := minf(size.y - 34.0, 46.0) if size.y > 90.0 else 26.0
		UI.Ikon.draw(self, ikon, Vector2(size.x - miring - uk * 0.5 - 10, size.y - uk * 0.5 - 8), uk, Color(UI.KAIN, 0.9))
	if gambar != null:
		var r := gambar.get_size() * (ukuran_gambar / gambar.get_size().y)
		draw_texture_rect(gambar, Rect2(Vector2(size.x - miring - r.x - 20, size.y - r.y - 8.0 if rendah else (size.y - r.y) * 0.5 + (12.0 if pita != "" else 0.0)), r), false)
	for b in judul:
		draw_string(UI.JUDUL, Vector2(x, y), String(b).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, u, UI.KAIN)
		x -= miring * u / size.y
		y += u * 0.98
	draw_string(UI.badan(500), Vector2(x, y - 5), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.SAMAR)
	if besar:
		_dua_pemain()
	if isi_batang >= 0.0:
		var bt := Rect2(miring * 0.4 + 24.0, size.y - 24.0, size.x - miring - ukuran_gambar - 56.0, 7.0)
		draw_rect(bt, Color(UI.GARIS, 0.6))
		draw_rect(Rect2(bt.position, Vector2(bt.size.x * isi_batang, 7.0)), UI.EMAS)
	if pita != "":
		var f := UI.JUDUL
		var lb := f.get_string_size(pita, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 22
		var r := Rect2(size.x - lb - 1, 1, lb, 27)
		draw_colored_polygon(PackedVector2Array([r.position + Vector2(8, 0), Vector2(r.end.x - 13, r.position.y), Vector2(r.end.x, r.position.y + 13), r.end + Vector2(-2, 0), Vector2(r.position.x, r.end.y)]), pita_warna)
		draw_string(f, r.position + Vector2(13, 20), pita, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.TINTA)

func _dua_pemain() -> void:
	const O := preload("res://assets/menu/siluet.png")
	var c := Vector2(size.x * 0.5 - miring * 0.5, size.y * 0.67)
	var t := size.y * 0.44
	var r := O.get_size() * (t / O.get_size().y)
	draw_texture_rect(O, Rect2(c + Vector2(-r.x - 14, -r.y * 0.5), r), false, UI.KUNYIT)
	draw_set_transform(c + Vector2(14 + r.x, -r.y * 0.5), 0.0, Vector2(-1, 1))
	draw_texture_rect(O, Rect2(Vector2.ZERO, r), false, UI.CABAI)
	draw_set_transform(Vector2.ZERO)
	lukis_vs(self, c + Vector2(0, -4), t * 0.62)

## Huruf VS besar seperti logam, dengan kilat di belakangnya. Dipakai juga layar pilih tim.
static func lukis_vs(ci: CanvasItem, c: Vector2, u: float) -> void:
	for it in [[UI.KUNYIT, -0.08], [UI.CABAI, 0.08]]:
		var o := c + Vector2(u * it[1], 0)
		ci.draw_colored_polygon(PackedVector2Array([o + Vector2(u * 0.48, -u * 1.15), o + Vector2(u * 0.03, u * 0.05), o + Vector2(-u * 0.48, u * 1.15), o + Vector2(-u * 0.03, -u * 0.05)]), Color(it[0], 0.75))
	var f := UI.SERUAN
	var z := int(u)
	for h in [["V", Vector2(-u * 0.60, u * 0.24)], ["S", Vector2(-u * 0.04, u * 0.46)]]:
		ci.draw_string_outline(f, c + h[1], h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, z, int(u * 0.16), Color("0a1826"))
		ci.draw_string(f, c + h[1], h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color("9fb4c8"))
		ci.draw_string(f, c + h[1] - Vector2(u * 0.025, u * 0.03), h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color("f3f8fd"))
