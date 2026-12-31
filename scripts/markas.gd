extends RefCounted
## Lapangan gang yang sudah jadi kandang klubmu: lantai, tribun, lampu, papan skor, spanduk sponsor, dan nama klub.
## Keterangannya dari klubku.gd rupa(). Lapangan.markas diisi sebelum lapangan dibangun, jadi laga dan Jelajah melihat bangunan yang sama.

const DERET := [[-21.6, -13.4], [12.6, 21.4]]      # tempat tribun di seberang kamera (x)
const BARIS := [0, 2, 3, 4]                         # baris duduk tiap tahap tribun
const DALAM := 0.78                                 # dalam satu undakan
const TINGGI := 0.42

## Tulisan papan skor yang sedang hidup: [kode kiri, kode kanan, angka, jam].
static var _tulisan := []

static func lantai(m: ShaderMaterial, k: Dictionary) -> void:
	var n := int(k.get("lantai", 0))
	if n == 0:
		return
	# semen baru: retak dan genangan hilang, garisnya dicat ulang
	for it in [["kuat_retak", 0.12], ["kelupasan", 0.08], ["cat_aus", 0.06], ["lumut", 0.12], ["genangan", 0.0], ["karet", 0.22], ["warna_semen", Color("c9c6bd")], ["warna_tambalan", Color("bdbab1")], ["warna_cat", Color("f4f1e6")]]:
		m.set_shader_parameter(it[0], it[1])
	if n > 1:      # petak karet yang saling mengunci; warnanya menjauhi seragam supaya pemain tetap menonjol
		var biru := Color(String(k.get("warna", "c8102e")))
		var dingin: bool = biru.b > biru.r and biru.b > biru.g * 0.9
		m.set_shader_parameter("interlok", 1.0)
		m.set_shader_parameter("petak_dalam", Color("2f7a55") if dingin else Color("27678c"))
		m.set_shader_parameter("petak_luar", Color("9a4a2c") if dingin else Color("1c3f63"))

## Bangunan di seberang kamera. Mengembalikan tempat duduk penonton: [[titik, arah]].
static func bangun(parent: Node, tk, L: GDScript, k: Dictionary) -> Array:
	var z0: float = -(L.HZ + 2.95)
	var n := int(k.get("tribun", 0))
	var warna := Color(String(k.get("warna", "c8102e")))
	var kursi := []
	_tulisan = []
	if n > 0:
		for d in DERET:
			_tribun(tk, L, d[0], d[1], z0, n, warna)
			for b in BARIS[n]:
				var x: float = d[0] + 0.45
				while x < d[1] - 0.3:
					kursi.append([Vector3(x, TINGGI * (b + 1) - 0.32, z0 - DALAM * (b + 0.62)), 0.0])
					x += 0.62
	_spanduk_sponsor(parent, tk, L, k)
	_papan_nama(parent, tk, L, k, n)
	if int(k.get("lampu", 0)) > 0:
		_tiang(tk, L)
	if int(k.get("papan", 0)) > 0:
		_papan_skor(parent, tk, L, k)
	return kursi

