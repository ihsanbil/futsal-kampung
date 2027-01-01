// Penyimpanan Postgres lewat DATABASE_URL. Satu satunya dependensi luar
// adalah pg, dimuat dinamis hanya bila DATABASE_URL terisi, supaya jalur
// berkas lokal dan tes tidak butuh dependensi apa pun.
import { readFile } from "node:fs/promises";
import { INDEKS_UNIK, SQL_KEADAAN_INDEKS, nilaiIndeksUnik } from "./indeks-unik.js";

const acct = (r) =>
  r && { id: r.id, username: r.username, email: r.email, emailVerified: r.email_verified,
    pinHash: r.pin_hash, verifyCodeHash: r.verify_code_hash,
    verifyExpiresAt: r.verify_expires_at && Number(r.verify_expires_at),
    resetCodeHash: r.reset_code_hash,
    resetExpiresAt: r.reset_expires_at && Number(r.reset_expires_at),
    mutedUntil: r.muted_until && Number(r.muted_until),
    disabled: !!r.disabled,
    chatRulesVersion: r.chat_rules_version || 0,
    chatRulesAcceptedAt: r.chat_rules_accepted_at && Number(r.chat_rules_accepted_at),
    chatMuteCount: r.chat_mute_count || 0,
    chatSevereCount: r.chat_severe_count || 0,
    chatLastMuteAt: r.chat_last_mute_at && Number(r.chat_last_mute_at),
    chatRestrictedUntil: r.chat_restricted_until && Number(r.chat_restricted_until),
    usernameChangedAt: r.username_changed_at && Number(r.username_changed_at),
    createdAt: Number(r.created_at) };

// Indeks unik username dan email tanpa peduli huruf besar kecil.
// UNIQUE biasa di tabel peka huruf, jadi daftar paralel "Budi" dan
// "budi" bisa sama sama masuk dan pencarian lower(username) jadi
// ambigu. Indeks ini juga melayani pencarian login.
//
// Dipasang satu per satu di luar transaksi skema dan gagal-lembut:
// data lama yang sudah punya duplikat beda huruf tidak boleh
// mematikan server saat migrasi. Yang gagal dilaporkan ke log
// beserta id akun yang bertabrakan (email tidak pernah ditulis ke
// log, cukup idnya), server tetap jalan tanpa indeks itu, dan
// pemasangan dicoba lagi pada restart berikut sesudah duplikat
// dibersihkan manual. Mengembalikan daftar peringatan migrasi.
//
// CREATE ... IF NOT EXISTS saja tidak cukup bukti: indeks bernama
// sama yang sudah ada dilewati diam diam walau non-unik, invalid,
// belum siap, atau unik-valid tetapi definisinya beda (kolom lain,
// tanpa lower(), komposit, parsial, kolasi/opclass lain) dan tidak
// melindungi apa apa. Karena itu sesudah pemasangan keadaan dan
// definisi indeks diperiksa di pg_index lewat nilaiIndeksUnik yang
// sama dengan alat diagnosis; yang tidak sehat dilaporkan sebagai
// peringatan beserta duplikat yang sudah telanjur ada. Indeks
// produksi tidak pernah di-drop otomatis, perbaikannya keputusan
// manual pengelola lalu restart.
async function ambilDuplikat(pool, d) {
  try {
    const r = await pool.query(
      `SELECT lower(${d.kolom}) AS kunci, COUNT(*)::int AS jumlah,
         array_agg(id ORDER BY created_at) AS ids,
         array_agg(${d.kolom} ORDER BY created_at) AS nilai
       FROM accounts GROUP BY lower(${d.kolom})
       HAVING COUNT(*) > 1 ORDER BY COUNT(*) DESC LIMIT 50`);
    return r.rows.map((x) => d.kunciPublik
      ? { kunci: x.kunci, nilai: x.nilai, jumlah: x.jumlah, ids: x.ids }
      : { jumlah: x.jumlah, ids: x.ids });
  } catch { return []; /* laporan duplikat gagal pun server tetap jalan */ }
}

