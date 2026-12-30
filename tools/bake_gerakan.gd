extends SceneTree
## Membuat assets/gerakan.res: semua gerakan pemain, ditulis sebagai pose kunci lalu dihitung ke tulang.
## Jalankan: godot --headless --path . -s tools/bake_gerakan.gd
##
## Ruang model: x = kiri, y = atas, z = depan. Sudut dalam derajat, jarak dalam meter.
## Kunci pose:
##   px py pz   geser panggul (py turun = negatif), air = tinggi lompat (klip FK)
##   pp pw pr   panggul: condong depan, putar ke kiri, miring ke kiri
##   sp sw sr   punggung, ditambahkan di atas panggul
##   hp hw hr   kepala terhadap dada (condong badan sudah diimbangi sebagian)
##   kaki IK    L_x L_y L_z (pergelangan kaki dari titik diri), L_p (jinjit +), L_w (telapak buka keluar)
##   kaki FK    L_h (paha maju), L_a (paha buka), L_k (lutut tekuk), L_f (jinjit), L_t (paha berputar keluar)
##   lengan     l_h (ayun depan), l_a (buka samping), l_e (siku tekuk), l_t (putar ke dalam)
## Huruf L/l = kiri, R/r = kanan.

const FPS := 30.0
# ukuran kaki dibaca dari kerangka model (tools/proporsi.json)
var ANK := 0.0        # tinggi pergelangan saat telapak rata di lantai
var THIGH := 0.0
var CALF := 0.0
const OUT := "res://assets/gerakan.res"

const DASAR := {
	"px": 0.0, "py": -0.05, "pz": 0.0, "air": 0.0, "pp": 4.0, "pw": 0.0, "pr": 0.0,
	"sp": 6.0, "sw": 0.0, "sr": 0.0, "hp": 0.0, "hw": 0.0, "hr": 0.0,
	"L_x": 0.13, "L_y": 0.0, "L_z": 0.0, "L_p": 0.0, "L_w": 10.0,
	"R_x": -0.13, "R_y": 0.0, "R_z": 0.0, "R_p": 0.0, "R_w": 10.0,
	"L_h": 10.0, "L_a": 5.0, "L_k": 20.0, "L_f": 0.0, "L_t": 0.0, "R_h": 10.0, "R_a": 5.0, "R_k": 20.0, "R_f": 0.0, "R_t": 0.0,
	"l_h": 8.0, "l_a": 14.0, "l_e": 25.0, "l_t": 10.0, "r_h": 8.0, "r_a": 14.0, "r_e": 25.0, "r_t": 10.0,
}

const Lembut = preload("res://scripts/lembut.gd")

## Klip yang memakai rekaman orang asli. rendah: panggul diturunkan (kuda-kuda futsal), tunduk: kepala menunduk ke bola,
## tegak: badan yang terlalu membungkuk ditegakkan sekian derajat,
## panjang: langkah dibentangkan karena pemain futsal berlari lebih kencang daripada orang yang direkam.
const REKAM := {
	"diam": {"dari": "diam", "rata": 1.0, "buka": 4.0},
	"jalan": {"dari": "jalan", "buka": 4.0},
	"joging": {"dari": "joging", "buka": 4.0, "rendah": 0.02},
	"lari": {"dari": "cepat", "buka": 3.0, "rendah": 0.03, "panjang": 1.18},
	"sprint": {"dari": "sprint", "buka": 3.0, "rendah": 0.03, "panjang": 1.25},
	"giring": {"dari": "giring", "rendah": 0.05, "tunduk": 14.0, "buka": 9.0, "panjang": 1.12},
	"rem_ka": {"dari": "rem", "rata": 0.9},
	"rem_ki": {"dari": "rem_ki", "rata": 0.9},
	"mundur": {"dari": "mundur", "rendah": 0.05, "buka": 10.0},
	"geser_ki": {"dari": "geser_ki", "tegak": 24.0},
	"geser_ka": {"dari": "geser_ka", "tegak": 24.0},
}

var sk: Skeleton3D
var rest := {}      # nama tulang -> Transform3D global saat istirahat
var idx := {}

func _init() -> void:
	var m: Node = load("res://assets/pemain.glb").instantiate()
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		rest[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
		idx[sk.get_bone_name(i)] = i
	ANK = rest["foot_l"].origin.y
	THIGH = rest["thigh_l"].origin.distance_to(rest["calf_l"].origin)
	CALF = rest["calf_l"].origin.distance_to(rest["foot_l"].origin)
	_rentangkan()
	var rekaman: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/rekaman.json"))
	# TAMBAH=1: hanya klip Jelajah Kampung yang dihitung lalu dimasukkan ke berkas yang ada, klip laga tidak disentuh
	# TAMBAH=bebas: hanya gerak bebas (tools/gerak_bebas.bin) yang diganti
	var tambah := OS.get_environment("TAMBAH") != ""
	var lib: AnimationLibrary = load(OUT) if tambah else AnimationLibrary.new()
	# TAMBAH=nama,nama: hanya klip itu; TAMBAH=kunci: semua klip yang ditulis sendiri, bukan dari rekaman orang
	var hanya_bebas := OS.get_environment("TAMBAH") == "bebas"
	var diminta := OS.get_environment("TAMBAH").split(",")
	var pilihan := (_klip() + _klip_gaya() + _klip_laga() + _klip_jelajah()).filter(func(k) -> bool: return k["nama"] in diminta or "kunci" in diminta and not REKAM.has(k["nama"]))
	for c in pilihan if hanya_bebas or not pilihan.is_empty() else _klip_jelajah() if tambah else _klip() + _klip_gaya() + _klip_laga() + _klip_jelajah() + [{"nama": "joging", "ulang": true}, {"nama": "rem_ka"}, {"nama": "rem_ki"}]:
		if REKAM.has(c["nama"]):
			c = REKAM[c["nama"]].merged({"nama": c["nama"], "ulang": c.get("ulang", false)})
			var isi: Array = rekaman[c["dari"]]["bingkai"]
			c["rekam"] = isi
			c["durasi"] = (isi.size() - 1) / FPS
			var cepat := PackedFloat32Array()
			cepat.resize(isi.size())
			cepat.fill({"joging": 3.0, "lari": 5.0, "sprint": 6.0}.get(c["nama"], 0.0))
			# lantainya dulu, karena panjang kaki dihitung dari pergelangan yang sudah menapak
			var tapak := 9.0
			for b in isi:
				var g0 := _kerangka_rekam(b, c)
				tapak = minf(tapak, minf(g0["ball_l"].origin.y, g0["ball_r"].origin.y))
			c["lantai"] = tapak - rest["ball_l"].origin.y
			_luruskan(isi, c, c["ulang"], cepat, false)
			c["lantai"] = 0.0
			# ujung kaki terendah tepat menyentuh lantai
			var dasar := 9.0
			for b in isi:
				var g := _kerangka_rekam(b, c)
				dasar = minf(dasar, minf(g["ball_l"].origin.y, g["ball_r"].origin.y))
			c["lantai"] = dasar - rest["ball_l"].origin.y
			if c["ulang"] and c["durasi"] < 1.0:
				_laju_tapak(c)
		if lib.has_animation(c["nama"]):
			lib.remove_animation(c["nama"])
		lib.add_animation(c["nama"], _bake(c))
	if hanya_bebas:
		lib.remove_animation("bebas")
	if hanya_bebas or not tambah:
		lib.add_animation("bebas", _bake_bebas())
	# titik kena bola, untuk LINTAS di player.gd
	for u in [["angkat", 0.36], ["juggling", 0.0], ["juggling", 0.6], ["juggling", 1.2], ["juggling", 1.95], ["salto", 0.625], ["pelangi", 0.27], ["pelangi", 0.4]]:
		for c in _klip():
			if c["nama"] == u[0]:
				var g := _kerangka(_di(c["kunci"], u[1]), c.get("fk", false))
				print("KENA %s %.2f: ujung kanan %.2v, ujung kiri %.2v, lutut kanan %.2v, panggul %.2v, kepala %.2v" % [u[0], u[1], g["ball_r"].origin, g["ball_l"].origin, g["calf_r"].origin, g["pelvis"].origin, g["Head"].origin])
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	for k in _miring:
		var u := [[], [], [], []]
		for q in _miring[k]:
			for i in 4:
				u[i].append(absf(q[i]) if i % 2 == 0 else q[i])
		for i in 4:
			u[i].sort()
		var tg := int(u[0].size() / 2.0)
		var p := int(u[0].size() * 0.95)
		print("BADAN %-13s miring samping %.1f/%.1f -> %.1f/%.1f   condong depan %.1f/%.1f -> %.1f/%.1f (tengah/95%%)" % [k, u[0][tg], u[0][p], u[2][tg], u[2][p], u[1][tg], u[1][p], u[3][tg], u[3][p]])
	print("GERAKAN: ", lib.get_animation_list().size(), " klip, simpan ", error_string(err))
	m.free()
	quit(0 if err == OK else 1)

# ------------------------------------------------------------------ matematika tulang
## Kerangka model diikat dalam sikap A (lengan turun, siku sedikit menekuk). Hitungan di sini memakai lengan terentang lurus ke
## samping, jadi lengannya dibuka dulu; panjang tulang tetap.
func _rentangkan() -> void:
	var asal := rest.duplicate()
	for s in ["l", "r"]:
		var x := Vector3(1.0 if s == "l" else -1.0, 0, 0)
		var a: Vector3 = asal["upperarm_" + s].origin
		var b: Vector3 = asal["lowerarm_" + s].origin
		var c: Vector3 = asal["hand_" + s].origin
		var q1 := Basis(Quaternion((b - a).normalized(), x))
		var q2 := Basis(Quaternion((c - b).normalized(), x))
		var b2 := a + x * a.distance_to(b)
		rest["upperarm_" + s] = Transform3D(q1 * asal["upperarm_" + s].basis, a)
		for n: String in asal:
			if n.ends_with("_" + s) and n.get_slice("_", 0) in ["lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"]:
				rest[n] = Transform3D(q2 * asal[n].basis, b2 + q2 * (asal[n].origin - b))

static func _rot(pitch: float, yaw: float, roll: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(-roll))

static func _frame(d: Vector3, pole: Vector3) -> Basis:
	var y := d.normalized()
	var z := pole - y * y.dot(pole)
	if z.length() < 0.001:
		z = Vector3.UP - y * y.y
	z = z.normalized()
	return Basis(y.cross(z), y, z)

## Basis global tulang supaya arah tulang = d dan sisi tekuk = pole.
func _aim(bone: String, anak: String, pole0: Vector3, d: Vector3, pole: Vector3) -> Basis:
	var a: Transform3D = rest[bone]
	var b: Transform3D = rest[anak]
	return _frame(d, pole) * _frame(b.origin - a.origin, pole0).inverse() * a.basis

## Hitung seluruh kerangka dari satu pose. Hasil: nama tulang -> Transform3D global.
func _kerangka(P: Dictionary, fk: bool) -> Dictionary:
	var G := {}
	var pel_b := _rot(P["pp"], P["pw"], P["pr"])
	var pel_o: Vector3 = rest["pelvis"].origin + Vector3(P["px"], P["py"], P["pz"])
	G["pelvis"] = Transform3D(pel_b * rest["pelvis"].basis, pel_o)
	# punggung: putaran dibagi tiga ruas
	var prev := "pelvis"
	var prev_b := pel_b
	var n := 0
	for s in ["spine_01", "spine_02", "spine_03"]:
		n += 1
		var o: Vector3 = G[prev].origin + prev_b * (rest[s].origin - rest[prev].origin)
		var f := [0.3, 0.62, 1.0][n - 1] as float
		prev_b = pel_b * _rot(P["sp"] * f, P["sw"] * f, P["sr"] * f)
		G[s] = Transform3D(prev_b * rest[s].basis, o)
		prev = s
	var chest := prev_b
	var ch_o: Vector3 = G["spine_03"].origin
	var condong: float = (P["pp"] + P["sp"]) * -0.72
	if P["pp"] < -110.0:       # berputar penuh di udara: imbangan kepala mengikuti putaran, bukan menumpuk
		condong = -41.0 * sin(deg_to_rad(P["pp"] + P["sp"]))
	var nb := chest * _rot((P["hp"] + condong) * 0.45, P["hw"] * 0.45, P["hr"] * 0.45)
	var hb := chest * _rot(P["hp"] + condong, P["hw"], P["hr"])
	var no: Vector3 = ch_o + chest * (rest["neck_01"].origin - rest["spine_03"].origin)
	G["neck_01"] = Transform3D(nb * rest["neck_01"].basis, no)
	G["Head"] = Transform3D(hb * rest["Head"].basis, no + nb * (rest["Head"].origin - rest["neck_01"].origin))
	# lengan
	for s in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		var h: float = P[s + "_h"]
		var a: float = P[s + "_a"]
		# bahu ikut terangkat saat lengan naik
		var up := clampf((maxf(absf(h), a) - 50.0) / 120.0, 0.0, 1.0)
		var cl: String = "clavicle_" + s
		var cb := chest * Basis(Vector3.BACK, deg_to_rad(sg * up * 36.0)) * Basis(Vector3.UP, deg_to_rad(-sg * clampf(h, -40.0, 90.0) * 0.12))
		var co: Vector3 = ch_o + chest * (rest[cl].origin - rest["spine_03"].origin)
		G[cl] = Transform3D(cb * rest[cl].basis, co)
		var uo: Vector3 = co + cb * (rest["upperarm_" + s].origin - rest[cl].origin)
		var ar := chest * Basis(Vector3.RIGHT, deg_to_rad(-h)) * Basis(Vector3.BACK, deg_to_rad(sg * a))
		var d1 := ar * Vector3.DOWN
		var pole := (ar * Vector3.BACK).rotated(d1.normalized(), deg_to_rad(sg * float(P[s + "_t"])))
		var e: float = deg_to_rad(maxf(2.0, P[s + "_e"]))
		var d2 := d1 * cos(e) + pole * sin(e)
		var pole2 := pole * cos(e) - d1 * sin(e)
		var ub := _aim("upperarm_" + s, "lowerarm_" + s, Vector3.BACK, d1, pole)
		var lb := _aim("lowerarm_" + s, "hand_" + s, Vector3.BACK, d2, pole2)
		var lo: Vector3 = uo + d1 * (rest["lowerarm_" + s].origin - rest["upperarm_" + s].origin).length()
		var ho: Vector3 = lo + d2 * (rest["hand_" + s].origin - rest["lowerarm_" + s].origin).length()
		G["upperarm_" + s] = Transform3D(ub, uo)
		G["lowerarm_" + s] = Transform3D(lb, lo)
		var hr: Transform3D = rest["hand_" + s]
		var hd0 := Vector3(sg, 0, 0)
		var tekuk := Basis(d2.cross(pole2).normalized(), deg_to_rad(float(P.get(s + "_w", 0.0))))      # pergelangan menekuk ke arah kelingking
		G["hand_" + s] = Transform3D(tekuk * _frame(d2, pole2) * _frame(hd0, Vector3.BACK).inverse() * hr.basis, ho)
	# kaki
	for S in ["L", "R"]:
		var s: String = S.to_lower()
		var sg := 1.0 if S == "L" else -1.0
		var hip: Vector3 = pel_o + pel_b * (rest["thigh_" + s].origin - rest["pelvis"].origin)
		var d1: Vector3
		var d2: Vector3
		var pole: Vector3
		var foot_b: Basis
		if fk:
			var lr := pel_b * Basis(Vector3.RIGHT, deg_to_rad(-float(P[S + "_h"]))) * Basis(Vector3.BACK, deg_to_rad(sg * float(P[S + "_a"]))) * Basis(Vector3.UP, deg_to_rad(sg * float(P[S + "_t"])))
			d1 = lr * Vector3.DOWN
			pole = lr * Vector3.BACK
			var k := deg_to_rad(maxf(1.0, P[S + "_k"]))
			d2 = d1 * cos(k) - pole * sin(k)
			var shin := lr * Basis(Vector3.RIGHT, k)
			foot_b = shin * Basis(Vector3.UP, deg_to_rad(sg * float(P[S + "_w"]))) * Basis(Vector3.RIGHT, deg_to_rad(P[S + "_f"]))
		else:
			var yaw: float = sg * float(P[S + "_w"])
			foot_b = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(P[S + "_p"]))
			# target pergelangan; saat jinjit, pergelangan naik di atas ujung kaki
			var ank := Vector3(P[S + "_x"], ANK + float(P[S + "_y"]), P[S + "_z"])
			var pitch: float = deg_to_rad(P[S + "_p"])
			if pitch > 0.0:
				ank.y += sin(pitch) * 0.075
			var v := ank - hip
			var L := maxf(0.2, Lembut.lunak(v.length(), (THIGH + CALF) * 0.997))
			var u := v.normalized()
			var fw := (pel_b * Basis(Vector3.UP, deg_to_rad(yaw * 0.7))) * Vector3.BACK
			pole = (fw - u * fw.dot(u)).normalized()
			var ca := clampf((THIGH * THIGH + L * L - CALF * CALF) / (2.0 * THIGH * L), -1.0, 1.0)
			d1 = u * ca + pole * sqrt(1.0 - ca * ca)
			var knee := hip + d1 * THIGH
			d2 = (hip + u * L - knee).normalized()
		var p1 := (pole - d1 * pole.dot(d1)).normalized()
		# sisi depan betis ikut berputar bersama lutut; diproyeksikan dari paha, ia terbalik begitu
		# lutut menekuk lewat 90 derajat
		var p2 := (p1 * d1.dot(d2) - d1 * p1.dot(d2)).normalized()
		var ko := hip + d1 * THIGH
		var ao := ko + d2 * CALF
		G["thigh_" + s] = Transform3D(_aim("thigh_" + s, "calf_" + s, Vector3.BACK, d1, p1), hip)
		G["calf_" + s] = Transform3D(_aim("calf_" + s, "foot_" + s, Vector3.BACK, d2, p2), ko)
		G["foot_" + s] = Transform3D(foot_b * rest["foot_" + s].basis, ao)
		var bo: Vector3 = ao + foot_b * (rest["ball_" + s].origin - rest["foot_" + s].origin)
		# jari kaki menekuk saat menolak lantai
		var tp := clampf(float(P[S + "_p"]) if not fk else 0.0, 0.0, 45.0)
		G["ball_" + s] = Transform3D(foot_b * Basis(Vector3.RIGHT, deg_to_rad(-tp * 0.8)) * rest["ball_" + s].basis, bo)
	if fk:
		_tapak(G, float(P["air"]))
	return G

## Klip FK: geser badan ke atas atau bawah sampai titik terendah pas di lantai.
func _tapak(G: Dictionary, air: float) -> void:
	var low := 99.0
	var tebal := {"pelvis": 0.13, "calf_l": 0.055, "calf_r": 0.055, "foot_l": 0.075, "foot_r": 0.075, "ball_l": 0.03, "ball_r": 0.03,
		"hand_l": 0.035, "hand_r": 0.035, "lowerarm_l": 0.05, "lowerarm_r": 0.05, "upperarm_l": 0.1, "upperarm_r": 0.1, "spine_03": 0.13, "Head": 0.09}
	for b in tebal:
		low = minf(low, G[b].origin.y - tebal[b])
	for b in G:
		G[b].origin.y += air - low

# ------------------------------------------------------------------ rekaman orang asli
## Satu bingkai dari tools/rekaman.json (tools/ambil_rekaman.py) ke kerangka pemain.
func _q(a: Array) -> Basis:
	return Basis(Quaternion(a[0], a[1], a[2], a[3]).normalized())

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

var _rata := {}
func _rata_kepala(c: Dictionary) -> Basis:
	var k: String = c["nama"]
	if not _rata.has(k):
		var a := Quaternion(0, 0, 0, 0)
		var q0 := _q(c["rekam"][0]["R_head"]).get_rotation_quaternion()
		for b in c["rekam"]:
			var q := _q(b["R_head"]).get_rotation_quaternion()
			a += q if q.dot(q0) >= 0.0 else -q
		_rata[k] = Basis(a.normalized())
	return _rata[k]

## Sendi paha pada kerangka alat rekam terletak terlalu ke depan: orang yang berdiri tegak pun kakinya terbaca 13 cm di belakang
## panggul, sehingga pemain tampak condong dan setengah jongkok. Panggul digeser ke tempat yang seharusnya.
const PINGGUL_MUNDUR := -0.075

func _kerangka_rekam(b: Dictionary, c: Dictionary) -> Dictionary:
	var G := {}
	var pel := _q(b["R_root"])
	var pinggul: Vector3 = (rest["thigh_l"].origin + rest["thigh_r"].origin) * 0.5 - rest["pelvis"].origin
	var o := Vector3(b["xz"][0], b["y"][0] + float(b.get("angkat", 0.0)) - float(c.get("rendah", 0.0)) - float(c.get("lantai", 0.0)), b["xz"][1]) + pel * Vector3(0, 0, PINGGUL_MUNDUR) - pel * pinggul
	G["pelvis"] = Transform3D(pel * rest["pelvis"].basis, o)
	var prev := "pelvis"
	var pb := pel
	# Leher rekaman punya simpangan tetap bawaan alat rekam (leher miring ke satu sisi, kepala ke sisi lain, berbentuk S).
	# Yang dipakai hanya goyangannya terhadap rata-rata klip; arah pandang rata-rata lurus ke depan, leher di antara dada dan kepala.
	var goyang := _q(b["R_head"]) * _rata_kepala(c).inverse()
	var kepala := Basis(Quaternion.IDENTITY.slerp(goyang.get_rotation_quaternion(), 0.7)) * Basis(Vector3.RIGHT, deg_to_rad(4.0 + float(c.get("tunduk", 0.0))))
	var tegak := deg_to_rad(float(c.get("tegak", 0.0)))
	for it in [["spine_01", "R_lowerback", 0.4], ["spine_02", "R_upperback", 0.7], ["spine_03", "R_thorax", 1.0], ["neck_01", "", 0.0], ["Head", "", 0.0]]:
		var n: String = it[0]
		o = G[prev].origin + pb * (rest[n].origin - rest[prev].origin)
		if n == "Head":
			pb = kepala
		elif n == "neck_01":
			pb = Basis(pb.get_rotation_quaternion().slerp(kepala.get_rotation_quaternion(), 0.5))
		else:
			pb = Basis(Vector3.RIGHT, -tegak * float(it[2])) * _q(b[it[1]])
		G[n] = Transform3D(pb * rest[n].basis, o)
		prev = n
	var dada := Basis(Vector3.RIGHT, -tegak) * _q(b["R_thorax"])
	for s in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		var cl: String = "clavicle_" + s
		var cb := _q(b["R_" + s + "clavicle"])
		G[cl] = Transform3D(cb * rest[cl].basis, G["spine_03"].origin + dada * (rest[cl].origin - rest["spine_03"].origin))
		var d1 := _v(b[s + "d1"]).normalized()
		var d2 := _v(b[s + "d2"]).normalized()
		var pol := _v(b[s + "pol"])
		var buka: float = c.get("buka", 0.0)
		if buka > 0.0:      # lengan sedikit dibuka: dada pemain lebih lebar daripada orang yang direkam
			var bb := dada * Basis(Vector3.BACK, deg_to_rad(sg * buka)) * dada.inverse()
			d1 = bb * d1
			d2 = bb * d2
			pol = bb * pol
		pol = (pol - d1 * pol.dot(d1)).normalized()
		var pol2 := (pol * d1.dot(d2) - d1 * pol.dot(d2)).normalized()
		var uo: Vector3 = G[cl].origin + cb * (rest["upperarm_" + s].origin - rest[cl].origin)
		var lo: Vector3 = uo + d1 * (rest["lowerarm_" + s].origin - rest["upperarm_" + s].origin).length()
		var ho: Vector3 = lo + d2 * (rest["hand_" + s].origin - rest["lowerarm_" + s].origin).length()
		G["upperarm_" + s] = Transform3D(_aim("upperarm_" + s, "lowerarm_" + s, Vector3.BACK, d1, pol), uo)
		G["lowerarm_" + s] = Transform3D(_aim("lowerarm_" + s, "hand_" + s, Vector3.BACK, d2, pol2), lo)
		G["hand_" + s] = Transform3D(_frame(d2, pol2) * _frame(Vector3(sg, 0, 0), Vector3.BACK).inverse() * rest["hand_" + s].basis, ho)
		# kaki: pergelangan tepat di tempat rekaman, lutut ke arah rekaman
		var hip: Vector3 = G["pelvis"].origin + pel * (rest["thigh_" + s].origin - rest["pelvis"].origin)
		var ank := _v(b[s + "ank"])
		ank += Vector3(b["xz"][0], 0.0, b["xz"][1])
		ank.x *= float(c.get("lebar", 1.0))
		ank.z *= float(c.get("panjang", 1.0))
		ank.y = maxf(ank.y - float(c.get("lantai", 0.0)) - float(b.get("turun_" + s, 0.0)), ANK - 0.012)
		var fb := _q(b["R_" + s + "foot"])
		if c.has("rata"):      # telapak yang di lantai benar-benar datar
			var z := fb * Vector3.BACK
			var datar := Vector3(z.x, 0, z.z).normalized()
			var w := (1.0 - smoothstep(ANK, ANK + 0.05, ank.y)) * float(c["rata"])
			fb = Basis(Quaternion.IDENTITY.slerp(Quaternion(z.normalized(), datar), w)) * fb
		# ujung kaki tidak boleh menembus lantai
		if c.has("bebas"):
			var turun_ujung: float = (fb * (rest["ball_" + s].origin - rest["foot_" + s].origin)).y
			ank.y = maxf(ank.y, rest["ball_" + s].origin.y - 0.004 - turun_ujung)
		var v := ank - hip
		var L := maxf(0.2, Lembut.lunak(v.length(), (THIGH + CALF) * 0.997))
		var u := v.normalized()
		var lut := _v(b[s + "lutut"])
		lut = (lut - u * lut.dot(u)).normalized()
		var ca := clampf((THIGH * THIGH + L * L - CALF * CALF) / (2.0 * THIGH * L), -1.0, 1.0)
		var k1 := u * ca + lut * sqrt(1.0 - ca * ca)
		var ko := hip + k1 * THIGH
		var k2 := (hip + u * L - ko).normalized()
		var p1 := (lut - k1 * lut.dot(k1)).normalized()
		var p2 := (p1 * k1.dot(k2) - k1 * p1.dot(k2)).normalized()
		var jinjit := rad_to_deg(asin(clampf(-(fb * Vector3.BACK).y, -1.0, 1.0)))
		var ao := hip + u * L
		G["thigh_" + s] = Transform3D(_aim("thigh_" + s, "calf_" + s, Vector3.BACK, k1, p1), hip)
		G["calf_" + s] = Transform3D(_aim("calf_" + s, "foot_" + s, Vector3.BACK, k2, p2), ko)
		G["foot_" + s] = Transform3D(fb * rest["foot_" + s].basis, ao)
		var bo: Vector3 = ao + fb * (rest["ball_" + s].origin - rest["foot_" + s].origin)
		# jari menekuk hanya selama masih menekan lantai
		var tekan := 1.0 - smoothstep(0.035, 0.09, bo.y)
		G["ball_" + s] = Transform3D(fb * Basis(Vector3.RIGHT, deg_to_rad(-clampf(jinjit, 0.0, 50.0) * 0.85 * tekan)) * rest["ball_" + s].basis, bo)
	return G

## Laju telapak saat menapak, arah dan besarnya: angka untuk LANGKAH di player.gd supaya kaki tidak meluncur.
func _laju_tapak(c: Dictionary) -> void:
	var g := []
	for b in c["rekam"]:
		g.append(_kerangka_rekam(b, c))
	var v := []
	for s in ["ball_l", "ball_r"]:
		for i in g.size() - 1:
			var a: Vector3 = g[i][s].origin
			var z: Vector3 = g[i + 1][s].origin
			if maxf(a.y, z.y) < rest[s].origin.y + 0.02:
				v.append((z - a) * FPS)
	var r := Vector3.ZERO
	for x in v:
		r += x / maxf(1.0, v.size())
	var e := 0.0
	for x in v:
		e += Vector2(x.x - r.x, x.z - r.z).length() / v.size()
	print("  %-9s laju pas kaki: maju %.2f, kiri %.2f (goyang %.2f, %d bingkai menapak)" % [c["nama"], -r.z, -r.x, e, v.size()])

# ------------------------------------------------------------------ kurva
static func _isi(p: Dictionary) -> Dictionary:
	var d := DASAR.duplicate()
	d.merge(p, true)
	return d

## Pose kunci [detik, {ubahan}] ; tiap kunci meneruskan kunci sebelumnya. Kurva Catmull-Rom.
static func _kunci(keys: Array, awal := {}) -> Array:
	var out := []
	var cur := _isi(awal)
	for k in keys:
		cur = cur.duplicate()
		cur.merge(k[1], true)
		out.append([float(k[0]), cur])
	return out

static func _di(keys: Array, t: float) -> Dictionary:
	if t <= keys[0][0]:
		return keys[0][1]
	var last := keys.size() - 1
	if t >= keys[last][0]:
		return keys[last][1]
	var i := 0
	while keys[i + 1][0] < t:
		i += 1
	var t0: float = keys[i][0]
	var t1: float = keys[i + 1][0]
	var h := t1 - t0
	var u := (t - t0) / h
	var out := {}
	for k in keys[i][1]:
		var a: float = keys[i][1][k]
		var b: float = keys[i + 1][1][k]
		var m0 := 0.0
		var m1 := 0.0
		if i > 0:
			m0 = _tan(keys[i - 1], keys[i], keys[i + 1], k)
		if i + 1 < last:
			m1 = _tan(keys[i], keys[i + 1], keys[i + 2], k)
		var u2 := u * u
		var u3 := u2 * u
		out[k] = (2 * u3 - 3 * u2 + 1) * a + (u3 - 2 * u2 + u) * h * m0 + (-2 * u3 + 3 * u2) * b + (u3 - u2) * h * m1
	return out

## Kemiringan monoton: tidak melewati pose kunci (tidak ada goyangan yang tidak diminta).
static func _tan(a: Array, b: Array, c: Array, k: String) -> float:
	var d0: float = (b[1][k] - a[1][k]) / (b[0] - a[0])
	var d1: float = (c[1][k] - b[1][k]) / (c[0] - b[0])
	if d0 * d1 <= 0.0:
		return 0.0
	return 2.0 * d0 * d1 / (d0 + d1)

# ------------------------------------------------------------------ gerak bebas (scripts/padan.gd)
const PUTAR := ["R_root", "R_lowerback", "R_upperback", "R_thorax", "R_head", "R_lclavicle", "R_rclavicle", "R_lfoot", "R_rfoot"]
const VEKTOR := ["ank", "lutut", "d1", "d2", "pol"]
const BEBAS := {"bebas": true, "rendah": 0.03, "buka": 4.0, "rata": 0.6}

## Bingkai dari tools/gerak_bebas.bin; cermin = kiri dan kanan ditukar.
func _bebas(data: PackedByteArray, awal: int, kanal: int, i: int, cermin: bool) -> Dictionary:
	var x := PackedFloat32Array()
	for j in kanal:
		x.append(data.decode_s16(awal + (i * kanal + j) * 2) / 8192.0)
	var b := {}
	var j := 0
	for k in PUTAR:
		var kk: String = k
		var q := [x[j], x[j + 1], x[j + 2], x[j + 3]]
		if cermin:
			q = [q[0], -q[1], -q[2], q[3]]
			if k[2] in ["l", "r"] and not k in ["R_lowerback", "R_root"]:
				kk = "R_" + ("r" if k[2] == "l" else "l") + k.substr(3)
		b[kk] = q
		j += 4
	var sg := -1.0 if cermin else 1.0
	for s in ["l", "r"]:
		var s2: String = ("r" if s == "l" else "l") if cermin else s
		for k in VEKTOR:
			b[s2 + k] = [sg * x[j], x[j + 1], x[j + 2]]
			j += 3
	b["y"] = [x[j]]
	b["xz"] = [sg * x[j + 1], x[j + 2]]
	b["laju"] = Vector3(sg * x[j + 3], x[j + 4], sg * x[j + 5]) * 4.0      # kiri, maju, putar
	return b

