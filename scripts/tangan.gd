extends RefCounted
## Jari pemain: menggenggam saat berlari, membuka saat jatuh, menangkap bola, menunjuk, melambai, dan seterusnya.
## Geraknya dari Handcraft (MIT), dipindahkan ke kerangka kita oleh tools/bake_tangan.gd,
## ditambah dua sikap dari tools/bake_jepit.gd.
## Tulang jari tidak pernah disentuh klip badan, jadi pose terakhir tetap menempel tanpa dihitung ulang.

const DATA := preload("res://assets/tangan.res")
const JARI := ["index", "middle", "ring", "pinky", "thumb"]

# sikap: [gerak, dari detik, sampai detik, laju, berulang, kecepatan melebur]. Yang tidak berulang berhenti di detik akhir.
const SIKAP := {
	"santai": ["Lemas", 0.0, 3.7, 0.8, true, 5.0],
	"gemas": ["Fidget", 0.0, 3.7, 1.0, true, 5.0],
	"genggam": ["Catch", 1.25, 1.4, 1.0, false, 6.0],
	"kepal": ["Resolve", 1.2, 1.95, 3.0, false, 14.0],
	"buka": ["Halt", 0.4, 0.8, 1.6, false, 9.0],
	"rapat": ["Halt", 1.2, 1.5, 1.0, false, 8.0],
	"siap": ["Catch", 0.35, 0.55, 1.0, false, 9.0],
	"tangkap": ["Catch", 0.8, 1.4, 1.8, false, 20.0],
	"peluk": ["Catch", 1.3, 1.45, 1.0, false, 9.0],
	"lempar": ["Toss", 0.5, 1.3, 1.6, false, 14.0],
	"tunjuk": ["Point", 0.3, 0.9, 1.6, false, 12.0],
	"panggil": ["Beckon", 0.3, 2.2, 1.3, true, 12.0],
	"jempol": ["Approve", 0.3, 1.5, 1.3, false, 12.0],
	"dua": ["Two", 0.35, 1.35, 1.6, false, 12.0],
	"lambai": ["Wave", 0.35, 2.0, 1.2, true, 12.0],
	"jepit": ["Kartu", 0.0, 0.05, 1.0, false, 12.0],      # wasit memegang kartu, lihat tools/bake_jepit.gd
	"kipas": ["Fan", 0.3, 2.0, 1.2, true, 9.0],
}

# aksi badan -> [[mulai detik, tangan kiri, tangan kanan], ...]
const AKSI := {
	"sapu": [[0.0, "buka", "buka"]], "sapu_l": [[0.0, "buka", "buka"]], "sandung": [[0.0, "buka", "buka"]], "jatuh": [[0.0, "buka", "buka"], [0.95, "genggam", "genggam"]],
	"intersep": [[0.0, "buka", "buka"], [0.95, "genggam", "genggam"]], "blok": [[0.0, "rapat", "rapat"]],
	"bahu_ki": [[0.0, "kepal", "kepal"]], "bahu_ka": [[0.0, "kepal", "kepal"]], "salto": [[0.0, "buka", "buka"]], "salto_gol": [[0.0, "kepal", "kepal"], [0.35, "buka", "buka"], [1.3, "kepal", "kepal"]],
	"terbang_ki": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]], "terbang_ka": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]],
	"terbang_bawah_ki": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]], "terbang_bawah_ka": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]], "terbang_atas_ki": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]], "terbang_atas_ka": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]], "terbang_dekat_ki": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]], "terbang_dekat_ka": [[0.0, "buka", "buka"], [0.75, "genggam", "genggam"]],
	"tangkap": [[0.0, "siap", "siap"], [0.08, "tangkap", "tangkap"]], "tangkap_bawah": [[0.0, "rapat", "rapat"], [0.17, "tangkap", "tangkap"]], "tangkap_atas": [[0.0, "siap", "siap"], [0.18, "tangkap", "tangkap"]],
	"blok_kiper_ki": [[0.0, "buka", "buka"]], "blok_kiper_ka": [[0.0, "buka", "buka"]], "loncat_siap": [[0.0, "siap", "siap"]],
	"tepuk_sarung": [[0.0, "rapat", "rapat"]], "atur_kawan": [[0.0, "rapat", "rapat"], [0.9, "santai", "rapat"]],
	"lempar": [[0.0, "rapat", "peluk"], [0.12, "rapat", "lempar"]], "lempar_atas": [[0.0, "rapat", "peluk"], [0.18, "santai", "lempar"]],
	"tinju": [[0.0, "kepal", "kepal"], [1.2, "buka", "buka"]], "kecewa": [[0.0, "siap", "siap"], [1.5, "santai", "santai"]],
	"lutut": [[0.0, "kepal", "kepal"], [0.2, "buka", "buka"], [1.3, "kepal", "kepal"]],
	"ejek": [[0.0, "santai", "santai"], [0.2, "genggam", "rapat"], [1.15, "genggam", "panggil"]],
	"pukul": [[0.0, "kepal", "kepal"], [1.1, "buka", "buka"]], "samba": [[0.0, "kipas", "kipas"]], "joget": [[0.0, "dua", "dua"]],
	"kartu": [[0.0, "santai", "santai"], [0.2, "santai", "jepit"], [3.0, "santai", "santai"]], "tunjuk_ki": [[0.0, "santai", "genggam"], [0.25, "rapat", "genggam"], [0.9, "rapat", "santai"], [1.5, "santai", "santai"]],
	"tunjuk_ka": [[0.0, "genggam", "santai"], [0.25, "genggam", "rapat"], [0.9, "santai", "rapat"], [1.5, "santai", "santai"]],
	"sorak": [[0.0, "kepal", "kepal"]], "bangga": [[0.0, "tunjuk", "tunjuk"], [1.3, "jempol", "jempol"]], "lambai": [[0.0, "santai", "lambai"], [1.9, "santai", "dua"]],
}

