// Pengirim surat verifikasi dan lupa PIN lewat Cloud Mail khusus IHSAN
// di https://mail.haqstudio.my.id, pengiriman keluarnya lewat Resend
// domain haqstudio.my.id yang sudah Verified dan uji kirim terima
// berhasil 26 Desember 2026. Surat dikirim dari noreply@haqstudio.my.id
// ke email pribadi pemain. Pemain tidak diberi kotak surat domain.
// Kredensial Cloud Mail hanya di variabel lingkungan server Altare,
// tidak pernah di repo, APK, atau log.

// Penangkap surat UJI LOKAL saja. Surat tidak terkirim ke mana pun, hanya
// ditampung di memori supaya tes bisa membaca kode verifikasi dan reset.
// Jangan pernah dipakai produksi: akun yang "terverifikasi" lewat penangkap
// ini tidak membuktikan kepemilikan email apa pun.
export class CaptureMailer {
  constructor() {
    this.sent = [];
    this.isCapture = true;
    this.configured = true;
  }
  async send({ to, subject, text }) {
    this.sent.push({ to, subject: "[UJI LOKAL] " + subject, text });
    return true;
  }
}

const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;")
  .replace(/>/g, "&gt;");

// Cloud Mail API resmi: POST /api/login {email,password} memberi token,
// header Authorization berisi token itu tanpa awalan Bearer. Alamat
// pengirim ditentukan accountId alamat di Cloud Mail, jadi pengirim
// noreply@haqstudio.my.id dicari di daftar alamat akun admin IHSAN dan
// dibuat sekali bila belum ada. POST /api/email/send mengirim suratnya,
// keluar lewat Resend yang sudah tersambung di panel Cloud Mail.
export class CloudMailMailer {
  constructor({ baseUrl, email, password, from, accountId, fetchFn }) {
    this.baseUrl = String(baseUrl || "").replace(/\/+$/, "");
    this.email = email; this.password = password;
    this.from = from || "noreply@haqstudio.my.id";
    this.accountId = accountId ? Number(accountId) : null;
    this.fetch = fetchFn || fetch;
    this.isCapture = false; this.configured = true;
    this.token = null;
  }
  async _api(path, { method = "GET", body, token } = {}) {
    const res = await this.fetch(this.baseUrl + path, {
      method,
      headers: {
        "content-type": "application/json",
        ...(token ? { authorization: token } : {}),
      },
      ...(body ? { body: JSON.stringify(body) } : {}),
      signal: AbortSignal.timeout(15000),
    });
    let data = null;
    try { data = await res.json(); } catch { /* badan kosong */ }
    if (!res.ok || (data && data.code && data.code !== 200)) {
      const err = new Error("Cloud Mail menjawab " + res.status);
      err.status = res.status;
      throw err;
    }
    return data ? data.data : null;
  }
  async _login() {
    const data = await this._api("/api/login", {
      method: "POST",
      body: { email: this.email, password: this.password },
    });
    if (!data || !data.token) throw new Error("Cloud Mail login tanpa token");
    this.token = data.token;
    return this.token;
  }
  async _pastikanAccountId(token) {
    if (this.accountId) return this.accountId;
    const daftar = await this._api("/api/account/list?size=30", { token });
    const ketemu = (daftar || []).find(
      (a) => String(a.email).toLowerCase() === this.from.toLowerCase());
    if (ketemu) { this.accountId = ketemu.accountId; return this.accountId; }
    // Alamat pengirim sistem belum ada di akun IHSAN, buat sekali.
    // Ini alamat milik IHSAN sendiri, bukan kotak surat pemain.
    const dibuat = await this._api("/api/account/add", {
      method: "POST", token, body: { email: this.from },
    });
    if (!dibuat || !dibuat.accountId)
      throw new Error("alamat pengirim Cloud Mail tidak bisa dibuat");
    this.accountId = dibuat.accountId;
    return this.accountId;
  }
  async send({ to, subject, text }) {
    const kirim = async () => {
      const token = this.token || await this._login();
      const accountId = await this._pastikanAccountId(token);
      await this._api("/api/email/send", {
        method: "POST", token,
        body: {
          accountId,
          name: "FUTSAL 27",
          receiveEmail: [to],
          subject,
          content: "<div>" + esc(text).replace(/\n/g, "<br>") + "</div>",
          text,
          sendType: "",
        },
      });
      return true;
    };
    try {
      return await kirim();
    } catch (e) {
      // Token kedaluwarsa: masuk sekali lagi lalu ulangi satu kali.
      if (e.status !== 401 && e.status !== 403) throw e;
      this.token = null;
      return kirim();
    }
  }
}

export function createMailer(cfg = {}) {
  if (cfg.mailer) return cfg.mailer;
  if (process.env.MAIL_MODE === "capture") {
    if (process.env.NODE_ENV === "production")
      throw new Error("MAIL_MODE=capture dilarang di produksi");
    console.log("PERINGATAN: penangkap surat uji lokal aktif, surat tidak terkirim");
    return new CaptureMailer();
  }
  const baseUrl = process.env.CLOUD_MAIL_BASE_URL || "https://mail.haqstudio.my.id";
  const email = process.env.CLOUD_MAIL_EMAIL || "";
  const password = process.env.CLOUD_MAIL_PASSWORD || "";
  if (!email || !password) {
    return {
      isCapture: false,
      configured: false,
      async send() { return false; },
    };
  }
  return new CloudMailMailer({
    baseUrl, email, password,
    from: process.env.MAIL_FROM || "noreply@haqstudio.my.id",
    accountId: process.env.CLOUD_MAIL_ACCOUNT_ID || "",
  });
}
