extends RefCounted
## Badan dan pakaian warga kampung, orang dewasa maupun anak-anak, dibuat dari badan pemain.
## Dipakai penonton (tools/foto_warga.gd memotretnya jadi gambar) dan warga yang diajak bicara di Jelajah Kampung.

const Pemain = preload("res://scripts/player.gd")
const BAKE := "res://assets/warga.res"
const Rupa = preload("res://scripts/rupa.gd")
const CELANA := [Color("23262d"), Color("33456a"), Color("5a5142"), Color("1c1c20"), Color("5d6168"), Color("3a4a5e")]
## Setelan warga berkerudung: kerudung, baju, dan bawahannya satu keluarga warna.
const SETELAN := [[Color("5c2a3a"), Color("a8707c"), Color("3a2229")], [Color("2f4a6b"), Color("8fa9c4"), Color("26344a")], [Color("d9c9ad"), Color("8d6f55"), Color("4a3a2e")],
	[Color("3f5f52"), Color("9db8a6"), Color("2c3f38")], [Color("c9a2a6"), Color("efe4df"), Color("7a4f5a")], [Color("1f2127"), Color("b9b4ab"), Color("26272c")]]
const SEPATU := [Color("2a2624"), Color("d8d5cd"), Color("4a3a2c")]
const MERAH_SD := Color("a81f26")
const TUDUNG := """shader_type spatial;
render_mode cull_disabled;
uniform vec3 warna : source_color;
uniform int topeng = 0;      // hanya untuk memotret: 1 hitam, 2 merah (ikut warna baju)
uniform vec4 lubang = vec4(0.0, 1.655, 0.059, 0.09);      // lubang muka: tengah, lalu lebar dan tinggi
varying vec3 p;
varying vec3 d;
void vertex() { p = UV2.x > 0.0 ? vec3(UV, 1.0) : vec3(0.0); d = VERTEX; }
// Lipatan kain: melingkari muka, lalu jatuh dari bawah dagu ke bahu.
float lipatan(vec3 v) {
	vec2 q = (v.xy - lubang.xy) / lubang.zw;
	float r = length(q);
	float a = atan(q.x, -q.y);
	float bawah = smoothstep(1.60, 1.53, v.y);
	float lingkar = sin(r * 15.0 + 1.6 * sin(a * 2.0 + 0.6) + v.z * 24.0) * smoothstep(1.0, 1.25, r) * (1.0 - bawah);
	float jatuh = sin(a * 13.0 + 2.2 * sin(v.y * 34.0) + v.z * 30.0) * bawah;
	return (lingkar * 0.0011 + jatuh * 0.0022) * (0.65 + 0.35 * sin(a * 3.0 + v.y * 40.0));
}
void fragment() {
	vec2 q = (p.xy - lubang.xy) / lubang.zw;
	if (p.z > 0.5 && dot(q, q) < 1.0) discard;
	float t = lipatan(d);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(t) * r1 + dFdy(t) * r2);
	float dekat = 1.0 - smoothstep(6.0, 12.0, -VERTEX.z);
	NORMAL = normalize(abs(det) * n - g * dekat);
	float tepi = p.z > 0.5 ? smoothstep(1.0, 1.10, length(q)) : 1.0;      // jahitan di pinggir muka
	ALBEDO = topeng > 0 ? vec3(0.0) : warna * (FRONT_FACING ? 1.0 : 0.35) * mix(0.72, 1.0, tepi) * (1.0 + 60.0 * t * dekat); ROUGHNESS = 0.92;
	if (topeng > 0) { SPECULAR = 0.0; EMISSION = vec3(topeng == 2 ? 1.0 : 0.0, 0.0, 0.0); }
}"""
## Garis rambut kepala baru lebih rendah, jadi lubang mukanya lebih kecil.
static func lubang() -> Vector4:
	return Vector4(0.0, 1.655, 0.059, 0.09) if Rupa.kepala_baru().is_empty() else Vector4(0.0, 1.6335, 0.0565, 0.0885)
static var _sh: Shader = null
static var _jadi := {}           # potongan yang sudah dijahit, dipakai bersama
static var _asal: Node3D = null

