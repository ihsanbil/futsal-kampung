// Regresi audit lanjutan server online: win-trading akun sendiri,
// pemangkasan riwayat dan kotak hadiah, migrasi indeks unik Postgres,
// dan flag perubahan platform sesi.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

let app, base, mailer;
const PIN = "84729163";
const tunggu = (ms) => new Promise((r) => setTimeout(r, ms));

async function api(path, { method = "GET", token, body, headers = {} } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}), ...headers },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
async function verified(u, platform = "mobile", headers = {}) {
  const reg = await api("/v1/auth/register", { method: "POST",
    body: { username: u, email: u + "@uji.example", pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const code = [...mailer.sent].reverse()
    .find((m) => m.to === u + "@uji.example").text.match(/\b([0-9]{6})\b/)[1];
  const ver = await api("/v1/auth/verify", { method: "POST", headers,
    body: { username: u, code, platform } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json;
}
// Satu laga ranked tuntas lewat antrean dan laporan dua pemain.
// pemenang: username pemenang atau "seri".
async function lagaRanked(tokenA, namaA, tokenB, namaB, pemenang) {
  let r = await api("/v1/ranked/queue", { method: "POST", token: tokenA, body: {} });
  assert.equal(r.json.status, "menunggu", JSON.stringify(r.json));
  r = await api("/v1/ranked/queue", { method: "POST", token: tokenB, body: {} });
  assert.equal(r.json.status, "berpasangan", JSON.stringify(r.json));
  const code = r.json.code;
  const skorA = pemenang === "seri" ? 2 : pemenang === namaA ? 3 : 1;
  const skorB = pemenang === "seri" ? 2 : pemenang === namaB ? 3 : 1;
  r = await api("/v1/ranked/result", { method: "POST", token: tokenA,
    body: { code, pemenang, skorSaya: skorA, skorLawan: skorB } });
  assert.equal(r.json.status, "menunggu_lawan", JSON.stringify(r.json));
  r = await api("/v1/ranked/result", { method: "POST", token: tokenB,
    body: { code, pemenang, skorSaya: skorB, skorLawan: skorA } });
  assert.equal(r.json.status, "dicatat", JSON.stringify(r.json));
  await tunggu(120); // pasangan antrean kedaluwarsa, boleh antre lagi
  return r.json;
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit-lanjutan-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0, roomTtlMs: 80,
    adminToken: "admintest123" });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

test("win-trading lawan sama: poin berhenti sesudah 3 laga, lawan lain tetap berpoin", async () => {
  const a = (await verified("farm_a")).sessionToken;
  const b = (await verified("farm_b")).sessionToken;
  // Tiga kemenangan pertama melawan lawan yang sama berpoin penuh.
  for (let i = 0; i < 3; i++)
    await lagaRanked(a, "farm_a", b, "farm_b", "farm_a");
  let me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1075);
  me = await api("/v1/ranked/me", { token: b });
  assert.equal(me.json.poin, 940);
  // Kemenangan keempat melawan akun kedua yang sama tidak memanen
  // poin lagi dan yang kalah tidak ikut dihukum; menang tetap tercatat.
  await lagaRanked(a, "farm_a", b, "farm_b", "farm_a");
  me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1075, "poin lawan sama dibatasi");
  assert.equal(me.json.menang, 4, "hasil laga tetap tercatat");
  me = await api("/v1/ranked/me", { token: b });
  assert.equal(me.json.poin, 940, "yang kalah tidak dihukum sesudah batas");
  assert.equal(me.json.kalah, 4);
  // Seri berulang melawan lawan yang sama juga tidak memanen poin.
  await lagaRanked(a, "farm_a", b, "farm_b", "seri");
  me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1075);
  // Riwayat menandai batasnya dan tidak membocorkan id akun lawan.
  const riwayat = await api("/v1/history", { token: a });
  assert.equal(riwayat.json.riwayat[0].poin, 0);
  assert.equal(riwayat.json.riwayat[0].poinDibatasi, true);
  assert.ok(!("lawanId" in riwayat.json.riwayat[0]));
  // Lawan berbeda tetap berpoin penuh: pemain sah tidak dihukum.
  const c = (await verified("farm_c")).sessionToken;
  await lagaRanked(a, "farm_a", c, "farm_c", "farm_a");
  me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1100);
});

