extends Node
## Merekam satu adegan trailer dari game sungguhan, 30 gambar per detik. Lingkungan: APA adegan, KE folder keluaran,
## BENIH, LAPANGAN, DARI bingkai laga (60 per detik) untuk gambar pertama, N banyak gambar, TIAP bingkai per gambar.
##   APA=laga (kamera film), main (tampilan main, SENTUH=1 tombol HP), kiper, motor, keliling, toko, pelatih, klub (JADI=0|1)
const Match = preload("res://scripts/match.gd")
const Joki = preload("res://tools/film/joki.gd")
const K = preload("res://scripts/klubku.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Daerah = preload("res://scripts/daerah.gd")
var m
var j
var cam: Camera3D
var sudut := Callable()          # menaruh kamera sesudah game menaruh kameranya sendiri
var kemudi := Callable()
var tiap := 2
var _g := 0

## Berjalan tepat sesudah laga dan sebelum pemainnya: jarak dan terlihat dihitung dari kamera film, bukan kamera game.
class Mata extends Node:
	var orang := Callable()
	var film
	func _process(_dt: float) -> void:
		if not film.sudut.is_valid():
			return
		var ke: Transform3D = film.cam.global_transform.affine_inverse()
		for p in orang.call():
			p.jauh = -(ke * (p.global_position + Vector3(0, 0.9, 0))).z * film.cam.fov / 40.0
			p.tampak = true
			if p.model != null:
				p.model.visible = true

func env(n: String, asal := "") -> String:
	return OS.get_environment(n) if OS.get_environment(n) != "" else asal

func _process(dt: float) -> void:
	if sudut.is_valid():
		if not cam.current:
			cam.make_current()
		sudut.call(dt)
	if kemudi.is_valid():      # sesudah hud membaca tombol, supaya stiknya tidak dinolkan lagi
		kemudi.call()

func maju(n: int, tiap_langkah := Callable()) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		if tiap_langkah.is_valid():
			tiap_langkah.call()
		await get_tree().process_frame

## Urutannya sengaja sama persis dengan maju(): langkah, gambar, lalu menunggu bingkai berikutnya. Dengan begitu laga yang
## direkam sama dengan laga yang dicari lewat APA=cari.
func rekam(n: int, tiap_langkah := Callable()) -> void:
	var lompat := int(env("LOMPAT", "1"))      # pratinjau: hanya tiap sekian gambar
	var v := get_viewport()
	v.msaa_3d = Viewport.MSAA_DISABLED      # digambar 1,3 kali lebih besar lalu dikecilkan; MSAA membuatnya tiga kali lebih lama
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	v.scaling_3d_scale = float(env("SKALA", "1.3"))
	for i in n:
		await maju(tiap - 1, tiap_langkah)
		if tiap_langkah.is_valid():
			tiap_langkah.call()
		if i % lompat == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			v.get_texture().get_image().save_jpg("%s/%04d.jpg" % [env("KE"), _g], 0.95)
			if _g > 0 and _g % 40 == 0:
				print("UJI gambar ", _g, " detik ", Time.get_ticks_msec() / 1000)
		await get_tree().process_frame
		RenderingServer.render_loop_enabled = false
		_g += 1

func _ready() -> void:
	process_priority = 1000
	seed(int(env("BENIH", "4")))
	Settings.pilih_grafis(int(env("GRAFIS", "3")))
	Settings.otomatis = false
	Settings.komentar = false
	Settings.ulangan = false
	Settings.level = 0
	Data.awal_selesai = true
	tiap = int(env("TIAP", "2"))
	RenderingServer.render_loop_enabled = false
	await call("_" + env("APA"))
	print("UJI selesai ", _g)
	get_tree().quit()

func _buat_laga(tambah := {}) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": env("LAPANGAN", "gang"), "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]}.merged(tambah))
	add_child(m)
	m.rng.seed = int(env("BENIH", "4"))
	_kamera_film(m.cam, m, func() -> Array: return m.semua + (m.wasit.orang if m.wasit != null else []))

## Kamera sendiri, supaya kamera game (dan arah stiknya) tidak ikut berubah.
func _kamera_film(asal: Camera3D, induk: Node, orang: Callable) -> void:
	var mata := Mata.new()
	mata.orang = orang
	mata.film = self
	induk.add_child(mata)
	induk.move_child(mata, 0)
	cam = Camera3D.new()
	add_child(cam)
	cam.attributes = asal.attributes
	cam.environment = asal.environment
	cam.near = 0.12
	cam.far = asal.far
	cam.cull_mask = asal.cull_mask
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _tampak() -> void:
	m.marker_tri.visible = false
	m.marker_ring.visible = false

