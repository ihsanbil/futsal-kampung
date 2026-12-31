extends RefCounted
## Benda kecil untuk misi: lingkaran tujuan, barang yang dipungut, barang di tangan, sasaran tendangan, kartu emas.

const Lapangan = preload("res://scripts/field.gd")
const Barang = preload("res://scripts/barang.gd")
const CAHAYA := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 warna : source_color = vec4(1.0, 0.76, 0.1, 1.0);
void fragment() {
	float t = clamp(UV.y * 2.0, 0.0, 1.0);
	ALBEDO = warna.rgb;
	ALPHA = warna.a * (0.80 * t * t + 0.40 * smoothstep(0.93, 1.0, t));
}
"""
static var _cahaya: Shader = null

## Lingkaran cahaya berdiri di tanah, seperti penanda tujuan di GTA.
static func lingkar(r: float, w: Color) -> Node3D:
	if _cahaya == null:
		_cahaya = Shader.new()
		_cahaya.code = CAHAYA
	var c := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = 0.9
	m.cap_top = false
	m.cap_bottom = false
	m.radial_segments = 40
	m.rings = 1
	c.mesh = m
	var b := ShaderMaterial.new()
	b.shader = _cahaya
	b.set_shader_parameter("warna", w)
	c.material_override = b
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.custom_aabb = AABB(Vector3(-r, -0.5, -r), Vector3(r * 2.0, 1.4, r * 2.0))
	var n := Node3D.new()      # titik asalnya di tanah
	n.add_child(c)
	c.position.y = 0.47
	return n

static func _jadikan(t) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	t.st.index()
	mi.mesh = t.st.commit()
	var b := StandardMaterial3D.new()
	b.vertex_color_use_as_albedo = true
	b.vertex_color_is_srgb = true
	b.roughness = 0.7
	mi.material_override = b
	return mi

static func _barang(n: String, skala := 1.0) -> Node3D:
	var m: Mesh = Barang.mesh(n)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = Transform3D(Barang.arah(n).scaled(Vector3.ONE * skala), Vector3.ZERO)
	return mi

## Barang yang dipungut di tanah. Kilau kecil di atasnya supaya kelihatan dari jauh.
static func benda(apa: String) -> Node3D:
	var n := Node3D.new()
	var t = Lapangan.Tukang.new()
	match apa:
		"gundukan":
			t.bola(Vector3(0, 0.02, 0), Vector3(0.42, 0.20, 0.36), Color("6b4a30"), 14, 8)
			t.bola(Vector3(0.22, 0.02, 0.12), Vector3(0.2, 0.12, 0.2), Color("5a3d27"), 10, 7)
		"foto":
			t.kotak(Vector3(0.17, 0.008, 0.13), Vector3(0, 0.02, 0), Color("f3efe2"))
			t.kotak(Vector3(0.14, 0.006, 0.10), Vector3(0, 0.026, 0), Color("6d5a45"))
		"kertas":
			t.kotak(Vector3(0.21, 0.008, 0.29), Vector3(0, 0.02, 0), Color("efe3bd"))
			for i in 5:
				t.kotak(Vector3(0.15, 0.003, 0.008), Vector3(0, 0.026, -0.1 + 0.05 * i), Color("5c5140"))
		"bola":
			t.bola(Vector3(0, 0.11, 0), Vector3.ONE * 0.11, Color("f2efe6"), 18, 12)
			for i in 5:
				var u := Vector3(cos(TAU * i / 5.0), 0.35 * (-1.0 if i % 2 == 0 else 1.0), sin(TAU * i / 5.0)).normalized()
				t.bola(Vector3(0, 0.11, 0) + u * 0.082, Vector3.ONE * 0.034, Color("22252c"), 8, 6)
		"bungkus":
			t.kotak(Vector3(0.34, 0.13, 0.26), Vector3(0, 0.065, 0), Color("b98a55"))
			t.kotak(Vector3(0.345, 0.135, 0.03), Vector3(0, 0.066, 0), Color("d43a32"))
			t.kotak(Vector3(0.03, 0.135, 0.265), Vector3(0, 0.066, 0), Color("d43a32"))
		"kunci":
			t.tabung(Vector3(-0.08, 0.03, 0), Vector3(0.05, 0.03, 0), 0.012, 0.012, Color("b9bec4"), 8)
			t.tabung(Vector3(0.05, 0.03, 0), Vector3(0.10, 0.03, 0), 0.028, 0.028, Color("d8b04c"), 10)
		_:      # jejak
			for i in 3:
				t.bola(Vector3(-0.2 + 0.2 * i, 0.012, 0.09 * (1 if i % 2 == 0 else -1)), Vector3(0.05, 0.008, 0.11), Color("4a3a2a"), 10, 6)
	n.add_child(_jadikan(t))
	var c := lingkar(0.34, Color(1.0, 0.86, 0.4, 0.75))
	c.scale.y = 0.55
	n.add_child(c)
	return n

## Barang di telapak kanan; ukurannya kecil supaya tidak menembus badan.
static func di_tangan(apa: String) -> Node3D:
	var n := Node3D.new()
	var b: Node3D = null
	var t = Lapangan.Tukang.new()
	match apa:
		"kresek", "karung", "jaring":
			b = _barang({"kresek": "tas_belanja", "karung": "tas", "jaring": "tas_belanja"}[apa], {"kresek": 0.8, "karung": 0.7, "jaring": 0.9}[apa])
			if b == null:
				t.bola(Vector3(0, -0.02, 0), Vector3(0.11, 0.15, 0.08), Color("e9e6dc") if apa != "karung" else Color("a88a5a"), 12, 9)
				t.tabung(Vector3(0, 0.11, 0), Vector3(0, 0.19, 0), 0.03, 0.012, Color("e9e6dc"), 8)
			else:
				b.position.y = -0.36
		"kotak":
			b = _barang("kardus", 0.55)
			if b == null:
				t.kotak(Vector3(0.3, 0.2, 0.22), Vector3(0, 0, 0), Color("b98a55"))
		"bola":
			t.bola(Vector3.ZERO, Vector3.ONE * 0.105, Color("f2efe6"), 16, 12)
		_:
			t.kotak(Vector3(0.21, 0.29, 0.006), Vector3(0, 0, 0), Color("efe3bd"))
	n.add_child(b if b != null else _jadikan(t))
	# titik gantungnya di telapak; barangnya tegak terhadap dunia, diatur gantung.gd
	var h := preload("res://scripts/gantung.gd").new()
	h.add_child(n)
	h.jarak = {"bola": Vector3(0, 0.02, 0.1), "kertas": Vector3(0, 0.05, 0.08), "kotak": Vector3(0, -0.12, 0.0)}.get(apa, Vector3(0, -0.12, 0.0))
	return h

## Sasaran tendangan di ketinggian tertentu, menghadap penendang.
static func sasaran(apa: String, di: Vector3, dari: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = di
	var t = Lapangan.Tukang.new()
	match apa:
		"kaleng":
			var tiang = Lapangan.Tukang.new()
			tiang.tabung(Vector3(0, -di.y, 0), Vector3(0, -0.12, 0), 0.05, 0.045, Color("7a5a3a"), 8)
			tiang.kotak(Vector3(0.26, 0.03, 0.26), Vector3(0, -0.12, 0), Color("8a6a45"))
			var p := _jadikan(tiang)
			p.name = "Tiang"
			n.add_child(p)
			t.tabung(Vector3(0, -0.10, 0), Vector3(0, 0.10, 0), 0.075, 0.075, Color("c8202a"), 16)
			t.tabung(Vector3(0, -0.03, 0), Vector3(0, 0.05, 0), 0.077, 0.077, Color("f3efe2"), 16)
		"sakelar":
			t.kotak(Vector3(0.22, 0.30, 0.06), Vector3.ZERO, Color("e9e6dc"))
			t.kotak(Vector3(0.09, 0.14, 0.05), Vector3(0, 0, 0.03), Color("d6252c"))
		_:
			for i in 4:
				t.tabung(Vector3(0, 0, 0.006 * i), Vector3(0, 0, 0.006 * i + 0.012), 0.36 - 0.09 * i, 0.36 - 0.09 * i, Color("f4f1e6") if i % 2 == 0 else Color("d6252c"), 32)
	var isi := _jadikan(t)
	isi.name = "Isi"
	n.add_child(isi)
	var a := dari - di
	n.rotation.y = atan2(a.x, a.z)
	return n

static func jatuhkan(n: Node3D, v: Vector3) -> void:
	var isi: Node3D = n.get_node("Isi")
	var tw := isi.create_tween().set_parallel()
	var arah := (n.global_basis.inverse() * v.limit_length(12.0)) * 0.16
	tw.tween_property(isi, "position:x", arah.x, 0.6)
	tw.tween_property(isi, "position:z", arah.z, 0.6)
	tw.tween_property(isi, "position:y", 0.1 - n.position.y, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(isi, "rotation", Vector3(7.0, 2.0, 3.0), 0.6)

static func kartu() -> Node3D:
	var t = Lapangan.Tukang.new()
	t.kotak(Vector3(0.24, 0.34, 0.012), Vector3.ZERO, Color("e8b93a"))
	t.kotak(Vector3(0.19, 0.28, 0.016), Vector3.ZERO, Color("fff1c0"))
	t.tabung(Vector3(0, 0.03, -0.011), Vector3(0, 0.03, 0.011), 0.06, 0.06, Color("d09a1a"), 20)
	var mi := _jadikan(t)
	(mi.material_override as StandardMaterial3D).metallic = 0.5
	(mi.material_override as StandardMaterial3D).roughness = 0.3
	(mi.material_override as StandardMaterial3D).emission_enabled = true
	(mi.material_override as StandardMaterial3D).emission = Color("6b4a08")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
