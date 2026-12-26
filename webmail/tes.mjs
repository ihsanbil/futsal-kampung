// Tes panel HAQ Mail tanpa dependensi: berkas ada, halaman dan endpoint
// akun yang sama dengan game disebut, data contoh ditandai, tidak ada
// tanda pisah panjang, tidak ada rahasia tertanam.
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

for (const halaman of ["masuk", "daftar", "lupa", "verifikasi", "kotak", "terkirim", "tulis", "surat", "alamat", "pengaturan"])
  cek("halaman " + halaman, js.includes('"' + halaman + '"') || js.includes("#" + halaman));

for (const ep of ["/v1/auth/register", "/v1/auth/login", "/v1/auth/verify", "/v1/auth/forgot",
  "/v1/auth/reset", "/v1/auth/change-pin", "/v1/auth/logout", "/v1/auth/logout-all"])
  cek("endpoint akun sama dengan game " + ep, js.includes(ep));

cek("mode pratinjau disebut jujur", js.includes("Mode pratinjau lokal") && js.includes("bukan surat sungguhan"));
cek("data contoh ditandai", js.includes("Contoh") && js.includes("contoh pratinjau"));
cek("API kosong berarti pratinjau", cfg.includes('API_AKUN: ""'));
cek("ikon dipakai", (html.match(/<symbol/g) || []).length >= 15 && js.includes("ik("));
cek("mode gelap ada", js.includes("gelap") && baca("gaya.css").includes('data-tema="gelap"'));
cek("responsif HP ada", baca("gaya.css").includes("@media (max-width:860px)"));
cek("satu database akun di dokumen", docs.includes("PostgreSQL") && docs.includes("satu akun"));
cek("isi surat terpisah diakui jujur", docs.includes("D1") && docs.includes("terpisah secara teknis"));
cek("domain benar", docs.includes("haqstudio.my.id") && !docs.includes("haqstudioid.my.id"));

const semua = html + js + cfg + docs + baca("README.md");
cek("tanpa tanda pisah panjang", !semua.includes("\u2014"));
cek("tanpa rahasia tertanam", !/(SMTP_PASS|ADMIN_TOKEN|kata sandi aplikasi)\s*[:=]\s*["'][^"']+["']/.test(semua));

console.log(salah ? `TES WEBMAIL: GAGAL ${salah}` : "TES WEBMAIL: SELESAI, salah 0");
process.exit(salah ? 1 : 0);
