// Isi yang bisa diubah dari panel admin: teks, bagian yang tampil, pengumuman, media sosial, donasi.
// Kalau server tidak menjawab, halaman tetap jalan dengan isi bawaannya.
{
  const $$ = (s) => [...document.querySelectorAll(s)];
  const bawaan = new Map($$('[data-teks]').map((e) => [e, e.textContent]));
  const pratinjau = parent !== self && location.search === '?pratinjau';

  const terapkan = ({ atur, papan, unduhan }) => {
    for (const [e, asal] of bawaan) {
      const t = atur.teks[e.dataset.teks] ?? asal;
      e.textContent = t;
      e.hidden = t === '';
    }
    $$('[data-bagian]').forEach((e) => { e.hidden = atur.bagian[e.dataset.bagian] === false; });
    $$('#menu a').forEach((a) => { a.hidden = atur.bagian[a.hash.slice(1)] === false; });
    $$('[data-sosial]').forEach((a) => { const u = atur.sosial[a.dataset.sosial]; a.hidden = !u; if (u) a.href = u; });
    const { tampil, teks, tautan } = atur.pengumuman, kata = document.querySelector('#umum span');
    document.querySelector('#umum').hidden = !tampil || !teks;
    kata.textContent = teks;
    if (tautan) { const a = document.createElement('a'); a.href = tautan; a.textContent = teks; kata.replaceChildren(a); }
    document.dispatchEvent(new CustomEvent('atur', { detail: { atur, papan, unduhan, pratinjau } }));
  };

  if (pratinjau) {
    addEventListener('message', (e) => {
      if (e.origin !== location.origin || e.source !== parent) return;
      if (e.data.atur) terapkan(e.data);
      const ke = e.data.ke && document.querySelector(e.data.ke);          // bukan scrollIntoView: itu ikut menggeser halaman panelnya
      if (ke) scrollTo({ top: ke.getBoundingClientRect().top + scrollY - 84 });
    });
    parent.postMessage({ siap: true }, location.origin);
  } else {
    const lama = Simpan.baca('halaman', null);
    if (lama) try { terapkan(lama); } catch { /* bentuk lama, tunggu yang baru */ }
    fetch('api/halaman').then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then((h) => { terapkan(h); Simpan.tulis('halaman', h); })
      .catch(() => { /* pakai isi bawaan */ });
  }
}
