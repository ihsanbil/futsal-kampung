extends RefCounted
## Mengenalkan stik yang urutan tombolnya tidak diketahui, misalnya stik PS2 lewat konverter USB: tombolnya diminta
## ditekan satu per satu, lalu hasilnya menjadi baris pemetaan Godot (guid,nama,a:b2,b:b1,...).

signal maju                # langkah berganti
signal selesai(peta: String)

## [kunci, lambang di layar, perintah]
const LANGKAH := [["a", "A", "Tekan tombol ini"], ["b", "B", "Tekan tombol ini"], ["x", "X", "Tekan tombol ini"], ["y", "Y", "Tekan tombol ini"],
	["leftshoulder", "LB", "Tekan tombol bahu kiri depan"], ["rightshoulder", "RB", "Tekan tombol bahu kanan depan"],
	["lefttrigger", "LT", "Tekan tombol bahu kiri belakang"], ["righttrigger", "RT", "Tekan tombol bahu kanan belakang"],
	["start", "START", "Tekan Start"], ["rightstick", "R3", "Tekan stik kanan ke dalam"],
	["dpup", "ATAS", "Tekan tombol arah atas"], ["dpright", "KANAN", "Tekan tombol arah kanan"],
	["rightx", "R", "Dorong stik kanan ke kanan"], ["righty", "R", "Dorong stik kanan ke atas"]]
const LAMA := 0.12         # sumbu harus didorong selama ini, supaya goyangan tidak terbaca

var alat := 0
var i := 0
var guid := ""
var nama := ""
var _dapat := {}           # kunci -> "b2", "a3", "+a4", "a2~"
var _awal := {}            # sumbu -> letak diamnya
var _jejak := {}           # sumbu -> [terkecil, terbesar, sekarang, lama terdorong]
var _tahan := {}           # tombol yang masih ditekan dari langkah sebelumnya

func _init(alat_: int) -> void:
	alat = alat_
	guid = Input.get_joy_guid(alat)
	nama = Input.get_joy_name(alat).replace(",", " ")

func langkah() -> Array:
	return LANGKAH[i] if i < LANGKAH.size() else []

func masuk(e: InputEvent) -> void:
	if e.device != alat or i >= LANGKAH.size():
		return
	var kunci: String = LANGKAH[i][0]
	if e is InputEventJoypadButton:
		if not e.pressed:
			_tahan.erase(e.button_index)
			return
		_tahan[e.button_index] = true
		var b := "b%d" % e.button_index
		if not kunci in ["rightx", "righty"] and not b in _dapat.values():
			_catat(b)
	elif e is InputEventJoypadMotion:
		var s: int = e.axis
		if not _awal.has(s):
			_awal[s] = e.axis_value if absf(e.axis_value) > 0.9 else 0.0      # pelatuk analog diam di -1, dan nilai diamnya dikirim lebih dulu
		var j: Array = _jejak.get(s, [_awal[s], _awal[s], 0.0, 0.0])
		_jejak[s] = [minf(j[0], e.axis_value), maxf(j[1], e.axis_value), e.axis_value, j[3]]

## Sumbu baru dihitung kalau terdorong sebentar.
func detik(dt: float) -> void:
	if i >= LANGKAH.size() or not LANGKAH[i][0] in ["lefttrigger", "righttrigger", "dpup", "dpright", "rightx", "righty"]:
		return
	var kunci: String = LANGKAH[i][0]
	for s in _jejak:
		var j: Array = _jejak[s]
		if absf(j[2] - _awal[s]) < 0.6:
			j[3] = 0.0
			continue
		j[3] += dt
		if j[3] < LAMA or s < 2 and not kunci.begins_with("dp") or _dipakai(s, kunci):
			continue
		var naik: bool = j[2] > _awal[s]
		match kunci:
			"rightx":
				_catat("a%d%s" % [s, "" if naik else "~"])
			"righty":
				_catat("a%d%s" % [s, "~" if naik else ""])
			"dpup", "dpright":
				_catat("%sa%d" % ["+" if naik else "-", s])
			_:
				_catat("a%d%s" % [s, "" if naik else "~"] if absf(_awal[s]) > 0.9 else "%sa%d" % ["+" if naik else "-", s])
		return

