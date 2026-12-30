// Pemeriksa APK di halaman: berkas utuh, terpotong, dan rusak harus dibedakan. Berkas ujinya dirakit sendiri dengan susunan yang sama seperti APK.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash, randomBytes } from 'node:crypto';
import { periksaApk } from '../periksa.js';

const u32 = (n) => { const b = Buffer.alloc(4); b.writeUInt32LE(n); return b; };
const u64 = (n) => { const b = Buffer.alloc(8); b.writeBigUInt64LE(BigInt(n)); return b; };
const berpanjang = (...b) => { const isi = Buffer.concat(b); return Buffer.concat([u32(isi.length), isi]); };
const sha = (...b) => createHash('sha256').update(Buffer.concat(b)).digest();

function rakit(ukuran) {
  const isi = Buffer.concat([Buffer.from('PK\x03\x04', 'latin1'), randomBytes(ukuran)]), pusat = randomBytes(900);
  const penutup = (di) => { const b = Buffer.alloc(22); b.writeUInt32LE(0x06054b50, 0); b.writeUInt32LE(pusat.length, 12); b.writeUInt32LE(di, 16); return b; };
  const potong = [];
  for (const s of [isi, pusat, penutup(isi.length)]) for (let i = 0; i < s.length; i += 1 << 20) { const p = s.subarray(i, i + (1 << 20)); potong.push(sha(Buffer.from([0xa5]), u32(p.length), p)); }
  const sidik = sha(Buffer.from([0x5a]), u32(potong.length), ...potong);
  const penanda = berpanjang(berpanjang(berpanjang(berpanjang(berpanjang(u32(0x0103), berpanjang(sidik))), berpanjang(), berpanjang()), berpanjang(), berpanjang()));
  const pasangan = (id, nilai) => Buffer.concat([u64(nilai.length + 4), u32(id), nilai]);
  const dalam = Buffer.concat([pasangan(0x42726577, Buffer.alloc(37)), pasangan(0x7109871a, penanda)]), n = dalam.length + 24;
  const blok = Buffer.concat([u64(n), dalam, u64(n), Buffer.from('APK Sig Block 42')]);
  return { apk: Buffer.concat([isi, blok, pusat, penutup(isi.length + blok.length)]), isi: isi.length, blok: blok.length };
}
const cek = (b) => periksaApk(new Blob([b]));

test('berkas utuh dikenali, dan kemajuannya sampai selesai', async () => {
  const { apk } = rakit(9 * (1 << 20) + 12345), maju = [];
  assert.equal(await periksaApk(new Blob([apk]), (n) => maju.push(n)), 'utuh');
  assert.equal(maju.at(-1), 1);
});

test('satu bita yang berubah di isi, daftar isi, atau blok tanda tangan ketahuan', async () => {
  const { apk, isi, blok } = rakit(2_500_000);
  for (const di of [4, 1_300_000, isi - 1, isi + blok + 10, isi + blok - 1]) {
    const rusak = Buffer.from(apk); rusak[di] ^= 1;
    assert.equal(await cek(rusak), 'rusak', `bita ${di}`);
  }
});

test('unduhan yang berhenti di tengah dan berkas yang salah pilih disebut apa adanya', async () => {
  const { apk } = rakit(1_500_000);
  assert.equal(await cek(apk.subarray(0, 1_000_000)), 'terpotong');
  assert.equal(await cek(apk.subarray(0, apk.length - 1)), 'terpotong');
  assert.equal(await cek(Buffer.from('<html>bukan berkas yang dimaksud</html>')), 'bukan');
  assert.equal(await cek(Buffer.alloc(0)), 'bukan');
});
