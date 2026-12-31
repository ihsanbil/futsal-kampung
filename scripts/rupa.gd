extends Node
## Rupa pemain: kulit, wajah, rambut, seragam, sepatu, lalu hidupnya: kedip, ekspresi, dan kain yang tertinggal
## dari badan. Dipakai di laga dan di menu; satu simpul per model, dipasang oleh dandani().

const Otot = preload("res://scripts/otot.gd")
const Topi := preload("res://scripts/topi.gd")
const KAIN := preload("res://shaders/kain.gdshader")
const KULIT := preload("res://shaders/kulit.gdshader")
const HELAI := preload("res://shaders/rambut.gdshader")
const POLOS := preload("res://shaders/polos.gdshader")
const MUKA := preload("res://shaders/muka.gdshader")
const KARTU := preload("res://shaders/rambut_kartu.gdshader")
const TEPI := preload("res://shaders/rambut_tepi.gdshader")
const BULU_MATA := preload("res://shaders/bulu_mata.gdshader")
const Cetak = preload("res://scripts/cetak.gd")
const JAUH := preload("res://shaders/jauh.gdshader")
const POTONG := preload("res://assets/jauh.res")      # tools/bake_jauh.gd
const RAMBUT_3D := preload("res://assets/rambut.glb")
const ALAT_3D := preload("res://assets/perlengkapan.glb")
const T_ANYAM := preload("res://assets/bahan/kain.png")
const T_LIPAT := preload("res://assets/pemain/kain_n.png")
const T_KULIT_A := preload("res://assets/pemain/kulit_a.jpg")
const T_KULIT_B := preload("res://assets/pemain/kulit_b.jpg")
const T_JAMBANG := preload("res://assets/pemain/jambang.png")
const T_ALIS := preload("res://assets/pemain/alis.png")
const T_PORI := preload("res://assets/pemain/kulit_n.png")
const T_MATA := preload("res://assets/pemain/mata.jpg")
const T_GIGI := preload("res://assets/pemain/gigi.jpg")
const T_SEPATU := preload("res://assets/pemain/sepatu_isi.png")
const SEPATU := preload("res://shaders/sepatu.gdshader")
const SEPATU_3D := preload("res://assets/sepatu.glb")
const T_BULU := preload("res://assets/pemain/bulu.png")
const T_RAMBUT := {"short01": preload("res://assets/pemain/rambut_short01.png"), "short02": preload("res://assets/pemain/rambut_short02.png"),
	"short03": preload("res://assets/pemain/rambut_short03.png"), "short04": preload("res://assets/pemain/rambut_short04.png"), "afro01": preload("res://assets/pemain/rambut_afro01.png"),
	"sisir01": preload("res://assets/pemain/rambut_sisir01.png"), "cepol01": preload("res://assets/pemain/rambut_cepol01.png"), "kuncir01": preload("res://assets/pemain/rambut_kuncir01.png")}

const NADA := [0.30, 0.46, 0.14, 0.36, 0.60, 0.22, 0.40]          # kuning langsat sampai sawo matang, sedikit yang gelap
const GAYA_RAMBUT := ["short04", "short02", "short01", "", "short02", "afro01", "short04", "", "sisir01", "short03", "short02"]      # kosong: cepak
const WARNA_RAMBUT := [Color("17120f"), Color("14110f"), Color("1d1511"), Color("120f0e"), Color("3d2110")]
## Pilihan di layar Ubah penampilan. Lima yang pertama wajar untuk pemain acak.
const RAMBUT_WARNA := [Color("14110f"), Color("261810"), Color("3d2414"), Color("5a3c22"), Color("5e2212"), Color("8a6536"), Color("b39a68"), Color("7c7e84"), Color("1f4a9c"), Color("8c2454")]
const KULIT_NADA := [0.2, 0.32, 0.45, 0.58, 0.68, 0.8, 0.92, 1.0]
const WARNA_SEPATU := [Color("f4f4f4"), Color("ff7a00"), Color("22c0d6"), Color("ffd21f"), Color("e83e8c"),      # lima pertama bawaan
	Color("20222a"), Color("c8102e"), Color("1f5fd1"), Color("2fb457"), Color("7b2fd0"), Color("b8f02c"), Color("c9a24a"),
	Color("00f5c8"), Color("ff2d95"), Color("c4ccd8"), Color("ff3a10"),      # mulai yang ini terbuka sesudah membeli sepatunya di toko
	Color("e6d8bc"), Color("6b4526"), Color("1b2b54"), Color("6e1423")]
const POLA_SEPATU := ["Polos", "Dua warna", "Gradasi", "Belang", "Petir", "Sisik", "Karbon", "Cipratan", "Kawung"]      # empat pertama bebas dipilih, sisanya milik sepatu di toko
## Bentuk di assets/sepatu.glb (tools/bikin_sepatu.py), berurutan.
const BENTUK_SEPATU := ["Klasik", "Rajut", "Kilat", "Kanvas", "Kanvas tinggi", "Lari", "Basket", "Selop", "Kawung", "Skate"]
const SOL_SEPATU := ["Putih", "Hitam", "Karet", "Warna kedua"]
const SOL_BAWAAN := [2, 0, 1, 0, 0, 0, 0, 0, 1, 2]
const SEPATU_LAGA := [0, 2, 8, 1, 2, 0, 8, 2]      # bentuk pemain yang belum memilih, menurut benihnya
# benih -> [bentuk wajah, kadarnya] ; yang pertama wajah bawaan
const WAJAH := [["mata", 0.15, "tebal", 0.3], ["wajah1", 0.9, "mata", 0.3, "bibir", 0.5, "tebal", 0.5, "kx", 1.03], ["wajah2", 1.0, "mata", -0.38, "sudut", 0.7, "lipat", -0.9, "kx", 1.05, "ky", 0.97],
	["wajah3", 1.0, "lipat", 0.9, "mata", 0.1, "tebal", 0.8, "ky", 1.04], ["wajah4", 1.0, "telinga", 0.9, "sudut", -0.6, "kx", 0.97], ["wajah1", 0.5, "wajah4", 0.6, "mata", 0.45, "panjang", -0.7, "rahang", -0.5],
	["wajah2", 0.6, "wajah3", 0.5, "mancung", 0.8, "panjang", 0.7, "kx", 0.96, "ky", 1.05], ["rahang", 1.0, "alis", 0.8, "mancung", 0.5, "mata", -0.21, "tebal", 0.9, "kx", 1.04],
	["pipi", 1.0, "hidung", 0.9, "wajah2", 0.4, "mata", -0.13, "kx", 1.07, "ky", 0.96], ["dagu", 0.7, "mancung", 0.9, "pipi", -1.0, "panjang", 0.9, "lipat", 0.6, "kx", 0.94, "ky", 1.06],
	["wajah1", 0.8, "bibir", 0.9, "rahang", 0.5, "sudut", -0.6, "tebal", 0.7], ["wajah3", 0.7, "alis", 1.0, "dagu", 0.5, "telinga", 0.8, "mata", -0.17, "tebal", 1.0],
	["rahang", -0.8, "dagu", -0.2, "pipi", 0.6, "mata", 0.45, "anak", 0.35, "telinga", 0.5], ["wajah2", 0.9, "hidung", 0.8, "rahang", 0.9, "sudut", 0.9, "mata", -0.25, "kx", 1.05],
	["wajah4", 0.8, "bibir", -0.8, "alis", 0.5, "lipat", 1.0, "tua", 0.35], ["pipi", -1.1, "rahang", 0.7, "hidung", -0.8, "tua", 0.3, "tebal", 0.5, "kx", 0.95, "ky", 1.05],
	["wajah1", 0.6, "mancung", -0.9, "pipi", 0.6, "panjang", -0.9, "mata", 0.3, "telinga", -0.6], ["wajah3", 0.9, "hidung", 1.0, "bibir", 0.6, "panjang", 0.6, "sudut", -0.9, "tua", 0.5],
	["dagu", -0.6, "alis", 0.9, "rahang", 1.1, "mata", -0.21, "tebal", 0.8, "kx", 1.06, "ky", 0.97], ["wajah5", 0.9, "hidung", 0.5, "mata", -0.17, "lipat", -0.5, "kx", 1.06]]
