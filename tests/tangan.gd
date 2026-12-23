extends Node3D
## Lembar sikap tangan dari dekat: FOTO_DIR=/folder godot --path . res://tests/tangan.tscn
## Tanpa FOTO_DIR hanya memeriksa datanya.
const Pemain = preload("res://scripts/player.gd")
const Tangan = preload("res://scripts/tangan.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _ready() -> void:
	var m: Node3D = Pemain.MODEL.instantiate()
	add_child(m)
	Pemain.dandani(m, {}, 1)
	m.scale = Vector3.ONE
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	_periksa(sk)
	if OS.get_environment("FOTO_DIR") != "":
		await _foto(m, sk)
	print("TANGAN ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)

func _periksa(sk: Skeleton3D) -> void:
	for a in Tangan.AKSI:
		_cek(Pemain.AKSI.has(a), "aksi badan tidak ada: " + a)
		for b in Tangan.AKSI[a]:
			_cek(Tangan.SIKAP.has(b[1]) and Tangan.SIKAP.has(b[2]), "sikap tidak ada di " + a)
	# jari tidak boleh meloncat atau menekuk melebihi sendi manusia, termasuk saat berganti sikap
	var t := Tangan.new(sk, 3)
	var lalu := {}
	for n in Tangan.SIKAP:
		var d: Array = Tangan.SIKAP[n]
		_cek(Tangan.DATA.get_meta("klip")[d[0]]["l"].size() / 60.0 / 20.0 >= d[2] - 0.05, "potongan melewati ujung gerak: " + n)
		for i in 150:
			t.langkah(1.0 / 60.0, n, n)
			for s in ["l", "r"]:
				for j in Tangan.JARI:
					for k in 3:
						var b := "%s_%02d_%s" % [j, k + 1, s]
						var x := sk.find_bone(b)
						var q := sk.get_bone_pose_rotation(x)
						var beda := rad_to_deg(q.angle_to(sk.get_bone_rest(x).basis.get_rotation_quaternion()))
						_cek(q.is_normalized() and beda < 112.0, "%s %s menekuk %d derajat" % [n, b, beda])
						if lalu.has(b):
							var laju := rad_to_deg(q.angle_to(lalu[b]))
							_cek(laju < 24.0, "%s %s meloncat %d derajat" % [n, b, laju])
						lalu[b] = q

func _foto(m: Node3D, sk: Skeleton3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("33405a")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.7, 0.72, 0.8)
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 22.0
	add_child(cam)
	cam.make_current()
	for s in ["l", "r"]:
		sk.set_bone_pose_rotation(sk.find_bone("upperarm_" + s), sk.get_bone_rest(sk.find_bone("upperarm_" + s)).basis.get_rotation_quaternion())
	var lembar: Image
	var i := 0
	for n in Tangan.SIKAP:
		for sisi in 2:
			var t := Tangan.new(sk, 0)
			for f in 70:
				t.langkah(1.0 / 60.0, n, n)
			var h := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_l"))
			var ujung := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("middle_01_l")).origin
			var jari := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("index_01_l")).origin
			var x := (ujung - h.origin).normalized()
			var z := x.cross((jari - ujung).normalized()).normalized()
			var arah := z if sisi == 0 else -z
			cam.look_at_from_position(ujung + arah * 0.75 + (jari - ujung).normalized() * 0.3, ujung + x * 0.02, x)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var g := get_viewport().get_texture().get_image()
			g.resize(200, 200)
			if lembar == null:
				lembar = Image.create(1600, 800, false, g.get_format())
			lembar.blit_rect(g, Rect2i(0, 0, 200, 200), Vector2i(200 * (i % 8), 200 * (i / 8)))
			i += 1
	lembar.save_png(OS.get_environment("FOTO_DIR") + "/tangan.png")
