extends RefCounted
## Daftar gocekan. Pose dan jalur bolanya ditulis di tools/bake_gerakan.gd (klip <id>_ki dan <id>_ka).
##  jalan  [[bagian waktu, laju maju, laju ke samping], ...] dalam meter per detik
##  putar  berapa putaran badan, positif ke arah keluar
##  akhir  "sisi": keluar menghadap samping
##  pamer  gaya untuk memancing: sorakan warga lebih besar, tetapi bola tidak lama terlindung

const TEMPAT := ["depan", "samping", "belakang", "atas", "bawah", "geser", "dua", "tiga"]
const NAMA_TEMPAT := {"depan": "Ketuk, stik ke depan", "samping": "Ketuk, stik ke samping", "belakang": "Ketuk, stik ke belakang",
	"atas": "Geser tombol ke atas", "bawah": "Geser tombol ke bawah", "geser": "Geser tombol ke samping", "dua": "Ketukan kedua", "tiga": "Ketukan ketiga"}
const BAWAAN := {"depan": "stepover", "samping": "feint", "belakang": "tarik", "atas": "pelangi", "bawah": "palsu_tembak", "geser": "elastico", "dua": "putar", "tiga": "sombrero"}
const SAMPING := [[0.0, 2.4, -0.4], [0.45, 1.8, 0.2], [0.72, 2.8, 4.2], [1.0, 4.6, 2.6]]
const LOMPATI := [[0.0, 2.6, 0.0], [0.3, 2.4, 0.0], [0.5, 4.6, 1.6], [0.8, 5.4, 0.8], [1.0, 5.2, -0.8]]
const DIAM := [[0.0, 0.4, 0.0], [0.3, 0.0, 0.0], [1.0, 0.6, 0.0]]
# yang tanpa "jalan" punya hitungan sendiri di player.gd; "bola" di situ hanya untuk contoh di menu
const DAFTAR := {
	"stepover": {"nama": "Stepovers", "arti": "Kaki kanan lalu kiri melingkari bola", "lama": 0.8, "jalan": [[0.0, 3.0, -0.4], [0.6, 2.8, 0.4], [0.8, 3.4, 3.8], [1.0, 5.0, 2.4]]},
	"feint": {"nama": "Body Feint", "arti": "Badan menipu ke satu sisi, bola ke sisi lain", "lama": 0.52, "jalan": [[0.0, 2.6, -1.0], [0.45, 2.0, -1.4], [0.65, 3.2, 4.6], [1.0, 4.8, 3.0]]},
	"elastico": {"nama": "Flip Flap (Elastico)", "arti": "Dicolek keluar, disambar balik ke dalam", "bola": [[0.0, -0.1, 0.105, 0.42, 0.0], [0.13, -0.42, 0.105, 0.42, 0.0], [0.22, -0.3, 0.105, 0.42, 0.0], [0.34, 0.22, 0.105, 0.42, 0.0], [0.5, 0.2, 0.105, 0.42, 0.0]]},
	"putar": {"nama": "Roulette (Marseille Turn)", "arti": "Injak bola, badan berputar penuh", "bola": [[0.0, 0.0, 0.105, 0.42, 0.0], [0.2, 0.0, 0.105, 0.2, 0.0], [0.42, 0.0, 0.105, 0.18, 0.0], [0.68, 0.0, 0.105, 0.44, 0.0]]},
	"hocus": {"nama": "Hocus Pocus", "arti": "Bola diselipkan lewat belakang kaki tumpu", "lama": 0.66, "jalan": SAMPING},
	"mcgeady": {"nama": "McGeady Spin", "arti": "Injak lalu berputar keluar, membawa bola menjauh", "lama": 0.74, "putar": -1.0, "jalan": [[0.0, 2.4, 0.0], [0.4, 2.0, 1.6], [0.75, 3.0, 2.8], [1.0, 4.8, 1.2]]},
	"berba": {"nama": "Berba Spin", "arti": "Bola lewat satu sisi, badan berputar lewat sisi lain", "lama": 0.86, "putar": 1.0, "jalan": [[0.0, 2.6, 0.0], [0.3, 3.0, 3.0], [0.6, 5.0, 1.0], [1.0, 5.6, -2.0]]},
	"chop": {"nama": "Ronaldo Chop", "arti": "Sambil lari, bola dipotong ke samping di belakang kaki tumpu", "lama": 0.5, "akhir": "sisi", "jalan": [[0.0, 4.4, 0.0], [0.45, 2.2, 0.8], [1.0, 0.4, 5.2]]},
	"tarik": {"nama": "Drag Back", "arti": "Bola ditarik telapak, lalu berbalik", "bola": [[0.0, -0.1, 0.105, 0.46, 0.0], [0.1, -0.12, 0.105, 0.46, 0.0], [0.36, -0.12, 0.105, -0.1, 0.0], [0.52, 0.0, 0.105, 0.4, 0.0]]},
	"palsu_tembak": {"nama": "Fake Shot", "arti": "Ancang-ancang menembak, lalu dipotong ke samping", "lama": 0.64, "jalan": [[0.0, 2.2, 0.0], [0.5, 0.9, 0.0], [0.75, 1.6, 3.8], [1.0, 4.4, 3.4]]},
	"palsu_oper": {"nama": "Fake Pass", "arti": "Pura-pura mengoper sambil menoleh, bola dibawa sebaliknya", "lama": 0.52, "jalan": [[0.0, 2.2, -0.3], [0.5, 1.6, 0.0], [0.72, 2.6, 4.2], [1.0, 4.6, 3.0]]},
	"gulir": {"nama": "Ball Roll", "arti": "Bola digulirkan telapak melintang badan", "lama": 0.5, "jalan": [[0.0, 2.4, 0.8], [0.3, 2.0, 3.6], [0.7, 2.6, 3.8], [1.0, 4.4, 1.6]]},
	"tumit": {"nama": "Heel to Heel Flick", "arti": "Tumit ke tumit, lalu melesat lurus", "lama": 0.62, "jalan": [[0.0, 3.2, 0.0], [0.5, 2.8, 0.0], [0.75, 6.0, 0.3], [1.0, 6.8, 0.0]]},
	"panna": {"nama": "Panna (Nutmeg)", "arti": "Bola lewat di antara kaki lawan, kamu memutar di sampingnya", "lama": 0.82, "jalan": [[0.0, 3.0, 0.0], [0.3, 4.4, 3.8], [0.7, 5.8, 0.6], [1.0, 5.8, -2.8]]},
	"pelangi": {"nama": "Rainbow Flick", "arti": "Bola dicungkil tumit melewati kepala"},
	"palsu_pelangi": {"nama": "Fake Back Rainbow", "arti": "Seperti mau pelangi, bola malah dibelokkan", "lama": 0.82, "jalan": [[0.0, 2.8, 0.0], [0.5, 1.2, 0.0], [0.75, 2.4, 4.0], [1.0, 4.8, 2.4]]},
	"sombrero": {"nama": "Sombrero Flick", "arti": "Bola dicungkil melewati kepala lawan", "lama": 1.1, "jalan": LOMPATI},
	"tembok": {"nama": "Wall Beat", "arti": "Dipantulkan ke papan pinggir, disambut lagi. Harus dekat garis samping", "lama": 0.95, "jalan": [[0.0, 2.8, 0.0], [0.3, 4.6, 0.0], [1.0, 5.6, 0.0]]},
	"injak_bola": {"nama": "Stand on Ball", "arti": "Berdiri di atas bola sambil berkacak pinggang", "lama": 1.5, "pamer": true, "jalan": DIAM},
	"blanco": {"nama": "Blanco Hop", "arti": "Bola dijepit dua kaki lalu melompat", "lama": 0.64, "jalan": [[0.0, 2.4, 0.0], [0.3, 4.2, 0.0], [0.8, 4.6, 0.0], [1.0, 4.4, 0.0]]},
	"leher": {"nama": "Neck Stall", "arti": "Bola diangkat dan ditahan di tengkuk", "lama": 2.3, "pamer": true, "jalan": DIAM},
	"keliling": {"nama": "Around the World", "arti": "Kaki mengelilingi bola di udara", "lama": 1.34, "pamer": true, "jalan": DIAM},
	"toe": {"nama": "Toe Chop", "arti": "Ujung kaki memotong bola tajam ke samping", "lama": 0.42, "akhir": "sisi", "jalan": [[0.0, 3.8, 0.0], [0.4, 0.9, 0.6], [1.0, 0.4, 5.4]]},
	"tiktak": {"nama": "Ginga Tic-Tac", "arti": "Bola bolak-balik di antara kaki sambil bergoyang", "lama": 0.88, "jalan": [[0.0, 1.8, 0.0], [0.7, 1.6, 0.0], [0.85, 2.8, 4.2], [1.0, 4.6, 3.0]]},
	"gaucho": {"nama": "Gaucho", "arti": "Elastico dengan bola melayang", "lama": 0.72, "jalan": [[0.0, 2.6, 0.0], [0.35, 2.0, -2.0], [0.65, 2.8, 5.0], [1.0, 4.8, 2.8]]},
	"fenomeno": {"nama": "O Fenomeno", "arti": "Dua kali melingkari bola, lalu melesat", "lama": 0.96, "jalan": [[0.0, 3.4, -0.4], [0.6, 3.0, 0.2], [0.76, 5.0, 3.6], [1.0, 7.2, 1.4]]},
	"hotstep": {"nama": "Hot Stepper", "arti": "Injakan cepat bergantian di atas bola", "lama": 0.84, "jalan": [[0.0, 1.4, 0.0], [0.65, 0.8, 0.0], [0.82, 2.4, 4.2], [1.0, 4.6, 3.0]]},
	"raja": {"nama": "The King", "arti": "Dicungkil dari belakang kaki tumpu melewati lawan", "lama": 1.12, "jalan": LOMPATI},
	"romy": {"nama": "Romy", "arti": "Diseret keluar, lalu disodok ujung kaki", "lama": 0.6, "jalan": [[0.0, 2.4, -0.4], [0.5, 1.6, -0.9], [0.75, 4.2, 3.0], [1.0, 6.2, 1.8]]},
}

