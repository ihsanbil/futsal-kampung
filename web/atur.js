// Isi yang bisa diubah dari panel admin: teks, bagian yang tampil, media sosial, donasi. Pengumuman ada di umumkan.js.
// Kalau server tidak menjawab, halaman tetap jalan dengan isi bawaannya.
{
  const $$ = (s) => [...document.querySelectorAll(s)];
  const bawaan = new Map($$('[data-teks]').map((e) => [e, e.textContent]));
  const pratinjau = parent !== self && location.search === '?pratinjau';

  const terapkan = ({ atur, papan, unduhan }, lama = false) => {
    for (const [e, asal] of bawaan) {
      const t = atur.teks[e.dataset.teks] ?? asal;
      e.textContent = t;
      e.hidden = t === '';
    }
    $$('[data-bagian]').forEach((e) => { e.hidden = atur.bagian[e.dataset.bagian] === false; });
    // tautan lewati jangan menunjuk bagian yang disembunyikan admin
    document.querySelector('.lewati').href = atur.bagian.penalti === false ? '#atas' : '#penalti';
    $$('[data-tampil]').forEach((e) => { e.hidden = atur[e.dataset.tampil] === false; });
    $$('#menu a').forEach((a) => { a.hidden = atur.bagian[a.hash.slice(1)] === false; });
    $$('[data-sosial]').forEach((a) => { const u = atur.sosial[a.dataset.sosial]; a.hidden = !u; if (u) a.href = u; });
    // sesudah tayang di Play Store, tombol betanya jadi tombol tokonya
    const play = atur.play?.tahap === 'rilis' ? atur.play : null, tombol = document.querySelector('#ke-play');
    tombol.href = play ? play.toko : 'beta/';
    tombol.querySelector('small').textContent = play ? `Versi ${play.versi}` : 'Lewat Play Store';
    if (play) tombol.querySelector('b').textContent = 'Google Play';
    tombol.querySelector('use').setAttribute('href', play ? '#i-google-play-logo' : '#i-users-three');
    document.dispatchEvent(new CustomEvent('atur', { detail: { atur, papan, unduhan, pratinjau, lama } }));
  };

  if (pratinjau) {
    addEventListener('message', (e) => {
      if (e.origin !== location.origin || e.source !== parent) return;
      if (e.data?.atur) terapkan(e.data);
      const ke = e.data?.ke && document.querySelector(e.data.ke);          // bukan scrollIntoView: itu ikut menggeser halaman panelnya
      if (ke) scrollTo({ top: ke.getBoundingClientRect().top + scrollY - 84 });
    });
    parent.postMessage({ siap: true }, location.origin);
  } else {
    const lama = Simpan.baca('halaman', null);
    if (lama) try { terapkan(lama, true); } catch { /* bentuk lama, tunggu yang baru */ }
    fetch('api/halaman').then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then((h) => { terapkan(h); Simpan.tulis('halaman', h); })
      .catch(() => { if (!lama) document.dispatchEvent(new CustomEvent('tanpa-setelan')); });
  }
}