## Semua gerak bebas disambung jadi satu klip panjang, ditambah ciri tiap bingkai untuk dicari saat laga.
func _bake_bebas() -> Animation:
	var f := FileAccess.open("res://tools/gerak_bebas.bin", FileAccess.READ)
	var n_kepala := f.get_32()
	var kepala: Dictionary = JSON.parse_string(f.get_buffer(n_kepala).get_string_from_utf8())
	var data := f.get_buffer(f.get_length() - 4 - n_kepala)
	var kanal: int = kepala["kanal"]
	var a := Animation.new()
	var tr := {}
	var batas := PackedInt32Array()        # awal tiap potongan
	var laju := PackedVector3Array()       # kiri, maju, putar
	var kaki := [PackedVector3Array(), PackedVector3Array()]
	var datar := []
	var tangan := PackedFloat32Array()     # tinggi telapak tangan dari bahu
	var jenis := PackedByteArray()         # tiap potongan: 1 = kuda-kuda bertahan
	var n := 0
	for cermin in [false, true]:
		for ik in kepala["klip"].size():
			var kl: Array = kepala["klip"][ik]
			var isi := []
			for i in int(kl[2]):
				isi.append(_bebas(data, 0, kanal, int(kl[1]) + i, cermin))
			var c: Dictionary = BEBAS.duplicate()
			c.merge(kl[3], true)
			jenis.append(int(kl[3].get("siaga", 0)))
			c["nama"] = "%s%s" % [kl[0], cermin]
			c["rekam"] = isi
			var cepat := PackedFloat32Array()
			for b in isi:
				cepat.append(Vector2(b["laju"].x, b["laju"].y).length())
			_luruskan(isi, c, false, cepat, jenis[-1] == 1)
			if not cermin:
				datar.append(_datarkan(isi, c))
			for q in 2:
				var ks: String = "turun_" + ["l", "r"][1 - q if cermin else q]
				for i in isi.size():
					isi[i][ks] = datar[ik][q][i]
			batas.append(n)
			var lastq := {}
			for b in isi:
				# pemain futsal melangkah lebih panjang daripada orang yang direkam
				var v: Vector3 = b["laju"]
				var bentang := 1.0 + 0.22 * smoothstep(2.0, 4.2, Vector2(v.x, v.y).length())
				var lebar := 1.0 + 0.12 * smoothstep(0.5, 1.4, absf(v.x)) if jenis[-1] == 1 else 1.0
				if jenis[-1] == 1:
					bentang = 1.0 + 0.18 * smoothstep(0.5, 1.4, absf(v.y))
				c["panjang"] = bentang
				c["lebar"] = lebar
				var G := _kerangka_rekam(b, c)
				_luruskan_badan(G, Vector2(v.x, v.y).length(), jenis[-1] == 1)
				_kunci_pose(a, tr, lastq, float(n) / FPS, G)
				laju.append(Vector3(v.x * lebar, v.y * bentang, v.z))
				kaki[0].append(G["ball_l"].origin)
				kaki[1].append(G["ball_r"].origin)
				tangan.append(maxf(G["hand_l"].origin.y - G["upperarm_l"].origin.y, G["hand_r"].origin.y - G["upperarm_r"].origin.y))
				n += 1
	batas.append(n)
	a.length = float(n) / FPS
	a.set_meta("jenis", jenis)
	a.set_meta("buang", _tangan_tinggi(tangan))
	_ciri(a, batas, laju, kaki, n)
	return a

## Bingkai dengan tangan setinggi bahu atau lebih (orang yang direkam sedang menangkap atau memblok bola tangan):
## tidak wajar untuk pemain futsal yang sedang berlari, jadi tidak dipakai. Isinya pasangan [awal, akhir) bingkai.
func _tangan_tinggi(tangan: PackedFloat32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var i := 0
	while i < tangan.size():
		if tangan[i] < -0.02:
			i += 1
			continue
		var a := i
		var z := i
		while i < tangan.size() and i - z < 12:
			if tangan[i] > -0.02:
				z = i
			i += 1
		# mulai dari saat tangan baru mulai naik
		while a > 0 and tangan[a] > -0.24 and tangan[a - 1] < tangan[a] + 0.02:
			a -= 1
		while z < tangan.size() - 1 and tangan[z] > -0.24:
			z += 1
		out.append(a)
		out.append(z + 1)
	return out

## Orang yang direkam tidak selalu menapak di tinggi yang sama. Tiap tumpuan diturunkan sampai ujung kakinya pas di lantai;
## di antara dua tumpuan koreksinya beralih pelan.
func _datarkan(isi: Array, c: Dictionary) -> Array:
	var kaki := [[], []]
	for b in isi:
		var g := _kerangka_rekam(b, c)
		kaki[0].append(g["ball_l"].origin)
		kaki[1].append(g["ball_r"].origin)
	var out := []
	var dasar: float = rest["ball_l"].origin.y + 0.002
	for s in 2:
		var k: Array = kaki[s]
		var titik := []        # [bingkai, koreksi]
		var i := 1
		while i < k.size() - 1:
			var mulai := i
			var rendah := 9.0
			var di := i
			while i < k.size() - 1:
				var v: Vector3 = (k[i + 1] - k[i - 1]) * FPS * 0.5
				var l: Vector3 = isi[i]["laju"]
				if Vector2(v.x + l.x, v.z + l.y).length() > 1.3 or k[i].y > 0.13 or i - mulai > 20:
					break
				if k[i].y < rendah:
					rendah = k[i].y
					di = i
				i += 1
			if i - mulai >= 2:
				titik.append([di, clampf(rendah - dasar, -0.04, 0.075)])
			i += 1
		var turun := PackedFloat32Array()
		turun.resize(k.size())
		var p := 0
		for f in k.size():
			if titik.is_empty():
				break
			while p < titik.size() - 1 and f > titik[p + 1][0]:
				p += 1
			var a: Array = titik[p]
			var z: Array = titik[mini(p + 1, titik.size() - 1)]
			turun[f] = lerpf(a[1], z[1], smoothstep(float(a[0]), float(z[0]), float(f))) if z[0] > a[0] else a[1]
		out.append(turun)
	return out

## Ciri tiap bingkai: jalur dan arah badan 0,2 / 0,4 / 0,7 detik ke depan, letak dan laju kaki.
func _ciri(a: Animation, batas: PackedInt32Array, laju: PackedVector3Array, kaki: Array, n: int) -> void:
	var C := []
	for i in 5:
		var p := PackedVector4Array()
		p.resize(n)
		C.append(p)
	var fase := PackedFloat32Array()
	fase.resize(n)
	var napak := PackedByteArray()
	napak.resize(n)
	for ib in batas.size() - 1:
		var a0 := batas[ib]
		var a1 := batas[ib + 1]
		var tapak := []         # [bingkai, fase 0 kiri atau 0.5 kanan]
		var lama := [true, true]
		for i in range(a0, a1):
			var pos := Vector2.ZERO
			var yaw := 0.0
			var j := i
			var hasil := []
			for k in range(1, 22):
				var v := laju[mini(j, a1 - 1)]
				pos += Vector2(v.x, v.y).rotated(-yaw) / FPS     # x kiri, y maju; putar ke kiri = x bertambah
				yaw += v.z / FPS
				j += 1
				if k in [6, 12, 21]:
					hasil.append([pos, yaw])
			var v0 := laju[i]
			var kv := []
			for s in 2:
				var q0: Vector3 = kaki[s][maxi(i - 1, a0)]
				var q1: Vector3 = kaki[s][mini(i + 1, a1 - 1)]
				kv.append((q1 - q0) * FPS * 0.5)
				var diam: bool = kaki[s][i].y < rest["ball_l"].origin.y + 0.035 and Vector2(kv[s].x + v0.x, kv[s].z + v0.y).length() < 0.9
				if diam:
					napak[i] |= 1 << s
				if diam and not lama[s] and (tapak.is_empty() or tapak[-1][1] != s * 0.5):
					tapak.append([i, s * 0.5])
				lama[s] = diam
			C[0][i] = Vector4(hasil[1][0].x, hasil[1][0].y, hasil[2][0].x, hasil[2][0].y)
			C[1][i] = Vector4(v0.x, v0.y, hasil[1][1], hasil[2][1])
			C[2][i] = Vector4(hasil[0][0].x, hasil[0][0].y, hasil[0][1], v0.z * 0.1)
			C[3][i] = Vector4(kaki[0][i].x, kaki[0][i].z, kaki[1][i].x, kaki[1][i].z)
			C[4][i] = Vector4(kv[0].z, kv[1].z, kaki[0][i].y, kaki[1][i].y)
		# fase langkah: kaki kiri menapak = 0, kanan = 0,5
		if tapak.size() < 2:
			tapak = [[a0, 0.0], [a0 + 12, 0.5]]
		for i in range(a0, a1):
			var k := 0
			while k < tapak.size() - 2 and i >= tapak[k + 1][0]:
				k += 1
			var u := float(i - tapak[k][0]) / maxf(1.0, tapak[k + 1][0] - tapak[k][0])
			fase[i] = fposmod(float(tapak[k][1]) + 0.5 * u, 1.0)
	a.set_meta("batas", batas)
	a.set_meta("laju", laju)
	a.set_meta("ciri", C)
	a.set_meta("fase", fase)
	a.set_meta("napak", napak)
	var cepat := 0.0
	for v in laju:
		cepat = maxf(cepat, Vector2(v.x, v.y).length())
	print("BEBAS: %d bingkai, %d potongan, laju tertinggi %.1f" % [n, batas.size() - 1, cepat])

## Orang yang direkam lebih pendek kakinya, jadi pemain ikut setengah jongkok. Panggul dinaikkan sampai kaki tumpunya
## selurus orang sungguhan: hampir lurus saat berdiri dan berjalan, menekuk secukupnya saat berlari.
func _luruskan(isi: Array, c: Dictionary, ulang: bool, laju: PackedFloat32Array, siaga: bool) -> void:
	var n := isi.size()
	var boleh := PackedFloat32Array()
	for f in n:
		isi[f].erase("angkat")
		var g := _kerangka_rekam(isi[f], c)
		var h := 0.12
		var lurus := lerpf(lerpf(0.9975, 0.993, smoothstep(0.2, 1.2, laju[f])), 0.968, smoothstep(1.6, 4.2, laju[f]))
		if siaga:
			lurus = 0.945
		elif c["nama"] in ["giring", "mundur", "geser_ki", "geser_ka", "rem_ka", "rem_ki"]:
			lurus = 0.955
		for s in ["l", "r"]:
			var paha: Vector3 = g["thigh_" + s].origin
			var ank: Vector3 = g["foot_" + s].origin
			var r := (THIGH + CALF) * (lurus if ank.y < ANK + 0.035 else 0.992)
			var d := Vector2(paha.x - ank.x, paha.z - ank.z).length()
			h = minf(h, sqrt(maxf(r * r - d * d, 0.0)) - (paha.y - ank.y))
		boleh.append(maxf(h, -0.25))      # kaki orang yang direkam bisa lebih pendek atau lebih panjang daripada pemain
	var sempit := PackedFloat32Array()
	for f in n:
		var m := 9.0
		for k in range(-4, 5):
			m = minf(m, boleh[posmod(f + k, n) if ulang else clampi(f + k, 0, n - 1)])
		sempit.append(m)
	for f in n:
		var r := 0.0
		for k in range(-4, 5):
			r += sempit[posmod(f + k, n) if ulang else clampi(f + k, 0, n - 1)] / 9.0
		isi[f]["angkat"] = r

## Dada dibuka, punggung atas dan leher ditegakkan, di semua klip: kerangka model dan orang yang direkam sama-sama agak
## membungkuk dengan kepala maju. Arah pandang kepala dan letak tangan tidak berubah; lengan dihitung ulang dari bahu baru.
## Badan orang yang direkam sering miring ke samping atau terlalu condong. Kemiringannya dibatasi halus menurut lajunya:
## berdiri dan berjalan hampir tegak, berlari condong secukupnya, kuda-kuda bertahan boleh lebih merunduk.
var _miring := {}

## Sikap diam dibuat sama kiri dan kanan: tiap tulang dirata-ratakan dengan cerminan tulang di seberangnya, lalu disusun ulang
## dari panggul supaya panjang tulang tetap. bobot 1 = persis sama; sedikit sisa membuat badannya tetap hidup.
## dari: pose yang dicerminkan; untuk langkah, itu pose setengah siklus kemudian, jadi ayunan kiri dan kanan sama lebar.
func _setangkup(G: Dictionary, bobot: float, kaki: bool, dari := G) -> void:
	if bobot <= 0.001:
		return
	var cermin := Basis.from_scale(Vector3(-1, 1, 1))
	var arah := {}
	var seberang := {}
	for n: String in G:
		arah[n] = (G[n].basis * rest[n].basis.inverse()).orthonormalized()
		seberang[n] = (dari[n].basis * rest[n].basis.inverse()).orthonormalized()
	var dasar := minf(G["ball_l"].origin.y, G["ball_r"].origin.y)
	var urut := G.keys()
	urut.sort_custom(func(a, b): return idx[a] < idx[b])
	for n: String in urut:
		var bawah: bool = n == "pelvis" or n.get_slice("_", 0) in ["thigh", "calf", "foot", "ball"]
		if bawah and not kaki:
			continue
		var lawan := n
		if n.ends_with("_l"):
			lawan = n.trim_suffix("_l") + "_r"
		elif n.ends_with("_r"):
			lawan = n.trim_suffix("_r") + "_l"
		var c: Basis = cermin * seberang[lawan] * cermin
		var b := Basis(Quaternion(arah[n]).slerp(Quaternion(c.orthonormalized()), 0.5 * bobot))
		var o: Vector3 = G[n].origin
		if n == "pelvis":
			o.x *= 1.0 - bobot
		else:
			var induk := sk.get_bone_name(sk.get_bone_parent(idx[n]))
			o = G[induk].origin + (G[induk].basis * rest[induk].basis.inverse()) * (rest[n].origin - rest[induk].origin)
		G[n] = Transform3D(b * rest[n].basis, o)
	if kaki:
		var naik := dasar - minf(G["ball_l"].origin.y, G["ball_r"].origin.y)
		for n: String in G:
			G[n].origin.y += naik

## Berdiri santai seperti orang sungguhan: badan tepat di atas panggul, mata kaki tepat di bawah panggul dan lutut searah telapak,
## lengan jatuh di samping badan (rekamannya condong ke belakang, kakinya tertinggal, dan lengan bawahnya mencuat ke luar).
var _awal_santai := {}

func _santai(G: Dictionary, nama: String) -> void:
	var atas := []
	for n: String in G:
		if not n.get_slice("_", 0) in ["thigh", "calf", "foot", "ball"]:
			atas.append(n)
	var pg: Vector3 = (G["thigh_l"].origin + G["thigh_r"].origin) * 0.5
	var v: Vector3 = G["neck_01"].origin - pg
	_putar_ruas(G, atas, pg, Basis(Vector3.RIGHT, deg_to_rad(1.5 - rad_to_deg(atan2(v.z, v.y)))))
	if not _awal_santai.has(nama):
		_awal_santai[nama] = pg.z
	for n: String in G:      # panggul tepat di tengah, goyangan kecilnya tetap
		G[n].origin.z -= _awal_santai[nama]
	for s in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		var geser: Vector3 = Vector3(sg * (0.108 if nama == "diam" else 0.140), G["foot_" + s].origin.y, rest["foot_" + s].origin.z) - G["foot_" + s].origin
		G["foot_" + s].origin += geser
		G["ball_" + s].origin += geser
		if nama == "diam":
			_arahkan(G, "upperarm_" + s, "lowerarm_" + s, ["upperarm_" + s, "lowerarm_" + s, "hand_" + s], Vector3(sg * 0.185, -0.982, -0.035))
			_arahkan(G, "lowerarm_" + s, "hand_" + s, ["lowerarm_" + s, "hand_" + s], Vector3(sg * 0.035, -0.955, 0.270))
	_tegak_kaki(G, 7.0)

## Tulang diputar sependek mungkin sampai menghadap ke arah yang diminta; sedikit ayunan aslinya disisakan.
func _arahkan(G: Dictionary, dari: String, ke: String, ikut: Array, arah: Vector3) -> void:
	var a: Vector3 = (G[ke].origin - G[dari].origin).normalized()
	var ada := []
	for n: String in ikut:
		if G.has(n):
			ada.append(n)
	_putar_ruas(G, ada, G[dari].origin, Basis(Quaternion.IDENTITY.slerp(Quaternion(a, arah.normalized()), 0.92)))

## Berdiri santai: panggul dinaikkan sampai lutut hanya menekuk sebesar `tekuk` derajat, telapak tetap di tempatnya.
func _tegak_kaki(G: Dictionary, tekuk: float) -> void:
	var r := sqrt(THIGH * THIGH + CALF * CALF + 2.0 * THIGH * CALF * cos(deg_to_rad(tekuk)))
	var naik := 9.0
	for s in ["l", "r"]:
		var v: Vector3 = G["foot_" + s].origin - G["thigh_" + s].origin
		naik = minf(naik, sqrt(maxf(r * r - v.x * v.x - v.z * v.z, 0.0)) + v.y)
	for n: String in G:
		if not n.get_slice("_", 0) in ["thigh", "calf", "foot", "ball"]:
			G[n].origin.y += naik
	for s in ["l", "r"]:
		var hip: Vector3 = G["thigh_" + s].origin + Vector3(0, naik, 0)
		var ank: Vector3 = G["foot_" + s].origin
		var lama: Vector3 = G["foot_" + s].basis * rest["foot_" + s].basis.inverse() * Vector3.BACK      # lutut searah telapak
		var u := (ank - hip).normalized()
		var L := (ank - hip).length()
		var lut := (lama - u * lama.dot(u)).normalized()
		var ca := clampf((THIGH * THIGH + L * L - CALF * CALF) / (2.0 * THIGH * L), -1.0, 1.0)
		var k1 := u * ca + lut * sqrt(1.0 - ca * ca)
		var ko := hip + k1 * THIGH
		var k2 := (ank - ko).normalized()
		var p1 := (lut - k1 * lut.dot(k1)).normalized()
		G["thigh_" + s] = Transform3D(_aim("thigh_" + s, "calf_" + s, Vector3.BACK, k1, p1), hip)
		G["calf_" + s] = Transform3D(_aim("calf_" + s, "foot_" + s, Vector3.BACK, k2, (p1 * k1.dot(k2) - k1 * p1.dot(k2)).normalized()), ko)

func _luruskan_badan(G: Dictionary, laju: float, siaga: bool) -> void:
	var v: Vector3 = G["neck_01"].origin - G["pelvis"].origin
	var samping := rad_to_deg(atan2(v.x, v.y))
	var depan := rad_to_deg(atan2(v.z, v.y))
	var lari := smoothstep(1.5, 4.5, laju)
	var maks_s := lerpf(1.5, 4.0, lari)
	var tengah := lerpf(3.0, 9.0, lari) + (9.0 if siaga else 0.0)
	var maks_d := lerpf(3.0, 5.0, lari)
	var ds := maks_s * tanh(samping / maks_s) - samping
	var dd := tengah + maks_d * tanh((depan - tengah) / maks_d) - depan
	var kepala: Basis = G["Head"].basis
	var ikut := ["spine_01", "spine_02", "spine_03", "neck_01", "Head"]
	for s in ["_l", "_r"]:
		ikut.append_array(["clavicle" + s, "upperarm" + s, "lowerarm" + s, "hand" + s])
	# panggul ikut ditegakkan dengan poros kedua sendi paha (kaki tidak bergeser); kalau hanya punggungnya, perut jadi membusung
	var poros: Vector3 = (G["thigh_l"].origin - G["thigh_r"].origin).normalized()
	_putar_ruas(G, ["pelvis"] + ikut, (G["thigh_l"].origin + G["thigh_r"].origin) * 0.5, Basis(poros, deg_to_rad(dd * 0.75)))
	dd *= 0.25
	for i in 3:      # dibagi rata di tiga ruas punggung; ruas atas berpengaruh lebih kecil, jadi putarannya sedikit dilebihkan
		_putar_ruas(G, ikut.slice(i), G[ikut[i]].origin, Basis(Vector3.RIGHT, deg_to_rad(dd * 0.47)) * Basis(Vector3.BACK, deg_to_rad(-ds * 0.47)))
	# garis bahu dan kepala ikut didatarkan
	var dada: Basis = (G["spine_03"].basis * rest["spine_03"].basis.inverse()).orthonormalized()
	var rol := rad_to_deg(asin(clampf(dada.x.y, -1.0, 1.0)))
	_putar_ruas(G, ikut.slice(2), G["spine_03"].origin, Basis(dada.z.normalized(), deg_to_rad(maks_s * tanh(rol / maks_s) - rol)))
	var kp: Basis = (kepala * rest["Head"].basis.inverse()).orthonormalized()
	rol = rad_to_deg(asin(clampf(kp.x.y, -1.0, 1.0)))
	G["Head"].basis = Basis(kp.z.normalized(), deg_to_rad(maks_s * tanh(rol / maks_s) - rol)) * kepala
	if not siaga:
		_rapatkan_lengan(G, laju)
	if siaga or laju < 1.5:
		_setangkup(G, 0.85 * (1.0 - smoothstep(0.4, 1.5, laju)), false)
	var h: Vector3 = G["neck_01"].origin - G["pelvis"].origin
	var k := "%s %s" % ["siaga" if siaga else "biasa", "diam" if laju < 0.3 else ("jalan" if laju < 1.8 else ("joging" if laju < 4.0 else "lari"))]
	if not _miring.has(k):
		_miring[k] = []
	_miring[k].append([samping, depan, rad_to_deg(atan2(h.x, h.y)), rad_to_deg(atan2(h.z, h.y))])

## Lengan orang yang direkam sering mengembang jauh ke samping, apalagi sebelah saja. Berjalan: lengan mengayun di sisi badan;
## makin kencang larinya, makin boleh mengembang. Ayunan ke depan dan belakang tidak diubah.
func _rapatkan_lengan(G: Dictionary, laju: float) -> void:
	var lari := smoothstep(1.8, 5.0, laju)
	var dada: Basis = (G["spine_03"].basis * rest["spine_03"].basis.inverse()).orthonormalized()
	for s in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		for it in [["upperarm_" + s, "lowerarm_" + s, lerpf(9.0, 20.0, lari), lerpf(7.0, 14.0, lari)], ["lowerarm_" + s, "hand_" + s, lerpf(2.0, 14.0, lari), lerpf(8.0, 14.0, lari)]]:
			var v: Vector3 = dada.inverse() * (G[it[1]].origin - G[it[0]].origin).normalized()
			var buka := rad_to_deg(asin(clampf(v.x * sg, -1.0, 1.0)))
			if buka <= it[2]:
				continue
			var baru := deg_to_rad(it[2] + it[3] * tanh((buka - it[2]) / it[3]))
			var datar := Vector3(0, v.y, v.z).normalized()
			var w := datar * cos(baru) + Vector3(sg * sin(baru), 0, 0)
			var ikut := ["lowerarm_" + s, "hand_" + s]
			if it[0].begins_with("upper"):
				ikut.push_front("upperarm_" + s)
			_putar_ruas(G, ikut, G[it[0]].origin, Basis(Quaternion((dada * v).normalized(), (dada * w).normalized())))

const TEGAK := {"spine_02": 1.5, "spine_03": 2.0, "neck_01": 4.0}
const BAHU_BUKA := 2.0

func _tegakkan(G: Dictionary) -> void:
	var tangan := {}
	for s in ["l", "r"]:
		tangan[s] = [G["hand_" + s], G["lowerarm_" + s].origin, G["upperarm_" + s]]
	var kepala: Basis = G["Head"].basis
	var ikut := ["spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r"]
	for ruas in ["spine_02", "spine_03", "neck_01"]:
		var kanan: Vector3 = (G[ruas].basis * rest[ruas].basis.inverse()).orthonormalized().x
		_putar_ruas(G, ikut.slice(ikut.find(ruas), 4 if ruas == "neck_01" else ikut.size()), G[ruas].origin, Basis(kanan, deg_to_rad(-TEGAK[ruas])))
	G["Head"].basis = kepala
	var atas: Vector3 = (G["spine_03"].basis * rest["spine_03"].basis.inverse()).orthonormalized().y
	for s in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		_putar_ruas(G, ["clavicle_" + s, "upperarm_" + s], G["clavicle_" + s].origin, Basis(atas, deg_to_rad(sg * BAHU_BUKA)))
		var bahu: Vector3 = G["upperarm_" + s].origin
		var tujuan: Vector3 = tangan[s][0].origin
		var siku: Vector3 = tangan[s][1]
		var a: float = (rest["lowerarm_" + s].origin - rest["upperarm_" + s].origin).length()
		var b: float = (rest["hand_" + s].origin - rest["lowerarm_" + s].origin).length()
		var v := tujuan - bahu
		var L := clampf(v.length(), absf(a - b) + 0.01, (a + b) * 0.9995)
		var u := v.normalized()
		var tekuk := siku - bahu
		tekuk = (tekuk - u * tekuk.dot(u)).normalized()
		var ca := clampf((a * a + L * L - b * b) / (2.0 * a * L), -1.0, 1.0)
		var siku2: Vector3 = bahu + (u * ca + tekuk * sqrt(1.0 - ca * ca)) * a
		var ujung := bahu + u * L
		var lama_a: Vector3 = G["lowerarm_" + s].origin
		# putaran terkecil dari arah lama ke arah baru, jadi puntiran lengan tetap
		var d_lama: Vector3 = (siku - (tangan[s][2] as Transform3D).origin).normalized()
		G["upperarm_" + s] = Transform3D(Basis(Quaternion(d_lama, (siku2 - bahu).normalized())) * tangan[s][2].basis, bahu)
		G["lowerarm_" + s] = Transform3D(Basis(Quaternion((tujuan - lama_a).normalized(), (ujung - siku2).normalized())) * G["lowerarm_" + s].basis, siku2)
		G["hand_" + s].origin = ujung

func _putar_ruas(G: Dictionary, tulang: Array, poros: Vector3, b: Basis) -> void:
	for n in tulang:
		G[n] = Transform3D(b * G[n].basis, poros + b * (G[n].origin - poros))

func _kunci_pose(a: Animation, tr: Dictionary, lastq: Dictionary, t: float, G: Dictionary) -> void:
	_tegakkan(G)
	for b in G:
		var par := sk.get_bone_parent(idx[b])
		var pn := sk.get_bone_name(par)
		var pg: Transform3D = G[pn] if G.has(pn) else rest[pn]
		var q: Quaternion = (pg.basis.inverse() * G[b].basis).orthonormalized().get_rotation_quaternion()
		if lastq.has(b) and lastq[b].dot(q) < 0.0:
			q = -q
		lastq[b] = q
		if not tr.has(b):
			tr[b] = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tr[b], NodePath("Rig/Skeleton3D:" + b))
			a.track_set_interpolation_type(tr[b], Animation.INTERPOLATION_CUBIC)      # 30 kunci per detik disambung lengkung, bukan garis patah
		a.rotation_track_insert_key(tr[b], t, q)
		if b == "pelvis":
			if not tr.has("pos"):
				tr["pos"] = a.add_track(Animation.TYPE_POSITION_3D)
				a.track_set_path(tr["pos"], NodePath("Rig/Skeleton3D:pelvis"))
				a.track_set_interpolation_type(tr["pos"], Animation.INTERPOLATION_CUBIC)
			a.position_track_insert_key(tr["pos"], t, pg.affine_inverse() * G[b].origin)

func _bake(c: Dictionary) -> Animation:
	var a := Animation.new()
	var dur: float = c["durasi"]
	var loop: bool = c.get("ulang", false)
	var fk: bool = c.get("fk", false)
	var fps := FPS if c.has("rekam") else FPS * 2.0      # semua gerak yang ditulis sendiri 60 gambar per detik
	var n := int(round(dur * fps))
	a.length = dur
	if c.has("bola"):
		a.set_meta("bola", c["bola"])
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tr := {}
	var lastq := {}
	var jejak := PackedVector3Array()
	var lentur := _lenturkan(c) if c.has("kunci") else {}
	for f in n + 1:
		var t := float(f) / fps
		var tt := fposmod(t, dur) if loop else t
		var G := {}
		if c.has("rekam"):
			G = _kerangka_rekam(c["rekam"][(f % n) if loop else f], c)
			var laju := float({"jalan": 1.5, "joging": 3.0, "lari": 4.5, "sprint": 6.0, "giring": 3.0}.get(c["nama"], 0.0))
			_luruskan_badan(G, laju, String(c["nama"]).begins_with("geser"))
			if c["nama"] in ["jalan", "joging", "lari", "sprint"]:
				var H := _kerangka_rekam(c["rekam"][(f + n / 2) % n], c)
				_luruskan_badan(H, laju, false)
				_setangkup(G, 1.0, false, H)
		else:
			var P: Dictionary = c["fungsi"].call(tt / dur) if c.has("fungsi") else _di(c["kunci"], tt)
			if not lentur.is_empty():
				P = P.duplicate()
			for k in lentur:
				P[k] = lentur[k][mini(int(round(tt * HALUS)), lentur[k].size() - 1)]
			G = _kerangka(P, fk)
		_setangkup(G, float({"diam": 0.92, "pinggang": 0.92, "siaga": 0.85, "kiper_siaga": 0.85}.get(c["nama"], 0.0)), true)
		if c["nama"] in ["diam", "pinggang"]:
			_santai(G, c["nama"])
		_kunci_pose(a, tr, lastq, t, G)
		if c.has("kaki") and (fps == FPS or f % 2 == 0):      # tetap 30 titik per detik
			jejak.append(G["ball_" + c["kaki"]].origin)
	if c.has("kaki"):
		a.set_meta("jejak", jejak)      # jalan ujung kaki yang menendang, dipakai lembut.gd _sambut
	return a

## Badan orang tidak sampai di pose berikutnya serempak: punggung menyusul panggul, lengan menyusul punggung, siku paling akhir,
## dan yang diayun kencang sedikit kebablasan lalu kembali. [getaran per detik, redaman] tiap bagian. Kaki dan bola tetap tepat waktu.
const LENTUR := {"sp": [9.0, 0.85], "sw": [8.0, 0.8], "sr": [8.0, 0.8], "hp": [8.0, 0.85], "hw": [7.0, 0.85], "hr": [7.0, 0.85],
	"l_h": [5.6, 0.7], "l_a": [5.6, 0.72], "l_t": [5.6, 0.8], "l_e": [4.6, 0.68], "r_h": [5.6, 0.7], "r_a": [5.6, 0.72], "r_t": [5.6, 0.8], "r_e": [4.6, 0.68]}
# tangannya harus tepat di suatu tempat (bola, lantai, tas, kartu), jadi tidak dilenturkan
const TEPAT := ["terbang", "tangkap", "blok_kiper", "lempar", "tepuk", "kartu", "minum", "ambil", "simpan", "ganti", "jab", "silang", "tangkis", "tahan", "siap", "pegang", "leher", "dorong"]
const HALUS := 240

