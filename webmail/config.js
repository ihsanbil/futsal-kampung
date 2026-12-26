// Konfigurasi panel HAQ Mail.
// API_AKUN kosong berarti mode pratinjau lokal: data contoh, bukan surat
// sungguhan, dan tidak ada akun yang dibuat. Sesudah server online
// di-deploy ke Altare, isi alamat HTTPS server akun di sini, contoh
// "https://api.haqstudio.my.id". Panel lalu memakai endpoint akun yang
// sama persis dengan game FUTSAL 27: /v1/auth/register, /v1/auth/login,
// /v1/auth/verify, /v1/auth/forgot, /v1/auth/reset, /v1/me,
// /v1/auth/change-pin, /v1/auth/logout.
// API_SURAT adalah alamat API Cloud Mail untuk isi kotak surat. Kosong
// berarti kotak surat masih data contoh pratinjau.
window.HAQMAIL = {
  API_AKUN: "",
  API_SURAT: "",
  DOMAIN: "haqstudio.my.id",
};
