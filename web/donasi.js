// Papan donatur dan modal donasi. Isinya datang lewat atur.js: papan terisi sendiri dari Saweria, setelannya dari panel admin.
{
  const $ = (s) => document.querySelector(s);
  const rupiah = (n) => 'Rp' + n.toLocaleString('id-ID');
  const singkat = (n) => (n >= 1e6 ? `${(n / 1e6).toLocaleString('id-ID')} juta` : `${(n / 1000).toLocaleString('id-ID')} ribu`);
  const MINIMAL = 1000;
  let urutan = [], buka = false, setelan = { baris: 10, total: true };

  const baris = (no, o, kelas = '') => {
    const tr = document.createElement('tr');
    if (kelas) tr.className = kelas;
    for (const s of [no, o ? o.nama : '', o ? rupiah(o.jumlah) : '']) tr.insertCell().textContent = s;
    if (o && no <= 3) { tr.cells[0].innerHTML = ikon('medal') + `<span class="sembunyi">${no}</span>`; tr.classList.add(`juara${no}`); }
    return tr;
  };

  // --- papan
  const pasangPapan = (p, banyak, total) => {
    urutan = p.urutan;
    const aku = Simpan.baca('nama', '').toLowerCase();
    $('#baris').replaceChildren(...Array.from({ length: banyak }, (_, i) => {
      const o = urutan[i];
      return baris(i + 1, o, !o ? 'kosong' : aku && o.nama.toLowerCase() === aku ? 'kamu' : '');
    }));
    const k = $('#k-papan');
    k.textContent = !p.orang ? 'Baris pertama masih kosong.' : total ? `Terkumpul ${rupiah(p.total)} dari ${p.orang} orang. Terima kasih!` : 'Terima kasih!';
  };

  // --- modal: contoh baris di papan mengikuti nama dan jumlah yang diisi
  const nama = $('#d-nama'), jumlah = $('#d-jumlah'), lanjut = $('#d-lanjut');
  const tombol = () => {
    const siap = buka && angka() >= MINIMAL;
    if (siap) lanjut.href = buka; else lanjut.removeAttribute('href');
    if (siap) lanjut.removeAttribute('aria-disabled'); else lanjut.setAttribute('aria-disabled', 'true');
    lanjut.querySelector('span').textContent = siap ? 'Lanjut ke Saweria' : buka ? `Minimal ${rupiah(MINIMAL)}` : 'Segera dibuka';
    lanjut.querySelector('svg').toggleAttribute('hidden', !siap);
  };
  const angka = () => Number(jumlah.value.replace(/\D/g, '')) || 0;
  const contoh = () => {
    const n = angka(), aku = nama.value.trim();
    const lama = urutan.find((o) => o.nama.toLowerCase() === aku.toLowerCase());
    const total = n + (lama ? lama.jumlah : 0);
    const no = urutan.filter((o) => o !== lama && o.jumlah >= total).length + 1;
    $('#d-contoh').replaceChildren(baris(no, { nama: aku || 'Namamu', jumlah: total }, 'kamu'));
    document.querySelectorAll('#d-pilih .pil').forEach((b) => b.setAttribute('aria-pressed', +b.dataset.n === n));
    tombol();
  };
  const isiJumlah = (n) => { jumlah.value = n ? n.toLocaleString('id-ID') : ''; contoh(); };
  $('#d-pilih').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) isiJumlah(+b.dataset.n); });
  jumlah.addEventListener('input', () => isiJumlah(Math.min(angka(), 100000000)));
  nama.addEventListener('input', contoh);
  nama.value = Simpan.baca('nama', '');

  lanjut.addEventListener('click', (e) => { if (!lanjut.href) { e.preventDefault(); jumlah.focus(); } else Simpan.tulis('nama', nama.value.trim()); });
  const kotak = $('#donasi');
  document.querySelectorAll('[data-donasi]').forEach((b) => { b.onclick = () => { contoh(); kotak.showModal(); }; });
  kotak.addEventListener('click', (e) => { if (e.target === kotak) kotak.close(); });
  $('#donasi .tutup').onclick = () => kotak.close();

  const pasang = (d, papan) => {
    buka = d.status === 'buka' && d.tautan;
    setelan = d;
    document.querySelectorAll('[data-donasi]').forEach((b) => { b.hidden = d.status === 'sembunyi'; });
    pasangPapan(papan, d.baris, d.total);
    document.querySelectorAll('#d-pilih .pil').forEach((b) => b.remove());
    $('#d-pilih').insertAdjacentHTML('beforeend', d.jumlah.map((n) => `<button type="button" class="pil" data-n="${n}">${singkat(n)}</button>`).join(''));
    isiJumlah(angka() || d.jumlah[Math.min(2, d.jumlah.length - 1)]);
    $('#d-catat').textContent = buka ? 'Isi nama dan jumlah yang sama di Saweria. Namamu tertulis di papan setelah lunas.' : '';
  };
  pasang({ status: 'segera', tautan: '', jumlah: [1000, 5000, 10000, 25000, 50000, 100000], baris: 10, total: true }, { orang: 0, total: 0, urutan: [] });
  // server setelan tidak menjawab dan orangnya baru pertama datang: donasi tetap bisa, jangan ditulis "Segera dibuka"
  document.addEventListener('tanpa-setelan', () => pasang({ ...setelan, status: 'buka', tautan: 'https://saweria.co/haqstudio' }, { orang: 0, total: 0, urutan: [] }));
  document.addEventListener('atur', (e) => pasang(e.detail.atur.donasi, e.detail.papan));
  document.addEventListener('kabar', (e) => { if (e.detail.papan) pasangPapan(e.detail.papan, setelan.baris, setelan.total); });      // donasi baru, langsung dari server
}
