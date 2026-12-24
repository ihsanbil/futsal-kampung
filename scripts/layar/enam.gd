extends Control
## Segi enam kemampuan: lari, gocek, tembak, oper, fisik (umur), bertahan. Untuk kiper "bertahan" berarti menepis.

const UI = preload("res://scripts/ui.gd")
const Skuad = preload("res://scripts/skuad.gd")
var orang := {}
var banding := {}             # pemain lain sebagai garis putus, boleh kosong

static func angka(p: Dictionary) -> Array:
	var m: Dictionary = p["mampu"]
	var fisik := clampi(roundi(float(m["lari"]) * 0.45 + float(m["tahan"]) * 0.35 + 18.0 - absf(float(p.get("umur", 24)) - 26.0) * 0.8), 35, 97)
	return [["Lari", int(m["lari"])], ["Gocek", int(m["gocek"])], ["Tembak", int(m["tembak"])], ["Oper", int(m["oper"])], ["Fisik", fisik], ["Tepis" if int(p.get("posisi", 4)) == 0 else "Bertahan", int(m["tahan"])]]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c := size * 0.5 + Vector2(0, 2)
	var r := minf(size.y * 0.5 - 30.0, size.x * 0.32)
	for k in [1.0, 0.75, 0.5, 0.25]:
		var p := PackedVector2Array()
		for i in 7:
			p.append(c + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * r * k)
		draw_polyline(p, Color(UI.GARIS, 0.8 if k == 1.0 else 0.4), 1.5, true)
	for i in 6:
		draw_line(c, c + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * r, Color(UI.GARIS, 0.4), 1.0, true)
	for it in [[banding, UI.CABAI], [orang, UI.KUNYIT]]:
		if (it[0] as Dictionary).is_empty():
			continue
		var a := angka(it[0])
		var q := PackedVector2Array()
		for i in 7:
			q.append(c + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * r * clampf((a[i % 6][1] - 20.0) / 78.0, 0.05, 1.0))
		draw_colored_polygon(q.slice(0, 6), Color(it[1], 0.22))
		draw_polyline(q, it[1], 2.5, true)
	if orang.is_empty():
		return
	var a2 := angka(orang)
	for i in 6:
		var v := c + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * (r + 8.0)
		var rata: int = [HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT][i]
		var x: float = v.x - (50.0 if rata == HORIZONTAL_ALIGNMENT_CENTER else (0.0 if rata == HORIZONTAL_ALIGNMENT_LEFT else 100.0))
		if i % 3 == 0:
			var y := v.y - 6.0 if i == 0 else v.y + 17.0
			draw_string(UI.badan(600), Vector2(x - 14, y), a2[i][0], rata, 100, 14, UI.SAMAR)
			draw_string(UI.JUDUL, Vector2(x + 26, y + 1), str(a2[i][1]), HORIZONTAL_ALIGNMENT_CENTER, 100, 20, UI.KAIN)
		else:
			draw_string(UI.badan(600), Vector2(x, v.y - 4), a2[i][0], rata, 100, 14, UI.SAMAR)
			draw_string(UI.JUDUL, Vector2(x, v.y + 17), str(a2[i][1]), rata, 100, 21, UI.KAIN)
