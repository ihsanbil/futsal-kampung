// Menu, trailer, versi terbaru dari GitHub, empat lapangan, layar game, dan cek HP.
const ikon = (n) => `<svg class="ik" aria-hidden="true"><use href="#i-${n}"/></svg>`;
/** Tombol berisi ikon saja; `nama` dibaca pembaca layar dan muncul saat ditunjuk tetikus. */
const pasangIkon = (tombol, i, nama) => { tombol.innerHTML = i; tombol.setAttribute('aria-label', nama); tombol.title = nama; };
const Simpan = {
  baca(k, asal) { try { return JSON.parse(localStorage.getItem('futsal27.' + k)) ?? asal; } catch { return asal; } },
  tulis(k, v) { try { localStorage.setItem('futsal27.' + k, JSON.stringify(v)); } catch { /* mode tersembunyi */ } },
};
const TENANG = matchMedia('(prefers-reduced-motion: reduce)').matches;
{
  const $ = (s) => document.querySelector(s);

  // --- tombol Masuk: kalau sudah masuk, yang tertulis namanya. Halaman masuk yang memastikan sesinya masih hidup.
  const namaku = Simpan.baca('pemain', '');
  if (typeof namaku === 'string' && namaku) {
    $('.ke-akun span').textContent = namaku;
    $('.ke-akun').setAttribute('aria-label', `Akun ${namaku}`);
    $('.ke-akun').classList.add('sudah');
  }

  // --- menu di HP
  const menu = $('#menu'), tombolMenu = $('.buka-menu');
  const buka = (ya) => { menu.classList.toggle('buka', ya); tombolMenu.setAttribute('aria-expanded', ya); tombolMenu.innerHTML = ya ? ikon('x') : ikon('list'); };
  // tautan menu ada sebelum tombolnya di DOM: tanpa ini Tab dari tombol
  // menu melompat ke isi halaman dan tautan menu tidak terjangkau maju
  tombolMenu.onclick = () => {
    const ya = !menu.classList.contains('buka');
    buka(ya);
    if (ya) menu.querySelector('a')?.focus();
  };
  menu.addEventListener('click', () => buka(false));
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && menu.classList.contains('buka')) { buka(false); tombolMenu.focus(); }
  });
  $('.kepala').addEventListener('focusout', (e) => {
    if (!e.currentTarget.contains(e.relatedTarget)) buka(false);
  });

  // --- unduhan: lewat server supaya terhitung, lalu diteruskan ke APK terbaru. Kalau servernya tidak menjawab, langsung ke GitHub.
  const RILIS = $('.versi [data-unduh=""]').href, PC = $('[data-unduh=windows]').href;
  let apkBaru = '', lewatServer = false, adaPc = true;
  const arah = () => document.querySelectorAll('[data-unduh]').forEach((a) => {
    // tombol di kepala halaman tidak menyebut perangkatnya: di Windows langsung versi PC
    const berkas = a.dataset.unduh || (a.closest('.kepala') && adaPc && /Windows NT/.test(navigator.userAgent) ? 'windows' : '');
    a.href = lewatServer ? 'api/unduh' + (berkas && '?berkas=' + berkas) : berkas === 'windows' ? PC : berkas ? a.href : apkBaru || RILIS;
  });
  document.addEventListener('atur', (e) => { lewatServer = true; adaPc = e.detail.atur.pc !== false; tampilHitungan = e.detail.atur.hitungan !== false; arah(); tulisHitungan(e.detail.unduhan); });

  // --- papan angka unduhan: angkanya dibalik satu-satu kalau ada yang baru mengunduh
  let hitungan = 0, tampilHitungan = true;
  const tulisHitungan = (n) => {
    if (Number.isInteger(n)) hitungan = n;
    $('#hitungan').hidden = !tampilHitungan || !hitungan;
    const kata = hitungan.toLocaleString('id-ID'), wadah = $('#angka'), lama = [...wadah.children].map((e) => e.textContent).join('');
    if (kata === lama) return;
    $('#hitungan .sembunyi').textContent = kata;
    wadah.replaceChildren(...[...kata].map((h, i) => {
      const e = document.createElement(h === '.' ? 'i' : 'b');
      e.textContent = h;
      if (lama && lama.at(i - kata.length) !== h) e.className = 'balik';
      return e;
    }));
  };
  document.addEventListener('kabar', (e) => tulisHitungan(e.detail.unduhan));
  const isi = (s, v) => document.querySelectorAll(s).forEach((e) => { e.textContent = v; });
  // Hasil GitHub disimpan sejam: kuota API tanpa token kecil dan dipakai
  // bersama satu alamat IP, jadi jangan ditanya tiap halaman dibuka.
  const pakaiRilis = (r) => {
    if (!r?.apk) return;
    isi('[data-versi]', r.versi);
    isi('[data-ukuran]', `${r.ukuran} MB`);
    isi('[data-terbit]', `, terbit ${new Date(r.terbit).toLocaleDateString('id-ID', { day: 'numeric', month: 'long', year: 'numeric' })}`);
    apkBaru = r.apk;
    arah();
  };
  const rilisLama = Simpan.baca('rilis', null);
  if (rilisLama && Date.now() - rilisLama.waktu < 3_600_000) pakaiRilis(rilisLama);
  else fetch('https://api.github.com/repos/ihsanbil/futsal-kampung/releases/latest', { signal: AbortSignal.timeout(8000) }).then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then((r) => {
    const apk = r.assets.find((a) => a.name.endsWith('.apk'));
    if (!apk) return;
    const simpan = { waktu: Date.now(), versi: r.tag_name.replace(/^v/, ''), ukuran: Math.round(apk.size / 1e6), terbit: r.published_at, apk: apk.browser_download_url };
    Simpan.tulis('rilis', simpan);
    pakaiRilis(simpan);
  }).catch(() => { pakaiRilis(rilisLama); /* tautan bawaan membuka halaman rilis terbaru */ });

  // --- trailer: jalan tanpa suara; ketukan pertama memutar dari awal dengan suara
  const film = $('#film video');
  const hemat = TENANG || navigator.connection?.saveData;
  const tulis = () => {
    const [i, n] = film.paused ? [ikon('play'), 'Putar trailer'] : film.muted ? [ikon('speaker-slash'), 'Nyalakan suara'] : [ikon('speaker-high'), 'Matikan suara'];
    pasangIkon($('#bunyi'), i, n);
  };
  $('#bunyi').onclick = () => {
    if (film.paused || film.muted) { film.muted = false; film.currentTime = 0; film.play(); } else film.muted = true;
    tulis();
  };
  // layar penuh: videonya utuh, mulai dari awal dengan suara. iPhone hanya mengenal cara kedua.
  $('#penuh').onclick = () => {
    film.muted = false; film.currentTime = 0; film.play().catch(() => {});
    if (film.requestFullscreen) film.requestFullscreen().then(() => screen.orientation?.lock?.('landscape')).catch(() => {});
    else film.webkitEnterFullscreen?.();
  };
  document.addEventListener('fullscreenchange', () => { film.controls = document.fullscreenElement === film; if (!film.controls) film.muted = true; });
  film.addEventListener('webkitendfullscreen', () => { film.muted = true; });
  ['play', 'pause', 'volumechange'].forEach((k) => film.addEventListener(k, tulis));
  tulis();
  if (!hemat) new IntersectionObserver(([e]) => { if (e.isIntersecting) film.play().catch(() => {}); else film.pause(); }, { threshold: 0.15 }).observe(film);

  // --- empat lapangan: yang ditunjuk melebar
  const tempat = [...document.querySelectorAll('.tempat button')];
  const pilih = (b) => tempat.forEach((x) => x.setAttribute('aria-pressed', x === b));
  tempat.forEach((b) => { b.onclick = () => pilih(b); b.onpointerenter = (e) => { if (e.pointerType === 'mouse') pilih(b); }; });

  // --- layar game
  // gambar mode dimuat duluan saat tombolnya ditunjuk/difokus, supaya
  // kliknya tidak menunggu unduhan gambar (~180 KB) baru berganti
  const muatDulu = (e) => { const b = e.target.closest('button'); if (b) new Image().src = `aset/${b.dataset.id}.jpg`; };
  $('#pilihan').addEventListener('pointerenter', muatDulu, true);
  $('#pilihan').addEventListener('focusin', muatDulu);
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
    const [bisa, kata] = v < 7 ? [false, `HP ini Android ${v}, perlu 7 ke atas`]
      : !ram ? [true, 'Android-nya cocok, pastikan RAM 4 GB ke atas']
      : ram < 4 ? [false, 'RAM di bawah 4 GB, gamenya bisa tertutup sendiri']
      : ram < 6 ? [true, 'HP ini bisa, mulai dari grafis Rendah']
      : ram < 8 ? [true, 'HP ini bisa, mulai dari grafis Sedang']
      : [true, 'HP ini bisa, mulai dari grafis Tinggi'];
    const c = $('#cek-hp');
    c.innerHTML = (bisa ? ikon('check-circle') : ikon('warning')) + '<span></span>';
    c.lastChild.textContent = kata;
    c.className = bisa ? 'cocok' : 'kurang';
    c.hidden = false;
  }

  // --- peramban di dalam TikTok, Threads, Instagram, dan sejenisnya sering memutus unduhan besar: arahkan ke Chrome
  if (android && /; wv\)|musical_ly|Bytedance|Barcelona|Instagram|FBA[NV]|\bLine\//i.test(navigator.userAgent)) {
    $('#dalam-aplikasi').hidden = false;
    $('#dalam-aplikasi a').href = `intent://${location.host}/#Intent;scheme=https;package=com.android.chrome;end`;
  }

  // --- cek berkas APK yang ditolak HP: utuh atau rusak di jalan
  const HASIL = {
    utuh: ['check-circle', 'Berkasnya utuh. Kalau tetap ditolak, sisakan ruang 1 GB, nyalakan ulang HP, lalu pasang lagi.'],
    terpotong: ['warning', 'Unduhannya berhenti di tengah. Hapus berkas ini, lalu unduh ulang lewat Chrome.'],
    rusak: ['warning', 'Berkasnya rusak di jalan. Hapus berkas ini, lalu unduh ulang lewat Chrome.'],
    bukan: ['warning', 'Ini bukan berkas APK. Pilih berkas yang namanya futsal-27.'],
    gagal: ['warning', 'Berkasnya tidak bisa dibaca. Coba pilih lagi dari folder Unduhan.'],
  };
  $('.periksa input').onchange = async (e) => {
    const berkas = e.target.files[0], h = $('#hasil-periksa');
    if (!berkas) return;
    e.target.disabled = true;
    h.className = '';
    h.textContent = 'Memeriksa';
    let jawab;
    try { jawab = await (await import('./periksa.js')).periksaApk(berkas, (n) => { h.textContent = `Memeriksa ${Math.round(n * 100)}%`; }); } catch { jawab = 'gagal'; }
    h.innerHTML = ikon(HASIL[jawab][0]) + '<span></span>';
    h.lastChild.textContent = HASIL[jawab][1];
    h.className = jawab === 'utuh' ? 'cocok' : 'kurang';
    e.target.disabled = false;
    e.target.value = '';
  };
}
