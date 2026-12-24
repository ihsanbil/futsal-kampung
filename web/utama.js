// Galeri, versi terbaru dari GitHub, isi game, dan cek HP.
{
  const $ = (s) => document.querySelector(s);
  const REPO = 'https://api.github.com/repos/ihsanbil/futsal-kampung/releases/latest';

  // --- unduhan: selalu mengikuti rilis terbaru
  const isi = (s, v) => document.querySelectorAll(s).forEach((e) => { e.textContent = v; });
  const terbit = (r) => {
    isi('[data-versi]', r.versi);
    isi('[data-ukuran]', `${Math.round(r.besar / 1e6)} MB`);
    isi('[data-terbit]', new Date(r.tanggal).toLocaleDateString('id-ID', { day: 'numeric', month: 'long', year: 'numeric' }));
    document.querySelectorAll('[data-unduh]').forEach((a) => { a.href = r.url; });
  };
  fetch(REPO).then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then((r) => {
    const apk = r.assets.find((a) => a.name.endsWith('.apk'));
    if (apk) terbit({ versi: r.tag_name.replace(/^v/, ''), besar: apk.size, tanggal: r.published_at, url: apk.browser_download_url });
  }).catch(() => isi('[data-versi]', 'Lihat di halaman unduhan'));
  document.querySelectorAll('[data-unduh]').forEach((a) => a.addEventListener('click', () => raih('unduh')));

  // --- galeri
  const GAMBAR = [
    { film: 'aset/cuplikan.mp4', besar: 'aset/cuplikan.jpg', ket: 'Trailer' },
    { besar: 'aset/arena.jpg', ket: 'Arena nasional' },
    { besar: 'aset/gang.jpg', ket: 'Gang sore' },
    { besar: 'aset/gor.jpg', ket: 'GOR' },
    { besar: 'aset/malam.jpg', ket: 'Gang malam' },
    { besar: 'aset/karier.jpg', ket: 'Karier pemain' },
    { besar: 'aset/kartu.jpg', ket: 'Kartu merah' },
    { besar: 'aset/menu.jpg', ket: 'Menu utama' },
    { besar: 'aset/tim.jpg', ket: 'Tim Saya' },
    { besar: 'aset/lawan.jpg', ket: 'Pilih lawan' },
  ];
  const diam = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const hemat = diam || (navigator.connection && navigator.connection.saveData);      // jangan memutar sendiri
  let kini = 0;
  $('#jempol').innerHTML = GAMBAR.map((g, i) =>
    `<button data-i="${i}" class="${g.film ? 'film' : ''}" aria-label="${g.ket}"><img src="${g.kecil || g.besar.replace('.jpg', '-kecil.jpg')}" alt="" width="240" height="135"></button>`).join('');
  const tampil = (i, dari = '') => {
    kini = (i + GAMBAR.length) % GAMBAR.length;
    const g = GAMBAR[kini];
    $('#layar').innerHTML = g.film
      ? `<video class="masuk" src="${g.film}" poster="${g.besar}" muted loop playsinline ${hemat ? 'preload="none"' : 'autoplay'}></video><button class="bunyi">${hemat ? 'Putar trailer' : 'Nyalakan suara'}</button>`
      : `<img class="masuk" src="${g.besar}" alt="${g.ket}"><figcaption>${g.ket}</figcaption>`;
    $('#layar').style.cursor = g.film ? 'default' : '';
    document.querySelectorAll('#jempol button').forEach((b, n) => b.setAttribute('aria-pressed', n === kini));
    const b = $(`#jempol [data-i="${kini}"]`);
    if (dari) $('#jempol').scrollTo({ left: b.offsetLeft - $('#jempol').offsetLeft - 120, behavior: diam ? 'auto' : 'smooth' });
  };
  $('#jempol').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) tampil(+b.dataset.i, 'klik'); });
  $('#galeri').addEventListener('keydown', (e) => {
    if (e.key === 'ArrowRight') tampil(kini + 1, 'papan');
    if (e.key === 'ArrowLeft') tampil(kini - 1, 'papan');
  });
  document.querySelectorAll('[data-geser]').forEach((b) => { b.onclick = () => tampil(kini + +b.dataset.geser, 'klik'); });
  // ketukan pertama memutar trailer dari awal dengan suara, berikutnya menyenyapkan
  $('#layar').addEventListener('click', (e) => {
    const t = e.target.closest('.bunyi');
    if (!t) return;
    const v = $('#layar video');
    v.muted = !v.muted && !v.paused;
    if (!v.muted) v.currentTime = 0;
    v.play();
    t.textContent = v.muted ? 'Nyalakan suara' : 'Matikan suara';
  });
  let awal = null;
  $('#layar').addEventListener('pointerdown', (e) => { awal = e.clientX; });
  $('#layar').addEventListener('pointerup', (e) => {
    if (awal === null) return;
    const d = e.clientX - awal;
    awal = null;
    if (Math.abs(d) > 40) return tampil(kini + (d < 0 ? 1 : -1), 'geser');
    const g = GAMBAR[kini];
    if (!g.film) { $('#besar img').src = g.besar; $('#besar img').alt = g.ket; $('#besar').showModal(); }
  });
  $('#layar').style.touchAction = 'pan-y';
  tampil(0);

  // --- isi game
  const FITUR = [
    ['karier', 'Karier pemain', 'aset/karier.jpg', 'Buat satu pemain dan main hanya sebagai dia. Mulai dari bangku cadangan tim RT, minta bola, rebut kepercayaan pelatih, lalu dilirik klub besar sampai timnas.', 'Karier pemain'],
    ['berdua', 'Main berdua', 'aset/lawan.jpg', 'Lawan teman di satu layar pakai stik, atau berdua satu tim. Dua HP juga bisa bertanding lewat WiFi atau hotspot, tanpa internet.', 'Main berdua'],
    ['lapangan', 'Empat lapangan', 'aset/malam.jpg', 'Gang sore, gang malam, GOR, dan arena nasional dengan penonton.', '4 lapangan'],
    ['tim', 'Tim sendiri', 'aset/tim.jpg', 'Atur logo, seragam, wajah, rambut, dan sepatu. Beli pemain baru di bursa transfer.', 'Tim sendiri'],
    ['turnamen', 'Dari gang sampai nasional', 'aset/jalan.jpg', 'Lima piala dengan bagan dan klasemen, 30 babak tantangan, dan latihan yang dinilai dari C sampai S.', 'Turnamen'],
    ['gocek', '29 gocekan', 'aset/gang.jpg', 'Dari stepover sampai rainbow flick, ditambah juggling dan tendangan salto.', 'Gocekan'],
    ['wasit', 'Wasit dan aturan futsal', 'aset/kartu.jpg', 'Dua wasit, kartu kuning dan merah, batas lima pelanggaran, dan aturan empat detik. Kena merah, timmu main empat orang.', 'Aturan futsal'],
    ['komentar', 'Dua komentator', 'aset/gol.jpg', 'Mereka saling menyahut, menyebut nama pemain, gocekan, skor, dan sisa waktu. Setiap gol diputar ulang dari beberapa sudut.', 'Komentator'],
  ];
  $('#fitur').innerHTML = FITUR.map(([id, n, g, t]) => `<article class="fitur" id="f-${id}"><img src="${g}" alt="" loading="lazy" width="1280" height="720"><div><h3>${n}</h3><p>${t}</p></div></article>`).join('');
  $('#tanda').innerHTML = FITUR.map((f) => `<button data-f="${f[0]}">${f[4]}</button>`).join('');
  $('#tanda').addEventListener('click', (e) => {
    const id = e.target.dataset.f;
    if (!id) return;
    const f = $(`#f-${id}`);
    f.scrollIntoView({ block: 'center' });
    f.classList.remove('sorot');
    void f.offsetWidth;
    f.classList.add('sorot');
  });
  const R = [
    ['M12 4a4 4 0 1 1 0 8 4 4 0 0 1 0-8zM4 21c0-5 4-7 8-7s8 2 8 7z', 'Sendiri lawan komputer'],
    ['M8 5a3.500 3.500 0 1 1 0 7 3.500 3.500 0 0 1 0-7zm8 0a3.500 3.500 0 1 1 0 7 3.500 3.500 0 0 1 0-7zM1 20c0-5 3-6.500 7-6.500 1.500 0 2.900.2 4 .8 1.100-.6 2.500-.8 4-.8 4 0 7 1.500 7 6.500z', 'Berdua satu layar'],
    ['M12 18a2 2 0 1 1 0 4 2 2 0 0 1 0-4zM2 9.500l2 2.200a12 12 0 0 1 16 0l2-2.200a15 15 0 0 0-20 0zm4 4.500 2 2.200a6 6 0 0 1 8 0l2-2.200a9 9 0 0 0-12 0z', 'Dua HP lewat WiFi'],
    ['M7 7h10c3 0 5 3 5 7s-1 5-2.500 5S17 16 15.500 16h-7C7 16 6 19 4.500 19S2 18 2 14s2-7 5-7zm0 3v2H5v1.500h2v2h1.500v-2h2V12h-2v-2zm9 .5a1.200 1.200 0 1 0 0 2.400 1.200 1.200 0 0 0 0-2.400zm2.500 2.500a1.200 1.200 0 1 0 0 2.400 1.200 1.200 0 0 0 0-2.400z', 'Stik Bluetooth dan USB'],
    ['M3 3h18v13H8l-5 5zm4 4v2h10V7zm0 4v2h7v-2z', 'Bahasa Indonesia'],
    ['M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM5 6.500 17.500 19 19 17.500 6.500 5z', 'Tanpa pembelian uang asli'],
  ];
  $('#ringkas').innerHTML = R.map(([d, t]) => `<li><svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" fill-rule="evenodd" d="${d}"/></svg>${t}</li>`).join('');
  $('#baru').innerHTML = [
    'Karier pemain: dari cadangan tim RT sampai timnas',
    'Dua wasit di lapangan, dengan kartu kuning dan merah',
    'Dua komentator yang saling menyahut',
    'Musik, sorakan penonton, dan suara tendangan yang baru',
    'Badan pemain dibentuk ulang: tegak, simetris, dan berotot',
    'Kiper terbang dengan dua tangan ke bola',
  ].map((t) => `<li>${t}</li>`).join('');

  // --- cek HP
  const android = /Android (\d+)/.exec(navigator.userAgent);
  $('#c-sistem').value = android ? (+android[1] >= 11 ? '11' : +android[1] >= 7 ? '7' : '6') : '11';
  const ram = navigator.deviceMemory;
  $('#c-ram').value = ram ? (ram >= 8 ? '8' : ram >= 6 ? '6' : ram > 3 ? '4' : '3') : '6';
  const vonis = () => {
    const s = +$('#c-sistem').value;
    const r = +$('#c-ram').value;
    const [ya, j, t] = s === 0 ? [0, 'Belum bisa', 'FUTSAL 27 baru ada untuk Android. Di sini kamu masih bisa main adu penaltinya.']
      : s === 6 ? [0, 'Belum bisa', 'Game ini perlu Android 7.0 ke atas.']
      : r === 3 ? [0, 'Terlalu berat', 'RAM-nya di bawah 4 GB, game bisa tertutup sendiri.']
      : r === 4 ? [1, 'Bisa main', 'Mulai dari grafis Rendah. Tutup aplikasi lain dulu supaya lancar.']
      : r === 6 ? [1, 'Bisa main', 'Mulai dari grafis Sedang, lalu naikkan kalau terasa lancar.']
      : [1, 'Bisa main', 'Mulai dari grafis Tinggi. Kalau tetap lancar, coba Ultra.'];
    $('#vonis').className = `vonis ${ya ? 'ya' : 'tidak'}`;
    $('#vonis').innerHTML = `<b>${j}</b>${t}`;
    return ya;
  };
  $('#cek').addEventListener('submit', (e) => { e.preventDefault(); if (vonis()) raih('hp'); });
  if (android) vonis();
  else $('#vonis').textContent = 'Pilih Android dan RAM HP-mu, lalu tekan Cek.';

  // --- bagian yang sedang dilihat
  const mata = new IntersectionObserver((x) => x.forEach((e) => {
    if (e.isIntersecting) document.querySelectorAll('nav a').forEach((a) => a.toggleAttribute('aria-current', a.hash === `#${e.target.id}`));
  }), { rootMargin: '-45% 0px -50%' });
  document.querySelectorAll('.etalase,#penalti,#seragam,#hp,#pasang').forEach((s) => mata.observe(s));
}