## Dandani badan pemain jadi warga. o: benih, baju, celana (Color), anak, pendek, tudung, rok, lengan (bool),
## sepatu, kerudung (Color), rambut (nomor di Rupa.RAMBUT_PILIHAN), tinggi (perbandingan dengan orang dewasa).
static func dandani(m: Node3D, o: Dictionary) -> void:
	var anak: bool = o.get("anak", false)
	var tudung: bool = o.get("tudung", false)
	var rok: bool = o.get("rok", false)
	var pendek: bool = o.get("pendek", false)
	var baju: Color = o.get("baju", Color("c6c6c6"))
	var cl: Color = o.get("celana", CELANA[0])
	var benih := int(o.get("benih", 0))
	var wanita: bool = tudung or o.get("wanita", false)
	var tampil := {"badan": int(o.get("badan", 0)), "jambang": 0 if wanita else -1}
	var bentuk: Dictionary = o.get("bentuk", {}).duplicate()
	if anak:
		# Anak bukan orang dewasa yang dikecilkan: kepalanya hampir sebesar kepala dewasa, pipinya berisi, badannya kecil.
		tampil = {"badan": 2, "jambang": 0}
		bentuk.merge({"anak": 1.0, "mata": 0.7, "tebal": 0.0, "kepala": lerpf(1.27, 1.12, clampf((float(o.get("tinggi", 0.72)) - 0.68) / 0.2, 0.0, 1.0))})
	elif wanita:
		bentuk.merge({"perempuan": 1.0, "mata": 0.35, "tebal": 0.0})
	if o.get("tua", false):
		bentuk.merge({"tua": 1.0})
		tampil["warna_rambut"] = 7
	tampil["bentuk"] = bentuk
	if anak or wanita:      # resep muka yang rahangnya halus dan alisnya tipis
		tampil["muka"] = [0, 5, 12, 2, 16, 19][benih % 6]
	if o.has("muka"):
		tampil["muka"] = o["muka"]
	# resep mukanya hanya dua puluh; hidung, rahang, dan lainnya digeser sedikit menurut benih supaya tidak ada yang kembar
	var lembut := 0.5 if anak or wanita else 1.0
	for k: String in Rupa.GESER:
		tampil[k] = 50.0 + (float(absi(hash("%s%d" % [k, benih])) % 1000) / 999.0 - 0.5) * 44.0 * lembut
	if o.has("rambut"):
		tampil["rambut"] = o["rambut"]
	if o.has("kulit"):
		tampil["kulit"] = o["kulit"]
	if pendek:
		tampil["kaki"] = o.get("kaki", 3)
	elif tudung:
		tampil["badan"] = 2
	tampil["pola"] = 9 * (1 + [7, 3, 5, 9, 4][benih % 5])      # selop, kanvas, lari, skate, kanvas tinggi
	Pemain.dandani(m, {"Jersey": baju, "Aksen": o.get("aksen", baju.darkened(0.06)), "Celana": cl, "Kaos kaki": cl, "Motif": int(o.get("motif", 0)), "Tampil": tampil, "Ringan": true}, benih)
	var badan := m.find_child("Badan", true, false) as MeshInstance3D
	var kaus := m.find_child("Kaus", true, false) as MeshInstance3D
	var bahan := []
	for k in badan.mesh.get_surface_count():
		bahan.append(badan.get_surface_override_material(k))
	if rok or not pendek:
		badan.mesh = _jadi_bake(Rupa.UKURAN[int(tampil["badan"])] + ("_rok" if rok else "_celana"), func() -> Mesh: return _bercelana(badan.mesh, kaus.mesh, rok))
		for k in badan.mesh.get_surface_count():
			badan.set_surface_override_material(k, kain_polos(cl) if badan.mesh.surface_get_material(k).resource_name == "Celana" else bahan[k])
		kaus.visible = false
		var sepatu := m.find_child("Sepatu", true, false) as MeshInstance3D
		if sepatu != null:
			var ws: Color = o.get("sepatu", SEPATU[benih % SEPATU.size()])
			for k in sepatu.mesh.get_surface_count():
				sepatu.set_surface_override_material(k, Rupa.bahan_sepatu(ws, ws.lightened(0.35), 0, [0, 1, 2][benih % 3]))
	if tudung or o.get("lengan", false):
		_pakai(badan, Rupa._alat["Lengan" + Rupa.UKURAN[int(tampil["badan"])]], Rupa.kain(baju, baju, 3, 0), "baju")
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	if tudung:
		if _sh == null:
			_sh = Shader.new()
			_sh.code = TUDUNG
		var mat := ShaderMaterial.new()
		mat.shader = _sh
		mat.set_shader_parameter("lubang", lubang())
		mat.set_shader_parameter("warna", o.get("kerudung", SETELAN[benih % SETELAN.size()][0]))
		for c in m.find_children("Rambut", "BoneAttachment3D", true, false)[0].get_children():
			c.free()
		_pakai(badan, Rupa.selebar_kepala(_jadi_bake("kerudung", _kerudung)), mat, "tudung")
	if anak:
		m.scale = Vector3.ONE * float(o.get("tinggi", 0.72))
		for s in ["_l", "_r"]:
			var b := sk.find_bone("upperarm" + s)
			sk.set_bone_pose_position(b, sk.get_bone_rest(b).origin * 0.86)
	elif tudung:
		m.scale *= 0.94
	m.get_node("Rupa").jadi_warga(("_rok" if rok else "_celana") if rok or not pendek else "", anak)