static func _tribun(tk, L: GDScript, x0: float, x1: float, z0: float, n: int, warna: Color) -> void:
	var baris: int = BARIS[n]
	var c := (x0 + x1) * 0.5
	var lb := x1 - x0
	var bahan: int = L.BESI if n == 3 else L.KAYU
	var rangka := Color("59626a") if n == 3 else Color("7d5b38")
	var papan := Color("8b9299") if n == 3 else Color("a97f4f")
	for b in baris:
		var y := TINGGI * (b + 1)
		var z := z0 - DALAM * (b + 0.5)
		tk.benda(bahan, Vector3(lb, 0.05, 0.34), Vector3(c, y, z - 0.12), papan, Basis.IDENTITY, 0.94)      # tempat duduk
		tk.benda(bahan, Vector3(lb, 0.045, 0.36), Vector3(c, y - 0.36, z + 0.2), papan.darkened(0.22), Basis.IDENTITY, 0.94)      # pijakan
		if n == 3:      # kursi plastik satuan warna klub
			var x := x0 + 0.45
			while x < x1 - 0.3:
				tk.rapi = 1.0
				tk.kotak(Vector3(0.44, 0.05, 0.36), Vector3(x, y + 0.05, z - 0.12), warna, Basis.IDENTITY, 0.9)
				tk.kotak(Vector3(0.44, 0.3, 0.05), Vector3(x, y + 0.2, z - 0.31), warna, Basis(Vector3.RIGHT, 0.14), 0.85)
				tk.rapi = 0.0
				x += 0.62
		var i := 0
		var gelagar := int(lb / 1.6)
		while i <= gelagar:
			var x := lerpf(x0 + 0.06, x1 - 0.06, float(i) / gelagar)
			tk.benda(bahan, Vector3(0.07, y, 0.07), Vector3(x, y * 0.5, z - 0.12), rangka)
			i += 1
	# penyangga miring di kedua ujung
	var dalam := DALAM * baris
	for x in [x0 + 0.03, x1 - 0.03]:
		tk.tabung(Vector3(x, 0.06, z0), Vector3(x, TINGGI * baris, z0 - dalam + 0.2), 0.035, 0.035, rangka, 5)
	if n < 2:
		return
	# pagar punggung dan samping
	for x in [x0 + 0.03, x1 - 0.03]:
		for h in [0.5, 0.95]:
			tk.tabung(Vector3(x, TINGGI + h, z0 - 0.2), Vector3(x, TINGGI * baris + h, z0 - dalam), 0.022, 0.022, rangka, 5)
	# atap: tiang belakang dan depan, kuda-kuda, lalu seng bergelombang yang turun ke belakang
	var depan := z0 + 0.35
	var belakang := z0 - dalam - 0.25
	var tinggi := TINGGI * baris + 2.35
	for x in [x0 + 0.15, c, x1 - 0.15]:
		if n == 2:
			tk.benda(L.KAYU, Vector3(0.11, tinggi - 0.35, 0.11), Vector3(x, (tinggi - 0.35) * 0.5, belakang), rangka)
			tk.benda(L.KAYU, Vector3(0.1, tinggi, 0.1), Vector3(x, tinggi * 0.5, z0 - 0.12), rangka)
		else:      # atap besi menggantung dari tiang belakang, tidak ada tiang di depan penonton
			tk.tabung(Vector3(x, 0, belakang), Vector3(x, tinggi + 0.1, belakang), 0.09, 0.07, rangka, 8)
			tk.tabung(Vector3(x, tinggi - 1.3, belakang), Vector3(x, tinggi - 0.12, lerpf(belakang, depan, 0.62)), 0.035, 0.035, rangka, 6)
		tk.tabung(Vector3(x, tinggi - 0.3, belakang), Vector3(x, tinggi, depan), 0.045, 0.045, rangka, 5)
	var miring := Basis(Vector3.RIGHT, -atan2(0.3, depan - belakang))
	var seng := Color("4f7f93") if n == 3 else Color("a9b0b2")
	tk.benda(L.SENG, Vector3(lb + 0.7, 0.05, depan - belakang + 0.7), Vector3(c, tinggi - 0.06, (depan + belakang) * 0.5), seng, miring, 0.9)
	tk.benda(L.BESI if n == 3 else L.KAYU, Vector3(lb + 0.7, 0.56 if n == 3 else 0.46, 0.05), Vector3(c, tinggi - 0.02, depan + 0.36), warna.darkened(0.12), Basis.IDENTITY, 0.94)

## Nama klub: di lisplang tribun kalau sudah beratap, kalau belum di spanduk kain di atas warung.
static func _papan_nama(parent: Node, tk, L: GDScript, k: Dictionary, n: int) -> void:
	var nama := String(k.get("nama", "")).to_upper()
	if n >= 2 and nama != "":
		var tinggi: float = TINGGI * BARIS[n] + 2.35
		for i in 2:
			var d: Array = DERET[i]
			var t := nama if i == 0 else "KANDANG GANG 27"
			L.tulis(parent, t, Vector3((d[0] + d[1]) * 0.5, tinggi - 0.02, -(L.HZ + 2.95) + 0.35 + 0.39), minf(0.44, 7.2 / maxf(t.length() * 0.62, 1.0)), Color("fdf6e3"))

## [tengah, hadap] tiap spanduk. Urutannya urutan kontrak dipasang.
static func _tempat(L: GDScript) -> Array:
	return [[Vector3(-19.75, 0.72, -(L.HZ + 2.36)), 0.0], [Vector3(-15.55, 0.72, -(L.HZ + 2.36)), 0.0],
		[Vector3(-(L.HX + 4.24), 0.72, -7.4), PI * 0.5], [Vector3(L.HX + 4.24, 0.72, -7.4), -PI * 0.5],
		[Vector3(4.6, 2.62, -(L.HZ + 3.0)), 0.0]]

