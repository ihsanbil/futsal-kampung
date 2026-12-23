extends SceneTree
## Memindahkan gerak jari dari Handcraft (Kevin Ngo, MIT, https://github.com/kevintngo/handcraft) ke tangan pemain.
## Jalankan: godot --headless --path . -s tools/bake_tangan.gd -- /folder/hands.glb
##
## Arah tiap ruas jari dibaca di ruang telapak Handcraft, lalu ruas jari kita diarahkan sama. Sumbu tekuk jari kita
## didapat dari klip "kepal" di pemain.glb. Hasilnya assets/tangan.res: 15 putaran per bingkai untuk tiap tangan.

const OUT := "res://assets/tangan.res"
const FPS := 20.0
const AMBIL := ["Rest", "Resolve", "Gather", "Stretch", "Fidget", "Point", "Halt", "Beckon", "Wave", "Two", "Approve", "Fan", "Catch", "Cup", "Toss"]
const JARI := ["index", "middle", "ring", "pinky", "thumb"]

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if arg.is_empty() or doc.append_from_file(arg[0], st) != OK:
		push_error("Tulis lokasi hands.glb")
		quit(1)
		return
	var hc := doc.generate_scene(st, 60.0)
	var hap: AnimationPlayer = hc.find_children("*", "AnimationPlayer", true, false)[0]
	var kita: Node = load("res://assets/pemain.glb").instantiate()
	var sk: Skeleton3D = kita.find_children("*", "Skeleton3D", true, false)[0]
	var kap: AnimationPlayer = kita.find_children("*", "AnimationPlayer", true, false)[0]
	var kepal := {}
	var ka := kap.get_animation("kepal")
	for t in ka.get_track_count():
		kepal[String(ka.track_get_path(t).get_concatenated_subnames())] = ka.track_get_key_value(t, 0)
	var klip := {}
	for sisi in ["l", "r"]:
		var hs: Skeleton3D
		for s in hc.find_children("*", "Skeleton3D", true, false):
			if s.find_bone("index_01_" + sisi) >= 0:
				hs = s
		var K := _kita(sk, kepal, sisi)
		var H := _handcraft(hs, sisi)
		for n in AMBIL:
			var a := hap.get_animation("%s_%s" % [n, sisi])
			var jml := int(round(a.length * FPS)) + 1
			var isi := PackedFloat32Array()
			var lalu := []
			for f in jml:
				var q := _pindah(a, minf(f / FPS, a.length), hs, H, K, sisi)
				for i in 15:
					if lalu.size() > 0 and lalu[i].dot(q[i]) < 0.0:
						q[i] = -q[i]
					isi.append_array([q[i].x, q[i].y, q[i].z, q[i].w])
				lalu = q
			if not klip.has(n):
				klip[n] = {}
			klip[n][sisi] = isi
	var r := Resource.new()
	r.set_meta("fps", FPS)
	r.set_meta("klip", klip)
	var err := ResourceSaver.save(r, OUT, ResourceSaver.FLAG_COMPRESS)
	print("TANGAN: ", klip.size(), " gerak, simpan ", error_string(err))
	hc.free()
	kita.free()
	quit(0 if err == OK else 1)

## Kerangka telapak: x ke ujung jari, y ke arah jempol, z tegak lurus telapak.
static func _telapak(pangkal: Dictionary) -> Basis:
	var x: Vector3 = ((pangkal["index"] + pangkal["middle"] + pangkal["ring"] + pangkal["pinky"]) * 0.25).normalized()
	var y: Vector3 = pangkal["index"] - pangkal["pinky"]
	y = (y - x * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))

func _kita(sk: Skeleton3D, kepal: Dictionary, sisi: String) -> Dictionary:
	var hand := sk.get_bone_global_rest(sk.find_bone("hand_" + sisi))
	var pangkal := {}
	var ruas := {}
	var diam := {}
	for j in JARI:
		pangkal[j] = hand.affine_inverse() * sk.get_bone_global_rest(sk.find_bone(j + "_01_" + sisi)).origin
		for k in 3:
			var b := "%s_%02d_%s" % [j, k + 1, sisi]
			var i := sk.find_bone(b)
			var anak := "%s_%02d_%s" % [j, k + 2, sisi] if k < 2 else "%s_04_leaf_%s" % [j, sisi]
			var arah := sk.get_bone_rest(sk.find_bone(anak)).origin.normalized()
			# sumbu tekuk: putaran dari istirahat ke mengepal, di ruang ruas itu sendiri
			var dq: Quaternion = sk.get_bone_rest(i).basis.get_rotation_quaternion().inverse() * kepal[b]
			if dq.w < 0.0:
				dq = -dq
			var tekuk := Vector3(dq.x, dq.y, dq.z).normalized()
			tekuk = (tekuk - arah * arah.dot(tekuk)).normalized()
			ruas["%s%d" % [j, k]] = Basis(arah, tekuk, arah.cross(tekuk))
			diam["%s%d" % [j, k]] = (hand.basis.inverse() * sk.get_bone_global_rest(i).basis).orthonormalized()
	return {"telapak": _telapak(pangkal), "ruas": ruas, "diam": diam}

func _handcraft(hs: Skeleton3D, sisi: String) -> Dictionary:
	var pangkal := {}
	for j in JARI:
		pangkal[j] = hs.get_bone_rest(hs.find_bone("%s_01_%s" % [j, sisi])).origin
	return {"telapak": _telapak(pangkal)}

func _pindah(a: Animation, t: float, hs: Skeleton3D, H: Dictionary, K: Dictionary, sisi: String) -> Array:
	var ke: Basis = K["telapak"] * (H["telapak"] as Basis).inverse()
	var out := []
	for j in JARI:
		var hg := Basis.IDENTITY
		var h0 := Basis.IDENTITY
		var kg := Basis.IDENTITY
		for k in 3:
			var b := "%s_%02d_%s" % [j, k + 1, sisi]
			var q := hs.get_bone_rest(hs.find_bone(b)).basis.get_rotation_quaternion()
			h0 = h0 * Basis(q)
			for tr in a.get_track_count():
				if a.track_get_type(tr) == Animation.TYPE_ROTATION_3D and String(a.track_get_path(tr).get_concatenated_subnames()) == b:
					q = a.rotation_track_interpolate(tr, t)
			hg = hg * Basis(q)
			# di Handcraft jari menekuk pada sumbu y ruasnya: kiri ke arah -y, kanan +y
			var g := ke * hg
			var x := g.x.normalized()
			var s := (-g.y if sisi == "l" else g.y).normalized()
			var nama := "%s%d" % [j, k]
			var tuju := Basis(x, s, x.cross(s)) * (K["ruas"][nama] as Basis).inverse()
			if j == "thumb":
				# jempol: searahkan dulu tanpa memuntir, lalu ikuti putarannya
				var d: Basis = K["diam"][nama]
				var lurus := Basis(Quaternion((d * (K["ruas"][nama] as Basis).x).normalized(), (ke * h0.x).normalized()))
				tuju = ke * hg * h0.inverse() * ke.inverse() * lurus * d
			out.append((kg.inverse() * tuju).orthonormalized().get_rotation_quaternion())
			kg = tuju
	return out
