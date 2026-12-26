// Pengirim surat generik lewat HTTPS. Satu bentuk untuk semua layanan:
// POST JSON {from, to, subject, text} dengan header Authorization Bearer.
// Bentuk ini cocok dengan API Resend (MAIL_API_URL=https://api.resend.com/emails).
// Layanan lain nanti cukup adapter kecil di berkas ini, tanpa mengubah alur akun.
// Kunci API hanya dari variabel lingkungan, tidak pernah di repo dan tidak di log.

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

export function createMailer(cfg = {}) {
  if (cfg.mailer) return cfg.mailer;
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