static func _spanduk_sponsor(parent: Node, tk, L: GDScript, k: Dictionary) -> void:
	var i := 0
	for s in k.get("spanduk", []):
		if i >= 5:
			break
		var it: Array = _tempat(L)[i]
		var b := Basis(Vector3.UP, it[1])
		var dasar := Color(String(s[1]))
		var huruf := Color(String(s[2]))
		var t := Transform3D(b, it[0])
		tk.benda(L.KAIN, Vector3(3.9, 0.92, 0.03), it[0], dasar, b, 0.95)
		for y in [-0.4, 0.4]:
			tk.benda(L.KAIN, Vector3(3.9, 0.07, 0.034), t * Vector3(0, y, 0), huruf, b, 1.0)
		var l: Label3D = L.tulis(parent, String(s[0]), t * Vector3(0, 0.02, 0.03), minf(0.5, 3.5 / maxf(String(s[0]).length() * 0.6, 1.0)), huruf)
		l.basis = b
		if i == 4:      # yang kelima direntang di antara dua tiang bambu
			for x in [-2.05, 2.05]:
				tk.tabung(it[0] + Vector3(x, -it[0].y, 0), it[0] + Vector3(x, 0.62, 0), 0.045, 0.04, Color("b08f50"), 6)
		i += 1

## Empat tiang besi dengan lampu sorot; siang hari lampunya padam.
static func _tiang(tk, L: GDScript) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var p := Vector3(x * (L.HX - 3.5), 0, z * (L.HZ + 2.0 + (1.2 if z > 0.0 else 0.0)))
			tk.benda(L.SEMEN, Vector3(0.5, 0.36, 0.5), p + Vector3(0, 0.18, 0), Color("a7a297"))
			tk.tabung(p, p + Vector3(0, 8.0, 0), 0.085, 0.055, Color("9aa2a8"), 8)
			tk.benda(L.BESI, Vector3(1.8, 0.08, 0.08), p + Vector3(0, 7.6, 0), Color("7b838a"))
			var bidik := Vector3(x * 6.5, 0.0, -z * 1.5)
			for dx in [-0.6, 0.0, 0.6]:
				var l := p + Vector3(dx, 7.82, -z * 0.12)
				var b := Basis.looking_at(bidik - l, Vector3.UP)
				tk.benda(L.BESI, Vector3(0.5, 0.38, 0.14), l, Color("2f3338"), b)
				tk.rapi = 1.0
				tk.kotak(Vector3(0.43, 0.31, 0.02), l + b * Vector3(0, 0, -0.08), Color("dfe6ea"), b, 1.0)
				tk.rapi = 0.0

## Papan skor di sela pagar bambu, menghadap kamera. Angkanya diisi skor() selama laga.
static func _papan_skor(parent: Node, tk, L: GDScript, k: Dictionary) -> void:
	var p := Vector3(-11.9, 3.05, -(L.HZ + 3.0))
	for x in [-1.25, 1.25]:
		tk.tabung(Vector3(p.x + x, 0, p.z - 0.08), Vector3(p.x + x, 3.9, p.z - 0.08), 0.055, 0.05, Color("59626a"), 7)
	tk.benda(L.BESI, Vector3(3.3, 1.72, 0.12), p, Color("23272c"), Basis.IDENTITY, 0.95)
	tk.rapi = 1.0
	tk.kotak(Vector3(3.12, 1.54, 0.02), p + Vector3(0, 0, 0.065), Color("0b0e12"), Basis.IDENTITY, 1.0)
	tk.kotak(Vector3(3.12, 0.08, 0.03), p + Vector3(0, 0.79, 0.066), Color(String(k.get("warna", "c8102e"))), Basis.IDENTITY, 1.0)
	tk.rapi = 0.0
	var z := p.z + 0.085
	_tulisan = [L.tulis(parent, "TIM", Vector3(p.x - 0.98, p.y + 0.5, z), 0.34, Color("f3efe2")), L.tulis(parent, "TAMU", Vector3(p.x + 0.98, p.y + 0.5, z), 0.34, Color("f3efe2")),
		L.tulis(parent, "0  0", Vector3(p.x, p.y - 0.06, z), 0.94, Color("ffb02e")), L.tulis(parent, "00:00", Vector3(p.x, p.y - 0.6, z), 0.3, Color("ff6a4a"))]

## Dipanggil laga; murah: hanya menulis kalau berubah.
static func skor(kode: Array, angka: Array, jam: String) -> void:
	if _tulisan.is_empty() or not is_instance_valid(_tulisan[0]):
		return
	var baru := [String(kode[0]), String(kode[1]), "%d  %d" % [int(angka[0]), int(angka[1])], jam]
	for i in 4:
		if (_tulisan[i] as Label3D).text != baru[i]:
			(_tulisan[i] as Label3D).text = baru[i]

## Supaya pemain di Jelajah tidak berjalan menembus tribunnya.
static func padat(k: Dictionary) -> Array:
	var out := []
	var n := int(k.get("tribun", 0))
	if n > 0:
		for d in DERET:
			out.append([Vector3(d[1] - d[0], 2.2, DALAM * BARIS[n] + 0.3), Vector3((d[0] + d[1]) * 0.5, 1.1, -(10.0 + 2.95) - DALAM * BARIS[n] * 0.5)])
	return out
