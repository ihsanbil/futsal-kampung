extends Node
## Mencari kecamatan, dan mengunduh peta kecamatan yang dipilih.
##
## Nama semua kecamatan ikut di dalam game (assets/daerah/daftar.bin). Paketnya diunduh dari situs sendiri (web/daerah/),
## satu berkas per kecamatan. Yang sidiknya tidak cocok dengan daftar dibuang.

signal berubah                  # kemajuan unduhan atau daftar paket berganti

const Daerah = preload("res://scripts/daerah.gd")
const DAFTAR := "res://assets/daerah/daftar.bin"
const SIMPAN := "user://daerah/"
const BASI := 86400.0           # detik: daftar paket disegarkan sekali sehari
const PALING_BESAR := 4 * 1024 * 1024

static var sumber := "https://haqstudio.my.id/daerah/"
static var _nama := {}          # kode -> nama
static var _kec := []           # [kode, nama kecil semua, nama]
static var _paket := {}         # kabupaten -> {kode: [panjang, sidik, jumlah rumah]}

var sedang := ""                # kode yang sedang diunduh
var maju := 0.0                 # 0..1
var galat := ""                 # kalimat untuk pemain, kosong kalau tidak ada masalah
var _minta: HTTPRequest = null
var _panjang := 0
var _dibatalkan := false

static func _buka(b: PackedByteArray, paling: int) -> PackedByteArray:
	if b.size() < 8:
		return PackedByteArray()
	var n := b.decode_u32(0)
	return b.slice(4).decompress(n, FileAccess.COMPRESSION_DEFLATE) if n > 0 and n < paling else PackedByteArray()

static func _muat_nama() -> void:
	if not _nama.is_empty():
		return
	for b in _buka(FileAccess.get_file_as_bytes(DAFTAR), 1 << 20).get_string_from_utf8().split("\n", false):
		var i := b.find("|")
		_nama[b.left(i)] = b.substr(i + 1)
		if i == 8:
			_kec.append([b.left(i), b.substr(i + 1).to_lower(), b.substr(i + 1)])

static func jumlah() -> int:
	_muat_nama()
	return _kec.size()

static func nama(kode: String) -> String:
	_muat_nama()
	return "Kampung 27" if kode == Daerah.BAWAAN else _nama.get(kode, kode)

## "Kabupaten Karawang, Jawa Barat"
static func di_mana(kode: String) -> String:
	_muat_nama()
	if kode == Daerah.BAWAAN:
		return "Peta utama"
	return "%s, %s" % [_nama.get(kode.left(5), ""), _nama.get(kode.left(2), "")]

## Kecamatan yang cocok dengan ketikan. Boleh dicampur nama kabupatennya: "tirtamulya karawang".
## Yang namanya persis atau berawalan sama didahulukan.
static func cari(teks: String, banyak := 30) -> Array:
	_muat_nama()
	var kata := teks.to_lower().strip_edges().split(" ", false)
	if kata.is_empty():
		return []
	var utuh := " ".join(kata)
	var o := []
	for k in _kec:
		var semua := ""
		var cocok := true
		for q in kata:
			if (k[1] as String).contains(q):
				continue
			if semua == "":
				semua = (String(_nama.get((k[0] as String).left(5), "")) + " " + String(_nama.get((k[0] as String).left(2), ""))).to_lower()
			if not semua.contains(q):
				cocok = false
				break
		if not cocok:
			continue
		var n := 3
		if k[1] == utuh:
			n = 0
		elif (k[1] as String).begins_with(utuh) or (k[1] as String).begins_with(kata[0]):
			n = 1
		elif (k[1] as String).contains(kata[0]):
			n = 2
		o.append([n, k[1], k[0]])
	o.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	return o.slice(0, banyak).map(func(a: Array) -> String: return a[2])

static func punya() -> Array:
	var o := Daerah.IKUT.duplicate()
	for f in (DirAccess.get_files_at(SIMPAN) if DirAccess.dir_exists_absolute(SIMPAN) else PackedStringArray()):
		if f.ends_with(".f27") and not f.get_basename() in o:
			o.append(f.get_basename())
	return o

## [panjang, sidik, jumlah rumah], atau kosong kalau petanya belum dibuat.
static func paket(kode: String) -> Array:
	return (_paket.get(kode.left(5), {}) as Dictionary).get(kode, [])

