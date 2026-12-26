// Server uji lokal untuk tes integrasi klien Godot (tests/online_integrasi.gd).
// Menjalankan server-online sungguhan dengan penangkap surat uji dan
// penyimpanan berkas sementara, lalu menulis surat tertangkap ke berkas
// JSON per baris supaya tes bisa membaca kode verifikasi. Surat tidak
// terkirim ke mana pun. Jangan pernah dipakai produksi.
//
// Jalan: PORT_UJI=3217 SURAT_UJI=/tmp/surat-uji.jsonl DATA_UJI=/tmp/db-uji.json \
//   node tests/server_uji.mjs
import { appendFileSync, writeFileSync } from "node:fs";
import { createApp } from "../server-online/src/server.js";
import { CaptureMailer } from "../server-online/src/mailer.js";
import { FileStore } from "../server-online/src/store-file.js";

const port = Number(process.env.PORT_UJI || 3217);
const suratPath = process.env.SURAT_UJI || "/tmp/futsal-surat-uji.jsonl";
const dataPath = process.env.DATA_UJI || "/tmp/futsal-db-uji.json";
writeFileSync(suratPath, "");

const mailer = new CaptureMailer();
const kirimAsli = mailer.send.bind(mailer);
mailer.send = async (surat) => {
  appendFileSync(suratPath, JSON.stringify(surat) + "\n");
  return kirimAsli(surat);
};

const app = await createApp({
  port,
  host: "127.0.0.1",
  mailer,
  store: new FileStore(dataPath),
  // Token admin uji hanya dari lingkungan proses tes, bukan nilai tetap.
  adminToken: process.env.ADMIN_TOKEN_UJI || "",
  chatMinIntervalMs: 200,
});
const addr = await app.listen();
console.log("SERVER UJI SIAP", addr.address + ":" + addr.port);
