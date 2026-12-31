extends RefCounted
## Bentuk tanah lapangan kampung: semen tua yang bergelombang beberapa sentimeter.
## Rumusnya sama persis dengan fungsi tinggi() di shaders/semen.gdshader, jadi telapak menapak tepat di permukaan
## yang terlihat. Ini pengganti raycast: hasilnya sama, tetapi 20 telapak per bingkai nyaris tanpa biaya.

const TINGGI := 0.022
static var aktif := false      # hanya lapangan gang; GOR dan arena rata

static func tinggi(x: float, z: float) -> float:
	if not aktif:
		return 0.0
	var h := sin(0.83 * x + 1.3) * cos(0.97 * z - 0.4) * 0.6 + sin(1.9 * x - 0.7 * z) * 0.25 + sin(0.45 * x + 1.6 * z + 2.0) * 0.15
	return h * TINGGI * smoothstep(22.5, 20.0, absf(x)) * smoothstep(12.5, 10.5, absf(z))

static func normal(x: float, z: float) -> Vector3:
	if not aktif:
		return Vector3.UP
	const E := 0.12      # kira-kira separuh panjang telapak
	return Vector3(tinggi(x - E, z) - tinggi(x + E, z), 2.0 * E, tinggi(x, z - E) - tinggi(x, z + E)).normalized()

## Lantai kampung inti di atas tanahnya: gang semen, trotoar, teras toko. Dibuat tools/bake_tanah.gd, dipakai selama Jelajah.
const BERKAS := "res://assets/kampung/tinggi.res"
const POJOK := Vector2(-92, -112)
const PETAK := Vector2i(688, 712)
const SEL := 0.25
static var _lapis := PackedByteArray()
static var luar := Callable()      # tinggi jalan di luar kampung inti: hampar.gd

static func pakai_lapis(ya: bool) -> void:
	_lapis = PackedByteArray()
	luar = Callable()
	if ya and ResourceLoader.exists(BERKAS):
		_lapis = (load(BERKAS).get_meta("tinggi") as PackedByteArray).decompress(PETAK.x * PETAK.y, FileAccess.COMPRESSION_ZSTD)

static func alas(x: float, z: float) -> float:
	if _lapis.is_empty():
		return 0.0
	var i := floori((x - POJOK.x) / SEL)
	var j := floori((z - POJOK.y) / SEL)
	if i >= 0 and j >= 0 and i < PETAK.x and j < PETAK.y:
		return _lapis[j * PETAK.x + i] * 0.001
	return luar.call(Vector2(x, z)) if luar.is_valid() else 0.0

static func berlapis() -> bool:
	return not _lapis.is_empty()
