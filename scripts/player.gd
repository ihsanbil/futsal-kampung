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
const Efek = preload("res://scripts/fx.gd")
const Lembut = preload("res://scripts/lembut.gd")
const Rupa = preload("res://scripts/rupa.gd")
const Lirik = preload("res://scripts/lirik.gd")
const Raih = preload("res://scripts/raih.gd")
const Tangan = preload("res://scripts/tangan.gd")
const Padan = preload("res://scripts/padan.gd")
const Siklus = preload("res://scripts/siklus.gd")

const LAMA_GOCEK := {"geser": 0.38, "gunting": 0.48, "tarik": 0.46, "elastico": 0.44, "putar": 0.62, "pelangi": 1.3, "cungkil": 0.95, "congkel_putar": 0.72}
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
const Medan = preload("res://scripts/medan.gd")
const LENGAN := ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

# aksi: [klip, skala waktu, kekakuan pegas saat masuk (lembut.gd), lebur keluar, berapa detik badan terkunci]
const AKSI := {
	"tembak": ["tembak", 1.0, 26.0, 0.22, 0.34], "oper": ["oper", 1.0, 26.0, 0.18, 0.2], "lambung": ["lambung", 1.0, 26.0, 0.2, 0.26],
	"rebut": ["rebut", 1.0, 22.0, 0.2, 0.0], "rebut_l": ["rebut_l", 1.0, 22.0, 0.2, 0.0],
	"sapu": ["sapu", 1.0, 20.0, 0.2, 0.0], "sapu_l": ["sapu_l", 1.0, 20.0, 0.2, 0.0], "sandung": ["sandung", 1.0, 20.0, 0.2, 0.0],
	"gocek_ki": ["gocek_ki", 1.0, 24.0, 0.14, 0.0], "gocek_ka": ["gocek_ka", 1.0, 24.0, 0.14, 0.0],
	"gunting_ki": ["gunting_ki", 1.0, 22.0, 0.14, 0.0], "gunting_ka": ["gunting_ka", 1.0, 22.0, 0.14, 0.0], "tarik": ["tarik", 1.0, 22.0, 0.16, 0.0],
	"elastico_ki": ["elastico_ki", 1.0, 24.0, 0.14, 0.0], "elastico_ka": ["elastico_ka", 1.0, 24.0, 0.14, 0.0],
	"putar_ki": ["putar_ki", 1.0, 22.0, 0.14, 0.0], "putar_ka": ["putar_ka", 1.0, 22.0, 0.14, 0.0], "pelangi": ["pelangi", 1.0, 24.0, 0.2, 0.0],
	"angkat": ["angkat", 1.0, 20.0, 0.2, 0.85], "juggling": ["juggling", 1.0, 24.0, 0.22, 60.0], "cungkil": ["lambung", 1.0, 24.0, 0.2, 0.0],
	"salto": ["salto", 1.0, 22.0, 0.25, 1.7], "salto_gol": ["salto_gol", 1.0, 12.0, 0.35, 1.9],
	"kontrol": ["kontrol", 1.0, 20.0, 0.18, 0.0], "kontrol_l": ["kontrol_l", 1.0, 20.0, 0.18, 0.0],
	"kontrol_sol": ["kontrol_sol", 1.0, 20.0, 0.18, 0.0], "kontrol_sol_l": ["kontrol_sol_l", 1.0, 20.0, 0.18, 0.0],
	"kontrol_paha": ["kontrol_paha", 1.0, 20.0, 0.18, 0.0], "kontrol_paha_l": ["kontrol_paha_l", 1.0, 20.0, 0.18, 0.0], "kontrol_dada": ["kontrol_dada", 1.0, 18.0, 0.2, 0.0],
	"terbang_ki": ["terbang_ki", 1.0, 26.0, 0.25, 0.0], "terbang_ka": ["terbang_ka", 1.0, 26.0, 0.25, 0.0],
	"terbang_bawah_ki": ["terbang_bawah_ki", 1.0, 26.0, 0.25, 0.0], "terbang_bawah_ka": ["terbang_bawah_ka", 1.0, 26.0, 0.25, 0.0], "terbang_atas_ki": ["terbang_atas_ki", 1.0, 26.0, 0.25, 0.0], "terbang_atas_ka": ["terbang_atas_ka", 1.0, 26.0, 0.25, 0.0],
	"terbang_dekat_ki": ["terbang_dekat_ki", 1.0, 26.0, 0.25, 0.0], "terbang_dekat_ka": ["terbang_dekat_ka", 1.0, 26.0, 0.25, 0.0],
	"tangkap": ["tangkap", 1.0, 24.0, 0.25, 0.3], "tangkap_bawah": ["tangkap_bawah", 1.0, 24.0, 0.25, 0.55], "tangkap_atas": ["tangkap_atas", 1.0, 24.0, 0.25, 0.5],
	"blok_kiper_ki": ["blok_kiper_ki", 1.0, 26.0, 0.25, 0.4], "blok_kiper_ka": ["blok_kiper_ka", 1.0, 26.0, 0.25, 0.4], "loncat_siap": ["loncat_siap", 1.0, 20.0, 0.25, 0.0],
	"tepuk_sarung": ["tepuk_sarung", 1.0, 12.0, 0.35, 0.0], "atur_kawan": ["atur_kawan", 1.0, 12.0, 0.35, 0.0],
	"lempar": ["lempar", 1.0, 18.0, 0.25, 0.5], "lempar_atas": ["lempar_atas", 1.0, 18.0, 0.25, 0.55],
	"tinju": ["tinju", 1.0, 12.0, 0.35, 2.0], "kecewa": ["kecewa", 1.0, 7.0, 0.5, 2.6],
	"tumit_oper": ["tumit_oper", 1.0, 26.0, 0.18, 0.2], "rabona_ki": ["rabona_ki", 1.0, 24.0, 0.2, 0.36], "rabona_ka": ["rabona_ka", 1.0, 24.0, 0.2, 0.36],
	"buta_ki": ["buta_ki", 1.0, 26.0, 0.18, 0.2], "buta_ka": ["buta_ka", 1.0, 26.0, 0.18, 0.2],
	"bahu_ki": ["bahu_ki", 1.0, 24.0, 0.18, 0.0], "bahu_ka": ["bahu_ka", 1.0, 24.0, 0.18, 0.0], "blok": ["blok", 1.0, 24.0, 0.2, 0.0],
	"intersep": ["intersep", 1.0, 22.0, 0.25, 1.2], "jatuh": ["jatuh", 1.0, 18.0, 0.25, 1.2],
	"lutut": ["lutut", 1.0, 14.0, 0.35, 2.5], "ejek": ["ejek", 1.0, 12.0, 0.3, 2.6], "pukul": ["pukul", 1.0, 14.0, 0.35, 2.2], "samba": ["samba", 1.0, 11.0, 0.35, 3.0],
	"kartu": ["kartu", 1.0, 14.0, 0.35, 3.4], "tunjuk_ki": ["tunjuk_ki", 1.0, 14.0, 0.35, 1.6], "tunjuk_ka": ["tunjuk_ka", 1.0, 14.0, 0.35, 1.6],
	"joget": ["joget", 1.0, 9.0, 0.4, 3.0], "bangga": ["bangga", 1.0, 12.0, 0.35, 2.6], "lambai": ["lambai", 1.0, 12.0, 0.35, 2.8], "sorak": ["sorak", 1.0, 12.0, 0.3, 1.6],
	# Jelajah Kampung
	"jab": ["jab", 1.0, 30.0, 0.12, 0.26], "silang": ["silang", 1.0, 28.0, 0.14, 0.4], "dorong_kaki": ["dorong_kaki", 1.0, 26.0, 0.16, 0.62], "kena": ["kena", 1.0, 30.0, 0.16, 0.34],
	"tahan": ["tahan", 1.0, 30.0, 0.12, 0.16], "roboh": ["roboh", 1.0, 20.0, 0.05, 1.08], "pusing": ["pusing", 1.0, 20.0, 0.4, 60.0], "ambil_tas": ["ambil_tas", 1.0, 18.0, 0.22, 0.8],
	"pungut": ["pungut", 1.0, 16.0, 0.20, 0.72], "simpan_tas": ["simpan_tas", 1.0, 18.0, 0.22, 0.85], "ganti_baju": ["ganti_baju", 1.0, 18.0, 0.22, 0.8], "angguk": ["angguk", 1.0, 14.0, 0.25, 0.4], "geleng": ["geleng", 1.0, 14.0, 0.25, 0.4],
	"obrol_a": ["obrol_a", 1.0, 12.0, 0.35, 0.0], "obrol_b": ["obrol_b", 1.0, 12.0, 0.35, 0.0], "obrol_c": ["obrol_c", 1.0, 12.0, 0.35, 0.0],
}

