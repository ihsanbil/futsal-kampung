"use strict";
const CFG = window.HAQMAIL || {};
const PRATINJAU = !CFG.API_AKUN;
const app = document.getElementById("app");
const ik = (n, k) => `<svg class="ik ${k || ""}" aria-hidden="true"><use href="#i-${n}"/></svg>`;
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

// Tema terang gelap, pilihan tersimpan di perangkat ini saja.
const temaAwal = localStorage.getItem("haqmail-tema") ||
  (matchMedia("(prefers-color-scheme: dark)").matches ? "gelap" : "terang");
document.documentElement.dataset.tema = temaAwal;
function gantiTema() {
  const t = document.documentElement.dataset.tema === "gelap" ? "terang" : "gelap";
  document.documentElement.dataset.tema = t;
  localStorage.setItem("haqmail-tema", t);
}

let sesi = null;
try { sesi = JSON.parse(sessionStorage.getItem("haqmail-sesi") || "null"); } catch { sesi = null; }
function simpanSesi(s) {
  sesi = s;
  if (s) sessionStorage.setItem("haqmail-sesi", JSON.stringify(s));
  else sessionStorage.removeItem("haqmail-sesi");
}

function toast(pesan) {
  const t = document.getElementById("toast");
  t.textContent = pesan;
  t.classList.add("tampil");
  setTimeout(() => t.classList.remove("tampil"), 3400);
}