## Resep yang sama untuk kepala di folder KEPALA: orang yang berbeda, bukan satu orang yang ditarik-tarik.
## wajah1 tirus mancung, wajah2 bulat, wajah3 kotak, wajah4 Indonesia timur, wajah5 oriental, wajah6 keturunan Arab, wajah7 jenaka.
const WAJAH_BARU := [["tua", 0.25, "rahang", 0.35, "mata", -0.25, "tebal", 0.3],
	["wajah1", 1.35, "mata", -0.3, "tua", 0.2, "tebal", 0.5, "ky", 1.03],
	["wajah2", 1.3, "mata", -0.45, "tua", 0.15, "lipat", -0.5, "tebal", 0.2, "kx", 1.05, "ky", 0.98],
	["wajah3", 1.35, "alis", 0.5, "mata", -0.35, "tua", 0.25, "tebal", 0.9, "kx", 1.02],
	["wajah4", 1.35, "bibir", 0.4, "mata", -0.15, "tua", 0.2, "tebal", 0.5],
	["wajah7", 0.8, "wajah2", 0.5, "mata", 0.15, "telinga", 0.3, "panjang", -0.5, "tebal", 0.2],
	["wajah6", 1.4, "mancung", 0.5, "mata", -0.2, "tua", 0.35, "tebal", 1.0, "ky", 1.03],
	["wajah3", 0.7, "wajah6", 0.7, "rahang", 0.8, "mata", -0.4, "tua", 0.2, "tebal", 0.8, "kx", 1.03],
	["wajah2", 0.8, "wajah4", 0.8, "hidung", 0.7, "pipi", 0.6, "mata", -0.35, "tua", 0.2, "kx", 1.05, "ky", 0.97],
	["wajah1", 0.9, "wajah6", 0.6, "dagu", 0.8, "panjang", 0.8, "pipi", -0.7, "mata", -0.2, "tua", 0.3, "tebal", 0.4, "kx", 0.97, "ky", 1.05],
	["wajah4", 0.8, "wajah1", 0.7, "bibir", 0.7, "sudut", -0.6, "mata", -0.2, "tua", 0.15, "tebal", 0.6],
	["wajah3", 0.9, "wajah4", 0.7, "alis", 0.9, "rahang", 0.3, "mata", -0.55, "tua", 0.4, "tebal", 1.0, "kx", 1.04],
	["wajah7", 1.2, "telinga", 0.25, "mata", 0.1, "panjang", -0.4, "dagu", -0.5],
	["wajah5", 0.8, "wajah2", 0.8, "sudut", 0.7, "mata", -0.5, "lipat", -0.6, "tua", 0.15, "kx", 1.04],
	["wajah1", 0.7, "tua", 0.75, "bibir", -0.7, "lipat", 0.6, "mata", -0.35, "tebal", 0.4],
	["wajah6", 0.8, "tua", 0.65, "pipi", -0.9, "panjang", 0.6, "mata", -0.3, "tebal", 0.6, "kx", 0.98, "ky", 1.04],
	["wajah5", 0.7, "wajah7", 0.7, "mancung", -0.6, "pipi", 0.5, "sudut", 0.4, "tua", 0.1],
	["wajah4", 1.0, "tua", 0.85, "hidung", 0.8, "bibir", 0.4, "mata", -0.4, "sudut", -0.6, "tebal", 0.3],
	["wajah3", 0.8, "wajah2", 0.6, "rahang", 0.45, "dagu", -0.2, "alis", 0.6, "mata", -0.45, "tua", 0.3, "tebal", 0.9, "kx", 1.06],
	["wajah5", 1.35, "sudut", 0.5, "mata", -0.4, "lipat", -0.7, "rahang", 0.3, "tua", 0.15, "tebal", 0.2, "kx", 1.03]]
## Yang bukan geseran titik: kx dan ky lebar dan tinggi kepala, tebal lebatnya alis.
const BUKAN_GESERAN := ["kx", "ky", "tebal"]
const BENTUK := ["wajah1", "wajah2", "wajah3", "wajah4", "wajah5", "mata", "sudut", "lipat", "panjang", "telinga", "anak", "perempuan", "tua"]
const BESAR_KEPALA := 1.06      # sedikit lebih besar supaya terbaca dari kamera jauh
const NAMA_WAJAH := ["Andi", "Bagas", "Candra", "Dimas", "Eko", "Fajar", "Gilang", "Hendra", "Iwan", "Jaka", "Kemal", "Lutfi", "Mamat", "Nanda", "Oki", "Putra", "Rangga", "Surya", "Tegar", "Wawan"]
## Geseran muka 0 sampai 100, 50 berarti seperti wajah asalnya.
const GESER := {"rahang": "Rahang", "pipi": "Pipi", "alis": "Alis", "hidung": "Lebar hidung", "mancung": "Mancung", "bibir": "Bibir", "dagu": "Dagu"}
## Tebal kumis, jenggot, cambang (0-9).
const JAMBANG := [["Bersih", Vector3i.ZERO], ["Tipis", Vector3i(3, 3, 3)], ["Kumis", Vector3i(9, 0, 0)], ["Kumis tipis", Vector3i(5, 0, 0)], ["Jenggot", Vector3i(0, 9, 0)], ["Kumis jenggot", Vector3i(9, 9, 0)], ["Brewok tipis", Vector3i(6, 6, 6)], ["Brewok", Vector3i(9, 9, 9)]]
const WAJAH_GEMPAL := ["wajah5", 0.9]
const WAJAH_GEMPAL_BARU := ["wajah2", 1.15, "pipi", 0.4, "kx", 1.04]
const RAMBUT_PILIHAN := ["", "short02", "short03", "short04", "short01", "afro01", "sisir01", "cepol01", "kuncir01"]      # urutan di layar
const NAMA_RAMBUT := ["Cepak", "Pendek", "Poni", "Rapi", "Belah", "Kribo", "Klimis", "Cepol", "Kuncir"]
const UKURAN := ["", "_gempal", "_ramping"]
## Dandanan yang bisa dipilih tiap pemain. kaki: 0 sepatu, 1 sepatu kaus kaki pendek, 2 nyeker, 3 sandal jepit.
## badan: 0 biasa, 1 gempal, 2 ramping. rambut: nomor di RAMBUT_PILIHAN, -1 menurut benih. Sisanya 0 atau 1.
const TAMPIL_KOSONG := {"kaki": 0, "badan": 0, "rambut": -1, "bandana": 0, "gelang": 0, "lutut": 0, "handuk": 0, "sarung": 0,
	"sepatu": -1, "sepatu2": -1, "pola": 0, "muka": -1, "kulit": -1, "warna_rambut": -1, "jambang": -1,
	"rahang": 50, "pipi": 50, "alis": 50, "hidung": 50, "mancung": 50, "bibir": 50, "dagu": 50}
const HITAM := Color("20222a")

