extends RefCounted
## Bagian kampung di luar lapangan, untuk Jelajah Kampung: gang dari pintu lapangan sampai rumahmu.
## Lapangannya sendiri dibangun field.gd. Dipecah tiga petak supaya yang tidak terlihat tidak ikut digambar.

const Lapangan = preload("res://scripts/field.gd")
const Tukang = Lapangan.Tukang
const TENGAH := 7.0                 # garis tengah gang (z)
const LEBAR := 4.4
const PINTU := -24.4                # pintu lapangan (x)
const UJUNG := -66.6                # pagar rumahmu (x)
const RUMAH := Vector3(-63.4, 0, 7.0)      # tempat mulai, di depan rumah
const LAPIS := 8                    # lapis tabrakan untuk orang; bola tetap memakai lapis 1

const TEMBOK := [Color("f0d488"), Color("93cfa9"), Color("f0b08a"), Color("93c4e2"), Color("f2ead8"), Color("e6a9a6")]
const BAWAH := [Color("a8562f"), Color("2f6b4a"), Color("8c3b2e"), Color("2f5a86"), Color("5d7a4c"), Color("7d3440")]      # cat setinggi pinggang, pasangan TEMBOK
const PINTU_CAT := [Color("7a4a28"), Color("e8e2d2"), Color("3f6a8a"), Color("8a5a30"), Color("3c6e52"), Color("6a3a22")]
const TIRAI := [Color("e8d9b8"), Color("c8574a"), Color("dfe8ea"), Color("e2b74e"), Color("7fae8d"), Color("d9a3b0")]
const GENTENG := [Color("a9552f"), Color("98492b"), Color("b2603a"), Color("8a4730")]
const KUSEN := [Color("6a4426"), Color("7a4f2c"), Color("4c5a4a"), Color("5d3b22")]

static func bangun(parent: Node3D, malam := false) -> Node3D:
	var akar := Node3D.new()
	akar.name = "Kampung"
	parent.add_child(akar)
	var dinding := Node3D.new()
	dinding.name = "Dinding"
	akar.add_child(dinding)
	Lapangan._daun = Tukang.new()
	Lapangan._pelepah = Tukang.new()
	var nyala := Tukang.new()
	var petak := [Tukang.new(), Tukang.new(), Tukang.new()]
	var lampu: Tukang = nyala if malam else null
	_jalan(petak)
	_pinggir_lapangan(dinding)
	_gapura(akar, petak[0], dinding)
	# sisi utara gang menghadap ke selatan, sisi selatan sebaliknya
	for it in [[-40.4, 6.8, 1.0, 1, 0, 0], [-48.6, 7.4, 1.0, 3, 2, 1], [-61.2, 7.0, 1.0, 4, 1, 2], [-41.4, 7.6, -1.0, 2, 3, 0], [-50.6, 7.0, -1.0, 0, 1, 1], [-59.4, 7.6, -1.0, 5, 0, 2]]:
		var t: Tukang = petak[_petak(it[0])]
		var s: float = it[2]
		var h: float = 3.0 + 0.15 * (int(it[3]) % 3)
		var z := TENGAH - s * 6.7
		_rumah(t, Vector3(it[0], 0, z), it[1], h, 5.4, s, int(it[3]), GENTENG[it[4]], KUSEN[it[5] % 4], lampu)
		t.benda(Lapangan.SEMEN, Vector3(it[1] * 0.94, 0.1, 1.35), Vector3(it[0], 0.0, z + s * 3.35), Color("a39c90"))      # lantai teras
		_padat(dinding, Vector3(it[1], 3.0, 5.4), Vector3(it[0], 1.5, z))
	_isi_gang(akar, petak, dinding)
	_rumahmu(akar, dinding, lampu)
	_latar(petak, akar)
	Lapangan._jadi_daun(akar, Lapangan._daun, Lapangan.G_DAUN)
	Lapangan._jadi_daun(akar, Lapangan._pelepah, Lapangan.G_PELEPAH)
	for t in petak:
		Lapangan._membayang(t.jadi(akar))
	if malam:
		nyala.jadi(akar, true)
	return akar

static func _petak(x: float) -> int:
	return 0 if x > -45.0 else (1 if x > -56.0 else 2)

## Kotak yang menahan orang dan bola.
static func _padat(parent: Node3D, uk: Vector3, pos: Vector3, putar := 0.0, bola := true) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var k := BoxShape3D.new()
	k.size = uk
	c.shape = k
	b.add_child(c)
	b.position = pos
	b.rotation.y = putar
	b.collision_mask = 0
	b.collision_layer = LAPIS | (1 if bola else 0)
	b.set_meta("bunyi", "papan")
	b.set_meta("lapis", b.collision_layer)
	parent.add_child(b)

