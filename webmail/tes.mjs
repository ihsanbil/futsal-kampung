// Tes panel HAQ Mail khusus IHSAN tanpa dependensi: berkas ada, panel
// hanya pengelola, tidak ada pendaftaran umum, pemain tidak mendapat
// alamat domain, data contoh ditandai, tidak ada tanda pisah panjang,
// tidak ada rahasia tertanam.
import { readFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const dir = dirname(fileURLToPath(import.meta.url));
const baca = (n) => readFileSync(join(dir, n), "utf8");
let salah = 0;
const cek = (nama, ok) => { console.log((ok ? "OK   " : "GAGAL") + " " + nama); if (!ok) salah++; };

for (const f of ["index.html", "gaya.css", "app.js", "config.js", "haq-ikon.svg", "README.md"])
  cek("berkas " + f, existsSync(join(dir, f)));

const html = baca("index.html"), js = baca("app.js"), cfg = baca("config.js");
const docs = readFileSync(join(dir, "..", "docs", "EMAIL-WEB.md"), "utf8");

for (const halaman of ["masuk", "buat-admin", "lupa", "verifikasi", "kotak", "terkirim", "tulis", "surat", "alamat", "pengaturan"])
  cek("halaman " + halaman, js.includes('"' + halaman + '"') || js.includes("#" + halaman));

for (const ep of ["/v1/auth/login", "/v1/auth/verify", "/v1/auth/forgot",
  "/v1/auth/reset", "/v1/auth/change-pin", "/v1/auth/logout", "/v1/auth/logout-all"])
  cek("endpoint masuk admin " + ep, js.includes(ep));
cek("panel tidak memakai pendaftaran pemain", !js.includes("/v1/auth/register"));
cek("panel khusus IHSAN disebut jelas", js.includes("khusus IHSAN") && js.includes("khusus pengelola"));
cek("tidak ada pendaftaran kotak surat umum", js.includes("Tidak ada pendaftaran kotak surat untuk umum"));
cek("admin pertama sekali lalu tertutup", js.includes("Buat akun admin pertama") && js.includes("Pembuatan admin tertutup"));
cek("pemain daftar game email sendiri", docs.includes("email pribadi mereka") && docs.includes("noreply@haqstudio.my.id"));
cek("alamat domain hanya IHSAN", js.includes("ihsan@") && docs.includes("ihsan@haqstudio.my.id"));
cek("tidak ada contoh alamat pemain domain", !(js + docs).includes("pemain_a") && !(js + docs).includes("pemain_contoh"));

cek("mode pratinjau disebut jujur", js.includes("Mode pratinjau lokal") && js.includes("bukan surat sungguhan"));
cek("data contoh ditandai", js.includes("Contoh") && js.includes("contoh pratinjau"));
cek("API kosong berarti pratinjau", cfg.includes('API_AKUN: ""'));
cek("ikon dipakai", (html.match(/<symbol/g) || []).length >= 15 && js.includes("ik("));
cek("mode gelap ada", js.includes("gelap") && baca("gaya.css").includes('data-tema="gelap"'));
cek("responsif HP ada", baca("gaya.css").includes("@media (max-width:860px)"));
cek("satu database akun game di dokumen", docs.includes("PostgreSQL") && docs.includes("satu integrasi"));
cek("isi surat terpisah diakui jujur", docs.includes("D1") && docs.includes("terpisah secara teknis"));
cek("domain benar", docs.includes("haqstudio.my.id") && !docs.includes("haqstudioid.my.id"));

const semua = html + js + cfg + docs + baca("README.md");
cek("tanpa tanda pisah panjang", !semua.includes("\u2014"));
cek("tanpa rahasia tertanam", !/(SMTP_PASS|ADMIN_TOKEN|kata sandi aplikasi)\s*[:=]\s*["'][^"']+["']/.test(semua));

console.log(salah ? `TES WEBMAIL: GAGAL ${salah}` : "TES WEBMAIL: SELESAI, salah 0");
process.exit(salah ? 1 : 0);