func _lenturkan(c: Dictionary) -> Dictionary:
	if c.get("fk", false) or TEPAT.any(func(n: String) -> bool: return String(c["nama"]).begins_with(n)):
		return {}
	var dur: float = c["durasi"]
	var ulang: bool = c.get("ulang", false)
	var n := int(round(dur * HALUS))
	var out := {}
	var y := {}
	var v := {}
	for k in LENTUR:
		out[k] = PackedFloat32Array()
		y[k] = float(_di(c["kunci"], 0.0)[k])
		v[k] = 0.0
	for putaran in (3 if ulang else 1):
		for i in n + 1:
			var P := _di(c["kunci"], float(i) / HALUS)
			for k in LENTUR:
				if putaran == (2 if ulang else 0):
					out[k].append(y[k])
				if i == n and ulang:
					continue
				var w: float = TAU * LENTUR[k][0]
				v[k] += ((float(P[k]) - y[k]) * w * w - 2.0 * float(LENTUR[k][1]) * w * v[k]) / HALUS
				y[k] += v[k] / HALUS
	return out

# ------------------------------------------------------------------ gerak berulang
static func _halus(x: float) -> float:
	return 0.5 - 0.5 * cos(PI * clampf(x, 0.0, 1.0))

static func _denyut(x: float, c: float, w: float) -> float:
	var d := fposmod(x - c + 0.5, 1.0) - 0.5
	return exp(-pow(d / w, 2.0))

## Satu siklus langkah. Telapak diam di lantai selama tumpu, jadi jarak per siklus = L / tumpu.
static func _langkah(t: float, o: Dictionary) -> Dictionary:
	var P := DASAR.duplicate()
	var L: float = o["L"]
	var beta: float = o["tumpu"]
	var dirx: float = o.get("dx", 0.0)      # arah langkah: 1 = ke kiri
	var dirz: float = o.get("dz", 1.0)
	var maju: Array = []
	for i in 2:
		var S: String = ["L", "R"][i]
		var sg := 1.0 if i == 0 else -1.0
		var u := fposmod(t + 0.5 * i, 1.0)
		var x := 0.0
		var y := 0.0
		var p := 0.0
		if u < beta:
			var s := u / beta
			x = L * (0.5 - s)
			p = lerpf(float(o.get("tumit", -14.0)), 0.0, _halus(s / 0.22)) + float(o.get("tolak", 42.0)) * pow(clampf((s - 0.5) / 0.5, 0.0, 1.0), 1.6)
		else:
			var w := (u - beta) / (1.0 - beta)
			x = L * (_halus(w * 1.06) - 0.5)
			y = float(o["angkat"]) * pow(sin(PI * pow(w, 0.8)), 1.2)
			var tk := sin(PI * minf(1.0, w * 1.55)) if w < 0.65 else 0.0
			y += float(o.get("tendang", 0.0)) * tk
			x -= float(o.get("tendang", 0.0)) * 0.55 * tk
			p = float(o.get("tolak", 42.0)) * (1.0 - _halus(w * 1.7)) + float(o.get("lipat", 25.0)) * sin(PI * minf(1.0, w * 1.4)) * (1.0 if w < 0.72 else 0.0) + float(o.get("tumit", -14.0)) * _halus((w - 0.45) / 0.55)
		P[S + "_x"] = sg * float(o.get("lebar", 0.1)) + x * dirx
		P[S + "_z"] = x * dirz + float(o.get("geser_z", 0.0))
		P[S + "_y"] = y
		P[S + "_p"] = p * (1.0 if dirz >= 0.0 else 0.55)
		P[S + "_w"] = float(o.get("buka", 6.0))
		maju.append(x / (L * 0.5))
	var c2 := cos(4.0 * PI * (t - beta * 0.5))
	var c1 := cos(TAU * (t - 0.03))
	var s1 := sin(TAU * (t - beta * 0.5) + PI * 0.5)
	P["py"] = -float(o["rendah"]) - float(o["naik"]) * c2 * (-1.0 if o.get("jalan", false) else 1.0)
	P["px"] = float(o.get("goyang", 0.012)) * s1
	var putar: float = o["putar"]
	P["pp"] = float(o["condong"]) * 0.45
	P["pw"] = -putar * c1
	P["pr"] = -float(o.get("pinggul", 4.0)) * s1
	P["sp"] = float(o["condong"]) * 0.55 + 1.6 * c2
	P["sw"] = putar * 2.1 * c1
	P["sr"] = float(o.get("pinggul", 4.0)) * 1.1 * s1
	P["hw"] = -putar * 0.9 * c1
	P["hp"] = float(o.get("kepala", 0.0)) - 1.5 * c2
	var ay: float = o["ayun"]
	var lag := cos(TAU * (t - 0.03 - 0.035))
	P["l_h"] = float(o.get("ayun0", 0.0)) - ay * c1
	P["r_h"] = float(o.get("ayun0", 0.0)) + ay * c1
	var e0: float = o["siku"]
	var e1: float = o.get("siku_ayun", 16.0)
	P["l_e"] = e0 - e1 * lag
	P["r_e"] = e0 + e1 * lag
	var ab: float = o.get("lengan", 12.0)
	P["l_a"] = ab + 4.0 * c1
	P["r_a"] = ab - 4.0 * c1
	P["l_t"] = float(o.get("silang", 22.0)) - 10.0 * c1
	P["r_t"] = float(o.get("silang", 22.0)) + 10.0 * c1
	return P

static func _jalan(t: float) -> Dictionary:
	return _langkah(t, {"L": 0.66, "tumpu": 0.6, "angkat": 0.05, "tendang": 0.05, "rendah": 0.035, "naik": 0.014, "condong": 5.0, "putar": 6.0,
		"ayun": 24.0, "ayun0": 2.0, "siku": 24.0, "siku_ayun": 9.0, "lengan": 9.0, "silang": 14.0, "tolak": 34.0, "lipat": 12.0, "tumit": -16.0, "jalan": true, "lebar": 0.095, "pinggul": 4.0, "goyang": 0.02})

static func _lari(t: float) -> Dictionary:
	return _langkah(t, {"L": 0.74, "tumpu": 0.29, "angkat": 0.13, "tendang": 0.24, "rendah": 0.085, "naik": 0.032, "condong": 15.0, "putar": 9.0,
		"ayun": 40.0, "ayun0": -4.0, "siku": 82.0, "siku_ayun": 14.0, "lengan": 13.0, "silang": 26.0, "lebar": 0.075, "lipat": 34.0, "tumit": -8.0})

static func _sprint(t: float) -> Dictionary:
	return _langkah(t, {"L": 0.86, "tumpu": 0.215, "angkat": 0.2, "tendang": 0.36, "rendah": 0.1, "naik": 0.04, "condong": 24.0, "putar": 12.0,
		"ayun": 60.0, "ayun0": -6.0, "siku": 92.0, "siku_ayun": 20.0, "lengan": 12.0, "silang": 24.0, "lebar": 0.06, "lipat": 45.0, "tumit": 4.0, "tolak": 48.0, "kepala": -4.0})

static func _giring(t: float) -> Dictionary:
	var P := _langkah(t, {"L": 0.68, "tumpu": 0.31, "angkat": 0.09, "tendang": 0.14, "rendah": 0.115, "naik": 0.022, "condong": 18.0, "putar": 7.0,
		"ayun": 26.0, "ayun0": -2.0, "siku": 62.0, "siku_ayun": 10.0, "lengan": 32.0, "silang": 10.0, "lebar": 0.1, "kepala": 13.0, "buka": 10.0})
	# kaki kanan mencolek bola tepat sebelum menapak (fase 0,48)
	var w := _denyut(t, 0.47, 0.06)
	P["R_z"] += 0.13 * w
	P["R_y"] += 0.035 * w
	P["R_p"] += 18.0 * w
	return P

static func _mundur(t: float) -> Dictionary:
	return _langkah(t, {"L": 0.5, "tumpu": 0.42, "angkat": 0.07, "tendang": 0.03, "rendah": 0.13, "naik": 0.016, "condong": 17.0, "putar": 5.0, "dz": -1.0,
		"ayun": 13.0, "ayun0": 12.0, "siku": 66.0, "siku_ayun": 8.0, "lengan": 34.0, "silang": 4.0, "lebar": 0.14, "tolak": 14.0, "lipat": 10.0, "tumit": 12.0, "buka": 12.0})

static func _geser(t: float, arah: float) -> Dictionary:
	var P := _langkah(t, {"L": 0.36, "tumpu": 0.46, "angkat": 0.07, "rendah": 0.16, "naik": 0.02, "condong": 20.0, "putar": 2.0, "dx": arah, "dz": 0.0,
		"ayun": 5.0, "ayun0": 18.0, "siku": 58.0, "siku_ayun": 5.0, "lengan": 44.0, "silang": -6.0, "lebar": 0.24, "tolak": 14.0, "lipat": 6.0, "tumit": 6.0, "buka": 16.0, "pinggul": 3.0})
	P["pr"] += arah * 4.0
	return P

static func _diam(t: float) -> Dictionary:
	var a := sin(TAU * t)
	var n := sin(TAU * t * 2.0 + 0.8)
	var b := sin(TAU * t + 1.3)
	return _isi({"px": 0.045 * a, "py": -0.042 - 0.012 * absf(a), "pr": 4.5 * a, "pw": 5.0 * b, "sr": -5.0 * a, "sp": 7.0 + 1.6 * n, "sw": -4.0 * b,
		"L_x": 0.14, "L_z": 0.05, "R_x": -0.14, "R_z": -0.03, "L_w": 14.0, "R_w": 20.0,
		"hw": 14.0 * sin(TAU * t + 2.2) + 5.0 * n, "hp": 1.0 + 2.0 * n,
		"l_h": 4.0 + 5.0 * a, "r_h": 6.0 - 5.0 * a, "l_a": 13.0 + 1.5 * n, "r_a": 14.0 + 1.5 * n, "l_e": 24.0 + 4.0 * n, "r_e": 30.0 - 4.0 * b, "l_t": 24.0, "r_t": 26.0})

## Pose jagoan di menu: satu kaki menginjak bola, tangan di pinggang.
static func _injak(t: float) -> Dictionary:
	var a := sin(TAU * t)
	var n := sin(TAU * t * 2.0 + 0.6)
	return _isi({"px": -0.075 + 0.012 * a, "py": -0.035 - 0.004 * n, "pr": -6.0 + 1.0 * a, "pw": -8.0 + 2.0 * a, "pp": -2.0, "sr": 7.0 - 1.0 * a, "sp": 2.0 + 1.5 * n, "sw": 7.0,
		"R_x": -0.13, "R_z": -0.05, "R_w": 24.0, "L_x": 0.15 + 0.012 * a, "L_z": 0.25 + 0.02 * n, "L_y": 0.2, "L_w": 12.0, "L_p": -6.0 + 5.0 * n,
		"hw": 10.0 * sin(TAU * t + 2.0), "hp": -3.0 + 1.5 * n, "hr": -3.0,
		"r_h": -22.0, "r_a": 46.0 + 1.0 * n, "r_e": 98.0, "r_t": 66.0, "l_h": 8.0 + 2.0 * a, "l_a": 17.0 + 1.5 * n, "l_e": 30.0, "l_t": 24.0})

## Tolak pinggang, menunggu giliran.
static func _pinggang(t: float) -> Dictionary:
	var a := sin(TAU * t)
	var n := sin(TAU * t * 2.0 + 0.8)
	return _isi({"px": 0.05 * a, "py": -0.012 - 0.006 * absf(a), "pr": 4.0 * a, "pw": 6.0, "sr": -5.0 * a, "sp": 4.0 + 1.5 * n, "sw": -4.0,
		"L_x": 0.18, "L_z": 0.08, "R_x": -0.17, "R_z": -0.05, "L_w": 20.0, "R_w": 24.0, "hw": 16.0 * sin(TAU * t + 2.2), "hp": 1.0 + 2.0 * n,
		"l_h": -20.0, "r_h": -22.0, "l_a": 46.0 + n, "r_a": 46.0 + n, "l_e": 98.0, "r_e": 96.0, "l_t": 66.0, "r_t": 66.0})

static func _siaga(t: float) -> Dictionary:
	# kuda-kuda bertahan: memantul kecil di ujung kaki
	var a := sin(TAU * t)
	var d := 0.5 - 0.5 * cos(TAU * t * 4.0)
	return _isi({"px": 0.03 * a, "py": -0.15 + 0.022 * d, "pp": 11.0, "sp": 13.0, "pr": 3.0 * a, "sr": -3.0 * a, "pw": 4.0 * a, "sw": -3.0 * a,
		"L_x": 0.23, "R_x": -0.23, "L_z": 0.06, "R_z": -0.05, "L_w": 16.0, "R_w": 20.0, "L_p": 8.0 + 7.0 * d, "R_p": 9.0 + 7.0 * d,
		"l_h": 24.0 + 4.0 * a, "r_h": 24.0 - 4.0 * a, "l_a": 40.0 + 2.0 * d, "r_a": 40.0 + 2.0 * d, "l_e": 58.0 - 5.0 * d, "r_e": 58.0 - 5.0 * d, "l_t": -4.0, "r_t": -4.0})

static func _kiper_siaga(t: float) -> Dictionary:
	# dua tarikan napas: tangan di depan setinggi pinggang, jari tak pernah diam, berat berpindah kaki
	var P := _siaga(fposmod(t * 2.0, 1.0))
	P["py"] -= 0.06
	P["L_x"] = 0.28
	P["R_x"] = -0.28
	for i in 2:
		var s: String = ["l", "r"][i]
		var g := sin(TAU * (t * 3.0 + 0.31 * i)) * 0.6 + sin(TAU * (t + 0.5 * i)) * 0.8
		P[s + "_h"] += 11.0 + 4.0 * g
		P[s + "_a"] = 37.0 + 3.0 * sin(TAU * (t * 2.0 + 0.2 + 0.4 * i))
		P[s + "_e"] = 62.0 + 7.0 * g
		P[s + "_t"] = -10.0 + 5.0 * sin(TAU * (t + 0.25 + 0.3 * i))
	return P

## Joget kemenangan: pinggul bergoyang, jempol naik bergantian.
static func _joget(t: float) -> Dictionary:
	var a := sin(TAU * t * 2.0)
	var b := cos(TAU * t * 4.0)
	var naik := _halus(0.5 + 0.9 * sin(TAU * t))
	return _isi({"px": 0.085 * a, "py": -0.13 - 0.03 * b, "pr": 13.0 * a, "pw": 12.0 * sin(TAU * t * 2.0 + 0.7), "pp": -3.0, "sp": 9.0, "sr": -15.0 * a, "sw": -9.0 * a,
		"hr": 9.0 * a, "hp": -5.0 + 4.0 * b, "L_x": 0.19, "R_x": -0.19, "L_z": 0.03, "L_p": 20.0 * maxf(0.0, -a), "R_p": 20.0 * maxf(0.0, a), "L_w": 20.0, "R_w": 20.0,
		"l_h": lerpf(30.0, 88.0, naik) + 8.0 * b, "r_h": lerpf(88.0, 30.0, naik) + 8.0 * b, "l_a": 32.0, "r_a": 32.0,
		"l_e": lerpf(100.0, 66.0, naik), "r_e": lerpf(66.0, 100.0, naik), "l_t": 0.0, "r_t": 0.0})

static func _sorak(t: float) -> Dictionary:
	var j := maxf(0.0, sin(TAU * t))
	var s := maxf(0.0, -sin(TAU * t))
	return _isi({"py": -0.02 + 0.24 * j - 0.17 * s, "pp": 2.0 + 10.0 * s, "sp": 2.0 + 8.0 * s, "hp": -12.0, "L_y": 0.2 * j, "R_y": 0.2 * j, "L_p": 45.0 * j, "R_p": 45.0 * j, "L_z": 0.02 - 0.08 * j, "R_z": -0.1 * j,
		"l_h": 158.0 - 30.0 * s, "r_h": 158.0 - 30.0 * s, "l_a": 14.0, "r_a": 14.0, "l_e": 18.0 + 50.0 * s, "r_e": 18.0 + 50.0 * s, "l_t": 0.0, "r_t": 0.0})

## Lengan terentang sambil lari (dipakai sebagai lapisan lengan).
static func _pesawat(t: float) -> Dictionary:
	var a := sin(TAU * t)
	return _isi({"sr": 12.0 * a, "sp": 4.0, "l_h": 0.0, "r_h": 0.0, "l_a": 92.0 - 12.0 * a, "r_a": 92.0 + 12.0 * a, "l_e": 8.0, "r_e": 8.0, "l_t": 0.0, "r_t": 0.0, "hp": -10.0})

## Minta bola: tangan kanan diangkat tinggi dan digoyang (lapisan lengan).
static func _minta(t: float) -> Dictionary:
	var a := sin(TAU * t)
	return _isi({"l_h": 20.0, "l_a": 16.0, "l_e": 58.0, "l_t": 10.0, "r_h": 164.0 + 5.0 * a, "r_a": 14.0 + 7.0 * a, "r_e": 14.0 + 6.0 * a, "r_t": 34.0})

## Kiper memeluk bola di dada (lapisan lengan).
static func _pegang(_t: float) -> Dictionary:
	return _isi({"l_h": 34.0, "r_h": 34.0, "l_a": 12.0, "r_a": 12.0, "l_e": 88.0, "r_e": 88.0, "l_t": 34.0, "r_t": 34.0})

# ------------------------------------------------------------------ gerak sekali
static func _k_tembak() -> Array:
	# kena bola di 0,13 detik. Pinggul membuka lebih dulu, paha menyusul, betis mencambuk terakhir; lengan kiri terbuka ke belakang
	# lalu menyilang ke depan melawan kaki kanan, badan mendarat di kaki yang menendang dan melangkah lagi
	return _kunci([
		[0.0, {"py": -0.09, "pp": 6.0, "sp": 1.0, "pw": -28.0, "sw": -14.0, "L_x": 0.1, "L_z": 0.1, "L_p": 0.0, "R_x": -0.15, "R_z": -0.46, "R_y": 0.42, "R_p": 62.0, "l_h": -40.0, "l_a": 72.0, "l_e": 22.0, "l_t": 0.0, "r_h": 24.0, "r_a": 24.0, "r_e": 54.0, "r_t": 5.0, "hp": 16.0}],
		[0.045, {"py": -0.105, "sp": 4.0, "pw": -21.0, "sw": -13.0, "R_z": -0.4, "R_y": 0.4, "R_p": 66.0, "l_h": -30.0, "l_a": 80.0, "r_h": 20.0}],
		[0.09, {"py": -0.112, "pp": 6.0, "sp": 8.0, "pw": -5.0, "sw": -5.0, "R_x": -0.13, "R_z": -0.09, "R_y": 0.17, "R_p": 54.0, "l_h": -2.0, "l_a": 80.0, "r_h": 4.0}],
		[0.13, {"py": -0.1, "pp": 1.0, "sp": 12.0, "pw": 12.0, "sw": 4.0, "R_x": -0.1, "R_z": 0.3, "R_y": 0.05, "R_p": 42.0, "l_h": 20.0, "l_a": 70.0, "l_e": 30.0, "r_h": -16.0, "r_a": 34.0}],
		[0.17, {"py": -0.075, "pz": 0.02, "pp": -4.0, "sp": 14.0, "pw": 21.0, "sw": 9.0, "R_x": -0.07, "R_z": 0.52, "R_y": 0.24, "R_p": 28.0, "L_p": 8.0, "l_h": 36.0, "l_a": 58.0, "r_h": -32.0}],
		[0.22, {"py": -0.045, "pz": 0.045, "pp": -9.0, "sp": 16.0, "pw": 30.0, "sw": 12.0, "R_x": -0.04, "R_z": 0.66, "R_y": 0.5, "R_p": 12.0, "L_p": 18.0, "l_h": 48.0, "l_a": 46.0, "l_e": 44.0, "r_h": -44.0, "r_a": 42.0, "r_e": 44.0, "hp": 10.0}],
		[0.29, {"py": -0.025, "pz": 0.075, "pp": -12.0, "sp": 16.0, "pw": 37.0, "sw": 11.0, "R_x": 0.01, "R_z": 0.72, "R_y": 0.72, "R_p": 0.0, "L_p": 28.0, "l_h": 56.0, "l_a": 36.0, "l_e": 56.0, "l_t": 18.0, "r_h": -50.0, "r_a": 44.0, "hp": 5.0}],
		[0.37, {"py": -0.035, "pz": 0.1, "pp": -7.0, "sp": 14.0, "pw": 38.0, "sw": 5.0, "R_x": 0.03, "R_z": 0.7, "R_y": 0.58, "R_p": 4.0, "L_p": 30.0, "l_h": 50.0, "r_h": -42.0}],
		[0.46, {"py": -0.075, "pz": 0.115, "pp": 2.0, "sp": 12.0, "pw": 28.0, "sw": 1.0, "R_x": -0.04, "R_z": 0.58, "R_y": 0.26, "R_p": -6.0, "L_p": 34.0, "l_h": 30.0, "l_a": 32.0, "l_t": 8.0, "r_h": -22.0, "r_a": 36.0, "hp": 2.0}],
		[0.54, {"py": -0.13, "pz": 0.11, "pp": 9.0, "sp": 11.0, "pw": 16.0, "sw": -3.0, "R_x": -0.09, "R_z": 0.42, "R_y": 0.0, "R_p": -4.0, "L_z": -0.02, "L_p": 38.0, "l_h": 6.0, "l_a": 30.0, "l_e": 50.0, "r_h": 4.0, "r_a": 28.0, "hp": 0.0}],
		[0.66, {"py": -0.11, "pz": 0.08, "pp": 9.0, "sp": 10.0, "pw": 6.0, "sw": 0.0, "R_x": -0.13, "R_z": 0.26, "R_p": 0.0, "L_z": 0.06, "L_y": 0.06, "L_p": 24.0, "l_h": -2.0, "l_a": 24.0, "r_h": 16.0, "r_a": 22.0}],
		[0.8, {"py": -0.075, "pz": 0.05, "pp": 7.0, "pw": 1.0, "R_z": 0.1, "L_z": 0.02, "L_y": 0.0, "L_p": 0.0, "l_h": 8.0, "l_a": 18.0, "l_e": 45.0, "l_t": 0.0, "r_h": 10.0, "r_a": 18.0, "r_e": 45.0, "r_t": 0.0}],
	])

static func _k_tembak_b() -> Array:
	# ragam kedua: badan di atas bola, ayunan rendah menyilang, lalu diteruskan melangkah
	return _kunci([
		[0.0, {"py": -0.1, "pp": 10.0, "sp": 6.0, "pw": -24.0, "sw": -12.0, "L_x": 0.1, "L_z": 0.1, "L_p": 0.0, "R_x": -0.16, "R_z": -0.42, "R_y": 0.34, "R_p": 58.0, "l_h": -34.0, "l_a": 62.0, "l_e": 30.0, "l_t": 0.0, "r_h": 26.0, "r_a": 22.0, "r_e": 58.0, "r_t": 5.0, "hp": 18.0}],
		[0.045, {"py": -0.115, "pw": -18.0, "sw": -11.0, "R_z": -0.35, "R_y": 0.33, "R_p": 62.0, "l_h": -24.0, "l_a": 68.0}],
		[0.09, {"py": -0.125, "pp": 10.0, "sp": 10.0, "pw": -4.0, "sw": -4.0, "R_x": -0.13, "R_z": -0.07, "R_y": 0.15, "R_p": 52.0, "l_h": 0.0, "r_h": 6.0}],
		[0.13, {"py": -0.115, "pp": 8.0, "sp": 14.0, "pw": 12.0, "sw": 5.0, "R_x": -0.1, "R_z": 0.3, "R_y": 0.05, "R_p": 44.0, "l_h": 22.0, "l_a": 60.0, "r_h": -14.0, "r_a": 32.0}],
		[0.18, {"py": -0.1, "pz": 0.04, "pp": 6.0, "sp": 16.0, "pw": 24.0, "sw": 10.0, "R_x": -0.04, "R_z": 0.52, "R_y": 0.16, "R_p": 34.0, "L_p": 12.0, "l_h": 38.0, "l_a": 46.0, "r_h": -30.0}],
		[0.24, {"py": -0.085, "pz": 0.08, "pw": 32.0, "sw": 11.0, "R_x": 0.05, "R_z": 0.62, "R_y": 0.3, "R_p": 22.0, "L_p": 24.0, "l_h": 50.0, "l_a": 34.0, "l_e": 50.0, "l_t": 16.0, "r_h": -40.0, "r_a": 40.0, "r_e": 46.0, "hp": 12.0}],
		[0.33, {"py": -0.1, "pz": 0.12, "pp": 8.0, "sp": 13.0, "pw": 32.0, "sw": 5.0, "R_x": 0.06, "R_z": 0.62, "R_y": 0.22, "R_p": 6.0, "L_p": 34.0, "l_h": 42.0, "r_h": -30.0, "hp": 7.0}],
		[0.43, {"py": -0.14, "pz": 0.13, "pp": 11.0, "sp": 11.0, "pw": 22.0, "sw": 0.0, "R_x": -0.04, "R_z": 0.5, "R_y": 0.0, "R_p": -4.0, "L_z": 0.04, "L_y": 0.03, "L_p": 44.0, "l_h": 18.0, "l_a": 28.0, "l_t": 6.0, "r_h": -8.0, "r_a": 30.0}],
		[0.56, {"py": -0.12, "pz": 0.1, "pp": 10.0, "pw": 8.0, "R_x": -0.11, "R_z": 0.3, "R_p": 0.0, "L_z": 0.16, "L_y": 0.1, "L_p": 26.0, "l_h": -6.0, "l_a": 24.0, "r_h": 18.0, "r_a": 22.0, "hp": 2.0}],
		[0.76, {"py": -0.075, "pz": 0.05, "pp": 7.0, "sp": 10.0, "pw": 1.0, "R_x": -0.13, "R_z": 0.1, "L_z": 0.04, "L_y": 0.0, "L_p": 0.0, "l_h": 8.0, "l_a": 18.0, "l_e": 45.0, "l_t": 0.0, "r_h": 10.0, "r_a": 18.0, "r_e": 45.0, "r_t": 0.0, "hp": 0.0}],
	])

static func _k_oper() -> Array:
	# operan kaki bagian dalam: telapak diputar keluar, ayunan pendek. Kena bola di 0,1 detik
	return _kunci([
		[0.0, {"py": -0.09, "pp": 8.0, "sp": 7.0, "pw": -16.0, "sw": -6.0, "L_x": 0.11, "L_z": 0.08, "R_x": -0.16, "R_z": -0.26, "R_y": 0.15, "R_p": 18.0, "R_w": 48.0, "l_h": -20.0, "l_a": 44.0, "l_e": 34.0, "r_h": 16.0, "r_a": 26.0, "r_e": 48.0, "hp": 15.0}],
		[0.05, {"py": -0.1, "pp": 9.0, "sp": 9.0, "pw": -9.0, "R_x": -0.14, "R_z": -0.06, "R_y": 0.09, "R_p": 6.0, "R_w": 64.0, "l_h": -8.0, "l_a": 48.0}],
		[0.1, {"pw": 2.0, "sw": 2.0, "R_x": -0.09, "R_z": 0.24, "R_y": 0.045, "R_p": -6.0, "R_w": 74.0, "l_h": 10.0, "l_a": 44.0, "r_h": -6.0}],
		[0.15, {"py": -0.095, "pz": 0.02, "pw": 11.0, "sw": 6.0, "R_x": -0.05, "R_z": 0.4, "R_y": 0.1, "R_w": 70.0, "L_p": 6.0, "l_h": 22.0, "l_a": 38.0, "r_h": -18.0, "r_a": 30.0, "hp": 11.0}],
		[0.21, {"py": -0.08, "pz": 0.035, "pw": 18.0, "sw": 6.0, "R_x": -0.02, "R_z": 0.5, "R_y": 0.2, "R_w": 62.0, "L_p": 13.0, "l_h": 30.0, "l_a": 32.0, "l_e": 46.0, "r_h": -26.0, "hp": 4.0}],
		[0.29, {"py": -0.085, "pz": 0.05, "pw": 15.0, "sw": 2.0, "R_x": -0.05, "R_z": 0.46, "R_y": 0.15, "R_p": -2.0, "R_w": 44.0, "L_p": 18.0, "l_h": 22.0, "r_h": -18.0, "hp": 1.0}],
		[0.38, {"py": -0.105, "pz": 0.05, "pp": 10.0, "pw": 7.0, "sw": 0.0, "R_x": -0.11, "R_z": 0.3, "R_y": 0.01, "R_p": -5.0, "R_w": 22.0, "L_p": 20.0, "l_h": 5.0, "l_a": 24.0, "r_h": 0.0, "r_a": 22.0, "hp": 0.0}],
		[0.47, {"py": -0.085, "pz": 0.03, "pp": 8.0, "pw": 2.0, "R_z": 0.18, "R_y": 0.0, "R_p": 0.0, "R_w": 12.0, "L_z": 0.05, "L_y": 0.035, "L_p": 12.0, "l_h": 0.0, "l_a": 18.0, "r_h": 10.0}],
		[0.56, {"py": -0.07, "pz": 0.0, "pw": 0.0, "R_x": -0.13, "R_z": 0.08, "R_w": 10.0, "L_z": 0.0, "L_y": 0.0, "L_p": 0.0, "l_h": 8.0, "l_a": 16.0, "l_e": 38.0, "r_h": 8.0, "r_a": 18.0, "r_e": 42.0}],
	])

static func _k_oper_b() -> Array:
	# ragam kedua: lebih rendah, didorong pendek, lalu badan menyusul operannya
	return _kunci([
		[0.0, {"py": -0.13, "pp": 11.0, "sp": 9.0, "pw": -10.0, "sw": -4.0, "L_x": 0.12, "L_z": 0.08, "R_x": -0.15, "R_z": -0.16, "R_y": 0.1, "R_p": 8.0, "R_w": 56.0, "l_h": -12.0, "l_a": 38.0, "l_e": 44.0, "r_h": 14.0, "r_a": 26.0, "r_e": 50.0, "hp": 15.0}],
		[0.05, {"py": -0.135, "pw": -5.0, "R_x": -0.13, "R_z": 0.0, "R_y": 0.07, "R_p": 0.0, "R_w": 68.0, "l_h": -4.0}],
		[0.1, {"py": -0.13, "pw": 2.0, "sw": 1.0, "R_x": -0.09, "R_z": 0.24, "R_y": 0.045, "R_p": -6.0, "R_w": 74.0, "l_h": 8.0, "l_a": 40.0, "r_h": -4.0}],
		[0.15, {"py": -0.125, "pz": 0.025, "pw": 8.0, "sw": 3.0, "R_x": -0.07, "R_z": 0.36, "R_y": 0.07, "R_w": 70.0, "L_p": 8.0, "l_h": 16.0, "l_a": 32.0, "r_h": -12.0, "hp": 10.0}],
		[0.21, {"py": -0.12, "pz": 0.05, "pw": 11.0, "R_z": 0.42, "R_y": 0.07, "R_w": 56.0, "L_p": 18.0, "l_h": 20.0, "r_h": -14.0, "hp": 4.0}],
		[0.3, {"py": -0.115, "pz": 0.08, "pw": 8.0, "sw": 0.0, "R_x": -0.11, "R_z": 0.38, "R_y": 0.0, "R_p": -3.0, "R_w": 28.0, "L_z": 0.04, "L_y": 0.02, "L_p": 30.0, "l_h": 4.0, "l_a": 26.0, "r_h": 4.0, "r_a": 22.0, "hp": 1.0}],
		[0.4, {"py": -0.1, "pz": 0.07, "pw": 2.0, "R_z": 0.26, "R_p": 0.0, "R_w": 14.0, "L_z": 0.16, "L_y": 0.07, "L_p": 12.0, "l_h": -6.0, "l_a": 22.0, "r_h": 16.0, "hp": 0.0}],
		[0.54, {"py": -0.07, "pz": 0.0, "pp": 8.0, "pw": 0.0, "R_x": -0.13, "R_z": 0.06, "R_w": 10.0, "L_z": 0.04, "L_y": 0.0, "L_p": 0.0, "l_h": 8.0, "l_a": 16.0, "l_e": 38.0, "r_h": 8.0, "r_a": 18.0, "r_e": 42.0}],
	])

