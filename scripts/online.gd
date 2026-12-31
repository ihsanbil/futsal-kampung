extends Node
## Klien online FUTSAL 27: akun username, email terverifikasi, dan PIN di
## server kita sendiri (server-online/), save awan berversi, dan token ruang
## kode. Protokolnya persis server-online/README.md, jangan diubah sepihak.
##
## Alamat server hanya satu konstanta di berkas ini. Server produksi live
## di Altare Singapore sejak 27 Desember 2026 dan pengirim kode Cloud Mail
## khusus IHSAN lewat Resend. Awal game pemain memilih Mode Offline
## langsung beranda tanpa akun, atau Mode Online wajib masuk akun.
## Save lokal Mode Offline diunggah sesudah daftar dan verifikasi.
##
## Token sesi tidak pernah ditulis ke log dan hanya dikirim ke server ini
## sebagai header Authorization atau pesan auth pertama WebSocket ruang.
## Di perangkat, token disimpan terenkripsi (FileAccess encrypted) dengan
## kunci turunan identitas perangkat yang hanya dipakai lokal sebagai kunci,
## tidak pernah dikirim ke mana pun. Godot Android tidak membuka Android
## Keystore, jadi ini pengikatan ke perangkat plus pengaburan, bukan
## keystore perangkat keras; token berlaku 30 hari dan bisa dicabut dari
## server lewat Keluar semua perangkat atau ganti PIN.

signal status_berubah
signal sesi_berakhir
signal save_dimuat

const SERVER := "https://futsal-kampung.go.altare.global"
const BERKAS_SESI := "user://akun_sesi.bin"
const JEDA_UNGGAH := 3.0        # detik tenang sesudah progres berubah sebelum unggah
const JEDA_TOLAK := 300.0       # detik sebelum save yang ditolak dicoba lagi
const JEDA_COBA_LAGI := 30.0    # detik sebelum mencoba lagi sesudah gagal jaringan
const MAKS_409 := 4             # percobaan ulang bentrok sebelum dijadwalkan ulang

var server := SERVER            # tes integrasi menggantinya ke server lokal uji
var berkas_sesi := BERKAS_SESI   # tes memakai berkasnya sendiri
var kunci_uji := ""             # hanya tes: kunci berkas sesi tetap
var skala_jeda_409 := 1.0       # hanya tes: mempercepat jeda backoff 409

var username := ""
var gm := false            # akun GM pemilik: server yang menentukan, koin selalu penuh
const KOIN_GM := 999999
var platform_saya := ""   # platform sesi ini menurut server: pc atau mobile
var aturan_chat_versi := 0        # versi aturan chat server, 0 belum tahu
var aturan_chat_disetujui := false # persetujuan tercatat di server per akun
var platform_uji := ""    # hanya tes integrasi: memaksa platform klien kedua
var keadaan_save := "belum_masuk"   # belum_masuk, server_belum_aktif, memeriksa, tersinkron, menunggu, mengunggah, gagal, ditolak
var pesan_save := ""
var base_version := -1              # versi save server terakhir yang dipegang perangkat ini

var _token := ""
var _kedaluwarsa := 0
var _hash_sinkron := ""             # hash save lokal terakhir yang sama dengan server
var _sedang_unggah := false
var _sedang_sinkron_awal := false
var _perlu_sinkron_awal := false
var _kotor_sejak := -1.0
var _hash_dilihat := ""
var _coba_lagi_pada := 0.0
var _tolak_lagi_pada := -1.0    # kapan save yang ditolak dicoba lagi, -1 tidak ada
var _poll_t := 0.0
var _revisi_hash := -1              # revisi Data saat _hash_terakhir dihitung
var _hash_terakhir := ""
var _generasi := 0                  # naik tiap pasang/buang sesi: respons akun lama dibuang

## Sumber save lokal dan penerima save server. Bawaan memakai Data; tes
## integrasi klien kedua menggantinya dengan penampungnya sendiri supaya
## dua klien bisa hidup di satu proses tanpa saling menimpa Data.
var ambil_save_lokal := Callable()
var terapkan_save := Callable()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_muat_sesi()
	if sudah_masuk():
		_pakai_save_akun()
		if server_belum_aktif():
			keadaan_save = "server_belum_aktif"
			pesan_save = "Server online belum diaktifkan. Save di HP ini tetap aman."
		else:
			keadaan_save = "memeriksa"
			_perlu_sinkron_awal = true
			sinkron_awal.call_deferred()

func _notification(what: int) -> void:
	# Pindah aplikasi: coba unggah progres terakhir, tanpa menunggu jeda.
	if what == NOTIFICATION_APPLICATION_PAUSED and sudah_masuk() and keadaan_save in ["menunggu", "gagal"]:
		unggah_sekarang()

func _process(dt: float) -> void:
	if gm and sudah_masuk() and not ambil_save_lokal.is_valid() and Data.koin != KOIN_GM:
		Data.koin = KOIN_GM
		Data.simpan()
	if not sudah_masuk() or server_belum_aktif() or _sedang_unggah:
		return
	if keadaan_save == "memeriksa" or keadaan_save == "mengunggah":
		return
	_poll_t += dt
	if _poll_t < 1.0:
		return
	_poll_t = 0.0
	var kini := Time.get_ticks_msec() / 1000.0
	if _perlu_sinkron_awal and kini >= _coba_lagi_pada:
		_perlu_sinkron_awal = false
		sinkron_awal()
		return
	if base_version < 0:
		return
	if keadaan_save == "ditolak" and _tolak_lagi_pada >= 0.0 and kini >= _tolak_lagi_pada:
		_tolak_lagi_pada = -1.0
		_unggah(base_version)
		return
	var hash_kini := _hash_lokal()
	if hash_kini != _hash_sinkron and hash_kini != _hash_dilihat:
		_hash_dilihat = hash_kini
		_kotor_sejak = kini
		if keadaan_save == "tersinkron":
			keadaan_save = "menunggu"
			pesan_save = ""
			status_berubah.emit()
	if _kotor_sejak >= 0.0 and hash_kini != _hash_sinkron \
			and kini - _kotor_sejak >= JEDA_UNGGAH and kini >= _coba_lagi_pada:
		_kotor_sejak = -1.0
		_unggah(base_version)

# ------------------------------------------------------------------ keadaan
func server_belum_aktif() -> bool:
	return server.ends_with(".invalid")

func sudah_masuk() -> bool:
	return _token != "" and username != ""

## Token sesi hanya untuk auth ke server kita sendiri (header HTTP dan
## pesan auth pertama WebSocket). Jangan dicatat, jangan dikirim ke lawan.
func token_sesi() -> String:
	return _token

