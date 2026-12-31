extends Node3D
## Sepeda kampung yang bisa dinaiki. Ruang modelnya: x depan, y atas, z kanan.
## Selama dinaiki ia menempel di badan penunggangnya; begitu turun ia berdiri di tempat dengan standar.

const Medan = preload("res://scripts/medan.gd")
const Lapangan = preload("res://scripts/field.gd")
const Desa = preload("res://scripts/desa.gd")
const Naik = preload("res://scripts/naik.gd")
const POROS := Vector3(0.363, 0.70, 0)          # poros setang
const SUMBU := Vector3(-0.27, 0.963, 0)
const JARI := 0.336
const ENGKOL := 0.165
const TENGAH := Vector3(-0.08, 0.29, 0)
const SANTAI := 4.9
const NGEBUT := 8.4

static var _cat: StandardMaterial3D = null
static var _bentuk := {}                         # warna -> [rangka, kemudi, roda, engkol]
var orang = null                                 # yang menaiki
var laju := 0.0
var stang := 0.0
var engkol := 0.0
var tenaga_kayuh := 0.0                          # 0 meluncur, 1 mengayuh
var berdiri := 0.0
var miring := 0.0
var warna := Color("c22a2e")
var gunung := false                              # sepeda gunung: model sendiri, lebih kencang
var _poros := POROS
var _sumbu := SUMBU
var _jari := JARI
var _tengah := TENGAH
var _pijak := 0.125                              # jarak pedal dari tengah
var _genggam := Vector3(0.15, 1.032, 0.265)
var _sadel := Vector3(-0.255, 0.925, 0.0)
var _w := 0.0
var _badan: Node3D
var _kemudi: Node3D
var _roda := []
var _engkol: Node3D
var _naik = null
var _luluh: Tween = null

## Warna dari titik; bahan bangunan memakai letak dunia, jadi akan bergeser di benda yang berjalan.
static func bahan() -> StandardMaterial3D:
	if _cat == null:
		_cat = StandardMaterial3D.new()
		_cat.vertex_color_use_as_albedo = true
		_cat.vertex_color_is_srgb = true
		_cat.roughness = 0.38
		_cat.metallic = 0.12
		_cat.metallic_specular = 0.6
		_cat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _cat

static func _isi(w: Color) -> Array:
	var kunci := w.to_html()
	if not _bentuk.has(kunci):
		var tk := [Lapangan.Tukang.new(), Lapangan.Tukang.new(), Lapangan.Tukang.new(), Lapangan.Tukang.new()]
		Desa.rangka_sepeda(tk[0], Transform3D.IDENTITY, w, tk[1])
		Desa.roda_sepeda(tk[2], Transform3D.IDENTITY)
		var e = tk[3]
		for i in 14:
			var a0 := TAU * i / 14.0
			var a1 := TAU * (i + 1) / 14.0
			e.tabung(Vector3(cos(a0), sin(a0), 0) * 0.095 + Vector3(0, 0, 0.05), Vector3(cos(a1), sin(a1), 0) * 0.095 + Vector3(0, 0, 0.05), 0.009, 0.009, Color("8f9498"), 5)
		for s in [-1.0, 1.0]:
			e.tabung(Vector3(0, 0, s * 0.03), Vector3(0, 0, s * 0.075), 0.02, 0.02, Color("8f9498"), 7)
			e.tabung(Vector3(0, 0, s * 0.075), Vector3(s * ENGKOL, 0, s * 0.085), 0.013, 0.011, Color("c3c7ca"), 6)
		_bentuk[kunci] = tk.map(func(t) -> ArrayMesh:
			t.st.index()
			return t.st.commit())
	return _bentuk[kunci]

## Sepeda gunung: Asia 3D Assets, Pandhu Wibowo (CC BY 4.0), lewat tools/aset_asia.py. Pedalnya tetap rata.
## Yang diparkir berdiri di atas lantainya, bukan tenggelam di trotoar atau semen gang.
func _enter_tree() -> void:
	_di_lantai.call_deferred()

