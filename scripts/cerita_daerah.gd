extends RefCounted
## Isi tiap kecamatan di Jelajah Kampung: lapangan desa, kaptennya, dan urutan misinya. Semuanya disusun dari petanya sendiri
## (nama desa, sekolah, jalan), jadi tiap kecamatan berbeda tetapi selalu sama kalau dibuka lagi. Yang menjalankan tantangan.gd.
##
## Alurnya selalu sama supaya jelas: lapor, laga desa pertama, lalu misi dan laga berselang-seling, undangan, final.
## Bentuk satu misi persis seperti di cerita.gd.

const Daerah = preload("res://scripts/daerah.gd")
const AKU := "Aku"
const BU := "Bu Wati"
const LURAH := "Pak Lurah Hadi"
const GURU := "Pak Guru Hendra"
const LILIS := "Lilis"
const KAKEK := "Kakek Min"

const KAPTEN := ["Bang Iwan", "Dimas", "Kang Yayan", "Reza", "Bagas", "Aldi", "Mas Tono", "Fajar", "Rizal", "Yoga", "Hilman", "Bayu", "Wawan", "Eko", "Damar", "Ilham"]
const TIM := ["Putra %s", "Pemuda %s", "%s Muda", "Karang Taruna %s", "Remaja %s", "Sinar %s"]
const WARNA := ["1f7a4d", "d98a1c", "2f62a8", "8c1f28", "5b3b8c", "17807f", "e0b81f", "c2487a", "3a3f4a", "b5521f", "3fa7d6", "2f5d34"]
const GAYA := ["oper", "rapat", "keras", "jauh"]
## Syarat tiap laga desa, dari yang ringan; yang terakhir untuk final.
const SYARAT := [[[["menang", 1]], [0, 0], 120], [[["menang", 1], ["oper", 10]], [0, 0], 130], [[["menang", 1]], [0, 1], 130], [[["menang", 1], ["rebut", 7]], [0, 0], 140], [[["menang", 1], ["nirbobol", 1]], [0, 0], 120]]
const FINAL := [[["selisih", 2]], [0, 0], 180]

# ------------------------------------------------------------------ mencari tempat
## Tempat berdiri di tepi jalan yang paling dekat ke titik itu, tidak menempel rumah: [Vector2, arah ke jalan].
static func tepi(d, p: Vector2, t) -> Array:
	var j: Dictionary = d.jalan_dekat(p, 420.0)
	if j.is_empty():
		return [p, Vector2.DOWN]
	var g: PackedVector2Array = d.jalan[j["i"]]["titik"]
	var lebar: float = d.jalan[j["i"]]["lebar"]
	var baik := []
	var dekat := 1e9
	for i in g.size() - 1:
		var L := g[i].distance_to(g[i + 1])
		var u := (g[i + 1] - g[i]) / maxf(L, 0.01)
		for k in int(L / 4.0) + 1:
			for s: float in [1.0, -1.0]:
				var n := Vector2(-u.y, u.x) * s
				var q := g[i] + u * minf(k * 4.0, L) + n * (lebar * 0.5 + 1.1)
				var jauh := q.distance_to(p)
				if jauh < dekat and t.bebas(q, 0.0, 1.4, 1.4, 0.3, 0.2):
					dekat = jauh
					baik = [q, -n]
	return baik if not baik.is_empty() else [j["titik"], Vector2(-j["arah"].y, j["arah"].x)]

## Tempat umum jenis itu yang paling dekat ke `p`: [nama, titik] atau [].
static func tempat(d, jenis: Array, p: Vector2, jauh := 1700.0) -> Array:
	var o := []
	for t in d.tempat:
		if t[0] in jenis and p.distance_to(t[2]) < jauh:
			jauh = p.distance_to(t[2])
			o = [t[1], t[2]]
	return o

static func tiga(p: Vector2) -> Vector3:
	return Vector3(p.x, 0, p.y)