## Platform perangkat ini, dikirim sekali saat masuk dan melekat pada
## sesi di server. Server yang meneruskannya ke pemain lain, klien tidak
## bisa mengklaim platform orang lain.
func platform() -> String:
	if platform_uji != "":
		return platform_uji
	return "mobile" if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") else "pc"

static func nama_platform(p: String) -> String:
	return "PC" if p == "pc" else "HP" if p == "mobile" else ""

static func ikon_platform(p: String) -> String:
	return "pc" if p == "pc" else "hp" if p == "mobile" else ""

func _save_lokal() -> Dictionary:
	if ambil_save_lokal.is_valid():
		var d = ambil_save_lokal.call()
		return d if d is Dictionary else {}
	return Data.isi_simpan()

## Hash save lokal dengan cache revisi Data. Polling tiap detik dulu
## mengkanoniskan dan meng-hash seluruh save (klub, karier, legenda)
## tiap kali di utas utama; sekarang hanya sesudah Data disimpan lagi.
## Semua perubahan progres memang lewat Data.simpan(), jadi revisi
## yang sama berarti isi yang sama. Klien tes berpenampung sendiri
## tidak punya revisi, hashnya dihitung apa adanya.
func _hash_lokal() -> String:
	if ambil_save_lokal.is_valid():
		return hash_save(_save_lokal())
	if _revisi_hash == Data.revisi and _hash_terakhir != "":
		return _hash_terakhir
	_hash_terakhir = hash_save(_save_lokal())
	_revisi_hash = Data.revisi
	return _hash_terakhir

func _terapkan(d: Dictionary) -> bool:
	if terapkan_save.is_valid():
		return bool(terapkan_save.call(d))
	return Data.terapkan_simpan(d)

# ------------------------------------------------------------------ validasi dan pesan
## Aturan yang sama dengan server, untuk umpan balik cepat di layar.
## Server tetap penentu akhir.
## Username bebas, boleh nama sendiri apa adanya. Server penentu akhir
## untuk kata kasar dan nama yang sudah dipakai.
static func username_sah(u: String) -> bool:
	var nama := u.strip_edges()
	if nama.length() < 2 or nama.length() > 24:
		return false
	if nama.contains("<") or nama.contains(">"):
		return false
	var padat := ""
	for c in nama.to_lower():
		if c >= "a" and c <= "z" or c >= "0" and c <= "9":
			padat += c
	return padat not in ["admin", "administrator", "moderator", "official",
		"haqstudio", "haqstudioid", "sistem", "system", "pengelola",
		"futsal27official", "adminfutsal27", "adminhaqstudio"]

static func email_sah(e: String) -> bool:
	var t := e.strip_edges()
	if t.length() > 254 or t.count("@") != 1 or t.contains(" "):
		return false
	var bagian := t.split("@")
	return bagian[0] != "" and bagian[1].contains(".") and bagian[1].get_slice(".", bagian[1].get_slice_count(".") - 1).length() >= 2

static func pin_sah(p: String) -> bool:
	if p.length() >= 6 and p.length() <= 12 and p.is_valid_int() and p == str(int(p)).pad_zeros(p.length()) \
			and p[0] >= "0" and p[0] <= "9":      # tanda + atau - bukan digit PIN
		var sama_semua := true
		for c in p:
			if c != p[0]:
				sama_semua = false
		if sama_semua or "0123456789".contains(p) or "9876543210".contains(p):
			return false
		return true
	if p.length() < 8 or p.length() > 64 or p.contains(" ") or p.contains("\t"):
		return false
	var ada_huruf := false
	var ada_digit := false
	for c in p:
		if c >= "a" and c <= "z" or c >= "A" and c <= "Z":
			ada_huruf = true
		if c >= "0" and c <= "9":
			ada_digit = true
	return ada_huruf and ada_digit

