extends Node
## Tes karier pemain: jadwal, musim sampai tamat, tawaran, timnas, simpanan, dan laga yang hanya mengendalikan satu orang.
## Jalankan: godot --headless --fixed-fps 60 --path . res://tests/legenda.tscn
const Match = preload("res://scripts/match.gd")
const L = preload("res://scripts/legenda.gd")
const Skuad = preload("res://scripts/skuad.gd")
var m
var _gagal := 0
var _akhir := {}

func _cek(benar: bool, ket: String) -> void:
	print("LEGENDA: ", "benar  " if benar else "GAGAL  ", ket)
	if not benar:
		_gagal += 1

func _tunggu(d: float) -> void:
	for i in int(d * 60.0):
		await get_tree().physics_frame

func _sampai(syarat: Callable, batas: float) -> bool:
	for i in int(batas * 60.0):
		if m != null and is_instance_valid(m) and m.state == "half" and m.papan != null:
			m.lanjutkan()      # tombol Lanjut saat turun minum
		if syarat.call():
			return true
		await get_tree().physics_frame
	return syarat.call()

func _hasil(nilai: float, a: int, b: int, gol := 0) -> Dictionary:
	var pen = null
	if a == b and L.berikut()["fase"] != "liga":
		pen = [4, 3]
	return {"skor": [a, b], "pen": pen, "rapor": [{"nama": L.aku()["nama"], "nomor": L.aku()["nomor"], "gol": gol, "umpan": 0}], "rapor2": [],
		"aku": {"nilai": nilai, "gol": gol, "umpan": 0, "terbaik": int(nilai > 8.0), "tugas": int(gol > 0), "kuning": 0, "merah": 0}}

