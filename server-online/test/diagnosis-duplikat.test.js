// Alat diagnosis duplikat Postgres: bawaan hanya membaca, karantina
// hanya per id eksplisit, tidak pernah menghapus akun. Diuji dengan pool
// palsu; Postgres lokal sungguhan diuji terpisah di
// indeks-unik-pg.test.js bila FUTSAL_UJI_DATABASE_URL terisi, dan
// produksi tidak disentuh.
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import {
  diagnosis, karantina, rencanaKarantina, uraiArgumen,
} from "../tools/diagnosis-duplikat.js";

const jalan = promisify(execFile);
const ALAT = new URL("../tools/diagnosis-duplikat.js", import.meta.url).pathname;

test("argumen: bawaan diagnosis, karantina butuh konfirmasi dan cadangan", () => {
  assert.deepEqual(uraiArgumen([]),
    { mode: "diagnosis", ids: [], konfirmasi: "", cadangan: "", batas: 50 });
  assert.equal(uraiArgumen(["--bantuan"]).mode, "bantuan");
  assert.deepEqual(
    uraiArgumen(["--karantina=a1,a2", "--karantina=a2",
      "--konfirmasi=KARANTINA-2", "--cadangan=/tmp/c.json"]).ids, ["a1", "a2"]);
  assert.throws(() => uraiArgumen(["--karantina=a1"]), /KARANTINA-1/);
  assert.throws(() => uraiArgumen(
    ["--karantina=a1", "--konfirmasi=KARANTINA-1"]), /cadangan/);
  assert.throws(() => uraiArgumen(["--hapus=a1"]), /tidak dikenal/);
  assert.throws(() => uraiArgumen(["--batas=0"]), /batas/);
});

test("diagnosis hanya membaca, email tidak dicetak, grup terpotong ketahuan", async () => {
  const sql = [];
  const klien = {
    async query(q, params) {
      sql.push(q);
      if (q.includes("pg_class")) return { rows: [
        { nama: "accounts_email_lower_uidx", unik: true, valid: false, siap: true,
          ekspresi: "lower((email)::text)", jumlah_kunci: 1, parsial: false,
          metode: "btree", opclass_nama: "text_ops", opclass_default: true,
          kolasi_cocok: true,
          definisi: "CREATE UNIQUE INDEX accounts_email_lower_uidx ON public.accounts USING btree (lower((email)::text))" },
      ] };
      if (q.includes("GROUP BY lower(username)")) return { rows: [
        { kunci: "budi", nilai: ["Budi", "budi"], jumlah: 2, ids: ["a1", "a2"] },
        { kunci: "ani", nilai: ["Ani", "ani"], jumlah: 2, ids: ["a3", "a4"] },
      ] };
      if (q.includes("GROUP BY lower(email)")) return { rows: [
        { kunci: "rahasia@contoh.id", nilai: ["Rahasia@contoh.id", "rahasia@contoh.id"],
          jumlah: 2, ids: ["a5", "a6"] },
      ] };
      if (q.includes("FROM accounts a")) return { rows: params[0].map((id) => ({
        id, username: "pengguna-" + id, created_at: "1700000000000",
        email_verified: true, disabled: false,
        sesi: 1, save: 1, pertemanan: 2, ranked: 1, fitur: 3 })) };
      return { rows: [] };
    },
    release() {},
  };
  const hasil = await diagnosis({ connect: async () => klien }, { batas: 1 });
  assert.equal(sql[0], "BEGIN READ ONLY");
  assert.ok(!sql.some((q) => /^\s*(UPDATE|DELETE|INSERT|CREATE|DROP|ALTER)/i.test(q)),
    "diagnosis tidak boleh menulis: " + sql.join(" | "));
  assert.equal(hasil.indeks[0].ada, false);
  assert.equal(hasil.indeks[1].valid, false);
  assert.equal(hasil.indeks[1].sehat, false);
  assert.equal(hasil.duplikat.username.terpotong, true);
  assert.deepEqual(hasil.duplikat.email.grup, [{ jumlah: 2, ids: ["a5", "a6"] }]);
  assert.ok(!JSON.stringify(hasil).toLowerCase().includes("rahasia@contoh.id"));
  assert.equal(hasil.akun.a1.dataTerkait.save, 1);
  assert.ok(hasil.saran.some((s) => s.includes("tidak memilihkan")));
  assert.ok(hasil.saran.some((s) => s.includes("tidak valid")));
  assert.ok(hasil.indeks[1].masalah.some((m) => m.includes("tidak valid")));
});

