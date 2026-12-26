// Pengirim surat verifikasi dan lupa PIN. Keputusan IHSAN 26 Desember
// 2026: dari haqstudioofficialid@gmail.com lewat SMTP Google dengan kata
// sandi aplikasi. Kata sandi aplikasi hanya di variabel lingkungan
// Altare yang diisi IHSAN sendiri, tidak pernah di repo, APK, atau log,
// dan tidak ada surat sungguhan terkirim sebelum itu diisi.
// Jalur HTTPS generik lama tetap ada sebagai cadangan pilihan lain.
import { connect as tlsConnect } from "node:tls";

// Penangkap surat UJI LOKAL saja. Surat tidak terkirim ke mana pun, hanya
// ditampung di memori supaya tes bisa membaca kode verifikasi dan reset.
// Jangan pernah dipakai produksi: akun yang "terverifikasi" lewat penangkap
// ini tidak membuktikan kepemilikan email apa pun.
export class CaptureMailer {
  constructor() {
    this.sent = [];
    this.isCapture = true;
  }
  async send({ to, subject, text }) {
    this.sent.push({ to, subject: "[UJI LOKAL] " + subject, text });
    return true;
  }
}

// SMTP Google, port 465 TLS langsung. AUTH LOGIN dengan kata sandi
// aplikasi, bukan kata sandi utama akun. Satu sambungan per surat,
// cukup untuk skala awal dan batas kirim Gmail.
export class SmtpMailer {
  constructor({ host, port, user, pass, from }) {
    this.host = host; this.port = port; this.user = user;
    this.pass = pass; this.from = from;
    this.isCapture = false; this.configured = true;
  }
  async send({ to, subject, text }) {
    const b64 = (v) => Buffer.from(v, "utf8").toString("base64");
    const dari = this.from || this.user;
    const isi = [
      `From: FUTSAL 27 <${dari}>`, `To: ${to}`,
      `Subject: =?UTF-8?B?${b64(subject)}?=`,
      "MIME-Version: 1.0", "Content-Type: text/plain; charset=utf-8", "",
      text.replace(/\r?\n/g, "\r\n").replace(/^\./gm, ".."), ".",
    ].join("\r\n");
    const langkah = [
      [220, null], [250, `EHLO futsal27`], [334, "AUTH LOGIN"],
      [334, b64(this.user)], [235, b64(this.pass)],
      [250, `MAIL FROM:<${this.user}>`], [250, `RCPT TO:<${to}>`],
      [354, "DATA"], [250, isi], [221, "QUIT"],
    ];
    await new Promise((resolve, reject) => {
      const sock = tlsConnect({ host: this.host, port: this.port,
        servername: this.host }, () => {});
      let buf = "", i = 0, selesai = false;
      const gagal = (e) => { if (!selesai) { selesai = true; sock.destroy(); reject(e); } };
      sock.setTimeout(15000, () => gagal(new Error("SMTP timeout")));
      sock.on("error", gagal);
      sock.on("data", (d) => {
        buf += d.toString("utf8");
        let m;
        while ((m = buf.match(/^(\d{3}) ([^\r\n]*)\r\n/))) {
          buf = buf.slice(m[0].length);
          const kode = Number(m[1]);
          if (kode !== langkah[i][0])
            return gagal(new Error("SMTP menjawab " + kode));
          i++;
          if (i >= langkah.length) {
            selesai = true; sock.end(); return resolve();
          }
          if (langkah[i][1] !== null) sock.write(langkah[i][1] + "\r\n");
        }
      });
    });
    return true;
  }
}

export function createMailer(cfg = {}) {
  if (cfg.mailer) return cfg.mailer;
  if (process.env.MAIL_MODE === "smtp") {
    const user = process.env.SMTP_USER || "";
    const pass = process.env.SMTP_PASS || "";
    if (!user || !pass)
      return { isCapture: false, configured: false, async send() { return false; } };
    return new SmtpMailer({
      host: process.env.SMTP_HOST || "smtp.gmail.com",
      port: Number(process.env.SMTP_PORT || 465),
      user, pass, from: process.env.MAIL_FROM || user,
    });
  }
  const url = process.env.MAIL_API_URL || "";
  const key = process.env.MAIL_API_KEY || "";
  const from = process.env.MAIL_FROM || "";
  if (process.env.MAIL_MODE === "capture") {
    if (process.env.NODE_ENV === "production")
      throw new Error("MAIL_MODE=capture dilarang di produksi");
    console.log("PERINGATAN: penangkap surat uji lokal aktif, surat tidak terkirim");
    return new CaptureMailer();
  }
  if (!url || !key || !from) {
    return {
      isCapture: false,
      configured: false,
      async send() { return false; },
    };
  }
  return {
    isCapture: false,
    configured: true,
    async send({ to, subject, text }) {
      const res = await fetch(url, {
        method: "POST",
        headers: {
          "content-type": "application/json",
          authorization: "Bearer " + key,
        },
        body: JSON.stringify({ from, to: [to], subject, text }),
      });
      if (!res.ok) throw new Error("layanan surat menjawab " + res.status);
      return true;
    },
  };
}
