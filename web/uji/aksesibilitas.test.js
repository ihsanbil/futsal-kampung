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
  // daftar donatur berpaginasi: tombolnya bernama jelas, fokusnya
  // dipertahankan gambar(), baris termuat tidak hilang saat menyegarkan
  assert.match(js, /<button data-donasi-lagi="1">Tampilkan yang lebih lama<\/button>/);
  assert.match(js, /\[data-donasi-lagi\]/);
  assert.match(js, /const gabungDonasi = /);
  assert.match(baca('admin/panel.css'), /\.lagi button\{min-height:44px/);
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

test('panel: galat simpan membuka lipatan, sandi tersembunyi lagi, tab game tidak macet', () => {
  const js = baca('admin/panel.js');
  // galat di isian dalam details tertutup harus terlihat dan terfokus
  assert.match(js, /closest\('details'\)/);
  assert.match(js, /lipatan\.open = true/);
  assert.match(js, /setAttribute\('aria-invalid', 'true'\)/);
  assert.match(js, /removeAttribute\('aria-invalid'\)/);
  // form masuk berikutnya tidak menampilkan sandi yang tadi dibuka
  assert.match(js, /s\.type = 'password'/);
  // keluar menutup kabar langsung, segarkan tidak jalan sesudah keluar
  assert.match(js, /kabel\?\.close\(\)/);
  assert.match(js, /if \(!data \|\| \$\('#panel'\)\.hidden\) return;/);
  // jembatan server menormalkan laporan; daftar kosong tidak membuat tab macet
  assert.match(js, /laporan\.laporan \?\? laporan\.reports \?\? \[\]/);
  assert.match(js, /if \(!Array\.isArray\(game\[k\]\)\) game\[k\] = \[\]/);
  // gagal simpan game tidak menggambar ulang form dan menghapus isian
  assert.ok(!/kabar\(r\.ok \? '(Musim tersimpan|Event dibuat|Gacha tersimpan)' : r\.pesan, !r\.ok\); muatGame\(\)/.test(js));
  assert.match(js, /jumlahPeluang !== 100/);
  assert.match(js, /Tanggal selesai harus sesudah tanggal mulai/);
  // submit tambah/balas ditunggu sampai selesai
  assert.match(js, /await urus\(\{ aksi: 'tambah'/);
  assert.match(js, /await urusKomentar\(\{ aksi: 'balas'/);
});

test('masuk: PIN dan kode dibersihkan sesudah berhasil, galat jaringan ramah', () => {
  const js = baca('masuk/masuk.js');
  assert.match(js, /bersihkanRahasia/);
  assert.ok((js.match(/bersihkanRahasia\(\)/g) ?? []).length >= 3);
  assert.match(js, /Koneksi bermasalah/);
  assert.ok(!js.includes('tampilPesan(err.message)'));
  assert.ok(!js.includes('tampilPesanProfil(err.message)'));
});

test('depan: tautan kaki 44px, gocekan terpilih sejak awal, kabar rusak diabaikan', () => {
  assert.match(baca('gaya.css'), /footer \.fakta a\{[^}]*min-height:44px/);
  assert.match(baca('gocekan.js'), /aria-pressed="\$\{i === 0\}"/);
  assert.match(baca('langsung.js'), /kabar rusak, abaikan/);
  assert.match(baca('utama.js'), /AbortSignal\.timeout\(8000\)/);
  assert.match(baca('seragam.js'), /if \(TENANG \|\| pegang/);
});

test('keluar tidak macet dan tidak mengaku keluar saat server gagal', () => {
  const masuk = baca('masuk/masuk.js');
  // e.currentTarget kosong sesudah await; tombolnya harus ditangkap dulu
  assert.ok(!/await kirim\('\/api\/pemain\/keluar'[^;]*;\s*e\.currentTarget/.test(masuk));
  assert.match(masuk, /const tombol = e\.currentTarget;[\s\S]*?await kirim\('\/api\/pemain\/keluar'/);
  assert.match(masuk, /Belum bisa keluar/);
  const panel = baca('admin/panel.js');
  assert.match(panel, /Belum bisa keluar/);
  assert.match(panel, /if \(!r\.ok && r\.sebab !== 'masuk'\)/);
});

test('rahasia dibersihkan saat pindah form dan batal hapus akun', () => {
  const js = baca('masuk/masuk.js');
  assert.match(js, /function ke\(nama, fokus = false\) \{\s*bersihkanRahasia\(\);/);
  assert.match(js, /batal-hapus[\s\S]*?bersihkanRahasia\(\);[\s\S]*?checked = false/);
});

test('panel tidak macet saat teks halaman gagal, pratinjau ikut layar lebar', () => {
  const js = baca('admin/panel.js');
  assert.match(js, /const muatTeks = async/);
  assert.match(js, /catch \{ return false; \}/);
  assert.ok(!js.includes("await (await fetch('/')).text()"), 'fetch teks tanpa penangkap galat');
  assert.match(js, /await mulai\(\)/, 'masuk ditunggu sampai panel terbuka');
  assert.match(js, /matchMedia\('\(min-width:1181px\)'\)\.addEventListener\('change'/);
});

test('depan: tautan lewati tidak menunjuk bagian tersembunyi', () => {
  assert.match(baca('atur.js'), /lewati'\)\.href = atur\.bagian\.penalti === false \? '#atas' : '#penalti'/);
  assert.match(baca('index.html'), /<main id="atas" tabindex="-1">/);
});

test('panel keluar membersihkan isi dan data game lama, panggilan berbatas waktu', () => {
  const panel = baca('admin/panel.js');
  assert.match(panel, /AbortSignal\.timeout\(20_000\)/);
  assert.match(panel, /\$\('#isi'\)\.innerHTML = '';/);
  assert.match(panel, /game = null; gameGalat = ''; laporanGalat = ''; balas = null; laporanHp = null;/);
  assert.match(panel, /if \(tab === 'game'\) muatGame\(\);/);
  assert.match(panel, /const kunciInput = \$\('#f-kunci'\); if \(kunciInput\) kunciInput\.value = '';/);
  // jawaban yang datang sesudah keluar tidak boleh menggambar panel lagi
  assert.match(panel, /if \(!r\.ok \|\| !data \|\| \$\('#panel'\)\.hidden\) return;/);
  assert.match(panel, /if \(!data \|\| \$\('#panel'\)\.hidden\) return;\s+\/\/ keluar selagi menunggu/);
});

test('masuk dan komentar berbatas waktu, galat timeout berbahasa ramah', () => {
  const masuk = baca('masuk/masuk.js');
  assert.equal((masuk.match(/AbortSignal\.timeout\(20_000\)/g) ?? []).length, 2);
  assert.match(masuk, /err\?\.name === 'TimeoutError'/);
  assert.match(masuk, /catch \{ return false; \}/);
  assert.match(baca('saran.js'), /AbortSignal\.timeout\(15_000\)/);
});

test('pratinjau panel tidak membuka WebSocket kedua', () => {
  const js = baca('langsung.js');
  assert.match(js, /const pratinjau = parent !== self/);
  assert.match(js, /if \(pratinjau \|\| kabel \|\| document\.hidden\) return;/);
  assert.match(js, /if \(pratinjau\) ambil\(\);/);
});

test('kurangi gerak: gerak lambat memutar ulang gocekan sekali', () => {
  assert.match(baca('gocekan.js'), /if \(TENANG\) \{ t = 0; putaran = 0; \} mulai\(\);/);
});

test('tautan unduh hasil penalti ikut diarahkan sesudah lahir belakangan', () => {
  const js = baca('utama.js');
  assert.match(js, /const arah = \(\) => document\.querySelectorAll\('\[data-unduh\]'\)\.forEach/);
  assert.ok(!js.includes('const tombol = [...document.querySelectorAll'), 'daftar tombol ditangkap sekali');
});

test('panel: isian donasi langsung tidak hilang disegarkan, teks halaman berbatas waktu, laporan gagal jujur', () => {
  const panel = baca('admin/panel.js');
  assert.match(panel, /if \(t\.id === 't-nama'\) tambah\.nama = t\.value;/);
  assert.match(panel, /if \(t\.id === 't-jumlah'\) tambah\.jumlah = t\.value;/);
  assert.match(panel, /value="\$\{aman\(tambah\.nama\)\}"/);
  assert.match(panel, /fetch\('\/', \{ signal: AbortSignal\.timeout\(10_000\) \}\)/);
  assert.match(panel, /ini\.onclose = \(\) => \{ if \(kabel !== ini\) return;/);
  assert.match(panel, /laporanGalat = laporan\.ok \? '' : 'Laporan chat belum termuat/);
  assert.ok(!panel.includes("laporan: laporan.ok ? (laporan.laporan ?? laporan.reports ?? []) : []"),
    'laporan gagal tidak boleh terbaca belum ada laporan');
});

test('panel: angka dari server game disaring sebelum masuk HTML', () => {
  const panel = baca('admin/panel.js');
  assert.match(panel, /const aman = \(s\) => String\(s \?\? ''\)/);
  assert.match(panel, /const rupiah = \(n\) => 'Rp' \+ \(Number\(n\) \|\| 0\)/);
  for (const mentah of ['${x.poin}', '<b>${game.online}</b>', '${e.jumlahPeserta}', '${m.target}', '${r.skorSaya}'])
    assert.ok(!panel.includes(mentah), mentah);
});

test('depan HP kecil: logo kepala tidak menyusut gepeng, komentar tersembunyi tetap terbaca', () => {
  const gaya = baca('gaya.css'), panel = baca('admin/panel.css');
  assert.match(gaya, /@media \(max-width:380px\)[\s\S]*\.merek img\{width:118px\}/);
  assert.match(gaya, /\.merek\{flex:none\}/);
  assert.ok(!panel.includes('.komentar .tertutup :is(.kata,.nama){opacity:.5;text-decoration:line-through}'));
});

test('menu tidak dobel: satu pintu donasi, masuk tanpa tautan kembar, alur tidak salah halaman', () => {
  const depan = baca('index.html'), masuk = baca('masuk/index.html');
  // tombol Donasi kepala lengket satu-satunya pintu dialog donasi;
  // tombol kedua di bagian donatur terlihat bersamaan dan tujuannya sama
  assert.equal((depan.match(/data-donasi/g) ?? []).length, 1);
  assert.match(depan, /class="ke-donasi" data-donasi[^>]*>.*data-teks="tombol-donasi"/s);
  // pintu akun satu saja, selalu terlihat di kepala, bukan di dalam menu garis tiga
  assert.equal((depan.match(/href="masuk\//g) ?? []).length, 1);
  assert.match(depan, /<\/nav>\s*<a class="ke-akun" href="masuk\/"/);
  // logo sudah ke beranda, tautan Beranda kedua tidak perlu;
  // tab Masuk selalu terlihat, Kembali masuk di tiap form tidak perlu
  assert.ok(!masuk.includes('>Beranda</a>'));
  assert.ok(!masuk.includes('Kembali masuk'));
  assert.match(masuk, /id="tab-masuk"/);
  // unduh pengumuman ikut tombol kepala yang diarahkan per perangkat,
  // bukan APK Android hero untuk semua orang
  assert.match(baca('umumkan.js'), /unduh: \$\('\.ke-unduh'\)\.href/);
  // panel: tab Game tidak menggeser pratinjau ke papan donatur, dan
  // galat isian update game dibuka di tab Pengumuman tempat isiannya
  const panel = baca('admin/panel.js');
  assert.match(panel, /game: '#atas'/);
  assert.ok(baca('admin/panel.js').includes("buka({ donasi: 'donasi', pengumuman: 'pengumuman', update: 'rilis', play: 'rilis' }[awal] ?? 'halaman')"));
});