// Data contoh pratinjau lokal. Bukan surat sungguhan, ditandai contoh.
const CONTOH = [
  { id: "c1", kotak: "masuk", dari: "FUTSAL 27", alamat: "noreply@" + (CFG.DOMAIN || "haqstudio.my.id"),
    judul: "Kode verifikasi akun kamu", tag: "game", waktu: "09.41", belum: true,
    ringkas: "Kode enam digit untuk mengaktifkan akun game dan email kamu.",
    isi: "Halo pemain,\n\nKode verifikasi akun FUTSAL 27 kamu adalah 123456. Kode ini berlaku 15 menit dan hanya bisa dipakai sekali.\n\nJangan berikan kode ini ke siapa pun, termasuk yang mengaku dari HAQ Studio.\n\nSalam,\nTim HAQ Studio\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
  { id: "c2", kotak: "masuk", dari: "HAQ Studio", alamat: "halo@" + (CFG.DOMAIN || "haqstudio.my.id"),
    judul: "Selamat datang di HAQ Mail", tag: "sistem", waktu: "Kemarin", belum: true,
    ringkas: "Satu akun untuk web, email, dan game. Ini cara memulainya.",
    isi: "Selamat datang di HAQ Mail.\n\nAkun yang kamu pakai masuk di sini adalah akun yang sama dengan akun FUTSAL 27 kamu. Save karier, teman, dan peringkat ranked tersimpan di akun yang sama.\n\nAlamat email domain kamu tampil di menu Alamat email saya.\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
  { id: "c3", kotak: "masuk", dari: "FUTSAL 27", alamat: "noreply@" + (CFG.DOMAIN || "haqstudio.my.id"),
    judul: "Peringkat ranked minggu ini", tag: "game", waktu: "Senin", belum: false,
    ringkas: "Poin ranked HP kamu naik. Lihat tingkatmu sekarang.",
    isi: "Halo pemain,\n\nPoin ranked kamu di HP naik minggu ini. Ranked PC dan ranked HP tetap terpisah supaya adil.\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
  { id: "c4", kotak: "terkirim", dari: "Kamu", alamat: "teman@contoh.id",
    judul: "Kode ruang seru-seruan malam ini", tag: "", waktu: "20.15", belum: false,
    ringkas: "Masuk ruang kode ini ya, kita main santai lintas HP dan PC.",
    isi: "Masuk ruang kode ini ya, kita main seru-seruan santai. PC dan HP boleh bareng di mode ini, tidak ada poin yang berubah.\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
];
let suratLokal = JSON.parse(localStorage.getItem("haqmail-contoh") || "null") || CONTOH;
function simpanContoh() { localStorage.setItem("haqmail-contoh", JSON.stringify(suratLokal)); }

async function apiAkun(jalur, badan, metode) {
  const r = await fetch(CFG.API_AKUN.replace(/\/$/, "") + jalur, {
    method: metode || "POST",
    headers: { "Content-Type": "application/json",
      ...(sesi && sesi.token ? { Authorization: "Bearer " + sesi.token } : {}) },
    body: badan === undefined ? undefined : JSON.stringify(badan),
  });
  const data = await r.json().catch(() => ({}));
  if (!r.ok) throw Object.assign(new Error(data.error || "galat"), { status: r.status, data });
  return data;
}
const GALAT = {
  username_atau_pin_salah: "Username atau kata sandi salah. Coba periksa lagi.",
  email_belum_terverifikasi: "Email kamu belum terverifikasi. Masukkan kode enam digit yang dikirim ke email kamu.",
  username_tidak_sah: "Username 3 sampai 20 karakter, hanya huruf kecil, angka, dan garis bawah.",
  email_tidak_sah: "Alamat emailnya belum benar. Periksa lagi ya.",
  pin_tidak_sah: "Kata sandi 8 sampai 64 karakter tanpa spasi, ada huruf dan angka. Atau PIN 6 sampai 12 digit yang tidak berurutan.",
  username_atau_email_sudah_dipakai: "Username atau email itu sudah dipakai. Coba yang lain, atau masuk bila itu akunmu.",
  kode_tidak_sah: "Kodenya salah atau sudah kedaluwarsa. Minta kode baru lalu coba lagi.",
  pin_salah: "Kata sandi lama salah.",
};
const pesanGalat = (e) => e.status === 429
  ? "Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi."
  : (GALAT[e.message] || "Ada gangguan. Periksa koneksi lalu coba lagi.");

const bilahPratinjau = () => PRATINJAU
  ? `<div class="pratinjau">${ik("mata", "kecil")} Mode pratinjau lokal. Data contoh, server akun belum di-deploy, belum ada surat sungguhan.</div>` : "";

function halamanAkun(judul, sub, isi) {
  app.innerHTML = bilahPratinjau() + `
  <div class="akun-wrap">
    <section class="akun-kiri">
      <div class="merek"><img src="haq-ikon.svg" alt="HAQ Studio"><div class="nama">HAQ Mail<small>email ${esc(CFG.DOMAIN || "haqstudio.my.id")}</small></div></div>
      <h1>Satu akun untuk email dan FUTSAL 27.</h1>
      <p class="lead">Daftar sekali, dipakai di mana mana. Kotak surat domain sendiri, save game, teman, dan peringkat ranked tersimpan di akun yang sama.</p>
      <div class="fitur">
        <div>${ik("surat")}<div><b>Email domain sendiri</b><span>Alamat ${esc(CFG.DOMAIN || "haqstudio.my.id")} yang kamu kelola sendiri, menerima dan mengirim.</span></div></div>
        <div>${ik("bola")}<div><b>Nyambung ke game</b><span>Akun yang sama untuk masuk FUTSAL 27, save awan, dan ranked sesama platform.</span></div></div>
        <div>${ik("perisai")}<div><b>Aman dan jelas</b><span>Email wajib terverifikasi, kata sandi tidak pernah tampil, percobaan masuk dibatasi.</span></div></div>
      </div>
    </section>
    <section class="akun-kanan"><div class="kartu">
      <h2>${judul}</h2><p class="sub">${sub}</p>${isi}
    </div></section>
  </div>`;
}

function isianSandi(id, label, bantuan) {
  return `<label class="isian"><span>${label}</span>
    <div class="sandi-wrap"><input type="password" id="${id}" autocomplete="current-password" required>
    <button type="button" data-lihat="${id}" aria-label="Lihat kata sandi">${ik("mata")}</button></div>
    ${bantuan ? `<small>${bantuan}</small>` : ""}</label>`;
}
function pasangLihatSandi() {
  document.querySelectorAll("[data-lihat]").forEach((b) => b.onclick = () => {
    const i = document.getElementById(b.dataset.lihat);
    i.type = i.type === "password" ? "text" : "password";
  });
}

function tampilMasuk(pesan) {
  halamanAkun("Selamat datang lagi", "Masuk dengan akun HAQ Studio kamu. Akun yang sama dengan akun game FUTSAL 27.", `
    ${pesan ? `<div class="kabar">${esc(pesan)}</div>` : ""}<div id="galat"></div>
    <form id="form-masuk">
      <label class="isian"><span>Username</span><input type="text" id="username" autocomplete="username" required placeholder="contoh: pemain_a"></label>
      ${isianSandi("sandi", "Kata sandi atau PIN")}
      <button class="btn penuh" type="submit">${ik("masuk")} Masuk</button>
    </form>
    <div class="baris-antar"><a href="#lupa">Lupa kata sandi?</a><span>Belum punya akun? <a href="#daftar">Daftar</a></span></div>
    ${PRATINJAU ? `<div class="baris-antar"><button class="btn garis penuh" id="btn-pratinjau" type="button">${ik("mata")} Lihat pratinjau panel dengan data contoh</button></div>` : ""}
  `);
  pasangLihatSandi();
  const bp = document.getElementById("btn-pratinjau");
  if (bp) bp.onclick = () => {
    simpanSesi({ username: "pemain_contoh", email: "pemain@contoh.id", pratinjau: true });
    location.hash = "#kotak";
  };
  document.getElementById("form-masuk").onsubmit = async (ev) => {
    ev.preventDefault();
    const username = document.getElementById("username").value.trim().toLowerCase();
    const pin = document.getElementById("sandi").value;
    const galat = document.getElementById("galat");
    if (PRATINJAU) {
      galat.innerHTML = `<div class="galat">Server akun belum di-deploy, jadi masuk sungguhan belum bisa. Pakai tombol pratinjau di bawah untuk melihat panelnya.</div>`;
      return;
    }
    try {
      const d = await apiAkun("/v1/auth/login", { username, pin, platform: "web" });
      simpanSesi({ username: d.username, token: d.sessionToken });
      location.hash = "#kotak";
    } catch (e) {
      if (e.message === "email_belum_terverifikasi") { location.hash = "#verifikasi/" + encodeURIComponent(username); return; }
      galat.innerHTML = `<div class="galat">${esc(pesanGalat(e))}</div>`;
    }
  };
}

function tampilDaftar() {
  halamanAkun("Buat akun HAQ Studio", "Satu akun untuk email domain, web, dan game FUTSAL 27. Email kamu wajib asli, kami kirim kode verifikasi ke sana.", `
    <div id="galat"></div>
    <form id="form-daftar">
      <label class="isian"><span>Username</span><input type="text" id="username" autocomplete="username" required placeholder="contoh: pemain_a">
      <small>3 sampai 20 karakter, huruf kecil, angka, garis bawah. Ini nama tampilmu di game dan chat.</small></label>
      <label class="isian"><span>Email asli kamu</span><input type="email" id="email" autocomplete="email" required placeholder="nama@emailkamu.id">
      <small>Untuk kode verifikasi dan lupa kata sandi. Tidak tampil ke pemain lain, tidak untuk promosi.</small></label>
      ${isianSandi("sandi", "Kata sandi", "8 sampai 64 karakter tanpa spasi, ada huruf dan angka.")}
      <button class="btn penuh hijau" type="submit">${ik("cek")} Daftar dan kirim kode</button>
    </form>
    <div class="baris-antar"><span>Sudah punya akun? <a href="#masuk">Masuk</a></span></div>
  `);
  pasangLihatSandi();
  document.getElementById("form-daftar").onsubmit = async (ev) => {
    ev.preventDefault();
    const username = document.getElementById("username").value.trim().toLowerCase();
    const email = document.getElementById("email").value.trim();
    const pin = document.getElementById("sandi").value;
    const galat = document.getElementById("galat");
    if (!/^[a-z0-9_]{3,20}$/.test(username)) { galat.innerHTML = `<div class="galat">${GALAT.username_tidak_sah}</div>`; return; }
    if (PRATINJAU) { location.hash = "#verifikasi/" + encodeURIComponent(username); return; }
    try {
      await apiAkun("/v1/auth/register", { username, email, pin });
      location.hash = "#verifikasi/" + encodeURIComponent(username);
    } catch (e) { galat.innerHTML = `<div class="galat">${esc(pesanGalat(e))}</div>`; }
  };
}

function tampilVerifikasi(username) {
  halamanAkun("Periksa email kamu", `Kami mengirim kode enam digit ke email akun <b>${esc(username)}</b>. Masukkan kodenya di sini, berlaku 15 menit.`, `
    ${PRATINJAU ? `<div class="kabar">Mode pratinjau: tidak ada surat yang dikirim. Ketik enam digit apa saja untuk melihat panelnya.</div>` : ""}
    <div id="galat"></div>
    <form id="form-verifikasi">
      <label class="isian"><span>Kode verifikasi</span><input type="text" id="kode" class="kode-isi" inputmode="numeric" autocomplete="one-time-code" maxlength="6" required placeholder="------"></label>
      <button class="btn penuh" type="submit">${ik("perisai")} Verifikasi dan masuk</button>
    </form>
    <div class="baris-antar"><button class="btn garis" id="btn-kirim-ulang" type="button">${ik("kirim")} Kirim ulang kode</button><a href="#masuk">Kembali masuk</a></div>
  `);
  document.getElementById("btn-kirim-ulang").onclick = async () => {
    if (!PRATINJAU) { try { await apiAkun("/v1/auth/resend-verification", { username }); } catch {} }
    toast("Kalau akunnya ada, kode baru sudah dikirim. Periksa juga folder spam.");
  };
  document.getElementById("form-verifikasi").onsubmit = async (ev) => {
    ev.preventDefault();
    const code = document.getElementById("kode").value.trim();
    const galat = document.getElementById("galat");
    if (!/^\d{6}$/.test(code)) { galat.innerHTML = `<div class="galat">Kodenya enam digit angka.</div>`; return; }
    if (PRATINJAU) {
      simpanSesi({ username, email: username + "@contoh.id", pratinjau: true });
      location.hash = "#kotak"; return;
    }
    try {
      const d = await apiAkun("/v1/auth/verify", { username, code, platform: "web" });
      simpanSesi({ username: d.username, token: d.sessionToken });
      location.hash = "#kotak";
    } catch (e) { galat.innerHTML = `<div class="galat">${esc(pesanGalat(e))}</div>`; }
  };
}

function tampilLupa() {
  halamanAkun("Lupa kata sandi", "Masukkan email yang terdaftar. Kami kirim kode enam digit untuk membuat kata sandi baru.", `
    <div id="galat"></div><div id="kabar"></div>
    <form id="form-lupa">
      <label class="isian"><span>Email terdaftar</span><input type="email" id="email" autocomplete="email" required placeholder="nama@emailkamu.id"></label>
      <button class="btn penuh" type="submit">${ik("kirim")} Kirim kode pemulihan</button>
    </form>
    <form id="form-reset" hidden>
      <label class="isian"><span>Kode dari email</span><input type="text" id="kode" class="kode-isi" inputmode="numeric" maxlength="6" required placeholder="------"></label>
      ${isianSandi("sandi-baru", "Kata sandi baru", "8 sampai 64 karakter tanpa spasi, ada huruf dan angka. Sesi lama di semua perangkat akan keluar.")}
      <button class="btn penuh hijau" type="submit">${ik("kunci")} Simpan kata sandi baru</button>
    </form>
    <div class="baris-antar"><a href="#masuk">Kembali masuk</a></div>
  `);
  pasangLihatSandi();
  document.getElementById("form-lupa").onsubmit = async (ev) => {
    ev.preventDefault();
    const email = document.getElementById("email").value.trim();
    if (!PRATINJAU) { try { await apiAkun("/v1/auth/forgot", { email }); } catch {} }
    document.getElementById("kabar").innerHTML =
      `<div class="kabar">Kalau email itu terdaftar, kode pemulihan sudah dikirim. Periksa juga folder spam.${PRATINJAU ? " Mode pratinjau, tidak ada surat sungguhan." : ""}</div>`;
    document.getElementById("form-reset").hidden = false;
    document.getElementById("form-reset").dataset.email = email;
  };
  document.getElementById("form-reset").onsubmit = async (ev) => {
    ev.preventDefault();
    const email = ev.target.dataset.email;
    const code = document.getElementById("kode").value.trim();
    const newPin = document.getElementById("sandi-baru").value;
    const galat = document.getElementById("galat");
    if (PRATINJAU) { location.hash = "#masuk"; toast("Pratinjau selesai. Kata sandi sungguhan tidak diubah."); return; }
    try {
      const d = await apiAkun("/v1/auth/reset", { email, code, newPin, platform: "web" });
      simpanSesi({ username: d.username, token: d.sessionToken });
      location.hash = "#kotak";
    } catch (e) { galat.innerHTML = `<div class="galat">${esc(pesanGalat(e))}</div>`; }
  };
}

const WARNA = ["#2563eb", "#0e9f6e", "#d97706", "#7c3aed", "#db2777", "#0891b2"];
const warnaDari = (nama) => WARNA[[...nama].reduce((a, c) => a + c.charCodeAt(0), 0) % WARNA.length];
const inisial = (nama) => nama.trim().split(/\s+/).slice(0, 2).map((w) => w[0]).join("").toUpperCase();

function kerangkaPanel(aktif, judul, sub, isi, adaCari) {
  const belum = suratLokal.filter((s) => s.kotak === "masuk" && s.belum).length;
  const menu = [
    ["kotak", "surat", "Kotak masuk", belum || ""],
    ["terkirim", "kirim", "Surat terkirim", ""],
    ["alamat", "alamat", "Alamat email saya", ""],
    ["pengaturan", "atur", "Pengaturan akun", ""],
  ];
  app.innerHTML = bilahPratinjau() + `
  <div class="panel">
    <aside class="samping">
      <div class="merek"><img src="haq-ikon.svg" alt="HAQ Studio"><div class="nama">HAQ Mail<small>${esc(CFG.DOMAIN || "haqstudio.my.id")}</small></div></div>
      <button class="btn btn-tulis" id="btn-tulis">${ik("tulis")} Tulis surat</button>
      <nav class="menu">${menu.map(([r, i, t, l]) =>
        `<a href="#${r}" class="${aktif === r ? "aktif" : ""}">${ik(i)} ${t}${l ? `<span class="lencana">${l}</span>` : ""}</a>`).join("")}
      </nav>
      <div class="bawah">
        <div class="kartu-akun"><b>${esc(sesi.username)}</b><br>${esc(sesi.email || sesi.username + "@" + (CFG.DOMAIN || "haqstudio.my.id"))}
          <br><span class="status-cek">${ik("cek", "kecil")} Email game terverifikasi</span></div>
        <button class="btn garis" id="btn-keluar" style="color:#fff;border-color:rgba(255,255,255,.35)">${ik("keluar")} Keluar</button>
      </div>
    </aside>
    <main class="isi">
      <div class="atas"><div><h2>${judul}</h2><div class="sub">${sub}</div></div>
        ${adaCari ? `<label class="cari">${ik("cari")}<input type="text" id="cari" placeholder="Cari surat, pengirim, atau isi"></label>` : ""}
        <button class="ikon-btn" id="btn-tema" aria-label="Ganti terang gelap" title="Terang atau gelap">${ik("bulan")}</button>
      </div>
      ${isi}
    </main>
  </div>`;
  document.getElementById("btn-tulis").onclick = () => location.hash = "#tulis";
  document.getElementById("btn-tema").onclick = gantiTema;
  document.getElementById("btn-keluar").onclick = async () => {
    if (!PRATINJAU && sesi.token) { try { await apiAkun("/v1/auth/logout", {}); } catch {} }
    simpanSesi(null);
    location.hash = "#masuk";
  };
}

function barisSurat(s) {
  return `<a class="surat-baris ${s.belum ? "belum-dibaca" : ""}" href="#surat/${s.id}">
    <span class="avatar" style="background:${warnaDari(s.dari)}">${esc(inisial(s.dari))}</span>
    <span class="dari">${s.belum ? '<span class="titik"></span>' : ""}${esc(s.dari)}<small>${esc(s.alamat)}</small></span>
    <span class="judul-surat"><b>${esc(s.judul)}</b>${s.tag ? `<span class="tag ${s.tag}">${s.tag === "game" ? "FUTSAL 27" : "Sistem"}</span>` : ""}${PRATINJAU ? `<span class="tag contoh">Contoh</span>` : ""} <span>${esc(s.ringkas)}</span></span>
    <span class="waktu">${esc(s.waktu)}</span></a>`;
}

function tampilKotak(kotak) {
  const daftar = suratLokal.filter((s) => s.kotak === kotak);
  kerangkaPanel(kotak, kotak === "masuk" ? "Kotak masuk" : "Surat terkirim",
    kotak === "masuk" ? "Surat untuk alamat domain kamu dan kabar FUTSAL 27." : "Surat yang sudah kamu kirim dari panel ini.",
    `<div class="daftar" id="daftar">${daftar.length ? daftar.map(barisSurat).join("") :
      `<div class="kosong">${ik("surat")}<b>Belum ada surat</b>Surat yang masuk akan tampil di sini.</div>`}</div>`, true);
  const cari = document.getElementById("cari");
  cari.oninput = () => {
    const q = cari.value.toLowerCase();
    const hasil = daftar.filter((s) => (s.dari + s.alamat + s.judul + s.isi).toLowerCase().includes(q));
    document.getElementById("daftar").innerHTML = hasil.length ? hasil.map(barisSurat).join("") :
      `<div class="kosong">${ik("cari")}<b>Tidak ketemu</b>Coba kata lain.</div>`;
  };
}

function tampilSurat(id) {
  const s = suratLokal.find((x) => x.id === id);
  if (!s) { location.hash = "#kotak"; return; }
  if (s.belum) { s.belum = false; simpanContoh(); }
  kerangkaPanel(s.kotak, "Isi surat", PRATINJAU ? "Surat contoh pratinjau lokal." : "Surat dari kotak domain kamu.", `
    <div class="lembar">
      <button class="btn garis" id="btn-kembali">${ik("kembali")} Kembali</button>
      <h3 style="margin-top:18px">${esc(s.judul)}${s.tag ? `<span class="tag ${s.tag}">${s.tag === "game" ? "FUTSAL 27" : "Sistem"}</span>` : ""}</h3>
      <div class="kepala-surat">
        <span class="avatar" style="background:${warnaDari(s.dari)}">${esc(inisial(s.dari))}</span>
        <div class="siapa"><b>${esc(s.dari)}</b><small>${esc(s.alamat)} · ${esc(s.waktu)}</small></div>
      </div>
      <div class="isi-surat">${esc(s.isi)}</div>
      <div class="aksi-surat">
        <button class="btn" id="btn-balas">${ik("balas")} Balas</button>
        <button class="btn merah" id="btn-hapus">${ik("sampah")} Hapus</button>
      </div>
    </div>`, false);
  document.getElementById("btn-kembali").onclick = () => history.back();
  document.getElementById("btn-balas").onclick = () => {
    sessionStorage.setItem("haqmail-draf", JSON.stringify({ ke: s.alamat, judul: "Balas: " + s.judul }));
    location.hash = "#tulis";
  };
  document.getElementById("btn-hapus").onclick = () => {
    suratLokal = suratLokal.filter((x) => x.id !== s.id);
    simpanContoh();
    toast(PRATINJAU ? "Surat contoh dihapus dari pratinjau ini." : "Surat dihapus.");
    location.hash = "#" + s.kotak;
  };
}

function tampilTulis() {
  const draf = JSON.parse(sessionStorage.getItem("haqmail-draf") || "{}");
  sessionStorage.removeItem("haqmail-draf");
  kerangkaPanel("tulis", "Tulis surat", `Dari alamat domain kamu di ${esc(CFG.DOMAIN || "haqstudio.my.id")}.`, `
    <div class="lembar"><div id="galat"></div>
    <form id="form-tulis">
      <label class="isian"><span>Kepada</span><input type="email" id="ke" required placeholder="nama@alamat.id" value="${esc(draf.ke || "")}"></label>
      <label class="isian"><span>Judul</span><input type="text" id="judul" required maxlength="150" placeholder="Judul surat" value="${esc(draf.judul || "")}"></label>
      <label class="isian"><span>Isi surat</span><textarea id="isi" rows="10" required placeholder="Tulis suratmu di sini."></textarea></label>
      <div class="aksi-surat" style="margin-top:4px">
        <button class="btn hijau" type="submit">${ik("kirim")} Kirim surat</button>
        <a class="btn garis" href="#kotak">Batal</a>
      </div>
    </form></div>`, false);
  document.getElementById("form-tulis").onsubmit = (ev) => {
    ev.preventDefault();
    const ke = document.getElementById("ke").value.trim();
    const judul = document.getElementById("judul").value.trim();
    const isi = document.getElementById("isi").value.trim();
    if (!CFG.API_SURAT) {
      suratLokal.unshift({ id: "c" + Date.now(), kotak: "terkirim", dari: "Kamu", alamat: ke,
        judul, tag: "", waktu: "Baru saja", belum: false, ringkas: isi.slice(0, 90),
        isi: isi + "\n\n[Surat contoh pratinjau, belum terkirim sungguhan.]" });
      simpanContoh();
      toast("Mode pratinjau: surat disimpan sebagai contoh, belum terkirim sungguhan.");
      location.hash = "#terkirim";
      return;
    }
    document.getElementById("galat").innerHTML =
      `<div class="galat">API surat Cloud Mail belum disambungkan ke panel ini. Surat belum terkirim.</div>`;
  };
}

function tampilAlamat() {
  const domain = CFG.DOMAIN || "haqstudio.my.id";
  kerangkaPanel("alamat", "Alamat email saya", "Alamat domain kamu dan status verifikasi email game.", `
    <div class="grid2">
      <div class="kotak"><h3>${ik("surat")} Alamat domain kamu</h3>
        <p>Surat yang dikirim ke alamat ini masuk ke kotak masuk panel ini.</p>
        <div class="alamat-besar">${esc(sesi.username)}@${esc(domain)}</div>
        <p style="margin-top:10px"><span class="status-cek">${ik("cek", "kecil")} Siap menerima sesudah Cloud Mail aktif</span></p>
      </div>
      <div class="kotak"><h3>${ik("bola")} Email akun game</h3>
        <p>Email yang kamu pakai daftar akun FUTSAL 27. Kode verifikasi dan lupa kata sandi dikirim ke sini.</p>
        <div class="alamat-besar">${esc(sesi.email || "tersimpan di server akun")}</div>
        <p style="margin-top:10px"><span class="status-cek">${ik("cek", "kecil")} Terverifikasi</span></p>
      </div>
      <div class="kotak"><h3>${ik("piala")} Satu akun, semua nyambung</h3>
        <p>Username <b>${esc(sesi.username)}</b> yang sama dipakai di panel email ini, di web, dan di game. Save awan, teman, chat tersaring, dan poin ranked sesama platform tersimpan di akun yang sama.</p>
      </div>
      <div class="kotak"><h3>${ik("perisai")} Yang tidak pernah tampil</h3>
        <p>Email daftar kamu tidak tampil ke pemain lain, tidak dipakai promosi, dan ikut terhapus bila akun dihapus. Kata sandi tidak pernah tampil di panel ini.</p>
      </div>
    </div>`, false);
}

function tampilPengaturan() {
  kerangkaPanel("pengaturan", "Pengaturan akun", "Kata sandi, sesi, dan tampilan panel.", `
    <div class="grid2">
      <div class="kotak"><h3>${ik("kunci")} Ganti kata sandi</h3>
        <p>Sesudah diganti, sesi di perangkat lain keluar. Akun game memakai kata sandi yang sama.</p>
        <div id="galat"></div>
        <form id="form-ganti">
          ${isianSandi("sandi-lama", "Kata sandi lama")}
          ${isianSandi("sandi-baru", "Kata sandi baru", "8 sampai 64 karakter tanpa spasi, ada huruf dan angka.")}
          <button class="btn penuh" type="submit">${ik("cek")} Simpan kata sandi baru</button>
        </form>
      </div>
      <div>
        <div class="kotak" style="margin-bottom:18px"><h3>${ik("mata")} Tampilan</h3>
          <div class="saklar"><div><b>Mode gelap</b><small>Nyaman di malam hari, pilihan tersimpan di perangkat ini.</small></div>
          <input type="checkbox" class="saklar-cek" id="cek-tema" ${document.documentElement.dataset.tema === "gelap" ? "checked" : ""}></div>
          <div class="saklar"><div><b>Kabar FUTSAL 27 di kotak masuk</b><small>Kode verifikasi dan kabar penting game tampil sebagai surat.</small></div>
          <input type="checkbox" class="saklar-cek" id="cek-kabar" checked></div>
        </div>
        <div class="kotak"><h3>${ik("orang")} Sesi dan keamanan</h3>
          <p>Sesi panel ini berlaku terbatas dan bisa dicabut. Keluar dari semua perangkat bila kamu merasa akun dipakai orang lain.</p>
          <button class="btn merah penuh" id="btn-keluar-semua">${ik("keluar")} Keluar dari semua perangkat</button>
        </div>
      </div>
    </div>`, false);
  pasangLihatSandi();
  document.getElementById("cek-tema").onchange = gantiTema;
  document.getElementById("cek-kabar").onchange = (e) =>
    toast(e.target.checked ? "Kabar game ditampilkan di kotak masuk." : "Kabar game disembunyikan dari kotak masuk.");
  document.getElementById("btn-keluar-semua").onclick = async () => {
    if (!PRATINJAU && sesi.token) { try { await apiAkun("/v1/auth/logout-all", {}); } catch {} }
    simpanSesi(null);
    location.hash = "#masuk";
    toast("Semua sesi keluar. Masuk lagi untuk melanjutkan.");
  };
  document.getElementById("form-ganti").onsubmit = async (ev) => {
    ev.preventDefault();
    const oldPin = document.getElementById("sandi-lama").value;
    const newPin = document.getElementById("sandi-baru").value;
    const galat = document.getElementById("galat");
    if (PRATINJAU) { toast("Mode pratinjau: kata sandi sungguhan tidak diubah."); return; }
    try {
      await apiAkun("/v1/auth/change-pin", { oldPin, newPin });
      toast("Kata sandi diganti. Sesi perangkat lain sudah keluar.");
      ev.target.reset();
    } catch (e) { galat.innerHTML = `<div class="galat">${esc(pesanGalat(e))}</div>`; }
  };
}

function rute() {
  const h = (location.hash || "#masuk").slice(1);
  const [halaman, arg] = h.split("/");
  const halamanAkunDaftar = ["masuk", "daftar", "lupa", "verifikasi"];
  if (!halamanAkunDaftar.includes(halaman) && !sesi) { location.hash = "#masuk"; return; }
  if (halaman === "daftar") return tampilDaftar();
  if (halaman === "lupa") return tampilLupa();
  if (halaman === "verifikasi") return tampilVerifikasi(decodeURIComponent(arg || ""));
  if (halaman === "kotak") return tampilKotak("masuk");
  if (halaman === "terkirim") return tampilKotak("terkirim");
  if (halaman === "tulis") return tampilTulis();
  if (halaman === "surat") return tampilSurat(arg);
  if (halaman === "alamat") return tampilAlamat();
  if (halaman === "pengaturan") return tampilPengaturan();
  return tampilMasuk();
}
addEventListener("hashchange", rute);
rute();
