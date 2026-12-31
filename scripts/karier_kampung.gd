extends RefCounted
## Karier bebas di dalam Jelajah Kampung: laga liga lewat pelatih, toko kendaraan, mencoba, dan memanggil kendaraan sendiri.
## Aturan dan angkanya di hidup.gd; tokonya digambar etalase.gd.

const Hidup = preload("res://scripts/hidup.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Etalase = preload("res://scripts/etalase.gd")
const Denah = preload("res://scripts/denah.gd")
const Kampung = preload("res://scripts/kampung.gd")
const Ojek = preload("res://scripts/ojek.gd")
const Melatih = preload("res://scripts/melatih.gd")
const Klubku = preload("res://scripts/klubku.gd")
const PELATIH := "Pelatih Surya"
const PAK_RT := "Pak RT Broto"
const PENJUAL := {"Ko Hendra": ["Lihat barang", "toko_olahraga"], "Mas Bejo": ["Lihat kendaraan", "toko_bengkel"], "Mbak Rani": ["Lihat motor", "toko_dealer"]}
const LAMA_COBA := 60.0
const JAUH_COBA := 160.0        # lebih jauh dari ini kendaraannya diminta balik

var g                           # jelajah.gd
var toko := ""                  # etalase yang sedang terbuka
var coba := {}                  # {"b": kendaraan, "id", "cat", "toko", "t": sisa detik}
var ojek = Ojek.new()
var _klub := []                 # klub yang ditawarkan pelatih

func siap(jelajah) -> void:
	g = jelajah
	ojek.siap(jelajah)

# ------------------------------------------------------------------ pelatih
## Ada yang perlu disampaikan pelatih: tanda seru di atas kepalanya.
static func pelatih_menunggu() -> bool:
	return not Legenda.ada() or not Legenda.berikut().is_empty() or Melatih.ada() and Melatih.asisten()

## Pak RT menunggu pelatih tim gangnya, pemain yang kecewa menunggu jawabanmu.
static func rt_menunggu() -> bool:
	return Melatih.ada() and not Melatih.asisten()

func bicara_pelatih() -> void:
	if g.misi != null:
		g._ucap("Selesaikan dulu urusanmu. Liga tidak lari.", [["Siap", "tutup"]])
	elif not Legenda.ada():
		g._ucap("Aku lihat kakimu bagus. Mau main di liga? Digaji tiap laga, dan namamu mulai dikenal.", [["Mau", "liga_klub"]] + _soal_melatih() + [["Nanti dulu", "tutup"]])
	elif Data.legenda["fase"] == "pensiun":
		g._ucap("Dulu aku yang teriak dari pinggir lapangan. Sekarang orang teriak minta fotomu.", _soal_melatih() + [["Dadah", "dadah"]])
	elif Legenda.berikut().is_empty():
		g._ucap("Musim sudah selesai. Ada klub yang menunggu jawabanmu.", [["Lihat tawaran", "liga_tawaran"], ["Nanti dulu", "tutup"]])
	elif Legenda.diskors():
		g._ucap("Kartu merahmu masih dihitung. Laga ini kamu duduk di tribun.", [["Tonton", "liga_tonton"], ["Nanti dulu", "tutup"]])
	else:
		var l := Legenda.berikut()
		var apa := Legenda.nama_fase(l).to_lower()
		var masuk := "Kamu main sejak awal." if Legenda.sejak_awal() else "Kamu masuk di babak kedua."
		g._ucap("%s, lawan %s. %s" % [apa.left(1).to_upper() + apa.substr(1), Legenda.lawan_berikut()["nama"], masuk], [["Berangkat", "liga_main"], ["Kabar karierku", "liga_layar"]] + _soal_melatih() + [["Nanti dulu", "tutup"]])

func _soal_melatih() -> Array:
	if Melatih.ada():
		return [["Tim yang kubantu", "latih_tanya"]] if Melatih.asisten() else []
	return [["Jadi asisten Coach", "latih_tanya"]]

## Mengembalikan true kalau perintahnya memang untuk bagian ini.
func pilih(p: String) -> bool:
	if p.begins_with("toko_"):
		g.selesai_bicara()
		buka_toko(p.substr(5))
		return true
	if p == "ojek_mulai":
		var motor := Hidup.garasi().filter(func(x: Array) -> bool: return not Hidup.roda_dua(x[0]))
		if motor.is_empty():
			g._ucap("Pakai motor siapa? Beli dulu di Mas Bejo atau di Melati Motor.", [["Siap", "tutup"]])
			return true
		g.selesai_bicara()
		if not g.ramai.milik.has(motor[0][0]) or g.flat_dist(g.ramai.milik[motor[0][0]].global_position, g.me.global_position) > 30.0:
			panggil(motor[0][0])
		ojek.mulai()
		return true
	if p.begins_with("klub_"):
		_pilih_klub(p.substr(5))
		return true
	if p.begins_with("latih_"):
		_pilih_latih(p.substr(6))
		return true
	if not p.begins_with("liga_"):
		return false
	match p:
		"liga_klub":
			if _klub.is_empty():
				_klub = range(8)
				_klub.shuffle()
				_klub.resize(3)
			g._ucap("Tiga klub Liga Gang cari pemain muda. Pilih yang kamu suka.",
				_klub.map(func(i: int) -> Array: return [Legenda.tim(1, i)["nama"], "liga_gabung%d" % i]) + [["Nanti dulu", "tutup"]])
		"liga_main":
			_pergi("liga")
		"liga_layar", "liga_tawaran":
			_pergi("liga_layar")
		"liga_tonton":
			var s: Array = Legenda.lewati()["skor"]
			Data.simpan()
			g._ucap("Selesai %d - %d. Lain kali jaga emosi, ya." % [s[0], s[1]], [["Siap", "tutup"]])
		_:
			_gabung(int(p.trim_prefix("liga_gabung")))
	return true

# ------------------------------------------------------------------ jadi pemilik klub
const PEMILIK := "Pak Haji Darmo"

## Pak Haji menyampaikan kabar klub: ada laga, atau musimnya selesai.
static func haji_menunggu() -> bool:
	return Klubku.ada() or Klubku.alasan_tidak_beli() == "" and Hidup.nama() >= 10

func pilihan_klub(nama: String) -> Array:
	if nama == PEMILIK:
		return [["Klubku" if Klubku.ada() else "Soal klub gang", "klub_tanya"]]
	if Klubku.ada() and Klubku.sponsor_dari(nama) != "":
		return [["Spanduk di lapangan", "klub_sponsor"]]
	return []

func _pilih_klub(p: String) -> void:
	var k := Klubku.sponsor_dari(g.ngobrol.nama) if g.ngobrol != null else ""
	match p:
		"tanya":
			_bicara_klub()
		"beli":
			var kurang := Klubku.alasan_tidak_beli()
			if not Klubku.beli():
				g._ucap("%s. Kumpulkan dulu, klubnya tidak ke mana-mana." % kurang, [["Siap", "tutup"]])
				return
			Data.simpan()
			Suara.main("naik", 1.0)
			g.ngobrol.aksi("angguk", 1.2)
			g._ucap("Sah! Tunggakannya Bapak bereskan. Mulai hari ini lapangan itu rumah %s." % Data.tim["nama"], [["Kantor klub", "klub_kantor"], ["Terima kasih, Pak Haji", "tutup"]])
		"main":
			_pergi("klubku_main")
		"pinggir":
			_pergi("klubku_pinggir")
		"kantor":
			_pergi("klubku_layar")
		"sponsor":
			_bicara_sponsor(k)
		"pasang":
			if Klubku.ajak_sponsor(k):
				Data.simpan()
				Suara.main("koin", 0.9)
				g.ngobrol.aksi("angguk", 1.2)
				g._ucap("Setuju! Spanduknya Ibu jahit malam ini." if g.ngobrol.nama in ["Bu Ratna", "Mak Yati"] else "Setuju! Spanduknya dipasang sore ini.", [["Terima kasih", "tutup"]])
			else:
				g.selesai_bicara()

func _bicara_klub() -> void:
	if not Klubku.ada():
		g._ucap("Klub gang ini Bapak urus dari dulu. Sekarang iurannya menunggak, lapangannya retak. Kalau ada yang mau meneruskan, %s koin saja." % preload("res://scripts/ui.gd").ribuan(Klubku.HARGA_KLUB),
			[["Beli klubnya", "klub_beli"], ["Nanti dulu", "tutup"]])
	elif Klubku.d()["fase"] == "akhir":
		g._ucap("Musim selesai di peringkat %d. Bapak bangga lihat lapangan ini hidup lagi." % int(Klubku.d()["akhir"]), [["Kantor klub", "klub_kantor"], ["Nanti dulu", "tutup"]])
	else:
		g._ucap("Pekan %d %s lawan %s.%s" % [Klubku.pekan(), "di kandang" if Klubku.kandang() else "tandang", Klubku.lawan_berikut()["nama"], " %d orang sudah tanya karcis." % Klubku.penonton() if Klubku.kandang() else ""],
			[["Main sendiri", "klub_main"], ["Dari pinggir lapangan", "klub_pinggir"], ["Kantor klub", "klub_kantor"], ["Nanti dulu", "tutup"]])

func _bicara_sponsor(k: String) -> void:
	if k == "":
		g.selesai_bicara()
		return
	var s: Dictionary = Klubku.SPONSOR[k]
	if Klubku.bersponsor(k):
		var z: Dictionary = Klubku.d()["sponsor"][k]
		var kurang := int(s["menang"]) - int(z["menang"])
		g._ucap("Spanduknya sudah kulihat, bagus! %s" % ("Menang %d kali lagi, bonusnya cair." % kurang if kurang > 0 else "Bonusnya sudah pasti kamu dapat."), [["Siap", "tutup"]])
		return
	var tidak := Klubku.alasan_tidak_sponsor(k)
	if tidak.begins_with("Nama"):
		g._ucap("Aku belum banyak dengar soal klubmu. Kalau Namamu sudah %d, kita bicara lagi." % int(s["syarat"]), [["Siap", "tutup"]])
	elif tidak != "":
		g._ucap("Mau pasang di mana? Pagarnya sudah penuh spanduk. Tribunnya diperbesar dulu.", [["Siap", "tutup"]])
	else:
		g._ucap("%d koin tiap laga untuk satu spanduk. Kalau menang %d dari %d laga, kutambah %d." % [int(s["bayar"]), int(s["menang"]), Klubku.KONTRAK, int(s["bonus"])], [["Pasang spanduknya", "klub_pasang"], ["Nanti dulu", "tutup"]])

## Baru pulang dari laga klub sendiri: Pak Haji yang menyambut.
func sambut_klub(p, o: Dictionary) -> void:
	p._sapa_t = 30.0
	var menang: bool = o["skor"][0] > o["skor"][1]
	var kata: String
	if int(o.get("musim", 0)) == 1:
		kata = "JUARA! Dulu lapangan ini mau dijadikan parkiran, lho."
	elif o.has("musim"):
		kata = "Musim selesai di peringkat %d. Kita bangun lagi pelan-pelan." % int(o["musim"])
	elif o.get("nunggak", false):
		kata = "Upah anak-anak belum lunas. Cari sponsor dulu, ya."
	elif not (o["pergi"] as Array).is_empty():
		kata = "%s menurunkan spanduknya. Kita kurang menang." % Klubku.SPONSOR[o["pergi"][0]]["orang"]
	elif menang:
		kata = "Menang di rumah sendiri, rasanya lain!" if o["kandang"] else "Menang di kandang orang. Mantap!"
	else:
		kata = "Kalah menang biasa. Yang penting lapangannya ramai."
	p.kata(kata, 4.2)
	p.aksi("sorak" if menang else "obrol_b", 1.6)
	var naik := int(o.get("nama", 0))
	g.hud.pesan("Kas %+d koin" % int(o["bersih"]), "%s%s" % ["%d penonton, " % int(o["penonton"]) if o["kandang"] else "", "Nama %+d" % naik if naik != 0 else "Nama tetap"])

# ------------------------------------------------------------------ jadi pelatih atau asisten
func _pilih_latih(p: String) -> void:
	var surya: bool = g.ngobrol != null and g.ngobrol.nama == PELATIH
	match p:
		"tanya":
			_bicara_melatih(surya)
		"asisten":
			Melatih.mulai("asisten", clampi(int(Data.legenda.get("tingkat", 1)) if Legenda.ada() else 1, 1, 5), Melatih.SURYA)
			Data.simpan()
			Suara.main("naik", 0.9)
			g._ucap("Mulai pekan ini kamu berdiri di sampingku. Kalau usulmu bagus, aku dengar.", [["Berangkat", "latih_main"], ["Ruang pelatih", "latih_ruang"], ["Nanti dulu", "tutup"]])
		"main":
			_pergi("melatih")
		"ruang":
			_pergi("melatih_layar")
		"stop":
			g._ucap("Yakin? Musimnya belum selesai.", [["Yakin, berhenti", "latih_yakin"], ["Tidak jadi", "tutup"]])
		"yakin":
			Melatih.berhenti()
			Data.simpan()
			g._ucap("Ya sudah. Kalau berubah pikiran, datang lagi.", [["Terima kasih", "tutup"]])
		"janji", "bukti", "tim":
			var i := Melatih.mau_bicara()
			if i < 0:
				g.selesai_bicara()
				return
			g._ucap(Melatih.jawab(i, p), [["Oke", "tutup"]])
			Data.simpan()
			g.ngobrol.aksi("angguk" if Melatih.hati(i) >= 45.0 else "geleng", 1.2)
			g.ngobrol.obrolan = ["Sampai ketemu di latihan, Coach."]
			g.ngobrol.remove_meta("kecewa")
		_:
			var n := int(p.trim_prefix("gabung"))
			Melatih.mulai("pelatih", n / 10, n % 10)
			Data.simpan()
			Suara.main("naik", 0.9)
			g._ucap("Nah, begitu dong! Anak-anak %s sudah tidak sabar." % Melatih.tim(n / 10, n % 10)["nama"], [["Berangkat", "latih_main"], ["Ruang pelatih", "latih_ruang"], ["Nanti dulu", "tutup"]])

func _bicara_melatih(surya: bool) -> void:
	if not Melatih.ada():
		if surya:
			g._ucap("Aku butuh satu orang lagi di pinggir lapangan. Gajinya kecil, ilmunya banyak.", [["Mau", "latih_asisten"], ["Nanti dulu", "tutup"]])
			return
		var t := 1
		while t < 5 and Hidup.nama() >= Melatih.SYARAT[t]:
			t += 1
		var k := range(8)
		k.shuffle()
		g._ucap("Karang taruna butuh pelatih. Bola ada, lapangan ada, yang teriak belum ada." if t == 1 else "Namamu sudah sampai %s. Ada yang titip pesan ke Bapak." % Legenda.nama_liga(t),
			k.slice(0, 3).map(func(i: int) -> Array: return [Melatih.tim(t, i)["nama"], "latih_gabung%d%d" % [t, i]]) + [["Nanti dulu", "tutup"]])
	elif Melatih.asisten() != surya:
		g._ucap("Kamu masih membantu Pelatih Surya. Bereskan dulu dengan beliau.", [["Siap", "tutup"]])
	elif Melatih.d()["fase"] == "akhir":
		g._ucap("Musim selesai di peringkat %d. Sekarang kamu yang memilih." % int(Melatih.d()["akhir"]), [["Lihat tawaran", "latih_ruang"], ["Nanti dulu", "tutup"]])
	else:
		g._ucap("Pekan %d, lawan %s." % [Melatih.pekan(), Melatih.lawan_berikut()["nama"]], [["Berangkat", "latih_main"], ["Ruang pelatih", "latih_ruang"], ["Berhenti", "latih_stop"], ["Nanti dulu", "tutup"]])

## Pemain klubmu yang kecewa menunggu di dekat balai (pelatih) atau di dekat Pelatih Surya (asisten).
static func pemain_kecewa() -> Dictionary:
	if not Melatih.ada() or Melatih.d()["fase"] != "liga":
		return {}
	var i := Melatih.mau_bicara()
	if i < 0:
		return {}
	var t := Melatih.timku()
	for p in t["pemain"]:
		if int(p["i"]) == i:
			var b: Dictionary = {"baju": t["jersey"] if t["jersey"] is Color else Color(String(t["jersey"])), "celana": Color("20242c"), "pendek": true, "badan": 0, "muka": int(p["wajah"]) % 20}
			var balai: bool = not Melatih.asisten()
			return {"nama": String(p["nama"]), "jenis": "tetangga", "kecewa": i, "di": Vector3(50.6, 0, 9.7) if balai else Vector3(-50.6, 0, 8.9), "arah": Vector3(0.25, 0, -1), "benih": int(p["wajah"]) + 60, "baju": b,
				"sapaan": ["Coach! Sebentar, Coach."], "obrolan": ["Sampai ketemu di latihan, Coach."]}
	return {}

func bicara_kecewa(p) -> void:
	var i := int(p.get_meta("kecewa"))
	g._ucap(Melatih.keluhan(i), [["Pekan ini kamu main", "latih_janji"], ["Tunjukkan di latihan", "latih_bukti"], ["Ini demi tim", "latih_tim"]])

## Baru pulang dari pinggir lapangan.
func sambut_melatih(p, d: Dictionary) -> void:
	p._sapa_t = 30.0
	var kata: String
	if d.get("dipecat", false):
		kata = "Pengurus sudah rapat. Maaf, mereka cari orang lain."
	elif d.get("juara", false):
		kata = "JUARA! Coach paling berisik sekampung!"
	elif d.has("musim"):
		kata = "Musim selesai di peringkat %d. Duduk dulu, kita bicarakan." % int(d["musim"])
	elif d.get("menang", false):
		kata = "Dari jauh juga kedengaran teriakanmu. Menang!"
	else:
		kata = "Tidak apa-apa. Pekan depan kita teriak lebih keras."
	p.kata(kata, 4.2)
	p.aksi("sorak" if d.get("menang", false) else "obrol_b", 1.6)
	var naik := int(d.get("nama", 0))
	g.hud.pesan("Gaji %s koin" % preload("res://scripts/ui.gd").ribuan(int(d.get("gaji", 0)) + int(d.get("bonus", 0))), "%s, Nama %s" % [Hidup.sebutan(), ("naik %d" % naik) if naik > 0 else (("turun %d" % -naik) if naik < 0 else "tetap")])

func _gabung(klub: int) -> void:
	var p: Dictionary = (g.tim["pemain"][g.nomor] as Dictionary).duplicate(true)
	var t: Dictionary = p.get("tampil", {}) if p.get("tampil") is Dictionary else {}
	Hidup.nama()      # dihitung dari perjalanan di kampung sebelum kariernya dimulai
	Legenda.baru({"nama": g.namaku(), "nomor": clampi(int(p.get("nomor", 10)), 1, 99), "posisi": clampi(g.nomor, 1, 4), "tampil": t}, klub)
	Data.simpan()
	Suara.main("naik", 0.9)
	g._ucap("Selamat datang di %s! Pekan pertama sudah menunggu." % Legenda.tim(1, klub)["nama"], [["Berangkat", "liga_main"], ["Nanti dulu", "tutup"]])

func _pergi(ke: String) -> void:
	g.selesai_bicara()
	g.state = "pergi"
	g.hud.gelap(func() -> void: g.keluar.emit(ke))

## Baru pulang dari laga liga: pelatihnya langsung menanggapi.
func sambut(p, d: Dictionary) -> void:
	p._sapa_t = 30.0
	var nilai := float(d.get("nilai", 6.0))
	var kata: String
	if d.get("juara", false):
		kata = "JUARA! Malam ini kamu yang ditraktir."
	elif d.get("menang", false):
		kata = "Main begitu terus, sebentar lagi klub besar datang." if nilai >= 7.5 else "Menang. Tapi kamu masih bisa lebih baik."
	elif nilai >= 7.0:
		kata = "Kalah, tapi kamu yang terbaik di lapangan."
	else:
		kata = "Lupakan yang tadi. Pekan depan kita balas."
	p.kata(kata, 4.2)
	p.aksi("sorak" if d.get("menang", false) else "obrol_b", 1.6)
	var naik := int(d.get("nama", 0))
	g.hud.pesan("Gaji %s koin" % preload("res://scripts/ui.gd").ribuan(int(d.get("gaji", 0))), "%s, Nama %s" % [Hidup.sebutan(), ("naik %d" % naik) if naik > 0 else (("turun %d" % -naik) if naik < 0 else "tetap")])

# ------------------------------------------------------------------ toko
func buka_toko(k: String) -> void:
	toko = k
	g.turun()
	g.get_tree().paused = k != "olahraga"      # di toko olahraga dunianya tetap jalan supaya pemainnya bernapas
	g.hud.papan_toko(k)

func tutup_toko() -> void:
	if toko == "":
		return
	var tadi := toko
	toko = ""
	g.hud._tutup_papan(true)
	if tadi == "olahraga":
		g.ganti_baju()
		g.arahkan_kamera(g.me.facing)
	g.get_tree().paused = false
	g._kamera(100.0)

## Kendaraan yang baru dibeli atau dipilih menunggu di depan toko, dan langsung dinaiki.
func terima(id: String, di: Vector3, luar: Vector3) -> void:
	tutup_toko()
	var b = g.ramai.bawa(id, di + luar * 0.4, atan2(-luar.z, luar.x))
	g.me.taruh(di + luar * 0.4 + luar.cross(Vector3.UP) * 0.8, luar)
	g.me.reset_physics_interpolation()
	g.naiki(b)
	g.arahkan_kamera(luar)
	g.sesudah_pindah()
	g._kamera(100.0)
	g.hud.pesan(Hidup.KENDARAAN[id]["nama"], "Milikmu. Panggil lewat tas kapan saja")

func mulai_coba(id: String, cat: int, k: String) -> void:
	tutup_toko()
	var t := Etalase.tempat(k)
	var luar: Vector3 = t[1]
	var b = Hidup.buat(id, cat)
	g.ramai.akar.add_child(b)
	b.transform = Transform3D(Basis(Vector3.UP, atan2(-luar.z, luar.x)), t[0] + luar * 0.4)
	b.reset_physics_interpolation()
	g.me.taruh(b.position + luar.cross(Vector3.UP) * 0.8, luar)
	g.me.reset_physics_interpolation()
	coba = {"b": b, "id": id, "cat": cat, "toko": k, "t": LAMA_COBA, "dari": t[0]}
	g.naiki(b)
	g.arahkan_kamera(luar)
	g.sesudah_pindah()
	g._kamera(100.0)

func langkah(dt: float) -> void:
	ojek.langkah(dt)
	if coba.is_empty() or coba.get("selesai", false):
		return
	coba["t"] = float(coba["t"]) - dt
	if float(coba["t"]) <= 0.0 or g.me.naik != coba["b"] or g.me.global_position.distance_to(coba["dari"]) > JAUH_COBA:
		akhiri_coba()

## Waktunya habis atau turun: kembali ke etalase, kendaraan yang sama masih dipajang.
func akhiri_coba() -> void:
	coba["selesai"] = true
	g.hud.gelap(func() -> void:
		var c := coba
		coba = {}
		if g.me.naik != null:
			g.turun()
		c["b"].queue_free()
		var d: Array = Denah.tempat(c["toko"])
		var luar: Vector3 = Etalase.tempat(c["toko"])[1]
		g.pindah(d[3] + Vector2(luar.x, luar.z) * 0.6, -Vector2(luar.x, luar.z))
		buka_toko(c["toko"])
		g.hud._papan.pajang(c["id"], c["cat"])
		g.hud.terang())

func teks_coba() -> String:
	return "%s, %d detik lagi" % [Hidup.KENDARAAN[coba["id"]]["nama"], ceili(maxf(0.0, float(coba["t"])))]

# ------------------------------------------------------------------ memanggil
## Kendaraan sendiri datang ke dekat pemain, di luar pandangan kamera, di tanah yang lega.
func panggil(id: String) -> void:
	if Hidup.punya(id) < 0:
		return
	if g.misi != null and not g.misi.misi.has("daerah") and not Hidup.roda_dua(id):
		g.hud.sentil("Selagi bermisi, motornya ditinggal")
		return
	if g.ramai.milik.has(id) and g.flat_dist(g.ramai.milik[id].global_position, g.me.global_position) < 6.0:
		g.hud.sentil("Sudah di dekatmu")
		return
	Hidup.pilih(id)
	Data.simpan()
	var t := _tempat_lega()
	var b = g.ramai.bawa(id, t[0], atan2(-t[1].z, t[1].x))
	Suara.main("bel" if Hidup.roda_dua(id) else "klakson", 0.8, 1.0 if Hidup.roda_dua(id) else 1.3, b.global_position)
	g.hud.sentil("%s ada di belakangmu" % Hidup.KENDARAAN[id]["nama"])

func _tempat_lega() -> Array:
	var p: Vector3 = g.me.global_position
	var ruang: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for jauh in [5.4, 4.4, 3.2]:
		for belok in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.5, -1.5]:
			var a: float = g._putar + belok
			var d := Vector3(sin(a), 0, cos(a))
			var bisa := true
			for sisi in [-0.45, 0.45]:
				var s := d.cross(Vector3.UP) * float(sisi)
				var q := PhysicsRayQueryParameters3D.create(p + s + Vector3(0, 0.6, 0), p + s + d * (jauh + 1.1) + Vector3(0, 0.6, 0), Kampung.LAPIS)
				if not ruang.intersect_ray(q).is_empty():
					bisa = false
			var ke := p + d * float(jauh)
			var dua := Vector2(ke.x, ke.z)
			if bisa and not Denah.kali().grow(0.6).has_point(dua) and (g.lalin == null or not g.lalin._basah(dua, 0.8)):
				return [ke, -d]
	return [p + g.me.facing.cross(Vector3.UP) * 0.9, g.me.facing]
