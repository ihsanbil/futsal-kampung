extends RefCounted
## Letak kamera laga dari pilihan pemain. Dipakai laga dan pratinjau di layar Kamera, jadi keduanya selalu sama.

const NAMA := ["Siaran", "Atas", "Lebar", "Belakang", "Dekat"]
const ARTI := ["Rendah dan serong ke arah serangan, seperti di televisi.", "Lebih tegak, mudah membaca ruang kosong.",
	"Jauh dari samping, hampir seluruh lapangan terlihat.", "Di belakang tim, menghadap gawang lawan.",
	"Rendah dan dekat dari samping, pemain terlihat besar."]
const GESER := 5                # tiap geseran dari -5 sampai 5
# jarak jauh dan dekat gawang, tinggi jauh dan dekat gawang, serong, tinggi titik lihat, maju titik lihat, sudut lensa
const DASAR := [[14.4, 13.2, 6.5, 6.0, 0.40, 1.9, 1.7, 37.0], [14.6, 12.8, 9.6, 8.2, 0.0, 0.6, 1.9, 36.0],
	[20.5, 19.5, 10.2, 9.6, 0.10, 1.4, 1.0, 40.0], [10.5, 9.5, 5.4, 4.8, PI / 2.0, 0.8, 5.0, 46.0],
	[9.5, 8.5, 3.6, 3.2, 0.25, 1.1, 1.4, 44.0]]

## Serong tujuan dalam radian; arah: 1 bila tim pemain menyerang ke kanan, -1 ke kiri.
static func serong(arah: float) -> float:
	return (DASAR[Settings.kamera][4] + 0.09 * Settings.kam_sudut) * arah

## fokus: titik di lapangan yang diikuti; rapat: 0 tengah lapangan, 1 dekat gawang. Hasil: [posisi, titik lihat, lensa].
static func hitung(fokus: Vector3, putar: float, rapat: float, hx: float) -> Array:
	var d: Array = DASAR[Settings.kamera]
	var jauh := lerpf(d[0], d[1], rapat) * (1.0 + 0.06 * Settings.kam_jarak)
	var tinggi := lerpf(d[2], d[3], rapat) * (1.0 + 0.09 * Settings.kam_tinggi) * (1.0 + 0.04 * Settings.kam_jarak)
	var ke := Vector3(sin(putar), 0, -cos(putar))
	var pos := fokus - ke * jauh + Vector3(0, tinggi, 0)
	pos.x = clampf(pos.x, -hx - 2.0, hx + 2.0)       # jangan masuk tribun di belakang gawang
	return [pos, fokus + ke * d[6] + Vector3(0, d[5], 0), d[7]]