test("riwayat dipangkas per akun dan statistik seumur akun tetap utuh", async () => {
  const { catatRiwayat, statistik } = await import("../src/fitur.js");
  const sesi = await verified("pangkas_a");
  const akun = app.store.data.accounts.find((a) => a.username === "pangkas_a");
  const kini = Date.now();
  // Lima riwayat lama: 3 menang, 1 kalah, 1 seri, total 9 gol.
  const lama = [
    ["menang", 3], ["menang", 2], ["menang", 1], ["kalah", 1], ["seri", 2],
  ];
  for (let i = 0; i < lama.length; i++)
    await app.store.putFeature({ kind: "history", id: "pangkas-lama-" + i,
      accountId: akun.id, updatedAt: kini - (10 - i) * 86400e3,
      data: { code: "111111", mode: "seru", lawan: "pangkas_b",
        platform: "mobile", platformLawan: "mobile",
        skorSaya: lama[i][1], skorLawan: 0, hasil: lama[i][0], poin: 0,
        waktu: kini - (10 - i) * 86400e3 } });
  // Laga baru memicu pemangkasan dengan batas kecil untuk uji:
  // hanya 3 baris terbaru yang dipertahankan.
  await catatRiwayat(app.store, { code: "222222", mode: "seru",
    pemain: [{ id: akun.id, username: "pangkas_a", platform: "mobile" },
      { id: "pangkas-b-id", username: "pangkas_b", platform: "mobile" }],
    skor: [4, 0], pemenangId: akun.id, poin: [0, 0],
    batasRiwayat: { maks: 3, retensiMs: 365 * 86400e3 } });
  const sisa = await app.store.listFeatures("history", akun.id);
  assert.equal(sisa.length, 3, "riwayat dibatasi jumlahnya");
  // Statistik tetap menghitung 6 laga dan 13 gol seumur akun.
  assert.deepEqual(await statistik(app.store, akun.id),
    { lagaOnline: 6, gol: 13, menang: 4, kalah: 1, seri: 1 });
  const stats = await api("/v1/me/stats", { token: sesi.sessionToken });
  assert.equal(stats.json.statistik.lagaOnline, 6);
  // Riwayat melewati retensi umur juga dipangkas walau jumlah sedikit.
  await app.store.putFeature({ kind: "history", id: "pangkas-sangat-lama",
    accountId: akun.id, updatedAt: kini - 400 * 86400e3,
    data: { code: "333333", mode: "seru", lawan: "pangkas_b",
      platform: "mobile", platformLawan: "mobile", skorSaya: 1,
      skorLawan: 0, hasil: "menang", poin: 0,
      waktu: kini - 400 * 86400e3 } });
  await catatRiwayat(app.store, { code: "444444", mode: "seru",
    pemain: [{ id: akun.id, username: "pangkas_a", platform: "mobile" },
      { id: "pangkas-b-id", username: "pangkas_b", platform: "mobile" }],
    skor: [0, 0], pemenangId: null, poin: [0, 0],
    batasRiwayat: { maks: 100, retensiMs: 180 * 86400e3 } });
  assert.equal(await app.store.getFeature("history", "pangkas-sangat-lama"),
    null, "riwayat melewati retensi dipangkas");
  assert.equal((await statistik(app.store, akun.id)).lagaOnline, 8);
});