func _di_lantai() -> void:
	if orang == null and is_inside_tree() and absf(global_position.y) < 0.01:
		global_position.y = Medan.alas(global_position.x, global_position.z)
		reset_physics_interpolation()

func siap_gunung() -> void:
	gunung = true
	warna = Color("b3161c")
	_poros = Vector3(0.287, 0.899, 0)
	_sumbu = Vector3(-0.448, 0.894, 0)
	_jari = 0.350
	_tengah = Vector3(-0.163, 0.362, 0)
	_pijak = 0.15
	_genggam = Vector3(0.224, 1.070, 0.33)
	_sadel = Vector3(-0.24, 0.950, 0.0)
	_badan = Node3D.new()
	add_child(_badan)
	_kemudi = Node3D.new()
	_kemudi.position = _poros
	_badan.add_child(_kemudi)
	_engkol = Node3D.new()
	_engkol.position = _tengah
	_badan.add_child(_engkol)
	var s: Node = (load("res://assets/asia/gunung.gltf") as PackedScene).instantiate()
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var induk := _badan
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.visibility_range_end = 70.0
		match n:
			"steering":
				induk = _kemudi
			"cranks":
				induk = _engkol
			"wheel_front", "wheel_rear":
				induk = Node3D.new()
				induk.position = Vector3(0.612, 0.354, 0) - _poros if n == "wheel_front" else Vector3(-0.612, 0.354, 0)
				(_kemudi if n == "wheel_front" else _badan).add_child(induk)
				_roda.append(induk)
			"pedal":
				for sisi in [-1.0, 1.0]:
					var p := Node3D.new()
					p.name = "Pedal%d" % int(sisi + 1.0)
					_badan.add_child(p)
					var m := MeshInstance3D.new()
					m.mesh = mi.mesh
					m.visibility_range_end = 40.0
					m.basis = Basis(Vector3.UP, PI * (0.5 if sisi < 0.0 else -0.5))
					p.add_child(m)
				mi.free()
				continue
		induk.add_child(mi)
		mi.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	s.free()
	_gerak_bagian()

func _mesh(m: ArrayMesh, induk: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = bahan()
	mi.visibility_range_end = 70.0
	induk.add_child(mi)
	return mi

func siap(w: Color) -> void:
	warna = w
	var b := _isi(w)
	_badan = Node3D.new()
	add_child(_badan)
	_mesh(b[0], _badan)
	_kemudi = Node3D.new()
	_kemudi.position = POROS
	_badan.add_child(_kemudi)
	_mesh(b[1], _kemudi).position = -POROS
	for x in [Vector3(-0.52, JARI - 0.006, 0), Vector3(0.54, JARI - 0.006, 0) - POROS]:
		var r := Node3D.new()
		r.position = x
		(_badan if x.x < -0.4 else _kemudi).add_child(r)
		_mesh(b[2], r)
		_roda.append(r)
	_engkol = Node3D.new()
	_engkol.position = TENGAH
	_badan.add_child(_engkol)
	_mesh(b[3], _engkol)
	for s in [-1.0, 1.0]:      # pedal selalu rata
		var p := Node3D.new()
		p.name = "Pedal%d" % int(s + 1.0)
		_badan.add_child(p)
		var tk := Lapangan.Tukang.new()
		tk.kotak(Vector3(0.09, 0.024, 0.085), Vector3.ZERO, Color("222226"))
		_mesh(tk.st.commit(), p)
	_gerak_bagian()

## Titik pedal: sisi 1 kanan, -1 kiri.
func pedal(sisi: float) -> Vector3:
	return _tengah + Vector3(cos(engkol), -sin(engkol), 0) * ENGKOL * sisi + Vector3(0, 0, sisi * _pijak)

func gagang(sisi: float) -> Vector3:
	return _putar_setang(_genggam * Vector3(1, 1, sisi))

## Letak panggul di sadel, dan condong badannya: dipakai naik.gd.
func tempat_duduk() -> Vector3:
	return _sadel

func condong() -> float:
	return 0.30 + 0.10 * clampf(laju / 8.0, 0.0, 1.0)

func arah_jari(_sisi: float) -> Vector3:
	return Vector3(0.97, -0.22, 0.0)

## Telapak kaki naik turun mengikuti pedal; di motor rata di lantainya.
func berpedal() -> bool:
	return true

func _putar_setang(p: Vector3) -> Vector3:
	return _poros + Basis(_sumbu, stang) * (p - _poros)

func ke_kerangka() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE / orang.model.scale.y), Vector3.ZERO)