static func _k_lambung() -> Array:
	# kena bola di 0,12 detik: badan rebah ke belakang, kaki menyusup di bawah bola dan mengangkatnya
	return _kunci([
		[0.0, {"py": -0.1, "pp": 3.0, "sp": 1.0, "pw": -22.0, "sw": -10.0, "L_x": 0.13, "L_z": 0.05, "R_x": -0.15, "R_z": -0.38, "R_y": 0.3, "R_p": 46.0, "l_h": -34.0, "l_a": 70.0, "l_e": 22.0, "r_h": 18.0, "r_a": 28.0, "r_e": 48.0, "hp": 15.0}],
		[0.045, {"py": -0.115, "pp": 1.0, "sp": 3.0, "pw": -15.0, "sw": -9.0, "R_z": -0.27, "R_y": 0.23, "R_p": 46.0, "l_h": -24.0, "l_a": 77.0}],
		[0.085, {"py": -0.11, "pp": -3.0, "sp": 4.0, "pw": -4.0, "sw": -4.0, "R_z": 0.02, "R_y": 0.07, "R_p": 34.0, "l_h": -5.0, "r_h": 4.0}],
		[0.12, {"py": -0.095, "pp": -8.0, "sp": 6.0, "pw": 4.0, "sw": 2.0, "R_x": -0.13, "R_z": 0.3, "R_y": 0.03, "R_p": 24.0, "l_h": 14.0, "l_a": 72.0, "r_h": -10.0}],
		[0.17, {"py": -0.075, "pp": -13.0, "sp": 10.0, "pw": 12.0, "sw": 7.0, "R_x": -0.1, "R_z": 0.5, "R_y": 0.24, "R_p": 15.0, "L_p": 8.0, "l_h": 30.0, "l_a": 62.0, "r_h": -26.0, "r_a": 38.0, "hp": 4.0}],
		[0.24, {"py": -0.05, "pp": -18.0, "sp": 13.0, "pw": 19.0, "sw": 9.0, "R_x": -0.07, "R_z": 0.62, "R_y": 0.5, "R_p": 8.0, "L_p": 16.0, "l_h": 44.0, "l_a": 50.0, "l_e": 36.0, "r_h": -38.0, "r_a": 42.0, "hp": -6.0}],
		[0.32, {"py": -0.055, "pz": 0.04, "pp": -12.0, "sp": 13.0, "pw": 17.0, "sw": 4.0, "R_z": 0.58, "R_y": 0.4, "R_p": 2.0, "L_p": 20.0, "l_h": 38.0, "r_h": -30.0, "hp": -8.0}],
		[0.42, {"py": -0.1, "pz": 0.06, "pp": 2.0, "sp": 9.0, "pw": 9.0, "sw": 0.0, "R_x": -0.11, "R_z": 0.38, "R_y": 0.04, "R_p": -5.0, "L_p": 20.0, "l_h": 14.0, "l_a": 34.0, "r_h": -6.0, "r_a": 28.0, "hp": -6.0}],
		[0.54, {"py": -0.09, "pz": 0.03, "pp": 6.0, "sp": 8.0, "pw": 3.0, "R_x": -0.13, "R_z": 0.2, "R_y": 0.0, "R_p": 0.0, "L_z": 0.06, "L_y": 0.04, "L_p": 12.0, "l_h": 4.0, "l_a": 22.0, "r_h": 10.0, "r_a": 20.0, "hp": -3.0}],
		[0.66, {"py": -0.07, "pz": 0.0, "pw": 0.0, "R_z": 0.08, "L_z": 0.0, "L_y": 0.0, "L_p": 0.0, "l_h": 8.0, "l_a": 16.0, "l_e": 38.0, "r_a": 16.0, "r_e": 42.0, "hp": 0.0}],
	])

static func _k_rebut() -> Array:
	# colek bola: langkah panjang, badan rendah, kaki kanan menusuk ke depan, lalu menarik diri dan siap lagi
	return _kunci([
		[0.0, {"py": -0.16, "pp": 14.0, "sp": 12.0, "L_z": 0.06, "L_x": 0.15, "R_z": -0.1, "R_x": -0.17, "R_y": 0.08, "l_h": 24.0, "l_a": 44.0, "r_h": 10.0, "r_a": 44.0, "l_e": 48.0, "r_e": 48.0, "hp": 14.0}],
		[0.055, {"py": -0.22, "pz": 0.07, "pp": 13.0, "sp": 15.0, "pw": 5.0, "L_z": -0.02, "L_p": 12.0, "R_x": -0.14, "R_z": 0.24, "R_y": 0.1, "R_p": 2.0, "l_h": 34.0, "l_a": 50.0, "r_h": -10.0, "l_e": 40.0}],
		[0.12, {"py": -0.29, "pz": 0.16, "pp": 9.0, "sp": 20.0, "pw": 18.0, "sw": 4.0, "L_z": -0.12, "L_p": 34.0, "R_x": -0.08, "R_z": 0.66, "R_y": 0.05, "R_p": -14.0, "R_w": 22.0, "l_h": 46.0, "l_a": 58.0, "r_h": -38.0, "r_a": 52.0, "l_e": 30.0, "r_e": 34.0}],
		[0.22, {"py": -0.31, "pz": 0.2, "pw": 26.0, "sw": 7.0, "R_x": 0.0, "R_z": 0.7, "R_y": 0.0, "R_p": 0.0, "l_h": 52.0, "r_h": -42.0}],
		[0.31, {"py": -0.265, "pz": 0.19, "pp": 13.0, "sp": 18.0, "pw": 18.0, "sw": 2.0, "R_x": -0.05, "R_z": 0.57, "R_p": -3.0, "R_w": 15.0, "L_z": -0.1, "L_p": 38.0, "l_h": 34.0, "l_a": 48.0, "r_h": -18.0, "r_a": 46.0}],
		[0.42, {"py": -0.18, "pz": 0.14, "pp": 14.0, "sp": 13.0, "pw": 7.0, "sw": 0.0, "R_x": -0.12, "R_z": 0.36, "R_p": 0.0, "R_w": 10.0, "L_z": 0.02, "L_y": 0.06, "L_p": 26.0, "l_h": 10.0, "l_a": 36.0, "l_e": 44.0, "r_h": 10.0, "r_a": 34.0, "r_e": 44.0, "hp": 6.0}],
		[0.53, {"py": -0.115, "pz": 0.07, "pp": 10.0, "sp": 10.0, "pw": 1.0, "R_z": 0.18, "L_z": 0.1, "L_y": 0.015, "L_p": 4.0, "l_h": 6.0, "l_a": 28.0, "r_h": 14.0, "r_a": 26.0, "hp": 3.0}],
		[0.64, {"py": -0.09, "pz": 0.03, "pp": 8.0, "pw": 0.0, "R_x": -0.13, "R_z": 0.06, "L_x": 0.13, "L_z": 0.02, "L_y": 0.0, "L_p": 0.0, "l_h": 8.0, "l_a": 20.0, "r_h": 8.0, "r_a": 20.0}],
	])

## Tukar kiri dan kanan, supaya satu gerakan cukup ditulis sekali.
static func _cermin(keys: Array) -> Array:
	var out := []
	for k in keys:
		var p := {}
		for n in k[1]:
			var v: float = k[1][n]
			var m: String = n
			if n.begins_with("L_") or n.begins_with("R_"):
				m = ("R_" if n.begins_with("L_") else "L_") + n.substr(2)
				if n.ends_with("_x"):
					v = -v
			elif n.begins_with("l_") or n.begins_with("r_"):
				m = ("r_" if n.begins_with("l_") else "l_") + n.substr(2)
			elif n in ["px", "pw", "pr", "sw", "sr", "hw", "hr"]:
				v = -v
			p[m] = v
		out.append([k[0], p])
	return out

static func _k_gocek_geser(ke_kiri: bool) -> Array:
	# bola digeser telapak dalam kaki kanan ke kaki kiri, badan ikut pindah lalu mendorong maju
	var a := [
		[0.0, {"py": -0.15, "pp": 13.0, "sp": 10.0, "px": -0.05, "pr": -7.0, "sr": 8.0, "L_x": 0.17, "L_z": -0.04, "R_x": -0.22, "R_z": 0.1, "R_y": 0.05, "R_w": 30.0, "l_h": 12.0, "l_a": 52.0, "l_e": 46.0, "r_h": 6.0, "r_a": 60.0, "r_e": 40.0, "hp": 12.0}],
		[0.1, {"py": -0.19, "px": 0.02, "pw": 10.0, "pr": 4.0, "R_x": -0.04, "R_z": 0.3, "R_y": 0.06, "R_w": 58.0, "R_p": -4.0, "L_p": 14.0, "l_a": 62.0, "r_h": 26.0}],
		[0.2, {"py": -0.17, "px": 0.08, "pw": 14.0, "pr": 9.0, "sr": -5.0, "L_x": 0.34, "L_z": 0.16, "L_y": 0.07, "L_p": 0.0, "R_x": 0.04, "R_z": 0.16, "R_y": 0.02, "R_w": 34.0, "r_h": 38.0, "r_a": 46.0, "l_h": -16.0}],
		[0.3, {"py": -0.15, "px": 0.06, "pw": 4.0, "pr": 4.0, "L_x": 0.24, "L_z": 0.2, "L_y": 0.0, "R_x": -0.08, "R_z": -0.18, "R_y": 0.05, "R_p": 34.0, "R_w": 12.0, "r_h": 24.0, "r_a": 32.0, "l_h": -10.0, "l_a": 34.0}],
		[0.44, {"py": -0.09, "px": 0.0, "pp": 9.0, "sp": 8.0, "pw": 0.0, "pr": 0.0, "sr": 0.0, "L_x": 0.13, "L_z": 0.0, "R_x": -0.13, "R_z": 0.1, "R_y": 0.02, "R_p": 0.0, "R_w": 10.0, "l_h": 8.0, "l_a": 20.0, "r_h": 4.0, "r_a": 20.0, "l_e": 32.0, "r_e": 32.0, "hp": 4.0}],
	]
	return _kunci(a if ke_kiri else _cermin(a))

static func _k_gocek_gunting(ke_kiri: bool) -> Array:
	# kaki kanan melingkari bola dari dalam ke luar, badan ikut miring ke kanan, lalu meledak ke kiri
	var a := [
		[0.0, {"py": -0.12, "pp": 11.0, "sp": 9.0, "L_x": 0.15, "L_z": 0.02, "R_x": -0.12, "R_z": 0.06, "R_y": 0.1, "R_p": 12.0, "l_h": 20.0, "l_a": 44.0, "r_h": 6.0, "r_a": 50.0, "l_e": 44.0, "r_e": 44.0, "hp": 12.0}],
		[0.11, {"py": -0.13, "px": 0.03, "pw": 14.0, "R_x": 0.06, "R_z": 0.46, "R_y": 0.27, "R_p": 0.0, "l_h": 34.0, "r_h": -14.0}],
		[0.22, {"py": -0.19, "px": -0.06, "pw": -10.0, "pr": -11.0, "sr": -8.0, "hr": 6.0, "R_x": -0.36, "R_z": 0.4, "R_y": 0.16, "R_w": 26.0, "l_h": 10.0, "l_a": 66.0, "r_h": 14.0, "r_a": 62.0}],
		[0.31, {"py": -0.22, "px": -0.1, "pw": -14.0, "pr": -12.0, "R_x": -0.4, "R_z": 0.2, "R_y": 0.0, "R_w": 30.0, "L_p": 22.0, "l_a": 58.0}],
		[0.42, {"py": -0.16, "px": 0.06, "pw": 8.0, "pr": 6.0, "sr": 4.0, "hr": 0.0, "L_x": 0.24, "L_z": 0.24, "L_y": 0.05, "L_p": 0.0, "R_x": -0.26, "R_z": -0.1, "R_p": 28.0, "r_h": 34.0, "r_a": 36.0, "l_h": -18.0, "l_a": 36.0}],
		[0.54, {"py": -0.09, "px": 0.0, "pp": 9.0, "sp": 8.0, "pw": 0.0, "pr": 0.0, "sr": 0.0, "L_x": 0.13, "L_z": 0.04, "L_y": 0.0, "R_x": -0.13, "R_z": 0.08, "R_p": 0.0, "R_w": 10.0, "l_h": 8.0, "l_a": 20.0, "r_h": 6.0, "r_a": 20.0, "l_e": 30.0, "r_e": 30.0, "hp": 4.0}],
	]
	return _kunci(a if ke_kiri else _cermin(a))

static func _k_gocek_tarik() -> Array:
	# telapak kanan menginjak bola di depan, menariknya ke belakang, badan berputar menyusul
	return _kunci([
		[0.0, {"py": -0.11, "pp": 8.0, "sp": 8.0, "L_x": 0.14, "L_z": -0.04, "R_x": -0.13, "R_z": 0.2, "R_y": 0.14, "l_h": 16.0, "l_a": 40.0, "r_h": 0.0, "r_a": 44.0, "l_e": 40.0, "r_e": 40.0, "hp": 14.0}],
		[0.1, {"py": -0.15, "pp": 3.0, "R_z": 0.46, "R_y": 0.2, "R_p": -8.0, "l_h": 30.0, "l_a": 56.0, "r_h": -20.0, "r_a": 58.0}],
		[0.24, {"py": -0.18, "pp": 12.0, "pw": -16.0, "R_z": 0.04, "R_y": 0.2, "R_p": 4.0, "L_p": 16.0, "l_h": 10.0, "l_a": 64.0, "r_h": 10.0}],
		[0.36, {"py": -0.17, "pp": 14.0, "pw": -8.0, "R_z": -0.12, "R_y": 0.04, "R_p": 20.0, "L_z": 0.1, "L_y": 0.05, "L_p": 6.0, "l_h": -8.0, "l_a": 48.0, "r_h": 24.0, "r_a": 44.0}],
		[0.52, {"py": -0.09, "pp": 9.0, "sp": 8.0, "pw": 0.0, "R_z": 0.08, "R_y": 0.0, "R_p": 0.0, "L_z": 0.0, "L_y": 0.0, "L_p": 0.0, "l_h": 8.0, "l_a": 20.0, "r_h": 6.0, "r_a": 20.0, "l_e": 30.0, "r_e": 30.0, "hp": 4.0}],
	])

## Elastico: bola dicolek punggung kaki ke luar lalu disambar balik ke dalam oleh kaki yang sama.
static func _k_elastico(ke_kiri: bool) -> Array:
	var a := [
		[0.0, {"py": -0.13, "pp": 11.0, "sp": 9.0, "px": 0.02, "L_x": 0.14, "L_z": -0.02, "R_x": -0.12, "R_z": 0.24, "R_y": 0.07, "R_w": 0.0, "l_h": 14.0, "l_a": 56.0, "l_e": 42.0, "r_h": 4.0, "r_a": 60.0, "r_e": 36.0, "hp": 14.0}],
		[0.13, {"py": -0.2, "px": -0.06, "pw": -14.0, "pr": -9.0, "sr": -7.0, "hr": 5.0, "R_x": -0.38, "R_z": 0.34, "R_y": 0.1, "R_w": -14.0, "R_p": 14.0, "l_a": 72.0, "l_h": 26.0, "r_a": 66.0}],
		[0.24, {"py": -0.22, "px": 0.0, "pw": 12.0, "pr": 3.0, "sr": 4.0, "R_x": -0.12, "R_z": 0.36, "R_y": 0.09, "R_w": 58.0, "R_p": -4.0, "L_p": 18.0, "r_h": 30.0}],
		[0.34, {"py": -0.17, "px": 0.09, "pw": 18.0, "pr": 10.0, "hr": 0.0, "L_x": 0.36, "L_z": 0.2, "L_y": 0.07, "L_p": 0.0, "R_x": 0.06, "R_z": 0.2, "R_y": 0.05, "R_w": 34.0, "r_h": 40.0, "l_h": -20.0, "l_a": 46.0}],
		[0.5, {"py": -0.09, "px": 0.0, "pp": 9.0, "sp": 8.0, "pw": 0.0, "pr": 0.0, "sr": 0.0, "L_x": 0.13, "L_z": 0.0, "L_y": 0.0, "R_x": -0.13, "R_z": 0.1, "R_y": 0.02, "R_p": 0.0, "R_w": 10.0, "l_h": 8.0, "l_a": 20.0, "r_h": 4.0, "r_a": 20.0, "l_e": 32.0, "r_e": 32.0, "hp": 4.0}],
	]
	return _kunci(a if ke_kiri else _cermin(a))

## Roulette: injak bola, tarik, badan berputar penuh, kaki satunya menarik bola lagi. Putaran badan dikerjakan player.gd.
static func _k_putar(ke_kiri: bool) -> Array:
	var a := [
		[0.0, {"py": -0.12, "pp": 8.0, "sp": 8.0, "L_x": 0.13, "L_z": -0.04, "R_x": -0.08, "R_z": 0.28, "R_y": 0.17, "l_h": 24.0, "l_a": 58.0, "r_h": -10.0, "r_a": 62.0, "l_e": 36.0, "r_e": 36.0, "hp": 16.0}],
		[0.13, {"py": -0.16, "pp": 5.0, "R_z": 0.16, "R_y": 0.18, "L_p": 24.0, "sw": 16.0, "l_h": -24.0, "l_a": 76.0, "r_h": 40.0, "r_a": 60.0}],
		[0.26, {"py": -0.17, "pr": 6.0, "R_x": -0.14, "R_z": -0.06, "R_y": 0.0, "R_p": 18.0, "L_x": 0.1, "L_z": -0.1, "L_y": 0.18, "L_p": 0.0, "hw": 26.0, "l_h": -34.0, "r_h": 46.0}],
		[0.4, {"py": -0.16, "pr": -4.0, "L_x": 0.08, "L_z": 0.02, "L_y": 0.18, "R_p": 28.0, "hw": 34.0, "l_a": 70.0}],
		[0.54, {"py": -0.13, "pr": 0.0, "sw": 6.0, "L_x": 0.12, "L_z": 0.2, "L_y": 0.03, "R_z": -0.16, "R_y": 0.07, "R_p": 32.0, "hw": 8.0, "l_h": -8.0, "l_a": 46.0, "r_h": 24.0, "r_a": 42.0}],
		[0.68, {"py": -0.09, "pp": 9.0, "sw": 0.0, "L_x": 0.13, "L_z": 0.0, "L_y": 0.0, "R_x": -0.13, "R_z": 0.08, "R_y": 0.0, "R_p": 0.0, "hw": 0.0, "l_h": 8.0, "l_a": 20.0, "r_h": 6.0, "r_a": 20.0, "l_e": 30.0, "r_e": 30.0, "hp": 2.0}],
	]
	return _kunci(a if ke_kiri else _cermin(a))

## Pelangi: bola digulung ke tumit lalu dicungkil melewati kepala sendiri.
static func _k_pelangi() -> Array:
	return _kunci([
		[0.0, {"py": -0.11, "pp": 10.0, "sp": 8.0, "L_x": 0.12, "L_z": 0.1, "R_x": -0.06, "R_z": 0.3, "R_y": 0.16, "l_h": 10.0, "l_a": 44.0, "r_h": 6.0, "r_a": 46.0, "l_e": 40.0, "r_e": 40.0, "hp": 14.0}],
		[0.14, {"py": -0.16, "pp": 15.0, "sp": 12.0, "R_z": 0.0, "R_y": 0.1, "R_x": -0.05, "R_p": 24.0, "L_x": 0.07, "L_z": 0.12, "l_a": 62.0, "r_a": 62.0}],
		[0.27, {"py": -0.12, "pp": 22.0, "sp": 14.0, "R_x": -0.1, "R_z": -0.1, "R_y": 0.12, "R_p": 30.0, "L_x": 0.07, "L_z": -0.06, "L_y": 0.12, "L_p": 26.0, "l_h": -26.0, "r_h": -26.0, "l_a": 70.0, "r_a": 70.0}],
		[0.4, {"py": -0.07, "pp": 26.0, "sp": 6.0, "R_z": 0.12, "R_y": 0.0, "R_p": 0.0, "L_x": 0.09, "L_z": -0.42, "L_y": 0.5, "L_p": 74.0, "l_h": 30.0, "r_h": -40.0, "l_a": 66.0, "hp": -16.0}],
		[0.56, {"py": -0.09, "pp": 14.0, "R_z": -0.08, "R_p": 24.0, "L_z": 0.1, "L_y": 0.2, "L_p": 10.0, "l_h": -10.0, "l_a": 40.0, "r_h": 26.0, "r_a": 36.0, "hp": -22.0}],
		[0.7, {"py": -0.09, "pp": 10.0, "sp": 8.0, "R_x": -0.13, "R_z": -0.1, "R_p": 20.0, "L_x": 0.13, "L_z": 0.22, "L_y": 0.0, "L_p": 0.0, "l_h": -14.0, "l_a": 24.0, "r_h": 18.0, "r_a": 24.0, "hp": -16.0}],
	])

const KENA_KANAN := {"py": -0.06, "px": 0.05, "pp": 0.0, "sp": 12.0, "pw": 6.0, "sr": 0.0, "pr": 0.0, "L_x": 0.11, "L_y": 0.0, "L_z": -0.02, "L_p": 0.0, "L_w": 14.0, "R_x": -0.09, "R_y": 0.3, "R_z": 0.32, "R_p": -4.0, "R_w": 4.0,
	"l_h": 30.0, "l_a": 58.0, "l_e": 42.0, "r_h": -14.0, "r_a": 50.0, "r_e": 46.0, "l_t": 0.0, "r_t": 0.0, "hp": 14.0}

## Mengangkat bola: diinjak, ditarik, lalu dicungkil ujung kaki sampai setinggi kaki untuk sentuhan pertama.
static func _k_angkat() -> Array:
	return _kunci([
		[0.0, {"py": -0.09, "px": 0.03, "pp": 8.0, "sp": 10.0, "R_x": -0.09, "R_z": 0.3, "R_y": 0.17, "l_h": 14.0, "l_a": 40.0, "r_h": 0.0, "r_a": 40.0, "l_e": 42.0, "r_e": 42.0, "hp": 18.0}],
		[0.15, {"py": -0.13, "R_z": 0.06, "R_y": 0.17, "R_p": 8.0, "l_a": 52.0, "r_a": 50.0}],
		[0.24, {"R_z": 0.04, "R_y": 0.0, "R_p": -6.0}],
		[0.36, {"py": -0.07, "pp": 2.0, "R_z": 0.3, "R_y": 0.2, "R_p": -14.0, "l_h": 28.0, "r_h": -14.0}],
		[0.54, {"py": -0.1, "R_z": 0.06, "R_y": 0.02, "R_p": 0.0}],
		[0.7, {"py": -0.09, "px": 0.05, "R_z": 0.12, "R_y": 0.12}],
		[0.85, KENA_KANAN],
	])

## Juggling berulang: kaki kanan (0), kaki kiri (0,6), paha kanan (1,2), kepala (1,95), kembali ke kaki kanan (2,7).
static func _k_juggling() -> Array:
	var kiri: Dictionary = _cermin([[0.0, KENA_KANAN]])[0][1]
	var turun := {"R_x": -0.13, "R_y": 0.0, "R_z": 0.0, "R_p": 0.0, "R_w": 10.0, "L_x": 0.13, "L_y": 0.0, "L_z": 0.0, "L_p": 0.0, "L_w": 10.0}
	return _kunci([
		[0.0, KENA_KANAN],
		[0.1, {"R_y": 0.24, "R_z": 0.3}],
		[0.26, turun.merged({"py": -0.1, "px": 0.0, "pw": 0.0, "l_h": 8.0, "r_h": 6.0})],
		[0.44, {"py": -0.09, "px": -0.05, "L_y": 0.12, "L_z": 0.12}],
		[0.6, kiri],
		[0.7, {"L_y": 0.24, "L_z": 0.3}],
		[0.86, turun.merged({"py": -0.1, "px": 0.0, "pw": 0.0, "l_h": 6.0, "r_h": 8.0})],
		[1.04, {"py": -0.08, "px": 0.05, "R_y": 0.24, "R_z": 0.14, "R_p": 16.0}],
		[1.2, {"py": -0.05, "pp": -7.0, "sp": 12.0, "R_x": -0.1, "R_y": 0.44, "R_z": 0.36, "R_p": 24.0, "l_h": 34.0, "l_a": 62.0, "r_h": -22.0, "r_a": 54.0, "hp": 12.0}],
		[1.34, {"R_y": 0.34, "R_z": 0.3}],
		[1.52, turun.merged({"py": -0.1, "px": 0.0, "pp": 4.0, "l_h": 10.0, "r_h": 10.0, "l_a": 50.0, "r_a": 50.0, "hp": -8.0})],
		[1.74, {"py": -0.2, "pp": 6.0, "sp": 8.0, "R_x": -0.15, "L_x": 0.15, "l_h": -14.0, "r_h": -14.0, "l_a": 46.0, "r_a": 46.0, "hp": -24.0}],
		[1.95, {"py": 0.0, "pp": 2.0, "sp": 0.0, "L_p": 24.0, "R_p": 24.0, "l_h": 24.0, "r_h": 24.0, "l_a": 60.0, "r_a": 60.0, "hp": -14.0}],
		[2.16, {"py": -0.12, "pp": 4.0, "sp": 8.0, "L_p": 0.0, "R_p": 0.0, "l_h": 8.0, "r_h": 8.0, "hp": 0.0}],
		[2.5, {"py": -0.09, "px": 0.05, "L_x": 0.11, "R_y": 0.1, "R_z": 0.1, "hp": 12.0}],
		[2.7, KENA_KANAN],
	])

## Tendangan salto: membelakangi gawang, melompat mundur, kaki kanan menyabit bola di atas kepala (kena bola di 0,66 detik, sesudah pegas peralihan).
static func _k_salto() -> Array:
	return _kunci([
		[0.0, {"pp": 6.0, "sp": 8.0, "L_h": 14.0, "L_k": 28.0, "R_h": 14.0, "R_k": 28.0, "l_h": 10.0, "l_a": 44.0, "r_h": 10.0, "r_a": 44.0, "hp": -10.0}],
		[0.22, {"pp": 16.0, "sp": 12.0, "L_h": 58.0, "L_k": 88.0, "L_f": -26.0, "R_h": 50.0, "R_k": 84.0, "R_f": -26.0, "l_h": -40.0, "r_h": -40.0, "l_a": 36.0, "r_a": 36.0, "hp": -34.0}],
		[0.38, {"pp": -26.0, "sp": -8.0, "L_h": 92.0, "L_k": 82.0, "L_f": 10.0, "R_h": -6.0, "R_k": 14.0, "R_f": 44.0, "l_h": 70.0, "r_h": 40.0, "l_a": 60.0, "r_a": 60.0, "air": 0.06, "hp": -10.0}],
		[0.5, {"pp": -78.0, "sp": 4.0, "L_h": 112.0, "L_k": 34.0, "R_h": 38.0, "R_k": 88.0, "R_f": 40.0, "l_h": -10.0, "r_h": -20.0, "l_a": 78.0, "r_a": 78.0, "l_e": 18.0, "r_e": 18.0, "air": 0.62}],
		[0.625, {"pp": -104.0, "sp": 12.0, "L_h": 42.0, "L_k": 44.0, "R_h": 112.0, "R_k": 6.0, "R_f": 30.0, "l_h": -44.0, "r_h": -50.0, "l_a": 70.0, "r_a": 70.0, "air": 0.78, "hp": -4.0}],
		[0.76, {"pp": -106.0, "sp": 22.0, "L_h": 34.0, "L_k": 60.0, "R_h": 128.0, "R_k": 22.0, "air": 0.5, "hp": 0.0}],
		[0.98, {"pp": -92.0, "sp": 26.0, "L_h": 48.0, "L_k": 70.0, "L_f": 10.0, "R_h": 74.0, "R_k": 40.0, "l_h": -30.0, "r_h": -30.0, "l_a": 58.0, "r_a": 58.0, "l_e": 30.0, "r_e": 30.0, "air": 0.0, "hp": 2.0}],
		[1.2, {"pp": -84.0, "sp": 30.0, "L_h": 56.0, "L_k": 96.0, "R_h": 50.0, "R_k": 60.0, "l_h": -36.0, "r_h": -36.0}],
		[1.45, {"pp": -34.0, "sp": 38.0, "pr": 10.0, "L_h": 88.0, "L_a": 12.0, "L_k": 124.0, "L_f": 0.0, "R_h": 80.0, "R_k": 98.0, "R_f": 0.0, "l_h": -30.0, "l_a": 34.0, "l_e": 14.0, "r_h": 30.0, "r_a": 34.0, "hp": 0.0}],
		[1.66, {"pp": 20.0, "sp": 22.0, "pr": 0.0, "L_h": 70.0, "L_a": 8.0, "L_k": 90.0, "L_f": -16.0, "R_h": 34.0, "R_k": 66.0, "l_h": 24.0, "l_a": 26.0, "l_e": 40.0, "r_h": 0.0, "r_a": 26.0, "r_e": 40.0}],
		[1.9, {"pp": 6.0, "sp": 8.0, "L_h": 16.0, "L_a": 5.0, "L_k": 26.0, "L_f": -16.0, "R_h": 12.0, "R_k": 24.0, "R_f": -18.0, "l_h": 8.0, "l_a": 16.0, "r_h": 8.0, "r_a": 16.0}],
	])

## Salto ke belakang untuk merayakan gol, mendarat lalu merentangkan tangan.
static func _k_salto_gol() -> Array:
	var dua := func(h: float, k: float, f: float) -> Dictionary: return {"L_h": h, "R_h": h, "L_k": k, "R_k": k, "L_f": f, "R_f": f}
	var tangan := func(h: float, a: float, e: float) -> Dictionary: return {"l_h": h, "r_h": h, "l_a": a, "r_a": a, "l_e": e, "r_e": e}
	return _kunci([
		[0.0, {"pp": 5.0, "sp": 6.0}.merged(dua.call(14.0, 26.0, -8.0)).merged(tangan.call(50.0, 20.0, 20.0))],
		[0.24, {"pp": 24.0, "sp": 16.0, "hp": -10.0}.merged(dua.call(74.0, 102.0, -30.0)).merged(tangan.call(-52.0, 16.0, 10.0))],
		[0.4, {"pp": -14.0, "sp": -10.0, "air": 0.04, "hp": -12.0}.merged(dua.call(-4.0, 6.0, 46.0)).merged(tangan.call(168.0, 12.0, 8.0))],
		[0.54, {"pp": -96.0, "sp": 14.0, "air": 0.72, "hp": 0.0}.merged(dua.call(82.0, 104.0, 30.0)).merged(tangan.call(96.0, 14.0, 40.0))],
		[0.68, {"pp": -204.0, "sp": 30.0, "air": 0.9, "hp": 14.0}.merged(dua.call(112.0, 128.0, 30.0)).merged(tangan.call(72.0, 14.0, 66.0))],
		[0.82, {"pp": -300.0, "sp": 14.0, "air": 0.5, "hp": 0.0}.merged(dua.call(66.0, 70.0, 10.0)).merged(tangan.call(60.0, 44.0, 40.0))],
		[0.94, {"pp": -346.0, "sp": 12.0, "air": 0.0}.merged(dua.call(38.0, 46.0, -8.0)).merged(tangan.call(40.0, 62.0, 24.0))],
		[1.06, {"pp": -336.0, "sp": 18.0}.merged(dua.call(72.0, 98.0, -32.0)).merged(tangan.call(20.0, 58.0, 20.0))],
		[1.36, {"pp": -364.0, "sp": -6.0, "hp": -10.0, "L_a": 10.0, "R_a": 10.0}.merged(dua.call(4.0, 8.0, 0.0)).merged(tangan.call(26.0, 118.0, 12.0))],
		[1.9, {"pp": -365.0, "sp": -8.0}],
	])

