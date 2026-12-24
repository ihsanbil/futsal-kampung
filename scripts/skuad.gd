extends RefCounted
## Kemampuan tiap pemain, pemain cadangan, dan nilai tim. Angkanya 35 sampai 97.

const MAMPU := {"lari": "Lari", "tembak": "Tembak", "oper": "Oper", "gocek": "Gocek", "tahan": "Bertahan"}
const PERAN := ["Kiper", "Fixo", "Ala kiri", "Ala kanan", "Pivo"]
const SINGKAT := ["KIP", "FIX", "ALA", "ALA", "PIV"]
const BOBOT := [
	{"lari": 0.08, "tembak": 0.0, "oper": 0.17, "gocek": 0.05, "tahan": 0.70},
	{"lari": 0.17, "tembak": 0.08, "oper": 0.25, "gocek": 0.05, "tahan": 0.45},
	{"lari": 0.28, "tembak": 0.17, "oper": 0.20, "gocek": 0.25, "tahan": 0.10},
	{"lari": 0.28, "tembak": 0.17, "oper": 0.20, "gocek": 0.25, "tahan": 0.10},
	{"lari": 0.15, "tembak": 0.45, "oper": 0.15, "gocek": 0.20, "tahan": 0.05}]
## Kelebihan bawaan menurut posisi
const CONDONG := [
	{"lari": -14, "tembak": -24, "oper": 0, "gocek": -16, "tahan": 9},
	{"lari": 0, "tembak": -7, "oper": 3, "gocek": -9, "tahan": 9},
	{"lari": 8, "tembak": -1, "oper": 1, "gocek": 6, "tahan": -9},
	{"lari": 7, "tembak": 1, "oper": 2, "gocek": 5, "tahan": -9},
	{"lari": 1, "tembak": 9, "oper": -2, "gocek": 4, "tahan": -16}]
const POSISI_CADANGAN := [0, 1, 2, 3, 4]
const NOMOR_CADANGAN := [12, 3, 6, 17, 19]
const NAMA := ["Agus", "Budi", "Cecep", "Dedi", "Eko", "Feri", "Gilang", "Hendra", "Iwan", "Joko", "Kiki", "Lutfi", "Maman",
	"Nanang", "Opik", "Panji", "Rudi", "Slamet", "Tono", "Ujang", "Wawan", "Yudi", "Zaki", "Asep", "Bagas", "Danu", "Ilham", "Reza", "Tegar", "Yoga",
	"Adi", "Andika", "Arif", "Aldi", "Bayu", "Beni", "Cahyo", "Dimas", "Dodi", "Edi", "Fajar", "Fikri", "Galih", "Hadi", "Hafiz", "Imam", "Irfan", "Jajang",
	"Kurnia", "Leo", "Made", "Nyoman", "Oki", "Putra", "Raka", "Rian", "Rizal", "Surya", "Taufik", "Wahyu", "Yanto", "Zainal", "Bimo", "Damar", "Eman",
	"Gede", "Harun", "Jefri", "Kadek", "Lukman", "Mamat", "Nurdin", "Rendi", "Sandi", "Teguh", "Togar", "Ucok", "Usman", "Vino", "Yusuf"]
const MARGA := ["Pratama", "Saputra", "Hidayat", "Santoso", "Wijaya", "Nugroho", "Setiawan", "Kurniawan", "Ramadhan", "Firmansyah", "Maulana", "Gunawan",
	"Siregar", "Nasution", "Simanjuntak", "Lubis", "Tanjung", "Suryana", "Permana", "Sutrisno", "Hakim", "Wibowo", "Prasetyo", "Utomo", "Syahputra",
	"Matulessy", "Pattiasina", "Wenda", "Rumbiak", "Wardana", "Sudirga", "Mahendra", "Fauzi", "Halim", "Anwar", "Rahman", "Yulianto", "Purnomo"]
const ASAL := ["Bandung", "Jakarta", "Surabaya", "Medan", "Makassar", "Semarang", "Yogyakarta", "Palembang", "Padang", "Denpasar", "Malang", "Bogor",
	"Tasikmalaya", "Cirebon", "Solo", "Banjarmasin", "Pontianak", "Manado", "Ambon", "Jayapura", "Mataram", "Lampung", "Pekanbaru", "Garut", "Tegal"]
const KHAS := {"tembak": "Tembakan jauh", "lari": "Sprint panjang", "oper": "Umpan matang", "gocek": "Kaki lincah", "tahan": "Tembok"}

static func nilai(p: Dictionary, peran: int) -> int:
	var b: Dictionary = BOBOT[peran]
	var n := 0.0
	for k in b:
		n += float(p["mampu"][k]) * b[k]
	# main di luar posisinya membuat kikuk; kiper dan pemain lapangan paling jauh bedanya
	var asli := int(p.get("posisi", peran))
	if (asli == 0) != (peran == 0):
		n -= 14.0
	elif mini(asli, 3) != mini(peran, 3) and asli != peran and not (asli in [2, 3] and peran in [2, 3]):
		n -= 2.0
	return clampi(roundi(n), 20, 99)

## Kemampuan tertinggi, untuk julukan di kartu pemain.
static func khas(p: Dictionary) -> String:
	if int(p.get("posisi", 4)) == 0:
		return "Tangan lengket"
	var k := "lari"
	for x in p["mampu"]:
		if int(p["mampu"][x]) > int(p["mampu"][k]):
			k = x
	return KHAS[k]

