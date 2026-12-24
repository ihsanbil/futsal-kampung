extends CharacterBody3D
## Satu pemain: badan, seragam, gerak, stamina, dan lapisan gerakan.
##
## Kaki dan badan digerakkan klip di assets/gerakan.res (dibuat tools/bake_gerakan.gd):
##  - langkah: ruang campur 2D menurut kecepatan maju dan samping terhadap arah badan, jadi pemain
##    bisa mundur dan bergeser sambil tetap menghadap bola
##  - aksi: dua slot bergantian supaya aksi baru melebur dari aksi sebelumnya
##  - di atas semuanya kepala dan bahu mengikuti bola (lirik.gd)

const MODEL := preload("res://assets/pemain.glb")
const GERAKAN := preload("res://assets/gerakan.res")
const FONT := preload("res://assets/font/BowlbyOne-Regular.ttf")
const Efek = preload("res://scripts/fx.gd")
const Lembut = preload("res://scripts/lembut.gd")
const Rupa = preload("res://scripts/rupa.gd")
const Lirik = preload("res://scripts/lirik.gd")
const Raih = preload("res://scripts/raih.gd")
const Tangan = preload("res://scripts/tangan.gd")
const Padan = preload("res://scripts/padan.gd")

const LAMA_GOCEK := {"geser": 0.38, "gunting": 0.48, "tarik": 0.46, "elastico": 0.44, "putar": 0.62, "pelangi": 1.3, "cungkil": 0.95}
# jalur bola yang mengikuti klip: [detik, kiri, tinggi, maju, lengkung]. lengkung = puncak di atas garis lurus dari
# titik sebelumnya; untuk bola bebas besarnya 1,225 x lama x lama. Titik kena dicetak tools/bake_gerakan.gd.
const LINTAS := {
	"angkat": [[0.0, -0.09, 0.105, 0.44, 0.0], [0.17, -0.08, 0.105, 0.20, 0.0], [0.26, -0.09, 0.12, 0.27, 0.0], [0.37, -0.10, 0.40, 0.44, 0.0], [0.85, -0.09, 0.50, 0.45, 0.29]],
	"juggling": [[0.0, -0.09, 0.50, 0.45, 0.0], [0.6, 0.09, 0.50, 0.45, 0.44], [1.2, -0.10, 1.13, 0.33, 0.44], [1.95, 0.0, 1.93, 0.15, 0.69], [2.7, -0.09, 0.50, 0.45, 0.69]],
	"salto": [[0.66, -0.19, 1.92, -0.48, 0.0]],
	"pelangi": [[0.0, -0.06, 0.105, 0.42, 0.0], [0.14, 0.0, 0.105, 0.06, 0.0], [0.27, 0.06, 0.24, -0.16, 0.0], [0.39, 0.08, 0.66, -0.50, 0.0], [1.3, -0.05, 0.13, 0.50, 1.75]],
	"cungkil": [[0.95, -0.05, 0.13, 0.50, 1.3]],
}
const Gaya = preload("res://scripts/gaya.gd")
const LENGAN := ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

# aksi: [klip, skala waktu, kekakuan pegas saat masuk (lembut.gd), lebur keluar, berapa detik badan terkunci]
const AKSI := {
	"tembak": ["tembak", 1.0, 26.0, 0.22, 0.34], "oper": ["oper", 1.0, 26.0, 0.18, 0.2], "lambung": ["lambung", 1.0, 26.0, 0.2, 0.26],
	"rebut": ["rebut", 1.0, 22.0, 0.2, 0.0], "sapu": ["sapu", 1.0, 20.0, 0.2, 0.0], "sandung": ["sandung", 1.0, 20.0, 0.2, 0.0],
	"gocek_ki": ["gocek_ki", 1.0, 24.0, 0.14, 0.0], "gocek_ka": ["gocek_ka", 1.0, 24.0, 0.14, 0.0],
	"gunting_ki": ["gunting_ki", 1.0, 22.0, 0.14, 0.0], "gunting_ka": ["gunting_ka", 1.0, 22.0, 0.14, 0.0], "tarik": ["tarik", 1.0, 22.0, 0.16, 0.0],
	"elastico_ki": ["elastico_ki", 1.0, 24.0, 0.14, 0.0], "elastico_ka": ["elastico_ka", 1.0, 24.0, 0.14, 0.0],
	"putar_ki": ["putar_ki", 1.0, 22.0, 0.14, 0.0], "putar_ka": ["putar_ka", 1.0, 22.0, 0.14, 0.0], "pelangi": ["pelangi", 1.0, 24.0, 0.2, 0.0],
	"angkat": ["angkat", 1.0, 20.0, 0.2, 0.85], "juggling": ["juggling", 1.0, 24.0, 0.22, 60.0], "cungkil": ["lambung", 1.0, 24.0, 0.2, 0.0],
	"salto": ["salto", 1.0, 22.0, 0.25, 1.7], "salto_gol": ["salto_gol", 1.0, 12.0, 0.35, 1.9],
	"kontrol": ["kontrol", 1.0, 20.0, 0.14, 0.0], "terbang_ki": ["terbang_ki", 1.0, 26.0, 0.25, 0.0], "terbang_ka": ["terbang_ka", 1.0, 26.0, 0.25, 0.0],
	"tangkap": ["tangkap", 1.0, 24.0, 0.2, 0.3], "lempar": ["lempar", 1.0, 16.0, 0.25, 0.5],
	"tinju": ["tinju", 1.0, 12.0, 0.35, 2.0], "kecewa": ["kecewa", 1.0, 7.0, 0.5, 2.6],
	"tumit_oper": ["tumit_oper", 1.0, 26.0, 0.18, 0.2], "rabona_ki": ["rabona_ki", 1.0, 24.0, 0.2, 0.36], "rabona_ka": ["rabona_ka", 1.0, 24.0, 0.2, 0.36],
	"buta_ki": ["buta_ki", 1.0, 26.0, 0.18, 0.2], "buta_ka": ["buta_ka", 1.0, 26.0, 0.18, 0.2],
	"bahu_ki": ["bahu_ki", 1.0, 24.0, 0.18, 0.0], "bahu_ka": ["bahu_ka", 1.0, 24.0, 0.18, 0.0], "blok": ["blok", 1.0, 24.0, 0.2, 0.0],
	"intersep": ["intersep", 1.0, 22.0, 0.25, 1.2], "jatuh": ["jatuh", 1.0, 18.0, 0.25, 1.2],
	"lutut": ["lutut", 1.0, 14.0, 0.35, 2.5], "ejek": ["ejek", 1.0, 12.0, 0.3, 2.6], "pukul": ["pukul", 1.0, 14.0, 0.35, 2.2], "samba": ["samba", 1.0, 11.0, 0.35, 3.0],
	"joget": ["joget", 1.0, 9.0, 0.4, 3.0], "bangga": ["bangga", 1.0, 12.0, 0.35, 2.6], "lambai": ["lambai", 1.0, 12.0, 0.35, 2.8], "sorak": ["sorak", 1.0, 12.0, 0.3, 1.6],
}

