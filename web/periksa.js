// Memeriksa APK yang sudah diunduh, langsung di HP orangnya; berkasnya tidak dikirim ke mana pun.
// Hitungannya sama dengan yang dilakukan Android saat memasang: tiap potongan 1 MB dicocokkan dengan sidik di blok tanda tangan v2.
const MB = 1 << 20, V2 = 0x7109871a, SIDIK = { 0x0101: 'SHA-256', 0x0102: 'SHA-512', 0x0103: 'SHA-256', 0x0104: 'SHA-512', 0x0201: 'SHA-256', 0x0202: 'SHA-512', 0x0301: 'SHA-256' };
const baca = async (berkas, dari, sampai) => new DataView(await berkas.slice(dari, sampai).arrayBuffer());
const u64 = (d, i) => d.getUint32(i, true) + d.getUint32(i + 4, true) * 2 ** 32;

/** Isi satu daftar berawalan panjang. Panjang yang melewati batas berarti berkasnya rusak. */
function* daftar(d, dari, sampai) {
  for (let i = dari; i < sampai;) {
    const awal = i + 4, akhir = awal + d.getUint32(i, true);
    if (akhir > sampai) throw new RangeError('panjang tidak masuk akal');
    yield [awal, akhir];
    i = akhir;
  }
}

/** Jawabannya 'utuh', 'terpotong', 'rusak', atau 'bukan' (bukan berkas APK). */
export async function periksaApk(berkas, maju = () => {}) {
  if (berkas.size < 22 || (await baca(berkas, 0, 4)).getUint32(0, true) !== 0x04034b50) return 'bukan';
  // penutup zip ada di ujung berkas, jadi unduhan yang berhenti di tengah pasti kehilangan ini
  const ujung = Math.max(0, berkas.size - 65557), ekor = await baca(berkas, ujung, berkas.size);
  let p = ekor.byteLength - 22;
  while (p >= 0 && (ekor.getUint32(p, true) !== 0x06054b50 || p + 22 + ekor.getUint16(p + 20, true) !== ekor.byteLength)) p -= 1;
  if (p < 0) return 'terpotong';
  try {
    const eocd = ujung + p, pusat = ekor.getUint32(p + 16, true), kaki = await baca(berkas, pusat - 24, pusat);
    if (kaki.getUint32(8, true) !== 0x204b5041 || kaki.getUint32(20, true) !== 0x3234206b) return 'rusak';   // "APK " dan "k 42"
    const blok = pusat - u64(kaki, 0) - 8, b = await baca(berkas, blok, pusat - 24);
    let sidik;
    for (let i = 8; i < b.byteLength && !sidik;) {
      const n = u64(b, i);
      if (b.getUint32(i + 8, true) === V2) {
        const [penanda] = daftar(b, i + 12, i + 8 + n), [satu] = daftar(b, ...penanda), [data] = daftar(b, ...satu), [semua] = daftar(b, ...data);
        for (const [a] of daftar(b, ...semua)) {
          const jenis = SIDIK[b.getUint32(a, true)], pjg = b.getUint32(a + 4, true);
          if (jenis) { sidik = { jenis, isi: new Uint8Array(b.buffer, a + 8, pjg) }; break; }
        }
      }
      i += 8 + n;
    }
    if (!sidik) return 'rusak';

    const penutup = new Uint8Array(ekor.buffer.slice(p));
    new DataView(penutup.buffer).setUint32(16, blok, true);                       // Android menghitungnya seolah blok tanda tangan tidak ada
    const bagian = [berkas.slice(0, blok), berkas.slice(pusat, eocd), new Blob([penutup])], hasil = [], total = blok;
    let sudah = 0;
    for (const s of bagian) {
      for (let i = 0; i < s.size; i += 8 * MB) {
        const isi = new Uint8Array(await s.slice(i, i + 8 * MB).arrayBuffer()), kerja = [];
        for (let j = 0; j < isi.length; j += MB) {
          const potong = isi.subarray(j, j + MB), k = new Uint8Array(potong.length + 5);
          k[0] = 0xa5; new DataView(k.buffer).setUint32(1, potong.length, true); k.set(potong, 5);
          kerja.push(crypto.subtle.digest(sidik.jenis, k));
        }
        hasil.push(...await Promise.all(kerja));
        maju(Math.min(1, (sudah += isi.length) / total));
      }
    }
    const lebar = sidik.isi.length, semua = new Uint8Array(5 + hasil.length * lebar);
    semua[0] = 0x5a; new DataView(semua.buffer).setUint32(1, hasil.length, true);
    hasil.forEach((h, i) => semua.set(new Uint8Array(h), 5 + i * lebar));
    const akhir = new Uint8Array(await crypto.subtle.digest(sidik.jenis, semua));
    return akhir.every((x, i) => x === sidik.isi[i]) ? 'utuh' : 'rusak';
  } catch (e) {
    if (e instanceof RangeError || e instanceof TypeError) return 'rusak';          // angka di dalamnya menunjuk ke luar berkas
    throw e;
  }
}