## Saat laga dimulai tembok kampung tidak ikut campur: bola keluar garis diurus aturan laga.
static func tabrakan(akar: Node3D, nyala: bool) -> void:
	for b in akar.get_node("Dinding").get_children():
		b.collision_layer = int(b.get_meta("lapis")) if nyala else 0

## Cor beton gang: petak demi petak dengan sambungan, got kecil di kedua sisi.
static func _jalan(petak: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var x := PINTU + 0.6
	while x > UJUNG + 0.2:
		var p := minf(3.0, x - UJUNG)
		var t: Tukang = petak[_petak(x - p * 0.5)]
		var w := Color("8f897f").lerp(Color("a59e92"), rng.randf())
		t.benda(Lapangan.SEMEN, Vector3(p - 0.03, 0.05, LEBAR), Vector3(x - p * 0.5, -0.012, TENGAH), w, Basis.IDENTITY, 1.0)
		for s in [-1.0, 1.0]:
			var z: float = TENGAH + s * (LEBAR * 0.5 + 0.16)
			t.benda(Lapangan.SEMEN, Vector3(p, 0.02, 0.3), Vector3(x - p * 0.5, 0.0, z), Color("2e2c2a"), Basis.IDENTITY, 1.0)      # got
			t.benda(Lapangan.SEMEN, Vector3(p, 0.12, 0.09), Vector3(x - p * 0.5, 0.03, z + s * 0.19), Color("938c81"))
			if rng.randf() < 0.45:      # tutup got di depan pintu
				t.benda(Lapangan.SEMEN, Vector3(1.1, 0.07, 0.46), Vector3(x - p * 0.5 + rng.randf_range(-0.6, 0.6), 0.03, z), Color("a79f93"))
		x -= p

static func _pinggir_lapangan(d: Node3D) -> void:
	var lx := 24.4
	for s in [-1.0, 1.0]:
		_padat(d, Vector3(lx * 2.0, 1.2, 0.2), Vector3(0, 0.6, s * 12.5))
	_padat(d, Vector3(0.2, 1.2, 25.0), Vector3(lx, 0.6, 0))
	_padat(d, Vector3(0.2, 1.2, 17.4), Vector3(-lx, 0.6, -3.7))
	_padat(d, Vector3(0.2, 1.2, 3.6), Vector3(-lx, 0.6, 10.8))
	for s in [-1.0, 1.0]:
		_padat(d, Vector3(0.12, 3.5, 12.0), Vector3(s * 23.75, 1.75, 0))
		_padat(d, Vector3(1.1, 2.0, 3.2), Vector3(s * 20.6, 1.0, 0), 0.0, false)
	# rumah di belakang gawang
	_padat(d, Vector3(5.4, 3.0, 7.0), Vector3(-33.0, 1.5, -0.5))
	_padat(d, Vector3(5.4, 3.0, 7.0), Vector3(-33.0, 1.5, 13.2))
	# sela antara lapangan dan gang
	_padat(d, Vector3(8.0, 1.2, 0.3), Vector3(-28.0, 0.6, 4.0))
	_padat(d, Vector3(8.0, 1.2, 0.3), Vector3(-28.0, 0.6, 10.1))

static func _gapura(akar: Node3D, tk: Tukang, d: Node3D) -> void:
	for s in [-1.0, 1.0]:
		var p := Vector3(PINTU, 0, TENGAH + s * 2.15)
		tk.kotak(Vector3(0.42, 2.9, 0.42), p + Vector3(0, 1.45, 0), Color("e8e2d2"))
		tk.kotak(Vector3(0.5, 0.5, 0.5), p + Vector3(0, 0.25, 0), Color("9c2f27"))
		tk.kotak(Vector3(0.52, 0.12, 0.52), p + Vector3(0, 2.92, 0), Color("9c2f27"))
		_padat(d, Vector3(0.5, 3.0, 0.5), p + Vector3(0, 1.5, 0))
	tk.kotak(Vector3(0.16, 0.72, 4.7), Vector3(PINTU, 3.3, TENGAH), Color("9c2f27"), Basis.IDENTITY, 0.92)
	tk.kotak(Vector3(0.2, 0.07, 4.9), Vector3(PINTU, 3.7, TENGAH), Color("e8e2d2"), Basis.IDENTITY, 1.0)
	for s in [-1.0, 1.0]:
		Lapangan.tulis(akar, "LAPANGAN GANG", Vector3(PINTU + s * 0.09, 3.3, TENGAH), 0.42, Color("fff4dc"), Color(0, 0, 0, 0), s * PI * 0.5)

static func _isi_gang(akar: Node3D, petak: Array, d: Node3D) -> void:
	var tk: Tukang = petak[0]
	# tembok samping rumah di mulut gang: mural
	tk.kotak(Vector3(5.2, 2.2, 0.03), Vector3(-33.0, 1.35, 3.02), Color("23456b"), Basis.IDENTITY, 0.96)
	tk.kotak(Vector3(5.2, 0.5, 0.035), Vector3(-33.0, 0.62, 3.025), Color("c8102e"), Basis.IDENTITY, 0.96)
	Lapangan.tulis(akar, "FUTSAL 27", Vector3(-33.0, 1.7, 3.06), 0.92, Color("ffd23a"), Color("14181f"))
	Lapangan.tulis(akar, "DARI GANG KE ARENA", Vector3(-33.0, 0.62, 3.06), 0.34, Color("fff4dc"))
	# pagar di sela rumah
	for it in [[-36.2, 0.9, 4.2], [-44.5, 1.0, 3.2], [-52.9, 1.1, 3.2], [-57.2, 1.1, 3.2], [-36.6, 1.2, 10.6], [-46.2, 2.0, 10.6], [-55.0, 1.5, 10.6]]:
		var t: Tukang = petak[_petak(it[0])]
		t.kotak(Vector3(it[1], 1.5, 0.14), Vector3(it[0], 0.75, it[2]), Color("c2b8a2"))
		t.benda(Lapangan.SEMEN, Vector3(it[1] + 0.04, 0.08, 0.22), Vector3(it[0], 1.53, it[2]), Color("8d877b"))
		_padat(d, Vector3(it[1] + 0.3, 1.6, 0.2), Vector3(it[0], 0.8, it[2]))
	_padat(d, Vector3(3.0, 1.4, 0.2), Vector3(-55.0, 0.7, 1.6))      # belakang jemuran
	_padat(d, Vector3(3.2, 1.4, 0.2), Vector3(-65.4, 0.7, 3.4))
	_padat(d, Vector3(3.4, 1.4, 0.2), Vector3(-65.0, 0.7, 10.7))
	# jemuran di halaman samping
	Lapangan._jemuran(petak[1], Vector3(-56.4, 0, 2.6), 2.9, 5)
	# tiang listrik dan kabelnya
	var pucuk := []
	for it in [[-37.2, 4.35], [-53.0, 4.35], [-64.6, 9.75]]:
		var t: Tukang = petak[_petak(it[0])]
		var p := Vector3(it[0], 0, it[1])
		t.tabung(p, p + Vector3(0, 6.6, 0), 0.12, 0.085, Color("8b8378"), 9)
		t.benda(Lapangan.KAYU, Vector3(0.1, 0.1, 1.3), p + Vector3(0, 6.2, 0), Color("5f5143"))
		t.benda(Lapangan.BESI, Vector3(0.24, 0.42, 0.3), p + Vector3(0.14, 2.0, 0), Color("8d9294"))
		_padat(d, Vector3(0.26, 3.0, 0.26), p + Vector3(0, 1.5, 0))
		pucuk.append(p)
	for i in 2:
		for dz in [-0.5, 0.0, 0.5]:
			(petak[1] as Tukang).tali(pucuk[i] + Vector3(0, 6.25, dz), pucuk[i + 1] + Vector3(0, 6.25, dz), 0.5, Color("26222f"), 0.012, 12)
	for it in [[0, Vector3(-40.4, 3.1, 3.2)], [0, Vector3(-41.4, 3.1, 10.8)], [1, Vector3(-48.6, 3.2, 3.2)], [1, Vector3(-50.6, 3.0, 10.8)], [2, Vector3(-61.2, 3.1, 3.2)], [2, Vector3(-59.4, 3.2, 10.8)]]:
		(petak[_petak(it[1].x)] as Tukang).tali(pucuk[it[0]] + Vector3(0, 6.0, 0), it[1], 0.35, Color("1f1d22"), 0.01, 8)
	# umbul-umbul melintang
	for x in [-38.6, -46.4, -54.6, -62.6]:
		Lapangan._umbul(petak[_petak(x)], Vector3(x - 0.6, 3.35, 4.2), Vector3(x + 0.6, 3.35, 9.8), 0.32, 14, int(x) % 2 == 0)
	# barang di teras: pot, tabung gas, galon, bangku, motor
	var pot := func(p: Vector3, benih: int) -> void:
		var t: Tukang = petak[_petak(p.x)]
		t.tabung(p, p + Vector3(0, 0.34, 0), 0.15, 0.21, [Color("a4552f"), Color("d9d3c6"), Color("3a5f4a")][benih % 3], 12)
		t.tabung(p + Vector3(0, 0.31, 0), p + Vector3(0, 0.36, 0), 0.23, 0.23, [Color("8c4526"), Color("c4beb1"), Color("30503e")][benih % 3], 12)
		_perdu(p + Vector3(0, 0.36, 0), 0.36 + 0.08 * (benih % 3), benih)
	var k := 0
	for p in [Vector3(-37.6, 0, 4.75), Vector3(-43.2, 0, 4.7), Vector3(-45.6, 0, 9.4), Vector3(-37.9, 0, 9.4), Vector3(-51.6, 0, 4.7), Vector3(-54.2, 0, 9.4), Vector3(-58.2, 0, 4.7), Vector3(-58.6, 0, 4.72), Vector3(-63.0, 0, 9.4), Vector3(-47.4, 0, 9.4)]:
		pot.call(p, k)
		k += 1
	for it in [[-42.4, 4.1], [-61.9, 9.95]]:      # tabung gas melon
		var t: Tukang = petak[_petak(it[0])]
		var p := Vector3(it[0], 0.05, it[1])
		t.tabung(p, p + Vector3(0, 0.3, 0), 0.15, 0.15, Color("4f9a3c"), 14)
		t.bola(p + Vector3(0, 0.3, 0), Vector3(0.15, 0.09, 0.15), Color("57a843"), 12, 6)
		t.tabung(p + Vector3(0, 0.36, 0), p + Vector3(0, 0.46, 0), 0.08, 0.08, Color("3f8030"), 10)
	Lapangan._motor(petak[0], Vector3(-39.2, 0, 9.75), Color("a81f24"), 0.1)
	Lapangan._motor(petak[1], Vector3(-50.6, 0, 4.0), Color("2c5a94"), 0.0)
	_padat(d, Vector3(1.9, 1.1, 0.6), Vector3(-39.2, 0.55, 9.75))
	_padat(d, Vector3(1.9, 1.1, 0.6), Vector3(-50.6, 0.55, 4.0))
	for it in [[-47.0, 4.15, 0], [-46.3, 4.2, 1], [-60.4, 9.95, 2]]:
		Lapangan._bangku_plastik(petak[_petak(it[0])], Vector3(it[0], 0.05, it[1]), [Color("b8322c"), Color("2c8a78"), Color("2f62a8")][it[2]])
	# bale-bale bambu tempat orang duduk sore
	var b := Vector3(-52.6, 0, 9.9)
	var tb: Tukang = petak[1]
	for i in 12:
		tb.benda(Lapangan.KAYU, Vector3(1.9, 0.035, 0.055), b + Vector3(0, 0.46, -0.36 + i * 0.066), Color("b8995a").lerp(Color("a07f45"), fposmod(i * 0.37, 1.0)))
	for x in [-0.85, 0.85]:
		for z in [-0.32, 0.32]:
			tb.tabung(b + Vector3(x, 0, z), b + Vector3(x, 0.45, z), 0.04, 0.04, Color("94784a"), 7)
	_padat(d, Vector3(1.9, 0.6, 0.8), b + Vector3(0, 0.3, 0))
	# pohon dan pisang di sela rumah
	Lapangan._pisang(petak[1], Vector3(-55.8, 0, 0.6), 2.6, 3)
	Lapangan._pisang(petak[1], Vector3(-46.2, 0, 12.6), 2.7, 8)
	Lapangan._kelapa(petak[1], Vector3(-54.2, 0, -3.6), 8.6, 0.9)
	Lapangan._kelapa(petak[2], Vector3(-55.4, 0, 14.6), 8.0, -0.8)
	Lapangan._pohon(petak[0], Vector3(-37.0, 0, -4.2), 1.1)
	Lapangan._pohon(petak[2], Vector3(-65.4, 0, 14.4), 1.2)

## Rumah yang dilihat dari dekat: cat dua warna, daun pintu berpanel, jendela berteralis dan bertirai, meteran listrik, sandal di depan pintu.
## Yang di field.gd dibuat untuk dilihat dari lapangan; ini untuk yang lewat di depannya.
static func _rumah(tk: Tukang, p: Vector3, w: float, h: float, dalam: float, hadap: float, cat: int, genteng: Color, kusen: Color, nyala: Tukang = null) -> void:
	var tembok: Color = TEMBOK[cat]
	var bawah: Color = BAWAH[cat]
	var f := p.z + hadap * dalam * 0.5
	# titik di muka rumah: ke samping, ke atas, ke luar
	var di := func(u: float, y: float, luar: float) -> Vector3: return Vector3(p.x + u, y, f + hadap * luar)
	tk.kotak(Vector3(w, h, dalam), Vector3(p.x, h * 0.5, p.z), tembok, Basis.IDENTITY, 0.9)
	tk.kotak(Vector3(w + 0.03, 0.95, dalam + 0.03), Vector3(p.x, 0.475, p.z), bawah, Basis.IDENTITY, 0.8)
	tk.kotak(Vector3(w + 0.05, 0.05, dalam + 0.05), Vector3(p.x, 0.97, p.z), Color("efe8d8"), Basis.IDENTITY, 1.0)
	tk.benda(Lapangan.SEMEN, Vector3(w + 0.08, 0.16, dalam + 0.08), Vector3(p.x, 0.08, p.z), Color("7f7a72"))
	tk.atap(Vector3(p.x, h - 0.08, p.z), w + 0.9, dalam + 1.3, 1.5, genteng)
	for s in [-1.0, 1.0]:      # lisplang
		tk.benda(Lapangan.KAYU, Vector3(w + 0.92, 0.16, 0.035), Vector3(p.x, h - 0.08, p.z + s * (dalam * 0.5 + 0.65)), Color("e6dfcf"), Basis.IDENTITY, 1.0)
	# pintu
	var pu := -w * 0.12
	var daun: Color = PINTU_CAT[cat]
	for s in [-1.0, 1.0]:
		tk.benda(Lapangan.KAYU, Vector3(0.09, 2.14, 0.12), di.call(pu + s * 0.49, 1.13, 0.04), kusen)
	tk.benda(Lapangan.KAYU, Vector3(1.07, 0.09, 0.12), di.call(pu, 2.2, 0.04), kusen)
	tk.benda(Lapangan.KAYU, Vector3(0.9, 2.02, 0.05), di.call(pu, 1.12, 0.04), daun, Basis.IDENTITY, 0.9)
	for s in [-1.0, 1.0]:
		for y in [0.55, 1.12]:      # panel daun pintu
			tk.benda(Lapangan.KAYU, Vector3(0.3, 0.42, 0.02), di.call(pu + s * 0.2, y, 0.066), daun.darkened(0.22))
			tk.benda(Lapangan.KAYU, Vector3(0.24, 0.36, 0.02), di.call(pu + s * 0.2, y, 0.074), daun.lightened(0.06))
		for i in 6:      # jalusi di atasnya
			tk.benda(Lapangan.KAYU, Vector3(0.3, 0.035, 0.03), di.call(pu + s * 0.2, 1.5 + i * 0.075, 0.07), daun.lightened(0.08) if i % 2 == 0 else daun.darkened(0.3))
	tk.benda(Lapangan.BESI, Vector3(0.03, 0.16, 0.03), di.call(pu + 0.36, 1.06, 0.085), Color("c9c4b4"))
	_lubang_angin(tk, di, pu, h)
	# jendela
	var tirai: Color = TIRAI[(cat * 5 + 1) % TIRAI.size()]
	for dx in [-0.36, 0.24]:
		var u: float = w * dx
		var terang: bool = nyala != null and fposmod(p.x * 1.7 + dx * 5.0, 3.0) < 2.2
		if terang:
			nyala.kotak(Vector3(1.06, 0.98, 0.03), di.call(u, 1.6, 0.02), Color("f2c078"), Basis.IDENTITY, 0.8)
		else:
			tk.benda(Lapangan.BESI, Vector3(1.06, 0.98, 0.03), di.call(u, 1.6, 0.01), Color("26333c"), Basis.IDENTITY, 0.7)
		for s in [-1.0, 1.0]:
			tk.benda(Lapangan.KAYU, Vector3(0.08, 1.14, 0.12), di.call(u + s * 0.56, 1.6, 0.04), kusen)
			tk.benda(Lapangan.KAYU, Vector3(1.2, 0.08, 0.12), di.call(u, 1.6 + s * 0.53, 0.04), kusen)
			for i in 5:      # lipatan tirai
				tk.kotak(Vector3(0.062, 0.95, 0.02 + 0.012 * (i % 2)), di.call(u + s * (0.49 - i * 0.06), 1.6, 0.032), tirai if i % 2 == 0 else tirai.darkened(0.16), Basis.IDENTITY, 0.85)
		tk.benda(Lapangan.KAYU, Vector3(0.05, 1.0, 0.07), di.call(u, 1.6, 0.04), kusen)
		for i in 7:      # teralis
			tk.benda(Lapangan.BESI, Vector3(0.014, 1.0, 0.014), di.call(u - 0.45 + i * 0.15, 1.6, 0.085), Color("dedad0"))
		for y in [1.32, 1.88]:
			tk.benda(Lapangan.BESI, Vector3(1.06, 0.014, 0.014), di.call(u, y, 0.095), Color("dedad0"))
		tk.benda(Lapangan.SEMEN, Vector3(1.36, 0.06, 0.2), di.call(u, 1.03, 0.09), Color("d8d1c2"))
		_lubang_angin(tk, di, u, h)
	# teras: atap kecil, balok, dan tiang berkaki
	var seng: Color = [Color("8a5a48"), Color("7f8fa0"), Color("4f7a62")][cat % 3]
	tk.benda(Lapangan.SENG, Vector3(w * 0.92, 0.05, 1.45), di.call(0.0, 2.52, 0.66), seng, Basis(Vector3.RIGHT, hadap * 0.2))
	tk.benda(Lapangan.KAYU, Vector3(w * 0.92, 0.12, 0.07), di.call(0.0, 2.36, 1.12), Color("e6dfcf"), Basis.IDENTITY, 0.9)
	for s in [-1.0, 1.0]:
		tk.kotak(Vector3(0.15, 2.3, 0.15), di.call(s * w * 0.42, 1.15, 1.12), Color("efe8d8"), Basis.IDENTITY, 0.85)
		tk.kotak(Vector3(0.24, 0.62, 0.24), di.call(s * w * 0.42, 0.31, 1.12), bawah, Basis.IDENTITY, 0.8)
		tk.benda(Lapangan.SEMEN, Vector3(0.28, 0.05, 0.28), di.call(s * w * 0.42, 0.64, 1.12), Color("d8d1c2"))
	tk.tabung(di.call(0.35, 2.52, 0.6), di.call(0.35, 2.3, 0.6), 0.012, 0.012, Color("2a2a2a"), 5)
	(nyala if nyala != null else tk).bola(di.call(0.35, 2.25, 0.6), Vector3(0.055, 0.07, 0.055), Color("ffe9b8"), 8, 6)
	# meteran listrik dan pipanya, papan nomor
	tk.benda(Lapangan.BESI, Vector3(0.2, 0.3, 0.1), di.call(pu - 0.8, 1.8, 0.05), Color("d6d8d4"))
	tk.benda(Lapangan.BESI, Vector3(0.13, 0.09, 0.02), di.call(pu - 0.8, 1.86, 0.105), Color("23282b"))
	tk.tabung(di.call(pu - 0.8, 1.95, 0.04), di.call(pu - 0.8, h - 0.1, 0.04), 0.014, 0.014, Color("c9c9c4"), 6)
	tk.benda(Lapangan.BESI, Vector3(0.24, 0.15, 0.012), di.call(pu + 0.76, 1.95, 0.012), Color("1f4f8f"))
	tk.benda(Lapangan.BESI, Vector3(0.12, 0.07, 0.012), di.call(pu + 0.76, 1.95, 0.02), Color("f0f0ea"))
	# keset, sandal, sapu
	tk.kotak(Vector3(0.72, 0.02, 0.42), di.call(pu, 0.115, 0.36), Color("7d2f2c"), Basis.IDENTITY, 0.9)
	for i in 2 + cat % 2:
		var wn: Color = [Color("2f6fb8"), Color("c23a34"), Color("3b3b3f")][(cat + i) % 3]
		for s in [-1.0, 1.0]:
			var a: Vector3 = di.call(pu + 0.55 + i * 0.27 + s * 0.055, 0.115, 0.42 + 0.05 * (i % 2))
			tk.kotak(Vector3(0.085, 0.022, 0.24), a, wn, Basis(Vector3.UP, 0.12 * s + 0.2 * i), 0.9)
			tk.kotak(Vector3(0.07, 0.02, 0.03), a + Vector3(0, 0.03, hadap * 0.04), wn.darkened(0.4), Basis.IDENTITY, 1.0)
	if cat % 2 == 0:
		tk.tabung(di.call(pu - 0.72, 0.4, 0.22), di.call(pu - 0.78, 1.42, 0.06), 0.012, 0.012, Color("c8a35c"), 6)
		tk.tabung(di.call(pu - 0.70, 0.12, 0.26), di.call(pu - 0.72, 0.42, 0.21), 0.11, 0.03, Color("a9793a"), 9)
	else:
		_sangkar(tk, di.call(w * 0.34, 1.98, 0.85))
	# galon air dan ember
	tk.tabung(di.call(w * 0.42, 0.1, 0.4), di.call(w * 0.42, 0.44, 0.4), 0.135, 0.135, Color("6fa9d8"), 12)
	tk.tabung(di.call(w * 0.42, 0.44, 0.4), di.call(w * 0.42, 0.52, 0.4), 0.12, 0.04, Color("6fa9d8"), 12)
	# antena di atap
	if cat % 3 != 1:
		var a := Vector3(p.x + w * 0.22, h + 1.1, p.z)
		tk.tabung(a, a + Vector3(0, 1.9, 0), 0.02, 0.016, Color("a9adad"), 6)
		tk.tabung(a + Vector3(-0.6, 1.8, 0), a + Vector3(0.6, 1.8, 0), 0.01, 0.01, Color("b6baba"), 5)
		for i in 7:
			var b := a + Vector3(-0.54 + i * 0.18, 1.8, 0)
			tk.tabung(b - Vector3(0, 0, 0.36 - i * 0.03), b + Vector3(0, 0, 0.36 - i * 0.03), 0.006, 0.006, Color("b6baba"), 4)

## Tiga lubang angin berbentuk silang di atas pintu dan jendela.
static func _lubang_angin(tk: Tukang, di: Callable, u: float, h: float) -> void:
	if h < 2.9:
		return
	for i in 3:
		var a: Vector3 = di.call(u - 0.3 + i * 0.3, 2.78, 0.0)
		tk.kotak(Vector3(0.22, 0.2, 0.03), a, Color("2b2724"), Basis.IDENTITY, 0.8)
		for s in [-1.0, 1.0]:
			tk.kotak(Vector3(0.27, 0.03, 0.05), a, Color("e9e2d3"), Basis(Vector3.BACK, s * 0.74), 1.0)

## Sangkar burung yang digantung di teras.
static func _sangkar(tk: Tukang, p: Vector3) -> void:
	tk.tabung(p + Vector3(0, 0.3, 0), p + Vector3(0, 0.5, 0), 0.006, 0.006, Color("3a3a3a"), 4)
	tk.tabung(p - Vector3(0, 0.2, 0), p - Vector3(0, 0.16, 0), 0.19, 0.19, Color("8a5a30"), 14)
	for i in 14:
		var a := TAU * i / 14.0
		var r := Vector3(cos(a), 0, sin(a)) * 0.18
		tk.tabung(p + r - Vector3(0, 0.17, 0), p + r + Vector3(0, 0.12, 0), 0.005, 0.005, Color("c89a56"), 4)
		tk.tabung(p + r + Vector3(0, 0.12, 0), p + r * 0.12 + Vector3(0, 0.3, 0), 0.005, 0.005, Color("c89a56"), 4)
	tk.tabung(p + Vector3(-0.15, -0.05, 0), p + Vector3(0.15, -0.05, 0), 0.007, 0.007, Color("8a5a30"), 5)
	tk.bola(p + Vector3(0.02, 0.0, 0), Vector3(0.045, 0.04, 0.03), Color("d8a02c"), 8, 6)
	tk.bola(p + Vector3(0.06, 0.035, 0), Vector3(0.024, 0.024, 0.024), Color("c98a1e"), 7, 5)

## Tanaman pot: segerombol daun kecil.
static func _perdu(p: Vector3, r: float, benih: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + benih
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf()
		var arah := Vector3(cos(a), rng.randf_range(0.5, 1.5), sin(a)).normalized()
		var sisi := arah.cross(Vector3.UP).normalized() * r * 0.5
		var u := arah * r
		var n := (arah + Vector3.UP * 0.6).normalized()
		Lapangan._daun.lembar(p - sisi, p + sisi, p + sisi + u, p - sisi + u, [n, n, n, n], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], Color("5f8a3c").lerp(Color("83a94e"), rng.randf()))

## Rumahmu di ujung gang, menghadap lapangan.
static func _rumahmu(akar: Node3D, d: Node3D, lampu: Tukang) -> void:
	var n := Node3D.new()
	n.position = Vector3(-72.4, 0, TENGAH)
	n.rotation.y = PI * 0.5
	akar.add_child(n)
	var tk := Tukang.new()
	_rumah(tk, Vector3.ZERO, 9.0, 3.3, 6.0, 1.0, 4, Color("9c4a2a"), Color("2f5a4a"), lampu)
	tk.benda(Lapangan.SEMEN, Vector3(8.6, 0.12, 1.5), Vector3(0, 0.0, 3.7), Color("b1a998"))
	# pagar rendah, bagian tengahnya terbuka
	for s in [-1.0, 1.0]:
		tk.kotak(Vector3(3.0, 0.7, 0.16), Vector3(s * 3.1, 0.35, 5.8), Color("d8ccb0"))
		tk.benda(Lapangan.SEMEN, Vector3(3.1, 0.07, 0.24), Vector3(s * 3.1, 0.73, 5.8), Color("8d877b"))
		for i in 9:
			tk.tabung(Vector3(s * (1.75 + i * 0.34), 0.7, 5.8), Vector3(s * (1.75 + i * 0.34), 1.25, 5.8), 0.018, 0.018, Color("2f5a4a"), 6)
		tk.tabung(Vector3(s * 1.6, 1.2, 5.8), Vector3(s * 4.6, 1.2, 5.8), 0.022, 0.022, Color("2f5a4a"), 6)
		tk.kotak(Vector3(0.3, 1.5, 0.3), Vector3(s * 1.5, 0.75, 5.8), Color("d8ccb0"))
		_padat(d, Vector3(0.3, 1.5, 3.3), Vector3(-72.4 + 5.8, 0.75, TENGAH - s * 3.0))
		_padat(d, Vector3(6.0, 1.5, 0.3), Vector3(-69.4, 0.75, TENGAH - s * 4.75))
	_padat(d, Vector3(6.0, 3.3, 9.0), Vector3(-72.4, 1.65, TENGAH))
	Lapangan._motor(tk, Vector3(-2.9, 0, 4.6), Color("202226"), 0.2)
	_padat(d, Vector3(0.7, 1.1, 1.9), Vector3(-72.4 + 4.6, 0.55, TENGAH + 2.9))
	tk.benda(Lapangan.KAYU, Vector3(1.3, 0.34, 0.05), Vector3(-0.2, 2.42, 3.12), Color("2f5a4a"))
	Lapangan.tulis(n, "NO. 27", Vector3(-0.2, 2.42, 3.16), 0.2, Color("fff4dc"))
	Lapangan._membayang(tk.jadi(n))

## Atap dan pohon di balik rumah, supaya kampungnya terasa berlanjut.
static func _latar(petak: Array, akar: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var tk := Tukang.new()
	for z in [-9.0, 22.6]:
		var x := -40.0
		while x > -84.0:
			var w := rng.randf_range(7.0, 9.5)
			var zz: float = z + rng.randf_range(-1.0, 1.0)
			tk.kotak(Vector3(w - 0.8, 3.3, 5.6), Vector3(x - w * 0.5, 1.65, zz), (TEMBOK[rng.randi_range(0, 5)] as Color).darkened(0.1))
			tk.atap(Vector3(x - w * 0.5, 3.3, zz), w + 0.3, 7.2, 2.0, (GENTENG[rng.randi_range(0, 3)] as Color).darkened(0.06))
			x -= w
	for i in 5:
		var zz := -12.0 + i * 9.0
		tk.kotak(Vector3(5.6, 3.4, 7.8), Vector3(-84.0, 1.7, zz), (TEMBOK[i % 6] as Color).darkened(0.1))
		tk.atap(Vector3(-84.0, 3.4, zz), 6.6, 9.4, 2.2, GENTENG[i % 4])
	for i in 9:
		Lapangan._pohon(tk, Vector3(-46.0 - i * 6.0 + rng.randf_range(-1.5, 1.5), 0, -17.0 if i % 2 == 0 else 30.0), 1.5 + 0.25 * (i % 3))
	for it in [[-78.0, 1.0, 9.0], [-78.6, 14.0, 8.4], [-68.0, 20.0, 8.8], [-70.0, -5.0, 9.2]]:
		Lapangan._kelapa(tk, Vector3(it[0], 0, it[1]), it[2], 0.8)
	Lapangan._membayang(tk.jadi(akar))
