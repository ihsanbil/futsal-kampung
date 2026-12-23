extends Control
## Logo permainan di beranda: huruf tebal miring berlapis tepi, bola, dan coretan cat semprot. Ukuran asal 470 x 190.

const UI = preload("res://scripts/ui.gd")

func _huruf(t: String, pos: Vector2, sz: int, isi: Color, tebal: Array) -> void:
	for x in tebal:
		draw_string_outline(UI.JUDUL, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, x[0], x[1])
	if isi.a > 0.0:
		draw_string(UI.JUDUL, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, isi)

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# cat semprot di belakang
	for q in [[Vector2(18, 62), Color("ff4f8b")], [Vector2(452, 96), Color("8be04a")], [Vector2(300, 8), Color("ffb21a")], [Vector2(40, 170), Color("3fc4f0")], [Vector2(440, 160), Color("ff4f8b")]]:
		for i in 26:
			var a := Vector2.from_angle(rng.randf() * TAU) * absf(rng.randfn(0.0, 22.0))
			draw_circle(q[0] + a, rng.randf_range(0.8, 3.2), Color(q[1], 0.85))
		var z: PackedVector2Array = []
		for i in 6:
			z.append(q[0] + Vector2(-20 + i * 8, (12 if i % 2 == 0 else -12) + rng.randf_range(-4, 4)))
		draw_polyline(z, q[1], 4.0, true)
	draw_set_transform_matrix(Transform2D(Vector2(1.0, -0.075), Vector2(-0.16, 1.0), Vector2(28, 26)))
	var biru := Color("6cc4ee")
	var gelap := Color("14233f")
	var garis := [["FUTSAL", Vector2(38, 62), 60], ["KAMPUNG", Vector2(4, 126), 66], ["TURNAMEN ANTAR RT", Vector2(60, 160), 23]]
	for lapis in [[34, biru], [26, gelap]]:
		for g in garis:
			_huruf(g[0], g[1], g[2], Color(0, 0, 0, 0), [[lapis[0], lapis[1]]])
	_huruf(garis[0][0], garis[0][1], 60, Color("f6f8fb"), [])
	_huruf(garis[1][0], garis[1][1], 66, Color("ffc02e"), [])
	_huruf(garis[2][0], garis[2][1], 23, Color("f6f8fb"), [])
	draw_set_transform_matrix(Transform2D())
	# bola di ujung kata pertama
	var c := Vector2(382, 44)
	draw_circle(c, 40, biru, true, -1.0, true)
	draw_circle(c, 36, gelap, true, -1.0, true)
	draw_circle(c, 32, Color("f6f8fb"), true, -1.0, true)
	for i in 6:
		var o := c if i == 0 else c + Vector2.from_angle(-PI / 2 + TAU * i / 5.0) * 26.0
		var p := PackedVector2Array()
		for k in 5:
			var v := o + Vector2.from_angle((-PI / 2 if i == 0 else PI / 2) + TAU * k / 5.0) * (11.0 if i == 0 else 10.0)
			p.append(c + (v - c).limit_length(32.0))
		draw_colored_polygon(p, gelap)
		if i > 0:
			draw_line(c + (o - c) * 0.36, c + (o - c) * 0.72, gelap, 2.5, true)
