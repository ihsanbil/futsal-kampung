extends RefCounted
## Otak meja komentar. Mengikuti jalannya laga di HP ini, lalu memilih apa yang diucapkan rekan Gilang dan kapan
## Gilang menyahut: nama pemain yang membawa bola, nama gocekan, arti sebuah gol, skor, sisa waktu, dan saran yang
## cocok dengan cara mainmu. Kalimatnya di tools/komentar/naskah.py, pemutarnya scripts/komentar.gd.
## Tiap HP memihak tim yang dipegangnya; dua orang beradu di satu HP dilayani tanpa memihak.

const TANPA_PIHAK := ["sapu", "blok", "tembak", "kecele", "kiper", "adu_masuk", "adu_gagal", "rebut"]
const TENANG := 3.4            # detik tanpa komentar sebelum mereka mengobrol
const LAMA_DIAM := 24.0        # selama ini tanpa obrolan: jeda pendek pun dipakai
const JEDA_NAMA := 2.2         # detik antara dua panggilan nama

var m                          # match.gd
var k                          # komentar.gd
var netral := false            # dua orang beradu di HP yang sama
var _t := 0.0
var _pakai := {}               # kunci -> kapan terakhir dipakai
var _kali := {}                # kunci -> berapa kali dipakai
var _state := ""
var _babak := 1
var _bawa = null               # pembawa bola
var _bawa_t := 0.0             # sudah berapa lama
var _tadi: Array = []          # pembawa bola sebelumnya
var _tim := -1                 # tim yang menguasai bola
var _tim_t := 0.0
var _runtun := [0, 0]          # operan berturut-turut yang sampai
var _tembakan := [0, 0]
var _ditepis := [0, 0]         # tembakan tim ini yang digagalkan kiper
var _meleset := 0
var _tembak_t := -99.0
var _kecele := 0
var _hilang: Array[float] = [] # kapan saja bola kita lepas
var _gol := {}                 # pemain -> jumlah gol
var _skor := [0, 0]
var _pernah_tertinggal := [false, false]
var _gol_baru := []            # [tim, cara, kapan]
var _sebut_skor := false
var _jam_lalu := 9999.0
var _kurang := [false, false]
var _obrol_t := 0.0
var _rng := RandomNumberGenerator.new()

func _init(laga, komentar) -> void:
	m = laga
	k = komentar
	netral = m.berdua and m.tim2 >= 0 and m.tim2 != m.timku
	_rng.randomize()

# ------------------------------------------------------------------ memilih kata
func r(kunci: String) -> String:
	return k.pilih("rekan/" + kunci)

## Nama dibaca kalau ada rekamannya, kalau tidak nomor punggungnya.
func nama(p, semangat := false) -> String:
	if p == null:
		return ""
	var n: String = kunci_nama(p.nama)
	for coba in [n, kunci_nama(String(p.nama).get_slice(" ", 0))]:
		var j := "rekan/nama_%s_%d" % [coba, 2 if semangat else 1]
		if coba != "" and k.rekaman(j) != null:
			return j
	return r("nomor_%d" % p.number)

static func kunci_nama(n: String) -> String:
	var out := ""
	for c in n.strip_edges().to_lower():
		out += c if c >= "a" and c <= "z" or c >= "0" and c <= "9" else "_"
	return out

func skor() -> String:
	var a: int = m.score[m.timku]
	var b: int = m.score[1 - m.timku]
	if a == b:
		return r("imbang_%d" % a)
	return "" if netral else r(("unggul_%d_%d" if a > b else "tinggal_%d_%d") % [maxi(a, b), mini(a, b)])

## Kunci yang sesuai pihak: apa adanya untuk tim di HP ini, "_lawan" untuk lawannya.
func sisi(kunci: String, tim: int) -> String:
	if netral:
		return kunci if kunci in TANPA_PIHAK else ""
	return kunci if tim == m.timku else kunci + "_lawan"

func bisa(kunci: String, jarak: float, peluang := 1.0) -> bool:
	return kunci != "" and _t - float(_pakai.get(kunci, -999.0)) >= jarak and _rng.randf() < peluang

