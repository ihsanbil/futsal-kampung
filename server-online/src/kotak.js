// Kotak surat pengelola di panel admin web: baca, balas, tulis, dan hapus email
// domain tanpa membuka panel Cloud Mail. Memakai akun Cloud Mail yang sama dengan
// pengirim kode verifikasi, jadi tidak ada rahasia baru dan kata sandinya tidak
// pernah keluar dari server ini.
//
// Surat sistem dari alamat pengirim otomatis (kode verifikasi, lupa PIN, kabar)
// sengaja tidak ditampilkan dan tidak bisa dibuka: isinya kode milik pemain.
import { baris, esc, paragraf } from "./surat.js";

const ALAMAT = /^[^\s@<>"',;:()[\]\\]{1,64}@[a-z0-9-]+(\.[a-z0-9-]+)+$/i;
const PER_HALAMAN = 30, MAKS_ISI = 400_000, SEMENTARA = 5 * 60_000;
const DIBUANG = 2, GAGAL = [3, 4, 8];      // is_del dan status di Cloud Mail
const waktu = (t) => Date.parse(String(t || "").replace(" ", "T") + "Z") || 0;      // Cloud Mail menyimpan jam UTC
const urai = (v) => { try { const d = JSON.parse(v || "[]"); return Array.isArray(d) ? d : []; } catch { return []; } };
const penerima = (r) => r.toEmail || urai(r.recipient).map((x) => x.address).filter(Boolean).join(", ");

export function buatKotak({ mailer }) {
  const sistem = String(mailer.from || "").toLowerCase();
  const dariSistem = (r) => r.type === 1 && String(r.sendEmail || "").toLowerCase() === sistem;
  const minta = (jalur, isi = {}, opsi) => mailer.panggil(`/api${jalur}?${new URLSearchParams(isi)}`, opsi);
  let ingat = null, berkas = null;

  /** Alamat milik pengelola, yang dipakai masuk paling depan. Alamat pengirim otomatis tidak ikut. */
  async function alamat() {
    if (ingat?.sampai > Date.now()) return ingat.isi;
    const utama = String(mailer.email || "").toLowerCase();
    const isi = (await minta("/account/list", { size: 30 }) || [])
      .filter((a) => String(a.email).toLowerCase() !== sistem)
      .map((a) => ({ id: a.accountId, email: a.email, nama: a.name || "" }))
      .sort((a, b) => (b.email.toLowerCase() === utama) - (a.email.toLowerCase() === utama));
    if (isi.length) ingat = { isi, sampai: Date.now() + SEMENTARA };
    return isi;
  }
  /** Alamat tempat lampiran disajikan, menurut setelan Cloud Mail sendiri. */
  async function rumahLampiran() {
    if (berkas?.sampai > Date.now()) return berkas.isi;
    let isi = mailer.baseUrl;
    try {
      const d = String((await minta("/setting/websiteConfig"))?.r2Domain || "");
      if (d) isi = new URL(/^https?:\/\//.test(d) ? d : "https://" + d).href.replace(/\/+$/, "");
    } catch { /* pakai alamat Cloud Mail */ }
    berkas = { isi, sampai: Date.now() + SEMENTARA };
    return isi;
  }

  const ringkas = (r) => ({
    id: r.emailId, dari: r.sendEmail || "", nama: r.name || "", kepada: penerima(r), judul: r.subject || "",
    cuplik: String(r.summary ?? r.text ?? "").replace(/\s+/g, " ").trim().slice(0, 160), waktu: waktu(r.createTime),
    keluar: r.type === 1, belum: r.type === 0 && r.unread === 0, gagal: GAGAL.includes(r.status), dibuang: r.isDel === DIBUANG,
  });

  async function daftar(b) {
    const milik = await alamat();
    if (!milik.length) return [503, { error: "kotak_kosong_alamat" }];
    const satu = milik.find((a) => a.id === Number(b.alamat)), keluar = b.kotak === "terkirim", sampah = b.kotak === "sampah";
    const q = { allReceive: satu || keluar ? 0 : 1, type: keluar ? 1 : 0, timeSort: 0,
      size: PER_HALAMAN, emailId: Number.isSafeInteger(b.sesudah?.id) && b.sesudah.id > 0 ? b.sesudah.id : 0,
      ...(sampah ? { folder: "trash", createTime: baris(b.sesudah?.cap, 30) } : {}) };
    const cari = baris(b.cari, 80);
    // Terkirim diminta per alamat milik pengelola, supaya ratusan surat kode
    // dari alamat otomatis tidak ikut. Pencarian satu kotak untuk semuanya:
    // judul, isi, nama, dan alamat.
    const akun = keluar && !satu ? milik : [satu || milik[0]];
    const jenis = cari ? ["subject", "content", "sender", keluar ? "recipientAddress" : "senderAddress"] : [null];
    const hasil = await Promise.all(akun.flatMap((a) => jenis.map((searchType) =>
      minta("/email/list", { ...q, accountId: a.id, ...(searchType ? { text: cari, searchType } : {}) }))));
    const semua = [...new Map(hasil.flatMap((h) => h?.list || []).map((r) => [r.emailId, r])).values()]
      .sort((x, y) => y.emailId - x.emailId).slice(0, cari ? 60 : PER_HALAMAN);
    const akhir = semua.at(-1), lanjut = !cari && semua.length >= PER_HALAMAN ? { id: akhir.emailId, cap: akhir.createTime } : null;
    return [200, { ok: true, siap: true, alamat: milik, lanjut,
      surat: semua.filter((r) => !dariSistem(r) && (!sampah || r.isDel === DIBUANG)).map(ringkas) }];
  }

  /** Satu surat lengkap. Cloud Mail versi lama belum punya jalur detail, isinya ikut di daftar. */
  async function ambil(id, keluar) {
    try { return await minta("/email/message", { emailId: id }); } catch (e) {
      if (e.status !== 404) throw e;
      const milik = await alamat();
      const d = milik.length && await minta("/email/list", { accountId: milik[0].id, allReceive: 1, type: keluar ? 1 : 0, timeSort: 0, size: 1, emailId: id + 1 });
      const r = d?.list?.[0];
      if (r?.emailId === id && (r.content !== undefined || r.text !== undefined)) return r;
      throw e;
    }
  }

  async function baca(b, id) {
    const r = await ambil(id, b.keluar === true);
    if (!r || dariSistem(r)) return [404, { error: "email_tidak_ada" }];
    const rumah = await rumahLampiran(), isi = String(r.content || "").replaceAll("{{domain}}", rumah + "/");
    if (r.type === 0 && r.unread === 0) await minta("/email/read", {}, { method: "PUT", body: { emailIds: [id] } }).catch(() => {});
    return [200, { ok: true, surat: { ...ringkas(r), belum: false, html: isi.slice(0, MAKS_ISI), teks: String(r.text || "").slice(0, MAKS_ISI),
      terpotong: isi.length > MAKS_ISI, tembusan: urai(r.cc).map((x) => x.address).filter(Boolean).join(", "),
      lampiran: (r.attList || []).filter((a) => a.key).map((a) => ({ nama: a.filename || "lampiran", ukuran: Number(a.size) || 0,
        tautan: /^https:\/\//.test(a.key) ? a.key : `${rumah}/${encodeURI(String(a.key).replace(/^\/+/, ""))}` })) } }];
  }

  async function kirim(b) {
    const kepada = [...new Set(String(b.kepada || "").split(/[\s,;]+/).filter(Boolean))], judul = baris(b.judul, 200), isi = paragraf(b.isi, 20_000);
    if (!kepada.length || kepada.length > 10 || !kepada.every((a) => a.length <= 254 && ALAMAT.test(a))) return [400, { error: "alamat_tujuan_salah" }];
    if (!judul || !isi) return [400, { error: "surat_kosong" }];
    const milik = await alamat(), dari = milik.find((a) => a.id === Number(b.alamat)) || milik[0];
    if (!dari) return [503, { error: "kotak_kosong_alamat" }];
    const balas = Number.isSafeInteger(b.balas) && b.balas > 0 ? b.balas : 0;
    try {
      await minta("/email/send", {}, { method: "POST", body: {
        // nama bawaan Cloud Mail cuma potongan alamatnya ("admin"), jadi yang tampil nama studionya
        accountId: dari.id, name: dari.nama && dari.nama !== dari.email.split("@")[0] ? dari.nama : "Haq Studio",
        receiveEmail: kepada, subject: judul, text: isi,
        content: `<div style="font:16px/1.6 Arial,sans-serif;color:#1d1814">${isi.split("\n\n").map((p) => `<p style="margin:0 0 16px">${esc(p).replace(/\n/g, "<br>")}</p>`).join("")}</div>`,
        sendType: balas ? "reply" : "", ...(balas ? { emailId: balas } : {}),
      } });
    } catch (e) {
      console.error("kotak surat, kirim:", e.message);
      return [502, { error: e.ditolak ? "email_ditolak" : "email_ragu" }];
    }
    return [200, { ok: true }];
  }

  const ubah = (jalur, method) => async (b, id) => {
    if (method === "DELETE") await minta(jalur, { emailIds: id }, { method });
    else await minta(jalur, {}, { method, body: { emailIds: [id], ...(jalur === "/email/read" ? { unread: 0 } : {}) } });
    return [200, { ok: true }];
  };
  const KERJA = new Map([["daftar", daftar], ["kirim", kirim], ["baca", baca], ["hapus", ubah("/email/delete", "DELETE")],
    ["musnah", ubah("/email/trashDelete", "DELETE")], ["pulih", ubah("/email/restore", "PUT")], ["belum", ubah("/email/read", "PUT")]]);

  return {
    /** Satu pintu untuk panel. Mengembalikan [status, jawaban]. */
    async kelola(b) {
      if (typeof mailer.panggil !== "function") return [200, { ok: true, siap: false }];
      const kerja = KERJA.get(b.aksi), id = Number(b.id);
      if (!kerja) return [400, { error: "aksi_tidak_dikenal" }];
      if (!["daftar", "kirim"].includes(b.aksi) && !(Number.isSafeInteger(id) && id > 0)) return [400, { error: "email_tidak_ada" }];
      try { return await kerja(b, id); } catch (e) {
        console.error(`kotak surat, ${b.aksi}:`, e.message);
        return e.status === 404 ? [404, { error: "email_tidak_ada" }] : [502, { error: "kotak_gagal" }];
      }
    },
  };
}