static func buat(kunci: String, posisi: int, mutu: float, dipakai := []) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = hash(kunci)
	var dasar := 50.0 + 36.0 * mutu
	var m := {}
	for k in MAMPU:
		m[k] = clampi(roundi(dasar + CONDONG[posisi][k] + g.randfn(0.0, 3.6)), 35, 97)
	var nama: String = NAMA[g.randi() % NAMA.size()]
	for i in NAMA.size():
		if not dipakai.has(nama):
			break
		nama = NAMA[(NAMA.find(nama) + 7) % NAMA.size()]
	return {"nama": nama, "marga": MARGA[g.randi() % MARGA.size()], "asal": ASAL[g.randi() % ASAL.size()], "umur": 17 + g.randi() % 17,
		"posisi": posisi, "mampu": m, "wajah": g.randi() % 9000}

## Lengkapi tim sampai sepuluh pemain: lima inti (urut peran) dan lima cadangan. Aman dipanggil berkali-kali.
static func lengkap(t: Dictionary) -> Dictionary:
	var d: Array = t.get("pemain", [])
	t["pemain"] = d
	var kamu: bool = t.get("id", "") == "kamu"
	var id := String(t.get("id", t.get("nama", "")))
	var mutu := 0.36 if kamu else float(t.get("kekuatan", 0.5))
	for i in maxi(10, d.size()) if not kamu or d.size() < 8 else d.size():
		if i < d.size() and d[i].has("mampu") and d[i].has("wajah"):
			continue
		var inti := i < 5
		var posisi: int = i if inti else POSISI_CADANGAN[(i - 5) % 5]
		var b := buat("%s/%d" % [id, i], posisi, mutu if inti else mutu - 0.13, d.map(func(x: Dictionary) -> String: return String(x.get("nama", ""))))
		if i < d.size():
			for k in b:
				if not d[i].has(k):
					d[i][k] = b[k]
			d[i]["wajah"] = int(t.get("benih", 0)) + i      # wajahnya tetap seperti sebelum ada cadangan
		else:
			b["nomor"] = NOMOR_CADANGAN[i - 5]
			while d.any(func(x: Dictionary) -> bool: return int(x.get("nomor", 0)) == b["nomor"]):
				b["nomor"] += 1
			d.append(b)
	if id.begins_with("ai"):
		_pengganti(id, d, mutu)
	return t

## Pemain yang sudah kamu beli digantikan orang baru di tim asalnya.
static func _pengganti(id: String, d: Array, mutu: float) -> void:
	var pindah: Dictionary = Data.klub.get("bursa", {}).get("pindah", {})
	if pindah.is_empty():
		return
	for i in d.size():
		var n := int(pindah.get("%s/%d" % [id, i], 0))
		if n > 0 and int(d[i].get("ganti", 0)) != n:
			var b := buat("%s/%d/baru%d" % [id, i, n], int(d[i]["posisi"]), mutu - (0.05 if i < 5 else 0.13), d.map(func(x: Dictionary) -> String: return String(x["nama"])))
			b["nomor"] = d[i]["nomor"]
			b["ganti"] = n
			d[i] = b

static func rata(t: Dictionary) -> int:
	var n := 0.0
	for i in 5:
		n += nilai(t["pemain"][i], i)
	return roundi(n / 5.0)

## Tiga angka kartu tim: laju, skil, bertahan.
static func angka(t: Dictionary) -> Array:
	var a := [0.0, 0.0, 0.0]
	for i in range(1, 5):
		var m: Dictionary = t["pemain"][i]["mampu"]
		a[0] += float(m["lari"]) / 4.0
		a[1] += (float(m["gocek"]) + float(m["oper"]) + float(m["tembak"])) / 12.0
		a[2] += float(m["tahan"]) / 4.0 * 0.6
	a[2] += float(t["pemain"][0]["mampu"]["tahan"]) * 0.4
	return a.map(func(x: float) -> int: return roundi(x))

## 0.5 sampai 5 bintang, kelipatan setengah.
static func bintang(t: Dictionary) -> float:
	return clampf(roundf((float(rata(t)) - 46.0) / 40.0 * 9.0 + 1.0) * 0.5, 0.5, 5.0)

## Sebelas terbaik: susun lima inti dengan nilai tertinggi untuk tiap posisi.
static func otomatis(t: Dictionary, segar := []) -> void:
	var d: Array = t["pemain"]
	var sisa: Array = d.duplicate()
	var inti := []
	for r in [0, 4, 1, 2, 3]:
		var baik = null
		for p in sisa:
			if baik == null or _skor(p, r, d, segar) > _skor(baik, r, d, segar):
				baik = p
		inti.append([r, baik])
		sisa.erase(baik)
	inti.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in 5:
		d[i] = inti[i][1]
	for i in sisa.size():
		if 5 + i < d.size():
			d[5 + i] = sisa[i]

static func _skor(p: Dictionary, r: int, d: Array, segar: Array) -> float:
	var i := d.find(p)
	return nilai(p, r) * (1.0 if i < 0 or i >= segar.size() else lerpf(0.75, 1.0, segar[i]))