## Laga dimainkan lewat tombol sungguhan (joki.gd), kamera film rendah mengikuti bola.
func _laga() -> void:
	_buat_laga()
	var joki = Joki.new(m)
	if env("GOCEK") != "":
		joki.gocekan = Array(env("GOCEK").split("+"))
	m.hud.modulate.a = 0.0
	var dari := int(env("DARI"))
	await maju(dari - 40, joki.langkah)
	var f: Vector3 = m.ball.global_position
	var s := {"f": f, "t": 0.0}
	var sisi := float(env("SISI", "1"))
	var arah: float = m.attack_sign(0)
	var cara := env("SUDUT", "samping")
	sudut = func(dt: float) -> void:
		m.hud.visible = false
		var b: Vector3 = m.ball.global_position
		b.y = 0.0
		s.f = s.f.lerp(b, 1.0 - exp(-dt * 6.0))
		s.t += dt
		cam.fov = 40.0
		if cara == "depan":           # mundur di depan penggiring: muka dan kakinya kelihatan
			cam.global_position = s.f + Vector3(arah * (4.6 - 0.25 * s.t), 0.95, sisi * (2.1 - 0.5 * s.t))
			cam.look_at(s.f + Vector3(0, 0.95, 0))
		elif cara == "gawang":        # dari samping gawang, menunggu bola datang
			cam.global_position = Vector3(arah * (18.2 + 0.25 * s.t), 1.0, sisi * (5.6 - 0.35 * s.t))
			cam.fov = 46.0
			cam.look_at(Vector3(arah * 16.2, 0.95, 0.0).lerp(s.f + Vector3(0, 0.9, 0), 0.45))
		else:
			var ke: Vector3 = s.f + Vector3(-3.4 + s.t * 0.55, 1.05 + 0.12 * s.t, (5.4 - 0.25 * s.t) * sisi)
			ke.z = clampf(ke.z, -9.6, 9.6)
			cam.global_position = ke
			cam.look_at(s.f + Vector3(0.7, 0.95, 0))
		_tampak()
	await maju(40, joki.langkah)
	await rekam(int(env("N")), joki.langkah)

## Mencari momen dengan laga yang persis sama dengan yang nanti direkam: jalankan tanpa layar.
func _cari() -> void:
	if env("MAIN") == "":
		get_viewport().disable_3d = true
	_buat_laga({"babak_detik": 180.0} if env("MAIN") != "" else {})
	var joki = Joki.new(m)
	joki.sentuh = env("SENTUH") != ""
	if env("GOCEK") != "":
		joki.gocekan = Array(env("GOCEK").split("+"))
	var skor := [0, 0]
	var lalu := {}
	var ingat := []
	for i in int(env("N")):
		joki.langkah()
		await get_tree().process_frame
		for p in m.semua:
			var g: String = p.gocek_jenis if p.gocek_t > 0.0 else ""
			if g != "" and lalu.get(p, "") != g and p.team == 0:
				ingat.append("%d %s %s x%.1f" % [i, p.nama, g, p.global_position.x])
			lalu[p] = g
		if m.score != skor:
			skor = m.score.duplicate()
			print("UJI gol ", env("BENIH"), " bingkai ", i, " ", skor, " bola ", m.ball.global_position.snappedf(0.1), " | ", ", ".join(ingat.slice(-4)))

