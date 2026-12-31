extends RefCounted
## Tombol "Kirim laporan": tipe HP, setelan gambar, dan kelancaran laga atau Jelajah terakhir, dikirim ke pembuat game
## hanya kalau pemain menekannya. Tidak ada nama, email, akun, atau lokasi di dalamnya.

const BERKAS := "user://kelancaran.cfg"
const LAMA := 900             # detik terakhir yang diingat
const Online = preload("res://scripts/online.gd")

static var _detik := {}       # "laga" atau "jelajah" -> fps tiap detik
static var _t := 0.0
static var _n := 0
static var _mode := ""
static var _sudah_baca := false
static var _dari_berkas := {}
static var berkas := BERKAS   # diganti saat diuji

## Dipanggil tiap bingkai permainan; dt sudah waktu nyata, bukan waktu gerak lambat.
static func bingkai(mode: String, dt: float) -> void:
	if mode != _mode:
		_mode = mode
		_detik[mode] = PackedFloat32Array()
		_t = -3.0             # tiga detik pertama masih memuat
		_n = 0
	_t += dt
	if _t < 0.0:
		return
	_n += 1
	if _t < 1.0:
		return
	if _t < 3.0:              # jeda lebih lama dari itu: aplikasinya sedang ditinggal, bukan berat
		var d: PackedFloat32Array = _detik[mode]
		d.append(_n / _t)
		if d.size() > LAMA:
			d = d.slice(d.size() - LAMA)
		_detik[mode] = d
	_t = 0.0
	_n = 0

## Laga atau Jelajah selesai: angkanya diingat, jadi masih bisa dilaporkan sesudah gamenya dibuka lagi.
static func simpan() -> void:
	_mode = ""
	var c := ConfigFile.new()
	for m in ["laga", "jelajah"]:
		var u := ukuran(m)
		if not u.is_empty():
			c.set_value("fps", m, u)
	c.save(berkas)

static func ukuran(mode: String) -> Dictionary:
	var d: PackedFloat32Array = _detik.get(mode, PackedFloat32Array())
	if d.size() >= 20:
		var urut := d.duplicate()
		urut.sort()
		var jumlah := 0.0
		for f in d:
			jumlah += f
		return {"fps": roundi(jumlah / d.size()), "berat": roundi(urut[int(d.size() * 0.1)]), "detik": d.size()}
	if not _sudah_baca:
		_sudah_baca = true
		var c := ConfigFile.new()
		if c.load(berkas) == OK:
			for m in ["laga", "jelajah"]:
				var u = c.get_value("fps", m, null)
				if u is Dictionary and ["fps", "berat", "detik"].all(func(k: String) -> bool: return u.get(k) is int):
					_dari_berkas[m] = u
	return _dari_berkas.get(mode, {})

## Persis yang dikirim; layar Bantuan menampilkan isi yang sama ke pemain sebelum ia menekan Kirim.
static func isi(catatan := "") -> Dictionary:
	var hp := OS.get_name() in ["Android", "iOS"]
	var l := DisplayServer.screen_get_size()
	var d := {
		"versi": String(ProjectSettings.get_setting("application/config/version", "0.0")),
		"hp": (OS.get_model_name() if hp else OS.get_processor_name()).strip_edges(),
		"os": "%s %s" % [OS.get_name(), OS.get_version_alias().get_slice(" ", 0)],
		"gpu": RenderingServer.get_video_adapter_name(),
		"ram": snappedf(float(OS.get_memory_info().get("physical", 0)) / 1e9, 0.1),
		"layar": "%dx%d" % [maxi(l.x, l.y), mini(l.x, l.y)],
		"mutu": clampi(Settings.grafis, 0, 3), "batas": Settings.fps_batas, "tangga": Settings.tangga,
		"catatan": catatan.strip_edges().left(300),
	}
	if String(d["hp"]) == "":
		d["hp"] = "Tidak dikenal"
	for m in ["laga", "jelajah"]:
		if not ukuran(m).is_empty():
			d[m] = ukuran(m)
	return d

static func bacaan(d: Dictionary) -> String:
	var b := PackedStringArray(["%s, %s, RAM %s GB" % [d["hp"], d["os"], d["ram"]], "%s, layar %s, game versi %s" % [d["gpu"], d["layar"], d["versi"]]])
	for m in [["laga", "Laga terakhir"], ["jelajah", "Jelajah terakhir"]]:
		if d.has(m[0]):
			b.append("%s: %d fps, saat berat %d fps" % [m[1], d[m[0]]["fps"], d[m[0]]["berat"]])
	if not d.has("laga") and not d.has("jelajah"):
		b.append("Belum ada ukuran laga. Main dulu sebentar, atau tulis keluhannya di bawah.")
	return "\n".join(b)

## "" kalau terkirim, selain itu kalimat untuk pemain.
static func kirim(induk: Node, d: Dictionary, alamat := Online.WEB) -> String:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	req.max_redirects = 0
	req.body_size_limit = 65536
	induk.add_child(req)
	if req.request(alamat + "/api/laporan", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(d)) != OK:
		req.queue_free()
		return "Belum bisa mengirim. Coba lagi sebentar lagi."
	var jawab: Array = await req.request_completed
	req.queue_free()
	if int(jawab[0]) != HTTPRequest.RESULT_SUCCESS:
		return "Belum terkirim. Periksa internetmu, lalu coba lagi."
	if int(jawab[1]) == 201:
		return ""
	var b = JSON.parse_string((jawab[3] as PackedByteArray).get_string_from_utf8())
	var pesan := String(b.get("pesan", "")) if b is Dictionary else ""
	return pesan if pesan != "" and int(jawab[1]) in [422, 429] else "Laporan belum bisa diterima. Coba lagi nanti."