func _gerak_bagian() -> void:
	_kemudi.basis = Basis(_sumbu, stang)
	_engkol.basis = Basis(Vector3.BACK, -engkol)
	_badan.get_node("Pedal0").position = pedal(-1.0)
	_badan.get_node("Pedal2").position = pedal(1.0)

# ------------------------------------------------------------------ naik dan turun
func naiki(p) -> void:
	orang = p
	p.naik = self
	var ada := global_transform
	p.taruh(Vector3(ada.origin.x, 0, ada.origin.z), ada.basis.x * Vector3(1, 0, 1))
	reparent(p, false)
	laju = 0.0
	miring = 0.0
	_w = 0.0
	stang = 0.0
	_letak()
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	_naik = Naik.new()
	_naik.sepeda = self
	sk.add_child(_naik)
	sk.move_child(_naik, p.lembut.get_index() + 1)
	_naik.influence = 0.0
	if _luluh != null:
		_luluh.kill()
	_luluh = create_tween()
	_luluh.tween_property(_naik, "influence", 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func turuni() -> void:
	if orang == null:
		return
	var p = orang
	var ada := global_transform
	var maju: Vector3 = p.facing
	if _luluh != null:
		_luluh.kill()
	_naik.active = false
	_naik.queue_free()
	_naik = null
	p.naik = null
	p.model.rotation.z = 0.0
	orang = null
	reparent(p.get_parent(), false)
	stang = 0.35
	miring = 0.0
	laju = 0.0
	_gerak_bagian()
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-maju.z, maju.x)) * Basis(Vector3.RIGHT, -0.12), Vector3(ada.origin.x, Medan.alas(ada.origin.x, ada.origin.z), ada.origin.z))
	reset_physics_interpolation()
	p.taruh(p.global_position + p.kiri() * 0.62, maju)

func _letak() -> void:
	orang.model.rotation = Vector3(0, PI, miring)
	transform = Transform3D(Basis.from_euler(Vector3(0, PI, miring)) * Basis(Vector3.UP, -PI * 0.5), Vector3(0, orang.alas, 0))

# ------------------------------------------------------------------ jalan
const SIFAT := {"santai": SANTAI, "ngebut": NGEBUT, "tarikan": 3.4, "belok": 8.5, "lihat": 0.35, "moncong": 0.92}
const SIFAT_GUNUNG := {"santai": 5.9, "ngebut": 10.6, "tarikan": 4.3, "belok": 9.6, "lihat": 0.42, "moncong": 0.97}
func sifat() -> Dictionary:
	return SIFAT_GUNUNG if gunung else SIFAT

