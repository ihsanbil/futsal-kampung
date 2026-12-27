// Penjaga aksesibilitas web: fokus keyboard, nama isian, target sentuh,
// dan kontras garis fokus. Perilaku fokusnya sendiri dibuktikan di
// peramban; berkas ini menjaga supaya perbaikannya tidak hilang diam-diam.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const baca = (jalan) => readFileSync(new URL('../' + jalan, import.meta.url), 'utf8');

test('masuk: tombol Masuk/Daftar bukan tab semu, pesan dibacakan, ikon dekoratif tersembunyi', () => {
  const html = baca('masuk/index.html');
  assert.ok(!html.includes('role="tab"'), 'role tab tanpa panel dan panah keyboard');
  assert.match(html, /id="tab-masuk" aria-pressed="true"/);
  assert.match(html, /id="tab-daftar" aria-pressed="false"/);
  assert.match(html, /id="pesan" role="alert"/);
  assert.match(html, /id="pesan-profil" role="alert"/);
  for (const svg of html.match(/<svg class="ik[^"]*"[^>]*>/g) ?? []) {
    assert.ok(svg.includes('aria-hidden="true"'), svg);
  }
  // bantuan isian jadi keterangan, bukan bagian nama isian
  for (const nama of ['username', 'email', 'pin']) {
    assert.ok(html.includes(`aria-describedby="bantu-daftar-${nama}"`), nama);
    assert.ok(html.includes(`id="bantu-daftar-${nama}"`), nama);
  }
});

test('masuk: pindah form dan selesai masuk memindahkan fokus, bukan menjatuhkannya', () => {
  const js = baca('masuk/masuk.js');
  assert.match(js, /data-ke.*ke\(b\.dataset\.ke, true\)/s);
  assert.match(js, /ke\('verifikasi', 'code'\)/);
  assert.match(js, /ke\('atur-ulang', 'code'\)/);
  assert.equal((js.match(/muatProfil\(true\)/g) ?? []).length, 3);
  assert.ok(!js.includes('alert('), 'pesan di halaman, bukan dialog peramban');
  assert.ok(!js.includes('aria-selected'));
});

test('garis fokus kontras di latar terang dan gelap, target sentuh minimal 44px', () => {
  const masuk = baca('masuk/masuk.css'), gaya = baca('gaya.css'), panel = baca('admin/panel.css');
  // kuning #eaa81c di kain #fbf7ee hanya 1,94:1, tidak cukup untuk garis fokus
  assert.match(masuk, /:focus-visible\{outline:4px solid var\(--tinta\)/);
  assert.match(masuk, /\.kepala :focus-visible[^{]*\{outline-color:var\(--cat\)\}/);
  assert.match(masuk, /input:focus\{outline:3px solid var\(--merah\)/);
  assert.match(masuk, /\.tab button\{[^}]*min-height:44px/);
  assert.match(gaya, /\.kepala nav a\{[^}]*min-height:44px/);
  assert.match(gaya, /#g-daftar button\{[^}]*min-height:44px/);
  assert.match(gaya, /\.umum :focus-visible,\.hasil :focus-visible\{outline-color:var\(--cat\)\}/);
  assert.match(panel, /\.sakelar\{[^}]*height:44px/);
  assert.match(panel, /\.teks \.alat\{width:44px;height:44px/);
  assert.match(panel, /#simpan :focus-visible\{outline-color:var\(--cat\)\}/);
});

test('utama: menu HP membawa fokus ke tautannya dan Escape mengembalikannya', () => {
  const js = baca('utama.js');
  assert.match(js, /menu\.querySelector\('a'\)\?\.focus\(\)/);
  assert.match(js, /Escape.*tombolMenu\.focus\(\)/s);
  const html = baca('index.html');
  assert.ok(!html.includes('autofocus'), 'judul modal tanpa garis fokus');
});

test('panel: label isian game terhubung, tombol ikon punya state, gambar menjaga fokus', () => {
  const js = baca('admin/panel.js');
  assert.ok(!/<label>[^<]+<\/label><(input|select) id=/.test(js), 'label tanpa for');
  assert.ok((js.match(/<label for=/g) ?? []).length >= 25);
  assert.match(js, /lihat-sandi.*aria-pressed/s);
  assert.match(js, /intip.*aria-pressed/s);
  assert.match(js, /document\.activeElement === document\.body/);
  const html = baca('admin/index.html');
  assert.match(html, /id="lihat-sandi"[^>]*aria-pressed="false"/);
  assert.match(html, /id="intip"[^>]*aria-pressed="false"/);
});

test('panel: waktu musim/gacha lokal, bilah simpan muat, tombol game 44px', () => {
  const js = baca('admin/panel.js'), css = baca('admin/panel.css');
  // datetime-local dibaca sebagai waktu lokal; toISOString itu UTC (geser 7 jam di WIB)
  assert.ok(!js.includes('.toISOString().slice'), 'datetime-local jangan dari UTC');
  assert.match(js, /waktuLokal\(game\.musim\.mulai\)/);
  assert.match(js, /waktuLokal\(game\.gacha\.selesai\)/);
  assert.match(css, /#simpan\{[^}]*max-width:calc\(100vw - 16px\)/);
  assert.match(css, /button\[data-game\]:not\(\.utama\)\{min-height:44px/);
  assert.ok(!css.includes('.simpan-bilah'), 'kelas mati');
});

test('masuk: batas isian sesuai bantuan, email/kode tidak dikapitalkan keyboard', () => {
  const html = baca('masuk/index.html');
  assert.match(html, /name="username"[^>]*minlength="2" maxlength="24"/);
  assert.match(html, /name="pin"[^>]*minlength="6"/);
  assert.match(html, /name="newPin"[^>]*minlength="6"/);
  assert.ok((html.match(/autocapitalize="none"/g) ?? []).length >= 4);
  const js = baca('masuk/masuk.js');
  assert.ok(!js.includes('tombol.disabled = true'), 'disabled menjatuhkan fokus keyboard');
});

test('halaman depan punya CSP, panel dan masuk tetap lebih ketat', () => {
  const h = baca('_headers');
  assert.match(h, /\n\/\n {2}Content-Security-Policy: default-src 'none'; script-src 'self'/);
  assert.match(h, /connect-src 'self' https:\/\/api\.github\.com/);
  assert.match(h, /Permissions-Policy: camera=\(\), microphone=\(\), geolocation=\(\)/);
});