## Peta yang sudah diunduh tetapi di situs sudah ada yang lebih baru.
static func usang(kode: String) -> bool:
	var k := paket(kode)
	var p := SIMPAN + kode + ".f27"
	if k.is_empty() or kode in Daerah.IKUT or not FileAccess.file_exists(p):
		return false
	return not sidik(kode).begins_with(str(k[1]))

static func sidik(kode: String) -> String:
	return FileAccess.get_sha256(Daerah.berkas(kode)) if Daerah.ada(kode) else ""

static func daftar_siap() -> bool:
	return not _paket.is_empty()

static func _pakai_paket(b: PackedByteArray) -> bool:
	var j = JSON.parse_string(_buka(b, 8 << 20).get_string_from_utf8())
	if not (j is Dictionary) or int(j.get("versi", 0)) != 1 or not (j.get("paket") is Dictionary):
		return false
	_paket = j["paket"]
	return true

## Daftar paket yang tersedia: dari simpanan kalau masih baru, selain itu dari internet.
func segarkan() -> void:
	var p := SIMPAN + "paket.bin"
	var umur := Time.get_unix_time_from_system() - FileAccess.get_modified_time(p) if FileAccess.file_exists(p) else 1e12
	if FileAccess.file_exists(p) and (_paket.is_empty() or umur < BASI):
		_pakai_paket(FileAccess.get_file_as_bytes(p))
	if umur < BASI and not _paket.is_empty():
		berubah.emit()
		return
	var b := await _ambil(sumber + "paket.bin")
	if _pakai_paket(b):
		DirAccess.make_dir_recursive_absolute(SIMPAN)
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(b)
	berubah.emit()

func _ambil(alamat: String) -> PackedByteArray:
	var r := HTTPRequest.new()
	r.timeout = 60.0
	r.body_size_limit = PALING_BESAR
	r.use_threads = false      # dengan benang sendiri, membatalkan saat internet macet membekukan game sampai sambungannya menyerah
	add_child(r)
	_minta = r
	if r.request(alamat) != OK:
		r.queue_free()
		return PackedByteArray()
	var j: Array = await r.request_completed
	r.queue_free()
	if _minta == r:
		_minta = null
	return j[3] if int(j[0]) == HTTPRequest.RESULT_SUCCESS and int(j[1]) == 200 else PackedByteArray()

## Benar kalau petanya sudah tersimpan dan terbaca.
func unduh(kode: String) -> bool:
	galat = ""
	var perbarui := usang(kode)
	if Daerah.ada(kode) and not perbarui:
		return true
	var k := paket(kode)
	if k.is_empty() or int(k[0]) <= 0 or int(k[0]) > PALING_BESAR:
		galat = "Peta %s belum dibuat" % nama(kode)
		berubah.emit()
		return false
	sedang = kode
	_dibatalkan = false
	maju = 0.0
	_panjang = int(k[0])
	berubah.emit()
	var b := await _ambil(sumber + kode + ".f27")
	sedang = ""
	if _dibatalkan:
		berubah.emit()
		return false
	if b.is_empty():
		galat = "Unduhan putus. Periksa internet lalu coba lagi."
	elif not _simpan(kode, b, str(k[1])):
		DirAccess.remove_absolute(SIMPAN + "paket.bin")      # bisa juga petanya baru diperbarui dan daftar di sini yang lama
		_paket = {}
		segarkan()
		galat = "Berkasnya rusak di jalan. Coba unduh lagi."
	if perbarui and galat != "":      # peta lamanya masih bisa dipakai
		galat = ""
	berubah.emit()
	return galat == ""

func _simpan(kode: String, b: PackedByteArray, sidik: String) -> bool:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	if not h.finish().hex_encode().begins_with(sidik) or sidik.length() < 16 or not Daerah.new().baca(b):
		return false
	DirAccess.make_dir_recursive_absolute(SIMPAN)
	var p := SIMPAN + kode + ".f27"
	var f := FileAccess.open(p + ".baru", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(b)
	f.close()
	return DirAccess.rename_absolute(p + ".baru", p) == OK

func batal() -> void:
	_dibatalkan = true
	if _minta != null:
		_minta.cancel_request()
		_minta.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())

func _process(_dt: float) -> void:
	if sedang != "" and _minta != null:
		maju = clampf(float(_minta.get_downloaded_bytes()) / maxf(1.0, _panjang), 0.0, 1.0)