## Darah di muka sesudah berantem: 0 bersih, 1 babak belur. Bahannya disalin dulu supaya hanya orang ini yang luka.
static func lumuri(m: Node3D, n: float) -> void:
	for mi: MeshInstance3D in m.find_children("Kepala", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count():
			var b := mi.get_surface_override_material(k) as ShaderMaterial
			if b == null or b.shader not in [Rupa.KULIT, Rupa.MUKA]:
				continue
			if not b.has_meta("luka"):
				if n <= 0.0:
					continue
				b = b.duplicate()
				b.set_meta("luka", true)
				mi.set_surface_override_material(k, b)
			b.set_shader_parameter("darah", n)

static func kain_polos(w: Color) -> StandardMaterial3D:
	var kunci := "polos" + w.to_html()
	if not _jadi.has(kunci):
		var c := StandardMaterial3D.new()
		c.albedo_color = w
		c.roughness = 0.92
		c.cull_mode = BaseMaterial3D.CULL_DISABLED
		_jadi[kunci] = c
	return _jadi[kunci]

static func _pakai(badan: MeshInstance3D, me: Mesh, mat: Material, jenis: String) -> void:
	var t := MeshInstance3D.new()
	t.mesh = me
	t.skin = badan.skin
	t.skeleton = badan.skeleton
	t.material_override = mat
	t.extra_cull_margin = 2.0
	t.set_meta("warga", jenis)
	badan.get_parent().add_child(t)

## Badan yang sudah dijahit beserta versi jauhnya (tools/bake_warga.gd). Yang belum ada di sana dijahit di tempat, tanpa versi jauh.
static func _jadi_bake(nama: String, jahit: Callable) -> Mesh:
	if ResourceLoader.exists(BAKE):
		var isi: Dictionary = load(BAKE).get_meta("badan")
		if isi.has(nama):
			return isi[nama]
	return jahit.call()

## Badan tanpa kulit kaki, bercelana panjang (atau rok). Permukaannya tetap berurutan seperti badan asalnya.
static func _bercelana(me: Mesh, kaus: Mesh, rok: bool) -> ArrayMesh:
	var kunci := "%d %s" % [me.get_instance_id(), rok]
	if _jadi.has(kunci):
		return _jadi[kunci]
	var out := ArrayMesh.new()
	var kaki := func(v: Vector3) -> bool: return v.y < 0.98 and absf(v.x) < 0.24
	var semua := func(_v: Vector3) -> bool: return true
	for k in me.get_surface_count():
		var asal := me.surface_get_material(k)
		var a := me.surface_get_arrays(k)
		if asal.resource_name == "Kulit":
			a[Mesh.ARRAY_INDEX] = _pilah(a, func(v: Vector3) -> bool: return not kaki.call(v))
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _format(me, k))
		elif asal.resource_name == "Celana" and rok:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _rok().surface_get_arrays(0))
		elif asal.resource_name == "Celana":
			var kulit := []
			for q in me.get_surface_count():
				if me.surface_get_material(q).resource_name == "Kulit":
					kulit = me.surface_get_arrays(q)
			var sumbu := _sumbu([kulit, kaus.surface_get_arrays(0)], kaki)
			var st := []
			# pinggangnya dari celana pemain (pas di balik baju), kakinya dari kulit kaki dan kaus kaki; tumpang tindihnya cukup sejengkal dan ditekuk tulang yang sama, jadi tidak bolong dan tidak belang waktu duduk
			for it in [[a, func(v: Vector3) -> bool: return v.y > 0.62, 0.0], [kulit, func(v: Vector3) -> bool: return kaki.call(v) and v.y < 0.84, 0.012], [kaus.surface_get_arrays(0), semua, 0.012]]:
				st.append(_pipa(it[0], it[1], it[2], sumbu))
			_samakan_bobot(st[0], st[1])
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _satukan(st))
		else:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _format(me, k))
		out.surface_set_material(out.get_surface_count() - 1, asal)
	_jadi[kunci] = out
	return out

