extends RefCounted
## Rumah pilihan pemain di tiap kecamatan. Letaknya bisa jadi rumah sungguhan, jadi hanya tersimpan di perangkat ini:
## tidak ikut simpanan utama, yang dikirim ke server kalau pemainnya masuk akun.

const BERKAS := "user://rumahku.json"
static var _isi = null           # kode kecamatan -> [tengah x, y, depan pintu x, y, arah keluar x, y]

static func _sah(d) -> Dictionary:
	var o := {}
	if d is Dictionary:
		for k in d:
			if k is String and k.length() == 8 and d[k] is Array and d[k].size() == 6 and d[k].all(func(x) -> bool: return typeof(x) in [TYPE_INT, TYPE_FLOAT] and absf(x) < 1e5):
				o[k] = d[k]
	return o

static func semua() -> Dictionary:
	if _isi == null:
		_isi = _sah(JSON.parse_string(FileAccess.get_file_as_string(BERKAS))) if FileAccess.file_exists(BERKAS) else {}
	return _isi

static func lupa() -> void:      # untuk tes: seperti game baru dibuka
	_isi = null

static func di(kode: String) -> Array:
	return semua().get(kode, [])

static func atur(kode: String, d: Array) -> void:
	if d.is_empty():
		semua().erase(kode)
	else:
		semua()[kode] = d
	var f := FileAccess.open(BERKAS, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_isi))

## 1.2.0 menaruhnya di simpanan utama. Yang masih ada di sana dipindahkan ke sini.
static func pindahkan(d) -> void:
	var lama := _sah(d)
	for k in lama:
		if di(k).is_empty():
			atur(k, lama[k])