## Pesan galat Bahasa Indonesia. Galat daftar, masuk, kirim ulang, dan lupa
## PIN sengaja generik: tidak membocorkan username atau email mana yang
## terdaftar, sama seperti jawaban server.
static func pesan_galat(kode: String) -> String:
	match kode:
		"server_belum_aktif":
			return "Server online belum diaktifkan, jadi Mode Online belum bisa dipakai. Mode Offline tetap bisa dimainkan."
		"jaringan":
			return "Mode Online butuh internet. Server belum bisa dihubungi, periksa koneksi lalu coba lagi. Mode Offline tetap bisa dimainkan."
		"username_tidak_sah":
			return "Username bebas, boleh nama sendiri, contoh Ihsan Bilhaq. Yang ditolak hanya kata kasar atau nama yang sudah dipakai."
		"email_tidak_sah":
			return "Alamat email tidak sah. Pakai email yang bisa kamu buka, kode verifikasi dikirim ke sana."
		"pin_tidak_sah":
			return "PIN harus 6 sampai 12 digit dan bukan urutan lurus atau digit sama semua. Boleh juga kata sandi 8 sampai 64 karakter berisi huruf dan angka, tanpa spasi."
		"username_atau_email_sudah_dipakai":
			return "Username atau email itu tidak bisa dipakai. Coba username lain, atau masuk bila kamu sudah punya akun."
		"kode_tidak_sah":
			return "Kode salah atau sudah kedaluwarsa. Periksa emailmu lalu coba lagi, atau minta kode baru."
		"username_atau_pin_salah":
			return "Username atau PIN salah."
		"email_belum_terverifikasi":
			return "Emailmu belum terverifikasi. Masukkan kode enam digit dari emailmu untuk mengaktifkan akun."
		"pin_salah":
			return "PIN salah."
		"belum_masuk":
			return "Sesi berakhir. Masuk lagi untuk melanjutkan."
		"terlalu_banyak_percobaan":
			return "Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi."
		"kode_tidak_ditemukan":
			return "Kode ruang tidak ditemukan. Periksa kodenya, mungkin sudah kedaluwarsa atau sudah dipakai."
		"tidak_ditemukan":
			return "Server belum diperbarui untuk fitur ini. Coba lagi nanti."
		"ruang_terisi":
			return "Ruang itu sudah berisi empat orang."
		"laga_sudah_mulai":
			return "Laga di ruang itu sudah mulai. Tunggu sampai selesai lalu coba lagi."
		"versi_beda":
			return "Versi game kalian berbeda. Samakan dulu, versi terbaru ada di %s." % tempat_unduh()
		"ruang_penuh":
			return "Ruang sedang penuh. Coba lagi sebentar lagi."
		"laga_berjalan":
			return "Kamu masih berada di antrean atau ruang lain. Keluar dulu dari sana, lalu coba antre lagi."
		"save_bentrok":
			return "Save sedang disinkronkan otomatis."
		"save_terlalu_besar":
			return "Save terlalu besar untuk disimpan ke server. Save di HP ini tetap aman."
		"akun_dinonaktifkan":
			return "Akun ini dinonaktifkan pengelola karena melanggar aturan. Hubungi pengelola bila menurutmu ini keliru."
		"pesan_ditahan":
			return "Pesanmu ditahan dan tidak ditampilkan ke pemain lain. Jaga kata kata, jangan kirim tautan, nomor HP, email, atau ajakan pindah aplikasi."
		"aturan_chat_berubah":
			return "Aturan chat berubah. Baca aturan terbaru lalu setujui lagi untuk bisa menulis."
		"ranked_dibatasi":
			return "Akunmu sedang dibatasi dari chat dan ranked karena pelanggaran aturan chat. Mode Seru-seruan tetap bisa dimainkan."
		"pesan_tidak_ditemukan":
			return "Pesan itu sudah tidak bisa dilaporkan, mungkin sudah terlalu lama."
		"tidak_bisa_undang":
			return "Tidak bisa mengundang username itu. Periksa ejaannya, mungkin dia belum terdaftar atau tidak menerima undangan."
		"undangan_tidak_ditemukan":
			return "Undangan itu sudah tidak ada. Minta dia mengundang lagi."
		"bukan_teman":
			return "Hanya teman yang sudah saling menerima yang bisa diundang ke ruang."
		"teman_tidak_online":
			return "Temanmu sedang tidak online. Coba lagi saat dia membuka game."
		"undangan_kedaluwarsa":
			return "Undangan ruang sudah kedaluwarsa. Minta temanmu mengundang lagi atau pakai kode ruang."
		"username_dipakai":
			return "Username itu sudah dipakai atau masih dicadangkan pemilik lamanya."
		"username_baru_diganti":
			return "Username baru saja diganti. Ganti lagi bisa sesudah 30 hari."
		"hadiah_sudah_diambil":
			return "Hadiah itu sudah diambil."
		"misi_belum_selesai":
			return "Misi itu belum selesai."
		"musim_belum_selesai":
			return "Musim ranked belum selesai, hadiahnya belum bisa diambil."
		"pendaftaran_tutup":
			return "Pendaftaran turnamen sudah tutup."
		"platform_tidak_sesuai":
			return "Turnamen itu untuk platform lain."
		"skor_turnamen_beda":
			return "Skor turnamen yang dilaporkan lawan berbeda. Samakan dulu skornya, lalu lapor lagi."
		"skor_turnamen_tidak_sah":
			return "Skor turnamen tidak sah. Laga turnamen harus ada pemenangnya."
		"laga_turnamen_tidak_ada":
			return "Belum ada laga turnamen untukmu di ronde ini."
		"turnamen_selesai":
			return "Turnamen itu sudah selesai."
		"surat_gagal":
			return "Surat belum bisa dikirim. Coba lagi sebentar lagi."
		"pemain_tidak_ditemukan", "akun_tidak_ditemukan":
			return "Profil pemain itu tidak ditemukan. Mungkin username-nya sudah berganti atau akunnya belum terverifikasi."
		"koin_kurang":
			return "Koin hasil main belum cukup untuk putar gacha. Main dulu untuk mengumpulkan koin."
		"gacha_tutup":
			return "Gacha sedang tutup. Coba lagi saat gacha dibuka."
		"sudah_komunitas":
			return "Kamu sudah punya komunitas. Keluar dulu bila ingin pindah."
		"nama_komunitas_tidak_sah", "pengumuman_ditahan":
			return "Tulisan itu ditahan saringan aman anak. Coba kata lain yang sopan, tanpa tautan atau kontak."
		"nama_komunitas_dipakai":
			return "Nama komunitas itu sudah dipakai. Coba nama lain."
		"komunitas_tidak_ditemukan":
			return "Komunitas itu sudah tidak ada."
		"komunitas_tertutup":
			return "Komunitas itu tertutup, hanya bisa bergabung lewat pengurusnya."
		"komunitas_penuh":
			return "Komunitas itu sudah penuh."
		"bukan_anggota_komunitas":
			return "Kamu bukan anggota komunitas itu."
		"bukan_pengurus_komunitas":
			return "Hanya ketua atau wakil yang bisa menulis papan pengumuman."
		"aturan_chat_belum_disetujui":
			return "Setujui aturan chat dulu untuk membuat komunitas atau menulis papan."
		"chat_dibisukan":
			return "Akunmu sedang dibisu, jadi belum bisa menulis di komunitas."
		"chat_dibatasi":
			return "Akunmu sedang dibatasi dari chat dan komunitas karena pelanggaran aturan."
		"komunitas_diblokir":
			return "Tidak bisa gabung komunitas itu karena ada blokir antara kamu dan anggotanya."
		"pengumuman_terlalu_cepat":
			return "Pengumuman baru bisa dikirim lagi sesudah satu menit."
		"save_belum_ada":
			return "Save online belum ada. Main sebentar lalu coba lagi, progresmu akan tersinkron otomatis."
		"saldo_penuh":
			return "Saldo koin sudah penuh, hadiah tetap aman di kotak hadiah."
		"save_tidak_sah":
			return "Progresmu naik banyak sekaligus, jadi server menerimanya bertahap. Save di HP ini aman dan dikirim lagi sendiri."
	return "Ada yang gagal di server. Coba lagi sebentar lagi."