func _tandai(kunci: String) -> void:
	_pakai[kunci] = _t
	_kali[kunci] = int(_kali.get(kunci, 0)) + 1

## Yang ringan (penting di bawah 3) hanya kalau pemain memilih komentator yang ramai.
func ucap(kunci: String, penting: int, jarak: float, peluang := 1.0, opsi := {}) -> bool:
	if penting < 3 and not Settings.komentar_ramai or not bisa(kunci, jarak, peluang):
		return false
	var inti := r(kunci)
	if inti == "":
		return false
	if not k.ucapkan(opsi.get("depan", []) + [inti] + opsi.get("belakang", []), penting, float(opsi.get("tunda", 0.0)), float(opsi.get("umur", 0.0))):
		return false
	_tandai(kunci)
	return true

func _sahut(peluang: float) -> Array:
	return [k.pilih("setuju")] if _rng.randf() < peluang else []

# ------------------------------------------------------------------ kejadian dari match.gd
## Kejadian di lapangan. tim: yang melakukannya, p: pemainnya, x: keterangan.
func terima(jenis: String, tim: int, p, x: String) -> void:
	match jenis:
		"pegang":
			_pegang(p)
		"oper":
			if x == "":
				return
			ucap({"terobos": "terobos", "lambung": "lambung", "satu_dua": "satu_dua", "satu_sentuhan": "satu_sentuhan", "gaya": "umpan_gaya"}[x], 2 if x == "satu_dua" else 1, 9.0, 0.6)
		"sampai":
			_runtun[tim] += 1
			_runtun[1 - tim] = 0
			if _runtun[tim] in [5, 9, 14]:
				ucap(sisi("oper_rapi", tim), 1, 12.0, 0.9, {"umur": 1.5, "belakang": _sahut(0.5)})
		"potong", "rebut", "sapu", "blok":
			if jenis != "blok":
				_runtun = [0, 0]
			ucap(sisi(jenis, tim), 2, 4.0, 0.8, {"depan": [nama(p, true)] if _rng.randf() < 0.45 else []})
		"tembak":
			_tembakan[tim] += 1
			_tembak_t = _t
			if x == "salto":
				ucap("salto", 2, 4.0)
			elif x == "":
				ucap(sisi("tembak", tim), 2, 3.0, 0.6, {"depan": [nama(p, true)] if tim == m.timku and _rng.randf() < 0.4 else []})
		"gocek":
			ucap("gocek_" + x, 1 if _bawa == p and _rng.randf() < 0.5 else 2, 6.0, 0.8 if m.dikendali(p) else 0.5)
		"kecele":
			if tim == m.timku:
				_kecele += 1
			ucap(sisi("kecele", tim), 2, 6.0, 0.6, {"tunda": 0.25, "umur": 0.8})
		"juggling":
			ucap("juggling", 1, 15.0, 0.6)
		"kiper":
			_pegang(p)
			ucap(sisi("kiper", tim), 1, 12.0, 0.6)
		"mati":
			_bola_mati(tim, x)
		"langgar":      # tim: yang melanggar
			if m.langgar[tim] == m.BATAS_LANGGAR:
				ucap(sisi("lima", tim), 3, 5.0, 1.0, {"tunda": 1.5, "umur": 5.0})
		"kartu":
			ucap(x, 4, 0.0, 1.0, {"depan": [nama(p, true)], "tunda": 2.1 if x != "kedua" else 3.4, "umur": 2.0, "belakang": [k.pilih("gila")] if x != "kuning" and _rng.randf() < 0.6 else []})
		"geledek_siap":
			if tim == m.timku and not netral:
				ucap("geledek_siap", 2, 20.0, 1.0, {"umur": 4.0})
		"adu":
			ucap(("adu_kita" if tim == m.timku else "adu_lawan") if not netral else "", 4, 0.0, 0.8, {"tunda": 0.2})
		"adu_hasil":
			ucap(sisi("adu_masuk" if x == "gol" else "adu_gagal", tim), 5, 0.0, 1.0, {"tunda": 0.15})

