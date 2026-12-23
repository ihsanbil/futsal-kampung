extends Node3D
## Memotret penonton dari model pemain ke assets/penonton/ (warna.png dan topeng.png): 16 orang x 4 sikap.
## Baris: duduk tangan di depan, duduk santai, berdiri tepuk tangan, berdiri bersorak. Topeng merah = baju yang boleh diwarnai.
## Jalankan: KELUAR=folder xvfb-run godot --path . --rendering-method mobile res://tools/foto_warga.tscn
const Pemain = preload("res://scripts/player.gd")
const ORANG := 16
const SEL := Vector2i(128, 256)
const LEBAR := 1.15
const CELANA := [Color("23262d"), Color("2c3a52"), Color("4a4438"), Color("1a1a1e"), Color("5a5d63")]
const KERUDUNG := [Color("15151a"), Color("c9b79a"), Color("26304f"), Color("6d2230"), Color("b98a86"), Color("e2ddd2")]
const TUDUNG := """shader_type spatial;
render_mode cull_disabled;
uniform vec3 warna : source_color;
uniform bool topeng = false;
varying vec3 p;
void vertex() { p = VERTEX; VERTEX += NORMAL * 0.02; }
void fragment() {
	vec2 q = (p.xy - vec2(0.0, 1.665)) / vec2(0.066, 0.088);
	if (p.z > 0.02 && dot(q, q) < 1.0) discard;
	ALBEDO = topeng ? vec3(0.0) : warna; ROUGHNESS = 0.9;
}"""

func _miring(sk: Skeleton3D, n: String, sudut: float) -> void:
	var i := sk.find_bone(n)
	var g := sk.get_bone_global_pose(i)
	g.basis = Basis(Vector3.RIGHT, deg_to_rad(sudut)) * g.basis
	sk.set_bone_global_pose(i, g)

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SEL.x * ORANG, SEL.y)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8d2e4")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 24, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = LEBAR * 2.0
	vp.add_child(cam)
	cam.position = Vector3(0, 1.08, 0) + Vector3(0, sin(0.16), cos(0.16)) * 12.0
	cam.look_at(Vector3(0, 1.08, 0))
	var warna := Image.create(vp.size.x, SEL.y * 4, false, Image.FORMAT_RGBA8)
	var topeng := Image.create(vp.size.x, SEL.y * 4, false, Image.FORMAT_RGBA8)
	var merah := StandardMaterial3D.new()
	merah.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	merah.albedo_color = Color.RED
	var hitam := merah.duplicate()
	hitam.albedo_color = Color.BLACK
	var hitam_sepatu := StandardMaterial3D.new()
	hitam_sepatu.albedo_color = Color("2a2624")
	var sh := Shader.new()
	sh.code = TUDUNG
	for baris in 4:
		var semua := []
		for i in ORANG:
			var m: Node3D = Pemain.MODEL.instantiate()
			vp.add_child(m)
			m.position.x = (i - (ORANG - 1) * 0.5) * LEBAR
			m.rotation_degrees.y = [-14, 8, 20, -5, 12, -20, 3][(i + baris) % 7]
			var cl: Color = CELANA[i % CELANA.size()]
			Pemain.dandani(m, {"Jersey": Color("dedede"), "Aksen": Color("7c7f86"), "Celana": cl, "Kaos kaki": cl, "Motif": 0}, i * 3 + 1)
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				for k in mi.mesh.get_surface_count():
					if mi.mesh.surface_get_material(k) != null and mi.mesh.surface_get_material(k).resource_name == "Sepatu":
						mi.set_surface_override_material(k, hitam_sepatu)
			var ap := Pemain.pasang_gerakan(m)
			ap.play("g/" + ["pegang", "diam", "pegang", "sorak"][baris])
			ap.seek(0.12 * i, true)
			ap.pause()
			m.get_node("Rupa").ekspresi = ["fokus", "biasa", "senang", "teriak"][baris]
			m.get_node("Rupa")._kedip_t = 99.0
			var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
			if baris < 2:
				var pel := sk.find_bone("pelvis")
				var g := sk.get_bone_global_pose(pel)
				g.origin.y -= 0.44
				sk.set_bone_global_pose(pel, g)
				for s in ["_l", "_r"]:
					_miring(sk, "thigh" + s, -80.0)
					_miring(sk, "calf" + s, 86.0)
			if i % 3 == 0:
				_kerudung(m, sk, sh, KERUDUNG[(i / 3) % KERUDUNG.size()])
			semua.append(m)
		for i in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		warna.blit_rect(vp.get_texture().get_image(), Rect2i(Vector2i.ZERO, vp.size), Vector2i(0, SEL.y * baris))
		for m in semua:
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				if mi.has_meta("tudung"):
					mi.material_override.set_shader_parameter("topeng", true)
					continue
				for k in mi.mesh.get_surface_count():
					var src := mi.mesh.surface_get_material(k)
					mi.set_surface_override_material(k, merah if src != null and src.resource_name == "Jersey" else hitam)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		topeng.blit_rect(vp.get_texture().get_image(), Rect2i(Vector2i.ZERO, vp.size), Vector2i(0, SEL.y * baris))
		for m in semua:
			m.free()
	warna.save_png(OS.get_environment("KELUAR") + "/warna.png")
	topeng.save_png(OS.get_environment("KELUAR") + "/topeng.png")
	get_tree().quit()

func _kerudung(m: Node3D, sk: Skeleton3D, sh: Shader, w: Color) -> void:
	var at := sk.get_node_or_null("Rambut") as BoneAttachment3D
	for c in at.get_children():
		c.free()
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("warna", w)
	var balik := sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
	var t := MeshInstance3D.new()
	t.mesh = (m.find_child("Kepala", true, false) as MeshInstance3D).mesh
	t.transform = balik
	var k := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085
	cm.bottom_radius = 0.2
	cm.height = 0.3
	k.mesh = cm
	k.transform = balik * Transform3D(Basis().scaled(Vector3(1, 1, 0.8)), Vector3(0, 1.43, 0.0))
	for x in [t, k]:
		x.material_override = mat
		x.set_meta("tudung", true)
		at.add_child(x)