func _data() -> void:
	L.baru({"nama": "Rangga", "marga": "Putra", "nomor": 7, "posisi": 4}, 3)
	var j: Array = Data.legenda["laga"]
	var tiap := {}
	var sepekan := true
	for r in range(1, 8):
		var ikut := {}
		for l in j.filter(func(x: Dictionary) -> bool: return int(x["ronde"]) == r):
			ikut[l["a"]] = 1
			ikut[l["b"]] = 1
			tiap["%d-%d" % [mini(l["a"], l["b"]), maxi(l["a"], l["b"])]] = 1
		sepekan = sepekan and ikut.size() == 8
	_cek(j.size() == 28 and tiap.size() == 28 and sepekan, "tujuh pekan, semua tim bertemu sekali")
	var lokal := true
	var naik_terus := true
	for t in range(1, 6):
		var nama := {}
		var kode := {}
		for i in 8:
			nama[L.tim(t, i)["nama"]] = 1
			kode[L.tim(t, i)["kode"]] = 1
			if t > 1 and L.kuat_tim(t, i) <= L.kuat_tim(t - 1, i):
				naik_terus = false
		lokal = lokal and nama.size() == 8 and kode.size() == 8
	_cek(lokal and L.nama_liga(1) == "Liga Gang" and L.nama_liga(5) == "Liga Nusantara" and String(L.tim(1, 0)["nama"]).begins_with("Gang "), "liga lokal lima tingkat, nama dan kode tim tidak kembar")
	_cek(naik_terus and L.kuat_tim(1, 0) >= 0.2, "kekuatan tim liga naik bertahap antar tingkat, tingkat pertama tidak terlalu lemah")
	var asal_nama: Array = L.tim(1, 3)["pemain"].map(func(p: Dictionary) -> String: return String(p["nama"]))
	var t := L.timku()
	var nomor: Array = t["pemain"].map(func(p: Dictionary) -> int: return int(p["nomor"]))
	var nama_semua: Array = t["pemain"].map(func(p: Dictionary) -> String: return String(p["nama"]))
	_cek(t["pemain"].size() == 11 and t["pemain"][4] == L.aku() and nomor.all(func(n: int) -> bool: return nomor.count(n) == 1), "kamu masuk tim di posisimu, nomor tidak kembar")
	_cek(asal_nama.all(func(n: String) -> bool: return nama_semua.has(n)), "tidak ada pemain asal yang hilang dari skuad saat kamu disisipkan")
	_cek(Data.tim_laga(t)["pemain"][4]["nama"] == "Rangga" and L.tim(1, 3)["pemain"][4]["nama"] != "Rangga", "tim aslinya tidak berubah")
	_cek(L.status() <= 1 and not L.sejak_awal() or L.status() >= 2, "pemain baru mulai dari %s (%d dari rata-rata tim %d)" % [L.STATUS[L.status()], L.nilai_aku(), L.rata(1, 3)])
	var p0 := float(Data.legenda["percaya"])
	var poin0 := int(Data.legenda["poin"])
	L.catat(_hasil(8.4, 3, 1, 2))
	_cek(float(Data.legenda["percaya"]) > p0 and int(Data.legenda["poin"]) >= poin0 + 4 and int(Data.legenda["ini"]["gol"]) == 2, "main bagus: pelatih makin percaya, dapat poin latihan")
	_cek(Data.legenda["laga"].filter(func(x: Dictionary) -> bool: return x["skor"] != null).size() == 4, "laga lain di pekan itu ikut dihitung")
	p0 = float(Data.legenda["percaya"])
	L.catat(_hasil(4.6, 0, 4))
	_cek(float(Data.legenda["percaya"]) < p0, "main buruk: kepercayaan turun")
	var k: String = "tembak"
	var n0 := int(L.aku()["mampu"][k])
	_cek(L.asah(k) and int(L.aku()["mampu"][k]) == n0 + 1, "poin latihan menaikkan kemampuan")
	# simpanan bolak-balik
	Data.simpan()
	var sebelum_dict: Dictionary = L.rapikan(Data.legenda.duplicate(true))
	var sebelum := JSON.stringify(sebelum_dict)
	Data.legenda = {}
	Data.muat()
	var sesudah: Dictionary = L.rapikan(Data.legenda.duplicate(true))
	if JSON.stringify(sesudah) != sebelum:
		for kunci in sebelum_dict:
			if JSON.stringify(sesudah.get(kunci)) != JSON.stringify(sebelum_dict[kunci]):
				print("  simpanan beda di ", kunci, ": ", JSON.stringify(sebelum_dict[kunci]), " -> ", JSON.stringify(sesudah.get(kunci)))
	_cek(JSON.stringify(sesudah) == sebelum and L.berikut()["ronde"] is int and int(L.berikut()["ronde"]) == 3, "simpanan kembali sama persis")
	# kartu merah: laga berikutnya ditonton
	var h := _hasil(5.0, 1, 1)
	h["aku"]["merah"] = 1
	L.catat(h)
	_cek(L.diskors(), "kartu merah: satu laga tidak boleh main")
	L.lewati()
	_cek(not L.diskors() and int(L.berikut()["ronde"]) == 5, "sesudah satu laga boleh main lagi")
	# sisa musim dimainkan sampai tamat: klasemen, juara, bonus, musim baru
	var koin0 := Data.koin
	for x in 20:
		if String(Data.legenda["fase"]) in ["akhir", "timnas"] or L.berikut().is_empty():
			break
		if L.diskors():
			L.lewati()
		else:
			L.catat(_hasil(7.6, 2, 1, 1))
	var klas := L.klasemen()
	var jumlah := {"main": 0, "gm": 0, "gk": 0, "poin": 0, "menang": 0, "seri": 0}
	for o in klas:
		for kunci in jumlah:
			jumlah[kunci] += int(o[kunci])
	_cek(klas.all(func(o: Dictionary) -> bool: return int(o["main"]) == 7) and jumlah["main"] == 56
		and jumlah["gm"] == jumlah["gk"] and jumlah["poin"] == 3 * jumlah["menang"] + jumlah["seri"],
		"klasemen semusim utuh: tiap tim 7 main, gol dan poin seimbang")
	_cek(L.juara_musim() >= 0 and int(Data.legenda["hasil_musim"]["juara"]) == L.juara_musim()
		and int(Data.legenda["hasil_musim"]["bonus"]) > 0 and Data.koin - koin0 == int(Data.legenda["hasil_musim"]["bonus"]),
		"juara musim tercatat dan bonus akhir musim dibayar sekali: %d koin" % int(Data.legenda["hasil_musim"]["bonus"]))
	L.pilih(-1 if L.boleh_bertahan() else 0)
	_cek(int(Data.legenda["musim"]) == 2 and (Data.legenda["laga"] as Array).size() == 28
		and (Data.legenda["laga"] as Array).all(func(l: Dictionary) -> bool: return l["skor"] == null)
		and int(Data.legenda["ini"]["laga"]) == 0 and L.juara_musim() == -1,
		"musim baru dimulai dengan jadwal bersih")

