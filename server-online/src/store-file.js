// Penyimpanan berkas lokal untuk tes dan pengembangan.
// Antarmuka sama dengan store-pg.js. Satu proses saja, tulis atomik
// lewat berkas sementara lalu rename. Jangan dipakai produksi multi-proses.
import { readFile, writeFile, rename, mkdir } from "node:fs/promises";
import { dirname } from "node:path";

export class FileStore {
  constructor(path) {
    this.path = path;
    this.data = { accounts: [], sessions: [], saves: [], blocks: [], reports: [], friendships: [], ranked: [], features: [] };
    this.queue = Promise.resolve();
  }
  async init() {
    try {
      this.data = { accounts: [], sessions: [], saves: [], blocks: [], reports: [], friendships: [], ranked: [], features: [],
        ...JSON.parse(await readFile(this.path, "utf8")) };
    } catch (e) {
      if (e.code !== "ENOENT") throw e;
      await this.persist();
    }
  }
  persist() {
    const run = async () => {
      await mkdir(dirname(this.path), { recursive: true });
      const tmp = this.path + ".tmp";
      await writeFile(tmp, JSON.stringify(this.data), { mode: 0o600 });
      await rename(tmp, this.path);
    };
    this.queue = this.queue.then(run, run);
    return this.queue;
  }
  async getAccountByUsername(u) {
    return this.data.accounts.find((a) => a.username.toLowerCase() === String(u).toLowerCase()) || null;
  }
  async getAccountByEmail(email) {
    return this.data.accounts.find(
      (a) => a.email.toLowerCase() === String(email).toLowerCase()) || null;
  }
  async getAccountById(id) {
    return this.data.accounts.find((a) => a.id === id) || null;
  }
  async createAccount(a) {
    // Cek dan sisip sinkron tanpa await di tengah: daftar paralel
    // username atau email yang sama tidak bisa sama sama lolos.
    if (this.data.accounts.some((x) =>
      x.username.toLowerCase() === a.username.toLowerCase() ||
      x.email.toLowerCase() === a.email.toLowerCase()))
      return null;
    this.data.accounts.push(a);
    await this.persist();
    return a;
  }
  async createSession(s) {
    // Sesi kedaluwarsa akun ini dibuang sekalian, tabel sesi tidak
    // menumpuk dari login berulang selama bertahun tahun.
    this.data.sessions = this.data.sessions.filter(
      (x) => !(x.accountId === s.accountId && x.expiresAt < Date.now()));
    this.data.sessions.push(s);
    // Maksimal 20 sesi aktif per akun, yang tertua dicabut.
    const milik = this.data.sessions.filter((x) => x.accountId === s.accountId)
      .sort((a, b) => b.createdAt - a.createdAt);
    if (milik.length > 20) {
      const buang = new Set(milik.slice(20).map((x) => x.tokenHash));
      this.data.sessions = this.data.sessions.filter((x) => !buang.has(x.tokenHash));
    }
    await this.persist();
  }
  async getSession(tokenHash) {
    return this.data.sessions.find((s) => s.tokenHash === tokenHash) || null;
  }
  async deleteSession(tokenHash) {
    this.data.sessions = this.data.sessions.filter((s) => s.tokenHash !== tokenHash);
    await this.persist();
  }
  async updateAccount(id, patch) {
    const a = await this.getAccountById(id);
    if (!a) return false;
    Object.assign(a, patch);
    await this.persist();
    return true;
  }
  async deleteSessionsExcept(accountId, keepTokenHash) {
    this.data.sessions = this.data.sessions.filter(
      (s) => s.accountId !== accountId || s.tokenHash === keepTokenHash);
    await this.persist();
  }
  async deleteSessionsForAccount(accountId) {
    this.data.sessions = this.data.sessions.filter((s) => s.accountId !== accountId);
    await this.persist();
  }
  async getSave(accountId) {
    return this.data.saves.find((s) => s.accountId === accountId) || null;
  }
  // Mengembalikan baris baru, atau null bila versi dasar basi (bentrok).
  async putSave(accountId, baseVersion, save, now) {
    const cur = await this.getSave(accountId);
    const curVersion = cur ? cur.version : 0;
    if (curVersion !== baseVersion) return null;
    const row = { accountId, version: curVersion + 1, save, updatedAt: now };
    if (cur) Object.assign(cur, row);
    else this.data.saves.push(row);
    await this.persist();
    return row;
  }
  async deleteAccount(accountId) {
    this.data.accounts = this.data.accounts.filter((a) => a.id !== accountId);
    this.data.sessions = this.data.sessions.filter((s) => s.accountId !== accountId);
    this.data.saves = this.data.saves.filter((s) => s.accountId !== accountId);
    this.data.blocks = this.data.blocks.filter(
      (b) => b.blockerId !== accountId && b.blockedId !== accountId);
    this.data.reports = this.data.reports.filter(
      (r) => r.pelaporId !== accountId && r.terlaporId !== accountId);
    this.data.friendships = this.data.friendships.filter(
      (f) => f.aId !== accountId && f.bId !== accountId);
    this.data.ranked = (this.data.ranked || []).filter((r) => r.accountId !== accountId);
    this.data.features = (this.data.features || []).filter((r) => r.accountId !== accountId);
    await this.persist();
  }
  // Blokir pemain: berlaku chat global, chat ruang, dan gabung ruang.
  async addBlock(blockerId, blockedId) {
    if (!this.data.blocks.some((b) => b.blockerId === blockerId && b.blockedId === blockedId))
      this.data.blocks.push({ blockerId, blockedId, createdAt: Date.now() });
    await this.persist();
  }
  async removeBlock(blockerId, blockedId) {
    this.data.blocks = this.data.blocks.filter(
      (b) => !(b.blockerId === blockerId && b.blockedId === blockedId));
    await this.persist();
  }
  async listBlocks(blockerId) {
    return this.data.blocks.filter((b) => b.blockerId === blockerId).map((b) => b.blockedId);
  }
  async isBlockedEither(a, b) {
    return this.data.blocks.some((x) =>
      (x.blockerId === a && x.blockedId === b) || (x.blockerId === b && x.blockedId === a));
  }
  // Hubungan teman: satu baris per pasangan, aId dan bId urut abjad id,
  // requestedBy penanda arah undangan, status pending atau accepted.
  async listFriendships(accountId) {
    return this.data.friendships.filter((f) => f.aId === accountId || f.bId === accountId);
  }
  async getFriendship(aId, bId) {
    const [a, b] = [aId, bId].sort();
    return this.data.friendships.find((f) => f.aId === a && f.bId === b) || null;
  }
  async putFriendship(row) {
    const lama = await this.getFriendship(row.aId, row.bId);
    if (lama) Object.assign(lama, row);
    else this.data.friendships.push(row);
    await this.persist();
    return row;
  }
  async deleteFriendship(aId, bId) {
    const [a, b] = [aId, bId].sort();
    this.data.friendships = this.data.friendships.filter(
      (f) => !(f.aId === a && f.bId === b));
    await this.persist();
  }
  // Laporan moderasi: disimpan terbatas, dipangkas server menurut umur
  // dan jumlah, bukan arsip selamanya.
  async addReport(report) {
    this.data.reports.push(report);
    await this.persist();
    return report;
  }
  async listReports(limit = 100) {
    return [...this.data.reports].sort((x, y) => y.waktuLapor - x.waktuLapor).slice(0, limit);
  }
  async pruneReports(beforeMs, maxKeep) {
    const keep = this.data.reports
      .filter((r) => r.waktuLapor >= beforeMs)
      .sort((x, y) => y.waktuLapor - x.waktuLapor)
      .slice(0, maxKeep);
    if (keep.length !== this.data.reports.length) {
      this.data.reports = keep;
      await this.persist();
    }
  }
  async getRanked(accountId, platform) {
    return (this.data.ranked || []).find((r) => r.accountId === accountId && r.platform === platform) || null;
  }
  async listRanked(platform) {
    return (this.data.ranked || []).filter((r) => r.platform === platform);
  }
  async putRanked(row) {
    this.data.ranked = this.data.ranked || [];
    const lama = await this.getRanked(row.accountId, row.platform);
    if (lama) Object.assign(lama, row); else this.data.ranked.push(row);
    await this.persist();
    return row;
  }
  async listFeatures(kind, accountId = null, limit = null) {
    const hasil = (this.data.features || []).filter((r) => r.kind === kind &&
      (accountId === null || r.accountId === accountId))
      .sort((a, b) => b.updatedAt - a.updatedAt);
    return limit ? hasil.slice(0, limit) : hasil;
  }
  async listFeaturesSince(kind, accountId, sinceMs) {
    return (this.data.features || []).filter((r) => r.kind === kind &&
      r.accountId === accountId && r.updatedAt >= sinceMs)
      .sort((a, b) => b.updatedAt - a.updatedAt);
  }
  async getAccountsByIds(ids) {
    const mau = new Set(ids);
    return this.data.accounts.filter((a) => mau.has(a.id));
  }
  async cariAkun({ cari, saring, kini, sesudah, batas }) {
    const urut = (a, b) => b.createdAt - a.createdAt || (a.id < b.id ? 1 : a.id > b.id ? -1 : 0);
    return this.data.accounts.filter((a) =>
      (!cari || a.username.toLowerCase().includes(cari) || a.email.toLowerCase().includes(cari)) &&
      (saring !== "belum" || !a.emailVerified) && (saring !== "blokir" || a.disabled) &&
      (saring !== "bisu" || Math.max(a.mutedUntil || 0, a.chatRestrictedUntil || 0) > kini) &&
      (!sesudah || urut({ createdAt: sesudah.dibuat, id: sesudah.id }, a) < 0))
      .sort(urut).slice(0, batas).map((a) => ({ ...a }));
  }
  async statistikHistory(accountId) {
    let gol = 0, menang = 0, kalah = 0, seri = 0, lagaOnline = 0;
    for (const r of this.data.features || []) {
      if (r.kind !== "history" || r.accountId !== accountId) continue;
      lagaOnline++;
      gol += Number(r.data.skorSaya || 0);
      if (r.data.hasil === "menang") menang++;
      else if (r.data.hasil === "kalah") kalah++;
      else seri++;
    }
    return { lagaOnline, gol, menang, kalah, seri };
  }
  async listRankedAccounts(platform) {
    return (this.data.ranked || []).filter((r) => r.platform === platform)
      .map((r) => {
        const a = this.data.accounts.find((x) => x.id === r.accountId);
        return a && { accountId: r.accountId, username: a.username,
          emailVerified: a.emailVerified, disabled: !!a.disabled,
          points: r.points, wins: r.wins, losses: r.losses, draws: r.draws };
      }).filter(Boolean);
  }
  async getFeature(kind, id) {
    return (this.data.features || []).find((r) => r.kind === kind && r.id === id) || null;
  }
  async putFeature(row) {
    this.data.features = this.data.features || [];
    const lama = await this.getFeature(row.kind, row.id);
    if (lama) Object.assign(lama, row); else this.data.features.push(row);
    await this.persist();
    return row;
  }
  async deleteFeature(kind, id) {
    const sebelum = (this.data.features || []).length;
    this.data.features = (this.data.features || []).filter((r) => !(r.kind === kind && r.id === id));
    if (this.data.features.length !== sebelum) await this.persist();
    return this.data.features.length !== sebelum;
  }
  async penerimaKabar(suratId, sebelum) {
    const ada = new Set((this.data.features || []).filter((r) => r.kind === "kabar_stop" || r.kind === "kabar_kirim").map((r) => r.kind + r.id));
    const isi = this.data.accounts.filter((a) => a.emailVerified && !a.disabled && a.createdAt <= sebelum &&
      !ada.has("kabar_stop" + a.id) && !ada.has("kabar_kirim" + suratId + ":" + a.id));
    const a = isi[0];
    return { akun: a ? { id: a.id, username: a.username, email: a.email } : null, sisa: isi.length };
  }
  async countAccounts() { return this.data.accounts.filter((a) => a.emailVerified && !a.disabled).length; }
  async close() {}
}