## Menunggu gol tim sendiri yang didahului gocekan, lalu memutarnya lagi dari rekaman tayangan ulang dengan kamera film.
## KLIP="cara:mulai:akhir:laju;..." dalam detik terhadap saat bola masuk. cara: depan, samping, belakang (mengejar
## penggiring dari sudut yang tidak terhalang orang) atau gawang.
func _gol() -> void:
	Settings.ulangan = true
	_buat_laga()
	var joki = Joki.new(m)
	if env("GOCEK") != "":
		joki.gocekan = Array(env("GOCEK").split("+"))
	var u = m.ulangan
	var ingat := []
	var lalu := {}
	for i in int(env("BATAS_CARI", "6000")):
		await get_tree().process_frame
		joki.langkah()
		for p in m.team_players[0]:
			var g: String = p.gocek_jenis if p.gocek_t > 0.0 else ""
			if g != "" and lalu.get(p, "") != g:
				ingat.append([i, p, g])
			lalu[p] = g
		ingat = ingat.filter(func(x: Array) -> bool: return i - x[0] < 330)
		if not u.simpanan.is_empty():
			var q: Dictionary = u.simpanan[-1]
			if q["tim"] == 0 and ingat.size() >= int(env("GOCEKAN", "2")):
				print("UJI gol bingkai ", i, " gocekan ", ingat.map(func(x: Array) -> String: return "%s %s %.1f" % [x[1].nama, x[2], (x[0] - i) / 60.0 + 0.75]))
				break
			u.simpanan.clear()
	if u.simpanan.is_empty():
		print("UJI tidak ada gol")
		return
	m.set_process(false)
	m.set_physics_process(false)
	m.hud.visible = false
	u.pinjam(0, 0)
	var foto: Array = u._foto
	var arah: float = u._gol_x
	var siapa: int = u._pencetak
	for k in env("KLIP").split(";", false):
		var q := k.split(":")
		var t0: float = maxf(u._gol + float(q[1]), foto[0]["t"] + 0.02)
		var t1: float = minf(u._gol + float(q[2]), foto[-1]["t"])
		var laju := float(q[3])
		var dalam := foto.filter(func(f: Dictionary) -> bool: return f["t"] >= t0 - 0.1 and f["t"] <= t1 + 0.1)
		var pusat := func(f: Dictionary) -> Vector3:
			var b: Vector3 = f["bola"].origin
			var o: Vector3 = f["pos"][siapa]
			return (o.lerp(b, 0.35) if o.distance_to(b) < 3.0 else b.lerp(o, 0.35)) * Vector3(1, 0, 1)
		var letak := Vector3.ZERO
		if q[0] != "gawang":
			var tengah: float = {"depan": 0.0, "samping": 80.0, "belakang": 180.0}[q[0]]
			var terbaik := INF
			for sisi in [-1.0, 1.0]:
				for a in range(10, 71, 10):
					for jauh in [4.2, 5.0, 5.8]:
						var az: float = deg_to_rad(tengah + (a if tengah < 90.0 else -a) - (30.0 if q[0] == "samping" else 0.0)) * sisi
						var c: Vector3 = Vector3(cos(az) * arah, 0, sin(az)) * jauh
						var rugi: float = absf(a - 30.0) * 0.02 + jauh * 0.1 + (6.0 if c.z < 0.4 else 0.0)      # sisi z- punya rumah dan warung di latarnya
						for f in dalam:
							var o: Vector3 = pusat.call(f)
							if absf(o.z + c.z) > 10.4 or absf(o.x + c.x) > 21.0:
								rugi += 0.3
							for i in f["pos"].size():
								if i == siapa:
									continue
								var w: Vector3 = f["pos"][i] * Vector3(1, 0, 1)
								var s: float = clampf((w - o).dot(c) / c.length_squared(), 0.0, 1.0)
								if s > 0.12 and w.distance_to(o + c * s) < 0.45 + 0.35 * s:
									rugi += 0.25 + s
						if rugi < terbaik:
							terbaik = rugi
							letak = c
			print("UJI klip ", k, " kamera ", letak.snappedf(0.1), " rugi ", snappedf(terbaik, 0.1))
		else:
			var terbaik := INF
			for x in [12.5, 13.5, 14.5, 15.5, 16.5, 17.5]:
				for z in [5.0, 6.0, 7.0, 8.0]:
					var c := Vector3(x * arah, 0, z)
					var rugi: float = absf(z - 6.0) * 0.1 + absf(x - 15.5) * 0.05
					for f in dalam:
						var b: Vector3 = f["bola"].origin * Vector3(1, 0, 1)
						for i in f["pos"].size():
							var w: Vector3 = f["pos"][i] * Vector3(1, 0, 1)
							if w.distance_to(c) < 1.9:
								rugi += 2.0
							var g := clampf((w - c).dot(b - c) / maxf(0.01, (b - c).length_squared()), 0.0, 1.0)
							if g < 0.8 and w.distance_to(c.lerp(b, g)) < 0.5:
								rugi += 0.6
					if rugi < terbaik:
						terbaik = rugi
						letak = c
			print("UJI klip ", k, " kamera ", letak.snappedf(0.1), " rugi ", snappedf(terbaik, 0.1))
		u._i = 0
		u._bunyi = 0
		var s := {"f": Vector3.INF, "t": 0.0}
		var pilih := func(t: float) -> Dictionary:
			var j := 0
			while j < foto.size() - 1 and foto[j]["t"] < t:
				j += 1
			return foto[j]
		sudut = func(dt: float) -> void:
			var o: Vector3 = pusat.call(pilih.call(u.waktu))
			s.f = o if s.f == Vector3.INF else s.f.lerp(o, 1.0 - exp(-dt * 7.0 * maxf(laju, 0.5)))
			s.t += dt
			if q[0] == "gawang":
				cam.fov = 40.0
				cam.global_position = letak + Vector3(arah * 0.3 * s.t, 1.05, -0.25 * s.t)
				cam.look_at(Vector3(arah * 18.4, 1.0, 0).lerp(m.ball.global_position, 0.4))
			else:
				cam.fov = 38.0
				cam.global_position = s.f + letak * (1.0 - 0.04 * s.t) + Vector3(0, 0.9 + 0.1 * s.t, 0)
				cam.look_at(s.f + Vector3(0, 0.93, 0))
			_tampak()
		var n := int((t1 - t0) / laju * 30.0)
		print("UJI klip mulai ", _g, " banyak ", n)
		var jam := {"t": t0}
		var jalan := func() -> void:
			jam.t += laju / 60.0
			u.waktu = jam.t
			u.langkah(0.0)
		u.waktu = t0
		u.langkah(0.0)
		await maju(2)
		await rekam(n, jalan)

