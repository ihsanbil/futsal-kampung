extends RefCounted
## Bahasa menu utama: Indonesia dan English. Teks panjang bantuan dan
## aturan tetap Indonesia supaya tidak ada terjemahan setengah jadi yang
## menyesatkan pemain anak.
const KATA := {
	"Main": "Play", "Main cepat": "Quick match", "Tim": "Team", "Toko": "Shop", "Perjalanan": "Journey", "Karier pemain": "Player career",
	"Tim saya": "My team", "Latihan": "Training", "Main bareng": "Together",
	"Misi & toko": "Missions", "Turnamen": "Tourney",
	"Transfer": "Transfer", "Piala": "Trophy", "Ranked": "Ranked",
	"Pengumuman": "Announcements", "Riwayat": "History",
	"Kotak hadiah": "Reward box", "Misi online": "Online missions",
	"Turnamen online": "Online tournament", "Profil": "Profile",
	"Atur": "Settings", "Bantuan": "Help", "Aksesibilitas": "Accessibility",
	"Bahasa": "Language", "Mode Offline": "Offline mode",
	"Mode Online": "Online mode", "Akun": "Account", "Teman": "Friends",
	"Keluar": "Exit", "Kembali": "Back", "Ambil": "Claim",
	"Daftar": "Join", "Statistik saya": "My stats",
}
static func t(teks: String) -> String:
	if Settings.bahasa == 1:
		return String(KATA.get(teks, teks))
	return teks
