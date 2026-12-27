// Adu penalti. Kamera, gawang, dan kipernya sama dengan yang di game; satuannya meter.
{
  const $ = (s) => document.querySelector(s);
  const kv = $('#kanvas');
  const g = kv.getContext('2d');
  const LEBAR = 1600, TINGGI = 900;      // ukuran foto lapangan
  const FOKUS = 2315;                    // panjang fokus kameranya pada foto itu
  const KAM = 0.75, GAWANG = 10.5, KIPER = 10.1, BOLA = 4.5, JARING = 11.15;
  const R = 0.11, SETENGAH = 1.5, MISTAR = 2;
  const LAP = [['arena', 'Arena'], ['gor', 'GOR'], ['gang', 'Gang sore'], ['gang_malam', 'Gang malam']];
  const LEVEL = [['Mudah', 0.36, 0.33], ['Normal', 0.6, 0.25], ['Sulit', 0.82, 0.18]];   // peluang membaca arah, waktu reaksi
  // tiap jenis terbang: tempat tangan saat terulur penuh (ke samping, tinggi)
  const TERBANG = { terbang_bawah_ki: [1.22, 0.36], terbang_ki: [1.22, 0.92], terbang_dekat_ki: [0.97, 1.55], terbang_atas_ki: [1.03, 1.83] };
  const ULUR = 0.3, LAMA = 0.62;

  const muat = (s) => { const i = new Image(); i.src = s; return i; };
  const foto = {};
  let lembar = null, bola = null, peta = null;
  let lap = 'arena', level = 1;
  let skor = [], keadaan = 'siap', t = 0, tembak = null, kiper = null, jejak = [], bidik = null, serpih = [], lalu = 0, jalan = false, putar = 0;

  // --- suara, dari game
  let bunyi = Simpan.baca('suara', true);
  const kaset = {};
  const main = (n, v = 1) => {
    if (!bunyi) return;
    const a = kaset[n] || (kaset[n] = new Audio(`aset/suara/${n}.mp3`));
    a.currentTime = 0;
    a.volume = v;
    a.play().catch(() => {});
  };
  let omong = null;
  const ucap = (n, banyak) => {
    if (!bunyi) return;
    if (omong) omong.pause();
    omong = kaset[n] || new Audio(`aset/suara/${n}_${1 + Math.floor(Math.random() * banyak)}.mp3`);
    omong.volume = 1;
    omong.play().catch(() => {});
  };

  // --- ruang ke layar
  let sk = 1, ox = 0, oy = 0;
  const ukur = () => {
    const r = kv.getBoundingClientRect();
    const d = Math.min(devicePixelRatio || 1, 2);
    kv.width = Math.round(r.width * d);
    kv.height = Math.round(r.height * d);
    sk = Math.max(kv.width / LEBAR, kv.height / TINGGI);
    ox = kv.width / 2;
    oy = kv.height / 2;
    if (kv.height > TINGGI * sk - 1 && kv.width < LEBAR * sk) oy = kv.height / 2;
  };
  const layar = (x, y, z) => [ox + FOKUS * sk * x / z, oy - FOKUS * sk * (y - KAM + z * 0.00476) / z, FOKUS * sk / z];
  const keGawang = (px, py) => [(px - ox) * GAWANG / (FOKUS * sk), (oy - py) * GAWANG / (FOKUS * sk) + KAM - GAWANG * 0.00476];

  // --- laga
  const papan = () => {
    const gol = skor.filter(Boolean).length;
    $('#papan').innerHTML = Array.from({ length: 5 }, (_, i) => `<i aria-hidden="true" class="${i < skor.length ? (skor[i] ? 'ya' : 'tidak') : i === skor.length ? 'kini' : ''}"></i>`).join('')
      + `<span aria-hidden="true">${gol} gol</span><span class="sembunyi">${gol} gol dari ${skor.length} tendangan</span>`;
  };
  const seru = (s) => { const e = $('#seru'); e.textContent = s; e.classList.remove('nyala'); void e.offsetWidth; e.classList.add('nyala'); };
  const siap = () => { keadaan = 'siap'; t = 0; tembak = null; bidik = null; jejak = []; kiper = { x: 0, klip: 'kiper_siaga', t: 0, sisi: 1 }; };
  const ulang = () => {
    const dariTombol = document.activeElement?.id === 'lagi';
    skor = []; $('#hasil').hidden = true; papan(); siap(); main('peluit', 0.5);
    if (dariTombol) kv.focus();   // tombolnya ikut tersembunyi, fokus jangan jatuh ke body
  };

  /** x, y: titik di bidang gawang. laju 0..1. lengkung: seberapa jauh bola membelok, meter. */
  const tendang = (x, y, laju, lengkung) => {
    y = Math.max(R, y);
    const T = 0.86 - 0.4 * laju;      // lama bola di udara
    tembak = { x, y, T, lengkung, z: BOLA, hasil: null };
    keadaan = 'terbang';
    t = 0;
    main('tendang', 0.8);
    // kiper: membaca arah bola, atau menebak dan terbang lebih dulu
    const [, baca, reaksi] = LEVEL[level];
    const terbaca = Math.random() < baca - 0.12 * Math.min(1, Math.abs(lengkung) / 0.5);
    const mulai = terbaca ? reaksi + Math.random() * 0.12 : 0.06 + Math.random() * 0.1;
    const tengah = Math.abs(x) < 0.5;
    let sisi = Math.sign(x) || 1;
    if (!terbaca) sisi = tengah ? (Math.random() < 0.5 ? 1 : -1) : (Math.random() < 0.72 ? -sisi : sisi);
    let klip, geser = 0;
    if (terbaca && tengah && y > 0.55 && y < 1.9) klip = 'tangkap';
    else {
      let harga = 9;
      const ty = terbaca ? y : 0.3 + Math.random() * 1.2;
      const tx = terbaca ? Math.abs(x) : 1.2;
      for (const [k, [hx, hy]] of Object.entries(TERBANG)) {
        const d = Math.min(0.38, Math.max(-0.45, tx - hx));
        const h = Math.abs(ty - hy) + Math.abs(tx - hx - d);
        if (h < harga) { harga = h; klip = k; geser = d; }
      }
    }
    kiper.rencana = { klip, sisi, geser, mulai, terbaca, laju: Math.min(1.45, Math.max(0.75, ULUR / Math.max(0.12, T - mulai))) };
  };

  const tanganKiper = () => {
    const r = kiper.rencana;
    if (!r) return null;
    if (r.klip === 'tangkap') return { x: kiper.x + tembak.x, y: tembak.y, r: kiper.t > 0.1 ? 0.4 : 0.15 };
    const h = TERBANG[r.klip];
    const m = Math.min(1, kiper.t / ULUR);
    const s = m * m * (3 - 2 * m);
    return { x: kiper.x + r.sisi * (0.35 + (h[0] - 0.35) * s), y: 1.05 + (h[1] - 1.05) * s, r: 0.27 };
  };

  const putuskan = () => {
    const { x, y } = tembak;
    const tiang = Math.abs(Math.abs(x) - SETENGAH) < R * 0.75 && y < MISTAR + R;
    const mistar = Math.abs(y - MISTAR) < R * 0.75 && Math.abs(x) < SETENGAH + R;
    if (tiang || mistar) { tembak.hasil = 'tiang'; main('pantul', 1); ucap('tiang', 2); seru('Kena tiang!'); }
    else if (Math.abs(x) > SETENGAH || y > MISTAR) { tembak.hasil = 'luar'; ucap(y > MISTAR ? 'tinggi' : 'melebar', 1); seru(y > MISTAR ? 'Melambung!' : 'Melebar!'); }
    else {
      const h = tanganKiper();
      const badan = !kiper.rencana.klip.startsWith('terbang') || kiper.t < 0.12 ? Math.abs(x - kiper.x) < 0.3 && y < 1.75
        : Math.abs(x - kiper.x - kiper.rencana.sisi * 0.3) < 0.5 && Math.abs(y - TERBANG[kiper.rencana.klip][1]) < 0.3;
      if ((h && Math.hypot(x - h.x, y - h.y) < h.r + R) || badan) {
        tembak.hasil = kiper.rencana.klip === 'tangkap' ? 'tangkap' : 'tepis';
        main('tepis', 1); ucap('tepis', 4); seru(tembak.hasil === 'tangkap' ? 'Ditangkap!' : 'Ditepis!');
      } else {
        tembak.hasil = 'gol'; main('sorak', 0.6); ucap('gol', 4); seru('Gol!');
        for (let i = 0; i < 70; i++) serpih.push({ x: (Math.random() - 0.5) * 5, y: 3 + Math.random() * 1.5, z: 8 + Math.random() * 3, v: 0.9 + Math.random(), p: Math.random() * 6, w: ['#eaa81c', '#fbf7ee', '#a80f18', '#fff', '#c4161c'][i % 5] });
      }
    }
    // sesudahnya: masuk jaring, memantul, atau lewat
    const a = tembak;
    a.vy = 0;
    if (a.hasil === 'tangkap') { a.vx = 0; a.vz = 0; }
    else if (a.hasil === 'tepis') { a.vx = (Math.sign(x - kiper.x) || 1) * (2.2 + Math.random()); a.vy = 1.6; a.vz = -2.6; }
    else if (a.hasil === 'tiang') { a.vx = -Math.sign(x) * 1.5; a.vy = mistar ? 1 : 0.4; a.vz = -4; }
    else { a.vx = 0; a.vz = 7; }
    a.px = x; a.py = y; a.z = GAWANG;
    skor.push(a.hasil === 'gol');
    papan();
    keadaan = 'sesudah';
    t = 0;
  };

  const tamat = () => {
    const n = skor.filter(Boolean).length;
    const rekor = Math.max(n, Simpan.baca('rekor', 0));
    Simpan.tulis('rekor', rekor);
    keadaan = 'tamat';
    $('#hasil').innerHTML = `<strong>${n} dari 5</strong><p>${n === 5 ? 'Sempurna. Coba kiper Sulit.' : n >= 3 ? 'Rekormu ' + rekor + ' dari 5.' : 'Bidik lebih ke pojok, geser lebih cepat.'}</p>
      <div><button class="biasa ikon-saja" id="lagi" aria-label="Main lagi" title="Main lagi">${ikon('arrow-counter-clockwise')}</button><a class="unduh" data-unduh href="${$('[data-unduh]').href}">${ikon('download-simple')}Unduh</a></div>`;
    $('#hasil').hidden = false;
    $('#lagi').onclick = ulang;
    if (document.activeElement === kv) $('#lagi').focus();   // pemain keyboard langsung sampai ke tombolnya
    main('peluit_panjang', 0.5);
  };

  // --- gambar
  const klipGambar = (n, k, x, y, m, cermin) => {
    const c = peta.klip[n];
    const f = peta.kotak[c[0] + Math.max(0, Math.min(c[1] - 1, k))];
    // f: letak di lembar (x, y, w, h) dan sudut kiri atasnya terhadap kaki kiper (dx, dy), semuanya piksel lembar
    const s = m / peta.skala;
    g.save();
    g.translate(x, y);
    if (cermin) g.scale(-1, 1);
    g.drawImage(lembar, f[0], f[1], f[2], f[3], f[4] * s, f[5] * s, f[2] * s, f[3] * s);
    g.restore();
  };
  const bayangan = (x, z, lebar, pekat) => {
    const [px, py, m] = layar(x, 0, z);
    g.fillStyle = `rgba(4,10,20,${pekat})`;
    g.beginPath();
    g.ellipse(px, py, lebar * m, lebar * m * 0.12, 0, 0, 7);
    g.fill();
  };
  const gambarBola = (x, y, z) => {
    bayangan(x, z, R * (1 + y * 0.3), 0.4 / (1 + y));
    const [px, py, m] = layar(x, y, z);
    const d = R * 2.18 * m;
    const k = ((Math.floor(putar) % 24) + 24) % 24;
    g.drawImage(bola, (k % 6) * 128, Math.floor(k / 6) * 128, 128, 128, px - d / 2, py - d / 2, d, d);
  };
  const gambar = () => {
    g.clearRect(0, 0, kv.width, kv.height);
    const f = foto[lap];
    if (f && f.complete && f.naturalWidth) g.drawImage(f, ox - LEBAR * sk / 2, oy - TINGGI * sk / 2, LEBAR * sk, TINGGI * sk);
    if (!peta || !lembar.complete || !bola.complete) return;
    const a = tembak;
    const belakang = a && a.z > KIPER && a.hasil !== 'tepis' && a.hasil !== 'tangkap';
    if (belakang) gambarBola(a.px, a.py, a.z);
    const n = kiper.klip;
    const lama = n === 'kiper_siaga' ? 1.6 : n === 'tangkap' ? 0.4 : LAMA;
    const k = n === 'kiper_siaga' ? Math.floor(kiper.t / lama * 12) % 12 : Math.floor(kiper.t / lama * peta.klip[n][1]);
    bayangan(kiper.x + (n.startsWith('terbang') ? kiper.sisi * 0.25 * Math.min(1, kiper.t / 0.3) : 0), KIPER, n.startsWith('terbang') ? 0.75 : 0.42, 0.35);
    const [kx, ky, km] = layar(kiper.x, 0, KIPER);
    klipGambar(n, k, kx, ky, km, kiper.sisi < 0);
    if (a && !belakang) gambarBola(a.px ?? 0, a.py ?? R, a.z);
    if (!a) gambarBola(0, R, BOLA);
    if (bidik && keadaan === 'siap') {
      const [bx, by, bm] = layar(bidik.x, bidik.y, GAWANG);
      const [sx, sy] = layar(0, R, BOLA);
      const [mx, my] = layar(bidik.x / 2 + bidik.lengkung * 1.6, bidik.y / 2 + 0.5, 7);
      g.strokeStyle = '#fff';
      g.lineWidth = 3 * (kv.width / 900 + 0.4);
      g.setLineDash([12, 10]);
      g.beginPath(); g.moveTo(sx, sy); g.quadraticCurveTo(mx, my, bx, by); g.stroke();
      g.setLineDash([]);
      g.beginPath(); g.arc(bx, by, 0.17 * bm, 0, 7); g.stroke();
      g.beginPath(); g.arc(bx, by, 0.035 * bm, 0, 7); g.fillStyle = '#fff'; g.fill();
    }
    for (const s of serpih) {
      const [px, py, m] = layar(s.x + Math.sin(s.p) * 0.1, s.y, s.z);
      g.fillStyle = s.w;
      g.fillRect(px, py, 0.05 * m * Math.abs(Math.cos(s.p)), 0.035 * m);
    }
  };

  const detak = (kini) => {
    if (!jalan) return;
    const dt = Math.min(0.04, (kini - lalu) / 1000 || 0);
    lalu = kini;
    t += dt;
    kiper.t += dt * (kiper.laju || 1);
    if (keadaan === 'terbang') {
      const a = tembak, r = kiper.rencana;
      const u = Math.min(1, t / a.T);
      a.z = 1 / ((1 - u) / BOLA + u / GAWANG) * (1 - u) * 0.35 + (BOLA + (GAWANG - BOLA) * u) * (1 - (1 - u) * 0.35);
      a.px = a.x * u + a.lengkung * 4 * u * (1 - u);
      a.py = R + (a.y - R) * u + 1.9 * a.T * a.T * 4 * u * (1 - u) * 0.5;
      putar += dt * 34;
      if (t >= r.mulai && kiper.klip === 'kiper_siaga') Object.assign(kiper, { klip: r.klip, t: 0, laju: r.laju, sisi: r.sisi });
      if (kiper.klip !== 'kiper_siaga' && r.klip !== 'tangkap') {
        const m = Math.min(1, kiper.t / ULUR);
        kiper.x = r.sisi * r.geser * (1.7 * m - 0.7 * m * m);
      }
      if (u >= 1) putuskan();
    } else if (keadaan === 'sesudah') {
      const a = tembak;
      if (a.hasil === 'tangkap') {      // bola ditarik ke dada
        const s = Math.min(1, dt * 14);
        a.px += (kiper.x - a.px) * s;
        a.py += (1.18 - a.py) * s;
        a.z += (KIPER - 0.3 - a.z) * s;
        a.vx = a.vy = a.vz = 0;
      } else a.vy -= 9.8 * dt;
      a.px += a.vx * dt;
      a.py += a.vy * dt;
      a.z += a.vz * dt;
      if (a.hasil === 'gol' && a.z > JARING) { a.z = JARING; a.vz = 0; }
      if (a.py < R) { a.py = R; a.vy = Math.abs(a.vy) * 0.5; if (a.vy < 0.4) a.vy = 0; a.vx *= 0.9; }
      a.z = Math.max(a.z, 5);
      putar += dt * (8 * Math.abs(a.vz || a.vx) / 4);
      if (t > 1.75) { if (skor.length >= 5) tamat(); else siap(); }
    }
    for (const s of serpih) { s.y -= s.v * dt; s.p += dt * 5; }
    serpih = serpih.filter((s) => s.y > 0);
    gambar();
    requestAnimationFrame(detak);
  };

  // --- geser untuk menendang
  let titik = null;
  const posisi = (e) => { const r = kv.getBoundingClientRect(); const d = kv.width / r.width; return [(e.clientX - r.left) * d, (e.clientY - r.top) * d]; };
  const hitung = () => {
    const [x0, y0] = titik[0], [x1, y1] = titik[titik.length - 1];
    const [bx, by] = layar(0, R, BOLA);
    // geseran boleh mulai dari mana saja; dihitung seolah mulai dari bola
    const [x, y] = keGawang(x1 + (Math.hypot(x0 - bx, y0 - by) < kv.width * 0.16 ? 0 : bx - x0), y1);
    const p = Math.hypot(x1 - x0, y1 - y0) || 1;
    let belok = 0;
    for (const [px, py] of titik) { const s = ((px - x0) * (y1 - y0) - (py - y0) * (x1 - x0)) / p; if (Math.abs(s) > Math.abs(belok)) belok = s; }
    return { x: Math.max(-3, Math.min(3, x)), y: Math.max(R, Math.min(3, y)), lengkung: Math.max(-0.8, Math.min(0.8, -belok / p * 3)), p };
  };
  kv.addEventListener('pointerdown', (e) => {
    if (keadaan !== 'siap') return;
    kv.setPointerCapture(e.pointerId);
    titik = [[...posisi(e), performance.now()]];
  });
  kv.addEventListener('pointermove', (e) => { if (titik) { titik.push([...posisi(e), performance.now()]); if (titik.length > 3) bidik = hitung(); } });
  const lepas = () => {
    if (!titik) return;
    const h = hitung();
    const akhir = titik[titik.length - 1];
    const dari = titik.find((q) => akhir[2] - q[2] < 160) || titik[0];
    const laju = Math.hypot(akhir[0] - dari[0], akhir[1] - dari[1]) / Math.max(16, akhir[2] - dari[2]) / kv.height * 1000;
    const naik = titik[0][1] - akhir[1];
    titik = null;
    bidik = null;
    if (naik < kv.height * 0.08 || keadaan !== 'siap') return;
    tendang(h.x, h.y, Math.max(0.1, Math.min(1, laju / 2.4)), h.lengkung);
  };
  kv.addEventListener('pointerup', lepas);
  kv.addEventListener('pointercancel', () => { titik = null; bidik = null; });
  kv.addEventListener('keydown', (e) => {
    const arah = { ArrowLeft: [-0.12, 0], ArrowRight: [0.12, 0], ArrowUp: [0, 0.12], ArrowDown: [0, -0.12] }[e.key];
    if (arah && keadaan === 'siap') {
      e.preventDefault();
      bidik = bidik || { x: 0, y: 0.8, lengkung: 0 };
      bidik.x = Math.max(-1.7, Math.min(1.7, bidik.x + arah[0]));
      bidik.y = Math.max(R, Math.min(2.2, bidik.y + arah[1]));
    }
    if (e.key === ' ' || e.key === 'Enter') {
      e.preventDefault();
      if (keadaan === 'siap') { const b = bidik || { x: 0, y: 0.8 }; bidik = null; tendang(b.x, b.y, 0.6, 0); }
    }
  });

  // --- pilihan
  const pil = (tempat, daftar, terpilih, ganti) => {
    const f = $(tempat);
    daftar.forEach(([isi], i) => {
      const b = document.createElement('button');
      b.className = 'pil';
      b.textContent = isi;
      b.setAttribute('aria-pressed', i === terpilih);
      b.onclick = (e) => { if (e.isTrusted) disentuh = true; f.querySelectorAll('.pil').forEach((q) => q.setAttribute('aria-pressed', q === b)); ganti(i); };
      f.append(b);
    });
  };
  let disentuh = false;                    // pilihan awal dari panel admin hanya berlaku selama pengunjung belum memilih sendiri
  document.addEventListener('atur', (e) => {
    const { lapangan, kiper: k } = e.detail.atur.penalti;
    if (disentuh || skor.length) return;
    $('#pilih-lapangan').querySelectorAll('.pil')[LAP.findIndex((l) => l[0] === lapangan)]?.click();
    $('#pilih-kiper').querySelectorAll('.pil')[k]?.click();
  });
  const pakai = (n) => { lap = n; if (!foto[n]) { foto[n] = muat(`aset/gawang-${n}.jpg`); foto[n].onload = gambar; } else if (peta) gambar(); };
  pil('#pilih-lapangan', LAP.map((l) => [l[1]]), 0, (i) => pakai(LAP[i][0]));
  pil('#pilih-kiper', LEVEL, 1, (i) => { level = i; if (skor.length) ulang(); });
  const tombolSuara = $('#suara');
  const tulisSuara = () => pasangIkon(tombolSuara, bunyi ? ikon('speaker-high') : ikon('speaker-slash'), bunyi ? 'Matikan suara' : 'Nyalakan suara');
  tombolSuara.onclick = () => { bunyi = !bunyi; Simpan.tulis('suara', bunyi); if (!bunyi && omong) omong.pause(); tulisSuara(); };
  tulisSuara();

  siap();
  papan();
  new ResizeObserver(() => { ukur(); gambar(); }).observe(kv);
  new IntersectionObserver(([e]) => {
    if (e.isIntersecting && !peta) {
      peta = window.PETA_KIPER;
      lembar = muat('aset/kiper.webp');
      bola = muat('aset/bola.webp');
      pakai(lap);
    }
    const tadi = jalan;
    jalan = e.isIntersecting;
    if (jalan && !tadi) { lalu = performance.now(); requestAnimationFrame(detak); }
  }, { rootMargin: '300px' }).observe(kv);
}