static func _k_sapu() -> Array:
	# tekel sapu: jatuh ke pinggul kiri, kaki kanan lurus ke depan, tangan kiri menahan, lalu bangkit
	return _kunci([
		[0.0, {"pp": 12.0, "sp": 10.0, "L_h": 40.0, "L_k": 70.0, "R_h": 10.0, "R_k": 40.0, "l_h": -20.0, "l_a": 40.0, "l_e": 30.0, "r_h": 40.0, "r_a": 30.0, "r_e": 50.0, "hp": 8.0, "L_f": -20.0, "R_f": -14.0}],
		[0.08, {"pp": -14.0, "pr": 8.0, "sp": 17.0, "sr": -2.0, "L_h": 40.0, "L_a": 16.0, "L_k": 94.0, "L_t": 28.0, "L_f": 0.0, "R_h": 36.0, "R_k": 34.0, "R_f": 4.0, "l_h": -36.0, "l_a": 42.0, "l_e": 22.0, "r_h": 50.0, "r_a": 48.0, "r_e": 34.0}],
		[0.16, {"pp": -46.0, "pr": 16.0, "sp": 26.0, "sr": -6.0, "L_h": 30.0, "L_a": 30.0, "L_k": 112.0, "L_t": 60.0, "L_f": 40.0, "R_h": 40.0, "R_k": 14.0, "R_f": 10.0, "l_h": -46.0, "l_a": 40.0, "l_e": 16.0, "r_h": 56.0, "r_a": 66.0, "r_e": 20.0, "hp": 12.0}],
		[0.28, {"pp": -60.0, "pr": 22.0, "sp": 34.0, "L_h": 28.0, "L_a": 34.0, "L_k": 122.0, "L_t": 86.0, "R_h": 27.0, "R_k": 5.0, "R_f": 4.0, "l_h": -50.0, "r_h": 62.0, "r_a": 74.0}],
		[0.44, {"pp": -61.0, "pr": 21.0, "sp": 36.0, "L_k": 120.0, "R_h": 28.0, "R_k": 7.0, "l_h": -47.0, "r_h": 54.0, "r_a": 70.0}],
		[0.6, {"pp": -54.0, "pr": 18.0, "sp": 38.0, "L_h": 36.0, "L_a": 32.0, "L_t": 74.0, "R_h": 32.0, "R_k": 14.0, "l_h": -42.0, "r_h": 42.0, "r_a": 58.0, "r_e": 26.0}],
		[0.71, {"pp": -32.0, "pr": 15.0, "sp": 38.0, "L_h": 62.0, "L_a": 22.0, "L_k": 126.0, "L_t": 40.0, "L_f": 0.0, "R_h": 54.0, "R_k": 52.0, "R_f": 2.0, "l_h": -28.0, "l_a": 34.0, "r_h": 42.0, "r_a": 42.0, "hp": 5.0}],
		[0.82, {"pp": -8.0, "pr": 10.0, "sp": 34.0, "L_h": 88.0, "L_a": 14.0, "L_k": 128.0, "L_t": 10.0, "L_f": -28.0, "R_h": 74.0, "R_k": 92.0, "R_f": 0.0, "l_h": -14.0, "l_a": 30.0, "l_e": 14.0, "r_h": 40.0, "r_a": 30.0, "r_e": 40.0, "hp": 0.0}],
		[0.92, {"pp": 9.0, "pr": 4.0, "sp": 29.0, "sr": -2.0, "L_h": 82.0, "L_a": 10.0, "L_k": 108.0, "L_t": 3.0, "L_f": -30.0, "R_h": 54.0, "R_k": 82.0, "l_h": 6.0, "l_a": 28.0, "l_e": 26.0, "r_h": 20.0, "r_a": 28.0}],
		[1.02, {"pp": 20.0, "pr": 0.0, "sr": 0.0, "sp": 22.0, "L_h": 66.0, "L_a": 8.0, "L_k": 84.0, "L_t": 0.0, "L_f": -32.0, "R_h": 30.0, "R_k": 62.0, "l_h": 24.0, "l_a": 26.0, "l_e": 40.0, "r_h": 0.0, "r_a": 26.0}],
		[1.11, {"pp": 13.0, "sp": 14.0, "L_h": 38.0, "L_a": 6.0, "L_k": 52.0, "L_f": -26.0, "R_h": 20.0, "R_k": 40.0, "l_h": 16.0, "l_a": 21.0, "r_h": 4.0, "r_a": 21.0, "R_f": -16.0}],
		[1.2, {"pp": 6.0, "sp": 8.0, "L_h": 16.0, "L_a": 5.0, "L_k": 26.0, "L_f": -16.0, "R_h": 12.0, "R_k": 24.0, "l_h": 8.0, "l_a": 16.0, "r_h": 8.0, "r_a": 16.0, "R_f": -18.0}],
	])

static func _k_sandung() -> Array:
	# tersandung: badan terlempar ke depan, dua langkah menyelamatkan diri, lalu tegak lagi
	return _kunci([
		[0.0, {"py": -0.1, "pp": 16.0, "sp": 14.0, "L_z": 0.2, "R_z": -0.2, "R_y": 0.12, "R_p": 40.0, "l_h": 40.0, "l_a": 50.0, "r_h": 40.0, "r_a": 50.0, "l_e": 40.0, "r_e": 40.0}],
		[0.07, {"py": -0.17, "pz": 0.05, "pp": 26.0, "sp": 21.0, "pw": -5.0, "sr": 5.0, "L_z": 0.02, "L_p": 18.0, "R_z": 0.1, "R_y": 0.1, "R_p": 26.0, "l_h": 62.0, "l_a": 56.0, "r_h": 4.0, "r_a": 66.0, "hp": -4.0}],
		[0.14, {"py": -0.24, "pz": 0.1, "pp": 34.0, "sp": 26.0, "pw": -12.0, "sr": 10.0, "L_z": -0.2, "L_p": 40.0, "R_z": 0.36, "R_y": 0.0, "R_p": 0.0, "l_h": 78.0, "l_a": 62.0, "r_h": -30.0, "r_a": 80.0, "hp": -8.0}],
		[0.24, {"py": -0.225, "pz": 0.1, "pp": 32.0, "sp": 23.0, "pw": -2.0, "sr": 2.0, "L_z": 0.08, "L_y": 0.1, "L_p": 24.0, "R_z": 0.16, "R_p": 8.0, "l_h": 36.0, "l_a": 68.0, "r_h": 14.0, "r_a": 74.0}],
		[0.34, {"py": -0.2, "pp": 26.0, "sp": 18.0, "pw": 10.0, "sr": -8.0, "L_z": 0.28, "L_y": 0.0, "L_p": 0.0, "R_z": -0.1, "R_p": 36.0, "l_h": -10.0, "l_a": 66.0, "r_h": 54.0, "r_a": 60.0}],
		[0.46, {"py": -0.135, "pz": 0.05, "pp": 17.0, "sp": 13.0, "pw": 5.0, "sr": -3.0, "L_z": 0.15, "R_z": 0.1, "R_y": 0.06, "R_p": 14.0, "l_h": 2.0, "l_a": 42.0, "r_h": 30.0, "r_a": 38.0, "hp": -3.0}],
		[0.62, {"py": -0.08, "pz": 0.02, "pp": 9.0, "sp": 9.0, "pw": 0.0, "sr": 0.0, "L_z": 0.04, "R_z": 0.0, "R_y": 0.0, "R_p": 0.0, "l_h": 8.0, "l_a": 18.0, "r_h": 8.0, "r_a": 18.0, "hp": 0.0}],
	])

static func _k_kontrol() -> Array:
	# menahan bola dengan kaki bagian dalam: kaki dijulurkan, lalu ditarik mundur bersama bola supaya jatuhnya empuk
	return _kunci([
		[0.0, {"py": -0.1, "pp": 7.0, "sp": 10.0, "pw": -5.0, "R_x": -0.1, "R_z": 0.24, "R_y": 0.09, "R_p": -10.0, "R_w": 58.0, "l_h": 14.0, "l_a": 42.0, "l_e": 36.0, "r_h": -4.0, "r_a": 38.0, "r_e": 40.0, "hp": 17.0}],
		[0.06, {"py": -0.125, "pw": -10.0, "sw": -3.0, "R_z": 0.14, "R_y": 0.075, "R_w": 62.0, "l_a": 48.0, "r_h": 4.0}],
		[0.13, {"py": -0.14, "pp": 9.0, "sp": 12.0, "pw": -12.0, "sw": -4.0, "R_x": -0.11, "R_z": 0.04, "R_y": 0.055, "R_w": 56.0, "L_z": 0.03, "l_h": 20.0, "r_a": 43.0}],
		[0.22, {"py": -0.115, "pp": 9.0, "pw": -6.0, "sw": -1.0, "R_x": -0.12, "R_z": 0.03, "R_y": 0.02, "R_p": -2.0, "R_w": 32.0, "l_h": 16.0, "l_a": 34.0, "r_a": 34.0, "hp": 11.0}],
		[0.33, {"py": -0.085, "pp": 7.0, "sp": 10.0, "pw": -1.0, "sw": 0.0, "R_z": 0.06, "R_y": 0.0, "R_p": 0.0, "R_w": 14.0, "l_h": 10.0, "l_a": 24.0, "r_h": 6.0, "r_a": 24.0, "hp": 5.0}],
		[0.46, {"py": -0.07, "pw": 0.0, "R_x": -0.13, "R_z": 0.02, "R_w": 10.0, "L_z": 0.0, "l_h": 8.0, "l_a": 18.0, "r_h": 8.0, "r_a": 18.0, "hp": 2.0}],
	])

static func _k_kontrol_sol() -> Array:
	# menahan bola dengan sol, khas futsal: ujung kaki naik, bola dijepit ke lantai, lalu digulir mendekat
	return _kunci([
		[0.0, {"py": -0.09, "pp": 3.0, "sp": 9.0, "R_x": -0.08, "R_z": 0.36, "R_y": 0.19, "R_p": -24.0, "R_w": 4.0, "l_h": 22.0, "l_a": 44.0, "l_e": 38.0, "r_h": -8.0, "r_a": 46.0, "r_e": 38.0, "hp": 18.0}],
		[0.06, {"py": -0.12, "R_z": 0.31, "R_y": 0.165, "R_p": -14.0, "l_a": 50.0}],
		[0.14, {"py": -0.14, "pp": 6.0, "sp": 11.0, "pw": -4.0, "R_z": 0.24, "R_y": 0.16, "R_p": -4.0, "l_h": 26.0, "r_a": 50.0}],
		[0.24, {"py": -0.13, "pw": -7.0, "R_z": 0.13, "R_y": 0.165, "R_p": 5.0, "L_p": 6.0, "l_h": 18.0, "r_h": 0.0, "hp": 14.0}],
		[0.35, {"py": -0.1, "pp": 8.0, "pw": -3.0, "R_x": -0.12, "R_z": 0.05, "R_y": 0.06, "R_p": 8.0, "R_w": 8.0, "L_p": 2.0, "l_h": 12.0, "l_a": 28.0, "r_h": 6.0, "r_a": 28.0, "hp": 7.0}],
		[0.5, {"py": -0.07, "pp": 7.0, "sp": 10.0, "pw": 0.0, "R_x": -0.13, "R_z": 0.02, "R_y": 0.0, "R_p": 0.0, "R_w": 10.0, "L_p": 0.0, "l_h": 8.0, "l_a": 18.0, "r_h": 8.0, "r_a": 18.0, "hp": 2.0}],
	])

static func _k_kontrol_paha() -> Array:
	# bola setinggi lutut sampai pinggang: diredam paha yang turun mengikuti bola
	return _kunci([
		[0.0, {"py": -0.06, "pp": -5.0, "sp": 11.0, "R_x": -0.1, "R_z": 0.32, "R_y": 0.42, "R_p": 24.0, "l_h": 30.0, "l_a": 58.0, "l_e": 34.0, "r_h": -18.0, "r_a": 54.0, "r_e": 36.0, "hp": 18.0}],
		[0.07, {"py": -0.09, "pp": -2.0, "sp": 13.0, "R_z": 0.29, "R_y": 0.35, "L_p": 4.0, "l_a": 62.0}],
		[0.16, {"py": -0.125, "pp": 4.0, "sp": 14.0, "R_z": 0.22, "R_y": 0.2, "R_p": 16.0, "l_h": 20.0, "r_h": -6.0}],
		[0.27, {"py": -0.135, "pp": 8.0, "sp": 12.0, "R_x": -0.12, "R_z": 0.12, "R_y": 0.02, "R_p": 0.0, "L_p": 0.0, "l_h": 12.0, "l_a": 40.0, "r_h": 6.0, "r_a": 38.0, "hp": 12.0}],
		[0.38, {"py": -0.1, "pp": 8.0, "sp": 10.0, "R_z": 0.06, "R_y": 0.0, "l_a": 26.0, "r_a": 26.0, "hp": 6.0}],
		[0.52, {"py": -0.07, "pp": 7.0, "R_x": -0.13, "R_z": 0.02, "l_h": 8.0, "l_a": 18.0, "r_h": 8.0, "r_a": 18.0, "hp": 2.0}],
	])

static func _k_kontrol_dada() -> Array:
	# bola setinggi dada: badan melenting, dada mundur meredam, bola jatuh ke kaki
	return _kunci([
		[0.0, {"py": -0.1, "pp": -5.0, "sp": -7.0, "L_x": 0.15, "L_z": 0.12, "R_x": -0.15, "R_z": -0.12, "R_p": 14.0, "l_h": -8.0, "l_a": 62.0, "l_e": 52.0, "r_h": -8.0, "r_a": 62.0, "r_e": 52.0, "hp": 8.0}],
		[0.07, {"py": -0.14, "pz": -0.02, "pp": -9.0, "sp": -12.0, "R_p": 10.0, "l_h": -16.0, "r_h": -16.0, "hp": 16.0}],
		[0.15, {"py": -0.15, "pz": -0.04, "pp": -5.0, "sp": -2.0, "l_a": 56.0, "r_a": 56.0, "hp": 24.0}],
		[0.27, {"py": -0.12, "pz": -0.02, "pp": 4.0, "sp": 9.0, "R_z": 0.02, "R_y": 0.06, "R_p": 8.0, "l_h": 6.0, "l_a": 44.0, "l_e": 42.0, "r_h": 0.0, "r_a": 44.0, "r_e": 42.0, "hp": 22.0}],
		[0.4, {"py": -0.1, "pz": 0.0, "pp": 8.0, "sp": 12.0, "L_z": 0.04, "R_z": 0.14, "R_y": 0.02, "R_p": 0.0, "l_h": 12.0, "l_a": 32.0, "r_h": 4.0, "r_a": 32.0, "hp": 12.0}],
		[0.6, {"py": -0.07, "pp": 7.0, "sp": 10.0, "L_x": 0.13, "L_z": 0.0, "R_x": -0.13, "R_z": 0.02, "R_y": 0.0, "l_h": 8.0, "l_a": 18.0, "l_e": 38.0, "r_h": 8.0, "r_a": 18.0, "r_e": 38.0, "hp": 2.0}],
	])

## Kiper terbang ke kiri (arah = 1) atau kanan (-1). Panggul bergeser lewat kecepatan badan. Tangan terulur penuh di detik 0,30:
## saat itulah bola tiba (player.gd menyetel lajunya), lalu tangan mengejar bola lewat raih.gd.
const TERBANG := {
	# kemiringan badan saat menolak, terulur, mendarat; tinggi dari lantai saat terulur dan sesudahnya; lutut atas terangkat; lengan bawah menjauhi badan
	"bawah": [50.0, 82.0, 90.0, 0.03, 0.01, 34.0, -6.0],
	"": [44.0, 76.0, 88.0, 0.46, 0.34, 52.0, 8.0],
	"atas": [20.0, 40.0, 56.0, 0.42, 0.40, 58.0, 12.0],
	"dekat": [16.0, 34.0, 52.0, 0.02, 0.02, 30.0, 12.0],
}

static func _k_terbang(arah: float, jenis := "") -> Array:
	var A := "L" if arah > 0.0 else "R"      # sisi arah terbang
	var B := "R" if arah > 0.0 else "L"
	var a := A.to_lower()
	var b := B.to_lower()
	var J: Array = TERBANG[jenis]
	var tolak: float = J[0]
	var ulur: float = J[1]
	var lutut: float = J[5]
	var tinggi := float(J[3]) > 0.1
	return _kunci([
		# menekuk dan memindah berat ke kaki tolak, tangan turun mengambil ayunan
		[0.0, {"pp": 20.0, "sp": 15.0, "pr": arah * 8.0, A + "_h": 58.0, A + "_k": 86.0, A + "_a": 18.0, B + "_h": 46.0, B + "_k": 76.0, B + "_a": 18.0, "l_h": 40.0, "r_h": 40.0, "l_a": 34.0, "r_a": 34.0, "l_e": 62.0, "r_e": 62.0, "l_t": 0.0, "r_t": 0.0}],
		[0.05, {"pp": 24.0, "sp": 19.0, "pr": arah * 17.0, "sr": arah * -5.0, A + "_h": 68.0, A + "_k": 100.0, A + "_a": 26.0, B + "_h": 50.0, B + "_k": 74.0, B + "_a": 28.0, a + "_h": 34.0, a + "_a": 46.0, a + "_e": 48.0, b + "_h": 26.0, b + "_a": 24.0, b + "_e": 54.0}],
		# kaki tolak lurus, lutut seberang mengayun naik, tangan melesat ke arah bola
		[0.12, {"pp": 10.0, "sp": 7.0, "pr": arah * tolak, "sr": arah * 6.0, A + "_h": 30.0, A + "_k": 38.0, A + "_a": 26.0, A + "_f": 18.0, B + "_h": 40.0, B + "_k": 66.0, B + "_a": 20.0, a + "_h": 106.0, a + "_a": 42.0, a + "_e": 30.0, b + "_h": 98.0, b + "_a": 18.0, b + "_e": 44.0, "air": 0.04 if tinggi else 0.0}],
		[0.19, {"pp": 5.0, "sp": 2.0, "pr": arah * lerpf(tolak, ulur, 0.62), "sr": arah * 11.0, A + "_h": 10.0, A + "_k": 16.0, A + "_a": 8.0, A + "_f": 34.0, B + "_h": lutut * 1.15, B + "_k": lutut * 1.75, B + "_a": 14.0, B + "_f": 20.0, a + "_h": 146.0, a + "_a": lerpf(24.0, J[6], 0.5), a + "_e": 16.0, b + "_h": 142.0, b + "_a": 9.0, b + "_e": 20.0, "hr": arah * -12.0, "air": float(J[3]) * 0.72}],
		# terulur penuh
		[0.27, {"pp": 3.0, "sp": -1.0, "pr": arah * ulur, "sr": arah * 13.0, A + "_h": 3.0, A + "_k": 17.0, A + "_a": 2.0, A + "_f": 34.0, B + "_h": lutut, B + "_k": lutut * 1.35, B + "_a": 12.0, B + "_f": 30.0, a + "_h": 165.0, a + "_a": J[6], a + "_e": 9.0, b + "_h": 165.0, b + "_a": 4.0, b + "_e": 9.0, "hr": arah * -18.0, "air": J[3]}],
		# melayang: kaki menyusul lurus ke belakang, punggung sedikit melenting
		[0.37, {"pr": arah * lerpf(ulur, float(J[2]), 0.6), "sp": -5.0, "sr": arah * 9.0, "air": J[4], A + "_h": 2.0, A + "_k": 30.0, B + "_h": lutut * 0.5, B + "_k": lutut * 1.05, B + "_a": 20.0}],
		[0.46, {"pr": arah * lerpf(float(J[2]), 90.0, 0.55), "sp": -4.0, "sr": arah * 1.0, "air": float(J[4]) * 0.3, A + "_h": 10.0, A + "_k": 42.0, A + "_f": 26.0, B + "_h": lutut * 0.35, B + "_k": lutut * 1.2, B + "_a": 26.0, a + "_h": 160.0, a + "_a": lerpf(-10.0, J[6], 0.4), a + "_e": 14.0, b + "_h": 150.0, b + "_a": 8.0, b + "_e": 16.0, "hr": arah * -24.0}],
		# mendarat: lengan, bahu, lalu pinggul; badan meredam dan kaki atas terayun
		[0.54, {"pr": arah * 92.0, "sp": 3.0, "sr": arah * 6.0, "air": 0.0, A + "_h": 26.0, A + "_k": 52.0, B + "_h": 30.0, B + "_k": 54.0, B + "_a": 30.0, a + "_h": 152.0, a + "_a": -12.0, a + "_e": 24.0, b + "_h": 138.0, b + "_a": 10.0, b + "_e": 30.0}],
		[0.62, {"pr": arah * 87.0, "pw": arah * 6.0, "sp": 9.0, "sr": arah * -1.0, "air": 0.012, A + "_h": 38.0, A + "_k": 64.0, B + "_h": 52.0, B + "_k": 80.0, B + "_a": 16.0, a + "_h": 146.0, a + "_e": 32.0, b + "_h": 122.0, b + "_e": 44.0, "hr": arah * -16.0}],
		# meluncur sebentar, lutut ditarik ke dada, tangan mendekap
		[0.73, {"pr": arah * 90.0, "pw": arah * 9.0, "sp": 14.0, "sr": arah * 2.0, "air": 0.0, A + "_h": 56.0, A + "_k": 88.0, B + "_h": 66.0, B + "_k": 92.0, B + "_a": 10.0, a + "_h": 122.0, a + "_a": -4.0, a + "_e": 44.0, b + "_h": 92.0, b + "_a": 8.0, b + "_e": 66.0}],
		# siku menopang, badan terangkat dari lantai
		[0.86, {"pr": arah * 73.0, "pw": arah * 6.0, "pp": 8.0, "sp": 22.0, "sr": arah * -8.0, A + "_h": 76.0, A + "_k": 112.0, A + "_f": 10.0, B + "_h": 80.0, B + "_k": 96.0, B + "_a": 18.0, B + "_f": 8.0, a + "_h": 78.0, a + "_a": 26.0, a + "_e": 42.0, b + "_h": 66.0, b + "_a": 20.0, b + "_e": 58.0, "hr": arah * -8.0}],
		# tangan mendorong lantai, kaki atas sudah menapak
		[0.99, {"pr": arah * 41.0, "pw": 0.0, "pp": 18.0, "sp": 27.0, "sr": arah * -4.0, A + "_h": 86.0, A + "_k": 126.0, A + "_a": 12.0, A + "_f": 4.0, B + "_h": 82.0, B + "_k": 90.0, B + "_a": 20.0, B + "_f": 0.0, a + "_h": 34.0, a + "_a": 52.0, a + "_e": 12.0, b + "_h": 52.0, b + "_a": 26.0, b + "_e": 60.0, "hr": 0.0}],
		[1.11, {"pr": arah * 17.0, "pp": 22.0, "sp": 25.0, "sr": 0.0, A + "_h": 78.0, A + "_k": 112.0, A + "_a": 12.0, A + "_f": 0.0, B + "_h": 70.0, B + "_k": 88.0, B + "_a": 20.0, a + "_h": 26.0, a + "_a": 42.0, a + "_e": 30.0, b + "_h": 42.0, b + "_a": 30.0, b + "_e": 58.0}],
		[1.25, {"pr": arah * 4.0, "pp": 18.0, "sp": 18.0, A + "_h": 50.0, A + "_k": 78.0, B + "_h": 44.0, B + "_k": 70.0, B + "_a": 17.0, a + "_h": 26.0, a + "_a": 34.0, a + "_e": 46.0, b + "_h": 32.0, b + "_e": 52.0}],
		[1.4, {"pr": 0.0, "pp": 13.0, "sp": 13.0, A + "_h": 32.0, A + "_k": 52.0, B + "_h": 30.0, B + "_k": 50.0, B + "_a": 14.0, a + "_h": 26.0, a + "_a": 32.0, a + "_e": 52.0, b + "_h": 26.0, b + "_a": 32.0, b + "_e": 52.0}],
	])

## Bola setinggi dada: dada mundur meredam, bola dipeluk, lalu mengangkat muka mencari teman.
static func _k_tangkap() -> Array:
	return _kunci([
		[0.0, {"py": -0.2, "pp": 10.0, "sp": 12.0, "L_x": 0.22, "R_x": -0.22, "L_p": 10.0, "R_p": 10.0, "l_h": 66.0, "r_h": 66.0, "l_a": 6.0, "r_a": 6.0, "l_e": 34.0, "r_e": 34.0, "l_t": 10.0, "r_t": 10.0}],
		[0.06, {"py": -0.23, "pz": -0.03, "sp": 18.0, "l_h": 62.0, "r_h": 62.0, "l_e": 54.0, "r_e": 54.0, "l_t": 24.0, "r_t": 24.0, "hp": 10.0}],
		[0.13, {"py": -0.27, "pz": -0.05, "pp": 14.0, "sp": 25.0, "R_z": -0.10, "R_y": 0.02, "l_h": 56.0, "r_h": 56.0, "l_e": 78.0, "r_e": 78.0, "l_t": 35.0, "r_t": 35.0, "hp": 14.0}],
		[0.24, {"py": -0.22, "pz": -0.06, "sp": 22.0, "R_z": -0.16, "R_y": 0.0, "R_p": 6.0, "l_h": 44.0, "r_h": 44.0, "l_e": 90.0, "r_e": 90.0, "l_t": 40.0, "r_t": 40.0, "hp": 6.0}],
		[0.38, {"py": -0.12, "pz": -0.03, "pp": 7.0, "sp": 12.0, "L_p": 0.0, "l_h": 32.0, "r_h": 32.0, "l_e": 96.0, "r_e": 96.0, "hp": -4.0, "hw": 10.0}],
		[0.55, {"py": -0.09, "pz": 0.0, "pp": 6.0, "sp": 10.0, "R_z": -0.05, "R_p": 0.0, "l_h": 30.0, "r_h": 30.0, "hp": -2.0, "hw": -8.0}],
	])

## Bola menyusur lantai: satu lutut turun menutup sela kaki, bola diciduk ke dada, lalu berdiri.
static func _k_tangkap_bawah() -> Array:
	return _kunci([
		[0.0, {"py": -0.24, "pp": 22.0, "sp": 20.0, "L_x": 0.2, "R_x": -0.2, "R_p": 14.0, "l_h": 46.0, "r_h": 46.0, "l_a": 10.0, "r_a": 10.0, "l_e": 16.0, "r_e": 16.0, "l_t": 0.0, "r_t": 0.0, "hp": 6.0}],
		[0.09, {"py": -0.42, "pz": -0.02, "pp": 30.0, "sp": 28.0, "L_z": 0.12, "R_x": -0.10, "R_z": -0.20, "R_p": 46.0, "R_w": 30.0, "l_h": 40.0, "r_h": 42.0, "l_e": 10.0, "r_e": 10.0, "hp": 14.0}],
		[0.17, {"py": -0.51, "pz": -0.03, "pp": 32.0, "sp": 34.0, "L_z": 0.17, "R_z": -0.27, "R_p": 58.0, "l_h": 38.0, "r_h": 40.0, "l_e": 18.0, "r_e": 18.0, "l_t": 16.0, "r_t": 16.0}],
		[0.29, {"py": -0.50, "pp": 26.0, "sp": 33.0, "l_h": 40.0, "r_h": 40.0, "l_e": 62.0, "r_e": 62.0, "l_t": 34.0, "r_t": 34.0, "hp": 10.0}],
		[0.42, {"py": -0.44, "pp": 18.0, "sp": 24.0, "l_h": 38.0, "r_h": 38.0, "l_e": 94.0, "r_e": 94.0, "l_t": 40.0, "r_t": 40.0, "hp": -2.0}],
		[0.6, {"py": -0.27, "pz": 0.03, "pp": 16.0, "sp": 18.0, "R_z": -0.20, "R_p": 34.0, "l_h": 32.0, "r_h": 32.0, "l_e": 98.0, "r_e": 98.0, "hp": -6.0}],
		[0.8, {"py": -0.1, "pz": 0.0, "pp": 6.0, "sp": 10.0, "L_z": 0.04, "R_x": -0.15, "R_z": -0.04, "R_p": 0.0, "R_w": 10.0, "l_h": 30.0, "r_h": 30.0, "hp": -2.0}],
	])

## Bola di atas kepala: melompat dari satu kaki, lutut melindungi, bola ditarik turun ke dada sambil mendarat.
static func _k_tangkap_atas() -> Array:
	return _kunci([
		[0.0, {"py": -0.2, "pp": 8.0, "sp": 8.0, "L_x": 0.15, "R_x": -0.15, "l_h": 60.0, "r_h": 60.0, "l_a": 12.0, "r_a": 12.0, "l_e": 60.0, "r_e": 60.0, "l_t": 0.0, "r_t": 0.0, "hp": -14.0}],
		[0.08, {"py": -0.06, "pp": 2.0, "sp": 0.0, "L_p": 24.0, "R_p": 20.0, "l_h": 118.0, "r_h": 118.0, "l_e": 40.0, "r_e": 40.0, "hp": -20.0}],
		[0.16, {"py": 0.05, "pp": -3.0, "sp": -5.0, "L_y": 0.07, "L_p": 40.0, "R_y": 0.24, "R_z": 0.12, "R_p": 24.0, "l_h": 158.0, "r_h": 158.0, "l_a": 8.0, "r_a": 8.0, "l_e": 16.0, "r_e": 16.0, "hp": -24.0}],
		[0.25, {"py": 0.08, "L_y": 0.10, "R_y": 0.27, "l_h": 150.0, "r_h": 150.0, "l_e": 34.0, "r_e": 34.0, "l_t": 12.0, "r_t": 12.0}],
		[0.36, {"py": 0.0, "pp": 2.0, "sp": 6.0, "L_y": 0.03, "L_p": 24.0, "R_y": 0.16, "R_z": 0.08, "R_p": 12.0, "l_h": 96.0, "r_h": 96.0, "l_e": 76.0, "r_e": 76.0, "l_t": 30.0, "r_t": 30.0, "hp": -6.0}],
		[0.46, {"py": -0.21, "pp": 12.0, "sp": 20.0, "L_y": 0.0, "L_p": 0.0, "R_y": 0.0, "R_z": 0.06, "R_p": 0.0, "l_h": 48.0, "r_h": 48.0, "l_e": 94.0, "r_e": 94.0, "l_t": 40.0, "r_t": 40.0, "hp": 6.0}],
		[0.58, {"py": -0.17, "sp": 17.0, "l_h": 36.0, "r_h": 36.0, "l_e": 98.0, "r_e": 98.0, "hp": 0.0}],
		[0.76, {"py": -0.09, "pp": 6.0, "sp": 10.0, "R_z": 0.0, "l_h": 30.0, "r_h": 30.0, "hp": -2.0}],
	])