## Berapa lama satu gambar dengan beberapa pilihan penghalus.
func _ukur() -> void:
	_buat_laga({"auto": true})
	sudut = func(_dt: float) -> void:
		m.hud.visible = false
		cam.fov = 40.0
		cam.global_position = m.ball.global_position + Vector3(2.1, 1.0, 3.6)
		cam.look_at(m.ball.global_position + Vector3(0, 0.9, 0))
	await maju(300)
	var v := get_viewport()
	var bayang: DirectionalLight3D = m.find_children("*", "DirectionalLight3D", true, false)[0]
	for a in [["asli"], ["aniso0"], ["msaa2", "aniso0"], ["msaa0", "aniso0"], ["msaa0", "aniso0", "bayang"], ["msaa2", "aniso2"]]:
		if "aniso0" in a: v.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
		if "aniso2" in a: v.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
		if "msaa2" in a: v.msaa_3d = Viewport.MSAA_2X
		if "msaa0" in a: v.msaa_3d = Viewport.MSAA_DISABLED
		bayang.shadow_enabled = not "bayang" in a
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var t := Time.get_ticks_msec()
		for i in 2:
			await RenderingServer.frame_post_draw
		print("UJI ", a, " ms ", (Time.get_ticks_msec() - t) / 2, " skala ", v.scaling_3d_scale, " msaa ", v.msaa_3d, " aniso ", v.anisotropic_filtering_level)
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [env("KE"), "_".join(a)], 0.95)
		RenderingServer.render_loop_enabled = false

func _main() -> void:
	_buat_laga({"babak_detik": 180.0})
	var joki = Joki.new(m)
	joki.sentuh = env("SENTUH") != ""
	if env("GOCEK") != "":
		joki.gocekan = Array(env("GOCEK").split("+"))
	await maju(int(env("DARI")), joki.langkah)
	var skor := [0, 0]
	for i in int(env("N")) / 10:
		await rekam(10, joki.langkah)
		if m.score != skor:
			skor = m.score.duplicate()
			print("UJI gol ", skor, " di gambar ", _g)

## Tembakan sungguhan ke pojok, kiper menepis sendiri.
func _kiper() -> void:
	_buat_laga()
	m._on_press("oper")
	await maju(60)
	var p = m.role_of(0, 4)
	var s: float = m.attack_sign(0)
	var gk = m.gk_of(1)
	m._antre.clear()
	m.setpiece_taker = null
	m.state = "play"
	for q in m.players:
		if q.role != 0 and q != p:
			q.taruh(Vector3(s * (4.0 + q.role * 1.1), 0, (4.0 + q.role * 1.0) * (1.0 if q.team == 0 else -1.0)), Vector3(s, 0, 0))
	p.taruh(Vector3(s * 8.6, 0, float(env("Z", "1.5"))), Vector3(s, 0, 0))
	m.ball.place(p.global_position + Vector3(s * 0.5, 0.11, 0))
	m._give(p)
	var t := {"t": 0.0}
	sudut = func(dt: float) -> void:
		m.hud.visible = false
		t.t += dt
		cam.global_position = Vector3(s * (12.6 - t.t * 0.35), 0.95, 4.9 - t.t * 0.4)
		cam.fov = 29.0
		cam.look_at(Vector3(s * 18.9, 1.0, 0.0))
		_tampak()
	await maju(50, func() -> void: p.move_dir = Vector3.ZERO)
	await rekam(8)
	m._lepas_tembak(p, float(env("TENAGA", "0.85")), float(env("ARAH", "1.0")), true, false)
	await rekam(int(env("N")) - 8)
	print("UJI hasil ", m.stats, " ", m.score, " ", gk.jenis_terbang)