var _sk: Skeleton3D
var _tulang := [PackedInt32Array(), PackedInt32Array()]
var _kini := [[], []]                 # putaran jari yang sedang terlihat
var _sikap := ["", ""]
var _t := [0.0, 0.0]
var _lebur := [1.0, 1.0]
var _dari := [[], []]
var _aksi := ""
var _aksi_t := 0.0
var _tunda := 0.0

func _init(sk: Skeleton3D, benih := 0) -> void:
	_sk = sk
	_t = [benih * 0.7, benih * 0.7 + 1.3]
	for s in 2:
		for j in JARI:
			for k in 3:
				var i := sk.find_bone("%s_%02d_%s" % [j, k + 1, "lr"[s]])
				_tulang[s].append(i)
				_kini[s].append(sk.get_bone_pose_rotation(i))

## Mulai bersamaan dengan aksi badan. Aksi tanpa daftar membiarkan tangan pada sikap biasanya.
func mulai(aksi: String, laju := 1.0) -> void:
	_aksi = aksi if AKSI.has(aksi) else ""
	_aksi_t = 0.0
	_laju = laju
	_tunda = 0.0
var _laju := 1.0

func selesai() -> void:
	_aksi = ""

## dasar: sikap saat tidak ada aksi. jauh: dari kamera, jari cukup diperbarui sesekali.
func langkah(dt: float, dasar_ki: String, dasar_ka: String, jauh := false) -> void:
	_aksi_t += dt * _laju
	var mau := [dasar_ki, dasar_ka]
	if _aksi != "":
		for b in AKSI[_aksi]:
			if _aksi_t >= b[0]:
				mau = [b[1], b[2]]
	_tunda += dt
	if jauh and _tunda < 0.12:
		return
	dt = _tunda
	_tunda = 0.0
	for s in 2:
		_satu(s, mau[s], dt)

func _satu(s: int, mau: String, dt: float) -> void:
	var d: Array = SIKAP[mau]
	if mau != _sikap[s]:
		if not (d[4] and _sikap[s] == ""):
			_t[s] = 0.0
		_sikap[s] = mau
		_lebur[s] = 0.0
		_dari[s] = _kini[s].duplicate()
	var panjang: float = d[2] - d[1]
	var habis: bool = not d[4] and _t[s] * d[3] >= panjang
	if habis and _lebur[s] >= 1.0:
		return                # sudah diam di pose akhir
	_t[s] += dt
	_lebur[s] = minf(1.0, _lebur[s] + dt * d[5])
	var u: float = _t[s] * d[3]
	u = d[1] + (fposmod(u, panjang) if d[4] else minf(u, panjang))
	# ujung putaran yang tidak menyambung dileburkan ke awalnya
	var sambung := 0.0
	if d[4] and panjang < 3.5:
		sambung = smoothstep(0.75, 1.0, (u - d[1]) / panjang)
	var w := smoothstep(0.0, 1.0, _lebur[s])
	var isi: PackedFloat32Array = DATA.get_meta("klip")[d[0]]["lr"[s]]
	for i in 15:
		var q := _baca(isi, u, i)
		if sambung > 0.0:
			q = q.slerp(_baca(isi, d[1], i), sambung)
		if w < 1.0:
			q = _dari[s][i].slerp(q, w)
		_kini[s][i] = q
		_sk.set_bone_pose_rotation(_tulang[s][i], q)

static func _baca(isi: PackedFloat32Array, t: float, i: int) -> Quaternion:
	var x := t * 20.0
	var n := isi.size() / 60 - 1
	var a := clampi(int(x), 0, n)
	var o := a * 60 + i * 4
	var q := Quaternion(isi[o], isi[o + 1], isi[o + 2], isi[o + 3])
	if a >= n:
		return q.normalized()
	o += 60
	var r := Quaternion(isi[o], isi[o + 1], isi[o + 2], isi[o + 3])
	return (q * (1.0 - (x - a)) + r * (x - a)).normalized()