## Ditembak dari dekat: satu lutut dijatuhkan, kaki lain direntangkan ke samping, dada dan tangan dibuka selebar mungkin.
static func _k_blok_kiper(arah: float) -> Array:
	var A := "L" if arah > 0.0 else "R"      # kaki yang direntangkan
	var B := "R" if arah > 0.0 else "L"
	var a := A.to_lower()
	var b := B.to_lower()
	return _kunci([
		[0.0, {"py": -0.2, "pp": 14.0, "sp": 12.0, A + "_x": arah * 0.24, B + "_x": arah * -0.2, "l_h": 34.0, "r_h": 34.0, "l_a": 48.0, "r_a": 48.0, "l_e": 44.0, "r_e": 44.0, "l_t": -10.0, "r_t": -10.0}],
		[0.08, {"py": -0.38, "px": arah * -0.03, "pp": 14.0, "sp": 8.0, "pr": arah * -5.0, A + "_x": arah * 0.5, A + "_y": 0.05, A + "_w": 34.0, B + "_x": arah * -0.12, B + "_z": -0.16, B + "_p": 40.0, B + "_w": 26.0, "l_a": 66.0, "r_a": 66.0, "l_h": 22.0, "r_h": 22.0, "l_e": 22.0, "r_e": 22.0}],
		[0.16, {"py": -0.445, "px": arah * -0.05, "pp": 12.0, "sp": 4.0, "pr": arah * -8.0, "sr": arah * 6.0, A + "_x": arah * 0.68, A + "_y": 0.0, A + "_w": 48.0, B + "_z": -0.27, B + "_p": 60.0, a + "_a": 58.0, b + "_a": 74.0, "l_h": 12.0, "r_h": 12.0, "l_e": 12.0, "r_e": 12.0, "hp": 8.0}],
		[0.3, {"py": -0.455, "sp": 7.0, "l_h": 16.0, "r_h": 16.0, "l_e": 18.0, "r_e": 18.0}],
		[0.44, {"py": -0.40, "px": arah * -0.02, "pp": 18.0, "sp": 16.0, "pr": arah * -4.0, "sr": 0.0, A + "_x": arah * 0.52, A + "_w": 30.0, B + "_z": -0.22, B + "_p": 46.0, "l_a": 44.0, "r_a": 44.0, "l_e": 36.0, "r_e": 36.0, "hp": 2.0}],
		[0.6, {"py": -0.27, "px": 0.0, "pp": 17.0, "sp": 16.0, "pr": 0.0, A + "_x": arah * 0.3, A + "_w": 14.0, B + "_x": arah * -0.18, B + "_z": -0.08, B + "_p": 16.0, B + "_w": 12.0, "l_a": 36.0, "r_a": 36.0, "l_e": 52.0, "r_e": 52.0}],
		[0.76, {"py": -0.17, "pp": 13.0, "sp": 13.0, A + "_x": arah * 0.22, B + "_x": arah * -0.22, B + "_z": 0.0, B + "_p": 0.0, "l_h": 26.0, "r_h": 26.0, "l_a": 34.0, "r_a": 34.0}],
	])

## Sesaat sebelum lawan menendang: loncatan kecil membuka kaki, mendarat rendah di ujung kaki, siap ke dua arah.
static func _k_loncat_siap() -> Array:
	return _kunci([
		[0.0, {"py": -0.14, "pp": 12.0, "sp": 11.0, "L_x": 0.19, "R_x": -0.19, "l_h": 28.0, "r_h": 28.0, "l_a": 34.0, "r_a": 34.0, "l_e": 58.0, "r_e": 58.0, "l_t": -10.0, "r_t": -10.0}],
		[0.07, {"py": -0.21, "pp": 15.0, "sp": 13.0, "l_h": 20.0, "r_h": 20.0}],
		[0.14, {"py": -0.09, "pp": 11.0, "L_x": 0.22, "R_x": -0.22, "L_y": 0.035, "R_y": 0.035, "L_p": 26.0, "R_p": 26.0, "l_h": 36.0, "r_h": 36.0, "l_a": 42.0, "r_a": 42.0}],
		[0.21, {"py": -0.14, "L_x": 0.29, "R_x": -0.29, "L_y": 0.02, "R_y": 0.02, "L_p": 18.0, "R_p": 18.0}],
		[0.28, {"py": -0.27, "pp": 18.0, "sp": 16.0, "L_x": 0.31, "R_x": -0.31, "L_y": 0.0, "R_y": 0.0, "L_p": 8.0, "R_p": 8.0, "l_h": 30.0, "r_h": 30.0, "l_a": 46.0, "r_a": 46.0, "l_e": 66.0, "r_e": 66.0}],
		[0.4, {"py": -0.23, "pp": 16.0, "sp": 14.0, "l_h": 34.0, "r_h": 34.0}],
		[0.55, {"py": -0.21, "L_x": 0.28, "R_x": -0.28, "L_p": 3.0, "R_p": 3.0}],
	])

## Bola jauh di seberang: menepuk sarung tangan dua kali dan menggoyang kaki.
static func _k_tepuk_sarung() -> Array:
	return _kunci([
		[0.0, {"py": -0.08, "L_x": 0.17, "R_x": -0.17, "l_h": 34.0, "r_h": 34.0, "l_a": 24.0, "r_a": 24.0, "l_e": 78.0, "r_e": 78.0, "l_t": 10.0, "r_t": 10.0}],
		[0.16, {"py": -0.06, "px": 0.02, "L_p": 0.0, "R_p": 12.0, "l_h": 46.0, "r_h": 46.0, "l_a": 14.0, "r_a": 14.0, "l_e": 82.0, "r_e": 82.0, "l_t": 42.0, "r_t": 42.0}],
		[0.24, {"l_a": 5.0, "r_a": 5.0, "l_t": 52.0, "r_t": 52.0, "hp": 4.0}],
		[0.4, {"px": -0.02, "L_p": 12.0, "R_p": 0.0, "l_a": 22.0, "r_a": 22.0, "l_t": 34.0, "r_t": 34.0}],
		[0.52, {"l_a": 4.0, "r_a": 4.0, "l_t": 52.0, "r_t": 52.0}],
		[0.7, {"px": 0.0, "L_p": 0.0, "l_h": 38.0, "r_h": 38.0, "l_a": 26.0, "r_a": 26.0, "l_t": 16.0, "r_t": 16.0, "hp": -2.0}],
		[1.0, {"py": -0.09, "l_h": 24.0, "r_h": 24.0, "l_a": 28.0, "r_a": 28.0, "l_e": 58.0, "r_e": 58.0, "l_t": 0.0, "r_t": 0.0, "hp": 0.0}],
	])

## Mengatur pertahanan: kedua telapak menekan turun ("tenang"), lalu satu tangan menyuruh maju.
static func _k_atur_kawan() -> Array:
	return _kunci([
		[0.0, {"py": -0.08, "L_x": 0.17, "R_x": -0.17, "l_h": 24.0, "r_h": 24.0, "l_a": 26.0, "r_a": 26.0, "l_e": 58.0, "r_e": 58.0}],
		[0.22, {"sp": 2.0, "l_h": 62.0, "r_h": 62.0, "l_a": 26.0, "r_a": 26.0, "l_e": 52.0, "r_e": 52.0, "l_t": 8.0, "r_t": 8.0, "hp": -6.0}],
		[0.4, {"py": -0.11, "sp": 7.0, "l_h": 44.0, "r_h": 44.0, "l_e": 48.0, "r_e": 48.0}],
		[0.58, {"py": -0.08, "sp": 3.0, "l_h": 60.0, "r_h": 60.0, "l_e": 54.0, "r_e": 54.0}],
		[0.76, {"py": -0.1, "sp": 7.0, "l_h": 42.0, "r_h": 44.0, "l_e": 48.0, "r_e": 60.0}],
		[0.98, {"py": -0.07, "pw": 8.0, "sw": 10.0, "l_h": 20.0, "l_e": 40.0, "r_h": 82.0, "r_a": 22.0, "r_e": 70.0, "hw": -6.0}],
		[1.14, {"pw": -4.0, "sw": -8.0, "r_h": 86.0, "r_a": 20.0, "r_e": 14.0, "R_z": 0.06}],
		[1.32, {"r_h": 82.0, "r_e": 20.0}],
		[1.7, {"py": -0.09, "pw": 0.0, "sw": 0.0, "R_z": 0.0, "l_h": 22.0, "l_e": 54.0, "r_h": 24.0, "r_a": 26.0, "r_e": 56.0, "hw": 0.0, "hp": 0.0}],
	])

static func _k_lempar() -> Array:
	# gelindingan tangan kanan: ayun ke belakang, langkah kiri, badan turun, bola dilepas rendah, tangan mengikuti
	return _kunci([
		[0.0, {"py": -0.12, "pp": 10.0, "sp": 12.0, "pw": -14.0, "sw": -10.0, "L_z": 0.12, "R_z": -0.06, "r_h": -34.0, "r_a": 14.0, "r_e": 14.0, "l_h": 40.0, "l_a": 26.0, "l_e": 44.0}],
		[0.08, {"py": -0.18, "pp": 16.0, "sp": 18.0, "pw": -18.0, "sw": -16.0, "L_y": 0.05, "L_z": 0.3, "R_z": -0.16, "R_p": 18.0, "r_h": -54.0, "r_e": 8.0, "l_h": 34.0, "l_a": 34.0}],
		[0.16, {"py": -0.33, "pz": 0.09, "pp": 28.0, "sp": 29.0, "pw": 0.0, "sw": 4.0, "L_y": 0.0, "L_z": 0.42, "R_z": -0.28, "R_p": 42.0, "r_h": 14.0, "l_h": 6.0, "l_a": 46.0, "hp": -8.0}],
		[0.22, {"py": -0.36, "pz": 0.11, "pp": 31.0, "sp": 31.0, "pw": 9.0, "sw": 14.0, "R_z": -0.32, "R_p": 50.0, "r_h": 52.0, "l_h": -8.0, "hp": -12.0}],
		[0.32, {"py": -0.31, "pp": 26.0, "sp": 26.0, "pw": 15.0, "sw": 15.0, "r_h": 98.0, "r_e": 18.0, "l_h": -16.0}],
		[0.46, {"py": -0.2, "pz": 0.08, "pp": 17.0, "sp": 17.0, "pw": 10.0, "sw": 8.0, "L_z": 0.34, "R_y": 0.06, "R_z": -0.1, "R_p": 24.0, "r_h": 74.0, "r_e": 40.0, "l_h": 0.0, "l_a": 32.0}],
		[0.62, {"py": -0.11, "pz": 0.04, "pp": 9.0, "sp": 11.0, "pw": 2.0, "sw": 0.0, "L_z": 0.14, "R_y": 0.0, "R_z": 0.1, "R_p": 0.0, "r_h": 28.0, "r_a": 18.0, "r_e": 38.0, "l_h": 8.0, "l_a": 18.0, "hp": -4.0}],
		[0.8, {"py": -0.08, "pz": 0.0, "pp": 7.0, "sp": 9.0, "pw": 0.0, "L_z": 0.03, "R_z": 0.02, "r_h": 10.0, "r_a": 16.0, "r_e": 30.0, "hp": 0.0}],
	])

## Lemparan jauh lewat atas bahu: badan menyamping, tangan kiri menunjuk sasaran, pinggul membuka lebih dulu, lalu lengan mencambuk.
static func _k_lempar_atas() -> Array:
	return _kunci([
		[0.0, {"py": -0.1, "pp": 4.0, "sp": 4.0, "pw": -24.0, "sw": -16.0, "hw": 26.0, "L_z": 0.1, "R_z": -0.1, "r_h": 20.0, "r_a": 74.0, "r_e": 84.0, "r_t": -40.0, "l_h": 54.0, "l_a": 20.0, "l_e": 30.0}],
		[0.09, {"py": -0.15, "pz": -0.03, "pp": -4.0, "sp": -4.0, "pw": -36.0, "sw": -24.0, "hw": 40.0, "L_y": 0.08, "L_z": 0.3, "R_z": -0.14, "R_w": 40.0, "r_h": 6.0, "r_a": 88.0, "r_e": 92.0, "r_t": -64.0, "l_h": 78.0, "l_a": 14.0, "l_e": 12.0}],
		[0.17, {"py": -0.2, "pz": 0.05, "pp": 2.0, "sp": -4.0, "pw": -8.0, "sw": -20.0, "hw": 20.0, "L_y": 0.0, "L_z": 0.44, "R_z": -0.26, "R_p": 24.0, "r_h": 40.0, "r_a": 82.0, "r_e": 96.0, "r_t": -60.0, "l_h": 60.0, "l_a": 28.0}],
		[0.24, {"py": -0.19, "pz": 0.11, "pp": 12.0, "sp": 10.0, "pw": 14.0, "sw": 10.0, "hw": -8.0, "R_z": -0.32, "R_p": 46.0, "r_h": 118.0, "r_a": 44.0, "r_e": 38.0, "r_t": -20.0, "l_h": 20.0, "l_a": 36.0, "l_e": 50.0}],
		[0.33, {"py": -0.2, "pz": 0.13, "pp": 20.0, "sp": 24.0, "pw": 24.0, "sw": 22.0, "hw": -24.0, "R_z": -0.26, "R_y": 0.05, "R_p": 50.0, "r_h": 74.0, "r_a": 6.0, "r_e": 16.0, "r_t": 10.0, "l_h": -14.0, "l_a": 34.0, "l_e": 60.0}],
		[0.46, {"py": -0.17, "pz": 0.1, "pp": 18.0, "sp": 22.0, "pw": 22.0, "sw": 14.0, "hw": -16.0, "L_z": 0.38, "R_z": 0.12, "R_y": 0.1, "R_p": 20.0, "r_h": 34.0, "r_a": -6.0, "r_e": 34.0, "l_h": -10.0}],
		[0.64, {"py": -0.1, "pz": 0.04, "pp": 9.0, "sp": 11.0, "pw": 6.0, "sw": 2.0, "hw": -4.0, "L_z": 0.12, "R_z": 0.2, "R_y": 0.0, "R_p": 0.0, "R_w": 14.0, "r_h": 18.0, "r_a": 12.0, "r_e": 34.0, "l_h": 6.0, "l_a": 18.0, "l_e": 34.0}],
		[0.84, {"py": -0.08, "pz": 0.0, "pp": 7.0, "sp": 9.0, "pw": 0.0, "sw": 0.0, "hw": 0.0, "L_z": 0.03, "R_z": 0.02, "R_w": 10.0, "r_h": 10.0, "r_a": 16.0, "r_e": 30.0, "l_h": 8.0}],
	])

static func _k_tinju() -> Array:
	# lompat dan meninju langit
	return _kunci([
		[0.0, {"py": -0.1, "pp": 10.0, "sp": 10.0, "l_h": 0.0, "r_h": 0.0, "l_e": 60.0, "r_e": 60.0}],
		[0.2, {"py": -0.34, "pp": 24.0, "sp": 20.0, "l_h": -40.0, "r_h": -46.0, "l_a": 24.0, "r_a": 24.0, "l_e": 40.0, "r_e": 60.0, "hp": -6.0}],
		[0.4, {"py": 0.36, "pp": -10.0, "sp": -6.0, "pw": 14.0, "L_y": 0.46, "L_z": 0.1, "L_p": 40.0, "R_y": 0.36, "R_z": -0.34, "R_p": 60.0, "l_h": 34.0, "l_a": 48.0, "l_e": 70.0, "r_h": 172.0, "r_a": 6.0, "r_e": 8.0, "hp": -16.0}],
		[0.56, {"py": 0.24, "L_y": 0.32, "R_y": 0.26, "r_e": 30.0}],
		[0.74, {"py": -0.28, "pp": 16.0, "sp": 14.0, "pw": 0.0, "L_y": 0.0, "L_z": 0.06, "L_p": 0.0, "R_y": 0.0, "R_z": -0.06, "R_p": 6.0, "r_h": 70.0, "r_a": 24.0, "r_e": 104.0, "l_h": 20.0, "hp": 0.0}],
		[0.95, {"py": -0.12, "pp": 4.0, "sp": 6.0, "r_h": 96.0, "r_e": 100.0, "l_h": 60.0, "l_e": 96.0}],
		[1.1, {"py": -0.18, "sp": 18.0, "r_h": 34.0, "r_e": 100.0, "l_h": 26.0, "l_e": 100.0}],
		[1.3, {"py": -0.08, "pp": -4.0, "sp": -2.0, "l_h": 120.0, "r_h": 120.0, "l_a": 40.0, "r_a": 40.0, "l_e": 26.0, "r_e": 26.0, "hp": -14.0}],
		[2.0, {"py": -0.09, "l_h": 128.0, "r_h": 128.0, "l_e": 18.0, "r_e": 18.0}],
	])

static func _k_kecewa() -> Array:
	# kedua tangan memegang kepala, lalu menunduk
	return _kunci([
		[0.0, {}],
		[0.3, {"py": -0.06, "pp": -6.0, "sp": -4.0, "hp": -10.0, "l_h": 128.0, "r_h": 128.0, "l_a": 70.0, "r_a": 70.0, "l_e": 128.0, "r_e": 128.0, "l_t": 30.0, "r_t": 30.0}],
		[1.1, {"py": -0.08, "sp": 0.0, "hp": -4.0, "pw": 8.0}],
		[1.7, {"py": -0.22, "pp": 38.0, "sp": 30.0, "hp": 30.0, "pw": 0.0, "L_x": 0.18, "R_x": -0.18, "l_h": 44.0, "r_h": 44.0, "l_a": 16.0, "r_a": 16.0, "l_e": 26.0, "r_e": 26.0, "l_t": 0.0, "r_t": 0.0}],
		[2.6, {"py": -0.2, "sp": 26.0}],
	])

# ------------------------------------------------------------------ gocekan (gaya.gd)
# Kunci: [detik, pose, bola]. bola = [kiri, tinggi, maju, lengkung], ditulis bersama pose kaki supaya selalu bertemu.
# Semua ditulis untuk keluar ke kiri; versi kanan dicerminkan.
const AWAL := {"py": -0.13, "pp": 10.0, "sp": 9.0, "L_x": 0.14, "R_x": -0.13, "l_h": 14.0, "l_a": 52.0, "l_e": 42.0, "r_h": 4.0, "r_a": 54.0, "r_e": 40.0, "hp": 13.0}
const USAI := {"py": -0.09, "px": 0.0, "pz": 0.0, "pp": 9.0, "sp": 8.0, "pw": 0.0, "pr": 0.0, "sw": 0.0, "sr": 0.0, "hw": 0.0, "hr": 0.0, "hp": 4.0,
	"L_x": 0.13, "L_y": 0.0, "L_z": 0.0, "L_p": 0.0, "L_w": 10.0, "R_x": -0.13, "R_y": 0.02, "R_z": 0.1, "R_p": 0.0, "R_w": 10.0,
	"l_h": 8.0, "l_a": 20.0, "l_e": 32.0, "l_t": 10.0, "r_h": 4.0, "r_a": 20.0, "r_e": 32.0, "r_t": 10.0}
const LARI1 := {"py": -0.1, "pp": 13.0, "sp": 8.0, "L_x": 0.12, "L_z": 0.32, "L_y": 0.03, "L_p": -6.0, "R_x": -0.12, "R_z": -0.3, "R_y": 0.12, "R_p": 40.0, "l_h": -26.0, "l_a": 24.0, "l_e": 70.0, "r_h": 34.0, "r_a": 24.0, "r_e": 70.0}
const LARI2 := {"py": -0.1, "pp": 13.0, "sp": 8.0, "R_x": -0.12, "R_z": 0.32, "R_y": 0.03, "R_p": -6.0, "L_x": 0.12, "L_z": -0.3, "L_y": 0.12, "L_p": 40.0, "r_h": -26.0, "r_a": 24.0, "r_e": 70.0, "l_h": 34.0, "l_a": 24.0, "l_e": 70.0}
const LANTAI := 0.105