## Kalimat Gilang yang juga perlu dicatat dan ditanggapi rekannya.
func ikut(jenis: String, tim: int, cara: String) -> void:
	match jenis:
		"gol":
			_gol_baru = [tim, cara, _t]
		"tepis":
			_ditepis[1 - tim if tim >= 0 else (_tim if _tim >= 0 else 0)] += 1
			ucap("muntah", 2, 9.0, 0.5, {"tunda": 1.2, "umur": 1.0})
		"melebar", "tinggi", "tipis":
			if _tim == m.timku:
				_meleset += 1
		"akhir":
			_akhir()

func _pegang(p) -> void:
	if p == _bawa:
		return
	if _bawa != null:
		_tadi.push_front(_bawa)
		_tadi.resize(mini(_tadi.size(), 3))
	_bawa = p
	_bawa_t = 0.0
	if p.team != _tim:
		if _tim == m.timku and m.state == "play":
			_hilang.append(_t)
			_hilang = _hilang.filter(func(x) -> bool: return _t - x < 45.0)
		_tim = p.team
		_tim_t = 0.0
		_runtun[1 - _tim] = 0
	if m.state != "play" or p.role == 0 or k.diam() < 0.25 or not Settings.komentar_ramai or _t - float(_pakai.get("nama", -99.0)) < JEDA_NAMA or _rng.randf() > 0.8:
		return
	var maju: float = p.global_position.x * m.attack_sign(p.team)
	var klip := [nama(p, maju > 3.0)]
	if _tadi.size() > 1 and _tadi[1] == p and bisa("lagi", 14.0, 0.5):
		klip.append(r("lagi"))
		_tandai("lagi")
	if k.ucapkan(klip, 1):
		_tandai("nama")

func _bola_mati(tim: int, x: String) -> void:
	match x:
		"sudut":
			ucap(sisi("sudut", tim), 2, 12.0, 0.85, {"tunda": 0.5, "umur": 2.0})
		"samping":
			ucap(sisi("samping", tim), 1, 22.0, 0.45, {"tunda": 0.4, "umur": 1.0})
		"bebas":
			ucap(sisi("bebas", tim), 2, 8.0, 0.8, {"tunda": 1.6, "umur": 4.0})
		"sepuluh":
			ucap(sisi("sepuluh", tim), 3, 5.0, 1.0, {"tunda": 1.2, "umur": 4.0})

# ------------------------------------------------------------------ gol
func _bahas_gol(tim: int, cara: String) -> void:
	var a: int = m.score[tim]
	var b: int = m.score[1 - tim]
	_skor = m.score.duplicate()
	var p = m.celebrate_p
	_sebut_skor = true
	_runtun = [0, 0]
	_tim = 1 - tim
	var depan := []
	var n := 0
	if p != null and p.team == tim and cara != "umpan masuk":
		var siapa := "%d/%d" % [tim, p.no_skuad]
		n = int(_gol.get(siapa, 0)) + 1
		_gol[siapa] = n
		depan = [nama(p, true)]
	if tim != m.timku and not netral:
		var j := "bobol"
		if a == b:
			j = "bobol_samakan"
		elif a == b + 1 and b > 0:
			j = "bobol_balik"
		elif a > b + 1:
			j = "bobol_jauh" if a > b + 2 else "bobol"
		elif a < b:
			j = "bobol_perkecil"
		ucap(j, 4, 0.0, 1.0, {"tunda": 0.6, "umur": 9.0})
	else:
		var siapa: String = {2: "dua_gol", 3: "tiga_gol"}.get(n, "banyak_gol" if n > 3 else "")
		if siapa == "":
			siapa = {"bola muntah": "gol_muntah", "bola liar": "gol_muntah", "tendangan bebas": "gol_bebas", "penalti": "gol_penalti", "gocekan": "gol_gocek"}.get(cara, "")
		if siapa != "":
			ucap(siapa, 4, 0.0, 1.0, {"depan": depan, "tunda": 0.6, "umur": 9.0})
		elif not depan.is_empty():
			k.ucapkan(depan + ([k.pilih("gila")] if _rng.randf() < 0.4 else []), 4, 0.6, 9.0)
		var arti := ""
		if m.half == 2 and m.clock < 25.0 and absi(a - b) <= 1:
			arti = "gol_telat"
		elif m.half == 1 and m.half_time - m.clock < 20.0:
			arti = "gol_cepat"
		elif not netral:
			if a == b:
				arti = "gol_samakan"
			elif a < b:
				arti = "gol_perkecil"
			elif a == 1:
				arti = "gol_pertama"
			elif a == b + 1:
				arti = "gol_balik" if _pernah_tertinggal[tim] and int(_kali.get("gol_balik", 0)) == 0 else "gol_unggul"
			elif a > b + 2:
				arti = "gol_jauh"
		ucap(arti, 4, 0.0, 1.0, {"tunda": 1.0, "umur": 12.0, "belakang": _sahut(0.4)})
	if a > b:
		_pernah_tertinggal[1 - tim] = true