## Pemain yang selalu main sebagus nilai ini, dari umur 16 sampai pensiun.
func _karier(nilai: float, benih: int) -> Dictionary:
	seed(benih)
	L.baru({"nama": "Rangga", "marga": "Putra", "nomor": 10, "posisi": 4}, benih % 8)
	var r := RandomNumberGenerator.new()
	r.seed = benih
	var catat := {"tingkat": 1, "tn": 0, "laga": 0, "musim": 0, "nilai": 0, "tawaran": 0}
	for x in 400:
		var fase: String = Data.legenda["fase"]
		if fase == "akhir":
			catat["musim"] += 1
			catat["tawaran"] += int(not (Data.legenda["tawaran"] as Array).is_empty())
			if not L.boleh_lanjut():
				L.pensiun()
				break
			L.pilih(0 if not (Data.legenda["tawaran"] as Array).is_empty() and (not L.boleh_bertahan() or int(Data.legenda["tawaran"][0]["tingkat"]) > int(Data.legenda["tingkat"])) else -1)
			catat["tingkat"] = maxi(catat["tingkat"], int(Data.legenda["tingkat"]))
			continue
		if L.berikut().is_empty():
			_cek(false, "musim macet di fase %s" % fase)
			break
		if L.diskors():
			L.lewati()
			continue
		var n := clampf(nilai + r.randfn(0.0, 0.7), 3.0, 10.0)
		var g := clampi(roundi((n - 6.0) * 0.8), 0, 3)
		catat["laga"] += 1
		L.catat(_hasil(n, g + r.randi_range(0, 2), r.randi_range(0, 3), g))
		catat["nilai"] = maxi(catat["nilai"], L.nilai_aku())
		for i in 30:
			var pilihan: Array = ["tembak", "gocek", "lari", "oper"].filter(func(q: String) -> bool: return L.harga(q) <= int(Data.legenda["poin"]))
			if pilihan.is_empty():
				break
			L.asah(pilihan[r.randi() % pilihan.size()])
	catat["tn"] = int(Data.legenda["timnas"]["main"])
	catat["piala"] = (Data.legenda["piala"] as Array).size()
	catat["umur"] = int(L.aku()["umur"])
	return catat

func _musim() -> void:
	var bagus := _karier(7.4, 5)
	print("  main 7,4: ", bagus)
	_cek(bagus["umur"] == L.UMUR_HABIS and bagus["musim"] == L.UMUR_HABIS - 16 + 1, "karier berjalan %d musim sampai pensiun" % bagus["musim"])
	_cek(bagus["tingkat"] == 5 and bagus["tn"] > 0, "pemain bagus sampai Piala nasional dan timnas")
	_cek((Data.legenda["riwayat"] as Array).size() == bagus["musim"] and bagus["piala"] > 0, "riwayat tiap musim dan %d penghargaan tercatat" % bagus["piala"])
	var biasa := _karier(6.0, 6)
	print("  main 6,0: ", biasa)
	_cek(biasa["nilai"] < bagus["nilai"] and biasa["tawaran"] > 0, "pemain biasa kalah jauh, tetapi tetap ada klub yang mau")

