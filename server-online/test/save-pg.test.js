// Uji Postgres sungguhan untuk putSave dan paksa koin GM panel.
// Hanya jalan bila FUTSAL_UJI_DATABASE_URL menunjuk database uji
// lokal berawalan futsal_uji, misalnya:
//   FUTSAL_UJI_DATABASE_URL=postgres://postgres@127.0.0.1:55439/futsal_uji_save \
//     node --test test/save-pg.test.js
// Regresi produksi 28 Des 2026: panel GM bilhaqstudio level 13
// koin server 129 versi save 1, klik Paksa koin penuh menjawab
// berhasil tetapi segarkan tetap 129 versi 1, dan save lokal HP
// level 15 koin 1194 tidak pernah sampai server. Akarnya SQL lama
// INSERT ... SELECT ... WHERE $4=0 ON CONFLICT DO UPDATE: dasar
// di atas 0 membuat SELECT kosong sehingga update tidak tercapai.
// Tes berkas lokal tidak menangkapnya karena FileStore benar.
import { test } from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.js";
import { PgStore } from "../src/store-pg.js";
import { CaptureMailer } from "../src/mailer.js";

const URL_UJI = process.env.FUTSAL_UJI_DATABASE_URL;
const namaDb = URL_UJI ? new URL(URL_UJI).pathname.slice(1) : "";
const jalan = URL_UJI && namaDb.startsWith("futsal_uji");
const PIN = "84729163";
const ADMIN = "token-admin-uji-1234567890";

test("Postgres lokal: gm-force dan unggahan HP menimpa save versi 1",
  { skip: jalan ? false :
      "FUTSAL_UJI_DATABASE_URL database futsal_uji* belum terisi" },
  async () => {
    const pg = (await import("pg")).default;
    const bersih = new pg.Pool({ connectionString: URL_UJI, max: 1 });
    await bersih.query("DROP TABLE IF EXISTS accounts CASCADE");
    await bersih.end();

    const store = new PgStore(URL_UJI);
    const mailer = new CaptureMailer();
    const app = await createApp({ port: 0, host: "127.0.0.1",
      gmUsernames: ["gm_uji"], adminToken: ADMIN, store, mailer,
      resendCooldownMs: 0 });
    const base = "http://127.0.0.1:" + (await app.listen()).port;
    const api = async (path, { method = "GET", token, body } = {}) => {
      const res = await fetch(base + path, { method,
        headers: { "content-type": "application/json",
          ...(token ? { authorization: "Bearer " + token } : {}) },
        body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, json: await res.json().catch(() => null) };
    };
    try {
      assert.equal((await api("/v1/auth/register", { method: "POST",
        body: { username: "gm_uji", email: "gm@uji.example",
          pin: PIN } })).status, 201);
      const code = [...mailer.sent].reverse()
        .find((m) => m.to === "gm@uji.example").text.match(/\b([0-9]{6})\b/)[1];
      const ver = await api("/v1/auth/verify", { method: "POST",
        body: { username: "gm_uji", code, platform: "mobile" } });
      assert.equal(ver.status, 200);
      const token = ver.json.sessionToken;
      const akun = await store.getAccountByUsername("gm_uji");

      // Keadaan persis panel produksi sebelum perbaikan.
      const seed = await store.putSave(akun.id, 0,
        { versi: 2, level: 13, koin: 129, tim: { nama: "Bilhaq fc" } },
        Date.now());
      assert.equal(seed.version, 1);
      assert.equal(seed.save.koin, 129);

      // Dasar basi dan dasar bukan nol tanpa baris tetap ditolak.
      assert.equal(await store.putSave(akun.id, 0,
        { versi: 2, level: 13, koin: 1 }, Date.now()), null);
      assert.equal(await store.putSave("tidak-ada", 3,
        { versi: 2, level: 1, koin: 1 }, Date.now()), null);

      // Overview panel memaksa dan wajib terbukti bergerak.
      let r = await api("/v1/admin/game/overview", { token: ADMIN });
      assert.equal(r.status, 200);
      assert.equal(r.json.gmAkun[0].level, 13);
      assert.equal(r.json.gmAkun[0].koin, 999999);
      assert.equal(r.json.gmAkun[0].saveVersion, 2);
      assert.equal(r.json.gmAkun[0].paksaBerhasil, true);
      assert.equal(r.json.gmAkun[0].tim, "Bilhaq fc");

      // Klik Paksa koin penuh lalu segarkan: versi terus bergerak,
      // bukan kembali koin 129 versi 1.
      r = await api("/v1/admin/game/gm-force", { method: "POST",
        token: ADMIN, body: { username: "gm_uji" } });
      assert.equal(r.status, 200, JSON.stringify(r.json));
      assert.equal(r.json.gmAkun[0].koin, 999999);
      assert.equal(r.json.gmAkun[0].saveVersion, 3);
      r = await api("/v1/admin/game/overview", { token: ADMIN });
      assert.equal(r.json.gmAkun[0].koin, 999999);
      assert.equal(r.json.gmAkun[0].saveVersion, 4);

      // Save lokal HP level 15 koin 1194 kini sampai server:
      // unggahan dijawab bentrok paksa, muatan berikutnya gabungan
      // progres HP utuh berkoin penuh.
      r = await api("/v1/save", { token });
      const lokal = { versi: 2, level: 15, xp: 40, koin: 1194,
        bintang: { 0: 7, 1: 7, 2: 3 }, tim: { nama: "Bilhaq fc" } };
      r = await api("/v1/save", { method: "PUT", token,
        body: { baseVersion: r.json.version, save: lokal } });
      assert.equal(r.status, 409, JSON.stringify(r.json));
      r = await api("/v1/save", { token });
      assert.equal(r.json.save.level, 15);
      assert.equal(r.json.save.koin, 999999);
      assert.equal(r.json.save.tim.nama, "Bilhaq fc");
      const row = await store.getSave(akun.id);
      assert.equal(row.save.level, 15);
      assert.equal(row.save.koin, 999999);
      assert.ok(row.version > 4);
    } finally {
      await app.close();
    }
  });
