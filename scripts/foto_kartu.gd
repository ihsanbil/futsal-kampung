extends RefCounted
## Foto pemain di kartu koleksi: model 3D gamenya sendiri, berseragam klub kartunya.
## Empat puluh kartu bawaan sudah difoto di assets/kartu (tools/foto_kartu.gd), jadi HP tinggal membukanya.
## Kartu baru dari panel admin difoto di perangkat sekali, bergantian, lalu disimpan selama game terbuka.

const Pemain = preload("res://scripts/player.gd")
const Tangan = preload("res://scripts/tangan.gd")
const Bola = preload("res://scripts/ball.gd")
const FOLDER := "res://assets/kartu/%s.webp"
const UKURAN := Vector2i(480, 600)
const MAKS := 48

## Seragam klub kartu: baju, celana, hiasan, corak, logo (bentuk, isi), baju kiper.
const KLUB := {
	"univ-arunika": ["f2b21c", "1b1b20", "1b1b20", 0, 0, 3, "3d434f"],
	"institut-pelita": ["19a9c4", "f4f4f4", "f4f4f4", 2, 1, 2, "f07a1e"],
	"univ-cakrawala": ["6431bd", "2b1457", "f4f4f4", 7, 5, 8, "b7d433"],
	"univ-samudra": ["1c4fb8", "f4f4f4", "f4f4f4", 6, 0, 6, "f0c52e"],
	"institut-kirana": ["dd3f78", "17181d", "f4f4f4", 0, 3, 4, "27303c"],
	"univ-teja": ["ec6318", "1b1b20", "f4f4f4", 9, 4, 7, "2f9e5b"],
	"univ-wira": ["14804a", "f4f4f4", "f2c230", 4, 0, 5, "8a2be0"],
	"institut-bintang": ["c21d2c", "f4f4f4", "f4f4f4", 1, 1, 1, "22b7c9"]}
const CAHAYA := {"legenda": Color("ffc65a"), "epik": Color("b67cff"), "langka": Color("3fd8f5"), "biasa": Color("9db4cc")}
const PUTRI := ["kartika", "amara", "nadia", "intan", "laras", "sinta", "rina", "sari", "mega", "putri", "dewi", "ayu"]
## [klip, saat, hadap, wajah]
const POSE := [["g/pinggang", 0.3, 20.0, "ramah"], ["g/joget", 0.6, 6.0, "senang"], ["g/diam", 1.5, 24.0, "fokus"], ["g/pinggang", 1.8, -22.0, "fokus"], ["g/pukul", 0.9, 12.0, "garang"], ["g/samba", 0.3, 10.0, "senang"], ["g/diam", 4.0, -26.0, "ramah"]]
const POSE_KIPER := [["g/kiper_siaga", 0.4, 14.0, "fokus"], ["g/pinggang", 1.8, -20.0, "ramah"], ["g/pukul", 0.9, -14.0, "garang"]]

static var _foto := {}
static var _antre := {}
static var _sibuk := false

static func benih(teks: String) -> int:
	var n := 7
	for i in teks.length():
		n = (n * 31 + teks.unicode_at(i)) % 1000003
	return n

static func kunci(item: Dictionary) -> String:
	return String(item.get("id", item.get("nama", "kartu")))

## Data logo klub untuk scripts/logo.gd.
static func logo(item: Dictionary) -> Dictionary:
	var k: Array = KLUB.get(String(item.get("klubId", "")), KLUB.values()[benih(String(item.get("klub", ""))) % KLUB.size()])
	return {"logo_bentuk": k[4], "logo_isi": k[5], "logo_warna": Color(k[2]), "jersey": Color(k[0]), "kode": String(item.get("kodeNegara", ""))}

static func seragam(item: Dictionary) -> Dictionary:
	var k: Array = KLUB.get(String(item.get("klubId", "")), KLUB.values()[benih(String(item.get("klub", ""))) % KLUB.size()])
	var b := benih(kunci(item))
	var gk := String(item.get("posisi", "")) == "GK"
	var tampil := {"kaki": 0, "gelang": int(b % 3 == 0), "sepatu": b % 5}
	if String(item.get("nama", "")).to_lower().get_slice(" ", 0) in PUTRI:
		tampil.merge({"rambut": 8 - b % 2, "jambang": 0, "badan": 2, "rahang": 22, "alis": 24, "dagu": 32, "bibir": 64, "hidung": 34})
	var nomor: int = {"GK": 1, "FIXO": 4, "ALA": 7, "PIVO": 9}.get(String(item.get("posisi", "")), 10)
	return {"Jersey": Color(k[6] if gk else k[0]), "Celana": Color(k[6]).darkened(0.45) if gk else Color(k[1]), "Kaos kaki": Color(k[6] if gk else k[0]), "Aksen": Color(k[2]),
		"Motif": 0 if gk else k[3], "Kilap": 1, "Tampil": tampil, "Logo": logo(item), "Nomor": nomor + (b % 3) * 10 if not gk else 1, "Nama": ""}

