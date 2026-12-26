// Konfigurasi panel HAQ Mail khusus IHSAN.
// Panel ini hanya untuk pengelola. Tidak ada pendaftaran kotak surat
// untuk umum dan pemain tidak mendapat alamat email domain.
// API_AKUN kosong berarti mode pratinjau lokal: data contoh, bukan surat
// sungguhan, dan tidak ada akun admin yang dibuat. Sesudah server online
// di-deploy ke Altare, isi alamat HTTPS server akun di sini, contoh
// "https://api.haqstudio.my.id". Panel memakai endpoint masuk admin dan
// pemulihan yang sama dengan server akun, tetapi pembuatan admin pertama
// wajib endpoint admin khusus sekali pakai di server, bukan pendaftaran
// akun pemain.
// ADMIN_SUDAH_DIBUAT diisi true sesudah akun admin pertama IHSAN dibuat,
// halaman pembuatan admin lalu tertutup. Server tetap wajib menolak
// pembuatan admin kedua walaupun nilai ini diubah dari panel.
// API_SURAT adalah alamat API Cloud Mail untuk isi kotak surat IHSAN.
// Kosong berarti kotak surat masih data contoh pratinjau.
window.HAQMAIL = {
  API_AKUN: "",
  API_SURAT: "",
  DOMAIN: "haqstudio.my.id",
  ADMIN_SUDAH_DIBUAT: false,
};
