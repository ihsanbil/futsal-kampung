// Pengumuman dari panel admin: modal di tengah layar, atau baris tipis di atas halaman.
// Modalnya muncul sekali untuk tiap pengumuman. Kalau pengunjung sedang mengetik, sedang main, atau membuka jendela lain, ditunggu dulu sampai selesai.
{
  const $ = (s) => document.querySelector(s);
  const TOMBOL = { tutup: { ikon: 'check', nama: 'Oke' }, unduh: { ikon: 'download-simple', nama: 'Unduh' }, donasi: { ikon: 'heart', nama: 'Donasi' }, tautan: { ikon: 'arrow-square-out', nama: 'Buka' } };
  const modal = $('#umumkan'), pratinjau = parent !== self && location.search === '?pratinjau';
  let kini = null, jam, sentuh = 0;

  const kunci = (p) => [p.judul, p.teks, p.aksi, p.tautan, p.tombol].join('\n');
  const aksi = (p) => ((p.aksi === 'tautan' && !p.tautan) || (p.aksi === 'donasi' && $('.ke-donasi').hidden) ? 'tutup' : p.aksi);
  /** Tombol atau tautan untuk satu pengumuman. */
  const pencet = (p, kelas, kata) => {
    // unduh ikut tombol kepala: sudah diarahkan per perangkat, Windows dapat versi PC bukan APK
    const a = aksi(p), href = { unduh: $('.ke-unduh').href, tautan: p.tautan }[a], e = document.createElement(href ? 'a' : 'button');
    e.className = kelas;
    e.textContent = kata;
    if (href) e.href = href; else e.type = 'button';
    if (a === 'tautan' && new URL(p.tautan).origin !== location.origin) { e.target = '_blank'; e.rel = 'noopener'; }
    e.onclick = () => { if (modal.open && !pratinjau) modal.close(); if (a === 'donasi') $('.ke-donasi').click(); };
    return e;
  };
  const isi = (p) => {
    $('#u-judul').textContent = p.judul || 'Pengumuman';
    $('#u-teks').textContent = p.teks;
    const { ikon: gambar, nama } = TOMBOL[aksi(p)], tombol = pencet(p, 'unduh', p.tombol || nama);
    tombol.insertAdjacentHTML('afterbegin', ikon(gambar));
    $('#u-aksi').replaceChildren(tombol);
  };
  const sibuk = () => $('dialog[open]') || document.activeElement?.matches('input:not([type=radio]),textarea') || Date.now() - sentuh < 2500;
  for (const k of ['pointerdown', 'pointerup', 'keydown']) addEventListener(k, () => { sentuh = Date.now(); }, { passive: true });

  const tampilkan = () => {
    clearTimeout(jam);
    const p = kini, ada = p.tampil && p.teks;
    $('#umum').hidden = !ada || p.bentuk !== 'baris';
    if (ada && p.bentuk === 'baris') $('#umum span').replaceChildren(aksi(p) === 'tutup' ? p.teks : pencet(p, '', p.teks));
    if (!ada || p.bentuk !== 'modal') { if (modal.open) modal.close(); return; }
    if (pratinjau) { isi(p); modal.setAttribute('open', ''); return; }         // tanpa showModal: itu merebut ketikan dari panelnya
    if (Simpan.baca('umum', '') === kunci(p)) return;
    isi(p);
    if (modal.open) return;
    if (sibuk()) { jam = setTimeout(tampilkan, 1000); return; }
    modal.showModal();
  };
  const terima = (p) => { if (!p || JSON.stringify(p) === JSON.stringify(kini)) return; kini = p; clearTimeout(jam); if (pratinjau || p.bentuk === 'baris') tampilkan(); else jam = setTimeout(tampilkan, 700); };
  modal.addEventListener('close', () => { if (!pratinjau && kini.tampil) Simpan.tulis('umum', kunci(kini)); });
  modal.addEventListener('click', (e) => { if (e.target === modal) modal.close(); });
  modal.querySelector('.tutup').onclick = () => modal.close();

  // modal dari simpanan kunjungan lalu tidak dipakai, supaya pengumuman lama tidak sempat muncul
  if (!pratinjau) document.addEventListener('atur', (e) => { const p = e.detail.atur.pengumuman; if (!e.detail.lama || p?.bentuk === 'baris') terima(p); });
  document.addEventListener('kabar', (e) => { if (!pratinjau) terima(e.detail.pengumuman); });
  if (pratinjau) addEventListener('message', (e) => { if (e.origin === location.origin && e.source === parent && e.data?.atur) { const p = e.data.atur.pengumuman; terima({ ...p, tampil: e.data.umum || (p.tampil && p.bentuk === 'baris') }); } });
}
