extends Node
## Layar pembuka: semua bahannya ada, bilahnya naik terus sampai penuh, lalu menu muncul. FOTO_DIR untuk memotretnya.
func _ready() -> void:
	var salah := 0
	var P = load("res://scripts/pembuka.gd")
	for b in P.BAHAN:
		if not ResourceLoader.exists(b):
			salah += 1
			print("PEMBUKA: GAGAL tidak ada ", b)
	# logo HAQ tampil selebar 300 kali skala layar; raster SVG-nya tidak boleh
	# sebesar viewBox aslinya (4343 piksel) karena boros memori video
	var logo: Vector2 = P.LOGO_HAQ.get_size()
	if logo.x > 1024.0 or absf(logo.x / logo.y - 4343.0 / 1104.0) > 0.05:
		salah += 1
		print("PEMBUKA: GAGAL raster logo HAQ ", logo)
	else:
		print("PEMBUKA: raster logo HAQ ", logo)
	await get_tree().process_frame
	reparent(get_tree().root)
	var p = load("res://scenes/pembuka.tscn").instantiate()
	get_tree().root.add_child(p)
	var dir := OS.get_environment("FOTO_DIR")
	var lalu := 0.0
	var foto := 0
	var n := 0
	while is_instance_valid(p) and n < 3000:
		await get_tree().process_frame
		n += 1
		if not is_instance_valid(p):
			break
		if p._isi < lalu:
			salah += 1
			print("PEMBUKA: GAGAL bilah mundur")
		lalu = p._isi
		if dir != "" and foto == 0 and lalu > 0.66:
			foto = 1
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir + "/pembuka.png")
	var menu := get_tree().current_scene
	if is_instance_valid(p) or lalu < 0.99 or menu == null or menu.get("_last_screen") not in ["beranda", "awal"]:
		salah += 1
		print("PEMBUKA: GAGAL menu tidak muncul, bilah %.2f" % lalu)
	print("PEMBUKA: SELESAI, salah %d" % salah)
	get_tree().quit(0 if salah == 0 else 1)