func _buat_jelajah(isi := {}) -> void:
	Data.koin = 9400
	Data.jelajah = {"nama": 50}.merged(isi, true)
	j = load("res://scripts/jelajah.gd").new()
	add_child(j)
	await maju(12)
	j.hud._judul_t = 0.0
	_kamera_film(j.cam, j, func() -> Array: return j.semua_warga() + [j.me])

func _sibuk() -> void:
	for i in 400:
		await get_tree().process_frame
		if i > 40 and not j.hampar.sibuk():
			break

## Naik motor sendiri di Jalan Raya, kamera di samping depan.
func _motor() -> void:
	await _buat_jelajah({"garasi": [["skuter", 1]]})
	var a := env("TEMPAT", "-40,7,1,0").split_floats(",")
	j.pindah(Vector2(a[0], a[1]), Vector2(a[2], a[3]))
	await _sibuk()
	var b = Hidup.buat(env("RODA", "skuter"), int(env("CAT", "1")))
	j.add_child(b)
	b.global_transform = Transform3D(j.me.global_basis, j.me.global_position)
	j.naiki(b)
	var arah := Vector3(a[2], 0, a[3])
	var gas := func() -> void:
		var maju_k: Vector3 = (-j.cam.global_basis.z * Vector3(1, 0, 1)).normalized()
		j.hud.joy = Vector2(arah.dot(maju_k.cross(Vector3.UP)), -arah.dot(maju_k))
	var s := {"t": 0.0}
	var kiri := float(env("SISI", "1"))
	sudut = func(dt: float) -> void:
		s.t += dt
		j.hud.visible = false
		var p: Vector3 = j.me.global_position
		var kn := arah.cross(Vector3.UP) * kiri
		var u: float = clampf(s.t / (int(env("N")) / 30.0 + 0.7), 0.0, 1.0)
		cam.global_position = p + arah * lerpf(4.6, -4.2, u * u * (3.0 - 2.0 * u)) + kn * lerpf(2.2, 3.0, sin(u * PI)) + Vector3(0, lerpf(1.15, 2.1, u), 0)
		cam.fov = 48.0
		cam.look_at(p + Vector3(0, 1.05, 0) + arah * 0.5)
	kemudi = gas
	await maju(int(env("AWAL", "70")))
	print("UJI motor ", j.me.global_position.snappedf(0.1), " laju ", snappedf(b.laju, 0.1), " joy ", j.hud.joy, " petak ", Vector2(a[0], a[1]))
	s.t = 0.0
	await rekam(int(env("N")))
	print("UJI akhir ", j.me.global_position.snappedf(0.1), " laju ", snappedf(b.laju, 0.1))

## Terbang rendah di atas gang, warga sibuk sendiri.
func _keliling() -> void:
	await _buat_jelajah()
	var a := env("TEMPAT", "-50,7,1,0").split_floats(",")
	j.pindah(Vector2(a[0], a[1]), Vector2(a[2], a[3]))
	await _sibuk()
	var jalan := env("JALUR").split_floats(",")      # x y z ke x y z, lihat x y z ke x y z
	var v := func(k: int) -> Vector3: return Vector3(jalan[k * 3], jalan[k * 3 + 1], jalan[k * 3 + 2])
	var s := {"t": 0.0}
	sudut = func(dt: float) -> void:
		s.t += dt
		j.hud.visible = false
		var u: float = clampf(s.t / (int(env("N")) / 30.0), 0.0, 1.0)
		u = lerpf(u, u * u * (3.0 - 2.0 * u), 0.5)
		cam.global_position = v.call(0).lerp(v.call(1), u)
		cam.fov = float(env("FOV", "52"))
		cam.look_at(v.call(2).lerp(v.call(3), u))
	await maju(40)
	s.t = 0.0
	await rekam(int(env("N")))

## Mencari jalan untuk adegan motor: petak jalan besar di sekitar gang.
func _jalan() -> void:
	await _buat_jelajah()
	var d = Daerah.aktif
	for x in range(-240, 260, 60):
		for z in range(-240, 260, 60):
			var q: Dictionary = d.jalan_dekat(Vector2(x, z), 40.0)
			if not q.is_empty():
				print("UJI jalan ", Vector2(x, z), " ", q)

