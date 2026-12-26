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
  { id: "c1", kotak: "masuk", dari: "Sistem FUTSAL 27", alamat: "noreply@" + (CFG.DOMAIN || "haqstudio.my.id"),
    judul: "Laporan pengiriman kode verifikasi", tag: "sistem", waktu: "09.41", belum: true,
    ringkas: "Kode verifikasi pemain terkirim dari alamat domain kamu.",
    isi: "Halo IHSAN,\n\nSurat kode verifikasi akun pemain terkirim dari noreply@" + (CFG.DOMAIN || "haqstudio.my.id") + " ke email pribadi pemain itu. Pemain tidak mendapat kotak surat domain.\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
  { id: "c2", kotak: "masuk", dari: "HAQ Studio", alamat: "halo@" + (CFG.DOMAIN || "haqstudio.my.id"),
    judul: "Kotak surat khusus pengelola siap diatur", tag: "sistem", waktu: "Kemarin", belum: true,
    ringkas: "Panel ini hanya untuk kamu, bukan untuk pemain atau pengguna lain.",
    isi: "Halo IHSAN,\n\nHAQ Mail adalah panel pengelola khusus kamu. Alamat domain seperti ihsan@" + (CFG.DOMAIN || "haqstudio.my.id") + " dan halo@" + (CFG.DOMAIN || "haqstudio.my.id") + " hanya milikmu.\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
  { id: "c3", kotak: "masuk", dari: "Cloud Mail", alamat: "sistem@" + (CFG.DOMAIN || "haqstudio.my.id"),
    judul: "Status kotak masuk domain", tag: "sistem", waktu: "Senin", belum: false,
    ringkas: "Surat masuk ke alamat domain kamu tampil di panel pengelola ini.",
    isi: "Halo IHSAN,\n\nSurat yang masuk ke alamat domain kamu dikelola dari panel ini. Akun pemain tetap terpisah dari kotak surat domain.\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
  { id: "c4", kotak: "terkirim", dari: "IHSAN", alamat: "teman@contoh.id",
    judul: "Kabar dari HAQ Studio", tag: "", waktu: "20.15", belum: false,
    ringkas: "Surat keluar dari alamat domain kamu sebagai pengelola.",
    isi: "Halo, ini surat dari HAQ Studio.\n\n[Surat contoh pratinjau, bukan surat sungguhan.]" },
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
      <h1>Panel email khusus IHSAN.</h1>
      <p class="lead">Kotak surat domain ini hanya untuk kamu sebagai pengelola. Pemain tidak mendapat alamat email domain dan tidak bisa masuk panel ini.</p>
      <div class="fitur">
        <div>${ik("surat")}<div><b>Email domain milikmu</b><span>Alamat seperti ihsan@${esc(CFG.DOMAIN || "haqstudio.my.id")} dan halo@${esc(CFG.DOMAIN || "haqstudio.my.id")} menerima dan mengirim dari panel ini.</span></div></div>
        <div>${ik("bola")}<div><b>Pengirim kode pemain</b><span>Pemain daftar game dengan email mereka sendiri. Kode verifikasi dikirim dari noreply@${esc(CFG.DOMAIN || "haqstudio.my.id")}.</span></div></div>
        <div>${ik("perisai")}<div><b>Khusus pengelola</b><span>Tidak ada pendaftaran kotak surat untuk umum. Pembuatan admin pertama hanya sekali, lalu tertutup.</span></div></div>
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
  halamanAkun("Masuk khusus pengelola", "Panel ini hanya untuk IHSAN. Pemain FUTSAL 27 masuk dari game, bukan dari panel email ini.", `
    ${pesan ? `<div class="kabar">${esc(pesan)}</div>` : ""}<div id="galat"></div>
    <form id="form-masuk">
      <label class="isian"><span>Username</span><input type="text" id="username" autocomplete="username" required placeholder="contoh: ihsan"></label>
      ${isianSandi("sandi", "Kata sandi admin")}
      <button class="btn penuh" type="submit">${ik("masuk")} Masuk</button>
    </form>
    <div class="baris-antar"><a href="#lupa">Lupa kata sandi admin?</a><span>Admin belum dibuat? <a href="#buat-admin">Buat admin pertama</a></span></div>
    ${PRATINJAU ? `<div class="baris-antar"><button class="btn garis penuh" id="btn-pratinjau" type="button">${ik("mata")} Lihat pratinjau panel dengan data contoh</button></div>` : ""}
  `);
  pasangLihatSandi();
  const bp = document.getElementById("btn-pratinjau");
  if (bp) bp.onclick = () => {
    simpanSesi({ username: "ihsan", email: "ihsan@" + (CFG.DOMAIN || "haqstudio.my.id"), pratinjau: true });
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

function tampilBuatAdmin() {
  const sudah = CFG.ADMIN_SUDAH_DIBUAT || localStorage.getItem("haqmail-admin-dibuat") === "1";
  if (sudah) {
    halamanAkun("Pembuatan admin tertutup", "Akun admin pertama sudah dibuat. Panel ini khusus IHSAN dan tidak menerima pendaftaran baru.", `
      <div class="kabar">Tidak ada pendaftaran kotak surat untuk umum. Pemain daftar akun game dengan email mereka sendiri dari FUTSAL 27.</div>
      <div class="baris-antar"><a href="#masuk">Kembali masuk khusus pengelola</a></div>
    `);
    return;
  }
  halamanAkun("Buat akun admin pertama", "Hanya IHSAN yang boleh membuat akun ini. Sesudah dibuat, halaman ini tertutup dan tidak ada pendaftaran untuk pengguna lain.", `
    <div id="galat"></div>
    <form id="form-buat-admin">
      <label class="isian"><span>Username admin</span><input type="text" id="username" autocomplete="username" required placeholder="contoh: ihsan">
      <small>Username pengelola panel. Ini bukan akun pemain dan tidak membuat alamat email untuk pemain.</small></label>
      <label class="isian"><span>Email pemulihan IHSAN</span><input type="email" id="email" autocomplete="email" required placeholder="email pemulihan kamu">
      <small>Untuk verifikasi admin dan lupa kata sandi. Kotak surat domain tetap hanya milikmu.</small></label>
      ${isianSandi("sandi", "Kata sandi admin", "8 sampai 64 karakter tanpa spasi, ada huruf dan angka.")}
      <button class="btn penuh hijau" type="submit">${ik("perisai")} Buat admin pertama lalu tutup</button>
    </form>
    <div class="baris-antar"><span>Sudah punya akun admin? <a href="#masuk">Masuk</a></span></div>
  `);
  pasangLihatSandi();
  document.getElementById("form-buat-admin").onsubmit = async (ev) => {
    ev.preventDefault();
    const username = document.getElementById("username").value.trim().toLowerCase();
    const galat = document.getElementById("galat");
    if (!/^[a-z0-9_]{3,20}$/.test(username)) { galat.innerHTML = `<div class="galat">${GALAT.username_tidak_sah}</div>`; return; }
    if (PRATINJAU) {
      localStorage.setItem("haqmail-admin-dibuat", "1");
      location.hash = "#verifikasi/" + encodeURIComponent(username);
      return;
    }
    galat.innerHTML = `<div class="galat">Pembuatan admin pertama harus lewat endpoint admin khusus sekali pakai di server. Endpoint itu belum disambungkan, jadi akun admin belum dibuat dari panel ini.</div>`;
  };
}
function tampilVerifikasi(username) {
  halamanAkun("Verifikasi admin", `Kami mengirim kode enam digit ke email pemulihan admin <b>${esc(username)}</b>. Masukkan kodenya di sini, berlaku 15 menit.`, `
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
      simpanSesi({ username, email: username + "@" + (CFG.DOMAIN || "haqstudio.my.id"), pratinjau: true });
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
  halamanAkun("Lupa kata sandi admin", "Masukkan email pemulihan IHSAN. Kami kirim kode enam digit untuk membuat kata sandi admin baru.", `
    <div id="galat"></div><div id="kabar"></div>
    <form id="form-lupa">
      <label class="isian"><span>Email pemulihan admin</span><input type="email" id="email" autocomplete="email" required placeholder="nama@emailkamu.id"></label>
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
    ["pengaturan", "atur", "Pengaturan admin", ""],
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
        <div class="kartu-akun"><b>IHSAN</b><br>${esc(sesi.email || "ihsan@" + (CFG.DOMAIN || "haqstudio.my.id"))}
          <br><span class="status-cek">${ik("perisai", "kecil")} Khusus pengelola</span></div>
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
    kotak === "masuk" ? "Surat masuk ke alamat domain milikmu, khusus pengelola." : "Surat yang sudah kamu kirim dari alamat domainmu.",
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
  kerangkaPanel("tulis", "Tulis surat", `Dari alamat domain milikmu di ${esc(CFG.DOMAIN || "haqstudio.my.id")}, khusus pengelola.`, `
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
      suratLokal.unshift({ id: "c" + Date.now(), kotak: "terkirim", dari: "IHSAN", alamat: ke,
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
  kerangkaPanel("alamat", "Alamat email saya", "Alamat domain milik IHSAN dan peran alamat pengirim untuk pemain.", `
    <div class="grid2">
      <div class="kotak"><h3>${ik("surat")} Kotak surat khusus IHSAN</h3>
        <p>Surat yang dikirim ke alamat ini masuk ke kotak masuk panel pengelola ini. Hanya kamu yang bisa membukanya.</p>
        <div class="alamat-besar">ihsan@${esc(domain)}</div>
        <div class="alamat-besar" style="margin-top:10px">halo@${esc(domain)}</div>
        <p style="margin-top:10px"><span class="status-cek">${ik("cek", "kecil")} Siap menerima sesudah Cloud Mail aktif</span></p>
      </div>
      <div class="kotak"><h3>${ik("bola")} Pengirim kode untuk pemain</h3>
        <p>Pemain daftar akun game dengan email mereka sendiri. Kode verifikasi dan lupa kata sandi dikirim ke email pribadi pemain dari alamat pengirim ini.</p>
        <div class="alamat-besar">noreply@${esc(domain)}</div>
        <p style="margin-top:10px">Alamat ini alamat pengirim sistem, bukan kotak surat pemain.</p>
      </div>
      <div class="kotak"><h3>${ik("perisai")} Pemain tidak dapat alamat domain</h3>
        <p>Tidak ada pendaftaran kotak surat untuk umum dan tidak ada alamat email domain untuk pemain. Akun game dan database akun tetap satu integrasi, tetapi kotak surat domain hanya milik IHSAN.</p>
      </div>
      <div class="kotak"><h3>${ik("kunci")} Yang tidak pernah tampil</h3>
        <p>Email pribadi pemain tidak tampil ke pemain lain, tidak dipakai promosi, dan ikut terhapus bila akun game dihapus. Kata sandi admin tidak pernah tampil di panel ini.</p>
      </div>
    </div>`, false);
}
function tampilPengaturan() {
  kerangkaPanel("pengaturan", "Pengaturan admin", "Kata sandi admin, sesi pengelola, dan tampilan panel.", `
    <div class="grid2">
      <div class="kotak"><h3>${ik("kunci")} Ganti kata sandi</h3>
        <p>Sesudah diganti, sesi admin di perangkat lain keluar. Ini kata sandi panel pengelola khusus IHSAN.</p>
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
          <div class="saklar"><div><b>Laporan sistem FUTSAL 27</b><small>Laporan pengiriman kode dan kabar sistem tampil di kotak masuk pengelola.</small></div>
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
    toast(e.target.checked ? "Laporan sistem ditampilkan di kotak masuk." : "Laporan sistem disembunyikan dari kotak masuk.");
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
  const halamanAkunDaftar = ["masuk", "buat-admin", "lupa", "verifikasi"];
  if (!halamanAkunDaftar.includes(halaman) && !sesi) { location.hash = "#masuk"; return; }
  if (halaman === "buat-admin" || halaman === "daftar") return tampilBuatAdmin();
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
