// Papan donatur dan modal donasi. Isi papannya dari /api/papan, yang diisi Saweria sendiri setiap ada donasi masuk.
{
  const SAWERIA = '';      // alamat halaman Saweria, misalnya 'https://saweria.co/nama'. Kosong: donasi belum dibuka.
  const JUMLAH = [5000, 10000, 25000, 50000, 100000, 200000];
  const BARIS = 10;
  const $ = (s) => document.querySelector(s);
  const rupiah = (n) => 'Rp' + n.toLocaleString('id-ID');
  let urutan = [];

  const baris = (no, o, kelas = '') => {
    const tr = document.createElement('tr');
    if (kelas) tr.className = kelas;
    for (const s of [no, o ? o.nama : '', o ? rupiah(o.jumlah) : '']) tr.insertCell().textContent = s;
    return tr;
  };

  // --- papan
  const pasang = (p) => {
    urutan = p.urutan;
    const aku = Simpan.baca('nama', '').toLowerCase();
    $('#baris').replaceChildren(...Array.from({ length: BARIS }, (_, i) => {
      const o = urutan[i];
      return baris(i + 1, o, !o ? 'kosong' : aku && o.nama.toLowerCase() === aku ? 'kamu' : '');
    }));
    $('#k-papan').textContent = !p.orang ? 'Belum ada yang tertulis. Baris pertama masih kosong.'
      : `Terkumpul ${rupiah(p.total)} dari ${p.orang} orang. Terima kasih!`;
  };
  pasang({ orang: 0, total: 0, urutan: [] });
  if (SAWERIA) {
    fetch('api/papan').then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then(pasang)
      .catch(() => { $('#k-papan').textContent = 'Papannya belum bisa dibuka. Coba muat ulang halaman ini.'; });
  }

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
  $('#d-pilih').insertAdjacentHTML('beforeend', JUMLAH.map((n) => `<button type="button" class="pil" data-n="${n}">${n / 1000} ribu</button>`).join(''));
  const isiJumlah = (n) => { jumlah.value = n ? n.toLocaleString('id-ID') : ''; contoh(); };
  $('#d-pilih').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) isiJumlah(+b.dataset.n); });
  jumlah.addEventListener('input', () => isiJumlah(Math.min(angka(), 100000000)));
  nama.addEventListener('input', contoh);
  nama.value = Simpan.baca('nama', '');
  isiJumlah(10000);

  const lanjut = $('#d-lanjut');
  if (SAWERIA) {
    lanjut.href = SAWERIA;
    $('#d-catat').textContent = 'Di Saweria, isi nama dan jumlah yang sama. Bayarnya bisa pakai QRIS atau dompet digital, dan namamu tertulis di papan setelah lunas.';
  } else {
    lanjut.setAttribute('aria-disabled', 'true');
    lanjut.textContent = 'Belum dibuka';
    $('#d-catat').textContent = 'Donasinya dibuka sebentar lagi.';
  }
  lanjut.addEventListener('click', () => { if (SAWERIA) Simpan.tulis('nama', nama.value.trim()); });
  const kotak = $('#donasi');
  document.querySelectorAll('[data-donasi]').forEach((b) => { b.onclick = () => { contoh(); kotak.showModal(); }; });
  kotak.addEventListener('click', (e) => { if (e.target === kotak) kotak.close(); });
  $('#donasi .tutup').onclick = () => kotak.close();
}