## Pinggang celana yang menumpuk di paha digerakkan tulang yang sama dengan kulit paha di bawahnya, supaya keduanya menekuk serentak.
static func _samakan_bobot(celana: Array, kaki: Array) -> void:
	var petak := {}
	var k: PackedVector3Array = kaki[Mesh.ARRAY_VERTEX]
	for i: int in kaki[Mesh.ARRAY_INDEX]:
		if k[i].y > 0.52:
			var q := Vector3i((k[i] * 40.0).floor())
			if not petak.has(q):
				petak[q] = {}
			petak[q][i] = true
	var v: PackedVector3Array = celana[Mesh.ARRAY_VERTEX]
	var tulang: Variant = celana[Mesh.ARRAY_BONES]
	var bobot: Variant = celana[Mesh.ARRAY_WEIGHTS]
	var n_celana: PackedVector3Array = celana[Mesh.ARRAY_NORMAL]
	var n_kaki: PackedVector3Array = kaki[Mesh.ARRAY_NORMAL]
	var per: int = tulang.size() / v.size()
	var sudah := {}
	for i: int in celana[Mesh.ARRAY_INDEX]:
		if v[i].y > 0.77 or sudah.has(i):
			continue
		sudah[i] = true
		var q := Vector3i((v[i] * 40.0).floor())
		var pilih := -1
		var d := 1.0
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for n: int in petak.get(q + Vector3i(x, y, z), {}):
						if n_celana[i].dot(n_kaki[n]) > 0.0 and v[i].distance_squared_to(k[n]) < d:
							d = v[i].distance_squared_to(k[n])
							pilih = n
		if pilih >= 0:
			n_celana[i] = n_kaki[pilih]
			v[i] -= n_kaki[pilih] * 0.007 * smoothstep(0.77, 0.73, v[i].y)      # sedikit di dalam, tidak berebut tempat dengan kain luar
			for j in per:
				tulang[i * per + j] = kaki[Mesh.ARRAY_BONES][pilih * per + j]
				bobot[i * per + j] = kaki[Mesh.ARRAY_WEIGHTS][pilih * per + j]
	celana[Mesh.ARRAY_VERTEX] = v
	celana[Mesh.ARRAY_NORMAL] = n_celana
	celana[Mesh.ARRAY_BONES] = tulang
	celana[Mesh.ARRAY_WEIGHTS] = bobot

## Letak kain saat diam (CUSTOM0) dibaca shader kain waktu paha mendorong kaus; bentuk datanya harus ikut disalin.
static func _format(me: Mesh, k: int) -> int:
	return me.surface_get_format(k) & ((((1 << 12) - 1) << Mesh.ARRAY_FORMAT_CUSTOM_BASE) | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)

static func _pilah(a: Array, pilih: Callable) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var baru := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if pilih.call(v[ix[t]]) and pilih.call(v[ix[t + 1]]) and pilih.call(v[ix[t + 2]]):
			baru.append_array([ix[t], ix[t + 1], ix[t + 2]])
	return baru

static func _satukan(isi: Array) -> Array:
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var ix := PackedInt32Array()
	for a: Array in isi:
		var geser := v.size()
		v.append_array(a[Mesh.ARRAY_VERTEX])
		n.append_array(a[Mesh.ARRAY_NORMAL])
		bo.append_array(a[Mesh.ARRAY_BONES])
		we.append_array(a[Mesh.ARRAY_WEIGHTS])
		for i in a[Mesh.ARRAY_INDEX]:
			ix.append(i + geser)
	b[Mesh.ARRAY_VERTEX] = v
	b[Mesh.ARRAY_NORMAL] = n
	b[Mesh.ARRAY_BONES] = bo
	b[Mesh.ARRAY_WEIGHTS] = we
	b[Mesh.ARRAY_INDEX] = ix
	return b

## Garis tengah tiap kaki di tiap ketinggian, supaya pipanya lurus dan tidak mengikuti lutut dan betis.
static func _sumbu(sumber: Array, pilih: Callable) -> Dictionary:
	var out := {}
	for a: Array in sumber:
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			if pilih.call(p):
				var kk := Vector2i(1 if p.x > 0.0 else -1, roundi(p.y * 12.0))
				out[kk] = out.get(kk, Vector3.ZERO) + Vector3(p.x, p.z, 1.0)
	return out

