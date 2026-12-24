// Menu, trailer, versi terbaru dari GitHub, empat lapangan, layar game, dan cek HP.
const Simpan = {
  baca(k, asal) { try { return JSON.parse(localStorage.getItem('futsal27.' + k)) ?? asal; } catch { return asal; } },
  tulis(k, v) { try { localStorage.setItem('futsal27.' + k, JSON.stringify(v)); } catch { /* mode tersembunyi */ } },
};
const TENANG = matchMedia('(prefers-reduced-motion: reduce)').matches;
{
  const $ = (s) => document.querySelector(s);

  // --- menu di HP
  const menu = $('#menu');
  const buka = (ya) => { menu.classList.toggle('buka', ya); $('.buka-menu').setAttribute('aria-expanded', ya); };
  $('.buka-menu').onclick = () => buka(!menu.classList.contains('buka'));
  menu.addEventListener('click', () => buka(false));
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape') buka(false); });

  // --- unduhan: selalu mengikuti rilis terbaru
  const isi = (s, v) => document.querySelectorAll(s).forEach((e) => { e.textContent = v; });
  fetch('https://api.github.com/repos/ihsanbil/futsal-kampung/releases/latest').then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then((r) => {
    const apk = r.assets.find((a) => a.name.endsWith('.apk'));
    if (!apk) return;
    isi('[data-versi]', r.tag_name.replace(/^v/, ''));
    isi('[data-ukuran]', `${Math.round(apk.size / 1e6)} MB`);
    isi('[data-terbit]', `, terbit ${new Date(r.published_at).toLocaleDateString('id-ID', { day: 'numeric', month: 'long', year: 'numeric' })}`);
    document.querySelectorAll('[data-unduh]').forEach((a) => { a.href = apk.browser_download_url; });
  }).catch(() => { /* tautan bawaan membuka halaman rilis terbaru */ });

  // --- trailer: jalan tanpa suara; ketukan pertama memutar dari awal dengan suara
  const film = $('#film video');
  const hemat = TENANG || navigator.connection?.saveData;
  const tulis = () => { $('#bunyi').textContent = film.paused ? 'Putar trailer' : film.muted ? 'Nyalakan suara' : 'Matikan suara'; };
  $('#bunyi').onclick = () => {
    if (film.paused || film.muted) { film.muted = false; film.currentTime = 0; film.play(); } else film.muted = true;
    tulis();
  };
  ['play', 'pause', 'volumechange'].forEach((k) => film.addEventListener(k, tulis));
  tulis();
  if (!hemat) new IntersectionObserver(([e]) => { if (e.isIntersecting) film.play().catch(() => {}); else film.pause(); }, { threshold: 0.15 }).observe(film);

  // --- empat lapangan: yang ditunjuk melebar
  const tempat = [...document.querySelectorAll('.tempat button')];
  const pilih = (b) => tempat.forEach((x) => x.setAttribute('aria-pressed', x === b));
  tempat.forEach((b) => { b.onclick = () => pilih(b); b.onpointerenter = (e) => { if (e.pointerType === 'mouse') pilih(b); }; });

  // --- layar game
  const MODE = [
    ['karier', 'Karier pemain', 'Buat satu pemain dan main hanya sebagai dia. Mulai dari bangku cadangan tim RT, rebut kepercayaan pelatih, sampai dipanggil timnas.'],
    ['lawan', 'Lawan teman', 'Berdua di satu layar pakai stik, atau dua HP lewat WiFi tanpa internet. Bisa juga berdua di tim yang sama.'],
    ['jalan', 'Lima piala', 'Piala antar-RT, Liga kelurahan, Turnamen kecamatan, Kejuaraan kota, lalu Piala nasional.'],
    ['tim', 'Tim sendiri', 'Logo, seragam, wajah, rambut, sampai warna sepatu. Pemain baru dibeli di bursa transfer.'],
    ['kartu', 'Aturan futsal asli', 'Dua wasit, batas lima pelanggaran, dan aturan empat detik. Kena kartu merah, timmu tinggal empat orang.'],
  ];
  $('#pilihan').innerHTML = MODE.map(([id, n, t], i) => `<button data-id="${id}" aria-expanded="${!i}"><b>${n}</b><span>${t}</span></button>`).join('');
  $('#pilihan').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    document.querySelectorAll('#pilihan button').forEach((x) => x.setAttribute('aria-expanded', x === b));
    $('#layar').src = `aset/${b.dataset.id}.jpg`;
    $('#layar').alt = `Layar ${b.querySelector('b').textContent}`;
  });

  // --- cek HP, hanya kalau dibuka di Android
  const android = /Android (\d+)/.exec(navigator.userAgent);
  if (android) {
    const v = +android[1], ram = navigator.deviceMemory;
    $('#cek-hp').textContent = v < 7 ? `HP ini memakai Android ${v}. Gamenya perlu Android 7 ke atas.`
      : !ram ? 'HP ini memenuhi syarat Android-nya. Pastikan RAM-nya 4 GB ke atas.'
      : ram < 4 ? 'RAM HP ini di bawah 4 GB. Gamenya bisa tertutup sendiri.'
      : ram < 6 ? 'HP ini bisa. Mulai dari grafis Rendah, dan tutup aplikasi lain dulu.'
      : ram < 8 ? 'HP ini bisa. Mulai dari grafis Sedang, naikkan kalau terasa lancar.'
      : 'HP ini bisa. Mulai dari grafis Tinggi, dan coba Ultra kalau tetap lancar.';
  }
}
