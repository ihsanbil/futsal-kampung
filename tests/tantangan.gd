extends "res://tests/misi.gd"
## Tantangan kecamatan: lapangan desa, kapten, misi, dan final (tantangan.gd dan cerita_daerah.gd).
## BAGIAN=peta memeriksa susunannya di semua paket kecamatan, "alur" memainkan satu kecamatan sampai juara lewat robot misi.gd,
## "sisa" memainkan misi yang tidak terpilih di alur itu.

const Daerah = preload("res://scripts/daerah.gd")
const Tambahan = preload("res://scripts/tambahan_daerah.gd")
const Tantangan = preload("res://scripts/tantangan.gd")
const Isi = preload("res://scripts/cerita_daerah.gd")
const Rumah = preload("res://scripts/rumah.gd")
const Unduh = preload("res://scripts/unduh_daerah.gd")

func _ready() -> void:
	Data.awal_selesai = true
	Data.jelajah = {}
	var b := OS.get_environment("BAGIAN")
	if b in ["", "peta"]:
		_uji_peta()
	if b in ["", "alur", "sisa"]:
		Rumah.atur_daerah(OS.get_environment("KODE") if OS.get_environment("KODE") != "" else "32.15.16")
		j = Jelajah.new()
		add_child(j)
		j.hud.set_process(false)
		await _tunggu(20)
		if b != "sisa":
			await _uji_kecamatan()
		if b != "alur":
			await _uji_sisa()
	print("SELESAI gagal=%d" % gagal)
	get_tree().quit(int(gagal > 0))

# ------------------------------------------------------------------ susunannya
func _uji_peta() -> void:
	var acak := PackedByteArray()
	acak.resize(4096)
	var paket := []
	for k in Daerah.IKUT:
		paket.append(["res://assets/daerah/%s.f27" % k, k])
	var w := ProjectSettings.globalize_path("res://web/daerah/")
	for f in DirAccess.get_files_at(w):
		if f.ends_with(".f27"):
			paket.append([w + f, f.get_basename()])
	var jenis := {}
	for q in paket:
		var d = Daerah.new()
		if not d.baca(FileAccess.get_file_as_bytes(q[0])):
			_cek(false, "%s terbaca" % q[1])
			continue
		d.kode = q[1]
		var a := Time.get_ticks_msec()
		var t := Tambahan.new()
		t.susun(d, 0.3, acak)
		var ms := Time.get_ticks_msec() - a
		var n := _periksa_susunan(d, t, q[1] != Daerah.BAWAAN, jenis)
		_cek(n[0] == "", "%s %s: %d lapangan, %d tahap, %d ms%s" % [q[1], d.nama, t.lapang.size(), n[1], ms, "" if n[0] == "" else " SALAH: " + n[0]])
	_cek(jenis.size() >= 11, "semua jenis misi terpakai di suatu kecamatan (%s)" % ", ".join(jenis.keys()))

func _periksa_susunan(d, t, misi: bool, jenis: Dictionary) -> Array:
	var o: Dictionary = Isi.susun(d, t, misi)
	if t.lapang.size() < 4:
		return ["lapangannya kurang", 0]
	var nama := {}
	for x in o["tim"]:
		nama[x["kapten"]] = x["di"]
	for x in o["warga"]:
		nama[x["nama"]] = x["di"]
	if nama.size() != o["tim"].size() + o["warga"].size():
		return ["ada nama kembar", 0]
	for n in nama:
		var p: Vector2 = nama[n]
		if not d.di_dalam(p) or not d.rumah_dekat(p, 0.35).is_empty() or Daerah.GANG.has_point(p):
			return ["%s berdiri di dalam rumah atau di luar peta (%s)" % [n, p], 0]
		if p.length() > 2600.0:
			return ["%s terlalu jauh, %.0f m" % [n, p.length()], 0]
	for a in t.lapang.size():
		var l: Array = t.lapang[a]
		for x in [-12.0, 0.0, 12.0]:
			for z in [-7.0, 0.0, 7.0]:
				var p: Vector2 = l[0] + Vector2(x, z).rotated(-float(l[1]))
				if not d.rumah_dekat(p, 0.4).is_empty() or not d.jalan_dekat(p, 1.0).is_empty():
					return ["rumah atau jalan di dalam lapangan %s" % l[2], 0]
		for b in a:
			if (t.lapang[b][0] as Vector2).distance_to(l[0]) < 200.0:
				return ["dua lapangan berdempetan", 0]
	var laga := 0
	var dari := ""
	for x in o["alur"]:
		if x[0] == "laga":
			laga += 1
			continue
		var m: Dictionary = x[1]
		jenis[m["judul"]] = true
		if not nama.has(m["dari"]):
			return ["pemberi misi %s tidak ada" % m["dari"], 0]
		if m["langkah"][0]["j"] != "temui" or m["langkah"][0]["o"] != m["dari"]:
			return ["misi %s tidak mulai dari pemberinya" % m["judul"], 0]
		if not misi:
			return ["peta bawaan tidak boleh punya misi kecamatan", 0]
		dari = m["dari"]
	if laga != mini(6, t.lapang.size()) or o["alur"][-1][0] != "laga" or not o["tim"][-1]["akhir"]:
		return ["alurnya tidak berakhir di final", 0]
	if misi and (o["alur"][0][0] != "misi" or o["alur"].size() < laga + 4 or dari != Isi.LURAH):
		return ["misinya kurang: %d tahap" % o["alur"].size(), 0]
	return ["", o["alur"].size()]