## Dua pelatuk boleh berbagi satu sumbu dengan arah berlawanan; selain itu satu sumbu satu fungsi.
func _dipakai(s: int, kunci: String) -> bool:
	for k in _dapat:
		var v: String = _dapat[k]
		if v.contains("a") and int(v.trim_prefix("+").trim_prefix("-").trim_prefix("a").trim_suffix("~")) == s:
			var arah: String = "+" if _jejak[s][2] > _awal[s] else "-"
			if not (v[0] in ["+", "-"] and v[0] != arah and kunci.left(2) == k.left(2)) and not (kunci == "righttrigger" and k == "lefttrigger" and v[0] in ["+", "-"] and v[0] != arah):
				return true
	return false

func lewati() -> void:
	_catat("")

func _catat(v: String) -> void:
	if v != "":
		_dapat[LANGKAH[i][0]] = v
	i += 1
	for s in _jejak:
		_jejak[s][3] = -0.25      # beri waktu melepas dulu
	if i >= LANGKAH.size():
		selesai.emit(peta())
	else:
		maju.emit()

func peta() -> String:
	var d := _dapat.duplicate()
	d["leftx"] = "a0"
	d["lefty"] = "a1"
	var terpakai: Array = d.values()
	if d.has("rightstick"):      # di semua stik yang dikenal, L3 bernomor tepat sebelum R3
		var l := "b%d" % (int(d["rightstick"].substr(1)) - 1)
		if not l in terpakai:
			d["leftstick"] = l
	var baris := PackedStringArray([guid, nama])
	# tombol arah: "topi" (hat) dikirim Godot sebagai 11 sampai 14 dan bertabrakan dengan tombol bernomor sama
	var atas: String = d.get("dpup", "")
	var kanan: String = d.get("dpright", "")
	d.erase("dpup")
	d.erase("dpright")
	if atas == "b11" and kanan == "b14" or atas == "":
		baris.append_array(["dpup:h0.1", "dpright:h0.2", "dpdown:h0.4", "dpleft:h0.8"])
		if atas != "" and d.get("rightstick", "") == "b8":      # stik yang sudah dirapikan mesin: arahnya tombol biasa
			baris.append_array(["dpup:b11", "dpdown:b12", "dpleft:b13", "dpright:b14"])
	elif atas.begins_with("b") and kanan.begins_with("b"):
		var a := int(atas.substr(1))
		var k := int(kanan.substr(1))
		var searah := k == a + 1      # atas, kanan, bawah, kiri; selain itu atas, bawah, kiri, kanan
		baris.append_array(["dpup:b%d" % a, "dpright:b%d" % k, "dpdown:b%d" % (a + 2 if searah else a + 1), "dpleft:b%d" % (a + 3 if searah else a + 2)])
	elif not atas.contains("a1") and atas.contains("a") and kanan.contains("a"):
		var lawan := {"+": "-", "-": "+"}
		baris.append_array(["dpup:" + atas, "dpdown:" + lawan[atas[0]] + atas.substr(1), "dpright:" + kanan, "dpleft:" + lawan[kanan[0]] + kanan.substr(1)])
	for k in d:
		baris.append("%s:%s" % [k, d[k]])
	return ",".join(baris) + ","

## Memasang pemetaan yang tersimpan untuk stik ini, atau mencabutnya selama dikenalkan ulang.
static func pasang(alat_: int, peta_: String) -> void:
	var g := Input.get_joy_guid(alat_)
	if g != "":
		Input.remove_joy_mapping(g)
		if peta_ != "":
			Input.add_joy_mapping(peta_, true)

## Stik yang namanya sama persis dengan nama aslinya di Windows belum ada di daftar, kecuali buatan Microsoft, Sony, dan Nintendo.
static func asing(alat_: int) -> bool:
	var info := Input.get_joy_info(alat_)
	return not info.has("xinput_index") and not String(info.get("vendor_id", "0")) in ["1118", "1356", "1406"] and String(info.get("raw_name", "")) == Input.get_joy_name(alat_)