# gerak kiper selagi menunggu bola: putus begitu ia bergeser
const SAMBILAN := ["loncat_siap", "tepuk_sarung", "atur_kawan"]

# menendang sambil berlari: [kaki tumpu, detik kena bola, detik sesudahnya sampai langkah lari meneruskan]. Kecuali rabona,
# kaki tumpunya bisa ditukar: lihat _pilih_kaki()
const TUMPU := {"tembak": [0, 0.13, 0.22], "oper": [0, 0.1, 0.13], "lambung": [0, 0.12, 0.18], "buta_ki": [0, 0.1, 0.13], "buta_ka": [0, 0.1, 0.13],
	"tumit_oper": [0, 0.14, 0.14], "rabona_ki": [0, 0.15, 0.16], "rabona_ka": [1, 0.15, 0.16]}
# gerak yang paling sering dilihat punya dua ragam, dipakai bergantian
const RAGAM := ["tembak", "oper"]
const SESUDAH_KENA := 0.02     # bola lepas sesaat sesudah kaki sampai di bola menurut klipnya
const SAAT_ULUR := 0.30      # detik di klip terbang saat tangan terulur penuh

var team := 0
var boneka := false        # tablet tamu: gerak datang dari tuan rumah, lihat ikut()
var role := 0
var wasit := false         # bukan pemain: lihat wasit.gd
var keluar := false        # kena kartu merah, sedang tidak ikut main: lihat kartu.gd
var naik = null            # sedang di atas sepeda.gd: geraknya dari sana
var tatap = null           # Vector3: menatap titik ini, bukan bola
var raut := ""             # raut muka yang ditentukan dari luar (orang yang sedang bicara)
var batas := Vector2(21.5, 11.2)      # sejauh apa boleh melangkah; di Jelajah Kampung yang menahan tembok, bukan garis ini
var ukuran := 1.0          # anak-anak: badan lebih kecil, langkahnya lebih pendek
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
var kaki_tendang := 1       # 0 kiri, 1 kanan
var _ragam := 0
var _buta_t := 0.0         # umpan tanpa melihat: kepala jangan ikut bola
var terkam_t := 0.0        # melompat memotong operan
var terkam_v := Vector3.ZERO
var lutut_t := 0.0         # meluncur dengan lutut saat merayakan
var action_salto := 0.0    # badan sedang di udara: telapak jangan dikunci ke lantai
var dive_t := 0.0
var dive_side := 0.0
var dive_laju := 4.7
var jenis_terbang := ""
var aksi_nanti: Array = []    # aksi yang menunggu sampai badan bangun: [nama, lama, skala]
var lama_ulur := 0.3          # detik dari menolak sampai tangan terulur
var _ulur_t := 0.0             # sisa waktu sampai tangan terulur; sesudahnya klip terbang kembali ke laju biasa
var rebut_t := 0.0        # kaki sedang menjulur merebut bola
var kebal_t := 0.0        # baru menguasai bola, belum bisa direbut
var gocek_t := 0.0        # sedang mengocek: gerak badan dan bola ditentukan gocekannya
var gocek_cool := 0.0
var jurus_cool := 0.0     # jeda jurus tombol JURUS (Sodok Lewat dan Congkel Putar), supaya tidak bisa di-spam
var ledak_t := 0.0        # sesaat sesudah gocekan: melesat
var gocek_jenis := ""
var gocek_maju := Vector3.ZERO
var gocek_sisi := Vector3.ZERO
var _gocek_v := 0.0
var _gocek_yaw := 0.0
var rantai := 0           # berapa gocekan beruntun; ketukan berikutnya memakai gaya berikutnya
var rantai_t := 0.0       # selama ini ketukan berikutnya masih menyambung
var cara_tembak := ""     # cungkil atau terarah, dari kombinasi tombol stik
var satu_dua := false      # sesudah mengoper lari jauh minta dikembalikan
var lintas := ""          # bola sedang di udara mengikuti jalur: angkat, juggling, salto
var lintas_t := 0.0
var mau_juggling := false # tombol gocek masih ditahan
var sentuhan := 0         # sentuhan juggling tanpa jatuh
var tembok := Vector3.ZERO    # titik papan pinggir untuk Wall Beat
var _lintas_awal := Vector3.ZERO
var _lintas_ke := Vector3.ZERO
var siap := false         # sedang mengayun kaki, bola belum lepas
var arah_tendang := Vector3.ZERO
var waspada := false      # laga sedang jalan: saat berdiri pun lutut menekuk dan badan siap bergerak, bukan tegak seperti patung (match.gd)
var tunggu := false       # sudah di posisi, jangan bergeser untuk selisih kecil
var arah_ai := Vector3.ZERO
var pikir_t := 0.0        # giliran berpikir komputer, beda tiap pemain
const LAJU := 5.3
const PUTAR_ORANG := 8.0                   # radian per detik
const PUTAR_NPC := 7.0
const CENGKERAM := 17.0                    # m/s2, percepatan ke samping saat belok
const CENGKERAM_ORANG := 25.0              # pemain yang dipegang orang atau membawa bola: tetap gesit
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
var siklus := Siklus.new()
var luwes := false         # Jelajah Kampung: gerak badan berbobot (_laju_luwes)
var _gas := 0.0
var _dongak_t := randf() * 5.0
var _ajek_klip := ["", ""]
var tuju := Vector3.ZERO   # titik yang sedang didatangi (match.gd go_to)
var _dorong := Vector3.ZERO
var _niat := Vector3.ZERO  # kecepatan yang dituju, dan arah badan yang dituju
var _niat_arah := Vector3.ZERO
var _hadap_ada := false
var lapis_lengan := ""     # "pesawat", "pegang", "minta" (angkat tangan), atau kosong
var tegang := 0.0          # 0 santai, 1 kuda-kuda
var _bt: AnimationNodeBlendTree
var _slot := 0
var _slot_t := [0.0, 0.0]
var _lapis_w := 0.0
var _tegang_w := 0.0
var _aksi_umur := 9.0           # detik sejak aksi terakhir dimulai
var _kuda_w := 0.0              # kiper berdiri siap: seberapa penuh kuda-kudanya
var _dust_t := 0.0
var _vel_lalu := Vector3.ZERO
var _decit_t := 0.0
var _yaw_rate := 0.0
var _accel := Vector3.ZERO
var _lean := Vector2.ZERO
var _lean_v := Vector2.ZERO
var kit := {}                 # seragam dan benih, untuk fotonya di papan pemain
var benih := 0