# ------------------------------------------------------------------ HTTP
## Satu permintaan JSON ke server kita. Hasil: {ok, status, data, error}.
## Token dan PIN tidak pernah masuk log; galat jaringan tidak mencetak URL
## berisi apa pun selain alamat server yang memang konstanta publik.
func _minta(metode: HTTPClient.Method, jalur: String, badan := {}, pakai_token := false) -> Dictionary:
	if server_belum_aktif():
		return {"ok": false, "status": 0, "data": {}, "error": "server_belum_aktif"}
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var kepala := PackedStringArray(["Content-Type: application/json"])
	if pakai_token and _token != "":
		kepala.append("Authorization: Bearer " + _token)
	var isi := "" if badan.is_empty() else JSON.stringify(badan)
	var err := req.request(server + jalur, kepala, metode, isi)
	if err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "data": {}, "error": "jaringan"}
	var jawab: Array = await req.request_completed
	req.queue_free()
	if int(jawab[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "data": {}, "error": "jaringan"}
	var status := int(jawab[1])
	var teks := (jawab[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_DICTIONARY:
		data = {}
	return {"ok": status >= 200 and status < 300, "status": status, "data": data,
		"error": String(data.get("error", "")) if status >= 300 else ""}

func daftar(u: String, email: String, pin: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/auth/register",
		{"username": u.strip_edges(), "email": email.strip_edges().to_lower(), "pin": pin})

func verifikasi(u: String, kode: String) -> Dictionary:
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/auth/verify",
		{"username": u.strip_edges(), "code": kode.strip_edges(), "platform": platform()})
	if r["ok"]:
		_pasang_sesi(r["data"])
	return r

func kirim_ulang(u: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/auth/resend-verification",
		{"username": u.strip_edges()})

func masuk(u: String, pin: String) -> Dictionary:
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/auth/login",
		{"username": u.strip_edges(), "pin": pin, "platform": platform()})
	if r["ok"]:
		_pasang_sesi(r["data"])
	return r

func lupa(email: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/auth/forgot",
		{"email": email.strip_edges().to_lower()})

func reset(email: String, kode: String, pin_baru: String) -> Dictionary:
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/auth/reset",
		{"email": email.strip_edges().to_lower(), "code": kode.strip_edges(), "newPin": pin_baru, "platform": platform()})
	if r["ok"]:
		_pasang_sesi(r["data"])
	return r

func ganti_pin(pin_lama: String, pin_baru: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/auth/change-pin",
		{"oldPin": pin_lama, "newPin": pin_baru}, true)

## Keluar dari perangkat ini. Token lokal selalu dibuang atas kehendak
## pemain; bila server tidak terjangkau, sesi di server hidup sampai
## kedaluwarsa atau dicabut lewat keluar semua dari perangkat lain.
func keluar() -> Dictionary:
	var gen := _generasi
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/auth/logout", {}, true)
	if gen == _generasi:
		_buang_sesi()
	return r

func keluar_semua() -> Dictionary:
	var gen := _generasi
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/auth/logout-all", {}, true)
	if gen == _generasi:
		_buang_sesi()
	return r

func hapus_akun(pin: String) -> Dictionary:
	var gen := _generasi
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/account/delete", {"pin": pin}, true)
	if r["ok"] and gen == _generasi:
		var jalur := Data.jalur_akun(username)
		_buang_sesi()
		if not ambil_save_lokal.is_valid() and not terapkan_save.is_valid():
			Data.hapus_jalur(jalur)
	return r

func buat_ruang() -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/rooms", {}, true)

## Antrean ranked dipisah per platform di server: PC hanya ketemu PC,
## mobile hanya ketemu mobile. Platform diambil server dari sesi.
func antre_ranked() -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/ranked/queue", {"action": "join"}, true)

func keluar_antre_ranked() -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/ranked/queue", {"action": "leave"}, true)

func status_ranked() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/ranked/queue", {}, true)

## Seru-seruan: cari lawan acak santai, boleh lintas platform PC dan
## mobile, tanpa poin peringkat dan tanpa hukuman kalah.
func antre_seru() -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/casual/queue", {"action": "join"}, true)

func keluar_antre_seru() -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/casual/queue", {"action": "leave"}, true)

func status_seru() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/casual/queue", {}, true)

## Poin dan tingkat ranked akun ini di platform yang sedang dipakai.
func profil_ranked() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/ranked/me", {}, true)

## Papan peringkat ranked per platform. Hanya username yang tampil,
## email tidak pernah dikirim server ke papan ini.
func papan_ranked(platform_papan: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET,
		"/v1/ranked/leaderboard?platform=" + platform_papan, {}, true)

## Laporkan hasil laga ranked. Poin berubah bila lawan melaporkan hasil
## yang sama; lawan yang tidak melapor diputuskan server.
func lapor_hasil_ranked(kode: String, pemenang: String, skor_saya := -1, skor_lawan := -1) -> Dictionary:
	return await _lapor_ranked({"code": kode, "pemenang": pemenang, "skorSaya": skor_saya, "skorLawan": skor_lawan})

## Lawan keluar sebelum laga selesai di HP ini.
func lapor_lawan_putus(kode: String) -> Dictionary:
	return await _lapor_ranked({"code": kode, "lawanPutus": true})

## Laporan yang hilang di jalan bisa membuat laga dianggap tidak dilaporkan,
## jadi gagal jaringan dan server sibuk dicoba lagi beberapa kali.
func _lapor_ranked(isi: Dictionary) -> Dictionary:
	var r := {}
	for jeda in [0.0, 2.0, 5.0, 10.0, 15.0]:
		if jeda > 0.0:
			await get_tree().create_timer(jeda * skala_jeda_409).timeout
		r = await _minta(HTTPClient.METHOD_POST, "/v1/ranked/result", isi, true)
		if r["ok"] or (int(r["status"]) >= 400 and int(r["status"]) < 500 and int(r["status"]) != 429):
			break
	return r