## Kaki kiri (1) atau kanan (-1). Paha badan gempal saling menempel dan melewati garis tengah, jadi di sana dilihat dari arah hadapnya: paha dalam menghadap ke kaki sebelah.
static func _sisi(p: Vector3, hadap: Vector3) -> int:
	if absf(p.x) < 0.03 and absf(hadap.x) > 0.2:
		return 1 if hadap.x < 0.0 else -1
	return 1 if p.x > 0.0 else -1

## Pipa celana dari kulit kaki. Bagian pinggang masuk ke balik baju, jadi tidak menembusnya.
static func _pipa(a: Array, pilih: Callable, tebal: float, sumbu: Dictionary) -> Array:
	var v: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var n: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var baru := _pilah(a, pilih)
	var asal: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var hadap: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		var y := v[i].y
		v[i] += n[i] * lerpf(tebal, minf(tebal, -0.012) if tebal > 0.0 else 0.0, smoothstep(0.70, 0.80, y))
		var t := smoothstep(0.76, 0.60, y)      # selangkangan dibiarkan seperti aslinya: bobot tulangnya dibuat untuk bentuk itu
		if t <= 0.0:
			continue
		var sisi := _sisi(asal[i], hadap[i])
		var a0: Vector3 = sumbu.get(Vector2i(sisi, floori(y * 12.0)), Vector3.ZERO)
		var a1: Vector3 = sumbu.get(Vector2i(sisi, floori(y * 12.0) + 1), Vector3.ZERO)
		if a0.z == 0.0:
			a0 = a1
		if a1.z == 0.0:
			a1 = a0
		if a0.z == 0.0:
			continue
		var s := Vector2(a0.x / a0.z, a0.y / a0.z).lerp(Vector2(a1.x / a1.z, a1.y / a1.z), fposmod(y * 12.0, 1.0))
		var arah := (Vector2(v[i].x, v[i].z) - s).normalized()
		var kerut := 0.0028 * sin(y * 38.0 + arah.x * 4.0 + arah.y * 2.0) + 0.004 * sin(y * 90.0 + arah.x * 3.0) * smoothstep(0.24, 0.1, y)
		var lebar := lerpf(0.078, 0.096, smoothstep(0.1, 0.75, y)) + kerut
		v[i] = v[i].lerp(Vector3(s.x + arah.x * lebar, y, s.y + arah.y * lebar), t)
		n[i] = n[i].lerp(Vector3(arah.x, 0.12 * cos(y * 38.0 + arah.x * 4.0 + arah.y * 2.0), arah.y), t).normalized()
	# lipatan dalam kelim celana ikut terdorong ke pipa yang sama dan menghadap ke dalam: dibuang, supaya tidak belang waktu duduk
	var luar := PackedInt32Array()
	for i in range(0, baru.size(), 3):
		var kiri := 0
		for j in 3:
			kiri += int(_sisi(asal[baru[i + j]], hadap[baru[i + j]]) > 0)
		if kiri % 3 != 0 and asal[baru[i]].y < 0.79:      # segitiga yang merentang di antara dua kaki
			continue
		var p := v[baru[i]]
		var q := v[baru[i + 1]]
		var r := v[baru[i + 2]]
		if p.y + q.y + r.y > 2.4 or (r - p).cross(q - p).dot(n[baru[i]] + n[baru[i + 1]] + n[baru[i + 2]]) >= 0.0:
			luar.append_array([baru[i], baru[i + 1], baru[i + 2]])
	baru = luar
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = v
	b[Mesh.ARRAY_NORMAL] = n
	b[Mesh.ARRAY_BONES] = a[Mesh.ARRAY_BONES]
	b[Mesh.ARRAY_WEIGHTS] = a[Mesh.ARRAY_WEIGHTS]
	b[Mesh.ARRAY_INDEX] = baru
	return b

static func _contoh() -> MeshInstance3D:
	if _asal == null:
		_asal = Pemain.MODEL.instantiate()
	return _asal.find_child("Badan", true, false)