test("kotak hadiah: terambil lama dipangkas, belum diambil tidak pernah", async () => {
  const sesi = await verified("kotak_a");
  const akun = app.store.data.accounts.find((a) => a.username === "kotak_a");
  const kini = Date.now();
  let r = await api("/v1/save", { method: "PUT", token: sesi.sessionToken,
    body: { baseVersion: 0, save: { versi: 2, koin: 0, level: 1 } } });
  assert.equal(r.status, 200);
  const tanam = (id, data, umurHari) => app.store.putFeature({
    kind: "reward", id, accountId: akun.id,
    updatedAt: kini - umurHari * 86400e3,
    data: { id, judul: id, isi: "", koin: 10,
      waktu: kini - umurHari * 86400e3, ...data } });
  await tanam("kotak-terambil-lama",
    { diambil: true, diambilPada: kini - 100 * 86400e3 }, 100);
  await tanam("kotak-terambil-baru",
    { diambil: true, diambilPada: kini - 86400e3 }, 1);
  await tanam("kotak-belum-lama", { diambil: false }, 400);
  await tanam("kotak-klaim", { diambil: false }, 0);
  r = await api("/v1/rewards/claim", { method: "POST",
    token: sesi.sessionToken, body: { id: "kotak-klaim" } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.equal(await app.store.getFeature("reward", "kotak-terambil-lama"),
    null, "hadiah terambil melewati retensi dipangkas");
  assert.ok(await app.store.getFeature("reward", "kotak-terambil-baru"),
    "hadiah terambil baru dipertahankan");
  assert.ok(await app.store.getFeature("reward", "kotak-belum-lama"),
    "hadiah belum diambil tidak pernah dipangkas");
  const kotak = await api("/v1/rewards", { token: sesi.sessionToken });
  assert.equal(kotak.json.belumDiambil, 1);
});

test("migrasi indeks unik Postgres gagal-lembut dan melaporkan duplikat", async () => {
  const { pasangIndeksUnik } = await import("../src/store-pg.js");
  const { readFile } = await import("node:fs/promises");
  // Indeks unik tidak boleh kembali ke schema.sql: berkas itu satu
  // transaksi, kegagalannya mematikan seluruh migrasi dan server.
  const skema = await readFile(new URL("../schema.sql", import.meta.url), "utf8");
  assert.ok(!/CREATE UNIQUE INDEX/i.test(skema));
  const catatan = [];
  const poolPalsu = {
    async query(sql) {
      if (sql.includes("accounts_username_lower_uidx")) {
        const e = new Error("duplicate key"); e.code = "23505"; throw e;
      }
      if (sql.includes("accounts_email_lower_uidx")) {
        const e = new Error("duplicate key"); e.code = "23505"; throw e;
      }
      if (sql.includes("lower(username)"))
        return { rows: [{ kunci: "budi", nilai: ["Budi", "budi"],
          jumlah: 2, ids: ["akun-1", "akun-2"] }] };
      if (sql.includes("lower(email)"))
        return { rows: [{ kunci: "rahasia@contoh.id",
          nilai: ["Rahasia@contoh.id", "rahasia@contoh.id"],
          jumlah: 2, ids: ["akun-3", "akun-4"] }] };
      throw new Error("kueri tidak dikenal: " + sql);
    },
  };
  // Tidak melempar galat walau dua indeksnya gagal dipasang.
  const peringatan = await pasangIndeksUnik(poolPalsu,
    (pesan) => catatan.push(pesan));
  assert.equal(peringatan.length, 2);
  assert.deepEqual(peringatan[0].duplikat,
    [{ kunci: "budi", nilai: ["Budi", "budi"], jumlah: 2,
      ids: ["akun-1", "akun-2"] }]);
  // Duplikat email dilaporkan lewat id akun saja, emailnya tidak bocor.
  assert.deepEqual(peringatan[1].duplikat,
    [{ jumlah: 2, ids: ["akun-3", "akun-4"] }]);
  assert.ok(catatan.join("\n").includes("akun-1"));
  assert.ok(!catatan.join("\n").toLowerCase().includes("rahasia@contoh.id"));
  // Pool sehat: dua indeks terpasang dan pg_index menyatakan unik,
  // valid, siap, dengan definisi persis lower(kolom), jadi tidak ada
  // peringatan. Bentuk ekspresi Postgres lama lower((kolom)::text)
  // juga sehat, bukan peringatan palsu.
  const poolSehat = { async query(sql, params) {
    if (sql.includes("pg_index")) {
      const kolom = params[0][0].includes("username") ? "username" : "email";
      return { rows: [{ nama: params[0][0], unik: true, valid: true,
        siap: true, ekspresi: `lower((${kolom})::text)`, jumlah_kunci: 1,
        parsial: false, metode: "btree", opclass_nama: "text_ops",
        opclass_default: true, kolasi_cocok: true }] };
    }
    return { rows: [] };
  } };
  assert.deepEqual(await pasangIndeksUnik(poolSehat, () => {}), []);
  // Pencarian email store berkas tidak peka huruf.
  const akun = app.store.data.accounts.find((a) => a.username === "kotak_a");
  assert.equal((await app.store.getAccountByEmail(
    akun.email.toUpperCase())).id, akun.id);
});

test("indeks bernama sama non-unik atau invalid dilaporkan, bukan dilewati diam diam", async () => {
  const { pasangIndeksUnik } = await import("../src/store-pg.js");
  const catatan = [];
  const kueri = [];
  // CREATE UNIQUE INDEX IF NOT EXISTS berhasil tanpa galat karena
  // indeks bernama sama sudah ada, padahal yang satu non-unik dan
  // yang lain unik tetapi invalid dan belum siap.
  const poolPalsu = {
    async query(sql, params) {
      kueri.push(sql);
      if (sql.includes("pg_index")) {
        const dasar = { jumlah_kunci: 1, parsial: false, metode: "btree",
          opclass_nama: "text_ops", opclass_default: true, kolasi_cocok: true };
        if (params[0][0] === "accounts_username_lower_uidx")
          return { rows: [{ ...dasar, nama: params[0][0], unik: false,
            valid: true, siap: true, ekspresi: "lower(username)" }] };
        return { rows: [{ ...dasar, nama: params[0][0], unik: true,
          valid: false, siap: false, ekspresi: "lower(email)" }] };
      }
      return { rows: [] };
    },
  };
  const peringatan = await pasangIndeksUnik(poolPalsu,
    (pesan) => catatan.push(pesan));
  assert.equal(peringatan.length, 2);
  assert.equal(peringatan[0].indeks, "accounts_username_lower_uidx");
  assert.ok(peringatan[0].masalah.includes("tidak unik"));
  assert.equal(peringatan[0].keadaan.indisunique, false);
  assert.equal(peringatan[0].keadaan.definisiCocok, true);
  assert.equal(peringatan[1].indeks, "accounts_email_lower_uidx");
  assert.ok(peringatan[1].masalah.includes("tidak valid"));
  assert.ok(peringatan[1].masalah.includes("tidak siap"));
  const log = catatan.join("\n");
  assert.ok(log.includes("TIDAK melindungi"));
  assert.ok(log.includes("tidak di-drop otomatis"));
  // Indeks produksi tidak pernah di-drop oleh migrasi.
  assert.ok(!kueri.some((sql) => /DROP/i.test(sql)));
});

test("indeks unik valid tetapi definisi kolomnya beda dilaporkan, tidak di-drop", async () => {
  const { pasangIndeksUnik } = await import("../src/store-pg.js");
  // Semua indeks di bawah unik, valid, dan siap, jadi pemeriksaan
  // lama meloloskannya. Padahal tidak satu pun melindungi keunikan
  // lower(kolom) yang diharapkan.
  const varian = [
    // Nama username, isinya lower(email); nama email isinya komposit.
    [{ ekspresi: "lower(email)" },
     { ekspresi: "lower(username), lower(email)", jumlah_kunci: 2 }],
    // Tanpa lower(), dan parsial berpredikat WHERE.
    [{ ekspresi: null },
     { ekspresi: "lower(email)", parsial: true }],
    // upper() dan operator class per byte.
    [{ ekspresi: "upper(username)" },
     { ekspresi: "lower(email)", opclass_nama: "text_pattern_ops",
       opclass_default: false }],
    // Kolasi beda dari kolomnya, dan nama dipakai relasi lain
    // sehingga indeksnya tidak ditemukan pada accounts.
    [{ ekspresi: "lower(username)", kolasi_cocok: false }, null],
  ];
  const dasar = { unik: true, valid: true, siap: true, jumlah_kunci: 1,
    parsial: false, metode: "btree", opclass_nama: "text_ops",
    opclass_default: true, kolasi_cocok: true };
  for (const [barisUsername, barisEmail] of varian) {
    const catatan = [];
    const kueri = [];
    const poolPalsu = {
      async query(sql, params) {
        kueri.push(sql);
        if (sql.includes("pg_index")) {
          const baris = params[0][0].includes("username")
            ? barisUsername : barisEmail;
          return { rows: baris ? [{ ...dasar, ...baris,
            nama: params[0][0] }] : [] };
        }
        if (sql.includes("GROUP BY lower(username)"))
          return { rows: [{ kunci: "budi", nilai: ["Budi", "budi"],
            jumlah: 2, ids: ["akun-1", "akun-2"] }] };
        if (sql.includes("GROUP BY lower(email)"))
          return { rows: [{ kunci: "rahasia@contoh.id",
            nilai: ["Rahasia@contoh.id", "rahasia@contoh.id"],
            jumlah: 2, ids: ["akun-3", "akun-4"] }] };
        return { rows: [] };
      },
    };
    const peringatan = await pasangIndeksUnik(poolPalsu,
      (pesan) => catatan.push(pesan));
    assert.equal(peringatan.length, 2, JSON.stringify(peringatan));
    assert.ok(peringatan.every((x) => x.keadaan === null ||
      x.keadaan.definisiCocok === false));
    // Duplikat yang telanjur lahir ikut dilaporkan; email tidak bocor.
    assert.deepEqual(peringatan[0].duplikat[0].ids, ["akun-1", "akun-2"]);
    assert.deepEqual(peringatan[1].duplikat, [{ jumlah: 2,
      ids: ["akun-3", "akun-4"] }]);
    const log = catatan.join("\n");
    assert.ok(log.includes("TIDAK melindungi"), log);
    assert.ok(log.includes("tidak di-drop otomatis"), log);
    assert.ok(!log.toLowerCase().includes("rahasia@contoh.id"), log);
    assert.ok(!kueri.some((sql) => /DROP/i.test(sql)));
  }
  // Pesan tiap varian menyebut masalahnya dengan jelas.
  const { nilaiIndeksUnik, INDEKS_UNIK } =
    await import("../src/indeks-unik.js");
  const nilai = (i, baris) => nilaiIndeksUnik(INDEKS_UNIK[i],
    { ...dasar, ...baris }).masalah.join("; ");
  assert.ok(nilai(0, { ekspresi: "lower(email)" })
    .includes('bukan lower(username)'));
  assert.ok(nilai(1, { ekspresi: "lower(username), lower(email)",
    jumlah_kunci: 2 }).includes("komposit"));
  assert.ok(nilai(0, { ekspresi: null }).includes("kolom biasa"));
  assert.ok(nilai(1, { ekspresi: "lower(email)", parsial: true })
    .includes("parsial"));
  assert.ok(nilai(1, { ekspresi: "lower(email)",
    opclass_nama: "text_pattern_ops", opclass_default: false })
    .includes("text_pattern_ops"));
  assert.ok(nilai(0, { ekspresi: "lower(username)", kolasi_cocok: false })
    .includes("kolasi"));
  assert.ok(nilaiIndeksUnik(INDEKS_UNIK[0], null).masalah[0]
    .includes("relasi lain"));
  // Bentuk setara dari Postgres sendiri tetap sehat.
  assert.equal(nilaiIndeksUnik(INDEKS_UNIK[0],
    { ...dasar, ekspresi: "lower((username)::text)" }).sehat, true);
});

test("platform sesi dicatat riwayatnya dan perubahannya di-flag untuk admin", async () => {
  const uaWindows = { "user-agent":
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36" };
  const uaGodot = { "user-agent": "GodotEngine/4.3.stable.official" };
  // Sesi pertama dari peramban Windows: platform dari User-Agent,
  // belum ada riwayat, tidak ada flag.
  const awal = await verified("platflag_a", "mobile", uaWindows);
  assert.equal(awal.platform, "pc", "klaim mobile dari Windows ditolak");
  assert.equal(awal.platformSumber, "user-agent");
  assert.equal(awal.platformBerubah, false);
  // Login berikut mengaku mobile dari klien Godot yang User-Agent-nya
  // tidak menyebut sistem operasi: klaim dipakai, tetapi perubahan
  // dari riwayat PC di-flag dan sumbernya dinyatakan jujur.
  let r = await api("/v1/auth/login", { method: "POST", headers: uaGodot,
    body: { username: "platflag_a", pin: PIN, platform: "mobile" } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.equal(r.json.platform, "mobile");
  assert.equal(r.json.platformSumber, "klaim-klien");
  assert.equal(r.json.platformBerubah, true);
  const tokenMobile = r.json.sessionToken;
  // Login mobile yang sama lagi tidak menambah flag.
  r = await api("/v1/auth/login", { method: "POST", headers: uaGodot,
    body: { username: "platflag_a", pin: PIN, platform: "mobile" } });
  assert.equal(r.json.platformBerubah, false);
  // Sesi mobile tetap jalan penuh; flag bukan hukuman.
  r = await api("/v1/ranked/me", { token: tokenMobile });
  assert.equal(r.status, 200);
  assert.equal(r.json.platform, "mobile");
  // Admin melihat flag terakhir akun ini beserta sumbernya.
  r = await api("/v1/admin/game/overview", { token: "admintest123" });
  assert.equal(r.status, 200);
  const flag = r.json.platformBerubah.find((x) => x.username === "platflag_a");
  assert.ok(flag, "flag perubahan platform tampil di admin");
  assert.equal(flag.dari, "pc");
  assert.equal(flag.ke, "mobile");
  assert.equal(flag.sumber, "klaim-klien");
  assert.equal(flag.jumlahPerubahan, 1);
  // Kembali ke PC lewat User-Agent yang dikenal: berubah lagi, flag
  // diperbarui, jumlah perubahan bertambah.
  r = await api("/v1/auth/login", { method: "POST", headers: uaWindows,
    body: { username: "platflag_a", pin: PIN, platform: "mobile" } });
  assert.equal(r.json.platform, "pc");
  assert.equal(r.json.platformSumber, "user-agent");
  assert.equal(r.json.platformBerubah, true);
  r = await api("/v1/admin/game/overview", { token: "admintest123" });
  const flag2 = r.json.platformBerubah.find((x) => x.username === "platflag_a");
  assert.equal(flag2.dari, "mobile");
  assert.equal(flag2.ke, "pc");
  assert.equal(flag2.jumlahPerubahan, 2);
});
