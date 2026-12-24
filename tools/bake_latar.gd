extends Node3D
## Memotret arena kosong sekali untuk latar menu. Jalankan tools/bake_latar.tscn, lalu olah dengan tools/olah_latar.py.
const Lapangan = preload("res://scripts/field.gd")
func _ready() -> void:
	Lapangan.warna_rumah = Color("1f6fd1")
	Lapangan.build(self, 2, "arena")
	var c := Camera3D.new()
	c.fov = 44
	add_child(c)
	c.position = Vector3(-13.0, 1.7, 0.0)
	c.look_at(Vector3(10, 2.6, 0), Vector3.UP)
	c.current = true
	Lapangan.set_riuh(0.0)
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("KELUAR"))
	get_tree().quit()