# ------------------------------------------------------------------ awal, jeda, akhir
## Diucapkan selagi tim berjalan di lorong, atau sesudah peluit pertama kalau laga langsung mulai.
func sambut(tunda: float) -> void:
	var lap := String(m.cfg.get("lapangan", "arena"))
	k.ucapkan([r("sapa_" + lap)], 4, tunda, 6.0)
	var lawan: Dictionary = m.teams[1 - m.timku]
	var tim := "rekan/tim_%s_1" % kunci_nama(String(lawan.get("nama", "")))
	if netral or m.jar == "tamu" and m.timku == 1 or m.jar == "tuan" and m.tim2 == 1:
		k.ucapkan([r("teman")], 4, tunda, 12.0)
		return
	if k.rekaman(tim) != null:
		k.ucapkan([r("lawan"), tim], 4, tunda, 12.0)
	var judul := String(m.cfg.get("judul", "")).to_lower()
	var beda: float = m.strength(m.timku) - m.strength(1 - m.timku)
	var isi := "lebih_kuat" if beda > 0.07 else ("lebih_lemah" if beda < -0.07 else "seimbang")
	if judul.contains("semi"):
		isi = "semi"
	elif judul.contains("final"):
		isi = "final"
	elif Data.runtun >= 3 and _rng.randf() < 0.5:
		isi = "runtun"
	k.ucapkan([r(isi)] + _sahut(0.5), 4, tunda, 18.0)

func _jeda() -> void:
	var a: int = m.score[m.timku]
	var b: int = m.score[1 - m.timku]
	var isi := "jeda_imbang" if a == b else ("" if netral else ("jeda_unggul" if a > b else "jeda_tertinggal"))
	ucap(isi, 4, 0.0, 1.0, {"tunda": 1.0, "umur": 3.0, "depan": [k.pilih("tanya")] if _rng.randf() < 0.6 else []})
	if netral:
		return
	var ulas := ""
	if _tembakan[m.timku] > _tembakan[1 - m.timku] + 2:
		ulas = "jeda_tembak"
	elif _tembakan[m.timku] < 3:
		ulas = "jeda_kurang"
	elif int((m.catatan.get("oper_sampai", [0, 0]) as Array)[m.timku]) > 18:
		ulas = "jeda_oper"
	ucap(ulas, 4, 0.0, 1.0, {"tunda": 1.4, "umur": 12.0, "belakang": _sahut(0.6)})

func _akhir() -> void:
	var a: int = m.score[m.timku]
	var b: int = m.score[1 - m.timku]
	var isi := "seri_akhir"
	if a != b:
		isi = "" if netral else ("menang" if a > b else "kalah") + ("_telak" if absi(a - b) >= 3 else "_tipis")
	elif m.pen[0] != m.pen[1]:
		isi = "" if netral else ("menang_tipis" if (m.pen[0] > m.pen[1]) == (m.timku == 0) else "kalah_tipis")
	ucap(isi, 5, 0.0, 1.0, {"tunda": 1.5, "umur": 12.0})
	if not m.nilai_akhir.is_empty():
		ucap("terbaik", 5, 0.0, 1.0, {"tunda": 2.0, "umur": 18.0, "belakang": [nama(m.semua[m.nilai_akhir[1]], true)] + _sahut(0.5)})

