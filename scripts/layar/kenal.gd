extends "res://scripts/layar/dasar.gd"
## Kenalkan stik: tombolnya ditekan satu per satu mengikuti gambar. Lihat scripts/kenal.gd.

const Kenal = preload("res://scripts/kenal.gd")
const ARAH := {"ATAS": Vector2(0, -1), "KANAN": Vector2(1, 0)}
var kenal

func isi() -> void:
	kepala("Kenalkan stik", "Untuk stik yang tombolnya terasa acak, misalnya stik PS2 dengan konverter USB", null, "stik")
	var alat := Input.get_connected_joypads()
	if alat.is_empty():
		_panel().add_child(paragraf("Belum ada stik yang terbaca. Colokkan dulu, lalu buka lagi layar ini.", 20, UI.KAIN))
	else:
		mulai(Pad.alat_terakhir if Pad.alat_terakhir in alat else alat[0])

func _panel() -> VBoxContainer:
	return panel(Rect2(w * 0.5 - 330, 150, 660, 0), "", {}, 14)

func mulai(alat: int) -> void:
	var v := _panel()
	kenal = Kenal.new(alat)
	Pad.lepas()
	Kenal.pasang(kenal.alat, "")
	Pad.kenal = kenal
	var gambar := Control.new()
	gambar.custom_minimum_size = Vector2(0, 190)
	gambar.draw.connect(_gambar.bind(gambar))
	var nm := tulisan(kenal.nama, 17, UI.SAMAR)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	v.add_child(gambar)
	var t := tulisan("", 27, UI.KAIN, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var ke := tulisan("", 17, UI.SAMAR)
	ke.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ke)
	var tampil := func() -> void:
		t.text = kenal.langkah()[2]
		ke.text = "%d dari %d. Stik PS2: nyalakan dulu tombol Analog." % [kenal.i + 1, Kenal.LANGKAH.size()]
		gambar.queue_redraw()
	tampil.call()
	kenal.maju.connect(func() -> void:
		Suara.main("klik", 0.6)
		tampil.call())
	kenal.selesai.connect(_beres)
	var b := baris(12)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	var lewat := UI.button("Tidak ada tombol ini", Color.WHITE, Vector2(230, 50), 18)
	lewat.pressed.connect(kenal.lewati)
	b.add_child(lewat)
	var batal := UI.button("Batal", Color.WHITE, Vector2(150, 50), 18)
	batal.pressed.connect(func() -> void: app.show_screen("stik"))
	b.add_child(batal)
	v.add_child(b)

func _beres(peta: String) -> void:
	Settings.stik_kenal[kenal.guid] = peta
	Settings.save_settings()
	Suara.main("koin", 0.6)
	app.toast("Stiknya sudah dikenal. Coba di lapangan.")
	app.show_screen("stik")

func _exit_tree() -> void:
	if kenal != null:
		Pad.kenal = null
		Kenal.pasang(kenal.alat, Settings.stik_kenal.get(kenal.guid, ""))

func _process(dt: float) -> void:
	super(dt)
	if kenal != null:
		kenal.detik(dt)

func _gambar(ci: Control) -> void:
	var l: Array = kenal.langkah()
	if l.is_empty():
		return
	var c := ci.size * 0.5
	if ARAH.has(l[1]):      # tombol arah berbentuk silang, yang diminta menyala
		for a in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
			ci.draw_rect(Rect2(c + a * 48.0 - Vector2(23, 23), Vector2(46, 46)), UI.KUNYIT if a == ARAH[l[1]] else Color("3b4454"))
		ci.draw_rect(Rect2(c - Vector2(25, 25), Vector2(50, 50)), Color("3b4454"))
	elif l[1] == "R":       # stik kanan dengan panah
		var a := Vector2(1, 0) if l[0] == "rightx" else Vector2(0, -1)
		ci.draw_circle(c, 62, Color("11151d"), true, -1.0, true)
		ci.draw_arc(c, 62, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.0, true)
		ci.draw_circle(c + a * 24.0, 34, Color("3b4454"), true, -1.0, true)
		var u := c + a * 88.0
		var n := a.orthogonal() * 14.0
		ci.draw_colored_polygon(PackedVector2Array([u - a * 9.0 + n, u + a * 13.0, u - a * 9.0 - n]), UI.KUNYIT)
	else:
		Pad.lambang(ci, l[1], c - Vector2(78, 0), 56)
		Pad.lambang(ci, l[1], c + Vector2(78, 0), 56, true)
