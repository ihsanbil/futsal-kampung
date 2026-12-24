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
	Data.klub["jalur"] = {"xp": 1130, "ambil": [0, 1, 2], "musim": 1}
	Data.runtun = 3
	Data.jurus = ["kilat"]
	Data.bintang = {"0": 3, "1": 2, "2": 1, "3": 3}
	Data.catat("gol", 9)
	Data.tim["latih"] = {"lari": 2, "tembak": 1}
	_contoh()
	var app = App.new()
	add_child(app)
	var datar := OS.get_environment("DATAR") != ""      # tanpa latar 3D: jauh lebih cepat
	get_viewport().disable_3d = true
	for l in OS.get_environment("LAYAR").split(","):
		var a := l.split(":")
		if a.size() > 1 and App.LAYAR.has(a[0]) and "_kini" in App.LAYAR[a[0]]:
			App.LAYAR[a[0]].set("_bab" if a[0] == "orang" else "_kini", int(a[1]))
		if a[0] == "vs":
			app.buka_vs(a[1] if a.size() > 1 and a[1] != "" else "bebas", 4)
			if a.size() > 2:
				app.vs["cara"] = int(a[2])
				app.vs["tab"] = 1
		if a[0] == "mabar":
			app._mabar["langkah"] = ["", "cari", "tuan", "tamu"][int(a[1]) if a.size() > 1 else 0]
			Mabar.ruang = {"192.168.1.7": {"nama": "Putra Cibening", "cocok": true, "t": 0}}
			Mabar.teman_tim = Mabar.rapikan(Data.tim_laga(app.semua_tim()[9])) if a.size() > 2 else {}
		if a[0] == "masuk":
			var ms = app.Masuk.new()
			ms.tim = [Data.tim_laga(Data.tim), Data.tim_laga(app.semua_tim()[9])]
			ms.judul = "Piala antar-RT, semifinal"
			ms.tempat = "GOR"
			add_child(ms)
			ms.siap = true
			ms._t = 1.0
		else:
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

## Isi klub seolah sudah lama dimainkan: beberapa laga turnamen dan riwayatnya.
func _contoh() -> void:
	Data.tingkat_terbuka = 3
	Data.mulai_karier(2)
	Data.klub["piala"] = {"1": 2, "2": 1}
	for s in [[3, 1], [2, 2], [4, 0], [2, 1]].slice(0, int(OS.get_environment("LAGA")) if OS.get_environment("LAGA") != "" else 4):
		Data.siapkan_ronde()
		var l: Dictionary = Data.karier["laga"][Data.laga_berikut()]
		var lawan: Dictionary = Data.tim_karier(l["b"] if l["a"] == 0 else l["a"])
		var rapor := [{"i": 4, "nama": "Asep", "nomor": 5, "gol": s[0] - 1, "umpan": 0, "nilai": 7.9}, {"i": 2, "nama": "Budi", "nomor": 7, "gol": 1, "umpan": s[0] - 1, "nilai": 7.4}]
		Data.runtun = Data.runtun + 1 if s[0] > s[1] else 0
		Data.catat_rapor(rapor, 4)
		Data.Klub.catat({"skor": s, "pen": null}, Data.tim_laga(lawan), "Liga kelurahan, " + String(l["fase"]))
		Data.hasil_karier(s[0], s[1], null, [rapor, []])
		Data.Klub.cek_target(Data.karier, s)