export async function pasangIndeksUnik(pool, catat = console.error) {
  const peringatan = [];
  for (const d of INDEKS_UNIK) {
    try {
      await pool.query(
        `CREATE UNIQUE INDEX IF NOT EXISTS ${d.nama} ON accounts(lower(${d.kolom}))`);
      let baris = null;
      let galatPeriksa = null;
      try {
        const r = await pool.query(SQL_KEADAAN_INDEKS, [[d.nama]]);
        baris = r.rows[0] || null;
      } catch (e) { galatPeriksa = e; }
      const nilai = galatPeriksa
        ? { sehat: false, keadaan: null,
            masalah: ["keadaan dan definisinya tidak bisa diperiksa di pg_index"] }
        : nilaiIndeksUnik(d, baris);
      if (!nilai.sehat) {
        const masalah = nilai.masalah.join("; ");
        const isi = { indeks: d.nama,
          kode: (galatPeriksa && galatPeriksa.code) || null, masalah,
          keadaan: nilai.keadaan,
          // Indeks yang tidak melindungi bisa sudah membiarkan
          // duplikat lahir; laporkan sekalian supaya bisa dibersihkan
          // sebelum indeks diperbaiki manual.
          duplikat: await ambilDuplikat(pool, d) };
        peringatan.push(isi);
        catat("peringatan migrasi: indeks " + d.nama + " " + masalah +
          ", jadi TIDAK melindungi keunikan lower(" + d.kolom + "). " +
          "Yang diharapkan persis CREATE UNIQUE INDEX " + d.nama +
          " ON accounts(lower(" + d.kolom + ")) tanpa predikat WHERE. " +
          "CREATE UNIQUE INDEX IF NOT EXISTS melewati indeks bernama " +
          "sama yang sudah ada, jadi keberadaannya bukan bukti sehat. " +
          "Server jalan tanpa perlindungan indeks ini. Periksa dan " +
          "perbaiki indeks itu manual (misalnya drop lalu buat ulang " +
          "sesudah duplikat dibersihkan) lalu restart; indeks tidak " +
          "di-drop otomatis: " + JSON.stringify(isi));
      }
    } catch (e) {
      const isi = { indeks: d.nama, kode: e.code || null,
        duplikat: await ambilDuplikat(pool, d) };
      peringatan.push(isi);
      catat("peringatan migrasi: indeks unik " + d.nama +
        " gagal dipasang, server jalan tanpa indeks ini. " +
        "Bersihkan duplikat beda huruf berikut lalu restart supaya " +
        "indeks dicoba lagi: " + JSON.stringify(isi));
    }
  }
  return peringatan;
}