# ------------------------------------------------------------------ memainkannya
func _dekati(p) -> void:
	if p.naik != null:
		p.naik.laju = 0.0
	j.turun()
	var d: Vector3 = p.facing
	if p.global_position.distance_to(p.rumah_asal) < 0.5:
		d = p.arah_rumah
	var ke: Vector3 = p.global_position + d * 1.4
	if j.flat_dist(ke, j.me.global_position) > 60.0:
		j.pindah(Vector2(ke.x, ke.z), Vector2(-d.x, -d.z))
	j.me.taruh(ke, -d)

func _uji_kecamatan() -> void:
	var t = j.tantangan
	var k: String = Daerah.aktif.kode
	Tantangan._baca().erase(k)
	_cek(t.isi["alur"].size() >= 8, "%s punya %d tahap" % [t.nama, t.isi["alur"].size()])
	_cek(j.tujuan().contains(Isi.BU), "tujuan pertama: %s" % j.tujuan())
	var akhir = j.cari(t.isi["tim"][-1]["kapten"])
	_dekati(akhir)
	await _tunggu(4)
	j._tekan("bicara")
	await _tunggu(2)
	_cek(j.ngobrol == akhir and not j.pilihan.any(func(x: Array) -> bool: return x[1] == "daerah_laga"), "kapten terakhir belum mau main: %s" % j._teks)
	j.pilih("dadah")
	while not t.kini().is_empty():
		var n: int = t.langkah_ke()[0]
		var a: Array = t.kini()
		var siapa: String = a[1]["dari"] if a[0] == "misi" else t.isi["tim"][a[1]]["kapten"]
		_dekati(j.cari(siapa))
		await _tunggu(4)
		_cek(j.hud._penting(j.cari(siapa)) and j.hud.peta.tanda().any(func(x: Dictionary) -> bool: return x["kunci"] == "o_" + siapa and x["warna"] == t.WARNA), "%s ditandai di peta" % siapa)
		_cek(j.flat_dist(j.cari(siapa).global_position, j.cari(siapa).rumah_asal) < 1.5, "%s ada di tempatnya" % siapa)
		_cek(j.hud.rupa_tombol("bicara")[1] == ("BICARA" if a[0] == "misi" else "TANTANG"), "tombol di dekat %s" % siapa)
		j._tekan("bicara")
		if a[0] == "misi":
			await _main(a[1]["judul"], 60 * 300)
		else:
			await _laga(t, k, a[1])
		_cek(t.maju(k) == n + 1 or Tantangan.juara(k), "tahap %d tercatat" % (n + 1))
		if t.langkah_ke()[0] == n:
			break
	_cek(Tantangan.juara(k) and Tantangan.piala() == 1, "juara %s" % t.nama)
	Tantangan.lupa()
	_cek(Tantangan.juara(k), "piala masih ada sesudah game ditutup")
	_cek(not Data.jelajah.has("daerah") and not JSON.stringify(Data.jelajah).contains(k), "kecamatannya tidak ikut simpanan akun")
	_cek(Perjalanan.bab() == 0 and Perjalanan.cerita() == 0, "cerita Gang 27 tidak ikut maju")

func _laga(t, k: String, i: int) -> void:
	await _tunggu(2)
	_cek(j.pilihan[0][1] == "daerah_laga", "%s mengajak main: %s" % [t.isi["tim"][i]["kapten"], j._teks])
	var minta := []
	var tangkap := func(x: String) -> void: minta.append(x)
	j.keluar.connect(tangkap)
	j.pilih("daerah_laga")
	await _gelap()
	await _tunggu(3)
	j.keluar.disconnect(tangkap)
	var c: Dictionary = j.laga_luar
	_cek(minta == ["laga_luar"] and c["kembali"] == "jelajah" and c["tim"][1]["nama"] == t.isi["tim"][i]["nama"], "laga lawan %s disiapkan di %s" % [c["tim"][1]["nama"], c["lapangan"]])
	j.state = "play"
	_hitam()
	var n: int = t.maju(k)
	var st := {"oper": 30, "rebut": 20, "gol": 6}
	(c["hasil_cb"] as Callable).call({"skor": [0, 3], "timku": 0, "stats": st})
	_cek(t.maju(k) == n, "kalah tidak menaikkan tahap")
	var koin := Data.koin
	(c["hasil_cb"] as Callable).call({"skor": [6, 0], "timku": 0, "stats": st})
	_cek(Data.koin > koin + 20 and Perjalanan.kabar["lulus"], "menang: %d koin" % (Data.koin - koin))
	(c["hasil_cb"] as Callable).call({"skor": [6, 0], "timku": 0, "stats": st})
	_cek(t.maju(k) in [n + 1, 1000], "main ulang tidak melompati tahap")
	var kabar := Perjalanan.kabar
	Perjalanan.kabar = {}
	t.sambut(j.cari(t.isi["tim"][i]["kapten"]), kabar)
	await _tunggu(3)
	if j.ngobrol != null:
		j.selesai_bicara()

func _uji_sisa() -> void:
	var t = j.tantangan
	var ada: Array = t.isi["alur"].filter(func(x: Array) -> bool: return x[0] == "misi").map(func(x: Array) -> String: return x[1]["judul"])
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for m in Isi._pilihan(Daerah.aktif, j.hampar.tambahan, t.isi, j.hampar.tambahan.lapang, r):
		if m["judul"] in ada:
			continue
		Tantangan._catat(Daerah.aktif.kode, 1)
		_dekati(j.cari(m["dari"]))
		await _tunggu(4)
		j.mulai_misi((m as Dictionary).merged({"daerah": Daerah.aktif.kode}))
		await _main(m["judul"], 60 * 300)
		_cek(Tantangan.maju(Daerah.aktif.kode) == 2, "%s tercatat" % m["judul"])
