extends CanvasLayer
## Layar pembuka: bahan game dimuat satu per satu supaya bilahnya sesuai kemajuan yang sebenarnya, lalu menu muncul.

const Poni = preload("res://scripts/poni.gd")
const UI = preload("res://scripts/ui.gd")
const GAMBAR := preload("res://assets/menu/muat.jpg")
const LOGO_HAQ := preload("res://assets/menu/haq.svg")
const LOGO_GODOT := preload("res://assets/menu/godot.svg")
## Yang berat didahulukan sendiri-sendiri. Yang terakhir harus adegan utama.
const BAHAN := ["res://assets/menu/latar.jpg", "res://assets/menu/logo.png", "res://assets/pemain.glb", "res://assets/pemain/kulit_a.jpg", "res://assets/pemain/kulit_b.jpg",
	"res://assets/pemain/kulit_n.png", "res://assets/pemain/kain_n.png", "res://assets/rambut.glb", "res://assets/perlengkapan.glb", "res://assets/gerakan.res", "res://assets/tangan.res",
	"res://assets/jauh.res", "res://scripts/rupa.gd", "res://scripts/player.gd", "res://assets/bahan/warna.png", "res://assets/bahan/rupa.png", "res://assets/bahan/papan.png",
	"res://assets/bahan/langit_sore.jpg", "res://assets/semen/halus_a.jpg", "res://assets/semen/halus_n.png", "res://assets/penonton/warna.png", "res://assets/penonton/topeng.png",
	"res://scripts/field.gd", "res://scripts/ball.gd", "res://scripts/hud.gd", "res://scripts/otak.gd", "res://scripts/papan_laga.gd", "res://scripts/match.gd",
	"res://scripts/layar/tim.gd", "res://scripts/layar/orang.gd", "res://scripts/layar/turnamen.gd", "res://scripts/layar/toko.gd", "res://scripts/layar/transfer.gd", "res://scenes/main.tscn"]
const SINGKAT := 1.3      # detik; HP cepat pun sempat melihat bilahnya penuh

var _simpan := []          # ditahan sampai menu memakainya
var _maju := 0.0           # kemajuan sebenarnya, 0 sampai 1
var _isi := 0.0            # yang tergambar, mengejar kemajuan
var _t := 0.0
var _papan: Papan