export class PgStore {
  constructor(url) {
    this.url = url;
    this.peringatanMigrasi = [];
  }
  async init() {
    let pg;
    try {
      pg = await import("pg");
    } catch {
      throw new Error("DATABASE_URL terisi tetapi paket pg belum terpasang: jalankan npm install di server-online");
    }
    this.pool = new pg.default.Pool({ connectionString: this.url, max: 5 });
    const schema = await readFile(new URL("../schema.sql", import.meta.url), "utf8");
    await this.pool.query(schema);
    this.peringatanMigrasi = await pasangIndeksUnik(this.pool);
  }
  async getAccountByUsername(u) {
    const r = await this.pool.query("SELECT * FROM accounts WHERE lower(username)=lower($1)", [u]);
    return acct(r.rows[0]);
  }
  async getAccountByEmail(email) {
    // Email lama bisa tersimpan berhuruf campuran sebelum pendaftaran
    // menormalkan ke huruf kecil; pencarian tidak peka huruf supaya
    // akun lama tetap ketemu dan tidak lahir duplikat beda huruf baru.
    const r = await this.pool.query(
      "SELECT * FROM accounts WHERE lower(email)=lower($1)", [email]);
    return acct(r.rows[0]);
  }
  async getAccountById(id) {
    const r = await this.pool.query("SELECT * FROM accounts WHERE id=$1", [id]);
    return acct(r.rows[0]);
  }
  async createAccount(a) {
    try {
      await this.pool.query(
        `INSERT INTO accounts(id,username,email,email_verified,pin_hash,verify_code_hash,verify_expires_at,created_at)
         VALUES($1,$2,$3,$4,$5,$6,$7,$8)`,
        [a.id, a.username, a.email, a.emailVerified, a.pinHash, a.verifyCodeHash, a.verifyExpiresAt, a.createdAt]
      );
      return a;
    } catch (e) {
      if (e.code === "23505") return null; // username sudah dipakai
      throw e;
    }
  }
  async createSession(s) {
    await this.pool.query(
      "DELETE FROM sessions WHERE account_id=$1 AND expires_at<$2",
      [s.accountId, Date.now()]);
    await this.pool.query(
      "INSERT INTO sessions(token_hash,account_id,platform,expires_at,created_at) VALUES($1,$2,$3,$4,$5)",
      [s.tokenHash, s.accountId, s.platform || "mobile", s.expiresAt, s.createdAt]
    );
    await this.pool.query(
      `DELETE FROM sessions WHERE account_id=$1 AND token_hash IN
       (SELECT token_hash FROM sessions WHERE account_id=$1
        ORDER BY created_at DESC OFFSET 20)`, [s.accountId]);
  }
  async getSession(tokenHash) {
    const r = await this.pool.query("SELECT * FROM sessions WHERE token_hash=$1", [tokenHash]);
    const x = r.rows[0];
    return x && { tokenHash: x.token_hash, accountId: x.account_id, platform: x.platform || "mobile", expiresAt: Number(x.expires_at), createdAt: Number(x.created_at) };
  }
  async deleteSession(tokenHash) {
    await this.pool.query("DELETE FROM sessions WHERE token_hash=$1", [tokenHash]);
  }
  async updateAccount(id, patch) {
    const cols = { pinHash: "pin_hash", emailVerified: "email_verified",
      verifyCodeHash: "verify_code_hash", verifyExpiresAt: "verify_expires_at",
      resetCodeHash: "reset_code_hash", resetExpiresAt: "reset_expires_at",
      mutedUntil: "muted_until", disabled: "disabled",
      chatRulesVersion: "chat_rules_version",
      chatRulesAcceptedAt: "chat_rules_accepted_at",
      chatMuteCount: "chat_mute_count", chatSevereCount: "chat_severe_count",
      chatLastMuteAt: "chat_last_mute_at",
      chatRestrictedUntil: "chat_restricted_until",
      username: "username", usernameChangedAt: "username_changed_at" };
    const sets = [], vals = [id];
    for (const [k, v] of Object.entries(patch)) {
      if (!cols[k]) throw new Error("kolom tidak dikenal: " + k);
      vals.push(v);
      sets.push(`${cols[k]}=$${vals.length}`);
    }
    if (!sets.length) return true;
    const r = await this.pool.query(`UPDATE accounts SET ${sets.join(",")} WHERE id=$1`, vals);
    return r.rowCount > 0;
  }
  async deleteSessionsExcept(accountId, keepTokenHash) {
    await this.pool.query("DELETE FROM sessions WHERE account_id=$1 AND token_hash<>$2", [accountId, keepTokenHash]);
  }
  async deleteSessionsForAccount(accountId) {
    await this.pool.query("DELETE FROM sessions WHERE account_id=$1", [accountId]);
  }
  async getSave(accountId) {
    const r = await this.pool.query("SELECT * FROM saves WHERE account_id=$1", [accountId]);
    const x = r.rows[0];
    return x && { accountId: x.account_id, version: x.version, save: x.save, updatedAt: Number(x.updated_at) };
  }
  async putSave(accountId, baseVersion, save, now) {
    // Satu pernyataan atomik: timpa hanya bila versi server persis
    // sama dengan dasar klien, atau sisip versi 1 hanya bila belum
    // ada baris dan dasar 0. Jangan pakai INSERT ... SELECT ...
    // WHERE $4=0 ON CONFLICT DO UPDATE: untuk dasar di atas 0
    // SELECT-nya kosong, jadi ON CONFLICT tidak pernah tercapai dan
    // save yang sudah ada tidak pernah tertimpa (panel GM produksi:
    // koin 129 versi 1 tidak bergerak walau gm-force menjawab ok,
    // dan unggahan save HP tidak pernah sampai server).
    const r = await this.pool.query(
      `WITH upd AS (
         UPDATE saves SET version=version+1, save=$2::jsonb, updated_at=$3::bigint
         WHERE account_id=$1 AND version=$4::int
         RETURNING version, updated_at),
       ins AS (
         INSERT INTO saves(account_id,version,save,updated_at)
         SELECT $1,1,$2::jsonb,$3::bigint
         WHERE $4::int=0 AND NOT EXISTS (SELECT 1 FROM upd)
         ON CONFLICT(account_id) DO NOTHING
         RETURNING version, updated_at)
       SELECT version, updated_at FROM upd
       UNION ALL SELECT version, updated_at FROM ins`,
      [accountId, JSON.stringify(save), now, baseVersion]
    );
    if (!r.rows[0]) return null;
    return { accountId, version: r.rows[0].version, save, updatedAt: Number(r.rows[0].updated_at) };
  }
  async deleteAccount(accountId) {
    await this.pool.query("DELETE FROM accounts WHERE id=$1", [accountId]);
  }
  async addBlock(blockerId, blockedId) {
    await this.pool.query(
      `INSERT INTO blocks(blocker_id,blocked_id,created_at) VALUES($1,$2,$3)
       ON CONFLICT DO NOTHING`, [blockerId, blockedId, Date.now()]);
  }
  async removeBlock(blockerId, blockedId) {
    await this.pool.query(
      "DELETE FROM blocks WHERE blocker_id=$1 AND blocked_id=$2", [blockerId, blockedId]);
  }
  async listBlocks(blockerId) {
    const r = await this.pool.query(
      "SELECT blocked_id FROM blocks WHERE blocker_id=$1", [blockerId]);
    return r.rows.map((x) => x.blocked_id);
  }
  async isBlockedEither(a, b) {
    const r = await this.pool.query(
      `SELECT 1 FROM blocks WHERE (blocker_id=$1 AND blocked_id=$2)
       OR (blocker_id=$2 AND blocked_id=$1) LIMIT 1`, [a, b]);
    return r.rows.length > 0;
  }
  async listFriendships(accountId) {
    const r = await this.pool.query(
      "SELECT * FROM friendships WHERE a_id=$1 OR b_id=$1", [accountId]);
    return r.rows.map((x) => ({ aId: x.a_id, bId: x.b_id, requestedBy: x.requested_by,
      status: x.status, createdAt: Number(x.created_at), updatedAt: Number(x.updated_at) }));
  }
  async getFriendship(aId, bId) {
    const [a, b] = [aId, bId].sort();
    const r = await this.pool.query(
      "SELECT * FROM friendships WHERE a_id=$1 AND b_id=$2", [a, b]);
    const x = r.rows[0];
    return x && { aId: x.a_id, bId: x.b_id, requestedBy: x.requested_by,
      status: x.status, createdAt: Number(x.created_at), updatedAt: Number(x.updated_at) };
  }
  async putFriendship(row) {
    await this.pool.query(
      `INSERT INTO friendships(a_id,b_id,requested_by,status,created_at,updated_at)
       VALUES($1,$2,$3,$4,$5,$6)
       ON CONFLICT(a_id,b_id) DO UPDATE SET requested_by=EXCLUDED.requested_by,
         status=EXCLUDED.status, updated_at=EXCLUDED.updated_at`,
      [row.aId, row.bId, row.requestedBy, row.status, row.createdAt, row.updatedAt]);
    return row;
  }
  async deleteFriendship(aId, bId) {
    const [a, b] = [aId, bId].sort();
    await this.pool.query("DELETE FROM friendships WHERE a_id=$1 AND b_id=$2", [a, b]);
  }
  async addReport(report) {
    await this.pool.query(
      `INSERT INTO reports(id,pelapor_id,terlapor_id,username_terlapor,username_pelapor,message_id,teks,ruang,waktu_pesan,waktu_lapor)
       VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
      [report.id, report.pelaporId, report.terlaporId, report.usernameTerlapor,
       report.usernamePelapor, report.messageId, report.teks, report.ruang,
       report.waktuPesan, report.waktuLapor]);
    return report;
  }
  async listReports(limit = 100) {
    const r = await this.pool.query(
      "SELECT * FROM reports ORDER BY waktu_lapor DESC LIMIT $1", [limit]);
    return r.rows.map((x) => ({ id: x.id, pelaporId: x.pelapor_id, terlaporId: x.terlapor_id,
      usernameTerlapor: x.username_terlapor, usernamePelapor: x.username_pelapor,
      messageId: x.message_id, teks: x.teks, ruang: x.ruang,
      waktuPesan: Number(x.waktu_pesan), waktuLapor: Number(x.waktu_lapor) }));
  }
  async pruneReports(beforeMs, maxKeep) {
    await this.pool.query("DELETE FROM reports WHERE waktu_lapor < $1", [beforeMs]);
    await this.pool.query(
      `DELETE FROM reports WHERE id NOT IN
       (SELECT id FROM reports ORDER BY waktu_lapor DESC LIMIT $1)`, [maxKeep]);
  }
  async getRanked(accountId, platform) {
    const r = await this.pool.query("SELECT * FROM ranked_points WHERE account_id=$1 AND platform=$2", [accountId, platform]);
    const x = r.rows[0];
    return x && { accountId: x.account_id, platform: x.platform, points: x.points,
      wins: x.wins, losses: x.losses, draws: x.draws, updatedAt: Number(x.updated_at) };
  }
  async listRanked(platform) {
    const r = await this.pool.query(
      "SELECT * FROM ranked_points WHERE platform=$1", [platform]);
    return r.rows.map((x) => ({ accountId: x.account_id, platform: x.platform,
      points: x.points, wins: x.wins, losses: x.losses, draws: x.draws,
      updatedAt: Number(x.updated_at) }));
  }
  async putRanked(row) {
    await this.pool.query(
      `INSERT INTO ranked_points(account_id,platform,points,wins,losses,draws,updated_at)
       VALUES($1,$2,$3,$4,$5,$6,$7)
       ON CONFLICT(account_id,platform) DO UPDATE SET points=EXCLUDED.points,
         wins=EXCLUDED.wins, losses=EXCLUDED.losses, draws=EXCLUDED.draws,
         updated_at=EXCLUDED.updated_at`,
      [row.accountId, row.platform, row.points, row.wins, row.losses, row.draws, row.updatedAt]);
    return row;
  }
  async listFeatures(kind, accountId = null, limit = null) {
    const batas = limit ? " LIMIT $3" : "";
    const r = accountId === null
      ? await this.pool.query(
          `SELECT * FROM feature_rows WHERE kind=$1 ORDER BY updated_at DESC${limit ? " LIMIT $2" : ""}`,
          limit ? [kind, limit] : [kind])
      : await this.pool.query(
          `SELECT * FROM feature_rows WHERE kind=$1 AND account_id=$2 ORDER BY updated_at DESC${batas}`,
          limit ? [kind, accountId, limit] : [kind, accountId]);
    return r.rows.map((x) => ({ kind: x.kind, id: x.id, accountId: x.account_id,
      data: x.data, updatedAt: Number(x.updated_at) }));
  }
  async listFeaturesSince(kind, accountId, sinceMs) {
    const r = await this.pool.query(
      `SELECT * FROM feature_rows WHERE kind=$1 AND account_id=$2
       AND updated_at>=$3 ORDER BY updated_at DESC`, [kind, accountId, sinceMs]);
    return r.rows.map((x) => ({ kind: x.kind, id: x.id, accountId: x.account_id,
      data: x.data, updatedAt: Number(x.updated_at) }));
  }
  async getAccountsByIds(ids) {
    if (!ids.length) return [];
    const r = await this.pool.query(
      "SELECT * FROM accounts WHERE id = ANY($1)", [ids]);
    return r.rows.map(acct);
  }
  // Panel admin: terbaru dulu. strpos, bukan LIKE, supaya % dan _ dicari apa adanya.
  async cariAkun({ cari, saring, kini, sesudah, batas }) {
    const r = await this.pool.query(
      `SELECT * FROM accounts
       WHERE ($1='' OR strpos(lower(username),$1)>0 OR strpos(lower(email),$1)>0)
         AND CASE $2::text WHEN 'belum' THEN NOT email_verified WHEN 'blokir' THEN disabled
           WHEN 'bisu' THEN GREATEST(muted_until, chat_restricted_until) > $3 ELSE TRUE END
         AND ($4::bigint IS NULL OR (created_at, id) < ($4, $5::text))
       ORDER BY created_at DESC, id DESC LIMIT $6`,
      [cari, saring, kini, sesudah?.dibuat ?? null, sesudah?.id ?? null, batas]);
    return r.rows.map(acct);
  }
  async statistikHistory(accountId) {
    const r = await this.pool.query(
      `SELECT COUNT(*)::int AS laga,
         COALESCE(SUM((data->>'skorSaya')::int),0)::int AS gol,
         COUNT(*) FILTER (WHERE data->>'hasil'='menang')::int AS menang,
         COUNT(*) FILTER (WHERE data->>'hasil'='kalah')::int AS kalah,
         COUNT(*) FILTER (WHERE data->>'hasil' NOT IN ('menang','kalah'))::int AS seri
       FROM feature_rows WHERE kind='history' AND account_id=$1`, [accountId]);
    const x = r.rows[0];
    return { lagaOnline: x.laga, gol: x.gol, menang: x.menang,
      kalah: x.kalah, seri: x.seri };
  }
  async listRankedAccounts(platform) {
    const r = await this.pool.query(
      `SELECT r.account_id, a.username, a.email_verified, a.disabled,
         r.points, r.wins, r.losses, r.draws
       FROM ranked_points r JOIN accounts a ON a.id=r.account_id
       WHERE r.platform=$1`, [platform]);
    return r.rows.map((x) => ({ accountId: x.account_id, username: x.username,
      emailVerified: x.email_verified, disabled: !!x.disabled,
      points: x.points, wins: x.wins, losses: x.losses, draws: x.draws }));
  }
  async getFeature(kind, id) {
    const r = await this.pool.query("SELECT * FROM feature_rows WHERE kind=$1 AND id=$2", [kind, id]);
    const x = r.rows[0];
    return x && { kind: x.kind, id: x.id, accountId: x.account_id, data: x.data, updatedAt: Number(x.updated_at) };
  }
  async putFeature(row) {
    await this.pool.query(
      `INSERT INTO feature_rows(kind,id,account_id,data,updated_at) VALUES($1,$2,$3,$4,$5)
       ON CONFLICT(kind,id) DO UPDATE SET account_id=EXCLUDED.account_id,
         data=EXCLUDED.data, updated_at=EXCLUDED.updated_at`,
      [row.kind, row.id, row.accountId || null, JSON.stringify(row.data), row.updatedAt]);
    return row;
  }
  async deleteFeature(kind, id) {
    const r = await this.pool.query("DELETE FROM feature_rows WHERE kind=$1 AND id=$2", [kind, id]);
    return r.rowCount > 0;
  }
  // Surat kabar: akun berikutnya yang belum dikirimi surat ini dan tidak minta berhenti.
  async penerimaKabar(suratId, sebelum) {
    const r = await this.pool.query(
      `SELECT a.id, a.username, a.email, COUNT(*) OVER()::int AS sisa FROM accounts a
       WHERE a.email_verified AND NOT a.disabled AND a.created_at <= $2
         AND NOT EXISTS (SELECT 1 FROM feature_rows f WHERE f.kind='kabar_stop' AND f.id=a.id)
         AND NOT EXISTS (SELECT 1 FROM feature_rows f WHERE f.kind='kabar_kirim' AND f.id=$1 || ':' || a.id)
       ORDER BY a.created_at, a.id LIMIT 1`, [suratId, sebelum]);
    const x = r.rows[0];
    return { akun: x ? { id: x.id, username: x.username, email: x.email } : null, sisa: x ? x.sisa : 0 };
  }
  async countAccounts() {
    const r = await this.pool.query("SELECT COUNT(*)::int AS n FROM accounts WHERE email_verified AND NOT disabled");
    return r.rows[0].n;
  }
  async close() {
    if (this.pool) await this.pool.end();
  }
}