# ------------------------------------------------------------------ tiap bingkai
func langkah(dt: float) -> void:
	if m.auto and not m.cfg.has("ulangan") or m.state == "ulang":
		return
	_t += dt
	if not _gol_baru.is_empty() and _t - _gol_baru[2] > 0.25:      # skor di HP tamu datang sedikit belakangan
		var g := _gol_baru
		_gol_baru = []
		_bahas_gol(g[0], g[1])
	if m.state != _state:
		_ganti_keadaan(_state, m.state)
		_state = m.state
	if m.state != "play":
		return
	_waktu()
	_bawa_t += dt
	_tim_t += dt
	for t in 2:
		var ada: bool = m.kartu != null and m.kartu.sisa(t) > 0
		if ada != _kurang[t]:
			_kurang[t] = ada
			ucap(sisi("kurang", t) if ada else "lengkap", 3, 1.0, 1.0, {"umur": 3.0})
	_genting()
	if k.diam() > (TENANG if _t - _obrol_t < LAMA_DIAM else 1.3) and Settings.komentar_ramai and _t - _tembak_t > 2.0:
		_obrolan()

func _ganti_keadaan(dari: String, ke: String) -> void:
	match ke:
		"kickoff":
			if _sebut_skor:
				_sebut_skor = false
				var s := skor()
				if s != "":
					k.ucapkan(([r("skor")] if _rng.randf() < 0.5 else []) + [s], 4, 0.3, 4.0)
					_tandai("skor")
				elif Settings.komentar_ramai:
					ucap("tengah", 2, 0.0, 1.0, {"tunda": 0.3, "umur": 2.0})
			_bawa = null
		"half":
			_jeda()
		"play":
			if dari == "kickoff" and m.half != _babak:
				_babak = m.half
				_jam_lalu = 9999.0

## Aba-aba waktu, sekali tiap babak.
func _waktu() -> void:
	var lalu := _jam_lalu
	_jam_lalu = m.clock
	if lalu > 9000.0:
		return
	var tim: int = m.timku
	var beda: int = m.score[tim] - m.score[1 - tim]
	for it in [[60.0, "menit%d" % m.half, 100.0], [30.0, "detik30", 50.0], [10.0, "detik10", 30.0]]:
		if lalu > it[0] and m.clock <= it[0] and m.half_time >= it[2]:
			var lanjut := []
			if m.half == 2 and it[0] > 10.0 and not netral:
				lanjut = [r("tahan" if beda > 0 else ("butuh_gol" if beda < 0 else "satu_gol"))]
				if it[0] == 60.0:
					lanjut.push_front(k.pilih("tanya"))
			ucap(it[1], 3, 0.0, 1.0, {"umur": 4.0, "belakang": lanjut})

## Yang mendesak: lawan sudah di depan gawang, teman sudah di depan gawang, bola dibawa terlalu lama.
func _genting() -> void:
	var p = m.ball.holder
	if p == null or netral or p.role == 0:
		return
	var s: float = m.attack_sign(p.team)
	var d: float = m.flat_dist(p.global_position, Vector3(m.HX * s, 0, 0))
	if p.team != m.timku:
		if d < 7.5 and absf(p.global_position.z) < 5.0 and bisa("awas", 16.0):
			if Settings.komentar_ramai and _rng.randf() < 0.7:
				k.kata("awas")
			_tandai("awas")
		return
	if d < 9.0 and absf(p.global_position.z) < 5.5 and _bawa_t > 0.9 and bisa("ayo_tembak", 15.0):
		if Settings.komentar_ramai and _rng.randf() < 0.7:
			k.kata("ayo_tembak")
		_tandai("ayo_tembak")
	elif _bawa_t > 4.2 and p == m.human:
		ucap("saran_oper", 1, 26.0, 0.02)
	elif _bawa_t > 1.2 and p.flat_speed() > 4.5 and p.velocity.x * s > 3.0 and k.diam() > 0.5:
		ucap("maju", 1, 7.0, 0.03)

