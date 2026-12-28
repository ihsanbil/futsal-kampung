// Uji Postgres sungguhan untuk deteksi definisi indeks unik, hanya
// jalan bila FUTSAL_UJI_DATABASE_URL menunjuk database uji lokal yang
// namanya berawalan futsal_uji, misalnya:
//   FUTSAL_UJI_DATABASE_URL=postgres://postgres@127.0.0.1:55439/futsal_uji \
//     node --test test/indeks-unik-pg.test.js
// Tanpa env itu tes dilewati. Penjaga nama database disengaja: tes ini
// membuat dan membuang tabel accounts, jadi tidak boleh pernah
// menunjuk produksi (Altare) atau database lain yang berisi data.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { pasangIndeksUnik } from "../src/store-pg.js";
import { diagnosis } from "../tools/diagnosis-duplikat.js";

const URL_UJI = process.env.FUTSAL_UJI_DATABASE_URL;
const namaDb = URL_UJI ? new URL(URL_UJI).pathname.slice(1) : "";
const jalan = URL_UJI && namaDb.startsWith("futsal_uji");

test("Postgres lokal: definisi indeks beda terdeteksi, tidak di-drop",
  { skip: jalan ? false :
      "FUTSAL_UJI_DATABASE_URL database futsal_uji* belum terisi" },
  async () => {
    const pg = (await import("pg")).default;
    const pool = new pg.Pool({ connectionString: URL_UJI, max: 2 });
    const skema = await readFile(new URL("../schema.sql", import.meta.url), "utf8");
    const segar = async () => {
      await pool.query("DROP TABLE IF EXISTS accounts CASCADE");
      await pool.query(skema);
    };
    const sisip = (id, username, email) => pool.query(
      `INSERT INTO accounts(id,username,email,email_verified,pin_hash,created_at)
       VALUES($1,$2,$3,true,'x',$4)`, [id, username, email, Date.now()]);
    const indeksAda = async (nama) => (await pool.query(
      "SELECT 1 FROM pg_class WHERE relname=$1", [nama])).rows.length > 0;
    try {
      // Sehat: indeks dibuat migrasi sendiri, tidak ada peringatan,
      // diagnosis menyatakan bersih.
      await segar();
      await sisip("a1", "Budi", "budi@contoh.id");
      assert.deepEqual(await pasangIndeksUnik(pool, () => {}), []);
      let hasil = await diagnosis(pool);
      assert.deepEqual(hasil.indeks.map((i) => i.sehat), [true, true]);
      assert.equal(hasil.ringkasan.indeksSehat, 2);
      // Indeks sehat benar benar menolak duplikat beda huruf.
      await assert.rejects(sisip("a2", "budi", "lain@contoh.id"),
        (e) => e.code === "23505");

      // Unik dan valid tetapi definisi beda: nama username mengindeks
      // lower(email), nama email komposit sekaligus parsial. Duplikat
      // beda huruf telanjur bisa masuk, dan keduanya wajib dilaporkan.
      await segar();
      await pool.query(`CREATE UNIQUE INDEX accounts_username_lower_uidx
        ON accounts(lower(email))`);
      await pool.query(`CREATE UNIQUE INDEX accounts_email_lower_uidx
        ON accounts(lower(email), lower(username)) WHERE username <> 'x'`);
      await sisip("a1", "Budi", "budi@contoh.id");
      await sisip("a2", "budi", "budi2@contoh.id");
      await sisip("a3", "Ani", "sama@contoh.id");
      // Duplikat email kebetulan tetap tertolak oleh indeks salah nama
      // lower(email) di atas, jadi grup duplikat emailnya kosong;
      // definisi kedua indeks tetap wajib dilaporkan apa adanya.
      const catatan = [];
      const peringatan = await pasangIndeksUnik(pool,
        (pesan) => catatan.push(pesan));
      assert.equal(peringatan.length, 2);
      assert.ok(peringatan[0].masalah.includes("bukan lower(username)"),
        peringatan[0].masalah);
      assert.ok(peringatan[1].masalah.includes("komposit"),
        peringatan[1].masalah);
      assert.ok(peringatan[1].masalah.includes("parsial"),
        peringatan[1].masalah);
      assert.deepEqual(peringatan[0].duplikat[0].ids, ["a1", "a2"]);
      assert.deepEqual(peringatan[1].duplikat, []);
      assert.ok(catatan.join("\n").includes("tidak di-drop otomatis"));
      assert.ok(!catatan.join("\n").toLowerCase().includes("sama@contoh.id"));
      // Tidak ada yang di-drop otomatis.
      assert.ok(await indeksAda("accounts_username_lower_uidx"));
      assert.ok(await indeksAda("accounts_email_lower_uidx"));
      hasil = await diagnosis(pool);
      assert.deepEqual(hasil.indeks.map((i) => i.sehat), [false, false]);
      assert.ok(hasil.saran.some((s) => s.includes("TIDAK melindungi")));

      // Kolom biasa tanpa lower(), upper(), dan opclass per byte.
      await segar();
      await pool.query(`CREATE UNIQUE INDEX accounts_username_lower_uidx
        ON accounts(username)`);
      await pool.query(`CREATE UNIQUE INDEX accounts_email_lower_uidx
        ON accounts(upper(email) text_pattern_ops)`);
      const peringatan2 = await pasangIndeksUnik(pool, () => {});
      assert.equal(peringatan2.length, 2);
      assert.ok(peringatan2[0].masalah.includes("kolom biasa"),
        peringatan2[0].masalah);
      assert.ok(peringatan2[1].masalah.includes("upper(email)"),
        peringatan2[1].masalah);
      assert.ok(peringatan2[1].masalah.includes("text_pattern_ops"),
        peringatan2[1].masalah);

      // Perbaikan manual operator (drop lalu restart) memulihkan:
      // migrasi memasang definisi yang benar dan peringatan hilang.
      await pool.query("DROP INDEX accounts_username_lower_uidx");
      await pool.query("DROP INDEX accounts_email_lower_uidx");
      assert.deepEqual(await pasangIndeksUnik(pool, () => {}), []);
      hasil = await diagnosis(pool);
      assert.deepEqual(hasil.indeks.map((i) => i.sehat), [true, true]);

      // DESC dan INCLUDE tidak mengubah jaminan unik: tetap sehat,
      // bukan peringatan palsu. Kolasi "C" pada email sebaliknya
      // beda dari kolasi kolom dan wajib dilaporkan.
      await pool.query("DROP INDEX accounts_username_lower_uidx");
      await pool.query(`CREATE UNIQUE INDEX accounts_username_lower_uidx
        ON accounts(lower(username) DESC) INCLUDE (id)`);
      await pool.query("DROP INDEX accounts_email_lower_uidx");
      await pool.query(`CREATE UNIQUE INDEX accounts_email_lower_uidx
        ON accounts((lower(email) COLLATE "C"))`);
      const peringatan3 = await pasangIndeksUnik(pool, () => {});
      assert.equal(peringatan3.length, 1);
      assert.equal(peringatan3[0].indeks, "accounts_email_lower_uidx");
      assert.ok(peringatan3[0].masalah.includes("kolasi"),
        peringatan3[0].masalah);
    } finally {
      await pool.query("DROP TABLE IF EXISTS accounts CASCADE").catch(() => {});
      await pool.end();
    }
  });