class Papan extends Control:
	var isi := 0.0
	var t := 0.0
	func _draw() -> void:
		var s := size
		var g := GAMBAR.get_size()
		var k := maxf(s.x / g.x, s.y / g.y)
		var r := Rect2((s - g * k) * Vector2(0.5, 0.72), g * k)      # di layar lebar kaki pemainnya tetap di atas bilah
		draw_texture_rect(GAMBAR, r, false)
		# logo studio di kiri bawah dan penanda mesin di kanan bawah, di atas tulisan kaki
		var skala := clampf(s.y / 800.0, 0.6, 1.4)
		var tepi := Vector2(28, 28) + Poni.tepi(s)
		var haq := Vector2(300.0, 300.0 * LOGO_HAQ.get_size().y / LOGO_HAQ.get_size().x) * skala
		draw_texture_rect(LOGO_HAQ, Rect2(Vector2(tepi.x, s.y - 44.0 - haq.y), haq), false)
		var godot := Vector2(190.0, 190.0 * LOGO_GODOT.get_size().y / LOGO_GODOT.get_size().x) * skala
		draw_texture_rect(LOGO_GODOT, Rect2(Vector2(s.x - tepi.y - godot.x, s.y - 44.0 - godot.y), godot), false)
		var p := Rect2((s.x - 560.0) * 0.5, s.y - 120.0, 560, 76)
		var kotak := StyleBoxFlat.new()
		kotak.bg_color = Color(0.13, 0.19, 0.26, 0.62)
		kotak.border_color = Color(0.62, 0.74, 0.86, 0.45)
		kotak.set_border_width_all(2)
		kotak.set_corner_radius_all(9)
		kotak.anti_aliasing = true
		draw_style_box(kotak, p)
		var f := UI.badan(700)
		var a := "MENYIAPKAN PEMAIN DAN ARENA"
		var b := "%d%%" % roundi(isi * 100.0)
		var la := f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var x := s.x * 0.5 - (la + 62.0) * 0.5
		draw_string(f, Vector2(x, p.position.y + 32), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.KAIN)
		draw_string(f, Vector2(x + la + 12, p.position.y + 32), b, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.KUNYIT)
		# bilah: alur, isi biru ke jingga, lalu ujung yang berpijar
		var q := Rect2(p.position + Vector2(18, 46), Vector2(p.size.x - 36.0, 18))
		var alur := StyleBoxFlat.new()
		alur.bg_color = Color(0.03, 0.06, 0.10, 0.85)
		alur.border_color = Color(UI.KUNYIT, 0.55)
		alur.set_border_width_all(2)
		alur.set_corner_radius_all(9)
		draw_style_box(alur, q)
		var d := q.grow(-4)
		var lb := d.size.x * isi
		var jr := d.size.y * 0.5
		if lb > jr * 2.0:
			var n := 24
			for i in n:
				var u0 := float(i) / n
				var u1 := float(i + 1) / n
				var c := UI.KUNYIT.lerp(UI.CABAI, smoothstep(0.25, 0.85, (u0 + u1) * 0.5 * isi)).lightened(0.12)
				var x0 := d.position.x + jr + (lb - jr * 2.0) * u0
				draw_rect(Rect2(x0, d.position.y, (lb - jr * 2.0) / n + 0.6, d.size.y), c)
			draw_circle(Vector2(d.position.x + jr, d.get_center().y), jr, UI.KUNYIT.lightened(0.12), true, -1.0, true)
			var w := UI.KUNYIT.lerp(UI.CABAI, smoothstep(0.25, 0.85, isi)).lightened(0.12)
			var uj := Vector2(d.position.x + lb - jr, d.get_center().y)
			draw_circle(uj, jr, w, true, -1.0, true)
			draw_rect(Rect2(d.position + Vector2(jr, 1), Vector2(lb - jr * 2.0, 3)), Color(1, 1, 1, 0.35))
			if isi < 0.999:
				for i in 4:
					draw_circle(uj, 6.0 + i * 5.0, Color(1.0, 0.72, 0.35, 0.16), true, -1.0, true)
				for i in 0 if Settings.kurangi_gerak else 7:      # percik diam saat Kurangi gerak, bilahnya tetap jalan
					var u := fposmod(t * 1.7 + i * 0.37, 1.0)
					draw_circle(uj + Vector2(-6.0 + 20.0 * u, sin(i * 2.4) * 20.0 * u), 2.2 * (1.0 - u), Color(1.0, 0.8, 0.45, 1.0 - u), true, -1.0, true)
		var fk := UI.badan(600)
		draw_string(fk, Vector2(tepi.x, s.y - 16), "Versi %s" % ProjectSettings.get_setting("application/config/version", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UI.KAIN, 0.75))
		draw_string(fk, Vector2(0, s.y - 16), "Dibuat oleh Bilhaqtech", HORIZONTAL_ALIGNMENT_CENTER, s.x, 16, Color(UI.KAIN, 0.75))
		draw_string(fk, Vector2(0, s.y - 16), "@haqstudioid", HORIZONTAL_ALIGNMENT_RIGHT, s.x - tepi.y, 16, Color(UI.KAIN, 0.75))

func _ready() -> void:
	_papan = Papan.new()
	_papan.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_papan)
	if Settings.kurangi_gerak:
		_papan.modulate = Color.WHITE
	else:
		_papan.modulate = Color(0.35, 0.4, 0.45)
		create_tween().tween_property(_papan, "modulate", Color.WHITE, 0.35)
	_muat()

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)      # satu langkah muat yang lama tidak membuat bilahnya melompat
	_t += dt
	_isi = move_toward(_isi, minf(_maju, _t / SINGKAT), dt * 1.6)
	_papan.isi = _isi
	_papan.t = _t
	_papan.queue_redraw()

func _muat() -> void:
	for i in 3:      # gambarnya tampil dulu
		await get_tree().process_frame
	for i in BAHAN.size():
		_simpan.append(load(BAHAN[i]))
		_maju = float(i + 1) / BAHAN.size()
		await get_tree().process_frame
	while _isi < 0.999:
		await get_tree().process_frame
	var menu: Node = (_simpan[-1] as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	for i in 3:
		await get_tree().process_frame
	if Settings.kurangi_gerak:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(_papan, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