# ------------------------------------------------------------------ laga
func _laga(satu := {}, extra := {}) -> void:
	if m != null:
		m.queue_free()
		await _tunggu(0.05)
	_akhir = {}
	var cfg := {"mode": "laga", "lapangan": "gang", "babak_detik": 90.0, "tim": [Data.tim_laga(L.timku()), Data.tim_laga(L.tim(1, 6))], "karier": true,
		"hasil_cb": func(r: Dictionary) -> Dictionary:
			_akhir = r
			return {"judul": "x", "baris": []},
		"satu": {"peran": int(L.aku()["posisi"]), "mulai": 1, "tugas": {"i": 0, "jenis": "gol", "sasaran": 1}, "percaya": 50.0}.merged(satu, true)}
	cfg.merge(extra, true)
	m = Match.new(cfg)
	add_child(m)
	m.rng.seed = 21 + int(OS.get_environment("BENIH"))
	await _tunggu(0.2)

func _main() -> void:
	L.baru({"nama": "Rangga", "marga": "Putra", "nomor": 7, "posisi": 4}, 3)
	await _laga()
	var aku = m.satu.aku
	_cek(m.human == aku and aku.nama == "Rangga" and aku.number == 7, "yang dikendalikan pemain buatanmu")
	# satu laga penuh tanpa menyentuh apa pun: kendali tidak pernah pindah, bola tidak pernah macet
	var pindah := 0
	var jauh := 0.0
	var langkah := 0.0
	var lalu: Vector3 = aku.global_position
	var dapat := 0
	var pegang := false
	for i in 60 * 60:
		await get_tree().physics_frame
		pindah += int(m.human != aku)
		langkah += m.flat_dist(lalu, aku.global_position)
		lalu = aku.global_position
		if m.ball.holder == aku and not pegang:
			dapat += 1
		pegang = m.ball.holder == aku
		if m.ball.holder == aku and m.state == "play" and i % 30 == 0:      # jangan ditahan selamanya
			m.do_pass(aku, aku.facing, "biasa")
	_cek(pindah == 0, "kendali tetap di satu orang selama satu menit laga")
	_cek(langkah > 60.0, "stik dilepas: badannya tetap bergerak ke tempatnya (%.0f m)" % langkah)
	print("  bola sampai ke kamu %d kali tanpa diminta" % dapat)
	# minta bola
	var sampai := 0
	var coba := 0
	for i in 60 * 150:
		await get_tree().physics_frame
		if m.state in ["half", "end"]:
			if m.papan != null and m.state == "half":
				m._babak2()
			if m.state == "end":
				break
		if m.state != "play" or not m.satu.bisa_minta() or m.ball.holder == null or m.ball.in_hands or m.satu.diminta():
			if m.ball.holder == aku and m.state == "play":
				m.do_pass(aku, aku.facing, "biasa")
			continue
		if coba >= 14:
			break
		coba += 1
		m._on_press("oper" if coba % 2 == 0 else "terobos")
		var dikirim := await _sampai(func() -> bool: return m.pass_target == aku or m.ball.holder == aku, 2.6)
		sampai += int(dikirim)
		await _tunggu(1.0)
	_cek(coba >= 8 and sampai >= coba * 0.6, "minta bola: %d dari %d kali dioper" % [sampai, coba])
	# lawan membawa bola: tombol OPER memanggil kawan ikut menekan, bukan ganti pemain.
	# Laga dan penguasaannya diatur langsung, bukan ditunggu dari jalannya laga
	# sebelumnya: sisa jam sesudah bagian minta bola tidak tentu, dan menunggu
	# lawan memegang bola bisa menghabiskan sisa babak sampai laga berakhir
	# sebelum OPER sempat ditekan (gagal CI 26 Des 2026: babak 2 sisa 31,7 ke 0).
	await _laga()
	aku = m.satu.aku
	var bantu := false
	for n in 6:
		await _sampai(func() -> bool: return m.state == "play", 8.0)
		var lawan = m.role_of(1, 4)
		lawan.stun = 0.0
		aku.stun = 0.0
		m.pass_target = null
		m.ball.holder = null
		m.ball.place(lawan.global_position + lawan.facing * 0.5)
		m._give(lawan)
		await _tunggu(0.05)
		if m.state != "play" or m.ball.holder == null or m.ball.holder.team != 1 or m.ball.in_hands:
			continue
		m._on_press("oper")
		bantu = await _sampai(func() -> bool: return m.bantu_tekan[0], 0.2)
		if not bantu:
			print("  OPER belum jadi: ", m.state, ", bola tim ", m.ball.holder.team if m.ball.holder != null else -1, ", untukku ", m._umpan_untukku(), ", minta ", m.satu.bisa_minta(), ", babak ", m.half, " sisa ", snappedf(m.clock, 0.1))
		m._on_release("oper", 0.1)
		await _tunggu(0.1)
		if bantu:
			break
	_cek(bantu and not m.bantu_tekan[0] and m.human == aku, "OPER saat bertahan memanggil kawan menekan")
	# bola mati diambil kawan
	m.clock = 80.0
	var macet := 0
	for jenis in ["samping", "sudut", "bebas", "penalti"]:
		var s: float = m.attack_sign(0)
		aku.taruh(Vector3(-10.0 * s, 0, 5.0), Vector3(s, 0, 0))
		m._setpiece(0, jenis, {"samping": Vector3(4.0 * s, 0, 9.8), "sudut": Vector3(19.8 * s, 0, 9.8), "bebas": Vector3(9.0 * s, 0, 3.0), "penalti": Vector3(14.0 * s, 0, 0)}[jenis])
		if m.setpiece_taker == aku:
			m.setpiece_taker = m.role_of(0, 3)
		var jalan := await _sampai(func() -> bool: return m.state in ["play", "goal", "tendangan"], 12.0)
		if not jalan:
			print("  macet di ", jenis, ", keadaan ", m.state, " babak ", m.half)
		macet += int(not jalan or m.human != aku)
	_cek(macet == 0, "bola mati timmu diambil kawan sendiri")
	# masuk di babak kedua
	await _laga({"mulai": 2, "skor": [1, 2], "gol": [[0, 4, 5], [1, 4, 9], [1, 3, 15]]})
	aku = m.satu.aku
	_cek(m.half == 2 and m.score == [1, 2] and m.daftar_gol.size() == 3 and m.daftar_gol[0][1] != "Rangga" and m.rapor.berapa(aku, "gol") == 0, "cadangan masuk di babak kedua dengan skor babak pertama")
	await _sampai(func() -> bool: return m.state == "play", 8.0)
	m.clock = 0.4
	await _sampai(func() -> bool: return m.state == "end", 25.0)
	_cek(_akhir.has("aku") and _akhir["skor"][0] >= 1 and _akhir["aku"]["nilai"] > 3.0, "hasil laga membawa penampilanmu")
	# diusir
	await _laga({}, {"gugur": true})
	aku = m.satu.aku
	await _sampai(func() -> bool: return m.state == "play", 8.0)
	m.kartu._usir(aku)
	_cek(aku.keluar and m.human == aku, "kartu merah: kendali tidak pindah ke kawan")
	await _sampai(func() -> bool: return m.state == "end", 30.0)
	_cek(m.state == "end" and _akhir["aku"]["merah"] == 1 and (_akhir["skor"][0] != _akhir["skor"][1] or _akhir["pen"] != null), "sisa laga dihitung, hasilnya ada pemenang")

func _ready() -> void:
	seed(int(OS.get_environment("BENIH")) if OS.has_environment("BENIH") else 4)
	Data.tim = Skuad.lengkap(Data.tim_awal())
	_data()
	_musim()
	await _main()
	print("LEGENDA: ", "LULUS" if _gagal == 0 else "GAGAL %d" % _gagal)
	get_tree().quit(int(_gagal > 0))
