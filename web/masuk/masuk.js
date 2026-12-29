// Halaman akun pemain. Token sesi tidak pernah ada di sini, ia
// hanya di kue HttpOnly yang diurus server web.
const $ = (s) => document.querySelector(s);
const pesan = $('#pesan');
const tampilPesan = (teks, ok = false) => {
  pesan.textContent = teks; pesan.hidden = !teks;
  pesan.classList.toggle('ok', ok);
};
const pesanProfil = $('#pesan-profil');
const tampilPesanProfil = (teks, ok = false, fokus = true) => {
  pesanProfil.textContent = teks; pesanProfil.hidden = !teks;
  pesanProfil.classList.toggle('ok', ok);
  if (teks && fokus) pesanProfil.focus();
};
/** Nama yang sedang masuk, supaya tombol di beranda tahu. Hanya nama, tokennya tetap di kue. */
const ingatNama = (nama) => { try { if (nama) localStorage.setItem('futsal27.pemain', JSON.stringify(nama)); else localStorage.removeItem('futsal27.pemain'); } catch { /* penyimpanan dimatikan */ } };
const FORM = ['masuk', 'daftar', 'verifikasi', 'lupa', 'atur-ulang'];
/** PIN dan kode yang sudah dipakai jangan tertinggal di form tersembunyi. */
const bersihkanRahasia = () => document.querySelectorAll('input[type=password], input[name=code]')
  .forEach((i) => { i.value = ''; });
/** Pindah form. `fokus` memindahkan fokus keyboard ke isian pertama form
 * tujuan (atau isian bernama `fokus`), supaya fokus tidak jatuh ke body
 * saat tombol yang ditekan ikut tersembunyi bersama form lamanya. */
function ke(nama, fokus = false) {
  bersihkanRahasia();
  for (const f of FORM) $('#form-' + f).hidden = f !== nama;
  $('#tab-masuk').setAttribute('aria-pressed', nama === 'masuk');
  $('#tab-daftar').setAttribute('aria-pressed', nama === 'daftar');
  tampilPesan('');
  if (fokus) {
    const form = $('#form-' + nama);
    (typeof fokus === 'string' ? form.elements[fokus] : form.querySelector('input'))?.focus();
  }
}
$('#tab-masuk').onclick = () => ke('masuk');
$('#tab-daftar').onclick = () => ke('daftar');
document.querySelectorAll('[data-ke]').forEach((b) => { b.onclick = () => ke(b.dataset.ke, true); });

async function kirim(jalan, badan) {
  // Batas waktu di atas batas server web ke server game (15 detik),
  // supaya tombol tidak macet sibuk selamanya saat jaringan menggantung.
  const r = await fetch(jalan, {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify(badan), signal: AbortSignal.timeout(20_000),
  });
  const d = await r.json().catch(() => ({}));
  if (!r.ok) throw Object.assign(new Error(d.pesan || 'Ada yang tidak beres. Coba lagi.'), { sebab: d.sebab });
  return d;
}
const isiForm = (form) => Object.fromEntries(new FormData(form).entries());
/** Galat jaringan dari peramban berbahasa Inggris; tampilkan yang ramah. */
const pesanGalat = (err) => (err instanceof TypeError || err?.name === 'TimeoutError'
  ? 'Koneksi bermasalah. Cek internetmu, lalu coba lagi.' : err.message);