static func sah(t) -> Dictionary:
	var out := {}
	for k in TEMPAT:
		var v = t.get(k) if t is Dictionary else null
		out[k] = v if v is String and DAFTAR.has(v) else BAWAAN[k]
	return out

static func laju(jenis: String, u: float) -> Vector2:
	var a: Array = DAFTAR[jenis]["jalan"]
	for i in range(1, a.size()):
		if u <= a[i][0]:
			var w := (u - float(a[i - 1][0])) / (float(a[i][0]) - float(a[i - 1][0]))
			return Vector2(lerpf(a[i - 1][1], a[i][1], w), lerpf(a[i - 1][2], a[i][2], w))
	return Vector2(a[-1][1], a[-1][2])

## Titik jalur [detik, kiri, tinggi, maju, lengkung] pada detik t.
static func titik(jalur: Array, t: float) -> Vector3:
	var p: Array = jalur[0]
	for k in jalur:
		if t <= k[0]:
			var d := float(k[0]) - float(p[0])
			var u := (t - float(p[0])) / d if d > 0.001 else 1.0
			return Vector3(p[1], p[2], p[3]).lerp(Vector3(k[1], k[2], k[3]), u) + Vector3(0, 4.0 * float(k[4]) * u * (1.0 - u), 0)
		p = k
	return Vector3(p[1], p[2], p[3])