## Ekspresi: kadar tiap gerak wajah.
const EKSPRESI := {
	"biasa": {},
	"ramah": {"senyum": 0.55},
	"fokus": {"garang": 0.35, "mulut": 0.06},
	"ngos": {"mulut": 0.3, "garang": 0.15},
	"garang": {"garang": 1.0, "mulut": 0.12},
	"senang": {"senyum": 1.0, "mulut": 0.25},
	"teriak": {"senyum": 0.55, "mulut": 0.95, "garang": 0.25},
	"kaget": {"kaget": 1.0, "mulut": 0.4},
}

## Kepala dari Humanoit (MetaHuman, Epic Games). Lisensinya mengizinkan dipakai di dalam permainan tetapi tidak dibagikan
## sebagai berkas mentah, jadi folder ini tidak ada di GitHub (CREDITS.md). Tanpa folder ini kepala bawaan pemain.glb yang dipakai.
const KEPALA := "res://assets/kepala/"
const LEBAR_KEPALA := 1.06      # tengkoraknya sedikit lebih lebar; rambut, topi, dan kerudung ikut dilebarkan
static var _kepala := {}
static var _kepala_dicari := false

static func kepala_baru() -> Dictionary:
	if not _kepala_dicari:
		_kepala_dicari = true
		if OS.get_environment("KEPALA_LAMA") == "" and ResourceLoader.exists(KEPALA + "kepala.glb"):
			var a: Node = (load(KEPALA + "kepala.glb") as PackedScene).instantiate()
			for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
				_kepala[String(mi.name)] = mi.mesh
			a.free()
			var r: Node = (load(KEPALA + "rambut.glb") as PackedScene).instantiate()
			for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
				_kepala["rambut " + String(mi.name)] = mi.mesh
			r.free()
			for g in ["muka_a", "muka_b", "muka_n", "bulu_muka", "alis_muka", "mata", "bulu_mata", "jauh", "helai"]:
				_kepala[g] = load(KEPALA + g + ".png")
			if ResourceLoader.exists(KEPALA + "jauh.res"):
				_kepala["potongan"] = load(KEPALA + "jauh.res")
	return _kepala

## Bandana dan kerudung dijahit untuk kepala lama; untuk kepala baru dilebarkan sedikit.
static func selebar_kepala(me: Mesh) -> Mesh:
	if kepala_baru().is_empty():
		return me
	var kunci := "lebar %d" % me.get_instance_id()
	if not _kepala.has(kunci):
		var o := ArrayMesh.new()
		for i in me.get_surface_count():
			var a := me.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for k in v.size():      # hanya bagian yang membungkus kepala; yang jatuh di bahu tetap
				v[k].x *= lerpf(1.0, LEBAR_KEPALA, smoothstep(1.50, 1.58, v[k].y))
			a[Mesh.ARRAY_VERTEX] = v
			o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			o.surface_set_material(i, me.surface_get_material(i))
		_kepala[kunci] = o
	return _kepala[kunci]

static func resep(w: int) -> Array:
	var r: Array = WAJAH if kepala_baru().is_empty() else WAJAH_BARU
	return r[w % r.size()]

static var _mat := {}
static var _alat := {}           # nama bentuk -> Mesh dari perlengkapan.glb
## Potongan versi jauh; badan bercelana panjang, rok, kerudung, dan kepala anak ada di berkasnya sendiri (tools/bake_warga_jauh.gd).
func _potongan(n: String) -> Array:
	if _kepala.has("potongan"):
		var k: Dictionary = _kepala["potongan"].get_meta(_mutu_ini)
		if k.has(n):
			return k[n]
	var p: Dictionary = POTONG.get_meta(_mutu_ini)
	if p.has(n):
		return p[n]
	if not warga or _warga == null:
		return []
	return _warga.get_meta(_mutu_ini).get(n, [])
func _mutu_ku() -> String:
	return MUTU[1 if Settings.grafis >= 2 and not hemat else 0] if warga else _mutu()
static func _mutu() -> String:
	return MUTU[mini(clampi(Settings.grafis, 0, 3), 1 if hemat else 3)]
static var hemat := false         # disetel lancar.gd: HP kewalahan, bentuk penuh ditukar yang sedang
static var hemat_cpu := false     # disetel lancar.gd: kain, wajah, dan tapak kaki dihitung lebih jarang
const MUTU := ["potong", "rapi", "penuh", "penuh"]      # Rendah, Sedang, Tinggi, Ultra
static var _jaring_jauh := {}    # susunan potongan -> ArrayMesh, dipakai ulang di laga berikutnya
static var _badan_asal: Mesh
static var _kaus_asal: Mesh

var ekspresi := "biasa"
var _mutu_ini := ""
var _tukar_t := 0.0
var _siap_tukar := false
var _muka: MeshInstance3D
var _rinci: MeshInstance3D
var _model: Node3D
var _kain: MeshInstance3D
var _rambut: MeshInstance3D
var _ix := {}
var _kini := {}
var _kedip_t := 2.0
var _p0 := Vector3.INF
var _v := Vector3.ZERO        # kecepatan kain, menyusul kecepatan badan
var _t := 0.0
var _bagian: Array[MeshInstance3D] = []      # potongan versi dekat
var _nama_bagian: Array[String] = []         # padanannya di POTONG
var _jauh: MeshInstance3D = null             # versi kamera laga, dibuat saat pertama kali diperlukan
var _dari_jauh := false
var dekat_terus := false       # tidak punya versi jauh
var warga := false             # penghuni kampung (warga.gd): versi jauhnya tidak pernah bentuk penuh
const JAUH_WARGA := "res://assets/warga_jauh.res"
static var _warga: Resource = null
static var cermin := false                  # lantainya memantulkan pemain
var _pantul: MeshInstance3D = null
var _goyang: Array[ShaderMaterial] = []      # bahan jersey milik pemain ini sendiri, untuk ayunan kain
var _goyang_rambut: Array[ShaderMaterial] = []      # rambut dasar dan lapis helainya
var _ayun := Vector4.ZERO
var _hemat_t := 0.0       # penumpuk waktu saat hemat_cpu: kain dan wajah cukup belasan kali per detik
var _hemat_ke := 0
var _rangka: Skeleton3D
var _paha := PackedInt32Array()              # tulang pangkal dan ujung paha: kiri, kanan
var _samping := []                           # arah samping badan dilihat dari tulang paha saat diam
var _cetak := {}

static func _bahan(kunci: String, sh: Shader, isi: Dictionary) -> ShaderMaterial:
	if not _mat.has(kunci):
		var m := ShaderMaterial.new()
		m.shader = sh
		for k in isi:
			m.set_shader_parameter(k, isi[k])
		_mat[kunci] = m
	return _mat[kunci]

static func kain(warna: Color, aksen: Color, bagian: int, motif: int, kilap := 0.0) -> ShaderMaterial:
	return _bahan("kain%s%s%d%d%.1f" % [warna.to_html(), aksen.to_html(), bagian, motif, kilap], KAIN,
		{"kilap": kilap, "warna": warna, "aksen": aksen, "bagian": bagian, "motif": motif, "kain": T_ANYAM, "lipatan": T_LIPAT})