# ------------------------------------------------------------------ penampilan
## Seragam, warna kulit, rambut, sepatu, kepalan tangan, dan proporsi badan.
static func dandani(root: Node, w: Dictionary, benih := 0) -> void:
	Rupa.dandani(root, w, benih)
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	# jari setengah menggenggam; tidak pernah disentuh klip gerakan
	var ap := find_anim(root)
	if ap != null and ap.has_animation("kepal"):
		var a := ap.get_animation("kepal")
		for t in a.get_track_count():
			var b := sk.find_bone(a.track_get_path(t).get_concatenated_subnames())
			if b >= 0:
				sk.set_bone_pose_rotation(b, a.track_get_key_value(t, 0))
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
	lembut = Lembut.new()
	sk.add_child(lembut)
	lirik = Lirik.new()
	sk.add_child(lirik)
	raih = Raih.new()
	raih.pemain = self
	sk.add_child(raih)
	sk.move_child(sk.get_node("Otot"), -1)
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
	collision_mask = 0      # senggolan antar badan: match.gd _senggol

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
	kit = kit.merged({"Nama": n, "Nomor": no}, true)
	_rupa.tulisi(kit)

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
	# langkah ajek: klip bawah dan klip atas berfase sama, dicampur menurut laju (siklus.gd)
	for i in 2:
		_bt.add_node("ajek%d" % i, _klip(Siklus.TITIK[i][0]))
		_bt.add_node("t_ajek%d" % i, AnimationNodeTimeSeek.new())
		_bt.connect_node("t_ajek%d" % i, 0, "ajek%d" % i)
	_bt.add_node("ajek", AnimationNodeBlend2.new())
	_bt.connect_node("ajek", 0, "t_ajek0")
	_bt.connect_node("ajek", 1, "t_ajek1")
	_bt.add_node("langkah", AnimationNodeBlend2.new())
	_bt.connect_node("langkah", 0, "t_bebas")
	_bt.connect_node("langkah", 1, "ajek")
	var badan := "langkah"
	if role == 0:      # kiper: kaki dan badan dari rekaman, tangan siap menangkap
		var tk := AnimationNodeBlend2.new()
		tk.filter_enabled = true
		for b in LENGAN:
			tk.set_filter_path(NodePath("Rig/Skeleton3D:" + b), true)
		_bt.add_node("siaga", _klip("kiper_siaga"))
		_bt.add_node("tangan_kiper", tk)
		_bt.connect_node("tangan_kiper", 0, badan)
		_bt.connect_node("tangan_kiper", 1, "siaga")
		# bola dekat dan kiper berdiri: kuda-kuda lebar di ujung kaki, seluruh badan
		_bt.add_node("kuda", _klip("kiper_siaga"))
		_bt.add_node("kuda_kiper", AnimationNodeBlend2.new())
		_bt.connect_node("kuda_kiper", 0, "tangan_kiper")
		_bt.connect_node("kuda_kiper", 1, "kuda")
		badan = "kuda_kiper"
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
	if Mabar.siaran and game != null and not wasit:
		Mabar.kabar("aksi", [game.semua.find(self), n, lama, skala])
	var d: Array = AKSI[n]
	_slot = 1 - _slot
	var os: AnimationNodeOneShot = _bt.get_node("aksi%d" % _slot)
	os.fadein_time = 0.0      # peralihan masuk ditangani lembut.gd
	os.fadeout_time = d[3]
	var klip := String(d[0])
	if n in RAGAM:
		_ragam += 1
		if (_ragam + number) % 2 == 1:
			klip += "_b"
	if TUMPU.has(n):
		kaki_tendang = _pilih_kaki(n)
		if kaki_tendang == 0 and GERAKAN.has_animation(klip + "_l"):
			klip += "_l"
	(_bt.get_node("aksi_klip%d" % _slot) as AnimationNodeAnimation).animation = "g/" + klip
	tree.set("parameters/aksi_ts%d/scale" % _slot, float(d[1]) * skala)
	tree.set("parameters/aksi%d/request" % _slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	tree.set("parameters/aksi%d/request" % (1 - _slot), AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	lembut.picu(float(d[2]))
	tangan.mulai(n, float(d[1]) * skala)
	aksi_nanti = []
	_ulur_t = 0.0
	if n.begins_with("terbang"):
		lama_ulur = SAAT_ULUR / skala
		_ulur_t = lama_ulur
		raih.terbang_t = _ulur_t + 0.45
		raih.kurang = 0.0
		raih.lepas = false
	var kunci: float = lama if lama > 0.0 else float(d[4]) / skala
	action_t = kunci
	aksi_nama = n
	_aksi_umur = 0.0
	action_salto = {"salto": 1.5, "salto_gol": 1.5, "intersep": 1.25, "jatuh": 1.25, "lutut": 2.4}.get(n, 0.0)
	_buta_t = 0.45 if n.begins_with("buta") else 0.0
	# klip berulang (joget, sorak) harus dihentikan sendiri
	_slot_t[_slot] = kunci if GERAKAN.get_animation(d[0]).loop_mode != Animation.LOOP_NONE else 0.0
	_slot_t[1 - _slot] = 0.0
	if TUMPU.has(n):
		lembut.tendang = kaki_tendang
		lembut.tendang_laju = float(d[1]) * skala
		lembut.tendang_jejak = GERAKAN.get_animation(klip).get_meta("jejak", PackedVector3Array())
		lembut.tendang_cara = "tumit" if n == "tumit_oper" else ("dalam" if n in ["oper", "buta_ki", "buta_ka"] else "punggung")
		menumpu(n, (TUMPU[n][1] + SESUDAH_KENA) / lembut.tendang_laju)

## Bola datang ditahan menurut tingginya: dada, paha, atau kaki di sisi datangnya bola; dari diam sesekali memakai sol.
func kontrol(b: Vector3) -> void:
	var kaki := "_l" if (b - global_position).dot(kiri()) > 0.0 else ""
	var y := b.y / ukuran
	_ragam += 1
	if y > 0.95:
		aksi("kontrol_dada")
	elif y > 0.45:
		aksi("kontrol_paha" + kaki)
	elif flat_speed() < 1.4 and _ragam % 3 != 0:
		aksi("kontrol_sol" + kaki)
	else:
		aksi("kontrol" + kaki)

## Kaki yang menjulur adalah yang lebih dekat ke bola.
func julur(n: String, b: Vector3) -> void:
	aksi(n + ("_l" if (b - global_position).dot(kiri()) > 0.12 else ""))

## Sambil lari, yang menendang adalah kaki yang tidak sedang (atau tidak sebentar lagi) menapak, jadi langkahnya tidak pernah
## dipatahkan. Dari diam selalu kaki kanan.
func _pilih_kaki(n: String) -> int:
	if n.begins_with("rabona"):
		return 1 - int(TUMPU[n][0])
	if flat_speed() < 1.6 or not lembut.active:
		return 1
	return 1 - lembut.kaki_menapak(facing, minf(float(TUMPU[n][1]), 0.1))

## Tambahan waktu ancang-ancang sampai kaki tumpunya sempat mendarat, supaya tidak menendang sambil melayang.
func tunda_kena(n: String, t: float) -> float:
	if not TUMPU.has(n) or not lembut.active:
		return 0.0
	if flat_speed() < 1.6:
		return 0.07 * game.ball.injak      # solnya masih di atas bola: kaki ditarik dulu, baru mengayun
	return clampf(lembut.sampai_tapak(1 - _pilih_kaki(n), facing, global_position) - t, 0.0, 0.08)

## Kaki lain mengenai bola sekian detik lagi.
func menumpu(n: String, lagi: float) -> void:
	lembut.menumpu(1 - kaki_tendang, lagi)
	if flat_speed() > 2.0:      # sambil lari: sesudah kena bola langsung melangkah lagi, bukan berdiri menunggu ayunannya selesai
		_slot_t[_slot] = lagi + float(TUMPU[n][2]) * lerpf(1.0, 0.65, smoothstep(3.0, 7.0, flat_speed()))

## Klip aksi selesai. Tendangan sambil lari langsung disambung langkah berikutnya: kaki tumpu sudah tertinggal di belakang
## dan kaki yang menendang sebentar lagi menapak. Pertemuannya dihaluskan lembut.gd, tidak dilebur dengan pose berdiri di klip.
func _akhiri(i: int) -> void:
	if i == _slot and TUMPU.has(aksi_nama) and flat_speed() > 2.0 and lembut.active:
		tree.set("parameters/aksi%d/request" % i, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		padan.sambung(0.4 if kaki_tendang == 1 else 0.9)
		lembut.picu(13.0)
	else:
		tree.set("parameters/aksi%d/request" % i, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func hentikan_aksi() -> void:
	if tree == null:
		return
	if Mabar.siaran and game != null and not wasit:
		Mabar.kabar("henti", [game.semua.find(self)])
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
	_dorong = Vector3.ZERO
	move_dir = Vector3.ZERO
	_mau = Vector3.ZERO
	_accel = Vector3.ZERO
	stun = 0.0
	aksi_nanti = []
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
	var want := clampf(diff * (9.0 if _dimainkan or role == 0 else 6.0), -rate, rate)
	_yaw_rate = lerpf(_yaw_rate, want, 1.0 - exp(-dt * (30.0 if _dimainkan or role == 0 else 18.0)))
	_putar_badan(dt)
	return diff

func _putar_badan(dt: float) -> void:
	rotation.y = wrapf(rotation.y + _yaw_rate * dt, -PI, PI)
	facing = Vector3(-sin(rotation.y), 0, -cos(rotation.y))

## Menjaga sambil bergeser pelan boleh sepenuhnya menghadap bola. Makin kencang, pinggul makin terbuka ke arah
## larinya: orang tidak bisa berlari 4 meter per detik dengan badan membelakangi jalannya.
func _buka_pinggul(d: Vector3, target: Vector3) -> Vector3:
	var s := maxf(target.length(), flat_speed())
	if s < 2.2 or target.length() < 0.5:
		return d
	var jalan := target.normalized()
	var beda := d.signed_angle_to(jalan, Vector3.UP)
	var batas := lerpf(PI, 1.05, smoothstep(2.2, 3.4, s))
	if absf(beda) <= batas:
		return d
	# lari lurus menjauhi bola: buka ke sisi yang sudah lebih dekat, jangan bolak-balik
	var sisi := signf(beda) if absf(beda) < 2.7 else signf(facing.signed_angle_to(jalan, Vector3.UP))
	return jalan.rotated(Vector3.UP, -(sisi if sisi != 0.0 else 1.0) * batas)

## Putaran yang tersisa diredam, bukan dihentikan seketika.
func _redam_putar(dt: float) -> void:
	_yaw_rate = lerpf(_yaw_rate, 0.0, 1.0 - exp(-dt * 16.0))
	_putar_badan(dt)

## Melompat memotong operan di titik itu, t detik lagi.
func terkam(titik: Vector3, t: float) -> void:
	var d := titik - global_position
	d.y = 0
	terkam_t = 0.42
	terkam_v = d.normalized() * clampf((d.length() - 0.75) / maxf(t, 0.12), 2.0, 6.0)
	stun = 1.25
	tackle_cool = 1.8
	aksi("intersep")

## Terdorong atau terbawa tipuan: lajunya berubah dalam seperempat detik, bukan dalam satu bingkai.
func sentak(beda: Vector3) -> void:
	_dorong += Vector3(beda.x, 0, beda.z)

func luncur_lutut() -> void:
	lutut_t = 1.1
	aksi("lutut")

func luncur() -> void:
	slide_t = 0.55
	julur("sapu", game.ball.global_position if game != null else global_position)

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
		"putar", "congkel_putar":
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
		"congkel_putar":
			# badan melambat, bergeser ke sisi congkelan, lalu melesat berbalik arah
			return gocek_maju * lerpf(maxf(_gocek_v * 0.55, 0.8), -3.8, smoothstep(0.25, 1.0, u)) + gocek_sisi * 2.6 * sin(PI * u)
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
	if gocek_t > 0.0 and gocek_jenis in ["pelangi", "cungkil", "congkel_putar"]:
		var t := float(LAMA_GOCEK[gocek_jenis]) - gocek_t + dt
		var kr := Vector3(gocek_maju.z, 0, -gocek_maju.x)
		var p := global_position + velocity * dt
		if gocek_jenis == "congkel_putar":
			# bola dicongkel melayang melewati kaki lawan yang menjulur, mendarat di belakang arah awal
			var u := clampf(t / 0.72, 0.0, 1.0)
			return _lintas_awal.lerp(p - gocek_maju * 0.52 + gocek_sisi * 0.28 + Vector3(0, 0.13, 0), u) + Vector3(0, 3.4 * u * (1.0 - u), 0)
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

## Kiper menangkap bola setinggi y: berlutut menciduk, memeluk di dada, atau melompat menjemputnya di atas kepala.
func tangkap(y: float) -> void:
	if aksi_nama.begins_with("tangkap") and action_t > 0.0:
		return      # sudah menyambut bola ini
	aksi("tangkap_bawah" if y < 0.42 else ("tangkap_atas" if y > 1.4 else "tangkap"))

## Jarak yang ditempuh badan sesudah t detik terbang, untuk dive_laju 1: lajunya turun dari 1,4 ke 0,6 selama 0,42 detik.
static func tempuh(t: float) -> float:
	return 1.4 * t - 0.952 * t * t

## Badan masih akan bergeser sejauh ini (sumbu z) selama t detik ke depan.
func sisa_terbang(t: float) -> float:
	var kini := 0.42 - dive_t
	return dive_side * dive_laju * (tempuh(minf(kini + t, 0.42)) - tempuh(kini)) if dive_t > 0.0 else 0.0

## Terbang ke sisi z itu sejauh jarak, dan tepat sampai di sana sesudah waktu detik. jenis: "", "bawah", "atas", "dekat".
func terbang(sisi: float, jarak := 2.0, waktu := 0.42, jenis := "") -> void:
	var w := clampf(waktu, 0.14, 0.42)
	dive_laju = jarak / tempuh(w)
	jenis_terbang = jenis
	dive_t = 0.42
	dive_side = sisi
	stun = 1.05
	aksi("terbang_" + (jenis + "_" if jenis != "" else "") + ("ki" if kiri().z * sisi > 0.0 else "ka"), -1.0, clampf(SAAT_ULUR / w, 0.7, 1.5))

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
	if naik != null:
		return
	if boneka:
		for i in 2:
			if _slot_t[i] > 0.0:
				_slot_t[i] -= dt
				if _slot_t[i] <= 0.0:
					_akhiri(i)
		return
	kick_cool = maxf(0.0, kick_cool - dt)
	tackle_cool = maxf(0.0, tackle_cool - dt)
	stun = maxf(0.0, stun - dt)
	if not aksi_nanti.is_empty() and stun <= 0.05:
		aksi(aksi_nanti[0], aksi_nanti[1], aksi_nanti[2])
	action_t = maxf(0.0, action_t - dt)
	_aksi_umur += dt
	if role == 0 and aksi_nama in SAMBILAN and flat_speed() > 1.1:      # sudah harus melangkah: kakinya kembali ke langkah, tidak meluncur
		hentikan_aksi()
		aksi_nama = ""
	gocek_cool = maxf(0.0, gocek_cool - dt)
	jurus_cool = maxf(0.0, jurus_cool - dt)
	rantai_t = maxf(0.0, rantai_t - dt)
	_maju_lintas(dt)
	ledak_t = maxf(0.0, ledak_t - dt)
	if gocek_t > 0.0 and (stun > 0.0 or siap or game.ball.holder != self):
		gocek_t = 0.0
	for i in 2:
		if _slot_t[i] > 0.0:
			_slot_t[i] -= dt
			if _slot_t[i] <= 0.0:
				_akhiri(i)
	var v := Vector3(velocity.x, 0, velocity.z)
	var v0 := v
	_niat_arah = facing
	_hadap_ada = hadap != null
	if slide_t > 0.0:
		slide_t -= dt
		v = v.lerp(facing * lerpf(1.2, 8.8, pow(clampf(slide_t / 0.55, 0.0, 1.0), 0.8)), 1.0 - exp(-dt * 22.0))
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
		if hadap != null:      # dada tetap ke arah bola selama melayang
			var lihat: Vector3 = hadap - global_position
			lihat.y = 0
			if lihat.length() > 0.4:
				_turn_toward(lihat.normalized(), dt, 9.0)
		v = Vector3(0, 0, dive_side * dive_laju * lerpf(0.6, 1.4, clampf(dive_t / 0.42, 0.0, 1.0)))
	elif gocek_t > 0.0:
		gocek_t -= dt
		v = v.lerp(_laju_gocek(), 1.0 - exp(-dt * 24.0))
		if gocek_jenis == "tarik" and _fase_gocek() > 0.25:
			_turn_toward((-gocek_maju + kiri() * 0.05).normalized(), dt, 13.0)
		if gocek_jenis == "tembok" and gocek_t > 0.8 and lama_gocek("tembok") - gocek_t < 0.13:
			_lintas_awal = game.ball.global_position
		var putaran: float = 1.0 if gocek_jenis == "putar" else (0.5 if gocek_jenis == "congkel_putar" else (0.0 if LAMA_GOCEK.has(gocek_jenis) else float(Gaya.DAFTAR[gocek_jenis].get("putar", 0.0))))
		if putaran != 0.0:
			# putar: satu putaran penuh; congkel_putar: setengah putaran, keluar menghadap berlawanan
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
			# Napas menipis membuat sprint melambat bertahap, paling lambat 85 persen,
			# supaya mengoper dan bergantian sprint terasa untungnya tanpa menghukum pemula.
			spd = sprint_speed * (1.0 - 0.09 * game.lelah(self)) * lerpf(0.85, 1.0, clampf(stamina / 0.5, 0.0, 1.0))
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
			kunci = 0.55 if not _searah_tendang() else (0.62 if aksi_nama == "tembak" else 0.8)
		elif action_t > 0.0:
			kunci = 0.0 if wasit else (0.35 if not TUMPU.has(aksi_nama) or not _searah_tendang() else (0.5 if aksi_nama == "tembak" else 0.75))
		if lintas != "":
			spd = 2.0
			want = Vector3.ZERO if lintas == "salto" else want
		if luwes and hadap == null and not siap and lintas == "" and stun <= 0.0 and gocek_t <= 0.0:
			v = _laju_luwes(dt, v, want, spd * kunci)
		else:
			_gas = 0.0
			var target := want * spd * kunci
			var cur := v.length()
			if siap and arah_tendang.length() > 0.1:
				_turn_toward(arah_tendang, dt, 20.0)
			elif hadap != null and lintas == "" and not sprint_now and stun <= 0.0:
				# tetap menghadap bola: mundur dan bergeser lebih lambat daripada maju
				var d: Vector3 = hadap - global_position
				d.y = 0
				if d.length() > 0.15:
					d = d.normalized()
					if role != 0:
						d = _buka_pinggul(d, target)
					_turn_toward(d, dt, 7.0 if role == 0 else 5.6)
					_niat_arah = d
				if target.length() > 0.1:
					target *= lerpf(0.66, 1.0, clampf(target.normalized().dot(facing) * 0.5 + 0.5, 0.0, 1.0))
			elif want.length() > 0.12 and stun <= 0.0 and not siap:
				_niat_arah = want.normalized()
				var lincah := lerpf(PUTAR_ORANG if _dimainkan else PUTAR_NPC, 6.2, clampf(cur / sprint_speed, 0.0, 1.0))
				lincah = minf(lincah, (CENGKERAM_ORANG if bawa or _dimainkan else CENGKERAM) / maxf(cur, 1.0))      # makin kencang, makin lebar beloknya
				var diff := _turn_toward(want.normalized(), dt, 2.6 if lintas != "" else lincah)
				# belok tajam saat kencang: tancap rem dulu, baru meledak ke arah baru
				if absf(diff) > 1.5 and cur > 3.0:
					target *= 0.25
				else:
					# badan masih membelakangi tujuan: berputar di tempat, jangan melangkah ke arah yang salah dulu
					target = facing * target.length() * 0.7 * maxf(0.0, cos(diff)) + target * 0.3
			else:
				_redam_putar(dt)
			# percepatan mengikuti selisih kecepatan: awal meledak, akhir melandai
			var maju := target.length() > cur
			var gas := (15.0 if ledak_t <= 0.0 else 24.0) if maju else 16.0
			var tenaga := 26.0
			var lepas := not _dimainkan and role != 0 and not bawa and stun <= 0.0
			if lepas:
				# berpindah posisi tanpa bola: tenaga secukupnya, badan sempat memindahkan berat. Mengejar bola tetap meledak
				gas = 11.5 if sprint_now else 8.5
				tenaga = 13.0
			var a := (target - v) * (6.5 if maju else 7.5)
			if hadap == null and cur > 1.5 and stun <= 0.0 and not siap and lintas == "" and role != 0:
				# lari menikung: laju ke samping badan dibuang kuat-kuat supaya kaki tidak meluncur menyamping,
				# sedangkan laju ke depan berubah pelan
				var kr := kiri()
				var cengkeram := CENGKERAM if lepas else CENGKERAM_ORANG
				a = facing * clampf(a.dot(facing), -gas, gas) + kr * clampf(-v.dot(kr) * 9.0 + (target - v).dot(kr) * 2.0, -cengkeram, cengkeram)
				tenaga = maxf(tenaga, 20.0)
			else:
				a = a.limit_length(gas)
			_accel = _accel.lerp(a, 1.0 - exp(-dt * tenaga))
			v += _accel * dt
		_niat = want * spd * kunci
	if slide_t > 0.0 or terkam_t > 0.0 or lutut_t > 0.0 or dive_t > 0.0 or gocek_t > 0.0:
		_niat = v
	var dr := _dorong * (1.0 - exp(-dt * 12.0))
	_dorong -= dr
	velocity = Vector3(v.x + dr.x, 0, v.z + dr.z)
	move_and_slide()
	var p := global_position
	p.y = 0
	p.x = clampf(p.x, -batas.x, batas.x)
	p.z = clampf(p.z, -batas.y, batas.y)
	global_position = p
	hadap = null
	_condong(dt, (v - v0) / maxf(dt, 0.001))

## Orang di kampung, bukan di lapangan: jalannya santai dan berbobot.
func pakai_luwes() -> void:
	luwes = true
	siklus.longgar = true
	padan.sigap = 3.6

## Jelajah: badan punya berat. Laju naik dan turun bertahap, belokannya melengkung dan makin lebar kalau kencang,
## dan putar balik dari lari direm dulu. Tenaganya sendiri juga naik bertahap, jadi tidak ada sentakan di awal dan akhir.
func _laju_luwes(dt: float, v: Vector3, want: Vector3, spd: float) -> Vector3:
	var s := v.length()
	var ingin := want.length() * spd
	var balik := 0.0
	if want.length() > 0.1:
		_niat_arah = want.normalized()
		var beda := wrapf(atan2(-want.x, -want.z) - rotation.y, -PI, PI)
		var putar := lerpf(6.4, 2.5, smoothstep(0.6, 6.4, s))
		balik = smoothstep(1.3, 2.1, absf(beda)) * smoothstep(1.8, 3.2, s)
		if balik > 0.0:
			ingin *= 1.0 - balik
			putar = lerpf(putar, 3.4, balik)
		else:
			ingin *= clampf(cos(beda) * 1.15, 0.12, 1.0)
		_yaw_rate = move_toward(_yaw_rate, clampf(beda * 6.5, -putar, putar), dt * 34.0)
	else:
		_yaw_rate = move_toward(_yaw_rate, 0.0, dt * 26.0)
	_putar_badan(dt)
	var maju := v.dot(facing)
	var kr := kiri()
	var samping := v.dot(kr) * exp(-dt * 13.0)
	var rem := lerpf(6.0, 9.5, maxf(balik, 1.0 - smoothstep(0.2, 1.0, ingin)))
	_gas = move_toward(_gas, clampf((ingin - maju) * 7.0, -rem, lerpf(9.0, 4.6, smoothstep(0.4, 5.0, maju))), dt * 70.0)
	maju += _gas * dt
	if ingin <= 0.0 and absf(maju) < 0.05:
		maju = 0.0
		_gas = 0.0
	return facing * maju + kr * samping

## Bola ditendang ke arah larinya: larinya tidak perlu dihentikan.
func _searah_tendang() -> bool:
	return flat_speed() > 1.5 and arah_tendang.length() > 0.1 and velocity.normalized().dot(arah_tendang.normalized()) > 0.5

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
	# rekaman ulangan memotret semua orang, juga yang sedang di luar kamera: kamera ulangan melihat dari sudut lain
	if tampak or _tunda > 0.05 or game.ulangan != null and game.ulangan.memotret():
		# Bingkai tersendat atau pemain baru masuk layar: pose dimajukan
		# dalam potongan 60 Hz, bukan satu lompatan besar yang menyentak.
		# Sentakan panjang tidak dikejar tanpa batas: maksimal tiga
		# potongan animasi per bingkai, sisa waktu visual dibuang supaya
		# beban CPU tidak melonjak sesudah sentakan.
		var sisa := minf(_tunda, 3.0 / 60.0)
		while sisa > 0.0:
			var potong := minf(sisa, 1.0 / 60.0)
			tree.advance(potong)
			sisa -= potong
		_tunda = 0.0
	if tampak:
		var t := _sikap_tangan()
		tangan.langkah(dt, t[0], t[1], jauh > 16.0)

## Sikap jari saat tidak ada aksi khusus.
func _sikap_tangan() -> Array:
	if naik != null:
		return ["genggam", "genggam"]
	if lapis_lengan == "pegang":
		return ["peluk", "peluk"]
	if lapis_lengan == "minum":
		return ["santai", "genggam"]
	if lapis_lengan == "pesawat":
		return ["rapat", "rapat"]
	if lapis_lengan == "minta":
		return ["genggam", "buka"]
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
		if luwes:      # menikung sambil lari: badan rebah ke dalam tikungan
			tx = clampf(a.dot(facing) * 0.012, -0.13, 0.11)
			tz = clampf(-a.dot(kiri()) * 0.0115, -0.19, 0.19)
		else:          # laga: rebah saat menikung dan mengerem dari lari, tetap tegak saat bergeser kecil
			var lari := smoothstep(2.2, 4.8, Vector2(velocity.x, velocity.z).length()) if role != 0 else 0.0
			tx = clampf(a.dot(facing) * lerpf(0.008, 0.0105, lari), -0.12, 0.10)
			tz = clampf(-a.dot(kiri()) * lerpf(0.007, 0.0095, lari), -lerpf(0.09, 0.16, lari), lerpf(0.09, 0.16, lari))
	var tujuan := Vector2(tx, tz)
	var sisa := dt
	while sisa > 0.0:
		var potong := minf(sisa, 1.0 / 60.0)
		_lean_v += ((tujuan - _lean) * 150.0 - _lean_v * 19.0) * potong
		_lean += _lean_v * potong
		sisa -= potong
	model.rotation.x = -_lean.x
	model.rotation.z = -_lean.y
	if Medan.berlapis():
		_pijak_lantai(dt)

## Jelajah: badan naik setinggi lantai yang diinjak (gang semen, trotoar, teras). Letak dan tabrakannya tetap di tanah.
var alas := 0.0
var _alas_mau := 0.0
var _alas_di := Vector3.INF
func _pijak_lantai(dt: float) -> void:
	var p := global_position
	var geser := absf(p.x - _alas_di.x) + absf(p.z - _alas_di.z)
	if geser > 0.08:
		_alas_mau = maxf(0.0, Medan.alas(p.x, p.z) - p.y)
		_alas_di = p
	alas = _alas_mau if geser > 1.5 else lerpf(alas, _alas_mau, 1.0 - exp(-dt * 16.0))
	model.position.y = alas
	lembut.alas = alas

## Sepatu berdecit saat berbelok tajam atau berhenti mendadak dari lari.
## Dipisah sebagai fungsi murni supaya ambangnya bisa diuji tanpa laga.
static func decit_perlu(v_lalu: Vector3, v_kini: Vector3) -> bool:
	var a := Vector3(v_lalu.x, 0, v_lalu.z)
	var b := Vector3(v_kini.x, 0, v_kini.z)
	if a.length() < 3.2:
		return false
	if b.length() <= 1.2:
		return true
	return b.length() >= 2.0 and a.angle_to(b) > 1.0

## Fase langkah kaki. Bola saat digiring ikut fase ini, jadi dipisah dari pose agar bisa diuji tanpa gambar.
func maju_fase(dt: float) -> void:
	_decit_t = maxf(0.0, _decit_t - dt)
	if _decit_t <= 0.0 and slide_t <= 0.0 and dive_t <= 0.0 and dekat_bola() and decit_perlu(_vel_lalu, velocity):
		# Di gedung decitnya jelas, di gang dan lapangan luar cukup lirih.
		# Volumenya ikut jalur Efek di Atur, Suara.
		Suara.main("decit", randf_range(0.55, 0.85) if Suara.dalam_gedung else randf_range(0.2, 0.35), randf_range(0.92, 1.1), global_position)
		_decit_t = 0.45
	_vel_lalu = velocity
	var vb := Vector2(velocity.dot(kiri()), velocity.dot(facing)) / ukuran
	var niat := Vector2(_niat.dot(kiri()), _niat.dot(facing)) / ukuran
	var yaw := facing.signed_angle_to(_niat_arah, Vector3.UP) if _niat_arah.length() > 0.1 else 0.0
	var lepas: bool = siklus.langkah(dt, vb, niat, _yaw_rate, boleh_ajek(), gait_phase)
	if lepas:
		padan.sambung(siklus.fase)
	if siklus.penuh():
		pass      # rekaman bebas tidak terlihat: tidak perlu dicari
	elif padan.langkah(dt, vb, niat, yaw, _yaw_rate, _hadap_ada and tegang > 0.45 or waspada and flat_speed() < 0.9 and game.ball.holder != self, rotation.y) and lembut != null:
		lembut.picu(11.0)
		if Suara.dalam_gedung and flat_speed() > 3.4 and dekat_bola():
			Suara.main("decit", randf_range(0.4, 1.0), randf_range(0.9, 1.12), global_position)
	var tadi := gait_phase
	gait_phase = siklus.fase if siklus.w > 0.5 else padan.fase()
	# kaki menapak dua kali tiap putaran langkah
	if (gait_phase < tadi - 0.5 or tadi < 0.5 and gait_phase >= 0.5) and flat_speed() > 2.4 and dekat_bola():
		Suara.main("langkah", clampf(flat_speed() / 7.5, 0.3, 1.0), randf_range(0.9, 1.1), global_position)

## Berjalan atau berlari biasa: boleh memakai putaran langkah yang ajek.
func boleh_ajek() -> bool:
	return naik == null and not boneka and stun <= 0.0 and gocek_t <= 0.0 and slide_t <= 0.0 and dive_t <= 0.0 and lutut_t <= 0.0 and terkam_t <= 0.0 \
		and lintas == "" and action_salto <= 0.0 and not siap and not (_hadap_ada and tegang > 0.45)

## Sedang tidak beraksi apa pun: klipnya boleh ditambahi gerak kecil.
func lembut_boleh() -> bool:
	return _slot_t[0] <= 0.0 and _slot_t[1] <= 0.0 and gocek_t <= 0.0 and lintas == "" and lutut_t <= 0.0 and slide_t <= 0.0 \
		and dive_t <= 0.0 and stun <= 0.0 and action_salto <= 0.0 and not siap and game.celebrate_p != self

## Langkah pemain yang jauh dari bola tidak perlu dibunyikan.
func dekat_bola() -> bool:
	return tampak and game != null and game.ball != null and global_position.distance_squared_to(game.ball.global_position) < 20.0

func _update_anim(dt: float) -> void:
	if tree == null or game == null:
		return
	var s := flat_speed()
	action_salto = maxf(0.0, action_salto - dt)
	if naik != null:      # di sepeda: badan di bawahnya diam, kakinya dari naik.gd
		s = 0.0
		velocity = Vector3.ZERO
		_niat = Vector3.ZERO
	maju_fase(dt)
	if naik != null:
		velocity = facing * float(naik.laju)
	_tegang_w = move_toward(_tegang_w, tegang, dt * 3.0)
	_lapis_w = move_toward(_lapis_w, 1.0 if lapis_lengan != "" else 0.0, dt * 7.0)
	if lapis_lengan != "":
		(_bt.get_node("lapis_klip") as AnimationNodeAnimation).animation = "g/" + lapis_lengan
	if siklus.w < 1.0:
		tree.set("parameters/t_bebas/seek_request", padan.detik())
	if siklus.w > 0.0:
		for i in 2:
			var klip: String = "g/" + Siklus.TITIK[siklus.bawah + i][0]
			if _ajek_klip[i] != klip:
				_ajek_klip[i] = klip
				(_bt.get_node("ajek%d" % i) as AnimationNodeAnimation).animation = klip
			tree.set("parameters/t_ajek%d/seek_request" % i, siklus.fase * Siklus.DURASI)
		_setel(&"parameters/ajek/blend_amount", siklus.campur)
	_setel(&"parameters/langkah/blend_amount", siklus.w)
	if role == 0:
		_setel(&"parameters/tangan_kiper/blend_amount", 0.0 if game.ball.holder == self else snappedf(_tegang_w, 0.02))
		_kuda_w = move_toward(_kuda_w, 0.0 if game.ball.holder == self else smoothstep(0.7, 0.95, tegang) * (1.0 - smoothstep(0.25, 0.7, s)), dt * 4.0)
		_setel(&"parameters/kuda_kiper/blend_amount", smoothstep(0.0, 1.0, _kuda_w))
	_setel(&"parameters/lapis/blend_amount", _lapis_w)
	if _ulur_t > 0.0:
		_ulur_t -= dt
		if _ulur_t <= 0.0:
			tree.set("parameters/aksi_ts%d/scale" % _slot, 1.0)
	_rupa.ekspresi = _raut(s)
	lirik.sasaran = game.ball.global_position if tatap == null else tatap
	if tatap == null and role != 0 and game.ball.holder == self and s > 1.5:
		# menggiring: mata bergantian ke bola dan ke depan, bukan menunduk terus
		_dongak_t += dt
		var naik_ := smoothstep(-0.35, 0.45, sin(_dongak_t * 2.3) + 0.4 * sin(_dongak_t * 1.1 + 0.8)) * smoothstep(1.5, 3.5, s) * 0.9
		lirik.sasaran = lirik.sasaran.lerp(global_position + facing * 7.0 + Vector3(0, 1.3 * ukuran, 0), naik_)
	lirik.kuat = 0.0 if (action_salto > 0.0 or _buta_t > 0.0 or slide_t > 0.0 or dive_t > 0.0 or stun > 0.3 or lapis_lengan == "pegang" or game.celebrate_p == self) else 1.0
	if not (wasit or keluar):
		_atur_giring(s, dt)
	if wasit or keluar:
		raih.active = false
	elif role == 0:
		_atur_raih(dt)
	else:
		_atur_tahan()
		raih.active = tampak and (raih.sibuk() or raih.tahan[0] + raih.tahan[1] > 0.0)      # biasanya tidak perlu dihitung
	lembut.napas = lerpf(1.0, 0.25, clampf(stamina, 0.0, 1.0)) if jauh < 18.0 else 0.0
	lembut.laju_badan = s
	# lengan dan berat badan tetap hidup saat berhenti: penuh kalau membawa bola atau menjaga, setengah kalau hanya menunggu
	var bebas := role != 0 and not wasit and not keluar and lapis_lengan == "" and lembut_boleh()
	lembut.siaga = (1.0 - smoothstep(1.2, 3.2, s)) * (1.0 if game.ball.holder == self or _tegang_w > 0.4 or waspada else 0.55) if bebas else 0.0
	lembut.kuda = 1.0 - smoothstep(0.7, 2.0, s) if bebas and waspada and game.ball.holder != self else 0.0
	lembut.laju_dunia = velocity
	lembut.ajek = siklus.w
	lembut.belok = _yaw_rate
	lembut.fase = gait_phase
	lembut.membumi = _slot_t[0] <= 0.0 and _slot_t[1] <= 0.0 and lintas == "" and gocek_t <= 0.0 and lutut_t <= 0.0
	padan.hemat = not tampak or jauh > 20.0
	lembut.tapak = (Settings.quality > 0 or jauh < 22.0) and not (Rupa.hemat_cpu and jauh > 10.0) and action_salto <= 0.0 and slide_t <= 0.0 and dive_t <= 0.0 and stun < 0.5
	_buta_t = maxf(0.0, _buta_t - dt)
	if slide_t > 0.0 or (action_salto > 0.0 and aksi_nama in ["lutut", "intersep"] and s > 1.5):
		_dust_t -= dt
		if _dust_t <= 0.0:
			_dust_t = 0.07
			Efek.debu_luncur(game, global_position + facing * 0.2, facing)
	elif s > 6.0 and Settings.quality > 0 and not Rupa.hemat_cpu:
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
			else:
				cara = [[0.0, "punggung"], [0.0, "punggung"]]      # kaki yang menendang diurus lembut.gd _sambut
		elif b.visible and kick_cool <= 0.0 and (b.global_position - global_position).length_squared() < 9.0:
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
	raih.sigap = aksi_nama.begins_with("tangkap") and _aksi_umur < 0.55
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
			if t > -0.04 and t < (0.6 if raih.terbang_t > 0.0 else 0.38):
				# bola tinggi disambut lebih jauh di depan muka, dengan badan tegak
				var tinggi := smoothstep(1.15, 1.7, pos.y + v.y * t - 4.9 * t * t)
				t = maxf(t - lerpf(0.34, 0.52, tinggi) / datar, 0.0)
				var p := pos + v * t - Vector3(0, 4.9 * t * t, 0)
				p.y = maxf(p.y, 0.11)
				raih.titik = p
				raih.kuat = 1.0
				if Vector2(p.x - global_position.x, p.z - global_position.z).length() < 0.9:
					jongkok = 1.0 - smoothstep(0.25, 0.95, p.y) - 0.5 * tinggi
	if dive_t > 0.0 or stun > 0.2 or siap or _aksi_umur < 0.7 and (aksi_nama.begins_with("tangkap_") or aksi_nama.begins_with("blok_kiper") or aksi_nama.begins_with("lempar")):
		jongkok = 0.0      # klipnya sendiri sudah merendah
	else:
		jongkok *= 1.0 - 0.45 * _kuda_w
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
	if raut != "":
		return raut
	if wasit:
		return "fokus" if tatap != null else "biasa"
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
