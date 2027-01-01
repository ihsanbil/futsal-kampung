// Surat kabar ke email pemain yang sudah terverifikasi. Isinya ditulis dan
// dimulai pengelola dari panel, lalu server mengirimnya sendiri pelan pelan.
//
// Aturannya:
// - satu akun satu kali untuk satu surat, walau server mati di tengah jalan
// - jatah per hari, karena kode verifikasi dan lupa PIN memakai pengirim yang
//   sama (paket gratis Resend: 100 surat sehari, dihitung per hari UTC)
// - tiap surat punya tautan berhenti; yang berhenti tidak dikirimi lagi
// - email pemain tidak pernah keluar lewat jawaban atau log
import { randomBytes } from "node:crypto";

const WEB = "https://haqstudio.my.id";
const TAUTAN = ["haqstudio.my.id", "play.google.com", "groups.google.com"];
const KUNCI = /^[0-9a-f]{32}$/;
export const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;")
  .replace(/>/g, "&gt;").replace(/"/g, "&quot;");
export const baris = (v, maks) => (typeof v === "string"
  ? v.replace(/[\u0000-\u001f\u007f\u2028-\u202e\u2066-\u2069]+/g, " ").trim().slice(0, maks) : "");
export const paragraf = (v, maks) => (typeof v === "string"
  ? v.split(/\r\n?|\n/).map((b) => baris(b, maks)).join("\n").replace(/\n{3,}/g, "\n\n").trim().slice(0, maks) : "");
const hariUtc = (t) => new Date(t).toISOString().slice(0, 10);

/** Isi surat dari panel yang sudah disaring, atau nama galatnya. */
export function saringSurat(b) {
  const s = { judul: baris(b.judul, 80), isi: paragraf(b.isi, 1500), tombol: baris(b.tombol, 30), tautan: "" };
  if (!s.judul || !s.isi) return { galat: "surat_kosong" };
  if (b.tautan) {
    let u;
    try { u = new URL(String(b.tautan)); } catch { return { galat: "tautan_tidak_sah" }; }
    if (u.protocol !== "https:" || u.username || u.port || !TAUTAN.includes(u.hostname)) return { galat: "tautan_tidak_sah" };
    s.tautan = u.href;
    s.tombol ||= "Buka";
  }
  const n = Number(b.sehari);
  s.sehari = Number.isInteger(n) && n >= 1 && n <= 5000 ? n : 50;
  return { surat: s };
}

/** Bentuk jadi: teks polos dan HTML, lengkap dengan alasan dikirim dan tautan berhenti. */
export function bentukSurat(s, username, kunci) {
  const berhenti = `${WEB}/berhenti/?k=${kunci}`;
  const alasan = `Email ini dikirim karena kamu punya akun FUTSAL 27 dengan username ${username}.`;
  const text = [`Halo ${username},`, s.isi, ...(s.tautan ? [`${s.tombol}: ${s.tautan}`] : []),
    `${alasan}\nTidak mau dapat kabar lagi? Buka ${berhenti}`].join("\n\n");
  const p = (t) => `<p style="margin:0 0 16px">${esc(t).replace(/\n/g, "<br>")}</p>`;
  const html = `<div style="max-width:560px;margin:0 auto;padding:24px;font:16px/1.6 Arial,sans-serif;color:#1d1814">` +
    `<h1 style="margin:0 0 18px;font-size:24px;line-height:1.25">${esc(s.judul)}</h1>` +
    p(`Halo ${username},`) + s.isi.split("\n\n").map(p).join("") +
    (s.tautan ? `<p style="margin:24px 0"><a href="${esc(s.tautan)}" style="display:inline-block;padding:13px 26px;background:#a80f18;color:#ffffff;font-weight:bold;text-decoration:none">${esc(s.tombol)}</a></p>` : "") +
    `<p style="margin:32px 0 0;padding-top:14px;border-top:1px solid #cbbfab;font-size:13px;color:#5c5347">${esc(alasan)}<br>` +
    `<a href="${esc(berhenti)}" style="color:#5c5347">Berhenti menerima kabar</a></p></div>`;
  return { subject: s.judul, text, html };
}

export function buatSurat({ store, mailer, jedaMs = 20_000, tahanMs = 3600_000 }) {
  let tahanSampai = 0, sedang = null;
  const baca = async () => (await store.getFeature("surat", "kini"))?.data || null;
  const tulis = (data) => store.putFeature({ kind: "surat", id: "kini", accountId: null, data, updatedAt: Date.now() });
  const kunciUntuk = async (accountId) => {
    const ada = (await store.listFeatures("kabar_kunci", accountId, 1))[0];
    if (ada) return ada.id;
    const id = randomBytes(16).toString("hex");
    await store.putFeature({ kind: "kabar_kunci", id, accountId, data: {}, updatedAt: Date.now() });
    return id;
  };
  const kirim = async (s, akun) => mailer.send({ to: akun.email, diam: true,
    ...bentukSurat(s, akun.username, await kunciUntuk(akun.id)) });

  // Satu langkah: paling banyak satu surat. Tandanya ditulis SEBELUM mengirim,
  // jadi server yang mati di tengah paling buruk melewatkan satu orang, tidak
  // pernah mengirim dua kali.
  async function langkah(kini = Date.now()) {
    const s = await baca();
    if (!s || s.status !== "jalan" || kini < tahanSampai) return false;
    if (s.hari !== hariUtc(kini)) { s.hari = hariUtc(kini); s.hariIni = 0; }
    if (s.hariIni >= s.sehari) return false;
    const { akun } = await store.penerimaKabar(s.id, s.mulai);
    if (!akun) { await tulis({ ...s, status: "selesai" }); return false; }
    if (!(await mailer.siap?.())) { tahanSampai = kini + tahanMs; await tulis({ ...s, galat: "Pengirim email sedang tidak siap" }); return false; }
    const tanda = { kind: "kabar_kirim", id: s.id + ":" + akun.id, accountId: akun.id, data: {}, updatedAt: kini };
    await store.putFeature(tanda);
    s.hariIni += 1;
    try {
      await kirim(s, akun);
      s.terkirim += 1; s.galat = ""; s.macet = null;
    } catch (e) {
      // Ditolak tegas: belum terkirim, jadi dicoba lagi nanti. Tiga kali gagal
      // untuk orang yang sama berarti alamatnya yang bermasalah: dilewati.
      // Batas waktu habis tidak diulang, karena bisa jadi sudah terkirim.
      const n = s.macet?.id === akun.id ? s.macet.n + 1 : 1;
      if (e.ditolak && n < 3) { await store.deleteFeature(tanda.kind, tanda.id); s.macet = { id: akun.id, n }; }
      else { s.gagal += 1; s.macet = null; }
      s.galat = "Kiriman terakhir ditolak, dicoba lagi nanti";
      tahanSampai = kini + tahanMs;
      console.error("surat kabar gagal:", String(e.message).replace(/\S+@\S+/g, "[email]"));
    }
    // Tombol Hentikan bisa ditekan selagi surat ini dikirim.
    const baru = await baca();
    if (baru?.id === s.id) await tulis({ ...s, status: baru.status });
    return true;
  }
  const jalankan = (kini) => (sedang ||= langkah(kini)
    .catch((e) => { console.error("surat kabar macet:", e.message); return false; })
    .finally(() => { sedang = null; }));
  const jam = jedaMs > 0 ? setInterval(() => jalankan(), jedaMs) : null;
  jam?.unref?.();

  const keadaan = async () => {
    const s = await baca(), jalan = s && s.status !== "selesai";
    // sesudah selesai, yang dihitung calon penerima surat berikutnya
    const { sisa } = await store.penerimaKabar(jalan ? s.id : "", jalan ? s.mulai : Date.now());
    const { id, macet, ...tampil } = s || {};
    return { ok: true, siap: !!mailer.configured, penerima: sisa, surat: s ? tampil : null };
  };

  return {
    jalankan,
    tutup: async () => { if (jam) clearInterval(jam); await sedang; },
    keadaan,
    /** Perintah panel. Mengembalikan [status, jawaban]. */
    async kelola(b) {
      const s = await baca();
      if (b.aksi === "berhenti" || b.aksi === "lanjut") {
        if (!s || s.status === "selesai") return [404, { error: "surat_tidak_ada" }];
        if (b.aksi === "lanjut") tahanSampai = 0;
        await tulis({ ...s, status: b.aksi === "lanjut" ? "jalan" : "berhenti" });
        return [200, await keadaan()];
      }
      if (b.aksi !== "contoh" && b.aksi !== "mulai") return [400, { error: "permintaan_tidak_sah" }];
      const { surat, galat } = saringSurat(b);
      if (galat) return [422, { error: galat }];
      if (!mailer.configured) return [503, { error: "surat_belum_siap" }];
      if (b.aksi === "contoh") {
        const akun = typeof b.username === "string" ? await store.getAccountByUsername(b.username.trim()) : null;
        if (!akun?.emailVerified) return [404, { error: "pemain_tidak_ditemukan" }];
        try { await kirim(surat, akun); } catch { return [502, { error: "surat_gagal" }]; }
        return [200, { ok: true }];
      }
      if (s && s.status !== "selesai") return [409, { error: "surat_masih_jalan" }];
      tahanSampai = 0;
      const kini = Date.now();
      await tulis({ ...surat, id: randomBytes(6).toString("hex"), status: "jalan", mulai: kini, hari: hariUtc(kini),
        hariIni: 0, terkirim: 0, gagal: 0, galat: "", macet: null });
      return [200, await keadaan()];
    },
    /** Tautan berhenti dari email. Kuncinya acak 128 bit, tanpa perlu masuk akun. */
    async berhenti(kunci) {
      const ada = typeof kunci === "string" && KUNCI.test(kunci) ? await store.getFeature("kabar_kunci", kunci) : null;
      if (!ada) return false;
      await store.putFeature({ kind: "kabar_stop", id: ada.accountId, accountId: ada.accountId, data: {}, updatedAt: Date.now() });
      return true;
    },
  };
}