test("diagnosis: indeks unik valid definisi beda tidak sehat, saran jelas", async () => {
  const sql = [];
  const dasar = { unik: true, valid: true, siap: true, jumlah_kunci: 1,
    parsial: false, metode: "btree", opclass_nama: "text_ops",
    opclass_default: true, kolasi_cocok: true };
  const klien = {
    async query(q) {
      sql.push(q);
      if (q.includes("pg_class")) return { rows: [
        // Nama username tetapi mengindeks lower(email).
        { ...dasar, nama: "accounts_username_lower_uidx",
          ekspresi: "lower(email)",
          definisi: "CREATE UNIQUE INDEX accounts_username_lower_uidx ON public.accounts USING btree (lower(email))" },
        // Komposit sekaligus parsial: lolos regex lower(email) lama,
        // padahal tidak menjamin lower(email) unik untuk semua baris.
        { ...dasar, nama: "accounts_email_lower_uidx",
          ekspresi: "lower(email), lower(username)", jumlah_kunci: 2,
          parsial: true,
          definisi: "CREATE UNIQUE INDEX accounts_email_lower_uidx ON public.accounts USING btree (lower(email), lower(username)) WHERE (email <> ''::text)" },
      ] };
      return { rows: [] };
    },
    release() {},
  };
  const hasil = await diagnosis({ connect: async () => klien });
  assert.deepEqual(hasil.indeks.map((i) => i.sehat), [false, false]);
  assert.equal(hasil.ringkasan.indeksSehat, 0);
  assert.ok(hasil.indeks[0].masalah.join("; ")
    .includes('definisi ekspresinya "lower(email)", bukan lower(username)'));
  assert.ok(hasil.indeks[1].masalah.join("; ").includes("komposit"));
  assert.ok(hasil.indeks[1].masalah.join("; ").includes("parsial"));
  assert.ok(hasil.saran.some((x) => x.includes("TIDAK melindungi") &&
    x.includes("tidak mengubah atau men-drop indeks")));
  assert.ok(!sql.some((q) => /DROP/i.test(q)));
});

const BARIS = [
  { id: "a1", username: "Budi", email: "budi@contoh.id", disabled: false },
  { id: "a2", username: "budi", email: "budi2@contoh.id", disabled: false },
  { id: "a3", username: "Ani", email: "sama@contoh.id", disabled: false },
  { id: "a4", username: "ani2", email: "SAMA@contoh.id", disabled: true },
  { id: "a5", username: "Solo", email: "solo@contoh.id", disabled: false },
];

test("rencana karantina hanya mengganti kolom yang bertabrakan", () => {
  const [budi, ani] = rencanaKarantina(BARIS, ["a2", "a4"]);
  assert.match(budi.usernameBaru, /^duplikat-[0-9a-f]{12}$/);
  assert.equal(budi.emailBaru, null);
  assert.equal(ani.usernameBaru, null);
  assert.match(ani.emailBaru, /^duplikat-[0-9a-f]{12}@invalid$/);
  assert.throws(() => rencanaKarantina(BARIS, ["a1", "a2"]), /pertahankan minimal satu/);
  assert.throws(() => rencanaKarantina(BARIS, ["a5"]), /bukan anggota grup duplikat/);
  assert.throws(() => rencanaKarantina(BARIS, ["tidak-ada"]), /tidak ditemukan/);
});

function poolKarantina(kejadian) {
  let cek = 0;
  const klien = {
    async query(q) {
      kejadian.push(q.trim().split(/\s+/).slice(0, 2).join(" "));
      if (q.includes("FOR UPDATE")) return { rows: BARIS.slice(0, 2) };
      if (q.includes("n_username"))
        return { rows: [++cek === 1
          ? { n_username: 0, n_email: 0 } : { n_username: 1, n_email: 0 }] };
      return { rows: [] };
    },
    release() {},
  };
  return { connect: async () => klien };
}

test("karantina: cadangan dulu, sesi dicabut, akun tidak dihapus, commit", async () => {
  const kejadian = [];
  let cadangan = null;
  const hasil = await karantina(poolKarantina(kejadian), {
    ids: ["a2"], konfirmasi: "KARANTINA-1",
    tulisCadangan: async (isi) => { kejadian.push("CADANGAN"); cadangan = isi; },
  });
  assert.ok(kejadian.indexOf("CADANGAN") < kejadian.findIndex((k) => k.startsWith("UPDATE")));
  assert.equal(cadangan.akun[0].emailLama, "budi2@contoh.id");
  assert.ok(kejadian.some((k) => k.startsWith("DELETE FROM sessions") ||
    k === "DELETE FROM"));
  assert.ok(!kejadian.join(" ").includes("DELETE FROM accounts"));
  assert.equal(kejadian.at(-1), "COMMIT");
  assert.equal(hasil[0].emailDiganti, false);
  assert.ok(!JSON.stringify(hasil).includes("contoh.id"));
});

test("karantina gagal menulis cadangan membatalkan transaksi tanpa update", async () => {
  const kejadian = [];
  await assert.rejects(karantina(poolKarantina(kejadian), {
    ids: ["a2"], konfirmasi: "KARANTINA-1",
    tulisCadangan: async () => { throw new Error("disk penuh"); },
  }), /disk penuh/);
  assert.ok(!kejadian.some((k) => k.startsWith("UPDATE")));
  assert.equal(kejadian.at(-1), "ROLLBACK");
  await assert.rejects(karantina(
    { connect: async () => { throw new Error("tidak boleh tersambung"); } },
    { ids: ["a2"], konfirmasi: "salah", tulisCadangan: async () => {} }),
    /KARANTINA-1/);
});

test("CLI bantuan jalan tanpa database, diagnosis tanpa DATABASE_URL menolak", async () => {
  const env = { ...process.env };
  delete env.DATABASE_URL;
  const bantuan = await jalan(process.execPath, [ALAT, "--bantuan"], { env });
  assert.match(bantuan.stdout, /--karantina/);
  await assert.rejects(jalan(process.execPath, [ALAT], { env }),
    (e) => e.code === 1 && /DATABASE_URL/.test(e.stderr));
});
