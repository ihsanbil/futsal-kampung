// Pencapaian: terbuka saat pengunjung mencoba sesuatu, disimpan di perangkatnya sendiri.
const CAPAI = [
  ['gol', 'Gol pertama', 'Cetak gol di adu penalti', 'bola'],
  ['pojok', 'Sarang laba-laba', 'Cetak gol ke pojok atas', 'sudut'],
  ['lengkung', 'Pisang', 'Cetak gol dengan bola melengkung', 'lengkung'],
  ['lima', 'Lima dari lima', 'Semua tendangan masuk', 'bintang'],
  ['keliling', 'Keliling lapangan', 'Cetak gol di keempat lapangan', 'peta'],
  ['seragam', 'Perancang seragam', 'Ganti warna kaus, celana, dan aksen', 'kaus'],
  ['hp', 'HP lolos', 'HP-mu memenuhi syarat', 'hp'],
  ['unduh', 'Siap tanding', 'Tekan tombol unduh', 'unduh'],
];
const IKON = {
  bola: 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm0 5 4 3-1.5 4.7h-5L8 10z',
  sudut: 'M3 3h18v18h-3V6H6v15H3zm9 5a3 3 0 1 1 0 6 3 3 0 0 1 0-6z',
  lengkung: 'M4 21C3 11 8 5 15 5V2l6 5-6 5V9C10 9 7 13 8 21z',
  bintang: 'm12 2 3 6.6 7 .8-5.2 4.8 1.5 7L12 17.600l-6.300 3.600 1.500-7L2 9.400l7-.8z',
  peta: 'M3 5h18v14H3zm3 3v8h5V8zm7 0v8h5V8z',
  kaus: 'm8 3-6 4 2.500 4L7 10v11h10V10l2.500 1L22 7l-6-4c-1 2-7 2-8 0z',
  hp: 'M7 2h10a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zm1 3v12h8V5z',
  unduh: 'M10 3h4v8h4l-6 6-6-6h4zM4 19h16v2H4z',
};
const Simpan = {
  baca(k, asal) { try { return JSON.parse(localStorage.getItem('futsal27.' + k)) ?? asal; } catch { return asal; } },
  tulis(k, v) { try { localStorage.setItem('futsal27.' + k, JSON.stringify(v)); } catch { /* mode tersembunyi */ } },
};
const dapat = new Set(Simpan.baca('capai', []));

const kotakCapai = ([id, nama, arti, ikon]) =>
  `<div class="capai${dapat.has(id) ? ' dapat' : ''}"><svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" fill-rule="evenodd" d="${IKON[ikon]}"/></svg><span><b>${nama}</b>${arti}</span></div>`;

function gambarCapai() {
  document.getElementById('hitung').textContent = `${dapat.size}/${CAPAI.length}`;
  document.getElementById('batang').style.width = `${dapat.size / CAPAI.length * 100}%`;
  document.getElementById('daftar').innerHTML = CAPAI.map((c) => `<li>${kotakCapai(c)}</li>`).join('');
}

function raih(id) {
  if (dapat.has(id)) return;
  dapat.add(id);
  Simpan.tulis('capai', [...dapat]);
  gambarCapai();
  const k = document.createElement('div');
  k.innerHTML = kotakCapai(CAPAI.find((c) => c[0] === id));
  document.getElementById('kabar').append(k);
  setTimeout(() => k.remove(), 5000);
}

document.getElementById('buka-pencapaian').onclick = () => document.getElementById('pencapaian').showModal();
for (const d of document.querySelectorAll('dialog')) d.addEventListener('click', (e) => { if (e.target === d) d.close(); });
gambarCapai();