var team := 0
var boneka := false        # tablet tamu: gerak datang dari tuan rumah, lihat ikut()
var role := 0
var number := 10
var nama := ""
var selebrasi := ""        # pilihan di Tim saya; kosong berarti acak
var game = null
var facing := Vector3(1, 0, 0)
var move_dir := Vector3.ZERO
var sprinting := false
var hadap = null          # Vector3: tetap menghadap titik ini sambil bergerak (bertahan, kiper)
var stamina := 1.0
var kick_cool := 0.0
var tackle_cool := 0.0
var stun := 0.0
var slide_t := 0.0
var hold_t := 0.0
var action_t := 0.0
var aksi_nama := ""
var _buta_t := 0.0         # umpan tanpa melihat: kepala jangan ikut bola
var terkam_t := 0.0        # melompat memotong operan
var terkam_v := Vector3.ZERO
var lutut_t := 0.0         # meluncur dengan lutut saat merayakan
var action_salto := 0.0    # badan sedang di udara: telapak jangan dikunci ke lantai
var dive_t := 0.0
var dive_side := 0.0
var dive_laju := 4.7
var rebut_t := 0.0        # kaki sedang menjulur merebut bola
var kebal_t := 0.0        # baru menguasai bola, belum bisa direbut
var gocek_t := 0.0        # sedang mengocek: gerak badan dan bola ditentukan gocekannya
var gocek_cool := 0.0
var ledak_t := 0.0        # sesaat sesudah gocekan: melesat
var gocek_jenis := ""
var gocek_maju := Vector3.ZERO
var gocek_sisi := Vector3.ZERO
var _gocek_v := 0.0
var _gocek_yaw := 0.0
var rantai := 0           # berapa gocekan beruntun; ketukan berikutnya memakai gaya berikutnya
var rantai_t := 0.0       # selama ini ketukan berikutnya masih menyambung
var lintas := ""          # bola sedang di udara mengikuti jalur: angkat, juggling, salto
var lintas_t := 0.0
var mau_juggling := false # tombol gocek masih ditahan
var sentuhan := 0         # sentuhan juggling tanpa jatuh
var tembok := Vector3.ZERO    # titik papan pinggir untuk Wall Beat
var _lintas_awal := Vector3.ZERO
var _lintas_ke := Vector3.ZERO
var siap := false         # sedang mengayun kaki, bola belum lepas
var arah_tendang := Vector3.ZERO
var tunggu := false       # sudah di posisi, jangan bergeser untuk selisih kecil
var arah_ai := Vector3.ZERO
var pikir_t := 0.0        # giliran berpikir komputer, beda tiap pemain
const LAJU := 5.3
const PUTAR_ORANG := 10.0                  # radian per detik
const PUTAR_NPC := 7.0
const HALUS_NIAT := 5.0                   # per detik
const HALUS_KEJAR := 9.0
const LAJU_LARI := 7.3
var base_speed := LAJU
var _mau := Vector3.ZERO
var _dimainkan := false
var mengintai := false                    # bergeser sambil melihat bola
var sprint_speed := LAJU_LARI
var data := {}             # isi daftar tim: kemampuan, posisi, wajah
var no_skuad := 0          # urutan di daftar sepuluh pemain
var model: Node3D
var anim: AnimationPlayer
var tree: AnimationTree
var lirik = null
var lembut = null
var tangan = null
var raih = null
var _ayun_t := 0.0         # detik sampai kaki mengenai bola
var tampak := true         # terlihat kamera, diisi match.gd
var jauh := 10.0           # jarak dari kamera
var _tunda := 0.0
var _setelan := {}         # nilai pohon gerakan terakhir, supaya yang tidak berubah tidak dikirim ulang
var _rupa = null
var gait_phase := 0.0
var padan := Padan.new()
var _niat := Vector3.ZERO  # kecepatan yang dituju, dan arah badan yang dituju
var _niat_arah := Vector3.ZERO
var _hadap_ada := false
var lapis_lengan := ""     # "pesawat" atau "pegang" atau kosong
var tegang := 0.0          # 0 santai, 1 kuda-kuda
var _bt: AnimationNodeBlendTree
var _slot := 0
var _slot_t := [0.0, 0.0]
var _lapis_w := 0.0
var _tegang_w := 0.0
var _dust_t := 0.0
var _yaw_rate := 0.0
var _accel := Vector3.ZERO
var _lean := Vector2.ZERO
var _lean_v := Vector2.ZERO
var kit := {}                 # seragam dan benih, untuk fotonya di papan pemain
var benih := 0
var _nomor_l: Label3D
var _nama_l: Label3D

# ------------------------------------------------------------------ penampilan
## Seragam, warna kulit, rambut, sepatu, kepalan tangan, dan proporsi badan.
static func dandani(root: Node, w: Dictionary, benih := 0) -> void:
	Rupa.dandani(root, w, benih)
	tulisi(root, w)
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	# jari setengah menggenggam; tidak pernah disentuh klip gerakan
	var ap := find_anim(root)
	if ap != null and ap.has_animation("kepal"):
		var a := ap.get_animation("kepal")
		for t in a.get_track_count():
			var b := sk.find_bone(a.track_get_path(t).get_concatenated_subnames())
			if b >= 0:
				sk.set_bone_pose_rotation(b, a.track_get_key_value(t, 0))
	# kepala sedikit lebih besar supaya terbaca dari kamera jauh
	for it in [["Head", 1.06]]:
		sk.set_bone_pose_scale(sk.find_bone(it[0]), Vector3.ONE * float(it[1]))
	(root as Node3D).scale = Vector3.ONE * (0.97 + 0.015 * float((benih * 7) % 5))

## Pasang gerakan pada model untuk dipakai di menu: putar satu klip berulang.
static func pasang_gerakan(root: Node) -> AnimationPlayer:
	var ap := find_anim(root)
	if ap != null and not ap.has_animation_library("g"):
		ap.add_animation_library("g", GERAKAN)
	return ap

static func find_anim(root: Node) -> AnimationPlayer:
	var list := root.find_children("*", "AnimationPlayer", true, false)
	if list.size() > 0:
		return list[0] as AnimationPlayer
	return null

## Tempat tulisan di punggung dan dada; ikut tulang dada.
static func _papan_dada(sk: Skeleton3D) -> BoneAttachment3D:
	var at: BoneAttachment3D = sk.get_node_or_null("Punggung")
	if at == null:
		at = BoneAttachment3D.new()
		at.name = "Punggung"
		sk.add_child(at)
		at.bone_name = "spine_03"
	return at

const HURUF := [preload("res://assets/font/BowlbyOne-Regular.ttf"), preload("res://assets/font/barlow-semi-condensed-latin-800-italic.woff2"), preload("res://assets/font/barlow-latin-700-normal.woff2")]

