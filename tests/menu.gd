extends Node
## Foto cepat layar menu saja: LAYAR="beranda,karier,cepat,latihan,tim:0,tim:1,tim:2,tim:3,tantangan,atur".
const App = preload("res://scripts/main.gd")
func _ready() -> void:
	var dir := OS.get_environment("FOTO_DIR")
	if OS.get_environment("KUALITAS") != "":
		Settings.quality = int(OS.get_environment("KUALITAS"))
	Data.koin = 420
	Data.level = 11
	Data.xp = 300
	Data.runtun = 3
	Data.jurus = ["kilat"]
	Data.bintang = {"0": 3, "1": 2, "2": 1, "3": 3}
	Data.catat("gol", 9)
	Data.tim["latih"] = {"lari": 2, "tembak": 1}
	var app = App.new()
	add_child(app)
	var datar := OS.get_environment("DATAR") != ""      # tanpa latar 3D: jauh lebih cepat
	get_viewport().disable_3d = true
	for l in OS.get_environment("LAYAR").split(","):
		var a := l.split(":")
		if a.size() > 1 and a[0] == "tim":
			app._tab_tim = int(a[1])
		if a[0] == "vs":
			app.buka_vs(a[1] if a.size() > 1 and a[1] != "" else "bebas", 4)
			if a.size() > 2:
				app.vs["cara"] = int(a[2])
				app.vs["tab"] = 1
		app.show_screen(a[0])
		if a[0] == "tombol" and a.size() > 1:      # contoh satu tombol dipilih
			app._screen.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.get_script() == app.TataTombol)[0].pilih = "oper"
		if a.size() > 2 and a[0] == "tim":
			app._peragakan(a[2])      # contoh selebrasi, dipotret di tengah geraknya
		await get_tree().create_timer(1.3).timeout
		get_viewport().disable_3d = datar
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/menu-%s.png" % [dir, l.replace(":", "")])
		get_viewport().disable_3d = true
	get_tree().quit()