## Satu langkah fisika. mau = arah stik di dunia (panjang 0..1). Mengembalikan benar kalau menabrak.
func kayuh(mau: Vector3, ngebut: bool, dt: float) -> bool:
	var S := sifat()
	var p = orang
	var kuat := clampf(mau.length(), 0.0, 1.0)
	var dunia: World3D = p.get_world_3d()
	var dari: Vector3 = p.global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(dari, dari + p.facing * (1.25 + laju * float(S["lihat"])), 8)
	var h := dunia.direct_space_state.intersect_ray(q)
	var jauh: float = 9.0 if h.is_empty() else dari.distance_to(h["position"]) - float(S["moncong"])
	if kuat > 0.1 and jauh < 9.0:      # stiknya mendorong ke tembok: setangnya mengikuti arah tembok
		var n: Vector3 = (h["normal"] * Vector3(1, 0, 1)).normalized()
		var sisi := mau - n * mau.dot(n)
		if mau.dot(n) < 0.0 and sisi.length() > 0.12:
			mau = (sisi.normalized() + n * clampf(0.35 - jauh, 0.0, 0.35)).normalized() * kuat
	var beda: float = p.facing.signed_angle_to(mau.normalized(), Vector3.UP) if kuat > 0.1 else 0.0
	var ingin := kuat * float(S["ngebut"] if ngebut else S["santai"])
	if absf(beda) > 2.1:
		ingin = minf(ingin, 1.3)      # berbalik arah: rem dulu
	elif absf(beda) > 1.0:
		ingin = minf(ingin, 4.2)
	elif absf(beda) > 0.6:
		ingin = minf(ingin, 6.2)
	var gas := float(S["tarikan"]) if ingin > laju else (7.0 if absf(beda) > 0.6 and kuat > 0.1 else (1.0 if kuat < 0.1 else 2.4))
	laju = move_toward(laju, ingin, gas * dt)
	var w_batas := minf(2.7, float(S["belok"]) / maxf(laju, 1.0))
	var w := clampf(beda * 3.6, -w_batas, w_batas) * smoothstep(-0.4, 1.2, laju)
	var mentok := jauh < 0.3 and laju < 0.8 and kuat > 0.1 and absf(beda) > 0.2
	if mentok:      # terhenti di tembok: mundur sedikit sambil memutar setang, satu kaki di tanah
		w = signf(beda) * 1.7
	_w = lerpf(_w, w, 1.0 - exp(-dt * 8.0))
	p.face_dir(p.facing.rotated(Vector3.UP, _w * dt))
	# roda depan tidak menembus tembok
	var tabrak := false
	if jauh < 0.33:
		var sisa := jauh
		if laju > maxf(0.3, sisa * 9.0):
			tabrak = laju > 4.5
			laju = maxf(0.0, sisa * 6.0)
		if sisa < -0.02:
			p.global_position += p.facing * maxf(sisa, -1.2 * dt)
	p.velocity = p.facing * (-0.8 if mentok else laju)
	p.move_and_slide()
	p.global_position.y = 0.0
	var nyata: float = maxf(0.0, p.velocity.dot(p.facing))
	if nyata < laju - 0.2:
		laju = lerpf(laju, nyata, 1.0 - exp(-dt * 12.0))
	_tampilkan(kuat > 0.1 and ingin >= laju - 0.6 and laju > 0.15, ngebut, dt)
	return tabrak

## Sepeda pemain online: letak dan arahnya sudah jadi, tinggal roda, pedal, setang, dan rebahnya.
func ikuti(di: Vector3, yaw: float, laju_: float, dt: float) -> void:
	var p = orang
	var lama: float = atan2(-p.facing.x, -p.facing.z)
	_w = lerpf(_w, wrapf(yaw - lama, -PI, PI) / maxf(dt, 0.001), 1.0 - exp(-dt * 8.0))
	p.face_dir(Vector3(-sin(yaw), 0, -cos(yaw)))
	p.global_position = Vector3(di.x, 0, di.z)
	p.velocity = p.facing * laju_
	var mengayuh := laju_ > 0.4 and laju_ > laju - 1.5 * dt
	laju = laju_
	_tampilkan(mengayuh, laju > 6.0, dt)

## Rebah ke dalam tikungan, setang ikut belok, roda dan pedal berputar.
func _tampilkan(mengayuh: bool, ngebut: bool, dt: float) -> void:
	miring = lerpf(miring, clampf(atan(laju * _w / 9.8), -0.5, 0.5), 1.0 - exp(-dt * 9.0))
	stang = lerpf(stang, clampf(atan(_w * 1.06 / maxf(laju, 1.4)), -0.6, 0.6), 1.0 - exp(-dt * 12.0))
	tenaga_kayuh = move_toward(tenaga_kayuh, 1.0 if mengayuh else 0.0, dt * 4.0)
	berdiri = 1.0 if ngebut and mengayuh and laju > 3.5 else 0.0
	for r in _roda:
		r.rotate_object_local(Vector3.BACK, -laju / _jari * dt)
	engkol = wrapf(engkol + laju / _jari / 2.7 * tenaga_kayuh * dt, 0.0, TAU)
	_gerak_bagian()
	_letak()