## Nomor dan nama di punggung, logo dan tulisan di dada. Dipanggil ulang tiap kali dandanannya berganti.
static func tulisi(root: Node, w: Dictionary) -> void:
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var at := _papan_dada(sk)
	var gelap: bool = (w.get("Jersey", Color.RED) as Color).get_luminance() < 0.55
	var h: int = clampi(int(w.get("Huruf", 0)), 0, 2)
	for it in [["Nomor", 1.27, 0.2], ["Nama", 1.41, 0.062]]:
		var l := at.get_node_or_null(it[0]) as Label3D
		if l == null:
			l = _tulisan(sk, it[1], it[2])
			l.name = it[0]
		l.font = HURUF[h]
		l.pixel_size = it[2] / 64.0 * (1.0 if h == 0 else 1.22)
		l.outline_size = 10 if h != 2 else 16
		l.modulate = Color.WHITE if gelap else Color("1d1a2b")
		l.outline_modulate = Color("1d1a2b") if gelap else Color.WHITE
		if h == 1:
			l.outline_modulate = w.get("Aksen", l.outline_modulate)
		if w.has("Nomor"):
			l.text = (str(int(w["Nomor"])) if int(w["Nomor"]) > 0 else "") if it[0] == "Nomor" else String(w.get("Nama", "")).to_upper()
	# dada: badan gempal dan ramping sedikit berbeda tebalnya
	var maju: float = [0.0, 0.016, 0.010][clampi(int((w.get("Tampil", {}) as Dictionary).get("badan", 0)), 0, 2)]
	var balik_ := sk.get_bone_global_rest(sk.find_bone("spine_03")).affine_inverse()
	var teks := String(w.get("Teks", ""))
	var lt := at.get_node_or_null("Teks") as Label3D
	if teks != "" and lt == null:
		lt = _tulisan(sk, 1.3, 0.05)
		lt.name = "Teks"
	if lt != null:
		lt.visible = teks != ""
		lt.font = HURUF[1 if h == 1 else 2]
		lt.text = teks.to_upper()
		lt.outline_size = 8
		lt.outline_modulate = Color(w.get("Jersey", Color.RED), 0.8)
		lt.modulate = Color.WHITE if gelap else Color("1d1a2b")
		lt.pixel_size = minf(0.052, 0.27 / maxf(1.0, teks.length() * 0.62)) / 64.0
		lt.visibility_range_end = 16.0
		lt.transform = balik_ * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-3.0)), Vector3(0, 1.265, 0.176 + maju))
	var logo: Dictionary = w.get("Logo", {})
	var ls := at.get_node_or_null("Logo") as Sprite3D
	if not logo.is_empty() and ls == null:
		ls = Sprite3D.new()
		ls.name = "Logo"
		ls.pixel_size = 0.078 / 128.0
		ls.double_sided = false
		ls.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		ls.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ls.visibility_range_end = 16.0
		at.add_child(ls)
	if ls != null:
		ls.visible = not logo.is_empty()
		if ls.visible:
			ls.texture = preload("res://scripts/logo.gd").gambar(logo)
		ls.transform = balik_ * Transform3D(Basis(Vector3.UP, deg_to_rad(10.0)) * Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0.078, 1.385, 0.166 + maju))

static func _tulisan(sk: Skeleton3D, y: float, ukuran: float) -> Label3D:
	var at := _papan_dada(sk)
	var l := Label3D.new()
	l.font = FONT
	l.font_size = 64
	l.pixel_size = ukuran / 64.0
	l.outline_size = 10
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var target := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Vector3(0, y, -0.126))
	at.add_child(l)
	l.transform = sk.get_bone_global_rest(sk.find_bone("spine_03")).affine_inverse() * target
	return l

func setup(g, t: int, r: int, colors: Dictionary, benih_ := 0) -> void:
	game = g
	team = t
	role = r
	number = [1, 4, 7, 11, 10][r]
	model = MODEL.instantiate()
	add_child(model)
	kit = colors
	benih = benih_
	dandani(model, colors, benih)
	_rupa = model.get_node("Rupa")
	model.rotation.y = PI
	anim = pasang_gerakan(model)
	gait_phase = fposmod(benih * 0.37, 1.0)
	Padan.siapkan(GERAKAN.get_animation("bebas"))
	padan.f = fposmod(benih * 37.0, 90.0)
	pikir_t = 0.03 * (benih % 8)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	_nomor_l = sk.get_node("Punggung/Nomor")
	_nama_l = sk.get_node("Punggung/Nama")
	lembut = Lembut.new()
	sk.add_child(lembut)
	lirik = Lirik.new()
	sk.add_child(lirik)
	raih = Raih.new()
	raih.pemain = self
	sk.add_child(raih)
	tangan = Tangan.new(sk, benih)
	_build_tree()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	collision_layer = 2
	collision_mask = 2

## Badan yang sama dipakai pemain pengganti: wajah, rambut, dan perlengkapannya berganti.
func ganti_orang(tampil: Dictionary, benih_: int) -> void:
	kit = kit.duplicate()
	kit["Tampil"] = tampil
	benih = benih_
	stamina = 1.0
	dandani(model, kit, benih)
	lembut.mulai_ulang()

func set_nama(n: String, no: int) -> void:
	nama = n
	number = no
	_nomor_l.text = str(no)
	_nama_l.text = n.to_upper()

# ------------------------------------------------------------------ pohon gerakan
static func _klip(n: String) -> AnimationNodeAnimation:
	var an := AnimationNodeAnimation.new()
	an.animation = "g/" + n
	return an

func _build_tree() -> void:
	if anim == null:
		return
	tree = AnimationTree.new()
	tree.root_node = NodePath("..")
	model.add_child(tree)
	tree.add_animation_library("g", GERAKAN)
	_bt = AnimationNodeBlendTree.new()
	_bt.add_node("bebas", _klip("bebas"))
	_bt.add_node("t_bebas", AnimationNodeTimeSeek.new())
	_bt.connect_node("t_bebas", 0, "bebas")
	var badan := "t_bebas"
	if role == 0:      # kiper: kaki dan badan dari rekaman, tangan siap menangkap
		var tk := AnimationNodeBlend2.new()
		tk.filter_enabled = true
		for b in LENGAN:
			tk.set_filter_path(NodePath("Rig/Skeleton3D:" + b), true)
		_bt.add_node("siaga", _klip("kiper_siaga"))
		_bt.add_node("tangan_kiper", tk)
		_bt.connect_node("tangan_kiper", 0, badan)
		_bt.connect_node("tangan_kiper", 1, "siaga")
		badan = "tangan_kiper"
	var lapis := AnimationNodeBlend2.new()
	lapis.filter_enabled = true
	for b in LENGAN:
		lapis.set_filter_path(NodePath("Rig/Skeleton3D:" + b), true)
	_bt.add_node("lapis_klip", _klip("pesawat"))
	_bt.add_node("lapis", lapis)
	_bt.connect_node("lapis", 0, badan)
	_bt.connect_node("lapis", 1, "lapis_klip")
	var prev := "lapis"
	for i in 2:
		_bt.add_node("aksi_klip%d" % i, _klip("oper"))
		_bt.add_node("aksi_ts%d" % i, AnimationNodeTimeScale.new())
		_bt.add_node("aksi%d" % i, AnimationNodeOneShot.new())
		_bt.connect_node("aksi_ts%d" % i, 0, "aksi_klip%d" % i)
		_bt.connect_node("aksi%d" % i, 0, prev)
		_bt.connect_node("aksi%d" % i, 1, "aksi_ts%d" % i)
		prev = "aksi%d" % i
	_bt.connect_node("output", 0, prev)
	tree.tree_root = _bt
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true