## Garis jalan disederhanakan jadi titik yang bisa diikuti: di tiap belokan, dan paling jauh 28 meter sekali.
static func titik_ikut(g: PackedVector2Array) -> Array:
	var o := [g[0]]
	for i in range(1, g.size()):
		while g[i].distance_to(o[-1]) > 30.0:
			o.append(o[-1] + (g[i] - o[-1]).normalized() * 26.0)
		var belok := i == g.size() - 1 or absf((g[i] - o[-1]).angle_to(g[i + 1] - g[i])) > 0.2
		if g[i].distance_to(o[-1]) > 7.0 and (belok or g[i].distance_to(o[-1]) > 24.0):
			o.append(g[i])
	return o

## Putaran di jalan desa lewat dua titik yang agak jauh, kembali ke awal; kosong kalau jalannya tidak menyambung.
static func putaran(d, p: Vector2, r: RandomNumberGenerator, jari: float) -> Array:
	var baik := []
	for i in 6:
		var a := r.randf() * TAU
		var g := PackedVector2Array()
		var tiga_ := [p, p + Vector2.from_angle(a) * jari, p + Vector2.from_angle(a + 1.25) * jari]
		var ada := true
		for k in 3:
			var x: Dictionary = d.jalan_dekat(tiga_[k], 150.0)
			ada = ada and not x.is_empty()
			if ada:
				tiga_[k] = x["titik"]
		if not ada:
			continue
		for k in 3:
			g.append_array(d.rute(tiga_[k], tiga_[(k + 1) % 3]))
		var L: float = Daerah.panjang(g)
		if L > jari * 2.0 and L < jari * 7.0 and (baik.is_empty() or L < baik[0]):
			baik = [L, titik_ikut(g)]
	return baik[1] if not baik.is_empty() and baik[1].size() > 4 else []

## n titik di tepi jalan sekitar p, berjarak supaya harus dicari.
static func sebar(d, p: Vector2, n: int, r: RandomNumberGenerator, jari: float, t) -> Array:
	var o := []
	for i in 60:
		if o.size() >= n:
			break
		var x: Dictionary = d.jalan_dekat(p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.25, 1.0) * jari, 60.0)
		if x.is_empty():
			continue
		var s := Vector2(-x["arah"].y, x["arah"].x) * (1.0 if r.randf() < 0.5 else -1.0)
		var q: Vector2 = x["titik"] + s * maxf(0.4, float(d.jalan[x["i"]]["lebar"]) * 0.5 - 0.5)
		if q.distance_to(p) > 7.0 and o.all(func(y: Vector2) -> bool: return y.distance_to(q) > 14.0) and d.di_dalam(q, 5.0) and not Daerah.GANG.grow(4.0).has_point(q):
			o.append(q)
	return o

