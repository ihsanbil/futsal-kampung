extends Object
## Uji di iPhone tiruan: langsung membuka satu bagian game supaya bisa difoto, dan mencoba pembuat video golnya.
## Dipanggil main.gd kalau ada UJI_BUKA=beranda|laga|jelajah; di HP pemain variabel itu tidak pernah ada.

static func jalan(app: Node) -> void:
	Data.awal_selesai = true
	app.mode = "offline"
	var f := FileAccess.open("user://uji.txt", FileAccess.WRITE)
	f.store_line("layar %s aman %s poni %s" % [DisplayServer.window_get_size(), DisplayServer.get_display_safe_area(), app.Poni.tepi(app._penuh())])
	f.store_line("gambar %s %s, mutu %d" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name(), Settings.grafis])
	f.store_line("video %s" % _video())
	f.store_line("internet %s" % ("ya" if Online.update_web != null else "tidak"))
	f.close()
	match OS.get_environment("UJI_BUKA"):
		"laga":
			app.mulai_vs()
		"jelajah":
			app.buka_jelajah()
		var l:
			app.show_screen(l)

static func _video() -> String:
	if not ClassDB.class_exists("PerekamVideo"):
		return "tidak ada"
	var r = ClassDB.instantiate("PerekamVideo")
	if not r.mulai(320, 180, 30, 800):
		return "gagal mulai"
	var isi := PackedByteArray()
	isi.resize(320 * 180 * 4)
	for i in 30:
		isi.fill(i * 8)
		if not r.bingkai(isi):
			return "gagal di gambar %d" % i
	var h: PackedByteArray = r.selesai()
	return "jadi %d byte, %s" % [h.size(), h.slice(4, 8).get_string_from_ascii()]