## Seragam pemain ke-r dari data tim (Data.tim_laga). gk: kiper cadangan juga berbaju kiper.
static func seragam(t: Dictionary, r: int, gk := false) -> Dictionary:
	gk = gk or r == 0
	var h: Dictionary = t.get("hias", {})
	var tampil: Array = t.get("tampil", [])
	var pemain: Array = t.get("pemain", [])
	var orang: Dictionary = pemain[r] if r < pemain.size() else {}
	return {"Jersey": t["gk"] if gk else t["jersey"], "Kaos kaki": t.get("gk_kaos", t["gk"]) if gk else t["kaos"], "Celana": t.get("gk_celana", (t["gk"] as Color).darkened(0.35)) if gk else t["celana"],
		"Aksen": t.get("aksen", t.get("logo_warna", Color.WHITE)), "Motif": int(t.get("gk_motif" if gk else "motif", 0)), "Tampil": tampil[r] if r < tampil.size() else {},
		"Aksen celana": (t.get("hias_warna", {}) as Dictionary).get("Celana"), "Aksen kaus": (t.get("hias_warna", {}) as Dictionary).get("Kaos kaki"),      # hanya baju dari toko di Jelajah
		"Hias celana": int(h.get("celana", 0)), "Hias kaus": int(h.get("kaus", 0)), "Kilap": int(h.get("kilap", 0)), "Huruf": int(h.get("huruf", 0)), "Teks": String(h.get("teks", "")),
		"Logo": {"logo_bentuk": t.get("logo_bentuk", 0), "logo_isi": t.get("logo_isi", 0), "logo_warna": t.get("logo_warna", Color.WHITE), "jersey": t["jersey"], "kode": t.get("kode", "")} if int(h.get("logo", 1)) == 1 else {},
		"Nomor": int(orang.get("nomor", 0)), "Nama": String(orang.get("nama", "")), "Polos": int(t.get("polos", 0))}

static func dandani(root: Node, w: Dictionary, benih := 0) -> void:
	benih = absi(benih)
	var lama: Node = root.find_child("Jauh", true, false)
	if lama != null:
		lama.free()
	var jersey: Color = w.get("Jersey", Color("c8102e"))
	var aksen: Color = w.get("Aksen", Color("ffc21a"))
	var tampil: Dictionary = w.get("Tampil", TAMPIL_KOSONG)
	var kl := int(tampil.get("kulit", -1))
	var nada: float = NADA[benih % NADA.size()] if kl < 0 else KULIT_NADA[kl % KULIT_NADA.size()]
	var gaya: String = GAYA_RAMBUT[(benih * 3) % GAYA_RAMBUT.size()]
	if int(tampil.get("rambut", -1)) >= 0:
		gaya = RAMBUT_PILIHAN[int(tampil["rambut"]) % RAMBUT_PILIHAN.size()]
	if int(tampil.get("bandana", 0)) > 0 or int(tampil.get("topi", 0)) > 0:
		gaya = ""          # bandana dan topi dipasang rapat di kepala cepak
	_pasang_alat(root, tampil, benih, w.get("Ringan", false))
	var kb := kepala_baru()
	if not kb.is_empty():
		(root.find_child("Kepala", true, false) as MeshInstance3D).mesh = kb["Kepala"]
		(root.find_child("Rinci", true, false) as MeshInstance3D).mesh = kb["Rinci"]
		var mt := root.find_child("Mata", true, false)
		if mt != null:      # bola matanya sudah menyatu di kepala
			mt.free()
	var ws := int(tampil.get("sepatu", -1))
	var cs := ciri_sepatu(tampil, benih)
	var sepatu: Color = WARNA_SEPATU[(benih * 3 + 1) % 5 if ws < 0 else ws % WARNA_SEPATU.size()]
	var sepatu2: Color = aksen if cs["warna2"] < 0 else WARNA_SEPATU[cs["warna2"] % WARNA_SEPATU.size()]
	var kilap := float(w.get("Kilap", 0))
	var wr := int(tampil.get("warna_rambut", -1))
	var warna_rambut: Color = WARNA_RAMBUT[(benih * 2) % WARNA_RAMBUT.size()] if wr < 0 else RAMBUT_WARNA[wr % RAMBUT_WARNA.size()]
	var jb := int(tampil.get("jambang", -1))
	var alis := _tebal_alis(benih, tampil)
	var bulu: Vector3i = JAMBANG[jambang_asal(benih) if jb < 0 else jb % JAMBANG.size()][1]
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = mi
		if m3.mesh == null or m3.get_parent() is BoneAttachment3D:
			continue
		for i in m3.mesh.get_surface_count():
			var src: Material = m3.mesh.surface_get_material(i)
			var out: Material = null
			match (src.resource_name if src != null else ""):
				"Jersey":
					out = kain(jersey, aksen, 0, w.get("Motif", 0), kilap)
				"Celana":
					out = kain(w.get("Celana", Color("f4f4f4")), aksen if w.get("Aksen celana") == null else w["Aksen celana"], 1, w.get("Hias celana", 0), kilap)
				"Kaos kaki":
					out = kain(w.get("Kaos kaki", jersey), aksen if w.get("Aksen kaus") == null else w["Aksen kaus"], 2, w.get("Hias kaus", 0))
				"Muka":
					out = _bahan("muka%.2f%s%s%.1f" % [nada, bulu, warna_rambut.to_html(), alis], MUKA, {"alis": kb["alis_muka"], "tebal": alis, "bulu_muka": kb["bulu_muka"], "bulu": Vector3(bulu) / 9.0, "warna_bulu": warna_rambut, "terang": kb["muka_a"], "gelap": kb["muka_b"], "pori": kb["muka_n"], "nada": nada, "rona": Color(1.0, 0.94, 0.86)})
				"Mata baru":
					out = _bahan("mata", POLOS, {"gambar": kb["mata"], "jenis": 4})
				"Gigi baru":
					out = _bahan("gigi", POLOS, {"jenis": 3})
				"Bulu mata":
					out = _bahan("bulu", BULU_MATA, {"helai": kb["bulu_mata"], "warna": Color("0d0b0a")})
				"Kulit":
					if not kb.is_empty():      # rambut, alis, dan jenggot sekarang milik kepala, bukan kulit badan
						out = _bahan("kulit%.2f" % nada, KULIT, {"alis": T_ALIS, "tebal": 0.0, "jambang": T_JAMBANG, "bulu": Vector3.ZERO, "warna_bulu": warna_rambut, "terang": T_KULIT_A, "gelap": T_KULIT_B, "pori": T_PORI, "nada": nada, "rona": Color(1.0, 0.94, 0.86)})
					else:
						out = _bahan("kulit%.2f%s%s%.1f" % [nada, bulu, warna_rambut.to_html(), alis], KULIT, {"alis": T_ALIS, "tebal": alis, "jambang": T_JAMBANG, "bulu": Vector3(bulu) / 9.0, "warna_bulu": warna_rambut, "terang": T_KULIT_A, "gelap": T_KULIT_B, "pori": T_PORI, "nada": nada, "rona": Color(1.0, 0.94, 0.86)})
				"Sepatu":
					out = bahan_sepatu(sepatu, sepatu2, cs["pola"], cs["sol"])
				"Lutut":
					out = kain(HITAM, Color("3b3f4d"), 3, 1)
				"Sarung":
					var sr: Array = _toko("sarung")[clampi(int(tampil.get("sarung", 1)) - 1, 0, _toko("sarung").size() - 1)]
					out = kain(aksen if aksen.get_luminance() < 0.8 else jersey, Color("e9e4d6"), 3, 2) if sr.size() < 3 else kain(Color(sr[2]), Color(sr[3]), 3, 2)
				"Gelang":
					out = kain(jersey, aksen, 3, 0)
				"Lengan":
					out = kain(jersey, aksen, 3, 0)
				"Kaus pendek":
					out = kain(Color("efece4"), aksen, 2, 0)
				"Perban":
					out = kain(Color("e9e2d2"), aksen, 3, 3)
				"Bandana":
					var ik: Array = _toko("topi")[clampi(int(tampil.get("topi", 0)), 0, _toko("topi").size() - 1)]
					out = kain(Color("2b303c"), Color("c9ced8"), 3, 4) if ik.size() < 3 else kain(Color(ik[3]), Color(ik[4]), 3, 4)
				"Sandal":
					out = kain(Color("2f6fd6"), Color("f4f4f4"), 3, 5)
				"Handuk":
					out = kain(Color("f3f1ea"), jersey, 3, 6)
				"Mata":
					out = _bahan("mata", POLOS, {"gambar": T_MATA, "jenis": 0})
				"Gigi":
					out = _bahan("gigi", POLOS, {"gambar": T_GIGI, "jenis": 1})
				"Bulu":
					out = _bahan("bulu", HELAI, {"helai": T_BULU, "warna": Color("0d0b0a")})
			if out != null:
				m3.set_surface_override_material(i, out)
		if m3.name == "Rinci":
			# bulu mata dan gigi hanya terlihat dari dekat
			m3.visibility_range_end = 9.0
			m3.visibility_range_end_margin = 1.5
			m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif m3.name == "Mata":
			m3.visibility_range_end = 30.0
			m3.visibility_range_end_margin = 4.0
			m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	_pasang_rambut(sk, gaya, warna_rambut)
	Topi.pakaikan(root, sk, _toko("topi")[clampi(int(tampil.get("topi", 0)), 0, _toko("topi").size() - 1)])
	if not sk.has_node("Otot"):
		var o := Otot.new()
		o.name = "Otot"
		sk.add_child(o)
	var r: Node = root.get_node_or_null("Rupa")
	if r == null:
		r = new()
		r.name = "Rupa"
		root.add_child(r)
	r._siapkan(root, benih, tampil)
	r.tulisi(w)