## Mencari kecamatan lalu melihat peta besarnya. PAKET="32.15.11,..." dari web/daerah.
func _kecamatan() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute("user://daerah")
	var kode := env("PAKET").split(",")
	for k in kode:
		DirAccess.copy_absolute(ProjectSettings.globalize_path("res://web/daerah/%s.f27" % k), "user://daerah/%s.f27" % k)
	var tema := env("BAGIAN", "cari")
	if tema == "peta":
		load("res://scripts/jelajah.gd").Rumah.atur_daerah(kode[0])
	await _buat_jelajah()
	get_viewport().disable_3d = true
	if tema == "peta":
		var h: Dictionary = Daerah.aktif.jalan_dekat(Vector2(700, 700), 900.0)
		j.pindah(h["titik"], h["arah"])
		await maju(20)
		j.buka_peta()
		var peta = j.hud.peta
		peta._zum = 1.2
		peta._zum_ke = 1.2
		await maju(40)
		await rekam(int(env("N")), func() -> void: peta._zum_ke = maxf(peta._zum_ke * 0.984, 0.12))
		return
	j.buka_kecamatan()
	await maju(20)
	var p = j.hud._papan
	await rekam(8)
	var kata := env("KATA", "karawang")
	for i in kata.length():
		p._cari.text = kata.left(i + 1)
		p._cari.text_changed.emit(p._cari.text)
		await rekam(3)
	for k in kode:
		p.pilih(k)
		await rekam(maxi(4, (int(env("N")) - 8 - kata.length() * 3) / kode.size()))

func _toko() -> void:
	await _buat_jelajah()
	j.pindah(Vector2(2.9, 47.0), Vector2(0, 1))
	await _sibuk()
	j.karier.buka_toko("olahraga")
	var l = j.hud.toko_olahraga()
	var isi := env("ISI", "sepatu:1").split(",")
	for i in isi.size():
		var q := isi[i].split(":")
		if i == 0 or isi[i - 1].get_slice(":", 0) != q[0]:
			l._buka(q[0])
		l._pilih(int(q[1]))
		if i == 0:
			await maju(150)
		await rekam(int(env("N")) / isi.size())

func _pelatih() -> void:
	var Melatih = load("res://scripts/melatih.gd")
	Data.jelajah["nama"] = 30
	Melatih.mulai("pelatih", 1, 2)
	m = Match.new({"mode": "laga", "lapangan": Melatih.lapangan(), "langsung": true, "babak_detik": 90, "tim": [Data.tim_laga(Melatih.timku()), Data.tim_laga(Melatih.lawan_berikut())], "pinggir": {"peran": Melatih.peran(), "percaya": 90.0, "segar": 1.0, "tampil": {}}})
	add_child(m)
	m.rng.seed = int(env("BENIH", "4"))
	await maju(int(env("DARI", "180")))
	await rekam(10)
	m.pinggir.teriak("tekan")
	await rekam(32)
	m.pinggir._ajukan("x", env("KATA", "Dimas mulai habis napas"), [["Ganti", "ganti", Callable()], ["Tahan", "lari", Callable()]])
	await rekam(int(env("N")) - 42)

## Lapangan klub dilihat dari jalur kamera yang sama, sebelum dan sesudah dibangun: susun.py menyapunya dengan cincin.
func _klub() -> void:
	Data.koin = 9400
	Data.jelajah = {"nama": 50}
	K.beli()
	if env("JADI") == "1":
		K.d()["bangun"] = {"tribun": 3, "lantai": 2, "papan": 1, "lampu": 1}
		for k in ["es", "warung", "bengkel", "olahraga"]:
			K.ajak_sponsor(k)
	_buat_laga({"auto": true, "markas": K.rupa()} if env("JADI") == "1" else {"auto": true})
	var s := {"t": 0.0}
	sudut = func(dt: float) -> void:
		s.t += dt
		m.hud.visible = false
		var u: float = s.t / (int(env("N")) / 30.0)
		var a := lerpf(-0.62, -0.18, u)
		cam.global_position = Vector3(sin(a) * 20.0, lerpf(4.6, 3.4, u), cos(a) * 15.0)
		cam.fov = 42.0
		cam.look_at(Vector3(1.5, 1.0, -4.0))
		_tampak()
	await maju(int(env("DARI", "200")))
	s.t = 0.0
	await rekam(int(env("N")))
