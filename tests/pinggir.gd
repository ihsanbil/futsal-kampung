extends Node
## Uji karier pelatih dan asisten: laga dari pinggir lapangan sampai selesai, ganti pemain sambil jalan, time-out,
## satu musim penuh, suasana hati, dipecat, tawaran, dan simpanan yang rusak.
const Match = preload("res://scripts/match.gd")
const Melatih = preload("res://scripts/melatih.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Hidup = preload("res://scripts/hidup.gd")
var salah := 0
var hasil := {}

func cek(nama: String, ok: bool, isi = "") -> void:
	if not ok:
		salah += 1
	print("  %s %s %s" % ["ok" if ok else "SALAH", nama, isi])

func langkah(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func laga(jadi: String, detik: float, tingkat := 1):
	Melatih.mulai(jadi, tingkat, 0)
	hasil = {}
	var m = Match.new({"mode": "laga", "lapangan": "gang", "langsung": true, "babak_detik": detik, "tim": [Data.tim_laga(Melatih.timku()), Data.tim_laga(Melatih.lawan_berikut())],
		"pinggir": {"peran": jadi, "percaya": 100.0, "segar": 0.9, "tampil": {}, "wajah": 3, "baju": {"Jersey": Color("1d2632")}}, "hasil_cb": func(r: Dictionary) -> Dictionary:
			hasil = r
			return {"judul": "x", "baris": [""], "koin": 0}})
	add_child(m)
	return m

func _ready() -> void:
	seed(11)
	Settings.quality = 0
	Settings.otomatis = false
	Settings.ulangan = false
	Data.jelajah = {"nama": 30}
	_klub()
	await _pelatih()
	await _asisten()
	_musim()
	_hati()
	_simpanan()
	print("SELESAI salah=%d" % salah)
	get_tree().quit(salah)

func _klub() -> void:
	var nama := {}
	for t in 5:
		for i in 8:
			nama[Melatih.tim(t + 1, i)["nama"]] = true
			nama[Data.NAMA_LAWAN[t][i]] = true
	cek("80 klub, tidak ada nama kembar", nama.size() == 80, nama.size())

func _pelatih() -> void:
	var m = laga("pelatih", 40.0)
	await langkah(100)
	var p = m.pinggir
	cek("tidak ada pemain yang dipegang", m.human == null)
	cek("badan pelatih di luar garis", p.orang.global_position.z < -m.HZ - 1.0)
	var x0: float = p.orang.global_position.x
	m.hud.joy = Vector2(1, 0)
	await langkah(70)
	m.hud.joy = Vector2.ZERO
	cek("pelatih berjalan di pinggir", p.orang.global_position.x > x0 + 0.8, p.orang.global_position.x - x0)
	m.state = "play"
	m.hud.aksi_tekan.emit("terobos")
	cek("teriakan mengubah cara main", p.perintah == "tekan" and m.taktik(0, "tekanan") == 2 and m.taktik(1, "tekanan") == Data.tim_laga(Melatih.lawan_berikut())["taktik"]["tekanan"])
	p.teriak("sabar")
	p.teriak("mundur")
	p.teriak("tembak")
	cek("kebanyakan teriak: didengar makin sebentar", p.dengar < 0.5 and p.sisa < p.LAMA, p.sisa)
	# ganti pemain sambil bola jalan
	var lama: String = m.role_of(0, 2).nama
	var r := 2
	var j: int = m.saran_ganti(0, 2)
	for i in 400:
		if p.bisa_ganti(r, j):
			break
		await langkah(1)
	p.minta_ganti(r, j)
	var masuk: String = m.teams[0]["pemain"][j]["nama"]
	var di := Vector3.ZERO
	for i in 1000:
		if p.ganti.is_empty():
			break
		di = m.role_of(0, r).global_position
		await langkah(1)
	cek("pemain berganti di zona pergantian", m.role_of(0, r).nama == masuk and masuk != lama and absf(di.z + m.HZ) < 1.4, di)
	cek("yang keluar menunggu di pinggir", p.cadangan.nama == lama)
	# time-out
	p.minta_waktu()
	cek("time-out menunggu bola mati", p.minta and m.state != "timeout")
	for i in 60:
		if m.state in ["play", "setpiece", "ambil"]:
			break
		await langkah(10)
	m._setpiece(0, "samping", Vector3(3, 0, m.HZ))
	for i in 200:
		if m.state == "timeout":
			break
		await langkah(1)
	cek("time-out diberikan", m.state == "timeout" and p.jatah[0] == 0)
	await langkah(50)
	p.pilih_pidato("semangat")
	cek("kata pelatih menaikkan kemampuan", p.dorong("tahan") > 0.05)
	for i in 300:
		if m.state != "timeout":
			break
		await langkah(1)
	cek("laga dilanjutkan dari bola mati yang sama", m.state in ["ambil", "setpiece", "play"] and m._jenis_mati == "samping", m.state)
	p.minta_waktu()
	cek("satu time-out tiap babak", not p.minta)
	# pertanyaan
	p._ajukan("uji", "Uji", [["Ya", "cek", func() -> void: m.set_meta("ya", true)], ["Tidak", "silang", Callable()]])
	m.hud.aksi_tekan.emit("oper")
	cek("tombol bawah menjawab pilihan pertama", m.has_meta("ya") and p.tanya.is_empty())
	# maju cepat
	p.alih_cepat()
	var cepat := 0.0
	var lambat := 9.0
	for i in 900:
		if m.state != "play":
			await langkah(1)
			continue
		if not p.genting():
			cepat = maxf(cepat, Engine.time_scale)
		elif m._t > 0.0 and p.laju < 1.02:
			lambat = minf(lambat, Engine.time_scale)
		await langkah(1)
	cek("maju cepat, lalu pelan sendiri saat ada peluang", cepat > m._tempo * 1.8 and lambat < m._tempo * 1.05, [cepat, lambat])
	await _sampai_selesai(m)
	cek("hasil pelatih lengkap", hasil.has("melatih") and not (hasil["melatih"]["main"] as Dictionary).is_empty(), hasil.get("melatih"))
	var total := 0.0
	for k in hasil["melatih"]["main"]:
		total += hasil["melatih"]["main"][k]
	cek("menit bermain berjumlah lima orang", absf(total - 5.0) < 0.35, total)
	cek("tempo dikembalikan", absf(Engine.time_scale - m._tempo) < 0.01, Engine.time_scale)
	m.queue_free()
	await langkah(3)
	Engine.time_scale = 1.0

func _sampai_selesai(m) -> void:
	var macet := 0
	for i in 40000:
		if m._ended:
			break
		if m.state == "half" and m.papan != null:
			m._babak2()
		macet = macet + 1 if m.state != "play" else 0
		if macet > 2600:
			break
		await langkah(1)
	cek("laga selesai", m._ended, m.state)

func _asisten() -> void:
	var m = laga("asisten", 20.0)
	await langkah(120)
	var p = m.pinggir
	cek("pelatih kepala ada di samping asisten", p.kepala != null)
	var mau := 0
	# selalu dua belas usul: jeda gol dan bola mati ditunggu, tidak dihitung sebagai usul yang ditolak
	for k in 12:
		for tunggu in 60:
			if m.state in ["play", "ambil", "setpiece", "kickoff"]:
				break
			await langkah(30)
		p.perintah = ""
		p.teriak(["tekan", "sabar", "tembak"][k % 3])
		await langkah(50)
		mau += int(p.perintah != "")
	cek("usulnya sering diterima kalau dipercaya", mau >= 4, mau)
	await _sampai_selesai(m)
	cek("hasil asisten lengkap", hasil.has("melatih"))
	m.queue_free()
	await langkah(3)
	Engine.time_scale = 1.0

func _hasil(a: int, b: int) -> Dictionary:
	return {"skor": [a, b], "pen": null}

func _musim() -> void:
	Melatih.mulai("pelatih", 1, 2)
	cek("nama 30 boleh memegang klub gang", Melatih.ada())
	var gaji := 0
	var naik := {}
	for i in 7:
		cek("latihan sekali sepekan", Melatih.latih(["lari", "tembak", "rebut", "kiper", "lari", "tembak", "santai"][i]) and not Melatih.latih("lari")) if i in [0, 6] else Melatih.latih(["lari", "tembak", "rebut", "kiper", "lari", "tembak", "santai"][i])
		var m := {}
		for k in 5:
			m[k] = 1.0
		naik = Melatih.catat(_hasil(3, 1), m, 4, 0)
		gaji += int(naik["gaji"])
	cek("tujuh menang: juara dan dibayar", naik.get("juara", false) and int(naik["bonus"]) > 0 and gaji > 200, [naik.get("musim"), gaji, naik.get("bonus")])
	cek("latihan naik dua tingkat", Melatih.tingkat_latih("lari") == 2)
	var o := Melatih.tawaran()
	cek("juara dengan Nama 20 ke atas ditawari naik", o.size() >= 2 and int(o[1][1]) == 2, o)
	Melatih.pilih(1)
	cek("klub baru di tingkat dua", int(Melatih.d()["tingkat"]) == 2 and Melatih.pekan() == 1 and Melatih.d()["piala"].size() == 1)
	# kalah terus: dipecat
	var n0 := Hidup.nama()
	var akhir := {}
	for i in 7:
		if not Melatih.ada() or Melatih.berikut().is_empty():
			break
		akhir = Melatih.catat(_hasil(0, 4), {0: 1.0}, -1, 0)
	cek("kalah beruntun: dipecat dan Nama turun", akhir.get("dipecat", false) and not Melatih.ada() and Hidup.nama() < n0, [n0, Hidup.nama()])

func _hati() -> void:
	Melatih.mulai("pelatih", 1, 2)
	for w in 3:
		var m := {}
		for k in 5:
			m[k] = 1.0
		Melatih.catat(_hasil(2, 2), m, -1, 0)
	var i := Melatih.mau_bicara()
	cek("yang duduk terus mau bicara", i >= 6, [i, Melatih.d()["hati"]])
	var h := Melatih.hati(i)
	Melatih.jawab(i, "janji")
	cek("janji menaikkan hati", Melatih.hati(i) > h + 15.0)
	var m2 := {}
	for k in 5:
		m2[k] = 1.0
	var h2 := Melatih.hati(i)
	var n := Melatih.catat(_hasil(1, 0), m2, -1, 0)
	cek("ingkar janji merusak suasana", int(n["ingkar"]) == i and Melatih.hati(i) < h2 - 20.0)

func _simpanan() -> void:
	Melatih.mulai("asisten", 4, 5)
	Melatih.dril([1, 2, 3], "tembak", 3)
	var asli: Dictionary = Melatih.d().duplicate(true)
	var baca = JSON.parse_string(JSON.stringify(asli))
	Data.jelajah["melatih"] = Melatih.rapikan(baca)
	cek("simpanan pulang utuh", JSON.stringify(Melatih.rapikan(baca)) == JSON.stringify(Melatih.rapikan(JSON.parse_string(JSON.stringify(Melatih.rapikan(baca))))) and Melatih.d()["naik"]["2"]["tembak"] == 3 and Melatih.pekan() == 1)
	cek("tim tetap bisa disusun", Melatih.timku()["pemain"].size() == 10)
	for rusak in [null, 5, {}, {"peran": "raja"}, {"peran": "pelatih", "fase": "liga", "urut": [1, 1, 1], "hati": ["x"], "laga": [1], "tingkat": 99, "klub": -4, "naik": {"0": 4}, "janji": ["a", 2], "total": 7, "latihan": {"lari": 1e99}}]:
		var o := Melatih.rapikan(rusak)
		Data.jelajah["melatih"] = o
		if not o.is_empty():
			cek("simpanan rusak tetap jadi klub yang sah", Melatih.timku()["pemain"].size() == 10 and int(o["tingkat"]) == 5 and Melatih.pekan() == 1 and o["latihan"]["lari"] <= 5)