## Barang toko menurut jenisnya; dimuat saat perlu karena toko.gd sendiri memakai data tim.
static func _toko(j: String) -> Array:
	return load("res://scripts/toko.gd").BARANG[j]

## Pemain acak: kebanyakan bersih, sebagian berkumis atau brewok tipis.
static func jambang_asal(benih: int) -> int:
	return [0, 0, 3, 0, 1, 0, 6, 0, 0, 2, 0, 5, 0][(benih * 7 + 3) % 13]

## Isi "tampil" yang menyangkut sepatu. "pola" menyimpan bentuk * 9 + corak (bentuk 0: menurut benih), "sepatu2" menyimpan sol * 20 + warna kedua;
## keduanya tetap di bawah 100 karena Mabar mengirimnya satu bita, dan simpanan lama tetap terbaca.
static func ciri_sepatu(t: Dictionary, benih := 0) -> Dictionary:
	var p := maxi(0, int(t.get("pola", 0)))
	var d := int(t.get("sepatu2", -1))
	var bentuk: int = SEPATU_LAGA[absi(benih * 5 + 3) % SEPATU_LAGA.size()] if p < 9 else mini(p / 9 - 1, BENTUK_SEPATU.size() - 1)
	return {"bentuk": bentuk, "pilih": mini(p / 9, BENTUK_SEPATU.size()), "pola": p % 9, "sol": SOL_BAWAAN[bentuk] if d < 0 else mini(d / 20, 3), "warna2": -1 if d < 0 else d % 20}

static func bahan_sepatu(warna: Color, aksen: Color, pola: int, sol: int) -> ShaderMaterial:
	var lekuk := Settings.grafis >= 1
	return _bahan("sepatu%s%s%d %d %s" % [warna.to_html(), aksen.to_html(), pola, sol, lekuk], SEPATU, {"isi": T_SEPATU, "lekuk": load("res://assets/pemain/sepatu_lekuk.png") if lekuk else null, "ada_lekuk": float(lekuk), "warna": warna, "aksen": aksen, "pola": pola, "sol": sol})