static func _g_gaya() -> Dictionary:
	var ganda := [
		[0.0, AWAL, [0.0, LANTAI, 0.42]],
		[0.1, {"R_x": 0.06, "R_z": 0.46, "R_y": 0.27, "pw": 12.0, "l_h": 30.0}],
		[0.2, {"R_x": -0.36, "R_z": 0.38, "R_y": 0.14, "R_w": 24.0, "py": -0.19, "px": -0.06, "pr": -10.0, "pw": -10.0, "hr": 5.0, "r_a": 66.0}, [0.0, LANTAI, 0.44]],
		[0.3, {"R_x": -0.32, "R_z": 0.12, "R_y": 0.0, "R_w": 20.0}],
		[0.4, {"L_x": -0.05, "L_z": 0.48, "L_y": 0.27, "pw": -14.0, "pr": 0.0, "px": -0.03, "hr": 0.0, "r_h": 30.0, "l_h": -6.0}],
		[0.5, {"L_x": 0.36, "L_z": 0.4, "L_y": 0.14, "L_w": 24.0, "px": 0.05, "pr": 10.0, "pw": 10.0, "hr": -5.0, "l_a": 66.0}, [0.0, LANTAI, 0.44]],
		[0.6, {"L_x": 0.32, "L_z": 0.16, "L_y": 0.0, "L_w": 20.0}]]
	var angkat := [
		[0.0, {"py": -0.1, "pp": 9.0, "sp": 10.0, "R_x": -0.09, "R_z": 0.28, "R_y": 0.17, "l_h": 14.0, "l_a": 46.0, "r_h": 0.0, "r_a": 46.0, "l_e": 42.0, "r_e": 42.0, "hp": 16.0}, [-0.09, LANTAI, 0.42]],
		[0.13, {"py": -0.14, "R_z": 0.05, "R_y": 0.17, "R_p": 8.0}, [-0.08, LANTAI, 0.2]],
		[0.21, {"R_z": 0.04, "R_y": 0.0, "R_p": -6.0}, [-0.09, 0.12, 0.27]]]
	var pinggang := {"l_h": -20.0, "r_h": -22.0, "l_a": 46.0, "r_a": 46.0, "l_e": 98.0, "r_e": 96.0, "l_t": 66.0, "r_t": 66.0}
	var tunduk := {"py": -0.2, "pp": 50.0, "sp": 30.0, "hp": -10.0, "L_x": 0.18, "R_x": -0.18, "R_z": 0.0, "R_y": 0.0, "R_p": 0.0, "l_h": 12.0, "r_h": 12.0, "l_a": 84.0, "r_a": 84.0, "l_e": 8.0, "r_e": 8.0}
	return {
		"stepover": ganda + [
			[0.68, {"R_x": -0.1, "R_z": 0.24, "R_y": 0.05, "R_w": 50.0, "pr": 4.0}, [0.02, LANTAI, 0.42]],
			[0.8, USAI, [0.16, LANTAI, 0.46]]],
		"fenomeno": ganda.map(func(k: Array) -> Array: return [k[0] * 0.85] + k.slice(1)) + [
			[0.6, {"R_x": -0.14, "R_z": 0.24, "R_y": 0.05, "R_w": 56.0, "px": -0.05, "pr": -6.0, "py": -0.2}, [0.0, LANTAI, 0.42]],
			[0.72, {"R_x": 0.02, "R_z": 0.34, "R_y": 0.08, "px": 0.1, "pr": 13.0, "pw": 18.0, "L_x": 0.3, "L_z": -0.12, "L_p": 34.0, "r_h": 44.0, "l_h": -30.0}, [0.2, LANTAI, 0.62]],
			[0.84, LARI1.merged({"px": 0.03, "pr": 5.0, "pw": 0.0}), [0.18, LANTAI, 0.66]],
			[0.96, USAI, [0.08, LANTAI, 0.5]]],
		"feint": [
			[0.0, AWAL, [0.0, LANTAI, 0.4]],
			[0.14, {"px": -0.1, "py": -0.2, "pr": -13.0, "sr": -12.0, "hr": 8.0, "R_x": -0.42, "R_z": 0.16, "R_w": 26.0, "L_p": 16.0, "l_a": 70.0, "r_h": -16.0}, [0.0, LANTAI, 0.4]],
			[0.26, {"px": -0.11, "py": -0.23}, [0.02, LANTAI, 0.4]],
			[0.38, {"px": 0.07, "pr": 8.0, "sr": 4.0, "hr": 0.0, "L_x": 0.02, "L_z": 0.22, "L_y": 0.05, "L_p": 0.0, "L_w": -12.0, "R_x": -0.2, "R_p": 30.0, "R_z": 0.0, "r_h": 34.0, "l_h": -18.0}, [0.15, LANTAI, 0.36]],
			[0.52, USAI, [0.16, LANTAI, 0.46]]],
		"hocus": [
			[0.0, AWAL, [-0.08, LANTAI, 0.36]],
			[0.13, {"R_x": -0.22, "R_z": 0.28, "R_y": 0.07, "R_w": 30.0, "px": 0.05, "pw": -10.0}, [-0.09, LANTAI, 0.34]],
			[0.26, {"R_x": -0.1, "R_z": -0.12, "R_y": 0.08, "R_w": 54.0, "L_x": 0.13, "L_z": 0.16, "pw": 22.0, "py": -0.2, "l_a": 70.0, "r_h": 34.0}, [0.02, LANTAI, -0.08]],
			[0.37, {"R_x": 0.16, "R_z": -0.2, "R_y": 0.06, "px": 0.0}, [0.32, LANTAI, -0.06]],
			[0.5, {"L_x": 0.42, "L_z": 0.04, "L_y": 0.06, "L_w": 50.0, "R_x": -0.1, "R_z": -0.12, "R_p": 26.0, "pw": 4.0, "px": -0.02}, [0.32, LANTAI, 0.14]],
			[0.66, USAI, [0.12, LANTAI, 0.46]]],
		"mcgeady": [
			[0.0, AWAL.merged({"R_x": -0.05, "R_z": 0.28, "R_y": 0.17}, true), [-0.05, LANTAI, 0.36]],
			[0.14, {"R_z": 0.18, "L_p": 20.0, "sw": -14.0, "l_a": 76.0, "l_h": 40.0, "r_h": -24.0, "r_a": 70.0}, [-0.02, LANTAI, 0.27]],
			[0.3, {"R_x": -0.24, "R_z": 0.08, "R_y": 0.07, "R_w": -10.0, "pr": -6.0, "hw": -30.0}, [0.05, LANTAI, 0.22]],
			[0.46, {"R_x": -0.16, "R_z": -0.04, "R_y": 0.0, "R_p": 20.0, "L_p": 0.0, "L_x": 0.12, "L_z": 0.12, "L_y": 0.1, "hw": -34.0, "pr": 0.0}, [0.14, LANTAI, 0.26]],
			[0.6, {"L_z": 0.22, "L_y": 0.02, "R_z": -0.16, "R_y": 0.07, "R_p": 32.0, "hw": -8.0, "sw": 0.0}, [0.14, LANTAI, 0.38]],
			[0.74, USAI, [0.08, LANTAI, 0.46]]],
		"berba": [
			[0.0, AWAL, [-0.08, LANTAI, 0.4]],
			[0.14, {"R_x": -0.02, "R_z": 0.26, "R_y": 0.05, "R_w": -16.0, "pw": -16.0, "l_h": 34.0}, [-0.12, LANTAI, 0.42]],
			[0.3, {"R_x": -0.16, "R_z": -0.04, "R_w": 10.0, "R_y": 0.0, "L_p": 24.0, "sw": 18.0, "hw": 24.0, "l_a": 74.0, "r_a": 72.0, "py": -0.18}, [-0.6, LANTAI, 0.7]],
			[0.48, {"L_x": 0.12, "L_z": 0.2, "L_y": 0.06, "L_p": 0.0, "R_z": -0.2, "R_p": 32.0, "hw": 34.0}, [-0.85, LANTAI, 0.95]],
			[0.66, LARI2.merged({"sw": 0.0, "hw": 6.0, "pw": 0.0}), [-0.5, LANTAI, 0.95]],
			[0.86, USAI, [-0.05, LANTAI, 0.5]]],
		"chop": [
			[0.0, AWAL.merged({"L_z": 0.12, "R_z": -0.16, "R_p": 30.0}, true), [0.0, LANTAI, 0.42]],
			[0.13, {"py": -0.03, "L_y": 0.1, "R_y": 0.18, "R_z": -0.1, "pw": -20.0, "l_h": 46.0, "l_a": 68.0, "r_h": -30.0}, [0.0, LANTAI, 0.4]],
			[0.24, {"py": -0.1, "R_x": 0.0, "R_z": 0.2, "R_y": 0.07, "R_w": 62.0, "R_p": 0.0, "L_x": 0.18, "L_z": 0.3, "L_y": 0.14, "pw": 24.0, "sw": 10.0}, [0.12, LANTAI, 0.24]],
			[0.36, {"py": -0.2, "R_x": 0.16, "R_z": 0.02, "L_y": 0.0, "L_z": 0.16, "pr": 9.0, "l_h": -10.0, "r_h": 30.0}, [0.4, LANTAI, 0.06]],
			[0.5, USAI, [0.45, LANTAI, 0.02]]],
		"toe": [
			[0.0, AWAL, [0.0, LANTAI, 0.42]],
			[0.09, {"R_x": -0.14, "R_z": 0.3, "R_y": 0.12, "R_p": 40.0, "pw": -12.0}, [0.0, LANTAI, 0.42]],
			[0.17, {"R_x": -0.12, "R_z": 0.34, "R_y": 0.04, "R_p": 44.0, "R_w": 40.0, "py": -0.21, "L_p": 14.0, "l_a": 70.0}, [0.0, LANTAI, 0.38]],
			[0.28, {"R_x": 0.08, "R_z": 0.18, "R_p": 20.0, "pw": 22.0, "px": 0.05, "pr": 9.0, "L_x": 0.24, "r_h": 34.0}, [0.32, LANTAI, 0.18]],
			[0.42, USAI, [0.45, LANTAI, 0.03]]],
		"palsu_tembak": [
			[0.0, AWAL, [0.0, LANTAI, 0.42]],
			[0.13, {"R_z": -0.46, "R_y": 0.42, "R_p": 62.0, "pw": -26.0, "sw": -12.0, "L_z": 0.08, "l_h": -38.0, "l_a": 72.0, "l_e": 24.0, "r_h": 24.0, "r_a": 26.0, "hp": 6.0}],
			[0.24, {"R_z": -0.34, "R_y": 0.32, "pw": -14.0}, [0.0, LANTAI, 0.42]],
			[0.33, {"R_x": -0.1, "R_z": 0.24, "R_y": 0.1, "R_p": 0.0, "R_w": 50.0, "pw": 8.0, "sw": 0.0, "l_h": 6.0, "l_a": 56.0, "l_e": 40.0, "r_h": 6.0, "r_a": 48.0}],
			[0.42, {"R_x": -0.14, "R_z": 0.32, "R_y": 0.05, "R_w": 64.0, "pw": 14.0, "py": -0.2}, [0.0, LANTAI, 0.4]],
			[0.51, {"R_x": 0.08, "R_z": 0.26, "px": 0.07, "pr": 8.0, "L_x": 0.3, "L_z": 0.06, "L_y": 0.05, "r_h": 34.0}, [0.24, LANTAI, 0.36]],
			[0.64, USAI, [0.18, LANTAI, 0.44]]],
		"palsu_oper": [
			[0.0, AWAL, [0.04, LANTAI, 0.4]],
			[0.1, {"L_x": 0.16, "L_z": -0.24, "L_y": 0.14, "L_w": 48.0, "L_p": 16.0, "pw": 14.0, "hw": -30.0, "r_h": 26.0}],
			[0.2, {"L_x": 0.04, "L_z": 0.34, "L_y": 0.27, "L_w": 62.0, "L_p": 0.0, "pw": -12.0}, [0.04, LANTAI, 0.4]],
			[0.29, {"L_x": -0.11, "L_z": 0.3, "L_y": 0.05, "L_w": -8.0, "px": -0.05, "hw": -10.0}, [0.04, LANTAI, 0.4]],
			[0.38, {"L_x": 0.12, "L_z": 0.3, "px": 0.06, "pr": 8.0, "R_p": 30.0, "R_z": -0.06, "hw": 0.0, "l_h": -16.0, "r_h": 30.0}, [0.27, LANTAI, 0.4]],
			[0.52, USAI, [0.18, LANTAI, 0.46]]],
		"gulir": [
			[0.0, AWAL.merged({"R_x": -0.14, "R_z": 0.22, "R_y": 0.14}, true), [-0.12, LANTAI, 0.34]],
			[0.11, {"R_x": -0.13, "R_z": 0.27, "R_y": 0.17}, [-0.12, LANTAI, 0.34]],
			[0.29, {"R_x": 0.18, "px": 0.08, "pr": 7.0, "L_x": 0.32, "L_z": -0.02, "L_p": 12.0, "l_a": 72.0, "r_h": 26.0}, [0.2, LANTAI, 0.34]],
			[0.38, {"R_x": 0.06, "R_z": 0.14, "R_y": 0.05, "L_x": 0.36, "L_z": 0.16, "L_p": 0.0}, [0.22, LANTAI, 0.38]],
			[0.5, USAI, [0.12, LANTAI, 0.46]]],
		"tumit": [
			[0.0, AWAL, [0.0, LANTAI, 0.3]],
			[0.13, {"R_x": -0.05, "R_z": 0.42, "R_y": 0.05, "L_z": -0.08, "L_p": 18.0, "py": -0.17}, [0.0, LANTAI, 0.24]],
			[0.24, {"R_x": -0.03, "R_z": 0.26, "R_p": -8.0, "pw": -10.0}, [0.02, LANTAI, 0.06]],
			[0.34, {"R_z": 0.16, "R_y": 0.0, "R_x": -0.13, "L_x": 0.07, "L_z": -0.28, "L_y": 0.06, "L_p": 10.0}, [0.06, LANTAI, -0.06]],
			[0.45, {"L_z": 0.24, "L_y": 0.1, "L_p": 6.0, "R_z": -0.1, "R_p": 28.0, "pw": 14.0, "pp": 14.0, "r_h": 36.0, "l_h": -26.0}, [0.06, LANTAI, 0.5]],
			[0.62, USAI, [0.0, LANTAI, 0.62]]],
		"panna": [
			[0.0, AWAL, [0.0, LANTAI, 0.4]],
			[0.12, {"R_x": -0.1, "R_z": 0.28, "R_y": 0.04, "R_w": 64.0, "pw": 8.0, "l_h": 26.0}, [0.0, LANTAI, 0.44]],
			[0.24, {"R_x": 0.0, "R_z": 0.42, "R_y": 0.1, "px": 0.06, "pr": 8.0}, [-0.16, LANTAI, 1.0]],
			[0.4, LARI1.merged({"px": 0.08, "pr": 10.0, "pw": 0.0, "R_w": 10.0}), [-0.5, LANTAI, 1.5]],
			[0.6, LARI2.merged({"px": 0.0, "pr": 0.0}), [-0.45, LANTAI, 1.2]],
			[0.82, USAI, [0.0, LANTAI, 0.52]]],
		"palsu_pelangi": [
			[0.0, AWAL.merged({"L_z": 0.1, "R_x": -0.06, "R_z": 0.3, "R_y": 0.16}, true), [-0.06, LANTAI, 0.4]],
			[0.14, {"py": -0.16, "pp": 15.0, "R_z": 0.0, "R_y": 0.1, "R_x": -0.05, "R_p": 24.0, "L_x": 0.07}, [0.0, LANTAI, 0.06]],
			[0.27, {"pp": 20.0, "R_x": -0.1, "R_z": -0.1, "L_z": -0.06, "L_y": 0.12, "L_p": 26.0, "l_h": -26.0, "r_h": -26.0, "l_a": 70.0, "r_a": 70.0}, [0.05, 0.2, -0.14]],
			[0.39, {"py": -0.07, "pp": 22.0, "R_z": 0.1, "R_y": 0.0, "R_p": 0.0, "L_x": 0.16, "L_z": -0.4, "L_y": 0.46, "L_p": 70.0, "hp": -20.0, "l_h": 40.0}, [0.04, LANTAI, -0.2, 0.05]],
			[0.54, {"py": -0.2, "pp": 10.0, "L_x": 0.2, "L_z": 0.02, "L_y": 0.0, "L_p": 0.0, "R_x": -0.02, "R_z": -0.24, "R_y": 0.05, "R_w": 56.0, "pw": 22.0, "hp": 10.0}, [0.1, LANTAI, -0.16]],
			[0.66, {"R_x": 0.18, "R_z": -0.06, "px": 0.06, "pr": 8.0, "L_x": 0.34, "L_z": 0.16}, [0.34, LANTAI, 0.12]],
			[0.82, USAI, [0.16, LANTAI, 0.46]]],
		"sombrero": angkat + [
			[0.32, {"py": -0.07, "pp": 0.0, "R_z": 0.32, "R_y": 0.3, "R_p": -16.0, "l_h": 34.0, "r_h": -20.0, "hp": -6.0}, [-0.1, 0.47, 0.46]],
			[0.46, {"py": -0.12, "pp": 10.0, "R_z": 0.24, "R_y": 0.06, "R_p": 0.0, "L_z": -0.12, "L_p": 26.0, "hp": -24.0}],
			[0.62, LARI1.merged({"hp": -30.0})], [0.84, LARI2.merged({"hp": -20.0})],
			[1.1, USAI, [0.0, 0.13, 0.52, 1.75]]],
		"raja": [
			[0.0, AWAL.merged({"R_x": -0.08, "R_z": 0.27, "R_y": 0.17}, true), [-0.07, LANTAI, 0.36]],
			[0.14, {"R_z": 0.02, "R_y": 0.17, "L_z": 0.1, "py": -0.17}, [-0.08, LANTAI, 0.1]],
			[0.26, {"R_x": -0.1, "R_z": -0.34, "R_y": 0.05, "R_p": 24.0, "R_w": 30.0, "pw": 16.0, "l_a": 72.0}, [-0.02, LANTAI, -0.14]],
			[0.38, {"R_x": 0.08, "R_z": -0.22, "R_y": 0.34, "R_p": 40.0, "pw": 26.0, "pp": 16.0, "hw": 26.0, "l_h": -30.0, "r_h": 40.0}, [0.16, 0.5, -0.06]],
			[0.54, LARI1.merged({"pw": 6.0, "hp": -24.0, "hw": 0.0, "R_w": 10.0})], [0.78, LARI2.merged({"pw": 0.0, "hp": -26.0})],
			[1.12, USAI, [0.0, 0.13, 0.52, 1.7]]],
		"tembok": [
			[0.0, AWAL.merged({"R_x": -0.14, "R_z": -0.16, "R_y": 0.12, "R_w": 50.0, "R_p": 14.0}, true), [0.0, LANTAI, 0.4]],
			[0.13, {"R_x": -0.06, "R_z": 0.28, "R_y": 0.05, "R_w": 66.0, "R_p": 0.0, "pw": 14.0}, [0.04, LANTAI, 0.42]],
			[0.26, {"R_x": 0.08, "R_z": 0.42, "R_y": 0.16, "pw": 26.0, "hw": 20.0}],
			[0.44, LARI1.merged({"pw": 0.0, "hw": 24.0, "R_w": 10.0})], [0.68, LARI2.merged({"hw": 24.0})],
			[0.95, USAI, [0.0, LANTAI, 0.5]]],
		"injak_bola": [
			[0.0, AWAL, [0.0, LANTAI, 0.26]],
			[0.24, {"R_x": -0.04, "R_z": 0.2, "R_y": 0.19, "py": -0.1, "pp": 12.0, "L_p": 20.0}, [0.0, LANTAI, 0.24]],
			[0.48, {"py": 0.13, "pz": 0.2, "pp": 2.0, "sp": 4.0, "L_x": 0.07, "L_z": 0.17, "L_y": 0.2, "L_p": 0.0, "L_w": 24.0, "R_x": -0.07, "R_z": 0.17, "R_y": 0.2, "R_w": 24.0, "hp": 0.0, "l_a": 84.0, "r_a": 80.0}, [0.0, LANTAI, 0.24]],
			[0.72, pinggang.merged({"py": 0.15, "hw": 26.0, "hp": -8.0})],
			[1.1, {"hw": -26.0}, [0.0, LANTAI, 0.24]],
			[1.32, {"py": -0.06, "pz": 0.04, "hw": 0.0, "L_x": 0.14, "L_y": 0.0, "L_z": -0.04, "R_y": 0.18, "R_z": 0.2, "l_a": 44.0, "r_a": 44.0, "l_e": 40.0, "r_e": 40.0, "l_t": 10.0, "r_t": 10.0}, [0.0, LANTAI, 0.28]],
			[1.5, USAI, [0.0, LANTAI, 0.46]]],
		"blanco": [
			[0.0, AWAL, [0.0, LANTAI, 0.3]],
			[0.15, {"py": -0.26, "pp": 20.0, "L_x": 0.15, "R_x": -0.15, "L_z": 0.14, "R_z": 0.14, "L_w": 0.0, "R_w": 0.0, "R_y": 0.0, "l_h": -30.0, "r_h": -30.0}, [0.0, LANTAI, 0.22]],
			[0.32, {"py": 0.1, "pp": 16.0, "L_y": 0.42, "R_y": 0.42, "L_z": 0.12, "R_z": 0.12, "L_p": 22.0, "R_p": 22.0, "l_h": 50.0, "r_h": 50.0, "l_a": 74.0, "r_a": 74.0}, [0.0, 0.54, 0.24]],
			[0.5, {"py": -0.22, "L_y": 0.0, "R_y": 0.0, "L_p": 0.0, "R_p": 0.0, "L_z": 0.1, "R_z": 0.1, "l_h": 10.0, "r_h": 10.0}, [0.0, LANTAI, 0.3]],
			[0.64, USAI, [0.0, LANTAI, 0.46]]],
		"leher": angkat + [
			[0.32, {"py": -0.07, "pp": 0.0, "R_z": 0.3, "R_y": 0.28, "R_p": -14.0, "l_h": 34.0, "r_h": -20.0, "hp": -10.0}, [-0.1, 0.45, 0.44]],
			[0.6, {"py": -0.12, "R_z": 0.0, "R_y": 0.0, "R_p": 0.0, "hp": -24.0, "l_a": 70.0, "r_a": 70.0}],
			[0.98, tunduk, ["leher", 0.7]],
			[1.35, {"sr": 5.0, "hw": 14.0}, ["leher"]],
			[1.72, {"sr": -5.0, "hw": -14.0}, ["leher"]],
			[1.9, {"py": -0.12, "pp": 30.0, "sp": 12.0, "sr": 0.0, "hw": 0.0, "hp": 10.0}],
			[2.3, USAI, [0.0, LANTAI, 0.46, 0.35]]],
		"keliling": angkat + [
			[0.32, {"py": -0.07, "pp": 0.0, "R_z": 0.28, "R_y": 0.24, "R_p": -12.0, "l_h": 36.0, "l_a": 66.0, "r_h": -20.0, "r_a": 62.0}, [-0.1, 0.45, 0.44]],
			[0.42, {"R_x": 0.12, "R_z": 0.34, "R_y": 0.36, "pp": -8.0}],
			[0.54, {"R_x": 0.06, "R_z": 0.62, "R_y": 0.5, "pp": -14.0, "sp": 14.0}],
			[0.66, {"R_x": -0.36, "R_z": 0.56, "R_y": 0.5}],
			[0.78, {"R_x": -0.34, "R_z": 0.2, "R_y": 0.2, "pp": 0.0}],
			[0.98, KENA_KANAN, [-0.09, 0.5, 0.45, 0.62]],
			[1.14, {"R_y": 0.1, "R_z": 0.3}],
			[1.34, USAI, [-0.04, LANTAI, 0.46, 0.06]]],
		"tiktak": [
			[0.0, AWAL, [-0.02, LANTAI, 0.3]],
			[0.12, {"R_x": -0.18, "R_w": 50.0, "R_z": 0.22, "R_y": 0.04, "px": 0.06, "pr": 6.0, "sr": 6.0, "l_h": -20.0, "r_h": 40.0}, [-0.05, LANTAI, 0.3]],
			[0.26, {"L_x": 0.18, "L_w": 50.0, "L_z": 0.22, "L_y": 0.04, "R_x": -0.2, "R_z": 0.04, "R_w": 20.0, "R_y": 0.0, "px": -0.06, "pr": -6.0, "sr": -6.0, "l_h": 40.0, "r_h": -20.0}, [0.05, LANTAI, 0.3]],
			[0.4, {"R_x": -0.18, "R_w": 50.0, "R_z": 0.22, "R_y": 0.04, "L_x": 0.2, "L_z": 0.04, "L_w": 20.0, "L_y": 0.0, "px": 0.06, "pr": 6.0, "sr": 6.0, "l_h": -20.0, "r_h": 40.0}, [-0.05, LANTAI, 0.3]],
			[0.54, {"L_x": 0.18, "L_w": 50.0, "L_z": 0.22, "L_y": 0.04, "R_x": -0.2, "R_z": 0.04, "R_w": 20.0, "R_y": 0.0, "px": -0.06, "pr": -6.0, "sr": -6.0, "l_h": 40.0, "r_h": -20.0}, [0.05, LANTAI, 0.3]],
			[0.68, {"R_x": -0.18, "R_w": 56.0, "R_z": 0.22, "R_y": 0.04, "L_x": 0.28, "L_z": 0.08, "L_w": 20.0, "L_y": 0.0, "px": 0.07, "pr": 8.0, "sr": 4.0, "r_h": 40.0, "l_h": -20.0}, [-0.05, LANTAI, 0.3]],
			[0.88, USAI, [0.18, LANTAI, 0.46]]],
		"gaucho": [
			[0.0, AWAL, [-0.08, LANTAI, 0.4]],
			[0.12, {"R_x": -0.08, "R_z": 0.16, "R_y": 0.0, "R_p": -8.0, "py": -0.17}, [-0.08, LANTAI, 0.37]],
			[0.24, {"R_x": -0.26, "R_z": 0.3, "R_y": 0.24, "R_w": -12.0, "px": -0.06, "pr": -9.0, "pw": -12.0, "l_a": 74.0, "r_a": 70.0}, [-0.36, 0.36, 0.42]],
			[0.37, {"R_x": -0.42, "R_z": 0.32, "R_y": 0.26, "R_w": 54.0, "R_p": -4.0}, [-0.3, 0.38, 0.42, 0.05]],
			[0.48, {"R_x": 0.04, "R_z": 0.3, "R_y": 0.18, "px": 0.08, "pr": 9.0, "pw": 18.0, "L_x": 0.32, "L_z": 0.06, "r_h": 40.0, "l_h": -18.0}, [0.2, 0.36, 0.46]],
			[0.72, USAI, [0.16, LANTAI, 0.48, 0.08]]],
		"hotstep": [
			[0.0, AWAL, [0.0, LANTAI, 0.34]],
			[0.1, {"R_x": -0.04, "R_z": 0.27, "R_y": 0.19, "px": 0.03, "py": -0.09, "l_h": 34.0, "r_h": -16.0}, [0.0, LANTAI, 0.34]],
			[0.24, {"R_x": -0.13, "R_z": 0.0, "R_y": 0.0, "L_x": 0.04, "L_z": 0.27, "L_y": 0.19, "px": -0.03, "l_h": -16.0, "r_h": 34.0}],
			[0.38, {"L_x": 0.13, "L_z": 0.0, "L_y": 0.0, "R_x": -0.04, "R_z": 0.27, "R_y": 0.19, "px": 0.03, "l_h": 34.0, "r_h": -16.0}],
			[0.52, {"R_x": -0.13, "R_z": 0.0, "R_y": 0.0, "L_x": 0.04, "L_z": 0.27, "L_y": 0.19, "px": -0.03, "l_h": -16.0, "r_h": 34.0}, [0.0, LANTAI, 0.34]],
			[0.66, {"L_x": 0.28, "L_z": 0.04, "L_y": 0.0, "R_x": -0.13, "R_z": 0.22, "R_y": 0.05, "R_w": 58.0, "px": 0.06, "pr": 7.0, "py": -0.18}, [0.0, LANTAI, 0.34]],
			[0.84, USAI, [0.18, LANTAI, 0.46]]],
		"romy": [
			[0.0, AWAL.merged({"R_x": -0.04, "R_z": 0.27, "R_y": 0.17}, true), [-0.03, LANTAI, 0.36]],
			[0.13, {"R_x": -0.14, "px": -0.04, "pr": -5.0}, [-0.12, LANTAI, 0.34]],
			[0.26, {"R_x": -0.3, "R_z": 0.16, "R_y": 0.17, "px": -0.07, "pr": -9.0, "l_a": 72.0}, [-0.29, LANTAI, 0.24]],
			[0.35, {"R_x": -0.3, "R_z": -0.06, "R_y": 0.05, "R_p": 10.0, "py": -0.18}, [-0.28, LANTAI, 0.24]],
			[0.44, {"R_x": -0.24, "R_z": 0.3, "R_w": -4.0, "R_p": 4.0, "px": 0.05, "pr": 6.0, "pw": 12.0, "pp": 14.0, "l_h": 34.0, "r_h": -24.0}, [-0.16, LANTAI, 0.54]],
			[0.6, USAI, [0.04, LANTAI, 0.6]]],
	}

## Bola pada jalur dalam ruang pemain; ["leher", lengkung] berarti bertumpu di tengkuk pada pose itu.
func _jalur(keys: Array) -> Array:
	var pose := _kunci(keys)
	var out := []
	for i in keys.size():
		if keys[i].size() < 3:
			continue
		var b: Array = keys[i][2]
		if b[0] is String:
			var g := _kerangka(pose[i][1], false)
			var n: Transform3D = g["neck_01"]
			var o: Vector3 = n.origin.lerp(g["spine_03"].origin, 0.15) + Vector3(0, 0.185, -0.02)
			b = [o.x, o.y, o.z, b[1] if b.size() > 1 else 0.0]
		out.append([keys[i][0], b[0], b[1], b[2], b[3] if b.size() > 3 else 0.0])
	return out

func _klip_gaya() -> Array:
	var out := []
	var semua := _g_gaya()
	for n in semua:
		var k: Array = semua[n]
		var bola := _jalur(k)
		var balik := bola.map(func(b: Array) -> Array: return [b[0], -b[1], b[2], b[3], b[4]])
		out.append({"nama": n + "_ki", "durasi": k[-1][0], "kunci": _kunci(k), "bola": bola})
		out.append({"nama": n + "_ka", "durasi": k[-1][0], "kunci": _kunci(_cermin(k)), "bola": balik})
	return out

# ------------------------------------------------------------------ operan gaya, bertahan, dan selebrasi
static func _klip_laga() -> Array:
	var rabona := [
		[0.0, {"py": -0.12, "pp": 8.0, "sp": 9.0, "pw": -20.0, "L_x": 0.05, "L_z": 0.26, "R_x": -0.2, "R_z": -0.4, "R_y": 0.3, "R_p": 40.0, "l_h": 40.0, "l_a": 70.0, "r_h": -30.0, "r_a": 60.0, "hp": 12.0}],
		[0.14, {"py": -0.17, "pp": 2.0, "pw": 14.0, "sr": -9.0, "R_x": 0.26, "R_z": 0.24, "R_y": 0.06, "R_p": 30.0, "R_w": -24.0, "l_a": 86.0, "r_a": 82.0, "l_h": 0.0, "r_h": 10.0}],
		[0.27, {"R_x": 0.42, "R_z": 0.4, "R_y": 0.28, "L_p": 16.0, "pp": -4.0}],
		[0.54, USAI]]
	var bahu := [
		[0.0, {"py": -0.14, "pp": 14.0, "sp": 8.0, "R_x": -0.2, "l_a": 24.0, "l_e": 70.0, "r_a": 44.0}],
		[0.1, {"py": -0.19, "px": 0.13, "pr": 15.0, "sr": 10.0, "hr": -8.0, "sw": -14.0, "l_h": 22.0, "l_a": 10.0, "l_e": 96.0, "l_t": 40.0, "R_x": -0.34, "R_p": 28.0, "L_x": 0.24, "L_z": 0.14, "r_a": 66.0, "r_h": -20.0}],
		[0.24, {"px": 0.1, "pr": 9.0}],
		[0.44, USAI]]
	var tumit := [
		[0.0, {"py": -0.1, "pp": 6.0, "sp": 8.0, "R_x": -0.06, "R_z": 0.4, "R_y": 0.26, "l_a": 40.0, "r_a": 40.0, "hp": 10.0}],
		[0.07, {"R_z": 0.6, "R_y": 0.1}],
		[0.14, {"py": -0.13, "R_z": 0.36, "R_y": 0.05, "R_p": -8.0, "pp": 12.0, "hw": 38.0, "sw": 12.0}],
		[0.26, {"R_z": -0.16, "R_y": 0.16, "R_p": 26.0, "pp": 16.0, "l_h": 30.0, "r_h": -30.0}],
		[0.5, USAI]]
	var buta := func(hw: float) -> Array:
		var k := []
		for q in _k_oper():
			var p: Dictionary = q[1].duplicate()
			p["hw"] = hw if q[0] < 0.4 else 0.0
			p["hp"] = 0.0
			k.append([q[0], p])
		return k
	var berdiri := {"pp": 6.0, "sp": 8.0, "pr": 0.0, "L_h": 16.0, "L_a": 5.0, "L_k": 26.0, "L_f": -16.0, "R_h": 12.0, "R_k": 24.0, "R_f": -18.0, "l_h": 8.0, "l_a": 16.0, "l_e": 25.0, "r_h": 8.0, "r_a": 16.0, "r_e": 25.0, "hp": 0.0}
	var bangkit := {"pp": 46.0, "sp": 14.0, "L_h": 100.0, "L_a": 10.0, "L_k": 112.0, "L_f": -28.0, "R_h": 26.0, "R_k": 96.0, "R_f": 0.0, "l_h": 66.0, "l_a": 20.0, "l_e": 10.0, "r_h": 60.0, "r_a": 20.0, "r_e": 10.0}
	var kena := {"l_h": -20.0, "r_h": -22.0, "l_a": 46.0, "r_a": 46.0, "l_e": 98.0, "r_e": 96.0, "l_t": 66.0, "r_t": 66.0}
	return [
		{"nama": "rabona_ki", "kaki": "r", "durasi": 0.54, "kunci": _kunci(rabona)},
		{"nama": "rabona_ka", "kaki": "l", "durasi": 0.54, "kunci": _kunci(_cermin(rabona))},
		{"nama": "bahu_ki", "durasi": 0.44, "kunci": _kunci(bahu)},
		{"nama": "bahu_ka", "durasi": 0.44, "kunci": _kunci(_cermin(bahu))},
		{"nama": "buta_ki", "kaki": "r", "durasi": 0.56, "kunci": buta.call(52.0)},
		{"nama": "buta_ka", "kaki": "r", "durasi": 0.56, "kunci": buta.call(-52.0)},
		{"nama": "tumit_oper", "kaki": "r", "durasi": 0.5, "kunci": _kunci(tumit)},
		# akhiran _l: yang menendang kaki kiri, dipilih menurut kaki mana yang sedang menapak (player.gd _pilih_kaki)
		{"nama": "tumit_oper_l", "kaki": "l", "durasi": 0.5, "kunci": _cermin(_kunci(tumit))},
		{"nama": "buta_ki_l", "kaki": "l", "durasi": 0.56, "kunci": _cermin(buta.call(-52.0))},
		{"nama": "buta_ka_l", "kaki": "l", "durasi": 0.56, "kunci": _cermin(buta.call(52.0))},
		{"nama": "tembak_l", "kaki": "l", "durasi": 0.8, "kunci": _cermin(_k_tembak())},
		{"nama": "tembak_b", "kaki": "r", "durasi": 0.76, "kunci": _k_tembak_b()},
		{"nama": "tembak_b_l", "kaki": "l", "durasi": 0.76, "kunci": _cermin(_k_tembak_b())},
		{"nama": "oper_l", "kaki": "l", "durasi": 0.56, "kunci": _cermin(_k_oper())},
		{"nama": "oper_b", "kaki": "r", "durasi": 0.54, "kunci": _k_oper_b()},
		{"nama": "oper_b_l", "kaki": "l", "durasi": 0.54, "kunci": _cermin(_k_oper_b())},
		{"nama": "lambung_l", "kaki": "l", "durasi": 0.66, "kunci": _cermin(_k_lambung())},
		{"nama": "blok", "durasi": 0.55, "kunci": _kunci([
			[0.0, {"py": -0.12, "pp": 10.0}],
			[0.09, {"py": -0.24, "pp": 4.0, "sp": 14.0, "R_x": -0.44, "R_z": 0.2, "R_w": 30.0, "L_x": 0.2, "L_p": 12.0, "l_h": -34.0, "r_h": -34.0, "l_a": 24.0, "r_a": 24.0, "l_e": 40.0, "r_e": 40.0, "hw": 20.0, "hp": 12.0}],
			[0.26, {"py": -0.2, "pp": -4.0, "pz": -0.06}],
			[0.55, USAI]])},
		{"nama": "intersep", "durasi": 1.3, "fk": true, "kunci": _kunci([
			[0.0, {"pp": 22.0, "sp": 8.0, "L_h": 50.0, "L_k": 60.0, "R_h": -10.0, "R_k": 30.0, "l_h": 60.0, "l_a": 24.0, "r_h": 60.0, "r_a": 24.0}],
			[0.17, {"pp": 64.0, "sp": -8.0, "L_h": 6.0, "L_k": 24.0, "L_f": 40.0, "R_h": 42.0, "R_k": 16.0, "R_f": 30.0, "l_h": 140.0, "r_h": 130.0, "l_e": 14.0, "r_e": 14.0, "air": 0.16}],
			[0.36, {"pp": 84.0, "sp": -14.0, "L_h": -4.0, "L_k": 20.0, "R_h": 14.0, "R_k": 8.0, "air": 0.0}],
			[0.7, {"pp": 86.0, "sp": -6.0, "l_h": 110.0, "l_a": 44.0, "l_e": 50.0, "r_h": 110.0, "r_a": 44.0, "r_e": 50.0}],
			[0.98, bangkit], [1.3, berdiri]])},
		{"nama": "jatuh", "durasi": 1.3, "fk": true, "kunci": _kunci([
			[0.0, {"pp": 24.0, "sp": 14.0, "L_h": 44.0, "L_k": 40.0, "R_h": -10.0, "R_k": 56.0, "l_h": 50.0, "l_a": 60.0, "r_h": 20.0, "r_a": 70.0}],
			[0.18, {"pp": 58.0, "sp": 8.0, "pr": 10.0, "L_h": 34.0, "L_k": 84.0, "R_h": 0.0, "R_k": 70.0, "l_h": 96.0, "l_a": 34.0, "l_e": 24.0, "r_h": 90.0, "r_a": 40.0, "r_e": 24.0, "air": 0.04}],
			[0.38, {"pp": 84.0, "sp": -4.0, "pr": 14.0, "L_h": 6.0, "L_k": 26.0, "L_f": 34.0, "R_h": 14.0, "R_k": 44.0, "R_f": 34.0, "l_h": 120.0, "l_a": 40.0, "l_e": 70.0, "r_h": 116.0, "r_a": 48.0, "r_e": 70.0, "air": 0.0}],
			[0.68, {"pr": 18.0, "sp": 0.0}],
			[0.98, bangkit], [1.3, berdiri]])},
		{"nama": "lutut", "durasi": 2.6, "fk": true, "kunci": _kunci([
			[0.0, {"pp": 10.0, "sp": 6.0, "L_h": 46.0, "L_k": 60.0, "R_h": 0.0, "R_k": 40.0, "l_h": 40.0, "r_h": -30.0, "l_e": 60.0, "r_e": 60.0}],
			[0.24, {"pp": -20.0, "sp": -4.0, "L_h": 26.0, "R_h": 26.0, "L_a": 12.0, "R_a": 12.0, "L_k": 116.0, "R_k": 116.0, "L_f": 46.0, "R_f": 46.0, "l_h": 10.0, "r_h": 10.0, "l_a": 96.0, "r_a": 96.0, "l_e": 16.0, "r_e": 16.0, "hp": -10.0}],
			[0.95, {"pp": -26.0, "sp": -10.0, "l_a": 112.0, "r_a": 112.0}],
			[1.4, {"pp": -8.0, "sp": 4.0, "l_h": 150.0, "r_h": 150.0, "l_a": 16.0, "r_a": 16.0, "l_e": 40.0, "r_e": 40.0, "hp": -6.0}],
			[1.75, {"l_h": 120.0, "r_h": 120.0, "l_e": 80.0, "r_e": 80.0}],
			[2.05, {"l_h": 156.0, "r_h": 156.0, "l_e": 20.0, "r_e": 20.0}],
			[2.3, {"pp": 18.0, "sp": 10.0, "L_h": 92.0, "L_k": 92.0, "L_a": 8.0, "L_f": 0.0, "R_h": 20.0, "R_k": 96.0, "R_f": 20.0, "l_h": 40.0, "r_h": 20.0}],
			[2.6, berdiri]])},
		{"nama": "ejek", "durasi": 2.6, "kunci": _kunci([
			[0.0, {}],
			[0.35, kena.merged({"py": -0.08, "pw": 16.0, "sp": 14.0, "sr": -8.0, "hr": -12.0, "hw": -18.0, "r_h": 96.0, "r_a": 62.0, "r_e": 132.0, "r_t": 10.0, "R_x": -0.2, "L_x": 0.18})],
			[1.0, {"sp": 18.0, "sr": -12.0, "hr": -16.0}],
			[1.3, {"sp": 4.0, "sr": 0.0, "hr": 0.0, "hw": 0.0, "pw": 0.0, "r_h": 84.0, "r_a": 10.0, "r_e": 76.0, "hp": -6.0}],
			[1.5, {"r_a": 26.0, "hw": 12.0}], [1.7, {"r_a": -4.0, "hw": -12.0}], [1.9, {"r_a": 26.0, "hw": 12.0}], [2.1, {"r_a": -4.0, "hw": -12.0}],
			[2.6, {"py": -0.05, "sp": 6.0, "hw": 0.0, "hp": 0.0, "l_h": 8.0, "l_a": 14.0, "l_e": 25.0, "l_t": 10.0, "r_h": 8.0, "r_a": 14.0, "r_e": 25.0}]])},
		{"nama": "pukul", "durasi": 2.2, "kunci": _kunci([
			[0.0, {"py": -0.12, "pp": 8.0, "r_h": 30.0, "r_e": 110.0, "l_h": 40.0, "l_e": 90.0}],
			[0.2, {"py": -0.16, "pw": -24.0, "r_h": 40.0, "r_a": 40.0, "r_e": 124.0, "L_z": 0.24, "R_z": -0.12, "R_p": 20.0}],
			[0.32, {"py": -0.1, "pw": 20.0, "sp": 14.0, "r_h": 60.0, "r_a": 8.0, "r_e": 8.0, "l_h": 20.0}],
			[0.5, {"pw": 18.0, "l_h": 40.0, "l_a": 40.0, "l_e": 124.0, "r_h": 40.0, "r_a": 30.0, "r_e": 110.0}],
			[0.62, {"pw": -20.0, "l_h": 60.0, "l_a": 8.0, "l_e": 8.0}],
			[0.84, {"py": -0.2, "pw": 0.0, "pp": 14.0, "l_h": -20.0, "r_h": -20.0, "l_a": 24.0, "r_a": 24.0, "l_e": 50.0, "r_e": 50.0, "L_z": 0.06, "R_z": 0.0, "R_p": 0.0}],
			[1.04, {"py": 0.14, "pp": -6.0, "sp": -4.0, "hp": -8.0, "L_y": 0.2, "R_y": 0.2, "L_p": 24.0, "R_p": 24.0, "l_h": 160.0, "r_h": 160.0, "l_a": 24.0, "r_a": 24.0, "l_e": 10.0, "r_e": 10.0}],
			[1.24, {"py": -0.16, "pp": 6.0, "L_y": 0.0, "R_y": 0.0, "L_p": 0.0, "R_p": 0.0}],
			[1.5, {"py": -0.05, "pp": -4.0, "l_a": 40.0, "r_a": 40.0}], [2.2, {"hp": -12.0}]])},
		# menunjuk ke warga dengan dua tangan, lalu dua jempol ke depan
		{"nama": "bangga", "durasi": 2.6, "kunci": _kunci([
			[0.0, {}],
			[0.35, {"py": -0.04, "pp": -4.0, "sp": -6.0, "hp": -16.0, "L_x": 0.18, "R_x": -0.18, "l_h": 116.0, "r_h": 122.0, "l_a": 34.0, "r_a": 30.0, "l_e": 12.0, "r_e": 10.0, "l_t": 0.0, "r_t": 0.0}],
			[1.05, {"sp": -8.0, "hp": -12.0, "l_a": 42.0, "r_a": 38.0}],
			[1.45, {"py": -0.1, "pp": 4.0, "sp": 6.0, "hp": 0.0, "l_h": 62.0, "r_h": 62.0, "l_a": 22.0, "r_a": 22.0, "l_e": 48.0, "r_e": 48.0}],
			[1.65, {"py": -0.06, "l_h": 74.0, "r_h": 74.0, "l_e": 26.0, "r_e": 26.0}],
			[2.0, {"py": -0.09, "sr": 5.0, "hr": 6.0, "l_h": 70.0, "r_h": 70.0, "l_e": 34.0, "r_e": 34.0}],
			[2.6, {"py": -0.06, "sr": 0.0, "hr": 0.0}]])},
		# melambai ke warga, lalu dua jari
		{"nama": "lambai", "durasi": 2.8, "kunci": _kunci([
			[0.0, {}],
			[0.35, {"py": -0.05, "sp": 0.0, "hp": -8.0, "hw": -8.0, "L_x": 0.17, "R_x": -0.17, "r_h": 128.0, "r_a": 44.0, "r_e": 46.0, "r_t": 0.0, "l_h": -14.0, "l_a": 40.0, "l_e": 88.0, "l_t": 60.0}],
			[0.6, {"sr": -5.0, "r_a": 26.0, "r_e": 30.0}], [0.85, {"sr": 4.0, "r_a": 56.0, "r_e": 54.0}],
			[1.1, {"sr": -5.0, "r_a": 26.0, "r_e": 30.0}], [1.35, {"sr": 4.0, "r_a": 56.0, "r_e": 54.0}],
			[1.6, {"sr": -4.0, "r_a": 26.0, "r_e": 30.0}],
			[2.0, {"sr": 0.0, "pw": -10.0, "hw": 8.0, "r_h": 150.0, "r_a": 20.0, "r_e": 14.0}],
			[2.8, {"py": -0.07, "hp": -10.0}]])},
		{"nama": "samba", "durasi": 0.72, "ulang": true, "fungsi": _samba},
		# wasit: mengambil kartu dari saku dada, lalu mengangkatnya tinggi dan menahannya
		{"nama": "kartu", "durasi": 3.4, "kunci": _kunci([
			[0.0, {}],
			[0.32, {"py": -0.04, "pp": 1.0, "sp": 4.0, "hp": 10.0, "L_z": 0.08, "R_z": -0.05, "r_h": 40.0, "r_a": 14.0, "r_e": 128.0, "r_t": 34.0, "l_h": 4.0, "l_a": 10.0, "l_e": 16.0}],
			[0.52, {"r_h": 43.0, "r_e": 131.0}],
			[0.78, {"pp": 0.0, "sp": 2.0, "hp": 2.0, "r_h": 96.0, "r_a": 12.0, "r_e": 84.0, "r_t": 10.0}],
			[1.02, {"pp": -2.0, "sp": -2.0, "hp": -2.0, "sr": -3.0, "r_h": 170.0, "r_a": 9.0, "r_e": 8.0, "r_t": 40.0}],
			[1.2, {"r_h": 166.0, "r_e": 13.0}],
			[2.5, {"r_h": 168.0, "r_e": 10.0, "sr": -2.0}],
			[2.9, {"pp": 2.0, "sp": 4.0, "hp": 0.0, "sr": 0.0, "r_h": 62.0, "r_a": 16.0, "r_e": 84.0}],
			[3.4, {"L_z": 0.0, "R_z": 0.0, "r_h": 8.0, "r_a": 12.0, "r_e": 26.0, "r_t": 10.0}]])},
		{"nama": "tunjuk_ki", "durasi": 1.9, "kunci": _tunjuk()},
		{"nama": "tunjuk_ka", "durasi": 1.9, "kunci": _cermin(_tunjuk())},
	]