## Kain melingkar badan dari cincin [tinggi, setengah lebar, setengah tebal, geser z]; tulang(titik) memberi {nama: bobot}.
static func _lingkar(cincin: Array, lipat: float, tulang: Callable) -> ArrayMesh:
	const N := 72
	var badan: MeshInstance3D = _contoh()
	var nomor := {}
	for b in badan.skin.get_bind_count():
		nomor[String(badan.skin.get_bind_name(b))] = b
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var ix := PackedInt32Array()
	for j in cincin.size():
		var c: Array = cincin[j]
		for q in N:
			var a := TAU * q / N
			var r: float = 1.0 + lipat * float(j) / cincin.size() * (0.6 * sin(a * 9.0 + 0.7) + 0.4 * sin(a * 14.0 + j * 0.12))
			var p := Vector3(sin(a) * c[1] * r, c[0] + c[4] * cos(a), cos(a) * c[2] * r + c[3])
			v.append(p)
			uv.append(Vector2(p.x, p.y))
			uv2.append(Vector2(1.0 if p.z > 0.02 else 0.0, 0))
			var isi: Dictionary = tulang.call(p)
			var nama := isi.keys()
			for k in 4:
				bo.append(nomor[nama[k]] if k < nama.size() else 0)
				we.append(isi[nama[k]] if k < nama.size() else 0.0)
			if j > 0:
				var q2 := (q + 1) % N
				ix.append_array([(j - 1) * N + q, (j - 1) * N + q2, j * N + q, (j - 1) * N + q2, j * N + q2, j * N + q])
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in range(0, ix.size(), 3):
		var f := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]])
		for k in 3:
			n[ix[t + k]] += f
	for k in n.size():
		n[k] = n[k].normalized()
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = v
	a2[Mesh.ARRAY_NORMAL] = n
	a2[Mesh.ARRAY_TEX_UV] = uv
	a2[Mesh.ARRAY_TEX_UV2] = uv2
	a2[Mesh.ARRAY_BONES] = bo
	a2[Mesh.ARRAY_WEIGHTS] = we
	a2[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return out

static func _halus(titik: Array, tiap: int) -> Array:
	var out := []
	for c: Array in titik:
		if c.size() < 5:
			c.append(0.0)
	for i in titik.size() - 1:
		for k in tiap:
			var t := float(k) / tiap
			var b := []
			for q in 5:
				b.append(cubic_interpolate(titik[i][q], titik[i + 1][q], titik[maxi(i - 1, 0)][q], titik[mini(i + 2, titik.size() - 1)][q], t))
			out.append(b)
	out.append(titik[-1])
	return out

static func _kerudung() -> ArrayMesh:
	if _jadi.has("kerudung"):
		return _jadi["kerudung"]
	_jadi["kerudung"] = _lingkar(_halus([[1.785, 0.004, 0.004, 0.005], [1.772, 0.05, 0.062, 0.005], [1.735, 0.082, 0.108, 0.006], [1.69, 0.1, 0.13, 0.008], [1.64, 0.1, 0.13, 0.008],
		[1.58, 0.092, 0.12, 0.006], [1.53, 0.096, 0.112, 0.002], [1.49, 0.135, 0.118, 0.0], [1.455, 0.19, 0.13, 0.0], [1.41, 0.222, 0.15, 0.002, -0.02], [1.35, 0.235, 0.168, 0.004, -0.05], [1.29, 0.24, 0.178, 0.004, -0.09]], 5), 0.03,
		func(p: Vector3) -> Dictionary:
			var t := smoothstep(1.47, 1.57, p.y)
			return {"Head": t, "spine_03": 1.0 - t})
	return _jadi["kerudung"]

static func _rok() -> ArrayMesh:
	if _jadi.has("rok"):
		return _jadi["rok"]
	_jadi["rok"] = _lingkar(_halus([[1.03, 0.14, 0.105, 0.0], [0.93, 0.155, 0.115, 0.0], [0.84, 0.17, 0.13, 0.0], [0.72, 0.212, 0.162, 0.0], [0.55, 0.23, 0.172, 0.0], [0.32, 0.246, 0.178, 0.0], [0.1, 0.262, 0.19, 0.0]], 6), 0.07,
		func(p: Vector3) -> Dictionary:
			var kiri := smoothstep(-0.12, 0.12, p.x)
			var pinggul := smoothstep(0.84, 0.98, p.y)
			var betis := (1.0 - pinggul) * smoothstep(0.55, 0.42, p.y)
			if betis > 0.0:
				return {"thigh_l": kiri * (1.0 - betis), "thigh_r": (1.0 - kiri) * (1.0 - betis), "calf_l": kiri * betis, "calf_r": (1.0 - kiri) * betis}
			return {"pelvis": pinggul, "thigh_l": kiri * (1.0 - pinggul), "thigh_r": (1.0 - kiri) * (1.0 - pinggul)})
	return _jadi["rok"]