## Ganti bentuk badan dan pasang perlengkapan; semuanya memakai kerangka dan bobot tulang yang sama dengan badan.
static func _pasang_alat(root: Node, t: Dictionary, benih := 0, ringan := false) -> void:
	if _alat.is_empty():
		for a: Node in [ALAT_3D.instantiate(), SEPATU_3D.instantiate()]:
			for mi in a.find_children("*", "MeshInstance3D", true, false):
				_alat[String(mi.name)] = (mi as MeshInstance3D).mesh
			a.free()
	var badan := root.find_child("Badan", true, false) as MeshInstance3D
	var kaus := root.find_child("Kaus", true, false) as MeshInstance3D
	var sepatu := root.find_child("Sepatu", true, false) as MeshInstance3D
	if _badan_asal == null:
		_badan_asal = badan.mesh
		_kaus_asal = kaus.mesh
	var u: String = UKURAN[clampi(int(t.get("badan", 0)), 0, 2)]
	badan.mesh = _badan_asal if u == "" else _alat["Badan" + u]
	kaus.mesh = _kaus_asal if u == "" else _alat["Kaus" + u]
	var kaki := int(t.get("kaki", 0))
	kaus.visible = kaki == 0
	sepatu.visible = kaki <= 1
	sepatu.mesh = _alat["Sepatu%d%s" % [ciri_sepatu(t, benih)["bentuk"], "" if Settings.grafis >= 2 and not ringan else "_sedang"]]
	sepatu.set_meta("bentuk", ciri_sepatu(t, benih)["bentuk"])
	var pakai := []
	if kaki > 0:
		pakai.append("Betis" + u)
	match kaki:
		1:
			pakai.append("Kaus_pendek")
		2:
			pakai.append_array(["Telapak", "Perban"])
		3:
			pakai.append_array(["Telapak_sandal", "Sandal"])
	for it in [["lutut", "Lutut" + u], ["gelang", "Gelang" + u], ["handuk", "Handuk" + u], ["bandana", "Bandana"]]:
		if int(t.get(it[0], 0)) > 0:
			pakai.append(it[1])
	if int(t.get("topi", 0)) > 0 and _toko("topi")[clampi(int(t["topi"]), 0, _toko("topi").size() - 1)][2] == "ikat":
		pakai.append("Bandana")
	if int(t.get("sarung", 0)) > 0:
		pakai.append_array(["Sarung", "Lengan" + u])
	var induk := badan.get_parent()
	for c in induk.get_children():
		if c.has_meta("alat"):
			induk.remove_child(c)
			c.free()
	for n: String in pakai:
		var m := MeshInstance3D.new()
		m.name = "Alat" + n
		m.set_meta("alat", n)
		m.mesh = selebar_kepala(_alat[n]) if n == "Bandana" else _alat[n]
		m.skin = badan.skin
		m.skeleton = badan.skeleton
		if n in ["Perban", "Kaus_pendek"] or n.begins_with("Gelang"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # setipis kulit, bayangannya sudah dari kaki
		induk.add_child(m)

static func _pasang_rambut(sk: Skeleton3D, gaya: String, warna: Color) -> void:
	var at: BoneAttachment3D = sk.get_node_or_null("Rambut")
	if at == null:
		at = BoneAttachment3D.new()
		at.name = "Rambut"
		sk.add_child(at)
		at.bone_name = "Head"
	for c in at.get_children():
		c.free()
	if gaya == "":
		return
	var kb := kepala_baru()
	if not kb.is_empty():
		var m := MeshInstance3D.new()
		m.mesh = kb["rambut " + gaya]
		m.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
		m.extra_cull_margin = 1.0
		var b := _bahan("kartu" + warna.to_html(), KARTU, {"peta": kb["helai"], "warna": warna})
		if Settings.grafis >= 1:
			b.next_pass = _bahan("tepi" + warna.to_html(), TEPI, {"peta": kb["helai"], "warna": warna})
		else:
			b.next_pass = null
		m.set_surface_override_material(0, b)
		at.add_child(m)
		var j := MeshInstance3D.new()      # versi jauh: kartunya seperempat; _ganti() menukarnya
		j.name = "Jauh"
		j.mesh = kb["rambut " + gaya + "_jauh"]
		j.transform = m.transform
		j.extra_cull_margin = 1.0
		j.layers = 0
		j.set_surface_override_material(0, _bahan("kartu jauh" + warna.to_html(), KARTU, {"peta": kb["helai"], "warna": warna}))
		at.add_child(j)
		return
	var sumber := RAMBUT_3D.instantiate()
	var asal := sumber.find_child(gaya, true, false) as MeshInstance3D
	for lapis in (3 if Settings.grafis >= 2 else 1):      # helai yang mencuat di atas rambut dasar: hanya Tinggi dan Ultra
		var m := MeshInstance3D.new()
		m.mesh = asal.mesh
		m.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
		m.set_surface_override_material(0, _bahan("rambut%s%s%d" % [gaya, warna.to_html(), lapis], HELAI, {"peta": T_RAMBUT[gaya], "warna": warna, "helaian": true, "lapis": float(lapis)}))
		if lapis > 0:
			m.visibility_range_end = 12.0
			m.visibility_range_end_margin = 2.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 1.0
		at.add_child(m)
	sumber.free()

func _siapkan(root: Node, benih: int, tampil := {}) -> void:
	var badan := int(tampil.get("badan", 0))
	_model = root as Node3D
	_muka = root.find_child("Kepala", true, false)
	_rinci = root.find_child("Rinci", true, false)
	_kain = root.find_child("Badan", true, false)
	var u: String = UKURAN[clampi(badan, 0, 2)]
	var w := int(tampil.get("muka", -1))
	w = (benih * 7) % WAJAH.size() if w < 0 else w % WAJAH.size()
	_jauh = null
	_pantul = null
	_dari_jauh = false
	_bagian.clear()
	_nama_bagian.clear()
	for c in _kain.get_parent().get_children():
		if not c is MeshInstance3D:
			continue
		c.layers = 1
		# Pose tulang tidak masuk hitungan kotak culling. Tanpa margin,
		# badan bisa terpotong saat dekat dan tinggal rambutnya saja.
		c.extra_cull_margin = 2.0
		_bagian.append(c)
		var n := String(c.name)
		if c.has_meta("alat"):
			n = c.get_meta("alat")
		elif n == "Kepala":
			n = "KepalaGempal" if badan == 1 and int(tampil.get("muka", -1)) < 0 else "Kepala%d" % w
		elif n in ["Badan", "Kaus"]:
			n += u
		elif n == "Sepatu":
			n = "Sepatu%d" % int(c.get_meta("bentuk", 0))
		_nama_bagian.append(n)
	# ayunan kain dan rambut berbeda tiap pemain, jadi bahannya tidak dipakai bersama. Bukan "instance uniform": OpenGL hanya
	# menyediakannya untuk 16 benda, sisanya membaca memori acak dan rambut melar ke mana-mana.
	_goyang.clear()
	for i in _kain.mesh.get_surface_count():
		var asal := _kain.get_surface_override_material(i) as ShaderMaterial
		if asal != null and asal.shader == KAIN:
			var sendiri: ShaderMaterial = asal.duplicate()
			_kain.set_surface_override_material(i, sendiri)
			_goyang.append(sendiri)
	var at := root.find_child("Rambut", true, false)
	_rambut = at.get_child(0) if at != null and at.get_child_count() > 0 else null
	_goyang_rambut.clear()
	if _rambut != null:
		for m: MeshInstance3D in at.get_children():
			_goyang_rambut.append(m.get_surface_override_material(0).duplicate())
			m.set_surface_override_material(0, _goyang_rambut[-1])
			if _goyang_rambut[-1].next_pass != null:
				_goyang_rambut[-1].next_pass = _goyang_rambut[-1].next_pass.duplicate()
				_goyang_rambut.append(_goyang_rambut[-1].next_pass)
	_rangka = _kain.get_node(_kain.skeleton) as Skeleton3D
	_paha = PackedInt32Array(["thigh_l", "calf_l", "thigh_r", "calf_r"].map(func(b: String) -> int: return _rangka.find_bone(b)))
	_samping = [0, 2].map(func(i: int) -> Vector3: return _rangka.get_bone_global_rest(_paha[i]).basis.inverse() * Vector3.RIGHT)
	if not _rangka.skeleton_updated.is_connected(_kaus_terdorong):
		_rangka.skeleton_updated.connect(_kaus_terdorong)
	_kedip_t = 0.5 + fmod(benih * 0.73, 3.0)
	# geseran fase hemat CPU per pemain: tanpa ini sepuluh pemain berbunyi
	# di bingkai yang sama dan bebannya menumpuk, bukan menyebar
	_hemat_t = fposmod(benih * 0.6180339, 1.0) / 15.0
	_hemat_ke = absi(benih) % 6
	_t = benih * 1.37
	_kini = {}
	_ix = {}
	for i in _muka.get_blend_shape_count():
		_ix[String(_muka.mesh.get_blend_shape_name(i))] = i
		_setel(String(_muka.mesh.get_blend_shape_name(i)), 0.0)
	bentuk_muka(benih, tampil)

## Dipanggil warga.gd sesudah mendandani: badannya sudah berganti (celana panjang, rok) dan bertambah lengan atau kerudung.
func jadi_warga(potongan: String, anak: bool) -> void:
	warga = true
	if _warga == null and ResourceLoader.exists(JAUH_WARGA):
		_warga = load(JAUH_WARGA)
	var i := _bagian.find(_kain)
	var u := _nama_bagian[i].trim_prefix("Badan")
	if potongan != "":
		_nama_bagian[i] = u + potongan
	for c in _kain.get_parent().get_children():
		if c is MeshInstance3D and c.has_meta("warga") and not _bagian.has(c):
			_bagian.append(c)
			_nama_bagian.append("kerudung" if c.get_meta("warga") == "tudung" else "Lengan" + u)
	if anak:
		_nama_bagian[_bagian.find(_muka)] = "KepalaAnak"
	for k in _bagian.size():      # ada potongan tanpa padanan: pakai versi dekat terus, jangan sampai bolong
		if _bagian[k].visible and _nama_bagian[k] != "Rinci" and not (POTONG.get_meta("rapi").has(_nama_bagian[k]) or _warga != null and _warga.get_meta("rapi").has(_nama_bagian[k])):
			dekat_terus = true

static func _resep(benih: int, tampil: Dictionary) -> Array:
	var w := int(tampil.get("muka", -1))
	if w < 0 and int(tampil.get("badan", 0)) == 1:
		return WAJAH_GEMPAL if kepala_baru().is_empty() else WAJAH_GEMPAL_BARU
	return resep((benih * 7) % WAJAH.size() if w < 0 else w)

static func _isi_resep(r: Array, n: String, asal: float) -> float:
	var i := r.find(n)
	return asal if i < 0 else float(r[i + 1])

static func _tebal_alis(benih: int, tampil: Dictionary) -> float:
	return float(tampil.get("bentuk", {}).get("tebal", _isi_resep(_resep(benih, tampil), "tebal", 0.0)))

## Bentuk muka saja, tanpa mendandani ulang; dipanggil selagi geseran di menu ditarik.
## tampil["bentuk"] (warga.gd): geseran tambahan yang tidak ada di menu, misalnya {"anak": 1.0}.
func bentuk_muka(benih: int, tampil: Dictionary) -> void:
	var wj := _resep(benih, tampil)
	var tambah: Dictionary = tampil.get("bentuk", {})
	var bentuk := {}
	for k: String in BENTUK:
		bentuk[k] = float(tambah.get(k, 0.0))
	for i in range(0, wj.size(), 2):
		if not wj[i] in BUKAN_GESERAN:
			bentuk[wj[i]] = float(bentuk.get(wj[i], 0.0)) + float(wj[i + 1])
	for k in GESER:
		bentuk[k] = float(bentuk.get(k, 0.0)) + (float(tampil.get(k, 50)) - 50.0) / 50.0
	for k in bentuk:
		_setel(k, bentuk[k])
	# lebar dan tinggi kepala; rambut dan versi jauhnya ikut karena menempel di tulang yang sama
	var kepala := _rangka.find_bone("Head")
	var sumbu := _rangka.get_bone_global_rest(kepala).basis
	var uk := Vector3(_isi_resep(wj, "kx", 1.0), _isi_resep(wj, "ky", 1.0), 1.0) * float(tambah.get("kepala", 1.0)) * BESAR_KEPALA
	var s := Vector3.ONE
	for i in 3:
		var a := sumbu[i].abs()
		s[i] = uk[a.max_axis_index()]
	_rangka.set_bone_pose_scale(kepala, s)

func _setel(n: String, v: float) -> void:
	_muka.set_blend_shape_value(_ix[n], v)
	if _rinci != null:
		_rinci.set_blend_shape_value(_ix[n], v)

func _process(dt: float) -> void:
	if _model == null or dt <= 0.0 or not _model.is_visible_in_tree():
		return
	_t += dt
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(_model.global_position) * cam.fov / 40.0 if cam != null else 0.0
	# versi jauh di Tinggi dan Ultra bentuknya penuh dan kulit di balik kainnya sudah dibuang, jadi dipakai sampai kamera benar-benar dekat
	var batas := (22.0 if Settings.grafis >= 2 else 16.0) if warga else (8.0 if Settings.grafis >= 2 else 10.0)
	if not dekat_terus and (d > batas + (0.0 if _dari_jauh else 1.0)) != _dari_jauh:
		_ganti(not _dari_jauh)
	elif _dari_jauh and _mutu_ini != _mutu_ku():      # bergantian, satu pemain tiap beberapa bingkai
		_tukar_t -= dt
		if _tukar_t <= 0.0:
			_tukar_t = randf_range(0.2, 1.2)
			if _mutu_ini != "" and _jauh != null and _siap_tukar:
				_jauh.queue_free()
				_jauh = null
				_ganti(true)
			_siap_tukar = not _siap_tukar
	if hemat_cpu:
		# HP berat di prosesor: ayunan kain dan ekspresi cukup sekitar 15 kali per detik, gerakannya tetap halus dilihat
		_hemat_t += dt
		if _hemat_t < 1.0 / 15.0:
			return
		dt = _hemat_t
		_hemat_t = fposmod(_hemat_t, 1.0 / 15.0)      # sisa fasenya dipertahankan, bukan diserentakkan lagi
	if not _dari_jauh:       # lebih jauh dari itu wajah hanya beberapa piksel
		_wajah(dt)
	_kibar(dt)

func _wajah(dt: float) -> void:
	_kedip_t -= dt
	if _kedip_t < -0.16:
		_kedip_t = randf_range(1.6, 4.8) if randf() > 0.15 else 0.12
	var kedip := clampf(1.25 - absf(_kedip_t + 0.08) / 0.065, 0.0, 1.0) if _kedip_t < 0.0 else 0.0
	var tuju: Dictionary = EKSPRESI[ekspresi]
	for n: String in ["mulut", "senyum", "garang", "kaget"]:
		var v: float = tuju.get(n, 0.0)
		if n == "mulut" and ekspresi == "ngos":
			v *= 0.65 + 0.35 * sin(_t * 9.0)       # terengah
		v = lerpf(_kini.get(n, 0.0), v, 1.0 - exp(-dt * 9.0))
		if absf(v - _kini.get(n, -1.0)) > 0.002:
			_kini[n] = v
			_setel(n, v)
	if kedip != _kini.get("kedip", -1.0):
		_kini["kedip"] = kedip
		_setel("kedip", kedip)

## Ujung kain menyusul badan lewat pegas: tertarik ke belakang saat berlari, terlempar ke depan saat berhenti.
func _kibar(dt: float) -> void:
	var p := _model.global_position
	if not _p0.is_finite() or p.distance_squared_to(_p0) > 4.0:
		_p0 = p
	var v := ((p - _p0) / dt).limit_length(9.0)
	_p0 = p
	_v = _v.lerp(v, 1.0 - exp(-dt * 7.0))
	var tarik := -(v - _v) * 0.010 - v * 0.0042
	tarik = _model.global_basis.orthonormalized().inverse() * tarik
	tarik.y *= 0.4
	tarik = tarik.limit_length(0.05)
	var a := Vector4(tarik.x, tarik.y, tarik.z, clampf(v.length() / 6.0, 0.0, 1.0))
	if a.distance_squared_to(_ayun) < (4e-6 if _dari_jauh else 1e-8) or (_dari_jauh and Settings.quality == 0):
		return
	_ayun = a
	if _dari_jauh:
		_jauh.material_override.set_shader_parameter("ayun", a)
		return
	for m in _goyang:
		m.set_shader_parameter("ayun", a)
	for m in _goyang_rambut:
		m.set_shader_parameter("ayun", Vector4(a.x * 0.35, a.y * 0.2, a.z * 0.35, a.w * 0.86))

## Letak paha sesudah semua gerakan selesai dihitung; shader memakainya untuk mendorong ujung kaus.
func _kaus_terdorong() -> void:
	if _dari_jauh and Settings.quality == 0 or not _model.is_visible_in_tree():
		return
	if hemat_cpu:
		_hemat_ke += 1
		if _hemat_ke % 6 != 0:      # membaca pose tulang tiap bingkai untuk sepuluh pemain itu mahal di HP lemah
			return
	var p := PackedVector4Array()
	for b in _paha:
		var o := _rangka.get_bone_global_pose(b).origin
		p.append(Vector4(o.x, o.y, o.z, 1.0))
	for i in 2:
		var x: Vector3 = (_rangka.get_bone_global_pose(_paha[i * 2]).basis * _samping[i]).normalized()
		p.append(Vector4(x.x, x.y, x.z, 0.0))
	if _dari_jauh:
		_jauh.material_override.set_shader_parameter("paha", p)
	else:
		for m in _goyang:
			m.set_shader_parameter("paha", p)

## Kamera menjauh: semua potongan diganti satu permukaan. Kamera mendekat: kembali ke versi penuh dengan ekspresi.
func _ganti(jauh: bool) -> void:
	if jauh and _jauh == null:
		_jauh = _gabung()
	if jauh and _jauh == null:
		return      # gabungan gagal: tetap versi dekat, jangan hilangkan badan
	_dari_jauh = jauh
	_ayun = Vector4.INF
	if _jauh != null:
		_jauh.visible = jauh
	for m in _bagian:
		m.layers = 0 if jauh else 1      # bukan visible: kaus kaki dan sepatu memakainya untuk dandanan
	var rj: MeshInstance3D = _rambut.get_parent().get_node_or_null("Jauh") if is_instance_valid(_rambut) else null
	if rj != null:
		rj.layers = 1 if jauh else 0
		_rambut.layers = 0 if jauh else 1

## Cetak nomor, nama, tulisan dada, dan logo di kain; w seperti untuk dandani().
func tulisi(w: Dictionary) -> void:
	_cetak = Cetak.isi(w)
	for m in _goyang:
		if int(m.get_shader_parameter("bagian")) == 0:
			_isi_cetak(m)
	if _jauh != null:
		_isi_cetak(_jauh.material_override)

func _isi_cetak(m: ShaderMaterial) -> void:
	for k: String in _cetak:
		m.set_shader_parameter(k, _cetak[k])

func _gabung() -> MeshInstance3D:
	_mutu_ini = _mutu_ku()
	var kunci := _mutu_ini + " "
	var potong := []
	var bahan := []
	for i in _bagian.size():
		var isi := _potongan(_nama_bagian[i]) if _bagian[i].visible else []
		if isi.is_empty():
			continue
		kunci += _nama_bagian[i] + " "
		for s in isi.size():
			potong.append(isi[s].slice(1))
			bahan.append(_bagian[i].material_override if _bagian[i].material_override != null else _bagian[i].get_surface_override_material(s))
	if not _jaring_jauh.has(kunci):
		if _jaring_jauh.size() > 60:
			_jaring_jauh.clear()
		_jaring_jauh[kunci] = _jahit(potong)
	var warna := PackedColorArray()
	var aksen := PackedColorArray()
	var ciri := PackedVector4Array()
	for q: Material in bahan:
		var b := q as ShaderMaterial
		var w := Color.WHITE
		var a := Color.WHITE
		var c := Vector4.ZERO
		if b == null or b.shader not in [KAIN, KULIT, POLOS, MUKA, SEPATU]:      # kain polos warga: celana, rok, kerudung
			w = q.albedo_color if b == null else b.get_shader_parameter("warna")
			c = Vector4(4, 0, 0, 0)
		elif b.shader == KAIN:
			w = b.get_shader_parameter("warna")
			a = b.get_shader_parameter("aksen")
			c = Vector4(1, b.get_shader_parameter("bagian"), b.get_shader_parameter("motif"), b.get_shader_parameter("kilap"))
		elif b.shader == KULIT or b.shader == MUKA:
			w = b.get_shader_parameter("rona")
			a = b.get_shader_parameter("warna_bulu")
			var bl: Vector3 = b.get_shader_parameter("bulu") * 9.0
			c = Vector4(5 if b.shader == MUKA else 0, roundf(bl.x) * 100.0 + roundf(bl.y) * 10.0 + roundf(bl.z), b.get_shader_parameter("tebal"), b.get_shader_parameter("nada"))
		elif b.shader == SEPATU:
			w = b.get_shader_parameter("warna")
			a = b.get_shader_parameter("aksen")
			c = Vector4(2, b.get_shader_parameter("pola"), b.get_shader_parameter("sol"), 0)
		else:
			c = Vector4(3, 0, 0, 0)
		warna.append(w)
		aksen.append(a)
		ciri.append(c)
	if bahan.is_empty() or bahan.size() > 16:
		return null      # shader jauh hanya menampung 16 bahan
	warna.resize(16)
	aksen.resize(16)
	ciri.resize(16)
	var mat := ShaderMaterial.new()
	mat.shader = JAUH
	for it in [["lipatan", T_LIPAT], ["kulit_a", T_KULIT_A], ["kulit_b", T_KULIT_B], ["jambang", _kepala.get("jauh", T_JAMBANG)], ["alis", T_ALIS], ["sepatu", T_SEPATU], ["mata", _kepala.get("mata", T_MATA)], ["warna", warna], ["aksen", aksen], ["bahan", ciri]]:
		mat.set_shader_parameter(it[0], it[1])
	_isi_cetak(mat)
	if cermin:
		_cerminkan(_jaring_jauh[kunci], warna, aksen, ciri)
	var m := MeshInstance3D.new()
	m.name = "Jauh"
	m.mesh = _jaring_jauh[kunci]
	m.skin = _kain.skin
	m.skeleton = _kain.skeleton
	m.material_override = mat
	m.custom_aabb = AABB(Vector3(-1.0, -0.1, -1.0), Vector3(2.0, 2.1, 2.0))
	m.extra_cull_margin = 2.0
	_kain.get_parent().add_child(m)
	return m

## Pantulan pemain di lantai GOR dan arena (pantul.gdshader).
func _cerminkan(jaring: ArrayMesh, warna: PackedColorArray, aksen: PackedColorArray, ciri: PackedVector4Array) -> void:
	if _pantul == null:
		_pantul = MeshInstance3D.new()
		_pantul.name = "Pantul"
		_pantul.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pantul.lod_bias = 0.4
		_pantul.extra_cull_margin = 3.0
		_pantul.custom_aabb = AABB(Vector3(-1.5, -2.2, -1.5), Vector3(3.0, 4.4, 3.0))
		_pantul.skin = _kain.skin
		_pantul.skeleton = _kain.skeleton
		var dalam := ShaderMaterial.new()
		dalam.shader = preload("res://shaders/pantul_dalam.gdshader")
		dalam.render_priority = -1
		dalam.next_pass = ShaderMaterial.new()
		dalam.next_pass.shader = preload("res://shaders/pantul.gdshader")
		_pantul.material_override = dalam
		_kain.get_parent().add_child(_pantul)
	_pantul.mesh = jaring
	for it in [["warna", warna], ["aksen", aksen], ["bahan", ciri]]:
		_pantul.material_override.next_pass.set_shader_parameter(it[0], it[1])

static func _jahit(potong: Array) -> ArrayMesh:
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var nomor := PackedFloat32Array()
	var ix := PackedInt32Array()
	for i in potong.size():
		var p: Array = potong[i][0]
		var letak: PackedVector3Array = potong[i][1] if potong[i].size() > 1 else PackedVector3Array()
		var awal := v.size()
		v.append_array(p[Mesh.ARRAY_VERTEX])
		n.append_array(p[Mesh.ARRAY_NORMAL])
		t.append_array(p[Mesh.ARRAY_TANGENT])
		u.append_array(p[Mesh.ARRAY_TEX_UV])
		u2.append_array(p[Mesh.ARRAY_TEX_UV2])
		c.append_array(p[Mesh.ARRAY_COLOR])
		b.append_array(p[Mesh.ARRAY_BONES])
		w.append_array(p[Mesh.ARRAY_WEIGHTS])
		var f := PackedFloat32Array()
		f.resize((v.size() - awal) * 4)
		for k in v.size() - awal:
			f[k * 4] = i
			if not letak.is_empty():
				f[k * 4 + 1] = letak[k].x
				f[k * 4 + 2] = letak[k].y
				f[k * 4 + 3] = letak[k].z
		nomor.append_array(f)
		for k: int in p[Mesh.ARRAY_INDEX]:
			ix.append(awal + k)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_NORMAL] = n
	o[Mesh.ARRAY_TANGENT] = t
	o[Mesh.ARRAY_TEX_UV] = u
	o[Mesh.ARRAY_TEX_UV2] = u2
	o[Mesh.ARRAY_COLOR] = c
	o[Mesh.ARRAY_BONES] = b
	o[Mesh.ARRAY_WEIGHTS] = w
	o[Mesh.ARRAY_CUSTOM0] = nomor
	o[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