## Wasit: meniup peluit dengan satu tangan, tangan lain merentang menunjuk arah tendangan.
static func _tunjuk() -> Array:
	return _kunci([
		[0.0, {}],
		[0.22, {"py": -0.04, "pp": 2.0, "sp": 4.0, "r_h": 62.0, "r_a": 20.0, "r_e": 134.0, "r_t": 34.0}],
		[0.5, {"sp": 0.0, "hp": -3.0, "l_h": 12.0, "l_a": 84.0, "l_e": 12.0, "l_t": 0.0, "hw": 22.0}],
		[0.62, {"l_a": 90.0, "l_e": 6.0, "r_h": 40.0, "r_a": 16.0, "r_e": 96.0}],
		[0.95, {"r_h": 10.0, "r_a": 12.0, "r_e": 24.0, "r_t": 10.0}],
		[1.35, {"l_a": 88.0, "l_e": 8.0, "hw": 14.0}],
		[1.9, {"l_h": 8.0, "l_a": 13.0, "l_e": 24.0, "l_t": 10.0, "hw": 0.0}],
	])

## Samba: pinggul bergoyang cepat, kaki bergantian menyilang ke belakang, lengan mengimbangi.
static func _samba(t: float) -> Dictionary:
	var a := sin(TAU * t)
	var b := absf(a)
	return _isi({"py": -0.1 - 0.04 * b, "px": 0.05 * a, "pr": 13.0 * a, "sr": -14.0 * a, "pw": 16.0 * a, "sw": -20.0 * a, "pp": 4.0, "sp": 6.0, "hr": 5.0 * a, "hp": -6.0,
		"L_x": 0.13 - 0.05 * maxf(0.0, -a), "L_z": -0.2 * maxf(0.0, -a) + 0.06, "L_p": 34.0 * maxf(0.0, -a), "L_y": 0.03 * maxf(0.0, -cos(TAU * t)),
		"R_x": -0.13 + 0.05 * maxf(0.0, a), "R_z": -0.2 * maxf(0.0, a) + 0.06, "R_p": 34.0 * maxf(0.0, a), "R_y": 0.03 * maxf(0.0, cos(TAU * t)),
		"l_h": 30.0 + 34.0 * a, "r_h": 30.0 - 34.0 * a, "l_a": 54.0, "r_a": 54.0, "l_e": 74.0, "r_e": 74.0, "l_t": 0.0, "r_t": 0.0})

## Jelajah Kampung: berkelahi dengan preman, dan mengambil bola dari tas. Kaki kiri di depan, kepalan melindungi muka.
const KUDA := {"py": -0.13, "pp": 7.0, "sp": 9.0, "pw": -26.0, "sw": -4.0, "hw": 26.0, "hp": -2.0, "L_x": 0.12, "L_z": 0.2, "L_w": 2.0, "R_x": -0.16, "R_z": -0.2, "R_w": 34.0, "R_p": 12.0,
	"l_h": 66.0, "l_a": 14.0, "l_e": 112.0, "l_t": 18.0, "r_h": 58.0, "r_a": 16.0, "r_e": 126.0, "r_t": 22.0}

static func _siap_pukul(t: float) -> Dictionary:
	var a := sin(TAU * t)
	var d := 0.5 - 0.5 * cos(TAU * t * 2.0)
	var k := KUDA.duplicate()
	for it in [["py", 0.03 * d], ["pr", 2.0 * a], ["sw", 3.0 * a], ["l_h", 5.0 * a], ["r_h", -4.0 * a], ["l_e", -8.0 * d], ["r_e", -5.0 * d], ["R_p", 6.0 * d], ["L_p", 5.0 * d]]:
		k[it[0]] = float(k.get(it[0], 0.0)) + it[1]
	return _isi(k)

static func _tangkis(t: float) -> Dictionary:
	var a := sin(TAU * t)
	return _isi(KUDA.merged({"py": -0.2 + 0.012 * a, "pp": 10.0, "sp": 20.0, "hp": 6.0, "pw": -12.0, "hw": 12.0, "l_h": 104.0 + 2.0 * a, "l_a": 4.0, "l_e": 138.0, "l_t": 30.0, "r_h": 104.0 - 2.0 * a, "r_a": 4.0, "r_e": 138.0, "r_t": 30.0}, true))

## Terduduk di tanah, kepala berputar-putar.
static func _pusing(t: float) -> Dictionary:
	return _isi(DUDUK.merged({"hr": 12.0 * sin(TAU * t), "hp": 10.0 + 9.0 * cos(TAU * t), "hw": 8.0 * sin(TAU * t + 0.6), "sr": 3.0 * sin(TAU * t)}, true))

const DUDUK := {"pp": -22.0, "sp": 22.0, "L_h": 84.0, "L_a": 16.0, "L_k": 62.0, "L_f": 6.0, "R_h": 72.0, "R_a": 20.0, "R_k": 34.0, "R_f": 10.0,
	"l_h": -30.0, "l_a": 26.0, "l_e": 10.0, "r_h": -34.0, "r_a": 30.0, "r_e": 14.0, "hp": 14.0, "air": 0.0}

## Sedotan di bibir: sudut lengannya dicari supaya gelas di genggaman (tas.gd GENGGAM) pas ke mulut.
static func _minum(t: float) -> Dictionary:
	var a := 0.5 + 0.5 * cos(TAU * t)
	return _isi({"sp": 3.0, "hp": 6.0, "r_h": 40.3 - 1.6 * a, "r_a": -5.9 + 1.0 * a, "r_e": 139.7 - 1.2 * a, "r_t": 41.7, "r_w": -24.5, "l_h": 6.0, "l_a": 12.0, "l_e": 26.0})

static func _klip_jelajah() -> Array:
	var kuda := KUDA
	return [
		{"nama": "siap_pukul", "durasi": 1.2, "ulang": true, "fungsi": _siap_pukul},
		{"nama": "tangkis", "durasi": 0.8, "ulang": true, "fungsi": _tangkis},
		# pukulan lurus tangan depan, lalu silang tangan belakang dengan pinggang ikut berputar
		{"nama": "jab", "durasi": 0.42, "kunci": _kunci([
			[0.0, {}], [0.07, {"pw": -34.0, "l_h": 58.0, "l_e": 124.0, "py": -0.15}],
			[0.15, {"pw": -8.0, "sw": 10.0, "hw": 8.0, "pz": 0.08, "py": -0.13, "sp": 12.0, "l_h": 90.0, "l_a": 2.0, "l_e": 6.0, "l_t": 0.0, "L_z": 0.28}],
			[0.24, {"l_e": 60.0, "l_h": 78.0}], [0.42, kuda]], kuda)},
		{"nama": "silang", "durasi": 0.58, "kunci": _kunci([
			[0.0, {}], [0.12, {"pw": -46.0, "sw": -14.0, "hw": 48.0, "py": -0.19, "r_h": 40.0, "r_a": 26.0, "r_e": 134.0, "R_p": 4.0}],
			[0.24, {"pw": 26.0, "sw": 18.0, "hw": -30.0, "pz": 0.13, "py": -0.14, "sp": 16.0, "pp": 10.0, "r_h": 92.0, "r_a": 0.0, "r_e": 5.0, "r_t": 0.0, "l_h": 50.0, "l_e": 128.0, "R_p": 44.0, "R_w": 4.0, "L_z": 0.3}],
			[0.36, {"pw": 18.0, "r_e": 56.0, "r_h": 74.0}], [0.58, kuda]], kuda)},
		# tendangan lurus ke perut
		{"nama": "dorong_kaki", "durasi": 0.8, "kunci": _kunci([
			[0.0, {}], [0.14, {"py": -0.1, "pp": 2.0, "R_x": -0.1, "R_y": 0.52, "R_z": 0.16, "R_p": -8.0, "R_w": 8.0, "pw": -4.0, "hw": 4.0, "l_h": 40.0, "l_a": 34.0, "l_e": 96.0, "r_h": 10.0, "r_a": 34.0, "r_e": 80.0}],
			[0.3, {"py": -0.07, "pz": 0.1, "pp": -20.0, "sp": 2.0, "hp": 12.0, "R_y": 0.74, "R_z": 0.86, "R_p": -14.0, "l_h": 24.0, "l_a": 48.0, "l_e": 60.0, "r_h": -26.0, "r_a": 40.0, "r_e": 40.0}],
			[0.42, {"R_y": 0.56, "R_z": 0.42, "pp": -8.0}], [0.6, {"R_y": 0.06, "R_z": 0.02, "pp": 6.0, "sp": 10.0, "hp": 0.0}], [0.8, kuda]], kuda)},
		# kena pukul: kepala tersentak, badan mundur setengah langkah
		{"nama": "kena", "durasi": 0.5, "kunci": _kunci([
			[0.0, {}], [0.07, {"pp": -8.0, "sp": -10.0, "hp": -26.0, "hw": 40.0, "hr": 14.0, "pz": -0.06, "l_h": 40.0, "r_h": 36.0, "l_a": 34.0, "r_a": 36.0, "l_e": 80.0, "r_e": 84.0}],
			[0.2, {"pp": -4.0, "sp": 4.0, "hp": -6.0, "R_z": -0.34, "py": -0.17}], [0.5, kuda]], kuda)},
		# tangkisan yang kena: badan terdorong tapi kepalan tetap di depan muka
		{"nama": "tahan", "durasi": 0.36, "kunci": _kunci([
			[0.0, {}], [0.06, {"pp": 0.0, "sp": 12.0, "pz": -0.07, "py": -0.24}], [0.36, {"pp": 10.0, "sp": 20.0, "pz": 0.0, "py": -0.2}]],
			KUDA.merged({"py": -0.2, "pp": 10.0, "sp": 20.0, "hp": 6.0, "pw": -12.0, "hw": 12.0, "l_h": 104.0, "l_a": 4.0, "l_e": 138.0, "l_t": 30.0, "r_h": 104.0, "r_a": 4.0, "r_e": 138.0, "r_t": 30.0}, true))},
		# kalah: terhuyung lalu terduduk
		{"nama": "roboh", "durasi": 1.1, "fk": true, "kunci": _kunci([
			[0.0, {"pp": -6.0, "sp": -8.0, "hp": -24.0, "L_h": 24.0, "L_k": 26.0, "R_h": -12.0, "R_k": 24.0, "l_h": 50.0, "l_a": 50.0, "l_e": 50.0, "r_h": 40.0, "r_a": 56.0, "r_e": 40.0}],
			[0.24, {"pp": -16.0, "sp": -4.0, "L_h": 46.0, "L_k": 60.0, "R_h": 26.0, "R_k": 74.0, "l_h": 70.0, "l_a": 64.0, "r_h": 64.0, "r_a": 66.0}],
			[0.52, DUDUK.merged({"pp": -34.0, "sp": 10.0, "hp": -10.0, "L_h": 96.0, "R_h": 88.0, "l_h": -10.0, "r_h": -14.0}, true)], [0.72, DUDUK.merged({"hp": 24.0, "sp": 28.0}, true)], [1.1, DUDUK]])},
		{"nama": "pusing", "durasi": 1.8, "ulang": true, "fk": true, "fungsi": _pusing},
		# tangan kanan meraih tas lewat bahu, bola dijatuhkan ke depan kaki
		{"nama": "ambil_tas", "durasi": 0.95, "kunci": _kunci([
			[0.0, {}], [0.24, {"sw": -14.0, "pw": -8.0, "hw": -24.0, "hp": 6.0, "sr": -4.0, "r_h": 158.0, "r_a": 34.0, "r_e": 138.0, "r_t": 20.0, "l_h": 30.0, "l_a": 10.0, "l_e": 78.0}],
			[0.4, {"r_e": 142.0, "r_h": 150.0, "sp": 2.0}],
			[0.62, {"sw": 8.0, "pw": 4.0, "hw": 0.0, "hp": 14.0, "sp": 16.0, "sr": 0.0, "py": -0.09, "r_h": 62.0, "r_a": 6.0, "r_e": 30.0, "l_h": 12.0, "l_e": 30.0}],
			[0.95, {"sw": 0.0, "pw": 0.0, "hp": 0.0, "sp": 6.0, "py": -0.05, "r_h": 8.0, "r_a": 14.0, "r_e": 25.0, "r_t": 10.0, "l_h": 8.0, "l_a": 14.0, "l_e": 25.0}]])},
		# kebalikannya: membungkuk memungut bola, lalu memasukkannya lewat bahu
		{"nama": "simpan_tas", "durasi": 1.05, "kunci": _kunci([
			[0.0, {}], [0.26, {"py": -0.24, "pp": 26.0, "sp": 30.0, "hp": 12.0, "sw": 8.0, "R_z": -0.1, "R_p": 18.0, "L_z": 0.14, "r_h": 58.0, "r_a": 4.0, "r_e": 8.0, "l_h": 30.0, "l_a": 16.0, "l_e": 40.0}],
			[0.46, {"py": -0.09, "pp": 6.0, "sp": 10.0, "hp": 4.0, "sw": -4.0, "r_h": 98.0, "r_a": 16.0, "r_e": 76.0}],
			[0.68, {"py": -0.04, "pp": 0.0, "sp": 4.0, "sw": -15.0, "pw": -8.0, "hw": -26.0, "r_h": 158.0, "r_a": 34.0, "r_e": 138.0, "r_t": 20.0, "l_h": 26.0, "l_e": 70.0}],
			[0.78, {"r_e": 143.0, "r_h": 152.0}],
			[1.05, {"sw": 0.0, "pw": 0.0, "hw": 0.0, "hp": 0.0, "sp": 4.0, "R_z": -0.04, "R_p": 0.0, "L_z": 0.04, "r_h": 8.0, "r_a": 14.0, "r_e": 25.0, "r_t": 10.0, "l_h": 8.0, "l_a": 14.0, "l_e": 25.0}]])},
		# setengah jongkok, tangan kanan sampai ke tanah, lalu berdiri sambil melihat barangnya
		{"nama": "pungut", "durasi": 0.95, "kunci": _kunci([
			[0.0, {}], [0.14, {"py": -0.12, "pp": 10.0, "sp": 14.0, "hp": 14.0, "r_h": 26.0, "r_a": 10.0, "r_e": 22.0}],
			[0.36, {"py": -0.40, "pp": 34.0, "sp": 32.0, "hp": 4.0, "sw": 10.0, "R_z": -0.16, "R_p": 34.0, "L_z": 0.16, "r_h": 66.0, "r_a": 2.0, "r_e": 6.0, "l_h": 34.0, "l_a": 18.0, "l_e": 52.0}],
			[0.46, {"py": -0.39, "r_h": 64.0, "r_e": 10.0}],
			[0.68, {"py": -0.10, "pp": 8.0, "sp": 10.0, "hp": 20.0, "sw": 2.0, "R_z": -0.06, "R_p": 6.0, "L_z": 0.06, "r_h": 34.0, "r_a": 8.0, "r_e": 84.0, "r_t": 10.0, "l_h": 14.0, "l_e": 32.0}],
			[0.95, {"py": -0.04, "pp": 0.0, "sp": 4.0, "sw": 0.0, "hp": 4.0, "R_z": -0.04, "R_p": 0.0, "L_z": 0.04, "r_h": 8.0, "r_a": 14.0, "r_e": 26.0, "r_t": 10.0, "l_h": 8.0, "l_a": 14.0, "l_e": 25.0}]])},
		# lapisan lengan: gelas di mulut, boleh sambil berjalan
		{"nama": "minum", "durasi": 0.9, "ulang": true, "fungsi": _minum},
		# menarik ujung kaus ke atas, lalu merapikannya
		{"nama": "ganti_baju", "durasi": 1.0, "kunci": _kunci([
			[0.0, {}], [0.2, {"py": -0.1, "pp": 6.0, "sp": 18.0, "hp": 18.0, "r_h": 26.0, "r_a": -6.0, "r_e": 74.0, "r_t": 44.0, "l_h": 26.0, "l_a": -6.0, "l_e": 74.0, "l_t": 44.0}],
			[0.42, {"py": 0.0, "pp": -4.0, "sp": -8.0, "hp": -6.0, "r_h": 142.0, "r_a": 20.0, "r_e": 96.0, "r_t": 20.0, "l_h": 142.0, "l_a": 20.0, "l_e": 96.0, "l_t": 20.0}],
			[0.62, {"py": -0.05, "pp": 2.0, "sp": 8.0, "hp": 14.0, "r_h": 34.0, "r_a": 10.0, "r_e": 88.0, "r_t": 30.0, "l_h": 34.0, "l_a": 10.0, "l_e": 88.0, "l_t": 30.0}],
			[0.76, {"r_h": 22.0, "r_e": 70.0, "l_h": 22.0, "l_e": 70.0}],
			[1.0, {"sp": 3.0, "hp": 0.0, "r_h": 8.0, "r_a": 14.0, "r_e": 25.0, "r_t": 10.0, "l_h": 8.0, "l_a": 14.0, "l_e": 25.0, "l_t": 10.0}]])},
		{"nama": "angguk", "durasi": 0.9, "kunci": _kunci([
			[0.0, {}], [0.16, {"hp": 17.0, "sp": 7.0}], [0.32, {"hp": -3.0, "sp": 3.0}], [0.48, {"hp": 13.0, "sp": 6.0}], [0.66, {"hp": 0.0}], [0.9, {"sp": 3.0}]])},
		{"nama": "geleng", "durasi": 1.0, "kunci": _kunci([
			[0.0, {}], [0.16, {"hw": 24.0, "hp": 5.0, "sr": 2.0, "r_h": 28.0, "r_a": 22.0, "r_e": 78.0, "r_t": -10.0}], [0.36, {"hw": -24.0, "sr": -2.0, "r_a": 32.0}],
			[0.56, {"hw": 18.0, "sr": 1.0, "r_a": 20.0}], [0.74, {"hw": -8.0}], [1.0, {"hw": 0.0, "hp": 0.0, "sr": 0.0, "r_h": 8.0, "r_a": 14.0, "r_e": 25.0, "r_t": 10.0}]])},
		# tangan orang mengobrol: satu telapak menjelaskan, dua telapak terbuka, tangan ke dada lalu ke lawan bicara
		{"nama": "obrol_a", "durasi": 1.9, "kunci": _kunci([
			[0.0, {}], [0.3, {"sp": 5.0, "hp": 4.0, "hr": 5.0, "sw": 5.0, "r_h": 36.0, "r_a": 20.0, "r_e": 84.0, "r_t": -24.0}],
			[0.52, {"r_h": 44.0, "r_e": 62.0, "hp": 9.0}], [0.74, {"r_h": 36.0, "r_e": 80.0, "hp": 2.0, "hr": -3.0}],
			[0.98, {"r_h": 46.0, "r_a": 30.0, "r_e": 58.0, "hp": 8.0, "sw": -3.0}], [1.3, {"r_h": 34.0, "r_a": 24.0, "r_e": 74.0, "hp": 0.0, "hr": 3.0}],
			[1.9, {"sp": 3.0, "hr": 0.0, "sw": 0.0, "r_h": 8.0, "r_a": 13.0, "r_e": 24.0, "r_t": 10.0}]])},
		{"nama": "obrol_b", "durasi": 1.8, "kunci": _kunci([
			[0.0, {}], [0.34, {"py": -0.02, "sp": 3.0, "hr": -7.0, "hp": -3.0, "r_h": 26.0, "r_a": 34.0, "r_e": 78.0, "r_t": -34.0, "l_h": 26.0, "l_a": 34.0, "l_e": 78.0, "l_t": -34.0}],
			[0.6, {"r_a": 42.0, "r_e": 68.0, "l_a": 42.0, "l_e": 68.0, "hr": -9.0}], [0.95, {"r_a": 36.0, "l_a": 36.0, "hr": 4.0, "hp": 6.0}],
			[1.8, {"sp": 3.0, "hr": 0.0, "hp": 0.0, "r_h": 8.0, "r_a": 13.0, "r_e": 24.0, "r_t": 10.0, "l_h": 8.0, "l_a": 13.0, "l_e": 24.0, "l_t": 10.0}]])},
		{"nama": "obrol_c", "durasi": 1.8, "kunci": _kunci([
			[0.0, {}], [0.3, {"sp": 5.0, "hp": 6.0, "l_h": 34.0, "l_a": 6.0, "l_e": 116.0, "l_t": 44.0}], [0.6, {"l_h": 32.0, "hp": 2.0}],
			[0.9, {"sw": 6.0, "hr": 4.0, "l_h": 50.0, "l_a": 16.0, "l_e": 44.0, "l_t": -12.0, "hp": 8.0}], [1.2, {"l_h": 44.0, "l_e": 54.0, "hp": 0.0}],
			[1.8, {"sp": 3.0, "sw": 0.0, "hr": 0.0, "l_h": 8.0, "l_a": 13.0, "l_e": 24.0, "l_t": 10.0}]])},
	]

func _klip() -> Array:
	return [
		{"nama": "diam", "durasi": 3.2, "ulang": true, "fungsi": _diam},
		{"nama": "injak", "durasi": 4.0, "ulang": true, "fungsi": _injak},
		{"nama": "pinggang", "durasi": 3.6, "ulang": true, "fungsi": _pinggang},
		{"nama": "siaga", "durasi": 1.6, "ulang": true, "fungsi": _siaga},
		{"nama": "kiper_siaga", "durasi": 3.2, "ulang": true, "fungsi": _kiper_siaga},
		{"nama": "jalan", "durasi": 0.8, "ulang": true, "fungsi": _jalan},
		{"nama": "lari", "durasi": 0.8, "ulang": true, "fungsi": _lari},
		{"nama": "sprint", "durasi": 0.8, "ulang": true, "fungsi": _sprint},
		{"nama": "giring", "durasi": 0.8, "ulang": true, "fungsi": _giring},
		{"nama": "mundur", "durasi": 0.8, "ulang": true, "fungsi": _mundur},
		{"nama": "geser_ki", "durasi": 0.8, "ulang": true, "fungsi": _geser.bind(1.0)},
		{"nama": "geser_ka", "durasi": 0.8, "ulang": true, "fungsi": _geser.bind(-1.0)},
		{"nama": "joget", "durasi": 1.6, "ulang": true, "fungsi": _joget},
		{"nama": "sorak", "durasi": 0.6, "ulang": true, "fungsi": _sorak},
		{"nama": "pesawat", "durasi": 1.6, "ulang": true, "fungsi": _pesawat},
		{"nama": "minta", "durasi": 0.7, "ulang": true, "fungsi": _minta},
		{"nama": "pegang", "durasi": 0.2, "ulang": true, "fungsi": _pegang},
		{"nama": "tembak", "kaki": "r", "durasi": 0.8, "kunci": _k_tembak()},
		{"nama": "oper", "kaki": "r", "durasi": 0.56, "kunci": _k_oper()},
		{"nama": "lambung", "kaki": "r", "durasi": 0.66, "kunci": _k_lambung()},
		{"nama": "rebut", "durasi": 0.64, "kunci": _k_rebut()},
		{"nama": "rebut_l", "durasi": 0.64, "kunci": _cermin(_k_rebut())},
		{"nama": "gocek_ki", "durasi": 0.44, "kunci": _k_gocek_geser(true)},
		{"nama": "gocek_ka", "durasi": 0.44, "kunci": _k_gocek_geser(false)},
		{"nama": "gunting_ki", "durasi": 0.54, "kunci": _k_gocek_gunting(true)},
		{"nama": "gunting_ka", "durasi": 0.54, "kunci": _k_gocek_gunting(false)},
		{"nama": "tarik", "durasi": 0.52, "kunci": _k_gocek_tarik()},
		{"nama": "elastico_ki", "durasi": 0.5, "kunci": _k_elastico(true)},
		{"nama": "elastico_ka", "durasi": 0.5, "kunci": _k_elastico(false)},
		{"nama": "putar_ki", "durasi": 0.68, "kunci": _k_putar(true)},
		{"nama": "putar_ka", "durasi": 0.68, "kunci": _k_putar(false)},
		{"nama": "pelangi", "durasi": 0.7, "kunci": _k_pelangi()},
		{"nama": "angkat", "durasi": 0.85, "kunci": _k_angkat()},
		{"nama": "juggling", "durasi": 2.7, "ulang": true, "kunci": _k_juggling()},
		{"nama": "salto", "durasi": 1.9, "kunci": _k_salto(), "fk": true},
		{"nama": "salto_gol", "durasi": 1.9, "kunci": _k_salto_gol(), "fk": true},
		{"nama": "sapu", "durasi": 1.2, "kunci": _k_sapu(), "fk": true},
		{"nama": "sapu_l", "durasi": 1.2, "kunci": _cermin(_k_sapu()), "fk": true},
		{"nama": "sandung", "durasi": 0.62, "kunci": _k_sandung()},
		{"nama": "kontrol", "durasi": 0.46, "kunci": _k_kontrol()},
		{"nama": "kontrol_l", "durasi": 0.46, "kunci": _cermin(_k_kontrol())},
		{"nama": "kontrol_sol", "durasi": 0.5, "kunci": _k_kontrol_sol()},
		{"nama": "kontrol_sol_l", "durasi": 0.5, "kunci": _cermin(_k_kontrol_sol())},
		{"nama": "kontrol_paha", "durasi": 0.52, "kunci": _k_kontrol_paha()},
		{"nama": "kontrol_paha_l", "durasi": 0.52, "kunci": _cermin(_k_kontrol_paha())},
		{"nama": "kontrol_dada", "durasi": 0.6, "kunci": _k_kontrol_dada()},
		{"nama": "terbang_ki", "durasi": 1.4, "kunci": _k_terbang(1.0), "fk": true},
		{"nama": "terbang_ka", "durasi": 1.4, "kunci": _k_terbang(-1.0), "fk": true},
		{"nama": "terbang_bawah_ki", "durasi": 1.4, "kunci": _k_terbang(1.0, "bawah"), "fk": true},
		{"nama": "terbang_bawah_ka", "durasi": 1.4, "kunci": _k_terbang(-1.0, "bawah"), "fk": true},
		{"nama": "terbang_atas_ki", "durasi": 1.4, "kunci": _k_terbang(1.0, "atas"), "fk": true},
		{"nama": "terbang_atas_ka", "durasi": 1.4, "kunci": _k_terbang(-1.0, "atas"), "fk": true},
		{"nama": "terbang_dekat_ki", "durasi": 1.4, "kunci": _k_terbang(1.0, "dekat"), "fk": true},
		{"nama": "terbang_dekat_ka", "durasi": 1.4, "kunci": _k_terbang(-1.0, "dekat"), "fk": true},
		{"nama": "tangkap", "durasi": 0.55, "kunci": _k_tangkap()},
		{"nama": "tangkap_bawah", "durasi": 0.8, "kunci": _k_tangkap_bawah()},
		{"nama": "tangkap_atas", "durasi": 0.76, "kunci": _k_tangkap_atas()},
		{"nama": "blok_kiper_ki", "durasi": 0.76, "kunci": _k_blok_kiper(1.0)},
		{"nama": "blok_kiper_ka", "durasi": 0.76, "kunci": _k_blok_kiper(-1.0)},
		{"nama": "loncat_siap", "durasi": 0.55, "kunci": _k_loncat_siap()},
		{"nama": "tepuk_sarung", "durasi": 1.0, "kunci": _k_tepuk_sarung()},
		{"nama": "atur_kawan", "durasi": 1.7, "kunci": _k_atur_kawan()},
		{"nama": "lempar", "durasi": 0.8, "kunci": _k_lempar()},
		{"nama": "lempar_atas", "durasi": 0.84, "kunci": _k_lempar_atas()},
		{"nama": "tinju", "durasi": 2.0, "kunci": _k_tinju()},
		{"nama": "kecewa", "durasi": 2.6, "kunci": _k_kecewa()},
	]
