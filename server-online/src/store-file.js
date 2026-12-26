// Penyimpanan berkas lokal untuk tes dan pengembangan.
// Antarmuka sama dengan store-pg.js. Satu proses saja, tulis atomik
// lewat berkas sementara lalu rename. Jangan dipakai produksi multi-proses.
import { readFile, writeFile, rename, mkdir } from "node:fs/promises";
import { dirname } from "node:path";

export class FileStore {
  constructor(path) {
    this.path = path;
    this.data = { accounts: [], sessions: [], saves: [] };
    this.queue = Promise.resolve();
  }
  async init() {
    try {
      this.data = JSON.parse(await readFile(this.path, "utf8"));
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
    return this.data.accounts.find((a) => a.username === u) || null;
  }
  async getAccountByEmail(email) {
    return this.data.accounts.find((a) => a.email === email) || null;
  }
  async getAccountById(id) {
    return this.data.accounts.find((a) => a.id === id) || null;
  }
  async createAccount(a) {
    if (await this.getAccountByUsername(a.username)) return null;
    if (await this.getAccountByEmail(a.email)) return null;
    this.data.accounts.push(a);
    await this.persist();
    return a;
  }
  async createSession(s) {
    this.data.sessions.push(s);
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
    await this.persist();
  }
  async close() {}
}