# ------------------------------------------------------------------ menyusun
## {"tim": [satu tiap lapangan], "warga": [orang], "alur": [["misi"|"laga", isi]]}. Peta bawaan hanya punya tim: ceritanya sudah di cerita.gd.
static func susun(d, t, dengan_misi: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(d.kode + "tantangan")
	var o := {"tim": [], "warga": [], "alur": []}
	var nama := KAPTEN.duplicate()
	var warna := WARNA.duplicate()
	var L: Array = t.lapang.slice(0, 6)
	for i in L.size():
		var akhir := i == L.size() - 1 and i > 0
		var s: Array = FINAL if akhir else SYARAT[mini(i, SYARAT.size() - 1)]
		var desa: String = L[i][2]
		o["tim"].append({"nama": "Juara %s" % d.nama if akhir else TIM[r.randi() % TIM.size()] % desa, "desa": desa, "kapten": nama.pop_at(r.randi() % nama.size()),
			"jersey": warna.pop_at(r.randi() % warna.size()), "gaya": GAYA[r.randi() % GAYA.size()], "tangga": float(i) / maxi(1, L.size() - 1),
			"syarat": s[0], "skor": s[1], "detik": s[2], "akhir": akhir, "benih": 60 + r.randi() % 900,
			"di": L[i][0] + Vector2(-9.5, 8.2).rotated(-float(L[i][1])), "arah": Vector2(0, 1).rotated(-float(L[i][1])), "tengah": L[i][0]})
	for i in o["tim"].size() if not dengan_misi else 0:
		o["alur"].append(["laga", i])
	if not dengan_misi or L.size() < 2:
		return o
	_warga(d, t, o, L)
	var pilih := _pilihan(d, t, o, L, r)
	var m := [_lapor(d, o), _undangan(d, o)]
	o["alur"] = [["misi", m[0]], ["laga", 0]]
	for i in range(1, L.size() - 1):
		if not pilih.is_empty():
			o["alur"].append(["misi", pilih.pop_front()])
		o["alur"].append(["laga", i])
	o["alur"].append_array([["misi", m[1]], ["laga", L.size() - 1]])
	return o

static func _warga(d, t, o: Dictionary, L: Array) -> void:
	var g := Vector2(Daerah.GANG.end.x + 22.0, 46.0)
	var balai := tempat(d, ["balai"], Vector2.ZERO)
	var sekolah := tempat(d, ["sekolah"], Vector2.ZERO)
	var desa := func(i: int) -> Vector2: return L[mini(i, L.size() - 1)][0] + Vector2(34, 20).rotated(float(i) * 2.1)
	for x in [[BU, g], [LURAH, balai[1] if not balai.is_empty() else desa.call(0)], [GURU, sekolah[1] if not sekolah.is_empty() else desa.call(1)], [LILIS, desa.call(2)], [KAKEK, desa.call(1)]]:
		var q := tepi(d, x[1], t)
		o["warga"].append({"nama": x[0], "di": q[0], "arah": q[1]})

static func _di(o: Dictionary, n: String) -> Vector2:
	for w in o["warga"]:
		if w["nama"] == n:
			return w["di"]
	return Vector2.ZERO

static func _lapor(d, o: Dictionary) -> Dictionary:
	var a: Dictionary = o["tim"][0]
	return {"judul": "Tamu dari Gang 27", "dari": BU, "langkah": [
		{"j": "temui", "o": BU, "k": [[BU, "Mukamu baru. Dari mana, Nak?"], [AKU, "Dari Gang 27, Bu. Mau cari lawan main."], [BU, "Wah, pas. Tiap desa di %s punya tim. Yang bisa mengalahkan semuanya boleh rebut piala kecamatan." % d.nama],
			[BU, "Tapi lapor dulu ke Pak Lurah. Di sini adatnya begitu."]]},
		{"j": "temui", "o": LURAH, "k": [[LURAH, "Jadi kamu yang mau menantang desa-desa di sini?"], ["?", [["Siap, Pak", "a"], ["Kalau boleh", "b"]], {"a": [[LURAH, "Bagus, langsung semangat."]], "b": [[LURAH, "Boleh, asal jaga sikap."]]}],
			[LURAH, "Mulai dari %s. Kaptennya %s, biasanya nongkrong di lapangan desanya." % [a["nama"], a["kapten"]]], [LURAH, "Menang di sana, warga mulai percaya sama kamu."]]},
	]}

static func _undangan(d, o: Dictionary) -> Dictionary:
	var n: int = o["tim"].size()
	var akhir: Dictionary = o["tim"][n - 1]
	var u := []
	var k := {}
	var kata := ["Final? Aku datang paling depan.", "Kalau kamu kalah, malu satu desa.", "Aku bawa rombongan. Siapkan suara."]
	for i in range(maxi(0, n - 4), n - 1):
		var q: String = o["tim"][i]["kapten"]
		u.append(q)
		k[q] = [[AKU, "Ini undangan finalnya."], [q, kata[u.size() - 1]]]
	return {"judul": "Undangan Final", "dari": LURAH, "langkah": [
		{"j": "temui", "o": LURAH, "k": [[LURAH, "Tidak kusangka kamu sampai sejauh ini."], [LURAH, "Tinggal satu tim. %s sudah tiga musim tidak kalah di %s." % [akhir["kapten"], d.nama]], [LURAH, "Antar undangan ini ke para kapten. Final harus ramai."]]},
		{"j": "tanya", "o": u, "t": "Antar undangan ke para kapten", "bawa": "kertas", "k": k},
		{"j": "temui", "o": akhir["kapten"], "bawa": "kertas", "k": [[akhir["kapten"], "Jadi kamu yang dari tadi disebut orang."], [AKU, "Final. Berani?"], [akhir["kapten"], "Aku sudah menunggu dari tadi. Ayo selesaikan."]]},
	]}

## Misi yang bisa dimainkan di peta ini, urutannya diacak dari kode kecamatannya, pemberinya bergantian.
static func _pilihan(d, t, o: Dictionary, L: Array, r: RandomNumberGenerator) -> Array:
	var isi := [_bola_sekolah(d, t, o, r), _balap(d, o, r), _juggling(o), _kaleng(o, L), _preman(o, L), _spanduk(d, t, o, r), _titipan(d, t, o, r), _jambret(d, o, r), _antar_kakek(d, o)]
	isi = isi.filter(func(m: Dictionary) -> bool: return not m.is_empty())
	for i in range(isi.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var x = isi[i]
		isi[i] = isi[j]
		isi[j] = x
	var urut := []
	while not isi.is_empty():
		var pilih := 0
		for i in isi.size():
			if urut.is_empty() or isi[i]["dari"] != urut[-1]["dari"]:
				pilih = i
				break
		urut.append(isi.pop_at(pilih))
	return urut

static func _bola_sekolah(d, t, o: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var di := sebar(d, _di(o, GURU), 4, r, 90.0, t)
	if di.size() < 4:
		return {}
	return {"judul": "Bola Sekolah", "dari": GURU, "langkah": [
		{"j": "temui", "o": GURU, "k": [[GURU, "Anak-anak ini menendang sekencang-kencangnya, bolanya lewat pagar semua."], [GURU, "Empat bola. Kalau hilang, jam olahraga jadi jam mencatat."], [AKU, "Jangan, Pak. Saya cari."]]},
		{"j": "ambil", "t": "Cari bola sekolah", "benda": "bola", "di": di.map(tiga), "kata": ["Satu.", "Dua. Hampir masuk selokan.", "Tiga. Yang ini kempes sedikit.", "Lengkap!"]},
		{"j": "temui", "o": GURU, "t": "Antar bolanya ke Pak Guru", "bawa": "bola", "k": [[GURU, "Lengkap. Kamu menyelamatkan hari Jumat mereka."], [GURU, "Nanti kamu main di sini, satu sekolah yang teriak."]]},
	]}

static func _balap(d, o: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var g := putaran(d, _di(o, LILIS), r, 150.0)
	if g.is_empty():
		return {}
	return {"judul": "Putaran Lilis", "dari": LILIS, "langkah": [
		{"j": "temui", "o": LILIS, "k": [[LILIS, "Kamu yang mau rebut piala? Kakimu kelihatan pelan."], [AKU, "Mau dicoba?"], [LILIS, "Satu putaran, sepeda lawan sepeda. Aku hafal semua lubangnya."]]},
		{"j": "balap", "o": LILIS, "titik": g, "kuat": 0.35},
		{"j": "adegan", "o": LILIS, "k": [[LILIS, "Oke, oke. Aku cabut kata-kataku."], [LILIS, "Lawanmu berikutnya larinya kencang, tapi cepat capek. Bikin dia bolak-balik."]]},
	]}

static func _juggling(o: Dictionary) -> Dictionary:
	return {"judul": "Kaki Kakek Min", "dari": KAKEK, "langkah": [
		{"j": "temui", "o": KAKEK, "k": [[KAKEK, "Dulu kakek main pakai bola plastik diisi kain. Lima puluh kali tidak jatuh."], [AKU, "Lima puluh?"], [KAKEK, "Kamu dua puluh saja. Kakek yang hitung."]]},
		{"j": "juggling", "n": 20, "pas": 0.17, "o": KAKEK},
		{"j": "adegan", "o": KAKEK, "k": [[KAKEK, "Nah, begitu. Bolanya nurut sama kamu."], [KAKEK, "Orang yang bolanya nurut tidak perlu lari banyak-banyak."]]},
	]}

static func _kaleng(o: Dictionary, L: Array) -> Dictionary:
	var q: Array = L[mini(1, L.size() - 1)]
	var pt := func(x: float, z: float) -> Vector2: return q[0] + Vector2(x, z).rotated(-float(q[1]))
	var di := []
	for i in 4:
		var p: Vector2 = pt.call(-4.5 + 3.0 * i, -6.2)
		di.append(Vector3(p.x, [0.7, 1.2, 0.9, 1.5][i], p.y))
	return {"judul": "Kaleng Berdering", "dari": KAKEK, "langkah": [
		{"j": "temui", "o": KAKEK, "k": [[KAKEK, "Mata kakek sudah rabun, tapi kuping masih tajam."], [KAKEK, "Kaleng-kaleng itu kakek pasang di lapangan %s. Kalau bunyi empat kali, berarti tendanganmu benar." % q[2]]]},
		{"j": "ke", "t": "Pergi ke Lapangan %s" % q[2], "ke": pt.call(0.0, 5.0), "r": 3.0},
		{"j": "sasaran", "t": "Kenai keempat kaleng", "benda": "kaleng", "di": di, "dari": tiga(pt.call(0.0, 6.0))},
		{"j": "temui", "o": KAKEK, "k": [[KAKEK, "Empat kali. Kakek dengar dari sini."], [KAKEK, "Tendang ke pojok, jangan ke perut kiper."]]},
	]}

static func _preman(o: Dictionary, L: Array) -> Dictionary:
	var n: int = mini(2, L.size() - 1)
	var p: String = o["tim"][n]["kapten"]
	return {"judul": "Lapangan Dikunci", "dari": p, "langkah": [
		{"j": "temui", "o": p, "k": [[p, "Mau main? Sama. Tapi lapangannya dikuasai dua orang itu."], [p, "Katanya siapa pun yang mau main harus bayar."], [AKU, "Lapangan desa kok bayar."]]},
		{"j": "lawan", "o": ["Codet", "Bolang"], "kuat": 2},
		{"j": "adegan", "o": p, "k": [[p, "Mereka lari sampai sandalnya ketinggalan!"], [p, "Lapangannya bebas lagi. Sekarang kita bisa main sungguhan."]]},
	]}

static func _spanduk(d, t, o: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var g := sebar(d, _di(o, LURAH), 5, r, 170.0, t)
	if g.size() < 5:
		return {}
	var urut := [_di(o, LURAH)]
	while not g.is_empty():      # dari satu titik ke titik terdekat berikutnya
		g.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(urut[-1]) < b.distance_to(urut[-1]))
		urut.append(g.pop_front())
	return {"judul": "Spanduk Piala", "dari": LURAH, "langkah": [
		{"j": "temui", "o": LURAH, "k": [[LURAH, "Spanduknya sudah jadi, orang yang pasang malah pulang."], [LURAH, "Lima tempat. Sebelum magrib harus terpasang semua."], [AKU, "Biar saya, Pak."]]},
		{"j": "keliling", "t": "Pasang spanduk di lima tempat", "titik": urut.slice(1), "laju": 3.6, "bawa": "kertas", "bunyi": "papan", "gagal": "Keburu magrib"},
		{"j": "temui", "o": LURAH, "k": [[LURAH, "Sekarang semua orang tahu ada piala."], [LURAH, "Dan semua orang tahu namamu. Jangan bikin malu, ya."]]},
	]}

static func _titipan(d, t, o: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var di := sebar(d, _di(o, BU), 3, r, 130.0, t)
	if di.size() < 3:
		return {}
	return {"judul": "Kaus yang Tercecer", "dari": BU, "langkah": [
		{"j": "temui", "o": BU, "k": [[BU, "Aduh, kaus tim desa jatuh dari motor waktu ibu bawa. Tiga bungkus."], [BU, "Tolong dicari, ya. Lalu antar ke Lilis, dia yang pegang catatannya."]]},
		{"j": "ambil", "t": "Cari bungkusan kaus", "benda": "bungkus", "di": di.map(tiga), "kata": ["Masih bersih.", "Yang ini kelindas, tapi utuh.", "Tiga. Antar ke Lilis."]},
		{"j": "temui", "o": LILIS, "t": "Antar kausnya ke Lilis", "bawa": "kresek", "k": [[LILIS, "Nah, ini dia! Kukira kami main pakai kaus partai lagi."], [LILIS, "Bilang ke Bu Wati, makasih."]]},
	]}

static func _jambret(d, o: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var di := _di(o, BU)
	var g := putaran(d, di, r, 90.0)
	if g.is_empty():
		return {}
	return {"judul": "Tas Bu Wati", "dari": BU, "langkah": [
		{"j": "temui", "o": BU, "k": [[BU, "Nak! Orang itu ambil tas ibu! Uang kas desa ada di situ!"]]},
		{"j": "buru", "o": "Bolang", "laju": 5.2, "jalur": g, "taruh": {"Bolang": [g[1], g[2] - g[1]]}, "t": "Kejar Bolang, rebut tasnya"},
		{"j": "adegan", "o": "Bolang", "k": [["Bolang", "Ampun! Ini, ambil. Aku cuma lapar."], ["?", [["Pergi sana", "a"], ["Kerja, jangan nyopet", "b"]], {"a": [["Bolang", "Iya, iya!"]], "b": [["Bolang", "Kalau ada yang mau terima, aku juga mau."]]}]]},
		{"j": "temui", "o": BU, "t": "Kembalikan tas Bu Wati", "bawa": "karung", "k": [[BU, "Utuh! Kamu ini, larinya seperti dikejar utang."], [BU, "Nanti ibu cerita ke semua orang."]]},
	]}

static func _antar_kakek(d, o: Dictionary) -> Dictionary:
	var a := _di(o, KAKEK)
	var p := tempat(d, ["puskesmas", "musholla", "pasar", "balai", "sekolah"], a, 420.0)
	if p.is_empty() or a.distance_to(p[1]) < 60.0:
		return {}
	var x: Dictionary = d.jalan_dekat(p[1], 60.0)
	if x.is_empty():
		return {}
	return {"judul": "Menemani Kakek", "dari": KAKEK, "langkah": [
		{"j": "temui", "o": KAKEK, "k": [[KAKEK, "Kakek mau ke %s, tapi motor di jalan itu tidak ada yang mau mengalah." % p[0]], [AKU, "Saya temani, Kek."], [KAKEK, "Jangan cepat-cepat. Lutut kakek bukan lutut kamu."]]},
		{"j": "kawal", "o": KAKEK, "ke": x["titik"], "laju": 2.6, "t": "Temani Kakek Min ke %s" % p[0]},
		{"j": "adegan", "o": KAKEK, "k": [[KAKEK, "Sampai. Terima kasih, Nak."], [KAKEK, "Di lapangan juga begitu. Jangan tinggalkan temanmu di belakang."]]},
	]}
