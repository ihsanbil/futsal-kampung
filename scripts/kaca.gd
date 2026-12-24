extends StyleBox
## Kotak kaca neon: sudut terpotong, isi gelap bergradasi, garis tepi menyala. Dipakai panel, tombol, dan kartu.

var atas := Color(0.055, 0.105, 0.165, 0.90)       # isi
var bawah := Color(0.030, 0.060, 0.100, 0.90)
var tepi := Color(0.42, 0.66, 0.84, 0.38)          # garis di kiri
var tepi2 := Color(0, 0, 0, 0)                     # garis di kanan; alfa 0: sama dengan kiri
var tebal := 1.5
var pijar := 0.0                                   # lebar cahaya di luar garis
var sudut := [9.0, 9.0, 9.0, 9.0]                  # potongan: kiri atas, kanan atas, kanan bawah, kiri bawah
var miring := 0.0                                  # sisi kiri dan kanan condong sejauh ini
var strip := 0.0                                   # garis tebal di sisi atas, sepanjang bagian ini dari lebarnya

static func buat(isi := {}) -> StyleBox:
	var k = load("res://scripts/kaca.gd").new()
	for n in isi:
		k.set(n, isi[n])
	return k

func isian(kiri: float, atas_ := -1.0, kanan := -1.0, bawah_ := -1.0) -> StyleBox:
	content_margin_left = kiri
	content_margin_top = kiri if atas_ < 0.0 else atas_
	content_margin_right = kiri if kanan < 0.0 else kanan
	content_margin_bottom = content_margin_top if bawah_ < 0.0 else bawah_
	return self

func _titik(r: Rect2) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	var m := miring
	var maks := minf(r.size.x, r.size.y) * 0.5
	var s := sudut.map(func(x: float) -> float: return minf(x, maks))
	var p := PackedVector2Array()
	for v in [[Vector2(a.x + maxf(m, 0.0), a.y + s[0]), s[0]], [Vector2(a.x + maxf(m, 0.0) + s[0], a.y), 1.0], [Vector2(b.x + minf(m, 0.0) - s[1], a.y), 1.0], [Vector2(b.x + minf(m, 0.0), a.y + s[1]), s[1]],
			[Vector2(b.x - maxf(m, 0.0), b.y - s[2]), s[2]], [Vector2(b.x - maxf(m, 0.0) - s[2], b.y), 1.0], [Vector2(a.x - minf(m, 0.0) + s[3], b.y), 1.0], [Vector2(a.x - minf(m, 0.0), b.y - s[3]), s[3]]]:
		if v[1] > 0.0:
			p.append(v[0])
	return p

func _draw(ci: RID, r: Rect2) -> void:
	if r.size.x < 2.0 or r.size.y < 2.0:
		return
	var p := _titik(r)
	var isi := PackedColorArray()
	var garis := PackedColorArray()
	var kanan := tepi2 if tepi2.a > 0.0 else tepi
	for v in p:
		isi.append(atas.lerp(bawah, (v.y - r.position.y) / r.size.y))
		garis.append(tepi.lerp(kanan, (v.x - r.position.x) / r.size.x))
	RenderingServer.canvas_item_add_polygon(ci, p, isi)
	p.append(p[0])
	garis.append(garis[0])
	if pijar > 0.0:
		for i in 3:
			var g := PackedColorArray()
			for c in garis:
				g.append(Color(c, c.a * [0.07, 0.11, 0.18][i]))
			RenderingServer.canvas_item_add_polyline(ci, p, g, tebal + pijar * [2.0, 1.2, 0.5][i], true)
	if tebal > 0.0:
		RenderingServer.canvas_item_add_polyline(ci, p, garis, tebal, true)
	if strip > 0.0:
		var x: float = r.position.x + maxf(miring, 0.0) + sudut[0]
		RenderingServer.canvas_item_add_line(ci, Vector2(x, r.position.y + 1.0), Vector2(x + (r.size.x - sudut[0]) * strip, r.position.y + 1.0), Color(tepi, 1.0), tebal + 2.0, true)
