extends RefCounted
## Berjalan dan berlari yang ajek: empat klip berulang (jalan, joging, lari, sprint) yang fase kakinya sama, dicampur
## menurut laju. Kaki kiri menapak di fase 0, jadi dari jalan sampai sprint langkahnya menyambung tanpa pindah potongan.
## Mulai jalan, berhenti, dan putar balik tetap dari rekaman bebas (padan.gd); begitu geraknya ajek, klip ini mengambil alih.

const DURASI := 0.8
# klip, laju wajarnya (m/s), panjang satu putaran langkah (m)
const TITIK := [["jalan", 1.35, 1.36], ["joging", 2.9, 2.36], ["lari", 4.7, 3.45], ["sprint", 6.6, 4.05]]
const MASUK := 0.24              # detik peralihan dari rekaman bebas
const KELUAR := 0.20

var fase := 0.0
var w := 0.0                     # 0 rekaman bebas, 1 putaran ajek
var aktif := false
var longgar := false            # badan selalu menghadap arah larinya (Jelajah): tikungan pun memakai langkah ajek
var campur := 0.0                # antara klip bawah dan klip atas
var bawah := 0
var _laju := 0.0                 # laju yang dihaluskan, supaya campurannya tidak bergetar
var _sabar := 0.0
var _w := 0.0

## Semua di ruang badan (x kiri, y maju). putar: laju belok badan. Hasil true sesaat ketika harus kembali ke rekaman bebas.
func langkah(dt: float, v: Vector2, niat: Vector2, putar: float, boleh: bool, fase_bebas: float) -> bool:
	var s := v.length()
	# selama klipnya masih terlihat lajunya tetap dihaluskan; kalau ikut meloncat, lengan berpindah dari ayunan lari ke ayunan jalan sekaligus
	_laju = lerpf(_laju, s, 1.0 - exp(-dt * 14.0)) if aktif or _w > 0.0 else s
	var lurus := s > 0.01 and v.y > s * (0.82 if aktif else 0.94)
	var searah := niat.length() > 0.5 and niat.normalized().dot(v / maxf(s, 0.01)) > ((-0.2 if longgar else 0.35) if aktif else (0.4 if longgar else 0.7))
	var ajek := boleh and lurus and searah and s > (0.75 if aktif else 1.0) and niat.length() > s * (0.35 if aktif else 0.6) and absf(putar) < (4.2 if aktif else 3.0)
	_sabar = _sabar + dt if ajek != aktif else 0.0
	var lepas := false
	if _sabar > (0.05 if aktif else 0.06) or aktif and not boleh:
		aktif = ajek
		_sabar = 0.0
		if aktif:
			if _w <= 0.0:
				fase = fase_bebas
		else:
			lepas = true
	_w = move_toward(_w, 1.0 if aktif else 0.0, dt / (MASUK if aktif else KELUAR))
	w = smoothstep(0.0, 1.0, _w)
	if _w <= 0.0:
		return lepas
	bawah = 0
	while bawah < TITIK.size() - 2 and _laju > float(TITIK[bawah + 1][1]):
		bawah += 1
	var a: Array = TITIK[bawah]
	var b: Array = TITIK[bawah + 1]
	campur = clampf((_laju - float(a[1])) / (float(b[1]) - float(a[1])), 0.0, 1.0)
	var panjang := lerpf(a[2], b[2], campur)
	if _laju < float(TITIK[0][1]):      # lebih pelan dari jalan biasa: langkahnya memendek sedikit
		panjang *= lerpf(0.75, 1.0, _laju / float(TITIK[0][1]))
	fase = fposmod(fase + dt * _laju / panjang, 1.0)
	return lepas

func penuh() -> bool:
	return _w >= 1.0