func gabung_ruang(kode: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/rooms/join", {"code": kode.strip_edges()}, true)

## Ruang 2 lawan 2: empat kursi lewat satu kode, lihat server-online/src/regu.js.
func buat_regu() -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/regu", {"versi": Mabar.VERSI_REGU}, true)

func gabung_regu(kode: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/regu/join", {"code": kode.strip_edges(), "versi": Mabar.VERSI_REGU}, true)

# ------------------------------------------------------------------ chat: lapor dan blokir
## Laporkan satu pesan chat global atau chat ruang ke pengelola. Server
## menyimpan salinan terbatas waktu dan jumlah untuk moderasi.
func lapor_pesan(id_pesan: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/chat/report", {"messageId": id_pesan}, true)

## Blokir pemain: pesannya disembunyikan dua arah, dia tidak bisa
## gabung ruang kodemu, dan pertemanan serta undangan kalian terputus.
func blokir_pemain(username_lain: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/chat/block",
		{"username": username_lain.strip_edges()}, true)

func buka_blokir(username_lain: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/chat/unblock",
		{"username": username_lain.strip_edges()}, true)

func daftar_blokir() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/chat/blocks", {}, true)

## Aturan chat docs/ATURAN-CHAT.md: server mencatat persetujuan per akun.
## Belum menyetujui versi yang berlaku berarti belum boleh menulis.
func status_aturan_chat() -> Dictionary:
	var gen := _generasi
	var r := await _minta(HTTPClient.METHOD_GET, "/v1/chat/rules", {}, true)
	if r["ok"] and gen == _generasi:
		aturan_chat_versi = int(r["data"].get("version", 0))
		aturan_chat_disetujui = bool(r["data"].get("accepted", false))
	return r

func setujui_aturan_chat() -> Dictionary:
	var gen := _generasi
	if aturan_chat_versi <= 0:
		var st := await status_aturan_chat()
		if not st["ok"] or gen != _generasi:
			return st
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/chat/rules/accept",
		{"version": aturan_chat_versi}, true)
	if gen != _generasi:
		return r
	if r["ok"]:
		aturan_chat_disetujui = true
	elif String(r["error"]) == "aturan_chat_berubah":
		aturan_chat_versi = int(r["data"].get("version", aturan_chat_versi))
		aturan_chat_disetujui = false
	return r

# ------------------------------------------------------------------ teman dan undang ruang
## Daftar teman akun yang masuk: teman beserta status online, undangan
## masuk, dan undangan terkirim. Hanya username, email tidak pernah ada.
func daftar_teman() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/friends", {}, true)

## Undang teman pakai username. Hubungan baru jadi teman sesudah dia
## menerima; sebelum itu statusnya menunggu.
func undang_teman(username_lain: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/friends/request",
		{"username": username_lain.strip_edges()}, true)

func jawab_undangan_teman(username_lain: String, terima: bool) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/friends/respond",
		{"username": username_lain.strip_edges(), "terima": terima}, true)

## Hapus teman, atau batalkan undangan yang belum dijawab.
func hapus_teman(username_lain: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/friends/remove",
		{"username": username_lain.strip_edges()}, true)

## Undang teman online ke ruang kode milikmu. Dia menerima kartu
## undangan di game; kode ruang baru diberikan server sesudah diterima.
func undang_ke_ruang(username_lain: String, kode: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/rooms/invite",
		{"username": username_lain.strip_edges(), "code": kode.strip_edges()}, true)

## Jawab undangan ruang. Bila diterima, jawaban berisi code untuk gabung
## lewat jalur kode yang sama seperti biasa.
func jawab_undangan_ruang(id_undangan: String, terima: bool) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/rooms/invite/respond",
		{"id": id_undangan, "terima": terima}, true)

# ------------------------------------------------------------------ sesi di perangkat
func _kunci_sesi() -> String:
	if kunci_uji != "":
		return kunci_uji
	return (OS.get_unique_id() + "|futsal27-akun-v1").sha256_text()

func _simpan_sesi() -> void:
	if not sudah_masuk():
		return
	var f := FileAccess.open_encrypted_with_pass(berkas_sesi, FileAccess.WRITE, _kunci_sesi())
	if f == null:
		return
	f.store_string(JSON.stringify({"username": username, "token": _token,
		"kedaluwarsa": _kedaluwarsa, "base_version": base_version, "hash": _hash_sinkron}))
	f.close()

func _muat_sesi() -> void:
	if not FileAccess.file_exists(berkas_sesi):
		return
	var f := FileAccess.open_encrypted_with_pass(berkas_sesi, FileAccess.READ, _kunci_sesi())
	if f == null:
		return    # kunci berubah atau berkas rusak: pemain masuk lagi, tidak ada yang bocor
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	username = String(d.get("username", ""))
	_token = String(d.get("token", ""))
	_kedaluwarsa = int(d.get("kedaluwarsa", 0))
	base_version = int(d.get("base_version", -1))
	_hash_sinkron = String(d.get("hash", ""))
	if _kedaluwarsa > 0 and _kedaluwarsa < int(Time.get_unix_time_from_system() * 1000.0):
		_buang_sesi()

## Sesi berganti: permintaan yang masih terbang milik akun lama, jadi
## jawabannya tidak boleh diterapkan ke akun yang sekarang. Bendera
## unggah dan antre coba lagi juga milik sesi lama, direset di sini
## supaya sinkron akun baru tidak terhalang unggahan akun lama.
func _ganti_generasi() -> void:
	_generasi += 1
	_sedang_unggah = false
	_sedang_sinkron_awal = false
	_perlu_sinkron_awal = false
	_kotor_sejak = -1.0
	_hash_dilihat = ""
	_coba_lagi_pada = 0.0
	_poll_t = 0.0

## Save lokal akun yang sedang masuk memakai berkasnya sendiri. Benih
## dari save offline hanya bila yang aktif memang berkas offline:
## progres offline dibawa masuk, progres akun lain tidak pernah.
## Klien tes dengan penampung sendiri tidak menyentuh Data.
func _pakai_save_akun() -> void:
	if ambil_save_lokal.is_valid() or terapkan_save.is_valid():
		return
	Data.pakai_jalur(Data.jalur_akun(username), Data.jalur_aktif == Data.PATH)

func _pasang_sesi(data: Dictionary) -> void:
	_ganti_generasi()
	var u := String(data.get("username", ""))
	if u != username:
		base_version = -1
		_hash_sinkron = ""
	username = u
	gm = bool(data.get("gm", false))
	_pakai_save_akun()
	platform_saya = String(data.get("platform", platform()))
	_token = String(data.get("sessionToken", ""))
	_kedaluwarsa = int(data.get("expiresAt", 0))
	_simpan_sesi()
	keadaan_save = "memeriksa"
	pesan_save = ""
	status_berubah.emit()
	sinkron_awal()

func _buang_sesi() -> void:
	_ganti_generasi()
	gm = false
	username = ""
	platform_saya = ""
	aturan_chat_versi = 0
	aturan_chat_disetujui = false
	_token = ""
	_kedaluwarsa = 0
	base_version = -1
	_hash_sinkron = ""
	keadaan_save = "belum_masuk"
	pesan_save = ""
	if not ambil_save_lokal.is_valid() and not terapkan_save.is_valid() \
			and Data.jalur_aktif != Data.PATH:
		Data.pakai_jalur(Data.PATH)
	if FileAccess.file_exists(berkas_sesi):
		DirAccess.remove_absolute(berkas_sesi)
	status_berubah.emit()

func _sesi_mati() -> void:
	_buang_sesi()
	sesi_berakhir.emit()

# ------------------------------------------------------------------ save awan
## Bentuk kanonis untuk membandingkan save: kunci urut abjad, angka bulat
## ditulis tanpa desimal, supaya save yang sama dari JSON server dan dari
## Data lokal menghasilkan hash yang sama.
static func kanonis(v) -> String:
	match typeof(v):
		TYPE_DICTIONARY:
			var kunci: Array = (v as Dictionary).keys()
			kunci.sort()
			var bagian := PackedStringArray()
			for k in kunci:
				bagian.append(JSON.stringify(String(k)) + ":" + kanonis(v[k]))
			return "{" + ",".join(bagian) + "}"
		TYPE_ARRAY:
			var bagian := PackedStringArray()
			for x in v:
				bagian.append(kanonis(x))
			return "[" + ",".join(bagian) + "]"
		TYPE_FLOAT, TYPE_INT:
			var f := float(v)
			return str(int(f)) if f == floorf(f) and absf(f) < 9007199254740992.0 else str(f)
		TYPE_STRING:
			return JSON.stringify(v)
		TYPE_BOOL:
			return "true" if v else "false"
		TYPE_NIL:
			return "null"
	return JSON.stringify(str(v))

