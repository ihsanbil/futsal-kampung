// Empat akun uji di server lokal untuk tools/uji/regu.sh: node tests/regu_akun.mjs <server> <berkas surat> <folder token>
import { readFileSync, writeFileSync } from "node:fs";
const [server, surat, folder] = process.argv.slice(2);
const kirim = async (jalur, body) => (await fetch(server + jalur, { method: "POST",
  headers: { "content-type": "application/json" }, body: JSON.stringify(body) })).json();
for (let i = 0; i < 4; i++) {
  const username = "regu" + i, email = username + "@uji.example";
  await kirim("/v1/auth/register", { username, email, pin: "84729163" });
  const teks = readFileSync(surat, "utf8").trim().split("\n").map((b) => JSON.parse(b)).filter((s) => s.to === email).at(-1).text;
  const r = await kirim("/v1/auth/verify", { username, code: teks.match(/\b([0-9]{6})\b/)[1], platform: i % 2 ? "pc" : "mobile" });
  writeFileSync(`${folder}/token${i}`, r.sessionToken);
}
