// Akun pemain untuk panel admin web: cari, lihat, kirim kode PIN, keluarkan dari perangkat.
// Membisukan, memblokir, dan memberi hadiah memakai jalur admin yang sudah ada.
// Hash PIN, kode, dan token sesi tidak pernah ikut dikirim.
const PER_HALAMAN = 30;
const SARING = new Set(["semua", "online", "belum", "bisu", "blokir"]);

export function buatPemain({ store, online, kirimKode, keluarkan }) {
  const bentuk = (a, daring) => {
    const bisu = Math.max(a.mutedUntil || 0, a.chatRestrictedUntil || 0);
    return { username: a.username, email: a.email, sah: !!a.emailVerified, blokir: !!a.disabled,
      bisuSampai: bisu > Date.now() ? bisu : null, dibuat: a.createdAt, online: daring.has(a.id) };
  };

  async function daftar(b) {
    const cari = typeof b.cari === "string" ? b.cari.trim().toLowerCase().slice(0, 100) : "";
    const m = /^(\d{1,15})\|(.{1,64})$/.exec(typeof b.sesudah === "string" ? b.sesudah : "");
    const saring = SARING.has(b.saring) ? b.saring : "semua", daring = online();
    let isi;
    if (saring === "online") {
      // Kehadiran hanya ada di memori server, jadi saring dari ID koneksi
      // aktif lalu urutkan sama seperti daftar akun biasa.
      const urut = (a, b2) => b2.createdAt - a.createdAt || (a.id < b2.id ? 1 : a.id > b2.id ? -1 : 0);
      isi = (await store.getAccountsByIds([...daring]))
        .filter((a) => !cari || a.username.toLowerCase().includes(cari) || a.email.toLowerCase().includes(cari))
        .sort(urut)
        .filter((a) => !m || urut({ createdAt: Number(m[1]), id: m[2] }, a) < 0)
        .slice(0, PER_HALAMAN + 1);
    } else {
      isi = await store.cariAkun({ cari, saring, kini: Date.now(),
        sesudah: m ? { dibuat: Number(m[1]), id: m[2] } : null, batas: PER_HALAMAN + 1 });
    }
    const halaman = isi.slice(0, PER_HALAMAN), akhir = halaman.at(-1);
    return [200, { ok: true, pemain: halaman.map((a) => bentuk(a, daring)),
      lanjut: isi.length > PER_HALAMAN ? `${akhir.createdAt}|${akhir.id}` : null }];
  }

  async function lihat(a) {
    const [simpanan, hp, pc, laga] = await Promise.all([store.getSave(a.id),
      store.getRanked(a.id, "mobile"), store.getRanked(a.id, "pc"), store.statistikHistory(a.id)]);
    const s = simpanan?.save;
    return [200, { ok: true, pemain: { ...bentuk(a, online()),
      level: s?.level ?? null, koin: s?.koin ?? null, tim: typeof s?.tim?.nama === "string" ? s.tim.nama : null,
      disimpan: simpanan?.updatedAt ?? null, poinHp: hp?.points ?? null, poinPc: pc?.points ?? null,
      laga: laga.lagaOnline, menang: laga.menang, gol: laga.gol } }];
  }

  return {
    async kelola(b, req) {
      if (b.aksi === "daftar") return daftar(b);
      const nama = typeof b.username === "string" ? b.username.trim().slice(0, 30) : "";
      const a = nama ? await store.getAccountByUsername(nama) : null;
      if (!a) return [404, { error: "akun_tidak_ditemukan" }];
      if (b.aksi === "lihat") return lihat(a);
      if (b.aksi === "kode") {
        // akun yang belum verifikasi butuh kode verifikasi dulu, baru bisa masuk
        const r = await kirimKode(req, a);
        if (r.tunggu) return [429, { error: "kode_tunggu", tunggu: r.tunggu }];
        return r.surat ? [200, { ok: true }] : [502, { error: "kode_gagal" }];
      }
      if (b.aksi === "keluarkan") { await keluarkan(a.id); return [200, { ok: true }]; }
      return [422, { error: "aksi_tidak_dikenal" }];
    },
  };
}