function tangani(id, jalan, sesudah, gagal) {
  const form = $('#form-' + id);
  form.onsubmit = async (e) => {
    e.preventDefault();
    if (form.dataset.sibuk) return;
    form.dataset.sibuk = '1';
    const tombol = form.querySelector('button[type=submit]');
    // aria-disabled, bukan disabled: disabled menjatuhkan fokus keyboard ke body
    tombol.setAttribute('aria-disabled', 'true'); tampilPesan('');
    try { await sesudah(await kirim(jalan, isiForm(form)), form); bersihkanRahasia(); }
    catch (err) { if (!gagal?.(err, form)) tampilPesan(pesanGalat(err)); }
    finally { delete form.dataset.sibuk; tombol.removeAttribute('aria-disabled'); }
  };
}
tangani('masuk', '/api/pemain/masuk', () => muatProfil(true), (err, form) => {
  // PIN-nya benar, tinggal verifikasi: langsung dibawa ke sana
  if (err.sebab !== 'verifikasi') return false;
  const u = isiForm(form).username.trim();
  ke('verifikasi', u.includes('@') ? 'username' : 'code');
  if (!u.includes('@')) $('#form-verifikasi').username.value = u;
  tampilPesan('Email akun ini belum diverifikasi. Masukkan kode dari email, atau tekan Kirim ulang kode.');
  return true;
});
tangani('daftar', '/api/pemain/daftar', (d, form) => {
  const u = isiForm(form).username;
  ke('verifikasi', 'code');
  $('#form-verifikasi').username.value = u;
  tampilPesan(d.pesan, true);
});
tangani('verifikasi', '/api/pemain/verifikasi', () => muatProfil(true));
tangani('lupa', '/api/pemain/lupa', (d, form) => {
  const email = isiForm(form).email;
  ke('atur-ulang', 'code');
  $('#form-atur-ulang').email.value = email;
  tampilPesan(d.pesan, true);
});
tangani('atur-ulang', '/api/pemain/atur-ulang', () => muatProfil(true));
/** Tombol kirim ulang di dua form: isiannya, jalannya, dan ajakannya bila kosong. */
function kirimUlang(tombolId, formId, nama, jalan, ajakan) {
  $(tombolId).onclick = async (e) => {
    const tombol = e.currentTarget, kotak = $(formId).elements[nama];
    if (tombol.getAttribute('aria-disabled')) return;
    const nilai = kotak.value.trim();
    if (!nilai || !kotak.checkValidity()) { tampilPesan(ajakan); kotak.focus(); return; }
    tombol.setAttribute('aria-disabled', 'true');
    try { tampilPesan((await kirim(jalan, { [nama]: nilai })).pesan, true); }
    catch (err) { tampilPesan(pesanGalat(err)); }
    finally { tombol.removeAttribute('aria-disabled'); }
  };
}
kirimUlang('#kirim-ulang', '#form-verifikasi', 'username', '/api/pemain/kirim-ulang', 'Isi username dulu, lalu minta kode baru.');
kirimUlang('#kirim-lupa', '#form-atur-ulang', 'email', '/api/pemain/lupa', 'Isi email terdaftar dulu, lalu minta kode baru.');

const el = (tag, teks, kelas) => {
  const n = document.createElement(tag);
  if (teks != null) n.textContent = teks;
  if (kelas) n.className = kelas;
  return n;
};
const tanggal = (v) => v ? new Date(v).toLocaleDateString('id-ID',
  { day: 'numeric', month: 'long', year: 'numeric' }) : '-';

function gambarRanked(id, r) {
  const kotak = $(id); kotak.replaceChildren();
  if (!r) { kotak.append(el('p', 'Belum main ranked di platform ini.', 'kosong')); return; }
  kotak.append(el('span', r.tingkat, 'tingkat'));
  const poin = el('div', null, 'poin'); poin.textContent = r.poin + ' poin';
  kotak.append(poin);
  const baris = el('div', null, 'baris-angka');
  for (const [label, nilai] of [['Menang', r.menang], ['Kalah', r.kalah], ['Seri', r.seri],
      ['Peringkat', r.peringkat ? '#' + r.peringkat : 'belum masuk papan']]) {
    const s = el('span'); s.append(el('b', String(nilai)), ' ' + label); baris.append(s);
  }
  kotak.append(baris);
}