## Mainkan satu aksi. Mengembalikan lama badan terkunci.
func aksi(n: String, lama := -1.0, skala := 1.0) -> void:
	if tree == null or not AKSI.has(n):
		return
	if Mabar.siaran and game != null:
		Mabar.kabar("aksi", [game.players.find(self), n, lama, skala])
	var d: Array = AKSI[n]
	_slot = 1 - _slot
	var os: AnimationNodeOneShot = _bt.get_node("aksi%d" % _slot)
	os.fadein_time = 0.0      # peralihan masuk ditangani lembut.gd
	os.fadeout_time = d[3]
	(_bt.get_node("aksi_klip%d" % _slot) as AnimationNodeAnimation).animation = "g/" + String(d[0])
	tree.set("parameters/aksi_ts%d/scale" % _slot, float(d[1]) * skala)
	tree.set("parameters/aksi%d/request" % _slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	tree.set("parameters/aksi%d/request" % (1 - _slot), AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	lembut.picu(float(d[2]))
	tangan.mulai(n, float(d[1]) * skala)
	var kunci: float = lama if lama > 0.0 else float(d[4]) / skala
	action_t = kunci
	aksi_nama = n
	action_salto = {"salto": 1.5, "salto_gol": 1.5, "intersep": 1.25, "jatuh": 1.25, "lutut": 2.4}.get(n, 0.0)
	_buta_t = 0.45 if n.begins_with("buta") else 0.0
	# klip berulang (joget, sorak) harus dihentikan sendiri
	_slot_t[_slot] = kunci if GERAKAN.get_animation(d[0]).loop_mode != Animation.LOOP_NONE else 0.0
	_slot_t[1 - _slot] = 0.0

func hentikan_aksi() -> void:
	if tree == null:
		return
	if Mabar.siaran and game != null:
		Mabar.kabar("henti", [game.players.find(self)])
	for i in 2:
		tree.set("parameters/aksi%d/request" % i, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		_slot_t[i] = 0.0
	lembut.picu(12.0)
	tangan.selesai()
	action_t = 0.0

# ------------------------------------------------------------------ arah badan
func face_dir(d: Vector3) -> void:
	d.y = 0
	if d.length() > 0.01:
		facing = d.normalized()
		rotation.y = atan2(-facing.x, -facing.z)
		_yaw_rate = 0.0

## Pindah seketika (awal babak, latihan) tanpa jejak gerak di antara dua bingkai.
func taruh(p: Vector3, arah := Vector3.ZERO) -> void:
	global_position = p
	velocity = Vector3.ZERO
	move_dir = Vector3.ZERO
	_accel = Vector3.ZERO
	stun = 0.0
	slide_t = 0.0
	dive_t = 0.0
	terkam_t = 0.0
	lutut_t = 0.0
	siap = false
	rebut_t = 0.0
	gocek_t = 0.0
	ledak_t = 0.0
	lintas = ""
	mau_juggling = false
	hadap = null
	if arah.length() > 0.01:
		face_dir(arah)
	hentikan_aksi()
	if lembut != null:
		lembut.mulai_ulang()
	reset_physics_interpolation()

func face_toward(p: Vector3) -> void:
	hadap = p

func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func kiri() -> Vector3:
	return Vector3(facing.z, 0, -facing.x)

## Putar badan dengan kecepatan putar yang naik turun halus, bukan langsung penuh.
func _turn_toward(d: Vector3, dt: float, rate: float) -> float:
	var diff := wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI)
	var want := clampf(diff * (11.0 if _dimainkan or role == 0 else 7.0), -rate, rate)
	_yaw_rate = lerpf(_yaw_rate, want, 1.0 - exp(-dt * (22.0 if _dimainkan or role == 0 else 13.0)))
	var step := _yaw_rate * dt
	if absf(step) > absf(diff) and step * diff > 0.0:
		step = diff
	rotation.y += step
	facing = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	return diff

## Melompat memotong operan di titik itu, t detik lagi.
func terkam(titik: Vector3, t: float) -> void:
	var d := titik - global_position
	d.y = 0
	terkam_t = 0.42
	terkam_v = d.normalized() * clampf((d.length() - 0.75) / maxf(t, 0.12), 2.0, 6.0)
	stun = 1.25
	tackle_cool = 1.8
	aksi("intersep")

func luncur_lutut() -> void:
	lutut_t = 1.1
	aksi("lutut")

func luncur() -> void:
	slide_t = 0.55
	aksi("sapu")

## Gocekan. geser: bola dipindah ke sisi itu; gunting: kaki melingkari bola, badan menipu ke sisi
## sebaliknya; tarik: bola diinjak lalu dibawa berbalik.
func gocek(jenis: String, maju: Vector3, sisi: Vector3) -> void:
	gocek_jenis = jenis
	gocek_maju = maju
	gocek_sisi = sisi
	gocek_t = lama_gocek(jenis)
	gocek_cool = 1.0
	_gocek_v = maxf(0.0, velocity.dot(maju))
	var ke_kiri: bool = sisi.dot(Vector3(maju.z, 0, -maju.x)) > 0.0
	match jenis:
		"geser":
			aksi("gocek_ki" if ke_kiri else "gocek_ka")
		"gunting":
			aksi("gunting_ki" if ke_kiri else "gunting_ka")
		"elastico":
			aksi("elastico_ki" if ke_kiri else "elastico_ka")
		"putar":
			aksi("putar_ki" if ke_kiri else "putar_ka")
		"tarik", "pelangi", "cungkil":
			aksi(jenis)
		_:
			aksi(jenis + ("_ki" if ke_kiri else "_ka"))
	_gocek_yaw = rotation.y
	lintas = ""
	_lintas_awal = game.ball.global_position
	rantai = rantai + 1 if rantai_t > 0.0 else 1
	rantai_t = gocek_t + 0.7

func _fase_gocek() -> float:
	return 1.0 - gocek_t / lama_gocek(gocek_jenis)

static func lama_gocek(j: String) -> float:
	return LAMA_GOCEK[j] if LAMA_GOCEK.has(j) else float(Gaya.DAFTAR[j]["lama"])

func _laju_gocek() -> Vector3:
	var u := _fase_gocek()
	if not LAMA_GOCEK.has(gocek_jenis):
		var l := Gaya.laju(gocek_jenis, u)
		return gocek_maju * lerpf(_gocek_v, l.x, smoothstep(0.0, 0.35, u)) + gocek_sisi * l.y
	match gocek_jenis:
		"geser":
			return gocek_maju * lerpf(maxf(_gocek_v * 0.7, 1.0), 4.2, u) + gocek_sisi * 5.4 * sin(PI * minf(u * 1.15, 1.0))
		"gunting":
			return gocek_maju * lerpf(maxf(_gocek_v * 0.45, 0.6), 3.4, u * u) + gocek_sisi * (-1.2 * sin(PI * u / 0.4) if u < 0.4 else 5.6 * sin(PI * 0.62 * (u - 0.4) / 0.6))
		"elastico":
			return gocek_maju * lerpf(maxf(_gocek_v * 0.7, 1.0), 4.8, u) + gocek_sisi * (-2.6 * sin(PI * u / 0.38) if u < 0.38 else 6.4 * sin(PI * 0.6 * (u - 0.38) / 0.62))
		"putar":
			return gocek_maju * lerpf(maxf(_gocek_v * 0.6, 2.0), 4.6, u) + gocek_sisi * 3.0 * sin(PI * u)
		"pelangi", "cungkil":
			return gocek_maju * lerpf(maxf(_gocek_v * 0.7, 1.5), 5.2, smoothstep(0.2, 0.7, u)) + gocek_sisi * 1.9 * sin(PI * clampf((u - 0.25) / 0.6, 0.0, 1.0))
	return gocek_maju * (_gocek_v * maxf(0.0, 1.0 - u * 3.0) - 3.8 * smoothstep(0.3, 1.0, u))

## Tempat bola selama gocekan.
func bola_gocek() -> Vector3:
	var u := _fase_gocek()
	var p := global_position
	match gocek_jenis:
		"geser":
			return p + gocek_maju * 0.4 + gocek_sisi * lerpf(-0.2, 0.3, smoothstep(0.1, 0.6, u))
		"gunting":
			return p + gocek_maju * 0.46 + gocek_sisi * 0.22 * smoothstep(0.6, 1.0, u)
		"elastico":
			return p + gocek_maju * 0.42 + gocek_sisi * (lerpf(-0.1, -0.42, smoothstep(0.0, 0.32, u)) if u < 0.4 else lerpf(-0.42, 0.26, smoothstep(0.4, 0.7, u)))
		"putar":
			# bola ditarik ke bawah badan selagi badan berputar melindunginya, lalu dibawa keluar
			return p + gocek_maju * (lerpf(0.42, 0.16, smoothstep(0.0, 0.3, u)) + 0.28 * smoothstep(0.65, 1.0, u))
	return p + gocek_maju * lerpf(0.46, -0.46, smoothstep(0.15, 0.85, u)) + Vector3(-gocek_maju.z, 0, gocek_maju.x) * 0.2

## Titik jalur bola pada detik t, dalam ruang pemain (x kiri, y atas, z maju). awal dipakai sebelum kunci pertama.
static func titik_lintas(n: String, t: float, awal := Vector3.ZERO) -> Vector3:
	var a := awal
	var ta := 0.0
	for k in LINTAS[n]:
		var b := Vector3(k[1], k[2], k[3])
		if t <= k[0]:
			if k[0] - ta < 0.001:
				return b
			var u := (t - ta) / (float(k[0]) - ta)
			return a.lerp(b, u) + Vector3(0, 4.0 * float(k[4]) * u * (1.0 - u), 0)
		a = b
		ta = k[0]
	return a

func _ke_dunia(v: Vector3) -> Vector3:
	return global_position + kiri() * v.x + facing * v.z + Vector3(0, v.y, 0)

## Tempat bola seharusnya sekian detik lagi selagi melayang mengikuti gaya; null bila bola di lantai seperti biasa.
func jalur_bola(dt: float) -> Variant:
	if gocek_t > 0.0 and gocek_jenis in ["pelangi", "cungkil"]:
		var t := float(LAMA_GOCEK[gocek_jenis]) - gocek_t + dt
		var kr := Vector3(gocek_maju.z, 0, -gocek_maju.x)
		var p := global_position + velocity * dt
		if gocek_jenis == "cungkil":
			var u := clampf(t / 0.95, 0.0, 1.0)
			return _lintas_awal.lerp(p + gocek_maju * 0.5 + Vector3(0, 0.13, 0), u) + Vector3(0, 5.2 * u * (1.0 - u), 0)
		var q := titik_lintas("pelangi", t)
		return p + kr * q.x + gocek_maju * q.z + Vector3(0, q.y, 0)
	if gocek_t > 0.0 and not LAMA_GOCEK.has(gocek_jenis):
		var t := lama_gocek(gocek_jenis) - gocek_t + dt
		var kr := Vector3(gocek_maju.z, 0, -gocek_maju.x)
		var ki := gocek_sisi.dot(kr) > 0.0
		var p := global_position + velocity * dt
		var q := Gaya.titik(GERAKAN.get_animation(gocek_jenis + ("_ki" if ki else "_ka")).get_meta("bola"), t)
		var tuju := p + kr * q.x + gocek_maju * q.z + Vector3(0, q.y, 0)
		if gocek_jenis == "tembok" and t > 0.13:
			# ke papan pinggir lalu kembali ke depan kaki
			var w := (t - 0.13) / 0.82
			tuju = _lintas_awal.lerp(tembok, w / 0.45) if w < 0.45 else tembok.lerp(p + gocek_maju * 0.5, (w - 0.45) / 0.55)
			tuju.y = 0.105 + 0.16 * absf(sin(w * TAU))
		return _lintas_awal.lerp(tuju, smoothstep(0.0, 0.12, t)) if t < 0.12 else tuju
	match lintas:
		"angkat":
			return _ke_dunia(titik_lintas("angkat", lintas_t + dt)) + velocity * dt
		"juggling":
			return _ke_dunia(titik_lintas("juggling", fposmod(lintas_t + dt, 2.7))) + velocity * dt
		"salto":
			var u := clampf((lintas_t + dt) / 0.66, 0.0, 1.0)
			return _lintas_awal.lerp(_lintas_ke, u) + Vector3(0, 2.2 * u * (1.0 - u), 0)
	return null

func mulai_juggling() -> void:
	lintas = "angkat"
	lintas_t = 0.0
	sentuhan = 0
	aksi("angkat")

## Melompat membelakangi arah tendangan; kaki bertemu bola 0,66 detik kemudian.
func mulai_salto(arah: Vector3) -> void:
	lintas = "salto"
	lintas_t = 0.0
	velocity = Vector3.ZERO
	_lintas_awal = game.ball.global_position
	var maju := -arah.normalized()
	var k: Array = LINTAS["salto"][0]
	_lintas_ke = global_position + Vector3(maju.z, 0, -maju.x) * float(k[1]) + maju * float(k[3]) + Vector3(0, k[2], 0)

func selesai_juggling() -> void:
	lintas = ""
	hentikan_aksi()

func _maju_lintas(dt: float) -> void:
	if lintas == "":
		return
	if stun > 0.0 or game.ball.holder != self or (siap and lintas != "salto"):
		lintas = ""
		if action_t > 0.0 and not siap and stun <= 0.0:
			hentikan_aksi()
		return
	var t0 := lintas_t
	lintas_t += dt
	if lintas == "angkat" and lintas_t >= 0.85:
		lintas = "juggling"
		lintas_t -= 0.85
		aksi("juggling")
		game.sentuh_juggling(self)
	elif lintas == "juggling":
		for k in LINTAS["juggling"]:
			if t0 < k[0] and lintas_t >= k[0]:
				game.sentuh_juggling(self)
		lintas_t = fposmod(lintas_t, 2.7)

func terbang(sisi: float, jarak := 2.0) -> void:
	dive_laju = jarak / 0.42
	dive_t = 0.42
	dive_side = sisi
	stun = 1.05
	aksi("terbang_ki" if kiri().z * sisi > 0.0 else "terbang_ka")

# ------------------------------------------------------------------ gerak
## Tablet tamu: pakai posisi, kecepatan, dan arah kiriman; pose, telapak, dan condong badan tetap dihitung di sini.
func ikut(pos: Vector3, v: Vector3, yaw: float, dt: float) -> void:
	if global_position.distance_to(pos) > 1.2:
		taruh(pos, Vector3(-sin(yaw), 0, -cos(yaw)))
	_yaw_rate = lerpf(_yaw_rate, wrapf(yaw - rotation.y, -PI, PI) / maxf(dt, 0.001), 0.4)
	rotation.y = yaw
	facing = Vector3(-sin(yaw), 0, -cos(yaw))
	global_position = pos
	var a := (v - velocity) / maxf(dt, 0.001)
	velocity = v
	_niat = v + a.limit_length(16.0) * 0.2
	_niat_arah = facing.rotated(Vector3.UP, clampf(_yaw_rate * 0.25, -2.0, 2.0))
	_hadap_ada = tegang > 0.45
	_condong(dt, a)

func _physics_process(dt: float) -> void:
	if boneka:
		for i in 2:
			if _slot_t[i] > 0.0:
				_slot_t[i] -= dt
				if _slot_t[i] <= 0.0:
					tree.set("parameters/aksi%d/request" % i, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
		return
	kick_cool = maxf(0.0, kick_cool - dt)
	tackle_cool = maxf(0.0, tackle_cool - dt)
	stun = maxf(0.0, stun - dt)
	action_t = maxf(0.0, action_t - dt)
	gocek_cool = maxf(0.0, gocek_cool - dt)
	rantai_t = maxf(0.0, rantai_t - dt)
	_maju_lintas(dt)
	ledak_t = maxf(0.0, ledak_t - dt)
	if gocek_t > 0.0 and (stun > 0.0 or siap or game.ball.holder != self):
		gocek_t = 0.0
	for i in 2:
		if _slot_t[i] > 0.0:
			_slot_t[i] -= dt
			if _slot_t[i] <= 0.0:
				tree.set("parameters/aksi%d/request" % i, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	var v := Vector3(velocity.x, 0, velocity.z)
	var v0 := v
	_niat_arah = facing
	_hadap_ada = hadap != null
	if slide_t > 0.0:
		slide_t -= dt
		v = facing * lerpf(1.2, 8.8, pow(clampf(slide_t / 0.55, 0.0, 1.0), 0.8))
		if slide_t <= 0.0:
			stun = 0.75
	elif terkam_t > 0.0:
		terkam_t -= dt
		_turn_toward(terkam_v.normalized(), dt, 26.0)
		v = terkam_v * smoothstep(0.0, 0.2, terkam_t)
	elif lutut_t > 0.0:
		lutut_t -= dt
		v = facing * lerpf(0.0, 5.8, pow(clampf(lutut_t / 1.1, 0.0, 1.0), 0.8))
	elif dive_t > 0.0:
		dive_t -= dt
		v = Vector3(0, 0, dive_side * dive_laju * lerpf(0.6, 1.4, clampf(dive_t / 0.42, 0.0, 1.0)))
	elif gocek_t > 0.0:
		gocek_t -= dt
		v = v.lerp(_laju_gocek(), 1.0 - exp(-dt * 24.0))
		if gocek_jenis == "tarik" and _fase_gocek() > 0.25:
			_turn_toward((-gocek_maju + kiri() * 0.05).normalized(), dt, 13.0)
		if gocek_jenis == "tembok" and gocek_t > 0.8 and lama_gocek("tembok") - gocek_t < 0.13:
			_lintas_awal = game.ball.global_position
		var putaran: float = 1.0 if gocek_jenis == "putar" else (0.0 if LAMA_GOCEK.has(gocek_jenis) else float(Gaya.DAFTAR[gocek_jenis].get("putar", 0.0)))
		if putaran != 0.0:
			# satu putaran penuh, membelakangi lawan di tengahnya
			var ke := 1.0 if gocek_sisi.dot(Vector3(gocek_maju.z, 0, -gocek_maju.x)) > 0.0 else -1.0
			rotation.y = wrapf(_gocek_yaw + ke * putaran * TAU * smoothstep(0.0, 1.0, _fase_gocek()), -PI, PI)
			facing = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
		elif gocek_jenis in ["pelangi", "cungkil"]:
			_turn_toward(gocek_maju, dt, 10.0)
		elif not LAMA_GOCEK.has(gocek_jenis):
			var potong: bool = Gaya.DAFTAR[gocek_jenis].get("akhir", "") == "sisi" and _fase_gocek() > 0.45
			_turn_toward(gocek_sisi if potong else gocek_maju, dt, 14.0)
		if gocek_t <= 0.0:
			ledak_t = 0.5
		_accel = Vector3.ZERO
	else:
		var spd := base_speed
		# niat pemain komputer berganti bertahap: badan sungguhan tidak bisa berubah pikiran tiap bingkai
		var ingin := move_dir.limit_length(1.0)
		_dimainkan = game != null and game.dikendali(self)
		if role == 0 or game == null or _dimainkan:
			_mau = ingin
		else:
			_mau = _mau.lerp(ingin, 1.0 - exp(-dt * (HALUS_KEJAR if sprinting else HALUS_NIAT)))
			if ingin == Vector3.ZERO and _mau.length() < 0.06:
				_mau = Vector3.ZERO
		var want := _mau
		var sprint_now := sprinting and stamina > 0.05 and want.length() > 0.6
		if sprint_now:
			spd = sprint_speed * (1.0 - 0.09 * game.lelah(self))
			stamina = maxf(0.0, stamina - dt * (1.0 + 0.4 * game.lelah(self)) * (0.12 if not game.jurus(team, "kilat") else 0.08))
		else:
			stamina = minf(1.0, stamina + dt * (0.1 if want.length() < 0.3 else 0.055))
		var bawa: bool = game != null and game.ball.holder == self
		if bawa:
			spd *= 0.88 if ledak_t <= 0.0 else 1.12
		if game.jurus(team, "bangkit") and game.score[team] < game.score[1 - team]:
			spd *= 1.05
		var kunci := 1.0
		if stun > 0.0:
			kunci = 0.12
		elif siap:
			kunci = 0.55
		elif action_t > 0.0:
			kunci = 0.35
		if lintas != "":
			spd = 2.0
			want = Vector3.ZERO if lintas == "salto" else want
		var target := want * spd * kunci
		var cur := v.length()
		if siap and arah_tendang.length() > 0.1:
			_turn_toward(arah_tendang, dt, 20.0)
		elif hadap != null and lintas == "" and not sprint_now and stun <= 0.0:
			# tetap menghadap bola: mundur dan bergeser lebih lambat daripada maju
			var d: Vector3 = hadap - global_position
			d.y = 0
			if d.length() > 0.15:
				_turn_toward(d.normalized(), dt, 7.0 if role == 0 else 5.6)
				_niat_arah = d.normalized()
			if target.length() > 0.1:
				target *= lerpf(0.66, 1.0, clampf(target.normalized().dot(facing) * 0.5 + 0.5, 0.0, 1.0))
		elif want.length() > 0.12 and stun <= 0.0 and not siap:
			_niat_arah = want.normalized()
			var diff := _turn_toward(want.normalized(), dt, 2.6 if lintas != "" else lerpf(PUTAR_ORANG if bawa or _dimainkan else PUTAR_NPC, 6.2, clampf(cur / sprint_speed, 0.0, 1.0)))
			# belok tajam saat kencang: tancap rem dulu, baru meledak ke arah baru
			if absf(diff) > 1.5 and cur > 3.0:
				target *= 0.25
			else:
				# badan masih membelakangi tujuan: berputar di tempat, jangan melangkah ke arah yang salah dulu
				target = facing * target.length() * 0.7 * maxf(0.0, cos(diff)) + target * 0.3
		else:
			_yaw_rate = lerpf(_yaw_rate, 0.0, 1.0 - exp(-dt * 14.0))
		# percepatan mengikuti selisih kecepatan: awal meledak, akhir melandai
		var maju := target.length() > cur
		var gas := (15.0 if ledak_t <= 0.0 else 24.0) if maju else 16.0
		var a := ((target - v) * (6.5 if maju else 7.5)).limit_length(gas)
		_accel = _accel.lerp(a, 1.0 - exp(-dt * 26.0))
		v += _accel * dt
		_niat = want * spd * kunci
	if slide_t > 0.0 or terkam_t > 0.0 or lutut_t > 0.0 or dive_t > 0.0 or gocek_t > 0.0:
		_niat = v
	velocity = Vector3(v.x, 0, v.z)
	move_and_slide()
	var p := global_position
	p.y = 0
	p.x = clampf(p.x, -21.5, 21.5)
	p.z = clampf(p.z, -11.2, 11.2)
	global_position = p
	hadap = null
	_condong(dt, (v - v0) / maxf(dt, 0.001))

## Pose dihitung tiap bingkai layar, bukan tiap langkah fisika, supaya mulus di fps berapa pun.
func _process(dt: float) -> void:
	_update_anim(dt)
	if tree == null or game == null:
		return
	# di luar layar: pose diperbarui seperlunya, tanpa penghalus
	_tunda += dt
	if tampak != lembut.active:
		lembut.mulai_ulang()
		lembut.active = tampak
		lirik.active = tampak
		raih.active = tampak and role == 0
		raih.segar = false
	if tampak or _tunda > 0.1:
		tree.advance(_tunda)
		_tunda = 0.0
	if tampak:
		var t := _sikap_tangan()
		tangan.langkah(dt, t[0], t[1], jauh > 16.0)

## Sikap jari saat tidak ada aksi khusus.
func _sikap_tangan() -> Array:
	if lapis_lengan == "pegang":
		return ["peluk", "peluk"]
	if lapis_lengan == "pesawat":
		return ["rapat", "rapat"]
	if slide_t > 0.0 or stun > 0.5:
		return ["buka", "buka"]
	if role == 0 and tegang > 0.45:
		return ["siap", "siap"]
	var s := flat_speed()
	return ["genggam", "genggam"] if s > 2.4 or tegang > 0.5 else ["santai", "santai"]

func _setel(n: StringName, v: Variant) -> void:
	if _setelan.get(n) != v:
		_setelan[n] = v
		tree.set(n, v)

## Badan condong ke arah percepatan lewat pegas, jadi berhenti mendadak terasa beratnya.
func _condong(dt: float, a: Vector3) -> void:
	var tx := 0.0
	var tz := 0.0
	if slide_t <= 0.0 and dive_t <= 0.0:
		a = a.limit_length(20.0)
		tx = clampf(a.dot(facing) * 0.011, -0.17, 0.14)
		tz = clampf(-a.dot(kiri()) * 0.0125, -0.2, 0.2)
	var tujuan := Vector2(tx, tz)
	_lean_v += ((tujuan - _lean) * 150.0 - _lean_v * 19.0) * dt
	_lean += _lean_v * dt
	model.rotation.x = -_lean.x
	model.rotation.z = -_lean.y

## Fase langkah kaki. Bola saat digiring ikut fase ini, jadi dipisah dari pose agar bisa diuji tanpa gambar.
func maju_fase(dt: float) -> void:
	var vb := Vector2(velocity.dot(kiri()), velocity.dot(facing))
	var niat := Vector2(_niat.dot(kiri()), _niat.dot(facing))
	var yaw := facing.signed_angle_to(_niat_arah, Vector3.UP) if _niat_arah.length() > 0.1 else 0.0
	if padan.langkah(dt, vb, niat, yaw, _yaw_rate, _hadap_ada and tegang > 0.45, rotation.y) and lembut != null:
		lembut.picu(11.0)
	gait_phase = padan.fase()

func _update_anim(dt: float) -> void:
	if tree == null or game == null:
		return
	var s := flat_speed()
	action_salto = maxf(0.0, action_salto - dt)
	maju_fase(dt)
	_tegang_w = move_toward(_tegang_w, tegang, dt * 3.0)
	_lapis_w = move_toward(_lapis_w, 1.0 if lapis_lengan != "" else 0.0, dt * 7.0)
	if lapis_lengan != "":
		(_bt.get_node("lapis_klip") as AnimationNodeAnimation).animation = "g/" + lapis_lengan
	tree.set("parameters/t_bebas/seek_request", padan.detik())
	if role == 0:
		_setel(&"parameters/tangan_kiper/blend_amount", 0.0 if game.ball.holder == self else snappedf(_tegang_w, 0.02))
	_setel(&"parameters/lapis/blend_amount", _lapis_w)
	_rupa.ekspresi = _raut(s)
	lirik.sasaran = game.ball.global_position
	lirik.kuat = 0.0 if (action_salto > 0.0 or _buta_t > 0.0 or slide_t > 0.0 or dive_t > 0.0 or stun > 0.3 or lapis_lengan == "pegang" or game.celebrate_p == self) else 1.0
	_atur_giring(s, dt)
	if role == 0:
		_atur_raih(dt)
	else:
		_atur_tahan()
		raih.active = tampak and (raih.sibuk() or raih.tahan[0] + raih.tahan[1] > 0.0)      # biasanya tidak perlu dihitung
	lembut.napas = lerpf(1.0, 0.25, clampf(stamina, 0.0, 1.0)) if jauh < 18.0 else 0.0
	lembut.membumi = _slot_t[0] <= 0.0 and _slot_t[1] <= 0.0 and lintas == "" and gocek_t <= 0.0 and lutut_t <= 0.0
	padan.hemat = not tampak or jauh > 20.0
	lembut.tapak = (Settings.quality > 0 or jauh < 22.0) and action_salto <= 0.0 and slide_t <= 0.0 and dive_t <= 0.0 and stun < 0.5
	_buta_t = maxf(0.0, _buta_t - dt)
	if slide_t > 0.0 or (action_salto > 0.0 and aksi_nama in ["lutut", "intersep"] and s > 1.5):
		_dust_t -= dt
		if _dust_t <= 0.0:
			_dust_t = 0.07
			Efek.debu_luncur(game, global_position + facing * 0.2, facing)
	elif s > 6.0 and Settings.quality > 0:
		_dust_t -= dt
		if _dust_t <= 0.0:
			_dust_t = 0.3
			Efek.dust(game, global_position + facing * -0.2)

## Kaki dituntun ke bola: sentuhan menggiring, menjemput operan yang datang, menjulur merebut, dan kaki yang menendang.
## Gocekan dan juggling punya klip sendiri yang sudah pas dengan bolanya.
func _atur_giring(s: float, dt: float) -> void:
	var b = game.ball
	var cara := []
	_ayun_t -= dt
	if gocek_t <= 0.0 and lintas == "" and action_salto <= 0.0 and stun <= 0.0 and dive_t <= 0.0 and game.celebrate_p != self and not b.in_hands:
		if b.holder == self:
			if not siap:
				cara = b.colek(gait_phase, s)
			elif aksi_nama in ["tembak", "oper", "lambung"]:
				cara = [[0.0, "punggung"], [1.0 - smoothstep(0.02, 0.09, _ayun_t), "dalam" if aksi_nama == "oper" else "punggung"]]
		elif kick_cool <= 0.0 and (b.global_position - global_position).length_squared() < 9.0:
			cara = _jemput(b)
	lembut.giring = move_toward(lembut.giring, 1.0 if not cara.is_empty() else 0.0, dt * (14.0 if siap else 8.0))
	lembut.merunduk = b.holder == self and not siap
	if not cara.is_empty():
		lembut.colek = cara
	elif lembut.giring <= 0.0:
		return
	lembut.bola = b.get_global_transform_interpolated().origin
	lembut.arah = facing

## Bola liar yang sebentar lagi lewat, atau bola di kaki lawan yang sedang direbut: kaki terdekat menyambutnya.
func _jemput(b) -> Array:
	var ke: Vector3 = b.global_position - global_position
	ke.y = 0.0
	var kuat := 0.0
	if b.holder == null:
		var v: Vector3 = b.kecepatan() - velocity
		v.y = 0.0
		if v.length() > 1.0 and b.global_position.y < 0.6:
			var t := -ke.dot(v) / v.length_squared()
			var dekat := (ke + v * clampf(t, 0.0, 0.5)).length()
			if t > -0.02 and dekat < 0.75:
				kuat = 1.0 - smoothstep(0.08, 0.26, t)
	elif b.holder.team != team and rebut_t > 0.0 and ke.length() < 1.25:
		kuat = 0.9
	if kuat <= 0.0 or ke.dot(facing) < -0.1:
		return []
	var kanan := ke.dot(kiri()) < 0.0
	return [[0.0 if kanan else kuat, "dalam"], [kuat if kanan else 0.0, "dalam"]]

## Lawan yang menempel ditahan dengan tangan di sisi itu, selama bola ada di salah satu dari berdua.
func _atur_tahan() -> void:
	raih.tahan = [0.0, 0.0]
	var c = game.ball.holder
	if jauh > 20.0 or c == null or c.role == 0 or siap or stun > 0.0 or slide_t > 0.0 or action_salto > 0.0 or lintas != "" or gocek_t > 0.0:
		return
	var o = c if c != self and c.team != team else null
	if c == self:
		var bd := 1.2
		for p in game.team_players[1 - team]:
			var d: float = p.global_position.distance_to(global_position)
			if d < bd and p.stun <= 0.0:
				bd = d
				o = p
	if o == null:
		return
	var ke: Vector3 = o.global_position - global_position
	ke.y = 0.0
	var jarak := ke.length()
	if jarak > 1.2 or jarak < 0.1:
		return
	var samping := ke.dot(kiri()) / jarak
	var i := 0 if samping > 0.0 else 1
	raih.lawan = o.global_position + Vector3(0, 1.18, 0)
	# di belakang punggung hanya terjangkau kalau agak ke samping
	raih.tahan[i] = (1.0 - smoothstep(0.85, 1.15, jarak)) * smoothstep(0.15, 0.45, absf(samping)) * smoothstep(-0.95, -0.6, ke.dot(facing) / jarak)

## Tangan kiper: menyambut bola yang akan lewat dalam jangkauannya, lalu mendekapnya. Bola rendah disambut sambil jongkok.
func _atur_raih(dt: float) -> void:
	var b = game.ball
	var pos: Vector3 = b.get_global_transform_interpolated().origin
	var jongkok := 0.0
	raih.dekap = b.holder == self and b.in_hands
	if raih.dekap:
		raih.titik = pos
		raih.kuat = 0.0 if siap else 1.0      # melempar punya klip sendiri
		jongkok = 1.0 - smoothstep(0.3, 0.95, pos.y)
	else:
		raih.kuat = 0.0
		var v: Vector3 = b.kecepatan()
		var ke := global_position - pos
		ke.y = 0.0
		var datar := Vector2(v.x, v.z).length()
		if b.holder == null and datar > 1.5 and kick_cool <= 0.0:
			var t := (ke.x * v.x + ke.z * v.z) / (datar * datar)
			if t > -0.04 and t < 0.38:
				# bola tinggi disambut lebih jauh di depan muka, dengan badan tegak
				var tinggi := smoothstep(1.15, 1.7, pos.y + v.y * t - 4.9 * t * t)
				t = maxf(t - lerpf(0.34, 0.52, tinggi) / datar, 0.0)
				var p := pos + v * t - Vector3(0, 4.9 * t * t, 0)
				p.y = maxf(p.y, 0.11)
				raih.titik = p
				raih.kuat = 1.0
				if Vector2(p.x - global_position.x, p.z - global_position.z).length() < 0.9:
					jongkok = 1.0 - smoothstep(0.25, 0.95, p.y) - 0.5 * tinggi
	if dive_t > 0.0 or stun > 0.2:
		jongkok = 0.0
	lembut.jongkok = lerpf(lembut.jongkok, jongkok, 1.0 - exp(-dt * 16.0))

## Tempat bola selama dipegang kiper: di dada, atau di telapak kanan selagi mengayun lemparan.
func titik_pegang() -> Vector3:
	if not raih.segar:
		return global_position + facing * 0.33 + Vector3(0, 1.1, 0)
	var p: Vector3 = global_transform * (raih.tangan if siap else raih.dada)
	p.y = maxf(p.y, 0.12)
	return p

## Raut muka menurut apa yang sedang dialami.
func _raut(s: float) -> String:
	if game.celebrate_p == self:
		return "teriak"
	if game.state == "goal":
		return "senang" if game.celebrate_p != null and game.celebrate_p.team == team else "kaget"
	if stun > 0.3:
		return "kaget"
	if lintas in ["angkat", "juggling"]:
		return "senang"
	if siap or slide_t > 0.0 or dive_t > 0.0 or rebut_t > 0.0:
		return "garang"
	if stamina < 0.4:
		return "ngos"
	return "fokus" if s > 4.0 or tegang > 0.5 else "biasa"
