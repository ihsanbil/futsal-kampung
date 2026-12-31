extends Node
## Mencari gerakan yang aneh di laga sungguhan, tiap bingkai, tiap pemain, lalu mencatat momen terburuknya.
##  tembus  : badan dua pemain saling menembus            silang  : betis kiri dan kanan bertabrakan
##  beku    : badan diam seperti patung                   putar   : badan berputar tidak wajar cepat
##  mundur  : lari kencang membelakangi arahnya           bungkuk : badan terlipat tanpa sedang beraksi
##  terbang : lepas dari lantai terlalu lama dalam satu langkah
##  melayang: dua telapak lepas dari lantai               tenggelam: telapak masuk ke lantai
##  seret   : telapak yang menapak bergeser               kangkang: kaki terbuka terlalu lebar
##  puntir  : paha terpuntir melewati batas sendi pinggul
##  sentak  : laju telapak berubah mendadak dalam satu bingkai (m/s)
## Ukur : DETIK=60 BENIH=11 godot --headless --fixed-fps 60 --path . res://tests/periksa.tscn
## Potret: FOTO="12.5:3,20.1:7" KE=/tmp/nama (dengan layar) memotret pemain itu di detik itu dari dekat, dengan BENIH yang sama.
## STIK=1: pemain dijalankan lewat stik (belok tajam, balik arah, berhenti) dan hanya dia yang diukur. Pemain -2 = yang dipegang stik.
## Pemain -1 = pembawa bola. BANYAK=24 bingkai per momen (12 per detik).
const Match = preload("res://scripts/match.gd")
const Perekam = preload("res://tests/perekam.gd")
const TULANG := ["pelvis", "neck_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]
# dari, ke, tebal
const RUAS := [["pelvis", "neck_01", 0.13], ["Head", "Head", 0.09], ["upperarm_l", "lowerarm_l", 0.045], ["lowerarm_l", "hand_l", 0.035], ["upperarm_r", "lowerarm_r", 0.045], ["lowerarm_r", "hand_r", 0.035],
	["thigh_l", "calf_l", 0.07], ["calf_l", "foot_l", 0.05], ["thigh_r", "calf_r", 0.07], ["calf_r", "foot_r", 0.05]]
var m
var rekam := {}
var mentah := {}
var lalu := {}
var tampak := {}
var lama_aneh := {}
var hasil := {}      # jenis -> [[besar, detik, pemain, keterangan]]
var banyak := {}
var total := 0
var ganti := 0          # berapa kali potongan gerak berganti
var foto := []
var stik := false
var pusat := Vector3.ZERO

func _ready() -> void:
	var benih := int(OS.get_environment("BENIH")) if OS.get_environment("BENIH") != "" else 11
	seed(benih)
	stik = OS.get_environment("STIK") != ""
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "auto": not stik, "lapangan": "gor", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	m.rng.seed = benih
	for p in m.players:
		var r := Perekam.new()
		r.tulang = TULANG
		p.lirik.get_parent().add_child(r)
		rekam[p] = r
		var r0 := Perekam.new()      # sebelum dihaluskan lembut.gd
		r0.tulang = TULANG
		p.lirik.get_parent().add_child(r0)
		p.lirik.get_parent().move_child(r0, 0)
		mentah[p] = r0
	for s in OS.get_environment("FOTO").split(",", false):
		foto.append([float(s.split(":")[0]), int(s.split(":")[1])])
	if not foto.is_empty():
		_memotret()
		return
	var lama := float(OS.get_environment("DETIK")) if OS.get_environment("DETIK") != "" else 60.0
	while m._t < lama:
		await get_tree().process_frame
		_ukur(get_process_delta_time())
	_lapor()

## Puntiran paha pada sumbunya sendiri, dilihat dari pinggul (derajat). Orang paling jauh sekitar 45.
var _diam := {}
func _puntir(p, P: Dictionary, sisi: String) -> float:
	if _diam.is_empty():
		var sk: Skeleton3D = p.lirik.get_parent()
		for b in ["pelvis", "thigh_l", "thigh_r"]:
			_diam[b] = sk.get_bone_global_rest(sk.find_bone(b)).basis.orthonormalized()
		for x in ["_l", "_r"]:
			_diam["d" + x] = (sk.get_bone_global_rest(sk.find_bone("calf" + x)).origin - sk.get_bone_global_rest(sk.find_bone("thigh" + x)).origin).normalized()
	var a: Basis = (P["pelvis"] as Transform3D).basis.orthonormalized() * (_diam["pelvis"] as Basis).inverse()
	var b: Basis = (P["thigh" + sisi] as Transform3D).basis.orthonormalized() * (_diam["thigh" + sisi] as Basis).inverse()
	var q := (a.inverse() * b).get_rotation_quaternion()
	var d: Vector3 = _diam["d" + sisi]
	return rad_to_deg(wrapf(2.0 * atan2(q.x * d.x + q.y * d.y + q.z * d.z, q.w), -PI, PI))

## Arah dan lama tiap gerakan stik.
const STIK := [[1, 0, 1.0], [0.7, -0.7, 0.6], [0, -1, 0.7], [-1, 0, 1.0], [0, 0, 0.5], [0, 1, 0.8], [1, 0, 1.2], [-1, 0, 1.0], [-0.7, 0.7, 0.5], [0.4, 0, 0.8], [0, 0, 0.6], [1, -0.4, 1.0]]
func _physics_process(_dt: float) -> void:
	if not stik or m == null or m.hud == null:
		return
	var t := fposmod(m._t, 9.7)
	for s in STIK:
		if t < s[2]:
			m.hud.joy = Vector2(s[0], s[1])
			return
		t -= s[2]

func _aksi(p) -> String:
	var out := ""
	for i in 2:
		if p.tree.get("parameters/aksi%d/active" % i):
			out += String((p._bt.get_node("aksi_klip%d" % i) as AnimationNodeAnimation).animation).substr(2) + "+"
	return out.trim_suffix("+")

func _catat(jenis: String, p, besar: float, ket := "") -> void:
	var k := [jenis, p]
	banyak[jenis] = int(banyak.get(jenis, 0)) + 1
	if not hasil.has(jenis):
		hasil[jenis] = []
	var h: Array = hasil[jenis]
	# satu kejadian yang bersambung dicatat sekali, pada saat terburuknya
	if lama_aneh.has(k) and m._t - float(lama_aneh[k][1]) < 0.35:
		var e: Array = lama_aneh[k]
		e[4] = m._t - float(e[5])
		if besar > e[0]:
			e[0] = besar
			e[3] = ket
			e[6] = m._t
		e[1] = m._t
		return
	var baru := [besar, m._t, m.players.find(p), ket, 0.0, m._t, m._t]
	lama_aneh[k] = baru
	h.append(baru)

func _ukur(dt: float) -> void:
	if m.state != "play":
		lalu.clear()
		return
	var ada := []
	for p in ([m.human] if stik else m.players):
		var P: Dictionary = rekam[p].pose
		tampak[p] = int(tampak.get(p, 0)) + 1 if p.tampak else 0
		if P.is_empty() or tampak[p] < 5:
			lalu.erase(p)
			continue
		total += 1
		ada.append(p)
		var t := {}
		for b in TULANG:
			t[b] = (P[b] as Transform3D).origin
		var aksi := _aksi(p)
		var biasa: bool = aksi == "" and p.slide_t <= 0.0 and p.dive_t <= 0.0 and p.stun <= 0.0 and p.gocek_t <= 0.0
		var ket := "%s laju %.1f %s" % [aksi if aksi != "" else "langkah", p.flat_speed(), "gocek " + p.gocek_jenis if p.gocek_t > 0.0 else ("bola" if m.ball.holder == p else "")]
		var L: Dictionary = lalu.get(p, {})
		if L.has("sejak") and p.padan._sejak < L["sejak"]:
			ganti += 1
		L["sejak"] = p.padan._sejak
		var s := _jarak(t["calf_l"], t["foot_l"], t["calf_r"], t["foot_r"])
		if s < 0.075:
			_catat("silang", p, 0.075 - s, ket)
		var tegak: float = rad_to_deg((t["neck_01"] - t["pelvis"]).angle_to(Vector3.UP))
		if biasa and tegak > 42.0 and p.role != 0:
			_catat("bungkuk", p, tegak, ket)
		var v := Vector3(p.velocity.x, 0, p.velocity.z)
		var depan: Vector3 = p.facing
		if biasa and v.length() > 3.0 and rad_to_deg(v.angle_to(depan)) > 80.0:
			_catat("mundur", p, rad_to_deg(v.angle_to(depan)), ket)
		var rendah := minf(t["ball_l"].y, t["ball_r"].y)
		var tumit := minf(t["foot_l"].y - 0.07, t["foot_r"].y - 0.07)
		if biasa and minf(rendah, tumit) > (0.17 if p.flat_speed() > 3.5 else 0.08):
			_catat("melayang", p, minf(rendah, tumit), ket + " pindah %.2f dtk lalu, rasio %.2f, geser %.2f %.2f" % [p.padan._sejak, p.padan.rasio, (p.lembut._kaki[0][6] as Vector3).length(), (p.lembut._kaki[1][6] as Vector3).length()])
		# pelari sungguhan lepas dari lantai paling lama sekitar 0,17 detik tiap langkah
		L["udara"] = float(L.get("udara", 0.0)) + dt if biasa and minf(rendah, tumit) > 0.075 else 0.0
		if L["udara"] > 0.22:
			_catat("terbang", p, L["udara"], ket + " ajek %.2f" % p.siklus.w)
		if rendah < -0.03:
			_catat("tenggelam", p, -rendah, ket)
		var buka: float = Vector2(t["foot_l"].x - t["foot_r"].x, t["foot_l"].z - t["foot_r"].z).length()
		if biasa and buka > 0.75 + 0.09 * p.flat_speed():
			_catat("kangkang", p, buka, ket)
		for sisi in ["_l", "_r"]:
			var pt := absf(_puntir(p, P, sisi))
			if pt > 50.0:
				_catat("puntir", p, pt, ket + " %s, sebelum dihaluskan %.0f" % [sisi, absf(_puntir(p, mentah[p].pose, sisi))])
		if L.has("t"):
			var gerak := 0.0
			for b in ["Head", "hand_l", "hand_r", "calf_l", "calf_r"]:
				gerak = maxf(gerak, (t[b] as Vector3).distance_to(L["t"][b]) / dt)
			var beku: float = float(L.get("beku", 0.0)) + dt if gerak < 0.05 else 0.0
			L["beku"] = beku
			if beku > 0.6:
				_catat("beku", p, beku, ket)
			var pr: float = absf(rad_to_deg(wrapf(p.rotation.y - float(L["yaw"]), -PI, PI))) / dt
			L["putar"] = lerpf(float(L.get("putar", 0.0)), pr, 0.25)
			if L["putar"] > 420.0 and p.gocek_t <= 0.0:
				_catat("putar", p, L["putar"], ket)
			var lk := {}
			for i in 2:
				var n: String = ["foot_l", "foot_r"][i]
				lk[n] = (t[n] - L["t"][n]) / dt
				lk["m" + n] = ((mentah[p].pose[n] as Transform3D).origin - (L["mentah"][n] as Vector3)) / dt if L.has("mentah") else Vector3.ZERO
				lk["s" + n] = _keadaan(p, i)
				if L.has("laju_kaki"):
					var beda: float = (lk[n] - (L["laju_kaki"][n] as Vector3)).length()
					if beda > 4.0:
						_catat("sentak", p, beda, "%s, klip %.1f, laju %.1f jadi %.1f, tinggi %.2f, [%s] jadi [%s]" % [ket, (lk["m" + n] - (L["laju_kaki"]["m" + n] as Vector3)).length(), (L["laju_kaki"][n] as Vector3).length(), (lk[n] as Vector3).length(), t[n].y, L["laju_kaki"]["s" + n], lk["s" + n]])
			L["laju_kaki"] = lk
			if biasa:
				for k in ["ball_l", "ball_r"]:
					if t[k].y < 0.035 and L["t"][k].y < 0.035:
						var g: Vector3 = (t[k] - L["t"][k]) / dt
						g.y = 0.0
						if g.length() > 0.9:
							_catat("seret", p, g.length(), ket)
		else:
			L = {"sejak": p.padan._sejak}
		L["t"] = t
		L["mentah"] = {"foot_l": (mentah[p].pose["foot_l"] as Transform3D).origin, "foot_r": (mentah[p].pose["foot_r"] as Transform3D).origin}
		L["yaw"] = p.rotation.y
		lalu[p] = L
	for i in ada.size():
		for j in range(i + 1, ada.size()):
			var a = ada[i]
			var b = ada[j]
			if a.global_position.distance_to(b.global_position) > 1.6:
				continue
			var dalam := 0.0
			var mana := ""
			for ra in RUAS:
				for rb in RUAS:
					var ta: Dictionary = lalu[a]["t"]
					var tb: Dictionary = lalu[b]["t"]
					var d := float(ra[2]) + float(rb[2]) - _jarak(ta[ra[0]], ta[ra[1]], tb[rb[0]], tb[rb[1]])
					if d > dalam:
						dalam = d
						mana = "%s x %s" % [ra[0], rb[0]]
			if dalam > 0.05:
				_catat("tembus", a, dalam, "%s, jarak %.2f, dengan %d" % [mana, a.global_position.distance_to(b.global_position), m.players.find(b)])

## Sedang apa kaki itu di lembut.gd, untuk mencari asal sentakannya.
func _keadaan(p, i: int) -> String:
	var l = p.lembut
	var k: Array = l._kaki[i]
	return "%s%s%s%s%s" % ["kunci " if k[4] else "", "tumpu " if l.tumpu == i else "", "tendang " if l.tendang == i else "", "bola %.2f " % l._bobot[i][0] if l._bobot[i][0] > 0.0 else "", "lebur %.2f" % l._sisa[14 + 3 * i].length() if l._aktif else ""] + (" ganti" if l._baru else "")

func _jarak(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var q := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return q[0].distance_to(q[1])

func _lapor() -> void:
	print("PERIKSA: %d potret pemain, ganti potongan %.2f kali per detik" % [total, ganti * 60.0 / maxi(total, 1)])
	for k in hasil:
		var h: Array = hasil[k]
		h.sort_custom(func(x, y) -> bool: return x[0] * (0.2 + x[4]) > y[0] * (0.2 + y[4]))
		print("%-10s %5.2f%% waktu, %d kejadian" % [k, 100.0 * banyak[k] / maxi(total, 1), h.size()])
		for e in h.slice(0, int(OS.get_environment("DAFTAR")) if OS.get_environment("DAFTAR") != "" else 5):
			print("     detik %.2f pemain %d besar %.3f lama %.2f  %s" % [e[6], e[2], e[0], e[4], e[3]])
	print("PERIKSA: SELESAI")
	get_tree().quit()

func _memotret() -> void:
	foto.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	RenderingServer.render_loop_enabled = false
	var f := MeshInstance3D.new()
	for n in m.find_children("*", "GeometryInstance3D", true, false):
		var q: Node = n
		while q != null and q != m and not (q is CharacterBody3D or q is RigidBody3D):
			q = q.get_parent()
		if q == m:
			n.visible = false
	f.mesh = PlaneMesh.new()
	f.mesh.size = Vector2(60, 40)
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial; varying vec3 w; void vertex(){w=VERTEX;} void fragment(){vec2 g=step(vec2(0.96),fract(w.xz*2.0)); ALBEDO=mix(vec3(0.16,0.30,0.25),vec3(0.4),max(g.x,g.y)); ROUGHNESS=0.95;}"
	f.material_override = sm
	m.add_child(f)
	m.hud.visible = false
	var kam := Camera3D.new()
	add_child(kam)
	kam.fov = 34.0
	for i in foto.size():
		while m._t < float(foto[i][0]) - 0.30 or m._t < 0.5:
			await get_tree().process_frame
		if int(foto[i][1]) == -1:
			while m.ball.holder == null or m.ball.holder.role == 0:
				await get_tree().process_frame
		var p = m.players[foto[i][1]] if int(foto[i][1]) >= 0 else (m.human if stik else m.ball.holder)
		var tengah: Vector3 = p.global_position
		var asli: Camera3D = m.cam
		for j in (int(OS.get_environment("BANYAK")) if OS.get_environment("BANYAK") != "" else 6):
			tengah = p.global_position
			var arah: Vector3 = (asli.global_position - tengah) * Vector3(1, 0, 1)
			kam.global_position = tengah + arah.normalized() * 3.9 + Vector3(0, 1.7, 0)
			kam.look_at(tengah + Vector3(0, 0.85, 0))
			kam.current = true
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s-%02d-%02d.png" % [OS.get_environment("KE"), i, j])
			RenderingServer.render_loop_enabled = false
			asli.current = true
			for k in 5:
				await get_tree().process_frame
	get_tree().quit()