## Laga sedang tenang: bahas yang paling cocok dengan keadaan sekarang.
func _obrolan() -> void:
	var tim: int = m.timku
	var beda: int = m.score[tim] - m.score[1 - tim]
	var sisa: float = m.clock + (m.half_time if m.half == 1 else 0.0)
	var jalan: float = m.half_time * 2.0 - sisa
	var pilihan := []            # [berat, kunci, jarak, depan, belakang]
	var s := skor()
	if s != "" and jalan > 20.0:
		pilihan.append([3.0, "skor", 50.0, [], [s]])
	if not netral:
		if _tembakan[tim] == 0 and jalan > 40.0 or _t - _tembak_t > 40.0 and _tim == tim:
			pilihan.append([3.0, "saran_tembak", 45.0, [], _sahut(0.4)])
		if _hilang.size() >= 5 and beda < 2:
			pilihan.append([3.0, "saran_sabar", 60.0, [], _sahut(0.3)])
		if _tim != tim and _tim_t > 11.0:
			pilihan.append([4.0, "saran_tekan", 35.0, [], []])
		var tenaga: Array = m.segar[tim].slice(1, 5)
		if m.jar != "tamu" and not tenaga.is_empty() and float(tenaga.min()) < 0.4:
			pilihan.append([3.0, "saran_ganti", 110.0, [], []])
		if _ditepis[tim] >= 4 and m.score[tim] == 0:
			pilihan.append([3.0, "saran_pojok", 100.0, [], _sahut(0.5)])
		if _meleset >= 3 and not _kali.has("melenceng"):
			pilihan.append([4.0, "melenceng", 999.0, [], []])
		if _ditepis[1 - tim] >= 4 and not _kali.has("puji_kiper"):
			pilihan.append([4.0, "puji_kiper", 999.0, [], _sahut(0.5)])
		if _kecele >= 4 and not _kali.has("puji_gocek"):
			pilihan.append([4.0, "puji_gocek", 999.0, [], [k.pilih("gila")]])
		if m.half == 2 and m.clock < m.half_time * 0.55:
			pilihan.append([2.5, "tahan" if beda > 0 else ("butuh_gol" if beda < 0 else "satu_gol"), 55.0, [k.pilih("tanya")] if _rng.randf() < 0.6 else [], []])
			if beda < 0 and beda > -4 and not _kali.has("tanya"):
				pilihan.append([2.0, "tanya", 999.0, [], [k.pilih("lihat")]])
	if m.score[0] + m.score[1] == 0 and jalan > 15.0 and jalan < m.half_time and not _kali.has("tebak"):
		pilihan.append([2.0, "tebak", 999.0, [], [k.pilih("lihat")]])
	if _tembakan[0] + _tembakan[1] > 7 and absi(beda) < 2:
		pilihan.append([1.5, "seru", 90.0, [], _sahut(0.3)])
	if m._riuh > 0.3:
		pilihan.append([1.5, "ramai", 80.0, [], []])
	pilihan.append([1.2, "fakta", 55.0, [], _sahut(0.3)])
	pilihan.append([1.2, "canda_gang" if String(m.cfg.get("lapangan", "")).begins_with("gang") else "canda_gor", 45.0, [], []])
	pilihan = pilihan.filter(func(x) -> bool: return bisa(x[1], x[2]))
	if pilihan.is_empty():
		return
	var jumlah := 0.0
	for x in pilihan:
		x[0] /= 1.0 + 0.5 * int(_kali.get(x[1], 0))
		jumlah += x[0]
	var u := _rng.randf() * jumlah
	for x in pilihan:
		u -= x[0]
		if u <= 0.0:
			_obrol_t = _t
			ucap(x[1], 1, 0.0, 1.0, {"depan": x[3], "belakang": x[4]})
			return