static func hash_save(d: Dictionary) -> String:
	return kanonis(d).sha256_text()

## Ringkasan yang bisa dibandingkan pemain saat memilih save.
static func ringkasan(d: Dictionary) -> Dictionary:
	var bintang_total := 0
	if d.get("bintang") is Dictionary:
		for k in d["bintang"]:
			var mask := int(d["bintang"][k]) & 0b111
			for i in 3:
				bintang_total += int((mask & (1 << i)) != 0)
	var karier: Dictionary = d.get("karier", {}) if d.get("karier") is Dictionary else {}
	var legenda: Dictionary = d.get("legenda", {}) if d.get("legenda") is Dictionary else {}
	return {"level": int(d.get("level", 1)), "koin": int(d.get("koin", 0)),
		"xp": int(d.get("xp", 0)), "tingkat_terbuka": int(d.get("tingkat_terbuka", 1)),
		"juara": (d.get("juara", []) as Array).size() if d.get("juara") is Array else 0,
		"tingkat": int(karier.get("tingkat", 0)), "fase": String(karier.get("fase", "")),
		"bintang": bintang_total, "musim": int(legenda.get("musim", 0)),
		"tim": String((d.get("tim", {}) as Dictionary).get("nama", "")) if d.get("tim") is Dictionary else ""}

## Keputusan sinkron pertama. Bentrok tidak pernah ditanyakan ke pemain:
## "otomatis" diselesaikan diam diam menurut skor progres, seri server.
static func putuskan(hash_lokal: String, hash_server: String, base: int, versi_server: int, hash_sinkron: String) -> String:
	if hash_lokal == hash_server:
		return "sama"
	if base < 0:
		return "otomatis"
	if versi_server == base:
		return "unggah" if hash_lokal != hash_sinkron else "otomatis"
	return "muat" if hash_lokal == hash_sinkron else "otomatis"

## Banding progres untuk bentrok: urutan kepentingan terang terangan,
## bukan satu angka berbobot. Dulu koin tanpa batas bisa mengalahkan
## level yang lebih tinggi (koin 500 ribu > naik satu level), dan musim
## legenda yang banyak bisa mengalahkan tingkat karier. Koin paling
## akhir: mata uang yang bisa dibelanjakan bukan bukti progres.
## Hasil >0 a menang, <0 b menang, 0 seri (server yang dipakai).
static func banding_progres(a: Dictionary, b: Dictionary) -> int:
	var ra := ringkasan(a)
	var rb := ringkasan(b)
	for kunci in ["level", "tingkat_terbuka", "juara", "tingkat", "musim", "bintang", "xp", "koin"]:
		if int(ra[kunci]) != int(rb[kunci]):
			return 1 if int(ra[kunci]) > int(rb[kunci]) else -1
	return 0

## Skor ringkas lama, dipertahankan untuk pemanggil lama; komponennya
## dijepit supaya tidak meluap ke tingkat di atasnya. Keputusan bentrok
## memakai banding_progres, bukan angka ini.
static func skor_progres(d: Dictionary) -> int:
	var r := ringkasan(d)
	return int(r["level"]) * 100000 + mini(int(r["tingkat"]), 9) * 10000 \
		+ mini(int(r["bintang"]), 99) * 100 + mini(int(r["koin"]), 99)

func sinkron_awal() -> void:
	if not sudah_masuk() or server_belum_aktif() or _sedang_unggah \
			or _sedang_sinkron_awal:
		return
	_sedang_sinkron_awal = true
	await _sinkron_awal_jalan()
	_sedang_sinkron_awal = false

func _sinkron_awal_jalan() -> void:
	keadaan_save = "memeriksa"
	pesan_save = ""
	status_berubah.emit()
	var gen := _generasi
	var r := await _minta(HTTPClient.METHOD_GET, "/v1/save", {}, true)
	if gen != _generasi or not sudah_masuk():
		return
	if r["status"] == 401:
		_sesi_mati()
		return
	if not r["ok"]:
		keadaan_save = "gagal"
		pesan_save = pesan_galat(String(r["error"]))
		_perlu_sinkron_awal = true
		_coba_lagi_pada = Time.get_ticks_msec() / 1000.0 + JEDA_COBA_LAGI
		status_berubah.emit()
		return
	if bool(r["data"].get("gm", false)):
		gm = true
		if not ambil_save_lokal.is_valid() and Data.koin != KOIN_GM:
			Data.koin = KOIN_GM
			Data.simpan()
	var versi_server := int(r["data"].get("version", 0))
	var save_server = r["data"].get("save")
	var lokal := _save_lokal()
	if save_server == null or typeof(save_server) != TYPE_DICTIONARY:
		# Server kosong, lokal ada: unggah lokal sebagai versi pertama.
		await _unggah(0)
		return
	var keputusan := putuskan(_hash_lokal(), hash_save(save_server),
		base_version, versi_server, _hash_sinkron)
	match keputusan:
		"sama":
			base_version = versi_server
			_hash_sinkron = _hash_lokal()
			_simpan_sesi()
			_tersinkron("")
		"unggah":
			await _unggah(base_version)
		"muat":
			_pakai_server(save_server, versi_server)
		_:
			await _selesaikan_otomatis(save_server, versi_server)

func _tersinkron(pesan: String) -> void:
	keadaan_save = "tersinkron"
	pesan_save = pesan
	_hash_dilihat = _hash_sinkron
	status_berubah.emit()

func _pakai_server(save_server: Dictionary, versi_server: int) -> void:
	if not _terapkan(save_server.duplicate(true)):
		keadaan_save = "gagal"
		pesan_save = "Save dari server tidak bisa dipakai di versi game ini. Save di HP tidak diubah."
		status_berubah.emit()
		return
	base_version = versi_server
	_hash_sinkron = _hash_lokal()
	_simpan_sesi()
	_tersinkron("")
	save_dimuat.emit()

## Bentrok diselesaikan diam diam: progres lebih tinggi menang, seri server.
## Tanpa modal, tanpa notif pilih save HP atau server.
func _selesaikan_otomatis(save_server: Dictionary, versi_server: int) -> void:
	if banding_progres(_save_lokal(), save_server) > 0:
		await _unggah(versi_server)
	else:
		_pakai_server(save_server, versi_server)