## Foto yang sudah ada, atau null selagi difoto.
static func ambil(item: Dictionary) -> Texture2D:
	var k := kunci(item)
	if _foto.has(k):
		return _foto[k]
	var berkas := FOLDER % k
	if k.is_valid_filename() and ResourceLoader.exists(berkas):
		_foto[k] = load(berkas)
	elif DisplayServer.get_name() != "headless" and not _antre.has(k):
		_antre[k] = true
		_potret_nanti(k, item)
	while _foto.size() > MAKS:
		_foto.erase(_foto.keys()[0])
	return _foto.get(k)

## Seperti ambil(), tapi berkasnya dibuka di belakang supaya adegan yang sedang jalan tidak tersendat.
static func siap(item: Dictionary) -> Texture2D:
	var k := kunci(item)
	var berkas := FOLDER % k
	if _foto.has(k) or not k.is_valid_filename() or not ResourceLoader.exists(berkas):
		return ambil(item)
	match ResourceLoader.load_threaded_get_status(berkas):
		ResourceLoader.THREAD_LOAD_LOADED:
			_foto[k] = ResourceLoader.load_threaded_get(berkas)
			return _foto[k]
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
	ResourceLoader.load_threaded_request(berkas)
	return null

static func _potret_nanti(k: String, item: Dictionary) -> void:
	var pohon := Engine.get_main_loop() as SceneTree
	while _sibuk:
		await pohon.process_frame
	_sibuk = true
	var img := await potret(item, UKURAN if Settings.grafis > 0 else UKURAN / 2)
	img.generate_mipmaps()
	_foto[k] = ImageTexture.create_from_image(img)
	_antre.erase(k)
	_sibuk = false

## Potret setengah badan: kepala sampai paha, cahaya tepi menurut tingkat kartunya.
static func potret(item: Dictionary, ukuran: Vector2i, bagus := false) -> Image:
	var pohon := Engine.get_main_loop() as SceneTree
	var b := benih(kunci(item))
	var gk := String(item.get("posisi", "")) == "GK"
	var daftar := POSE_KIPER if gk else POSE
	var pose: Array = daftar[(b / 7) % daftar.size()]
	var vp := SubViewport.new()
	vp.size = ukuran
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X if bagus else Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9bcd6")
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 4.0
	env.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var utama := DirectionalLight3D.new()
	utama.rotation_degrees = Vector3(-34, -40, 0)
	utama.light_color = Color("fff0dd")
	utama.light_energy = 1.2
	utama.shadow_enabled = true
	utama.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	utama.directional_shadow_max_distance = 12.0
	utama.shadow_bias = 0.03
	utama.shadow_normal_bias = 0.6
	utama.shadow_blur = 1.6
	vp.add_child(utama)
	var warna: Color = CAHAYA.get(String(item.get("tingkat", "biasa")), CAHAYA["biasa"])
	for it in [[124.0, 1.7], [-126.0, 1.2]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = Vector3(-24, it[0], 0)
		l.light_color = warna
		l.light_energy = it[1]
		l.light_specular = 0.12
		vp.add_child(l)
	var m := Pemain.MODEL.instantiate() as Node3D
	vp.add_child(m)
	Pemain.dandani(m, seragam(item), b)
	m.scale = Vector3.ONE
	m.rotation_degrees.y = pose[2]
	m.get_node("Rupa")._kedip_t = 9.0
	m.get_node("Rupa").ekspresi = pose[3]
	var ap := Pemain.pasang_gerakan(m)
	ap.speed_scale = 0.0001      # berhenti di pose; pause() mengembalikan tulang yang digerakkan pengubah kerangka
	var cam := Camera3D.new()
	cam.fov = 20
	vp.add_child(cam)
	pohon.root.add_child.call_deferred(vp)
	await vp.ready
	cam.make_current()
	ap.play(pose[0])
	ap.seek(pose[1], true)
	for i in 2:
		await pohon.process_frame
	# kamera mengikuti kepala, jadi wajah semua kartu sama besar dan sama tinggi apa pun posenya
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var kepala: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
	cam.position = Vector3(kepala.x * 0.8, kepala.y - 0.22, kepala.z + 2.85)
	for i in 2:
		await pohon.process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
