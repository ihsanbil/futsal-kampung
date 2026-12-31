extends RefCounted
## Kecamatan yang sedang dimainkan dan rumah pilihan pemain di tiap kecamatan. Keduanya bisa menunjuk tempat tinggal sungguhan,
## jadi hanya tersimpan di perangkat ini: tidak ikut simpanan utama, yang dikirim ke server kalau pemainnya masuk akun.

const BERKAS := "user://rumahku.json"
static var _isi = null           # {"daerah": kode, "rumah": {kode: [tengah x, y, depan pintu x, y, arah keluar x, y]}}

static func _kode(k) -> bool:
	return k is String and k.length() == 8 and k[2] == "." and k[5] == "." and (k as String).replace(".", "").is_valid_int()

static func _sah(d) -> Dictionary:
	var o := {}
	if d is Dictionary:
		for k in d:
			if _kode(k) and d[k] is Array and d[k].size() == 6 and d[k].all(func(x) -> bool: return typeof(x) in [TYPE_INT, TYPE_FLOAT] and absf(x) < 1e5):
				o[k] = d[k]
	return o

static func _baca() -> Dictionary:
	if _isi == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string(BERKAS)) if FileAccess.file_exists(BERKAS) else null
		d = d if d is Dictionary else {}
		_isi = {"daerah": d["daerah"] if _kode(d.get("daerah")) else "", "rumah": _sah(d.get("rumah"))}
	return _isi

static func _tulis() -> void:
	var f := FileAccess.open(BERKAS, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_isi))

static func lupa() -> void:      # untuk tes: seperti game baru dibuka
	_isi = null

## Kode kecamatan yang sedang dimainkan, atau kosong untuk yang ikut di dalam game.
static func daerah() -> String:
	return _baca()["daerah"]

static func atur_daerah(kode: String) -> void:
	_baca()["daerah"] = kode if _kode(kode) else ""
	_tulis()

static func di(kode: String) -> Array:
	return _baca()["rumah"].get(kode, [])

static func atur(kode: String, d: Array) -> void:
	if d.is_empty():
		_baca()["rumah"].erase(kode)
	else:
		_baca()["rumah"][kode] = d
	_tulis()

## 1.2.0 menaruh keduanya di simpanan utama. Yang masih ada di sana dipindahkan ke sini.
static func pindahkan(d: Dictionary) -> void:
	var lama := _sah(d.get("rumahku"))
	for k in lama:
		if di(k).is_empty():
			atur(k, lama[k])
	if _kode(d.get("daerah")) and daerah() == "":
		atur_daerah(d["daerah"])
