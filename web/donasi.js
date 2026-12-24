// Papan donatur dan modal donasi. Isinya datang lewat atur.js: papan terisi sendiri dari Saweria, setelannya dari panel admin.
{
  const $ = (s) => document.querySelector(s);
  const rupiah = (n) => 'Rp' + n.toLocaleString('id-ID');
  const singkat = (n) => (n >= 1e6 ? `${(n / 1e6).toLocaleString('id-ID')} juta` : `${(n / 1000).toLocaleString('id-ID')} ribu`);
  let urutan = [], buka = false;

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
  const nama = $('#d-nama'), jumlah = $('#d-jumlah');
  const angka = () => Number(jumlah.value.replace(/\D/g, '')) || 0;
  const contoh = () => {
    const n = angka(), aku = nama.value.trim();
    const lama = urutan.find((o) => o.nama.toLowerCase() === aku.toLowerCase());
    const total = n + (lama ? lama.jumlah : 0);
    const no = urutan.filter((o) => o !== lama && o.jumlah >= total).length + 1;
    $('#d-contoh').replaceChildren(baris(no, { nama: aku || 'Namamu', jumlah: total }, 'kamu'));
    document.querySelectorAll('#d-pilih .pil').forEach((b) => b.setAttribute('aria-pressed', +b.dataset.n === n));
  };
  const isiJumlah = (n) => { jumlah.value = n ? n.toLocaleString('id-ID') : ''; contoh(); };
  $('#d-pilih').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) isiJumlah(+b.dataset.n); });
  jumlah.addEventListener('input', () => isiJumlah(Math.min(angka(), 100000000)));
  nama.addEventListener('input', contoh);
  nama.value = Simpan.baca('nama', '');

  const lanjut = $('#d-lanjut');
  lanjut.addEventListener('click', () => { if (buka) Simpan.tulis('nama', nama.value.trim()); });
  const kotak = $('#donasi');
  document.querySelectorAll('[data-donasi]').forEach((b) => { b.onclick = () => { contoh(); kotak.showModal(); }; });
  kotak.addEventListener('click', (e) => { if (e.target === kotak) kotak.close(); });
  $('#donasi .tutup').onclick = () => kotak.close();

  const pasang = (d, papan) => {
    buka = d.status === 'buka' && Boolean(d.tautan);
    document.querySelectorAll('[data-donasi]').forEach((b) => { b.hidden = d.status === 'sembunyi'; });
    pasangPapan(papan, d.baris, d.total);
    document.querySelectorAll('#d-pilih .pil').forEach((b) => b.remove());
    $('#d-pilih').insertAdjacentHTML('beforeend', d.jumlah.map((n) => `<button type="button" class="pil" data-n="${n}">${singkat(n)}</button>`).join(''));
    isiJumlah(angka() || d.jumlah[Math.min(1, d.jumlah.length - 1)]);
    if (buka) lanjut.href = d.tautan; else lanjut.removeAttribute('href');
    lanjut.toggleAttribute('aria-disabled', !buka);
    if (!buka) lanjut.setAttribute('aria-disabled', 'true');
    lanjut.querySelector('span').textContent = buka ? 'Lanjut ke Saweria' : 'Segera dibuka';
    lanjut.querySelector('svg').toggleAttribute('hidden', !buka);
    $('#d-catat').textContent = buka ? 'Isi nama dan jumlah yang sama di Saweria. Namamu tertulis di papan setelah lunas.' : '';
  };
  pasang({ status: 'segera', tautan: '', jumlah: [5000, 10000, 25000, 50000, 100000, 200000], baris: 10, total: true }, { orang: 0, total: 0, urutan: [] });
  document.addEventListener('atur', (e) => pasang(e.detail.atur.donasi, e.detail.papan));
}
