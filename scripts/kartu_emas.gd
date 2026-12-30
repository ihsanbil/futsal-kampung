extends Node3D
## 27 kartu emas di sudut-sudut kampung. Yang sudah diambil tersimpan di Data.jelajah["kartu"].

const Cerita = preload("res://scripts/cerita.gd")
const Pernik = preload("res://scripts/pernik.gd")

var g
var sisa := {}                  # nomor -> simpul

func siap(jelajah) -> void:
	g = jelajah
	var ada: Array = Data.jelajah.get("kartu", [])
	for i in Cerita.KARTU.size():
		if i in ada:
			continue
		var k := Pernik.kartu()
		add_child(k)
		k.position = Vector3(Cerita.KARTU[i].x, 1.0, Cerita.KARTU[i].y)
		for m: MeshInstance3D in [k]:
			m.visibility_range_end = 36.0
			m.visibility_range_end_margin = 4.0
		sisa[i] = k

func _process(dt: float) -> void:
	var p: Vector3 = g.me.global_position
	for i in sisa:
		var k: Node3D = sisa[i]
		var j := Vector2(k.position.x - p.x, k.position.z - p.z).length()
		if j > 36.0:
			continue
		k.rotation.y += dt * 2.2
		k.position.y = 1.0 + 0.07 * sin(g.waktu * 2.4 + i)
		if j < 1.15 and g.state == "play" and g.laga == null:
			_ambil(i)
			return

func _ambil(i: int) -> void:
	var k: Node3D = sisa[i]
	sisa.erase(i)
	var ada: Array = Data.jelajah.get("kartu", [])
	ada.append(i)
	Data.jelajah["kartu"] = ada
	var koin := 1000 if ada.size() == Cerita.KARTU.size() else (150 if ada.size() % 9 == 0 else 10)
	Data.koin += koin
	Data.simpan()
	Suara.main("naik" if koin > 10 else "koin", 0.9)
	g.hud.pesan("Kartu emas %d/%d" % [ada.size(), Cerita.KARTU.size()], "%d koin" % koin)
	var tw := k.create_tween().set_parallel()
	tw.tween_property(k, "position:y", 2.6, 0.5).set_trans(Tween.TRANS_BACK)
	tw.tween_property(k, "rotation:y", k.rotation.y + 12.0, 0.5)
	tw.tween_property(k, "scale", Vector3.ONE * 0.05, 0.5).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(k.queue_free)
