// Lupa PIN dan kirim ulang kode dari sudut pandang pemain: suratnya
// sampai, tahu kapan harus menunggu, dan tahu bila surat sedang mati.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { CaptureMailer } from "../src/mailer.js";
import { FileStore } from "../src/store-file.js";

const PIN = "482913", BARU = "kataSandi9";
const mailer = new CaptureMailer();
let app, dasar;
before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-lupa-"));
  app = await createApp({ port: 0, host: "127.0.0.1", store: new FileStore(join(dir, "db.json")),
    mailer, hasilMinMs: 0, loginDelayBaseMs: 1, suratMaxPerIp: 100 });
  dasar = `http://127.0.0.1:${(await app.listen()).port}`;
});
after(() => app.close());
const post = async (jalan, badan) => {
  const r = await fetch(dasar + jalan, { method: "POST",
    headers: { "content-type": "application/json" }, body: JSON.stringify(badan) });
  return { status: r.status, d: await r.json() };
};
const kode = (ke) => [...mailer.sent].reverse().find((m) => m.to === ke).text.match(/\b([0-9]{6})\b/)[1];
const daftar = (u) => post("/v1/auth/register", { username: u, email: u + "@uji.example", pin: PIN });

test("lupa PIN sebelum verifikasi: kodenya dikirim, akunnya sekalian aktif", async () => {
  await daftar("belum_verif");
  const email = "belum_verif@uji.example";
  const sebelum = mailer.sent.length;
  assert.deepEqual((await post("/v1/auth/forgot", { email })).d, { ok: true, surat: true });
  assert.equal(mailer.sent.length, sebelum + 1);
  assert.match(mailer.sent.at(-1).subject, /atur ulang PIN/);
  const r = await post("/v1/auth/reset", { email, code: kode(email), newPin: BARU });
  assert.equal(r.status, 200);
  assert.ok(r.d.sessionToken);
  assert.equal((await post("/v1/auth/login", { username: "belum_verif", pin: BARU })).status, 200);
  assert.equal((await post("/v1/auth/login", { username: "belum_verif", pin: PIN })).status, 401);
});

test("kode verifikasi tidak bisa dipakai untuk mengganti PIN", async () => {
  await daftar("tukar_kode");
  const email = "tukar_kode@uji.example";
  assert.equal((await post("/v1/auth/reset", { email, code: kode(email), newPin: BARU })).status, 401);
});

test("minta kode lagi terlalu cepat diberi tahu sisa detiknya, sama untuk email yang tidak terdaftar", async () => {
  await daftar("cepat_lagi");
  for (const email of ["cepat_lagi@uji.example", "hantu_lagi@uji.example"]) {
    assert.deepEqual((await post("/v1/auth/forgot", { email })).d, { ok: true, surat: true });
    const sebelum = mailer.sent.length;
    const { d } = await post("/v1/auth/forgot", { email });
    assert.ok(d.tunggu > 50 && d.tunggu <= 60, email + " " + d.tunggu);
    assert.equal(mailer.sent.length, sebelum);
  }
  for (const username of ["cepat_lagi", "hantu lagi"]) {
    assert.deepEqual((await post("/v1/auth/resend-verification", { username })).d, { ok: true, surat: true });
    assert.ok((await post("/v1/auth/resend-verification", { username })).d.tunggu > 50);
  }
});

test("surat sedang mati: semua orang diberi tahu, jatah minta kode tidak hangus", async () => {
  await daftar("surat_mati");
  const email = "surat_mati@uji.example";
  const { siap, send } = mailer;
  mailer.siap = async () => false;
  mailer.send = async () => { throw new Error("mati"); };
  try {
    for (const e of [email, "hantu_mati@uji.example"])
      assert.deepEqual((await post("/v1/auth/forgot", { email: e })).d, { ok: true, surat: false });
  } finally { mailer.siap = siap; mailer.send = send; }
  const sebelum = mailer.sent.length;
  assert.deepEqual((await post("/v1/auth/forgot", { email })).d, { ok: true, surat: true });
  assert.equal(mailer.sent.length, sebelum + 1);
});

test("healthz menyebut keadaan surat", async () => {
  const sehat = await (await fetch(dasar + "/healthz")).json();
  assert.equal(sehat.surat, "siap");
  // panel admin membandingkan waktu ini dengan waktu Redeploy diminta
  assert.ok(Number.isSafeInteger(sehat.mulai) && sehat.mulai <= Date.now() && Date.now() - sehat.mulai < 600_000);
});

test("masuk boleh pakai email, jatah salah PIN dihitung bersama username", async () => {
  await daftar("lewat_email");
  const email = "lewat_email@uji.example";
  await post("/v1/auth/verify", { username: "lewat_email", code: kode(email) });
  const r = await post("/v1/auth/login", { username: " Lewat_Email@uji.example ", pin: PIN });
  assert.equal(r.status, 200);
  assert.equal(r.d.username, "lewat_email");
  for (const u of ["lewat_email", email, "lewat_email", email, "lewat_email"])
    assert.equal((await post("/v1/auth/login", { username: u, pin: "000111" })).status, 401);
  for (const u of ["lewat_email", email])
    assert.equal((await post("/v1/auth/login", { username: u, pin: PIN })).status, 429);
  // email yang tidak terdaftar dijawab sama dengan PIN salah
  const hantu = await post("/v1/auth/login", { username: "hantu_masuk@uji.example", pin: PIN });
  assert.deepEqual(hantu, { status: 401, d: { error: "username_atau_pin_salah" } });
});