func catat_versi_save(versi: int) -> void:
	if versi > base_version:
		base_version = versi
		_simpan_sesi()

func unggah_sekarang() -> void:
	if sudah_masuk() and not server_belum_aktif() and base_version >= 0 \
			and keadaan_save not in ["memeriksa", "mengunggah"]:
		_unggah(base_version)

## Jeda sebelum percobaan ulang bentrok ke-n: 1, 2, 4, 8 detik.
static func jeda_409(percobaan: int) -> float:
	return minf(pow(2.0, float(maxi(percobaan - 1, 0))), 8.0)

func _unggah(base: int) -> void:
	if _sedang_unggah or not sudah_masuk():
		return
	_sedang_unggah = true
	keadaan_save = "mengunggah"
	pesan_save = ""
	status_berubah.emit()
	var gen := _generasi
	var versi := base
	var percobaan_409 := 0
	while true:
		if not ambil_save_lokal.is_valid():
			Data.simpan()    # isi yang dikirim persis isi yang di-hash
		var lokal := _save_lokal()
		var hash_kirim := _hash_lokal()
		var r := await _minta(HTTPClient.METHOD_PUT, "/v1/save",
			{"baseVersion": versi, "save": lokal}, true)
		if gen != _generasi:
			return    # bendera unggah kini milik sesi baru, jangan disentuh
		if not sudah_masuk():
			_sedang_unggah = false
			return
		if r["ok"]:
			if bool(r["data"].get("gm", false)):
				gm = true
			_sedang_unggah = false
			base_version = int(r["data"].get("version", versi + 1))
			_hash_sinkron = hash_kirim
			_simpan_sesi()
			if _hash_lokal() != hash_kirim:
				keadaan_save = "menunggu"
				pesan_save = ""
				_kotor_sejak = Time.get_ticks_msec() / 1000.0
				_hash_dilihat = _hash_lokal()
				status_berubah.emit()
			else:
				_tersinkron("")
			return
		if r["status"] == 409:
			# Bentrok: perangkat lain menulis duluan. Selesaikan otomatis
			# diam diam, tetapi percobaan ulang berbackoff dan dibatasi:
			# dulu jalur ini berputar tanpa jeda selama server terus 409.
			percobaan_409 += 1
			if percobaan_409 > MAKS_409:
				_sedang_unggah = false
				keadaan_save = "menunggu"
				pesan_save = pesan_galat("save_bentrok")
				_coba_lagi_pada = Time.get_ticks_msec() / 1000.0 + JEDA_COBA_LAGI
				_kotor_sejak = Time.get_ticks_msec() / 1000.0
				_hash_dilihat = hash_kirim
				status_berubah.emit()
				return
			await get_tree().create_timer(jeda_409(percobaan_409) * skala_jeda_409).timeout
			if gen != _generasi:
				return
			var g := await _minta(HTTPClient.METHOD_GET, "/v1/save", {}, true)
			if gen != _generasi:
				return
			if g["ok"] and typeof(g["data"].get("save")) == TYPE_DICTIONARY:
				if banding_progres(_save_lokal(), g["data"]["save"]) > 0:
					versi = int(g["data"].get("version", 0))
					continue
				_sedang_unggah = false
				_pakai_server(g["data"]["save"], int(g["data"].get("version", 0)))
			else:
				_sedang_unggah = false
				keadaan_save = "gagal"
				pesan_save = pesan_galat("save_bentrok")
				_coba_lagi_pada = Time.get_ticks_msec() / 1000.0 + JEDA_COBA_LAGI
				_kotor_sejak = Time.get_ticks_msec() / 1000.0
				_hash_dilihat = hash_kirim
				status_berubah.emit()
			return
		_sedang_unggah = false
		if r["status"] == 401:
			_sesi_mati()
			return
		if r["status"] in [413, 422]:
			keadaan_save = "ditolak"
			pesan_save = pesan_galat(String(r["error"]))
			# batas kenaikan di server longgar sendiri seiring waktu, jadi
			# save yang ditolak dicoba lagi nanti walau isinya tidak berubah
			_tolak_lagi_pada = Time.get_ticks_msec() / 1000.0 + JEDA_TOLAK
			_hash_dilihat = hash_kirim
			status_berubah.emit()
			return
		# Gagal jaringan: save lokal utuh, coba lagi sesudah jeda.
		keadaan_save = "gagal"
		pesan_save = pesan_galat(String(r["error"])) + " Progresmu tetap tersimpan di HP ini."
		_coba_lagi_pada = Time.get_ticks_msec() / 1000.0 + JEDA_COBA_LAGI
		_kotor_sejak = Time.get_ticks_msec() / 1000.0
		_hash_dilihat = hash_kirim
		status_berubah.emit()
		return

# ------------------------------------------------------ menu online lanjutan
## Pengumuman satu sumber dari panel admin web haqstudio.my.id. Game
## hanya membaca endpoint publik web, secret panel tidak pernah ke game.
const WEB := "https://haqstudio.my.id"
## Rakitan Google Play (fitur "play" di export_presets.cfg). Play melarang game memperbarui diri dari
## luar tokonya, jadi di sana semua ajakan update membuka halaman Play Store.
const PLAY := "https://play.google.com/store/apps/details?id=com.ihsanbil.futsalkampung"
static var play_uji := false
static func dari_play() -> bool:
	return play_uji or OS.has_feature("play")
static func tempat_unduh() -> String:
	return "Google Play" if dari_play() else "haqstudio.my.id"
var pengumuman_web := {}
var pengumuman_belum_dibaca := false
var update_web := {}
var wajib_update := false
var ada_update := false

func muat_pengumuman() -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)
	var err := req.request(WEB + "/api/kabar")
	if err != OK:
		req.queue_free()
		return {"ok": false, "data": {}}
	var jawab: Array = await req.request_completed
	req.queue_free()
	if int(jawab[0]) != HTTPRequest.RESULT_SUCCESS or int(jawab[1]) != 200:
		return {"ok": false, "data": {}}
	var data = JSON.parse_string((jawab[3] as PackedByteArray).get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "data": {}}
	var p: Dictionary = data.get("pengumuman", {}) if data.get("pengumuman", {}) is Dictionary else {}
	pengumuman_web = p
	update_web = data.get("update", {}) if data.get("update", {}) is Dictionary else {}
	_segar_update()
	var kunci := kunci_pengumuman(p)
	pengumuman_belum_dibaca = bool(p.get("tampil", false)) and kunci != "" and kunci != _pengumuman_dibaca()
	return {"ok": true, "data": p}