async function muatProfil(fokus = false) {
  let r, d;
  try {
    r = await fetch('/api/pemain/saya', { signal: AbortSignal.timeout(20_000) });
    if (r.ok) d = await r.json();
  } catch { return false; }   // jaringan gagal: form masuk tetap tampil, bukan galat tak tertangani
  if (r.status === 401) ingatNama('');
  if (!r.ok) { $('#profil').hidden = true; $('#kotak-auth').hidden = false; return false; }
  $('#kotak-auth').hidden = true;
  $('#profil').hidden = false;
  $('#p-username').textContent = d.username;
  ingatNama(d.username);
  // Lencana mengikuti keadaan akun dari server, bukan tulisan tetap:
  // akun yang belum verifikasi tidak boleh mengaku sudah terverifikasi.
  $('#p-email').hidden = !d.emailVerified;
  if (d.sebagian) tampilPesanProfil('Sebagian data belum termuat dari server game. Angka kosong di bawah belum tentu benar, coba muat ulang sebentar lagi.', false, false);
  $('#p-meta').textContent = 'Main di ' + (d.platform === 'pc' ? 'PC' : 'HP') +
    ' lewat web ini, akun sejak ' + tanggal(d.sejak) + '.';
  gambarRanked('#ranked-mobile', d.ranked.mobile);
  gambarRanked('#ranked-pc', d.ranked.pc);
  const st = $('#statistik'); st.replaceChildren();
  for (const [label, nilai] of [['Laga online', d.statistik.lagaOnline], ['Gol', d.statistik.gol],
      ['Menang', d.statistik.menang], ['Kalah', d.statistik.kalah], ['Seri', d.statistik.seri]]) {
    const kotak = el('div'); kotak.append(el('b', String(nilai ?? 0)), el('span', label)); st.append(kotak);
  }
  const riwayat = $('#riwayat'); riwayat.replaceChildren();
  if (!d.riwayat.length) riwayat.append(el('li', 'Belum ada laga online tercatat. Main Seru-seruan atau Ranked di game, hasilnya muncul di sini.'));
  for (const x of d.riwayat) {
    const li = el('li');
    const hasil = ['menang', 'kalah', 'seri'].includes(x.hasil) ? x.hasil : 'seri';
    li.append(el('span', hasil.toUpperCase(), 'hasil ' + hasil));
    const tengah = el('div');
    tengah.append(el('b', (x.lawan || 'Lawan') + '  ' + (x.skorSaya ?? '-') + ' - ' + (x.skorLawan ?? '-')));
    tengah.append(el('small', [x.mode === 'ranked' ? 'Ranked' : 'Seru-seruan',
      x.platform === 'pc' ? 'PC' : 'HP', tanggal(x.waktu)].join(', ')));
    li.append(tengah);
    if (x.poin) li.append(el('span', (x.poin > 0 ? '+' : '') + x.poin + ' poin', 'kanan'));
    riwayat.append(li);
  }
  if (fokus) $('#p-username').focus();
  const hadiah = $('#hadiah'); hadiah.replaceChildren();
  const angka = $('#hadiah-angka');
  angka.hidden = !d.belumDiambil; angka.textContent = d.belumDiambil + ' belum diambil';
  if (!d.hadiah.length) hadiah.append(el('li', 'Kotak hadiah masih kosong. Hadiah misi, musim, dan event masuk ke sini.'));
  for (const h of d.hadiah) {
    const li = el('li');
    const tengah = el('div');
    tengah.append(el('b', h.judul || 'Hadiah'));
    tengah.append(el('small', [h.koin ? h.koin + ' koin' : '', h.diambil ? 'sudah diambil' : 'belum diambil',
      tanggal(h.waktu || h.dibuatPada)].filter(Boolean).join(', ')));
    li.append(tengah);
    if (!h.diambil && h.id) {
      const tombol = el('button', 'Ambil', 'biasa kanan');
      tombol.onclick = async () => {
        if (tombol.getAttribute('aria-disabled')) return;
        tombol.setAttribute('aria-disabled', 'true');
        try {
          const d = await kirim('/api/pemain/klaim', { id: h.id });
          await muatProfil();
          tampilPesanProfil(d.pesan, true);
        } catch (err) { tombol.removeAttribute('aria-disabled'); tampilPesanProfil(pesanGalat(err)); }
      };
      li.append(tombol);
    }
    hadiah.append(li);
  }
  return true;
}

$('#keluar').onclick = async (e) => {
  // tombolnya ditangkap dulu: e.currentTarget kosong sesudah await,
  // membacanya di sana membuat keluar macet dan profil tetap tampil
  const tombol = e.currentTarget;
  if (tombol.getAttribute('aria-disabled')) return;
  tombol.setAttribute('aria-disabled', 'true');
  try { await kirim('/api/pemain/keluar', {}); }
  catch (err) {
    // server belum menutup sesinya: jangan mengaku sudah keluar,
    // kue sesinya masih hidup dan muat ulang akan masuk lagi sendiri
    tombol.removeAttribute('aria-disabled');
    tampilPesanProfil('Belum bisa keluar. ' + pesanGalat(err));
    return;
  }
  tombol.removeAttribute('aria-disabled');
  bersihkanRahasia();
  ingatNama('');
  $('#profil').hidden = true; $('#kotak-auth').hidden = false; ke('masuk');
  tampilPesan('Sudah keluar. Sampai jumpa di lapangan.', true);
  $('#tab-masuk').focus();
};
$('#buka-hapus').onclick = () => {
  $('#form-hapus').hidden = false; $('#buka-hapus').hidden = true;
  $('#buka-hapus').setAttribute('aria-expanded', 'true');
  $('#form-hapus').elements.pin.focus();
};
$('#batal-hapus').onclick = () => {
  bersihkanRahasia();
  $('#form-hapus').querySelector('[type=checkbox]').checked = false;
  $('#form-hapus').hidden = true; $('#buka-hapus').hidden = false;
  $('#buka-hapus').setAttribute('aria-expanded', 'false');
  $('#buka-hapus').focus();
};
$('#form-hapus').onsubmit = async (e) => {
  e.preventDefault();
  const tombol = e.target.querySelector('button[type=submit]');
  if (tombol.getAttribute('aria-disabled')) return;
  tombol.setAttribute('aria-disabled', 'true');
  try {
    const d = await kirim('/api/pemain/hapus', { pin: isiForm(e.target).pin });
    bersihkanRahasia();
    ingatNama('');
    $('#profil').hidden = true; $('#kotak-auth').hidden = false; ke('daftar');
    tampilPesan(d.pesan, true);
    $('#tab-daftar').focus();
  } catch (err) { tampilPesanProfil(pesanGalat(err)); }
  finally { tombol.removeAttribute('aria-disabled'); }
};

if (new URLSearchParams(location.search).get('tab') === 'daftar') ke('daftar');
muatProfil();
