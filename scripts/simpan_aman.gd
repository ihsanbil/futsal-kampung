extends RefCounted
## Menyimpan berkas supaya tidak hilang total kalau game mati atau HP kehabisan
## baterai di tengah menulis.
##
## Caranya: isi baru ditulis utuh ke berkas ".sementara" lalu diperiksa
## keabsahannya. Berkas utama yang masih baik disalin dulu ke ".cadangan",
## baru berkas sementara diganti namanya menimpa berkas utama. Ganti nama di
## folder yang sama bersifat atomik di Android dan Linux, jadi berkas utama
## selalu berisi simpanan lama yang utuh atau simpanan baru yang utuh, tidak
## pernah setengah-setengah.
##
## Saat memuat, berkas utama yang rusak tidak ditimpa begitu saja: berkas itu
## dipindahkan ke ".rusak" (supaya masih bisa diselamatkan tangan), lalu
## cadangan baik terakhir dipulihkan jadi berkas utama. Kalau cadangan pun
## tidak ada atau ikut rusak, pemanggil memakai keadaan bawaan dan simpanan
## berikutnya menulis berkas utama baru tanpa menyentuh ".rusak".
##
## Keabsahan isi ditentukan pemanggil lewat Callable sah(jalur) -> bool,
## karena formatnya beda-beda (JSON untuk simpanan, ConfigFile untuk
## pengaturan).

static func cadangan(path: String) -> String:
	return path + ".cadangan"

static func sementara(path: String) -> String:
	return path + ".sementara"

static func rusak(path: String) -> String:
	return path + ".rusak"

## Tulis teks ke berkas sementara, lalu pasang jadi berkas utama.
static func tulis_teks(path: String, isi: String, sah: Callable) -> bool:
	var f := FileAccess.open(sementara(path), FileAccess.WRITE)
	if f == null:
		push_warning("Tidak bisa menulis berkas sementara untuk " + path)
		return false
	var tertulis := f.store_string(isi)
	f.flush()
	f.close()
	if not tertulis:
		push_warning("Menulis berkas sementara gagal untuk " + path)
		DirAccess.remove_absolute(sementara(path))
		return false
	return pasang(path, sah)

## Pasang berkas sementara yang sudah ditulis pemanggil jadi berkas utama.
## Berkas utama lama yang masih baik dicadangkan dulu; yang sudah rusak
## diamankan ke ".rusak" supaya tidak tertimpa.
static func pasang(path: String, sah: Callable) -> bool:
	var tmp := sementara(path)
	if not FileAccess.file_exists(tmp) or not sah.call(tmp):
		push_warning("Simpanan sementara tidak sah, berkas lama dipertahankan: " + path)
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		if sah.call(path):
			if not _salin_aman(path, cadangan(path), sah):
				push_warning("Mencadangkan simpanan lama gagal, berkas lama dipertahankan: " + path)
				DirAccess.remove_absolute(tmp)
				return false
		elif not _amankan_rusak(path):
			push_warning("Berkas rusak tidak bisa diamankan, tidak ditimpa: " + path)
			DirAccess.remove_absolute(tmp)
			return false
	if _ganti(tmp, path):
		return true
	# Gagal total. Di jalur cadangan Windows berkas utama bisa ikut hilang
	# sebelum ganti nama; pulihkan dari cadangan supaya simpanan tidak kosong.
	if not FileAccess.file_exists(path) and FileAccess.file_exists(cadangan(path)) and sah.call(cadangan(path)):
		_salin_aman(cadangan(path), path, sah, path + ".pulih")
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	push_warning("Memasang simpanan baru gagal: " + path)
	return false

## Siapkan berkas utama sebelum dibaca pemanggil. true kalau berkas utama ada
## dan sah (termasuk hasil pemulihan dari cadangan atau berkas sementara yang
## sempat tertulis utuh sebelum game mati). false kalau tidak ada simpanan
## yang bisa dipakai; berkas rusak apa pun sudah diamankan ke ".rusak".
static func siapkan(path: String, sah: Callable) -> bool:
	if FileAccess.file_exists(path + ".pulih"):
		DirAccess.remove_absolute(path + ".pulih")
	if FileAccess.file_exists(path):
		if sah.call(path):
			# Berkas sementara sisa simpanan yang tidak selesai: buang, yang
			# berlaku tetap berkas utama.
			if FileAccess.file_exists(sementara(path)):
				DirAccess.remove_absolute(sementara(path))
			# Simpanan dari versi sebelum ada cadangan: buat cadangannya
			# sekarang. Gagal pun tidak apa-apa, berkas utama masih baik.
			if not FileAccess.file_exists(cadangan(path)):
				_salin_aman(path, cadangan(path), sah)
			return true
		push_warning("Berkas simpanan rusak, diamankan dan dicoba pulih dari cadangan: " + path)
		if not _amankan_rusak(path):
			return false
	if FileAccess.file_exists(cadangan(path)):
		if sah.call(cadangan(path)):
			if _salin_aman(cadangan(path), path, sah, path + ".pulih"):
				if FileAccess.file_exists(sementara(path)):
					DirAccess.remove_absolute(sementara(path))
				return true
			push_warning("Menyalin cadangan simpanan gagal: " + path)
		else:
			_amankan_rusak(cadangan(path))
	# Simpanan pertama yang sempat tertulis utuh sebelum game mati, sebelum
	# sempat dipasang jadi berkas utama.
	if FileAccess.file_exists(sementara(path)):
		if sah.call(sementara(path)) and _ganti(sementara(path), path):
			return true
		DirAccess.remove_absolute(sementara(path))
	return false

## Salin berkas lewat berkas sementara dan periksa salinannya, supaya berkas
## tujuan tidak pernah berisi salinan setengah jadi.
static func _salin_aman(dari: String, ke: String, sah: Callable, tmp := "") -> bool:
	if tmp == "":
		tmp = sementara(ke)
	if DirAccess.copy_absolute(dari, tmp) != OK or not sah.call(tmp):
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		return false
	return _ganti(tmp, ke)

## Ganti nama menimpa berkas tujuan. Di Android dan Linux ini atomik.
## Windows menolak rename menimpa berkas yang ada, jadi di sana berkas tujuan
## dihapus dulu; pemanggil sudah memastikan ada cadangan baik sebelum itu.
static func _ganti(dari: String, ke: String) -> bool:
	if DirAccess.rename_absolute(dari, ke) == OK:
		return true
	if not FileAccess.file_exists(ke) or DirAccess.remove_absolute(ke) != OK:
		return false
	return DirAccess.rename_absolute(dari, ke) == OK

## Pindahkan berkas rusak ke nama ".rusak" tanpa menimpa berkas rusak
## sebelumnya, supaya isinya masih bisa diselamatkan tangan.
static func _amankan_rusak(path: String) -> bool:
	var tujuan := rusak(path)
	if FileAccess.file_exists(tujuan):
		var cap := str(int(Time.get_unix_time_from_system()))
		tujuan = rusak(path) + "." + cap
		var n := 1
		while FileAccess.file_exists(tujuan):
			n += 1
			tujuan = rusak(path) + "." + cap + "-" + str(n)
	return DirAccess.rename_absolute(path, tujuan) == OK
