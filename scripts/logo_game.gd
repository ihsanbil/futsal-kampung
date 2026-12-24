extends Control
## Logo permainan: FUTSAL 27 miring, tepi biru ke jingga, bola melesat di atasnya. Ukuran asal 420 x 150.

const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")
@export var slogan := true

func _draw() -> void:
	var s := size.x / 420.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	var bingkai = Kaca.buat({"atas": Color(0.03, 0.10, 0.17, 0.72), "bawah": Color(0.05, 0.06, 0.10, 0.72), "tepi": UI.KUNYIT, "tepi2": UI.CABAI, "tebal": 3.0, "pijar": 9.0, "miring": 26.0, "sudut": [2.0, 2.0, 2.0, 2.0]})
	draw_style_box(bingkai, Rect2(10, 30, 396, 78))
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.10, 1), Vector2(10, 0)).scaled(Vector2(s, s)))
	var f := UI.SERUAN
	var kiri := "FUTSAL"
	var u := 76
	var lb := f.get_string_size(kiri, HORIZONTAL_ALIGNMENT_LEFT, -1, u).x
	for x in [[Vector2(34, 97), kiri, Color("f4f9ff"), Color("06202f")], [Vector2(34 + lb + 14, 97), "27", UI.CABAI, Color("2a0e04")]]:
		draw_string(f, x[0] + Vector2(3, 4), x[1], HORIZONTAL_ALIGNMENT_LEFT, -1, u, Color(0, 0, 0, 0.55))
		draw_string_outline(f, x[0], x[1], HORIZONTAL_ALIGNMENT_LEFT, -1, u, 7, x[3])
		draw_string(f, x[0], x[1], HORIZONTAL_ALIGNMENT_LEFT, -1, u, x[2])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	# bola dan ekor cahayanya
	var c := Vector2(322, 27)
	for i in 3:
		var y := -10.0 + i * 10.0
		draw_polyline_colors(PackedVector2Array([c + Vector2(-126 + i * 16, y + 20), c + Vector2(-58, y + 8), c + Vector2(-10, y)]), PackedColorArray([Color(UI.CABAI if i < 2 else UI.KUNYIT, 0.0), Color(UI.CABAI if i < 2 else UI.KUNYIT, 0.8), Color(1, 1, 1, 0.95)]), 4.0 - i, true)
	draw_circle(c, 24, Color(UI.KUNYIT, 0.25), true, -1.0, true)
	draw_circle(c, 20, Color("0b1a28"), true, -1.0, true)
	draw_circle(c, 18.4, Color("f6f9fc"), true, -1.0, true)
	for i in 6:
		var o := c if i == 0 else c + Vector2.from_angle(-PI / 2 + TAU * i / 5.0 + 0.2) * 15.0
		var p := PackedVector2Array()
		for k in 5:
			p.append(c + (o + Vector2.from_angle((-PI / 2 if i == 0 else PI / 2) + 0.2 + TAU * k / 5.0) * 6.2 - c).limit_length(18.4))
		draw_colored_polygon(p, Color("13202e"))
	if slogan:
		draw_string(UI.badan(600), Vector2(40, 134), "DARI GANG SAMPAI ARENA NASIONAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.SAMAR)
