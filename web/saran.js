// Kolom saran dan kritik. Komentar baru dan balasan datang sendiri lewat langsung.js.
{
  const $ = (s) => document.querySelector(s);
  const JENIS = { saran: { ikon: 'lightbulb', nama: 'Saran' }, kritik: { ikon: 'megaphone', nama: 'Kritik' } };
  const daftar = $('#s-daftar'), form = $('#s-form'), isi = $('#s-isi'), nama = $('#s-nama'), kirim = form.querySelector('button'), salah = $('#s-salah');
  const semua = new Map();                       // id -> { k, li }
  const buat = (tag, kelas, teks) => { const e = document.createElement(tag); if (kelas) e.className = kelas; if (teks) e.textContent = teks; return e; };

  // --- waktu: "baru saja", "5 menit lalu", lalu tanggal
  const lama = (w) => {
    const m = Math.floor((Date.now() - new Date(w)) / 60_000);
    if (m < 1) return 'baru saja';
    if (m < 60) return `${m} menit lalu`;
    if (m < 1440) return `${Math.floor(m / 60)} jam lalu`;
    return new Date(w).toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' });
  };
  setInterval(() => { if (document.hidden) return; for (const { k, li } of semua.values()) li.querySelector('time').textContent = lama(k.waktu); }, 30_000);

  // --- daftar
  const lembar = (k) => {
    const li = buat('li'), kepala = buat('p', 'dari'), jenis = JENIS[k.jenis] ?? JENIS.saran, tanda = buat('span', `jenis ${k.jenis}`);
    const waktu = buat('time', '', lama(k.waktu));
    waktu.dateTime = k.waktu;
    tanda.innerHTML = ikon(jenis.ikon);
    tanda.append(jenis.nama);
    kepala.append(buat('b', '', k.nama), waktu, tanda);
    li.append(kepala, buat('p', 'kata', k.isi));
    if (k.balasan) {
      const b = buat('div', 'balasan'), p = buat('p', 'dari');
      p.innerHTML = '<img src="aset/haq-ikon.svg" width="24" height="24" alt=""><b>Haq Studio</b>';
      b.append(p, buat('p', 'kata', k.balasan));
      li.append(b);
    }
    return li;
  };
  const pasang = (k, baru = false) => {
    const ada = semua.get(k.id);
    if (ada && JSON.stringify(ada.k) === JSON.stringify(k)) return false;
    const li = lembar(k);
    if (baru) li.classList.add('baru');
    if (ada) ada.li.replaceWith(li);
    else {
      const bawah = [...semua.keys()].filter((id) => id < k.id);
      daftar.insertBefore(li, bawah.length ? semua.get(Math.max(...bawah)).li : null);
    }
    semua.set(k.id, { k, li });
    return !ada;
  };
  const buang = (id) => { semua.get(id)?.li.remove(); semua.delete(id); };
  const rapikan = () => { $('#s-kosong').hidden = semua.size > 0; };
  /** Dua puluh terbaru dari server. Yang sudah dihapus selagi sambungan putus ikut hilang. */
  const terbaru = ({ komentar, lagi }) => {
    const ada = new Set(komentar.map((k) => k.id)), batas = lagi ? komentar.at(-1).id : 0, pertama = !semua.size;
    for (const id of [...semua.keys()]) if (id >= batas && !ada.has(id)) buang(id);
    for (const k of komentar) pasang(k, !pertama);
    if (pertama || !lagi) $('#s-lama').hidden = !lagi;
    rapikan();
  };
  $('#s-lama').onclick = async (e) => {
    const tombol = e.currentTarget;
    if (tombol.getAttribute('aria-disabled')) return;
    tombol.setAttribute('aria-disabled', 'true');
    const berfokus = document.activeElement === tombol;
    try {
      const { komentar, lagi } = await (await fetch(`api/komentar?sebelum=${Math.min(...semua.keys())}`)).json();
      for (const k of komentar) pasang(k);
      tombol.hidden = !lagi;
    } catch { /* tombolnya tetap ada untuk dicoba lagi */ }
    tombol.removeAttribute('aria-disabled');
    if (tombol.hidden && berfokus) isi.focus();
  };

  document.addEventListener('kabar', ({ detail: d }) => {
    if (d.jenis === 'awal') terbaru(d);
    if (d.jenis === 'komentar' && pasang(d.komentar, true)) $('#s-kabar').textContent = `Komentar baru dari ${d.komentar.nama}`;
    if (d.jenis === 'hapus') buang(d.id);
    rapikan();
  });

  // --- menulis
  nama.value = Simpan.baca('nama', '');
  isi.value = Simpan.baca('komentar', '');
  const sisa = () => { const n = 500 - [...isi.value].length; $('#s-sisa').textContent = n <= 100 ? `Sisa ${n} huruf` : ''; };
  isi.addEventListener('input', () => { sisa(); salah.textContent = ''; Simpan.tulis('komentar', isi.value); });
  sisa();
  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!isi.value.trim()) { salah.textContent = 'Tulis dulu komentarmu.'; isi.focus(); return; }
    if (form.dataset.sibuk) return;
    form.dataset.sibuk = '1';
    kirim.setAttribute('aria-disabled', 'true');
    salah.textContent = '';
    let r, d = {};
    try {
      r = await fetch('api/komentar', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ nama: nama.value, isi: isi.value, jenis: form.elements.jenis.value }), signal: AbortSignal.timeout(15_000) });
      d = await r.json();
    } catch { /* pesannya di bawah */ }
    delete form.dataset.sibuk;
    kirim.removeAttribute('aria-disabled');
    if (!r?.ok || !d.komentar) { salah.textContent = d.pesan ?? 'Belum terkirim. Cek internetmu, lalu coba lagi.'; return; }
    Simpan.tulis('nama', nama.value.trim());
    Simpan.tulis('komentar', '');
    isi.value = '';
    sisa();
    pasang(d.komentar, true);
    rapikan();
    $('#s-kabar').textContent = 'Komentarmu sudah tayang';
    if (matchMedia('(max-width:900px)').matches) semua.get(d.komentar.id).li.scrollIntoView({ block: 'center', behavior: TENANG ? 'auto' : 'smooth' });
  });
}