static func kunci_pengumuman(p: Dictionary) -> String:
	if not bool(p.get("tampil", false)):
		return ""
	return String(p.get("judul", "")) + "|" + String(p.get("teks", "")) + "|" + String(p.get("aksi", ""))

func _pengumuman_dibaca() -> String:
	var c := ConfigFile.new()
	if c.load("user://pengumuman.cfg") != OK:
		return ""
	return String(c.get_value("umum", "dibaca", ""))

func tandai_pengumuman_dibaca() -> void:
	var c := ConfigFile.new()
	c.set_value("umum", "dibaca", kunci_pengumuman(pengumuman_web))
	c.save("user://pengumuman.cfg")
	pengumuman_belum_dibaca = false

func riwayat_laga() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/history", {}, true)

func profil_pemain(nama: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/profile/" + nama.uri_encode(), {}, true)

func statistik_saya() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/me/stats", {}, true)

func kotak_hadiah() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/rewards", {}, true)

func _terapkan_saldo(r: Dictionary) -> Dictionary:
	if bool(r.get("ok", false)) and r["data"].has("saldoKoin"):
		Data.koin = int(r["data"]["saldoKoin"])
		catat_versi_save(int(r["data"].get("saveVersion", base_version)))
		Data.simpan()
	return r

func ambil_hadiah(id_hadiah: String) -> Dictionary:
	return _terapkan_saldo(await _minta(HTTPClient.METHOD_POST, "/v1/rewards/claim", {"id": id_hadiah}, true))

func misi_online() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/missions", {}, true)

func ambil_misi(id_misi: String) -> Dictionary:
	return _terapkan_saldo(await _minta(HTTPClient.METHOD_POST, "/v1/missions/claim", {"id": id_misi}, true))

func turnamen_online() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/tournaments", {}, true)

func daftar_turnamen(id_turnamen: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/tournaments/join", {"id": id_turnamen}, true)

func lapor_hasil_turnamen(id_turnamen: String, skor_saya: int, skor_lawan: int) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/tournaments/result",
		{"id": id_turnamen, "skorSaya": skor_saya, "skorLawan": skor_lawan}, true)

func musim_ranked() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/season", {}, true)

func ambil_hadiah_musim() -> Dictionary:
	return _terapkan_saldo(await _minta(HTTPClient.METHOD_POST, "/v1/season/claim", {}, true))

func unduh_data_akun() -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/account/data-export", {}, true)

func ganti_username(nama_baru: String) -> Dictionary:
	var gen := _generasi
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/account/username",
		{"username": nama_baru.strip_edges()}, true)
	if r["ok"] and gen == _generasi:
		username = String(r["data"].get("username", username))
		if not ambil_save_lokal.is_valid() and not terapkan_save.is_valid():
			Data.pindah_jalur(Data.jalur_akun(username))
		_simpan_sesi()
	return r

func lapor_hasil_online(kode: String, skor_saya: int, skor_lawan: int) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/matches/result",
		{"code": kode, "skorSaya": skor_saya, "skorLawan": skor_lawan}, true)


## Versi game satu sumber dari setelan proyek.
func versi_game() -> String:
	return String(ProjectSettings.get_setting("application/config/version", ""))

static func banding_versi(a: String, b: String) -> int:
	var pa := a.split("-")[0].split(".")
	var pb := b.split("-")[0].split(".")
	for i in maxi(pa.size(), pb.size()):
		var na := int(pa[i]) if i < pa.size() else 0
		var nb := int(pb[i]) if i < pb.size() else 0
		if na != nb:
			return -1 if na < nb else 1
	return 0

func _segar_update() -> void:
	# versi di Play menunggu pemeriksaan Google, jadi angkanya dipisah: "update.play" di jawaban web
	var u = update_web.get("play", {}) if dari_play() else update_web
	u = u if u is Dictionary else {}
	var minimum := String(u.get("minimum", ""))
	var terbaru := String(u.get("terbaru", ""))
	wajib_update = minimum != "" and banding_versi(versi_game(), minimum) < 0
	ada_update = terbaru != "" and banding_versi(versi_game(), terbaru) < 0

func tautan_update() -> String:
	if dari_play():
		return PLAY
	var t := String(update_web.get("pc" if platform() == "pc" else "android", ""))
	return t if t.begins_with("https://") else WEB


func event_online() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/events", {}, true)
func ikut_event(id_event: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/events/join", {"id": id_event}, true)
func klaim_event(id_event: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/events/claim", {"id": id_event}, true)

func gacha_online() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/gacha", {}, true)
func komunitas_online() -> Dictionary:
	return await _minta(HTTPClient.METHOD_GET, "/v1/komunitas", {}, true)
func buat_komunitas(nama: String, deskripsi: String, klub_id: String, terbuka: bool) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/komunitas/buat",
		{"nama": nama, "deskripsi": deskripsi, "klubId": klub_id, "terbuka": terbuka}, true)
func gabung_komunitas(id_kom: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/komunitas/gabung", {"id": id_kom}, true)
func keluar_komunitas(id_kom: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/komunitas/keluar", {"id": id_kom}, true)
func papan_komunitas(id_kom: String, isi: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/komunitas/papan", {"id": id_kom, "isi": isi}, true)
func atur_komunitas(id_kom: String, terbuka: bool) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/komunitas/atur",
		{"id": id_kom, "terbuka": terbuka}, true)
func lapor_komunitas(id_kom: String) -> Dictionary:
	return await _minta(HTTPClient.METHOD_POST, "/v1/komunitas/lapor",
		{"id": id_kom, "alasan": "Laporan dari pemain di game"}, true)
var _spin_terakhir := ""
func putar_gacha() -> Dictionary:
	# Id permintaan sama untuk satu ketukan: ulangan sesudah respons
	# hilang mengembalikan hasil yang sama, bukan memotong koin lagi.
	_spin_terakhir = "%d-%d" % [Time.get_ticks_msec(), randi()]
	var r := await _minta(HTTPClient.METHOD_POST, "/v1/gacha/spin",
		{"idPermintaan": _spin_terakhir}, true)
	if not bool(r.get("ok", false)) and String(r.get("error", "")) == "jaringan":
		r = await _minta(HTTPClient.METHOD_POST, "/v1/gacha/spin",
			{"idPermintaan": _spin_terakhir}, true)
	if bool(r.get("ok", false)) and r["data"].has("saldoKoin"):
		Data.koin = int(r["data"]["saldoKoin"])
		catat_versi_save(int(r["data"].get("saveVersion", base_version)))
		Data.simpan()
	return r
