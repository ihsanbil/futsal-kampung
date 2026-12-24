extends Node
## Mengukur lama tiap bahan pembuka dimuat: godot --headless --path . res://tests/ukur_muat.tscn
func _ready() -> void:
	print("mulai ", Time.get_ticks_msec())
	var simpan := []
	for p in load("res://scripts/pembuka.gd").BAHAN if ResourceLoader.exists("res://scripts/pembuka.gd") else ["res://scripts/ui.gd", "res://scripts/rupa.gd", "res://scripts/player.gd", "res://scripts/field.gd", "res://scripts/match.gd", "res://scenes/main.tscn"]:
		var t := Time.get_ticks_usec()
		var ada := ResourceLoader.has_cached(p)
		simpan.append(load(p))
		print("%7.1f ms  %s %s" % [(Time.get_ticks_usec() - t) / 1000.0, p, "(sudah)" if ada else ""])
	var t2 := Time.get_ticks_usec()
	add_child(simpan[-1].instantiate())
	print("%7.1f ms  menu" % ((Time.get_ticks_usec() - t2) / 1000.0))
	get_tree().quit()
