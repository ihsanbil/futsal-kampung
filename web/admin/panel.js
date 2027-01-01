// Panel admin. Setelan diubah di salinan (`kini`) dulu, terlihat langsung di pratinjau, dan baru tayang setelah disimpan.
{
  const $ = (s, d = document) => d.querySelector(s);
  const $$ = (s, d = document) => [...d.querySelectorAll(s)];
  const ikon = (n) => `<svg class="ik" aria-hidden="true"><use href="#i-${n}"/></svg>`;
  const aman = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);
  const rupiah = (n) => 'Rp' + (Number(n) || 0).toLocaleString('id-ID');   // angka dari server jangan dipercaya bentuknya
  const salinan = (o) => JSON.parse(JSON.stringify(o));
  // Nilai datetime-local dibaca peramban sebagai waktu lokal, jadi jangan
  // diisi dari toISOString (UTC): di WIB musim/gacha bergeser 7 jam tiap disimpan ulang.
  const waktuLokal = (w) => { const d = new Date(w), dua = (n) => String(n).padStart(2, '0');
    return `${d.getFullYear()}-${dua(d.getMonth() + 1)}-${dua(d.getDate())}T${dua(d.getHours())}:${dua(d.getMinutes())}`; };
  const sama = (a, b) => JSON.stringify(a) === JSON.stringify(b);
  const WEBHOOK = location.origin + '/api/saweria';

  const BAGIAN = [
    { id: 'pembuka', ikon: 'film-strip', nama: 'Pembuka', ke: '#atas' },
    { id: 'tempat', ikon: 'soccer-ball', nama: 'Empat lapangan', ke: '.tempat' },
    { id: 'test', ikon: 'desktop', nama: 'Versi resmi' },
    { id: 'kreator', ikon: 'youtube', nama: 'Video kreator' },
    { id: 'penalti', ikon: 'game-controller', nama: 'Adu penalti' },
    { id: 'gocekan', ikon: 'person-simple-run', nama: 'Gocekan' },
    { id: 'mode', ikon: 'cards', nama: 'Yang bisa dimainkan' },
    { id: 'seragam', ikon: 't-shirt', nama: 'Seragam' },
    { id: 'pasang', ikon: 'device-mobile', nama: 'Cara pasang' },
    { id: 'donatur', ikon: 'trophy', nama: 'Papan donatur' },
    { id: 'saran', ikon: 'chat-circle-text', nama: 'Saran dan kritik' },
    { id: 'kaki', ikon: 'user', nama: 'Bagian bawah', ke: 'footer' },
  ];
  const WARNA = [['c8102e', 'Merah'], ['1f5fd1', 'Biru'], ['f2b705', 'Kuning'], ['1fa34a', 'Hijau'], ['f4f4f4', 'Putih'], ['1b1b20', 'Hitam'], ['ff7a00', 'Jingga'], ['7b2fd0', 'Ungu'], ['0fb5c9', 'Toska'], ['e83e8c', 'Merah muda']];
  const SOSIAL = [{ ikon: 'telegram', nama: 'Grup Telegram' }, { ikon: 'tiktok', nama: 'TikTok' }, { ikon: 'instagram', nama: 'Instagram' }, { ikon: 'youtube', nama: 'YouTube' }, { ikon: 'github', nama: 'GitHub' }];
  const KHUSUS = { janji: 'Kalimat pembuka', 'kreator-ajak': 'Ajakan untuk kreator', 'tombol-unduh': 'Tombol unduh', 'bekal-android': 'Android', 'bekal-ram': 'RAM', 'syarat-catatan': 'Catatan syarat HP', 'syarat-judul': 'Judul syarat HP', 'tombol-donasi': 'Tombol donasi', 'donasi-alasan': 'Alasan donasi', 'hitungan-kata': 'Kata setelah jumlah unduhan', 'unduh-android': 'Tombol unduh Android', 'unduh-pc': 'Tombol unduh PC', 'bekal-pc': 'Windows', pembuat: 'Pembuat' };
  const namaTeks = (k, asal) => KHUSUS[k] ?? (/^mode-(\w+)-isi$/.test(k) || /^langkah-\d-isi$/.test(k) ? 'Penjelasannya'
    : /^mode-/.test(k) ? `Mode ${asal}` : /^langkah-(\d)$/.test(k) ? `Langkah ${k.slice(-1)}` : /^tempat-/.test(k) ? `Lapangan ${k.slice(-1)}`
    : /-judul$/.test(k) ? 'Judul' : /-isi$/.test(k) ? 'Keterangan' : /-(minimal|lancar)$/.test(k) ? k.replace('ram', 'RAM').replace(/^\w/, (h) => h.toUpperCase()).replace('-', ' ') : k);

  let data = null, asli = null, kini = null, teksAsal = [], tab = 'ringkasan', bingkai = null, terbuka = new Set(), balas = null, game = null, server = null, gameGalat = '', laporanGalat = '', subGame = 'umum';
  let tambah = { nama: '', jumlah: '' };   // isian donasi langsung, jangan hilang saat panel disegarkan kabar baru

  // --- kabar singkat dan panggilan ke server
  let jam;
  const kabar = (kata, gagal = false) => { const k = $('#kabar'); k.textContent = kata; k.className = 'nyala' + (gagal ? ' gagal' : ''); clearTimeout(jam); jam = setTimeout(() => { k.className = gagal ? 'gagal' : ''; }, gagal ? 5000 : 2200); };
  const panggil = async (jalan, cara = 'GET', isi) => {
    let r, d = {};
    try {
      // Batas waktu: server yang menggantung tidak boleh membuat tombol
      // simpan/masuk/keluar macet di keadaan sibuk selamanya. Kendali game
      // di server web sendiri berhenti di 15 detik.
      r = await fetch('/api/admin' + jalan, { method: cara, headers: isi ? { 'Content-Type': 'application/json' } : {}, body: isi ? JSON.stringify(isi) : undefined, signal: AbortSignal.timeout(20_000) });
      d = await r.json();
    } catch { return { ok: false, status: r?.status ?? 0, pesan: 'Servernya tidak menjawab. Cek internetmu.' }; }
    if (r.status === 401 && d.sebab === 'masuk') tampilMasuk(data ? 'Sesinya habis. Masuk lagi, perubahanmu masih ada.' : '');
    return { ...d, ok: r.ok, status: r.status };
  };

  // --- masuk dan keluar
  const tampilMasuk = (pesan = '') => {
    $('#masuk').hidden = false;
    $('#panel').hidden = true;
    $('#simpan').hidden = true;
    $$('.hanya-panel').forEach((e) => { e.hidden = true; });
    $('#masuk .salah').textContent = pesan;
    // kunci Saweria yang belum tersimpan jangan tertinggal di DOM
    // tersembunyi selagi form masuk tampil
    const kunciInput = $('#f-kunci'); if (kunciInput) kunciInput.value = '';
    // sandi yang tadi ditampilkan jangan tetap terlihat di form masuk berikutnya
    const s = $('#sandi'), lihat = $('#lihat-sandi');
    s.type = 'password';
    lihat.innerHTML = ikon('eye');
    lihat.setAttribute('aria-pressed', 'false');
    lihat.setAttribute('aria-label', 'Lihat sandi');
    lihat.title = 'Lihat sandi';
    s.focus();
  };
  $('#masuk').addEventListener('submit', async (e) => {
    e.preventDefault();
    const tombol = $('#masuk .utama');
    if (tombol.getAttribute('aria-disabled')) return;
    tombol.setAttribute('aria-disabled', 'true');
    const r = await panggil('/masuk', 'POST', { sandi: $('#sandi').value });
    if (!r.ok) { tombol.removeAttribute('aria-disabled'); $('#masuk .salah').textContent = r.pesan; $('#sandi').select(); return; }
    $('#sandi').value = '';
    // ditunggu sampai panelnya terbuka, supaya klik kedua tidak
    // mengirim masuk dan memuat panel dua kali bersamaan
    try { await mulai(); } finally { tombol.removeAttribute('aria-disabled'); }
  });
  $('#lihat-sandi').onclick = () => {
    const s = $('#sandi'), buka = s.type === 'password', tombol = $('#lihat-sandi');
    s.type = buka ? 'text' : 'password';
    tombol.innerHTML = buka ? ikon('eye-slash') : ikon('eye');
    tombol.setAttribute('aria-pressed', buka);
    tombol.setAttribute('aria-label', buka ? 'Sembunyikan sandi' : 'Lihat sandi');
    tombol.title = buka ? 'Sembunyikan sandi' : 'Lihat sandi';
  };
  $('#keluar').onclick = async () => {
    const tombol = $('#keluar');
    if (tombol.getAttribute('aria-disabled')) return;
    if (berubah() && !confirm('Perubahan yang belum disimpan akan hilang. Keluar?')) return;
    tombol.setAttribute('aria-disabled', 'true');
    const r = await panggil('/masuk', 'DELETE');
    tombol.removeAttribute('aria-disabled');
    // server belum menutup sesinya: tetap di panel, jangan mengaku
    // sudah keluar selagi kue sesinya masih hidup
    if (!r.ok && r.sebab !== 'masuk') { kabar('Belum bisa keluar. ' + r.pesan, true); return; }
    data = null; asli = kini = null; tertunda = false;
    kabel?.close(); kabel = null;   // kabar langsung berhenti; jangan segarkan panel yang sudah keluar
    // Isi panel (donatur, komentar, laporan game) dan pratinjaunya jangan
    // tertinggal di DOM tersembunyi, dan tab Game jangan menampilkan data
    // sesi lama sesudah masuk lagi.
    $('#isi').innerHTML = '';
    game = null; gameGalat = ''; laporanGalat = ''; balas = null; laporanHp = null; tambah = { nama: '', jumlah: '' }; terbuka.clear(); surel = surelBaru(); lencana(); akun = akunBaru(); server = null; clearTimeout(jamServer);
    bingkai?.remove(); bingkai = null; tutupIntip();
    bukaMenu(false); tab = 'ringkasan'; subGame = 'umum';
    tampilMasuk();
  };

  // Teks asal halaman depan untuk tab Halaman. Gagal memuatnya tidak
  // boleh membuat panel macet di form masuk; dicoba lagi saat tab
  // Halaman dibuka.
  const muatTeks = async () => {
    if (teksAsal.length) return true;
    try {
      const r = await fetch('/', { signal: AbortSignal.timeout(10_000) });   // menggantung di sini membuat panel macet di form masuk
      if (!r.ok) return false;
      const h = new DOMParser().parseFromString(await r.text(), 'text/html');
      const sudah = new Set();
      teksAsal = $$('[data-teks]', h).filter((e) => !sudah.has(e.dataset.teks) && sudah.add(e.dataset.teks)).map((e) => ({
        kunci: e.dataset.teks, asal: e.textContent, bagian: e.closest('[data-bagian]')?.dataset.bagian ?? (e.closest('#donasi') && 'donatur') ?? (e.closest('footer') ? 'kaki' : 'pembuka'),
      }));
    } catch { return false; }
    return teksAsal.length > 0;
  };

  async function mulai() {
    const r = await panggil('');
    if (r.sebab === 'sandi') { tampilMasuk('Sandinya belum dipasang. Di Cloudflare, buka Workers & Pages, futsal27, Settings, Variables and Secrets, lalu tambah rahasia ADMIN_SANDI (minimal 12 huruf).'); return; }
    if (!r.ok) { if (r.sebab !== 'masuk') tampilMasuk(r.pesan); return; }
    const lanjut = kini && berubah();
    data = r;
    asli = r.atur;
    if (!lanjut) kini = salinan(asli);
    const teksSiap = await muatTeks();
    const dariFormMasuk = $('#masuk').contains(document.activeElement);
    $('#masuk').hidden = true;
    $('#panel').hidden = false;
    $$('.hanya-panel').forEach((e) => { e.hidden = false; });
    gambar();
    if (!teksSiap) kabar('Panel terbuka, tapi teks halaman belum termuat. Buka tab Halaman untuk mencoba lagi.', true);
    if (dariFormMasuk) $('nav [aria-current]')?.focus();
    dengarkan();
    if (tab === 'laporan') muatLaporan();
    if (tab !== 'email' || (!surel.buka && !surel.tulis && surel.kotak !== 'pemain')) muatSurel({ senyap: tab !== 'email' });   // angka belum dibaca di menu
    if (tab === 'game') muatGame();   // sesudah keluar-masuk, jangan tampilkan data game lama
  }

  // --- kabar langsung: komentar dan donasi baru muncul di panel tanpa dimuat ulang
  let kabel = null, jamSegar, tertunda = false;
  const sedangMengetik = () => $('#isi').contains(document.activeElement) && document.activeElement.matches('input,textarea');
  // Jawaban server hanya halaman pertama donasi. Baris lama yang sudah
  // termuat lebih jauh dipertahankan (kursornya juga), yang baru diurus
  // diperbarui dari `diubah`, yang dihapus dibuang: menyegarkan panel
  // tidak mengembalikan daftar ke halaman pertama.
  const gabungDonasi = (r, perintah = {}) => {
    const sisa = (data.donasi ?? [])
      .filter((x) => x.id !== (perintah.aksi === 'hapus' ? perintah.id : null) && !r.donasi.some((y) => y.id === x.id))
      .map((x) => (r.diubah && x.id === r.diubah.id ? r.diubah : x));
    data.donasi = [...r.donasi, ...sisa];
    data.jumlahDonasi = r.jumlahDonasi;
    data.dariSaweria = r.dariSaweria;
    if (!sisa.length) data.kursorDonasi = r.kursorDonasi;
  };
  const gabungKomentar = (r, perintah = {}) => {
    const sisa = (data.komentar ?? [])
      .filter((x) => x.id !== (perintah.aksi === 'hapus' ? perintah.id : null) && !r.komentar.some((y) => y.id === x.id))
      .map((x) => (r.diubah && x.id === r.diubah.id ? r.diubah : x));
    data.komentar = [...r.komentar, ...sisa];
    data.jumlahKomentar = r.jumlahKomentar;
    if (!sisa.length) data.kursorKomentar = r.kursorKomentar;
  };
  const segarkan = async () => {
    if (!data || $('#panel').hidden) return;
    const r = await panggil('');
    if (!r.ok || !data || $('#panel').hidden) return;   // keluar selagi menunggu
    for (const k of ['papan', 'unduhan', 'dariWeb']) data[k] = r[k];
    gabungDonasi(r);
    gabungKomentar(r);
    if (sedangMengetik()) tertunda = true; else if (['ringkasan', 'donatur', 'komentar'].includes(tab)) gambar();
  };
  const dengarkan = () => {
    if (kabel || !data || $('#panel').hidden) return;
    kabel = new WebSocket(location.origin.replace(/^http/, 'ws') + '/api/langsung');
    const ini = kabel;
    ini.onmessage = (e) => { if (e.data === 'pong') return; try { if (JSON.parse(e.data).jenis === 'awal') return; } catch { return; } clearTimeout(jamSegar); jamSegar = setTimeout(segarkan, 400); };
    // penutup sambungan lama (mis. sesudah keluar-masuk cepat) tidak
    // boleh membuang rujukan sambungan baru dan membuka yang kedua
    ini.onclose = () => { if (kabel !== ini) return; kabel = null; setTimeout(() => { if (data && !$('#panel').hidden) { segarkan(); dengarkan(); } }, 5000); };
  };
  setInterval(() => { if (kabel?.readyState === 1) kabel.send('ping'); }, 45_000);
  $('#isi').addEventListener('focusout', () => setTimeout(() => { if (tertunda && !sedangMengetik()) { tertunda = false; if (['ringkasan', 'donatur', 'komentar'].includes(tab)) gambar(); } }, 150));

  // --- pratinjau
  const kirim = (isi) => bingkai?.contentWindow?.postMessage(isi, location.origin);
  // yang tampil di web: pilihan pemilik, lalu temuan otomatis yang tidak disembunyikan (sama dengan gabungVideo di server)
  const videoTampil = () => [...kini.kreator, ...(kini.kreatorOtomatis ? data.temuan.video.filter((v) => !v.tolak && !kini.kreator.some((x) => x.id === v.id)) : [])].slice(0, 12);
  const perbarui = () => { if (kini) kirim({ atur: { ...kini, kreator: videoTampil() }, umum: tab === 'pengumuman', unduhan: data.unduhan, papan: { ...data.papan, urutan: data.papan.urutan.slice(0, kini.donasi.baris) } }); };
  const pasangBingkai = () => {
    if (bingkai) return;
    bingkai = document.createElement('iframe');
    bingkai.src = '/?pratinjau';
    bingkai.title = 'Pratinjau web';
    $('#hp').append(bingkai);
  };
  addEventListener('message', (e) => { if (e.origin === location.origin && e.source === bingkai?.contentWindow && e.data?.siap) perbarui(); });
  const berpratinjau = () => ['donasi', 'pengumuman', 'halaman', 'rilis'].includes(tab);      // tab yang mengubah isi web
  const tutupIntip = () => {
    document.body.classList.remove('intip');
    $('#intip').innerHTML = ikon('eye');
    $('#intip').setAttribute('aria-pressed', 'false');
  };
  $('#intip').onclick = () => {
    pasangBingkai();
    const b = document.body.classList.toggle('intip');
    $('#intip').innerHTML = b ? ikon('eye-slash') : ikon('eye');
    $('#intip').setAttribute('aria-pressed', b);
  };
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && document.body.classList.contains('intip')) { tutupIntip(); $('#intip').focus(); }
  });
  // layar dilebarkan melewati batas pratinjau samping: bingkainya
  // dipasang sekarang, kalau tidak kotaknya kosong tanpa tombol intip
  matchMedia('(min-width:1181px)').addEventListener('change', (e) => {
    if (!e.matches) return;
    tutupIntip();
    if (data && !$('#panel').hidden && berpratinjau()) pasangBingkai();
  });

  // --- isian: tiap isian menunjuk satu letak di setelan, misalnya donasi.tautan
  const baca = (jalur) => jalur.split('.').reduce((o, k) => o?.[k], kini);
  const tulis = (jalur, v) => { const k = jalur.split('.'), akhir = k.pop(); k.reduce((o, x) => o[x], kini)[akhir] = v; };
  const berubah = () => kini && !sama(kini, asli);
  const cekSimpan = () => {
    const sembunyi = !berubah();
    if (sembunyi && $('#simpan').contains(document.activeElement)) $('nav [aria-current]')?.focus();
    $('#simpan').hidden = sembunyi;
  };
  const salahDi = (jalur) => `<p class="salah" role="alert" data-salah="${jalur}"></p>`;
  const isian = (jalur, nama, lain = '') => `<div class="kolom"><label for="f-${jalur}">${nama}</label><input id="f-${jalur}" data-isi="${jalur}" value="${aman(baca(jalur) ?? '')}" ${lain}>${salahDi(jalur)}</div>`;
  const sakelar = (jalur, nama) => `<label class="dengan-sakelar">${nama}<input type="checkbox" class="sakelar" data-isi="${jalur}" ${baca(jalur) ? 'checked' : ''}></label>`;
  const pilih = (jalur, nama, daftar) => `<fieldset class="kolom"><legend class="sembunyi">${nama}</legend><b aria-hidden="true">${nama}</b><div class="pilih">${daftar.map(([v, n, i]) => `<label>${i ? ikon(i) : ''}${n}<input type="radio" name="${jalur}" data-isi="${jalur}" data-jenis="${typeof v}" value="${v}" ${baca(jalur) === v ? 'checked' : ''}></label>`).join('')}</div></fieldset>`;
  const pilihWarna = (jalur, nama) => `<fieldset class="kolom"><legend class="sembunyi">${nama}</legend><b aria-hidden="true">${nama}</b><div class="pilih jarak">${WARNA.map(([w, n]) => `<label class="warna" style="--w:#${w}" title="${n}"><span class="sembunyi">${n}</span><input type="radio" name="${jalur}" data-isi="${jalur}" value="${w}" ${baca(jalur) === w ? 'checked' : ''}></label>`).join('')}</div></fieldset>`;

  $('#isi').addEventListener('input', (e) => {
    const t = e.target;
    if (t.id === 'f-balas') { balas.isi = t.value; return; }
    if (t.id === 't-nama') tambah.nama = t.value;
    if (t.dataset.isi) {
      tulis(t.dataset.isi, t.type === 'checkbox' ? t.checked : t.dataset.jenis === 'number' ? Number(t.value) : t.value);
      const s = $(`[data-salah="${t.dataset.isi}"]`);
      if (s) s.textContent = '';
      t.removeAttribute('aria-invalid');
    } else if (t.dataset.teks) {
      const { asal } = teksAsal.find((x) => x.kunci === t.dataset.teks);
      if (t.value === asal) delete kini.teks[t.dataset.teks]; else kini.teks[t.dataset.teks] = t.value;
      $(`[data-asal="${t.dataset.teks}"]`).hidden = t.value === asal;
    } else if (t.dataset.rp !== undefined) {
      const n = Number(t.value.replace(/\D/g, '')) || 0;
      t.value = n ? n.toLocaleString('id-ID') : '';
      if (t.id === 't-jumlah') tambah.jumlah = t.value;
      if (t.closest('.jumlah')) kini.donasi.jumlah = $$('.jumlah input').map((x) => Number(x.value.replace(/\D/g, '')) || 0).filter(Boolean);
    } else return;
    cekSimpan();
    perbarui();
  });
  $('#isi').addEventListener('focusin', (e) => { const b = e.target.closest('details'); if (b) kirim({ ke: b.dataset.ke }); });

  $('#ya-simpan').onclick = async () => {
    const tombol = $('#ya-simpan');
    if (tombol.getAttribute('aria-disabled')) return;
    tombol.setAttribute('aria-disabled', 'true');
    const r = await panggil('', 'PUT', { atur: kini });
    tombol.removeAttribute('aria-disabled');
    if (r.ok) { asli = r.atur; kini = salinan(asli); gambar(); kabar('Tersimpan dan sudah tayang'); return; }
    if (r.salah) {
      const letak = Object.keys(r.salah)[0];
      const awal = letak.split('.')[0];
      buka({ donasi: 'donasi', pengumuman: 'pengumuman', update: 'rilis', play: 'rilis' }[awal] ?? 'halaman');
      for (const [k, v] of Object.entries(r.salah)) {
        const s = $(`[data-salah="${k}"]`), isianSalah = $(`[data-isi="${k}"]`);
        if (s) s.textContent = v;
        // isian di tab Halaman ada di dalam details yang bisa tertutup:
        // buka dulu, kalau tidak galatnya tidak terlihat dan fokus tidak sampai
        const lipatan = isianSalah?.closest('details');
        if (lipatan) { lipatan.open = true; terbuka.add(lipatan.dataset.id); }
        isianSalah?.setAttribute('aria-invalid', 'true');
      }
      $(`[data-isi="${letak}"]`)?.focus();
    }
    if (r.sebab !== 'masuk') kabar(r.pesan, true);
  };
  $('#batal').onclick = () => { kini = salinan(asli); gambar(); };
  addEventListener('beforeunload', (e) => { if (berubah()) e.preventDefault(); });

  // --- layar
  const waktu = (w) => new Date(w).toLocaleString('id-ID', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
  const judul = (nama, aksi = '') => `<div class="judul"><h1>${nama}</h1>${aksi}</div>`;
  const tabel = (kepala, isi, kosong) => (isi.length ? `<div class="gulir"><table class="tabel"><thead><tr>${kepala.map((k) => `<th>${k}</th>`).join('')}</tr></thead><tbody>${isi.map((b) => `<tr>${b.map((s, i) => `<td data-kepala="${kepala[i]}">${s}</td>`).join('')}</tr>`).join('')}</tbody></table></div>` : `<p class="kosong">${kosong}</p>`);
  /** Yang aturannya mengharuskan akun pemiliknya sendiri, jadi tidak bisa dijalankan dari panel. */
  const LAYANAN = [['Play Console', 'Kirim rilis untuk ditinjau Google', 'https://play.google.com/console'], ['Grup penguji', 'Anggota uji tertutup', 'https://groups.google.com/g/futsal-27'],
    ['Altare', 'Tagihan dan setelan rahasia server game', 'https://console.altare.gg'], ['Cloudflare', 'Domain dan sandi panel ini', 'https://dash.cloudflare.com'],
    ['GitHub', 'Kode dan berkas rilis', 'https://github.com/ihsanbil/futsal-kampung/releases'], ['Saweria', 'Saldo dan pencairan donasi', 'https://saweria.co']];
  const LAYAR = {
    ringkasan() {
      const d = asli.donasi, dariSaweria = data.dariSaweria ?? data.donasi.some((x) => !x.langsung);
      const langkah = [[Boolean(d.tautan), 'Alamat halaman Saweria', 'Isi'], [data.kunci, 'Kunci Saweria', 'Isi'], [dariSaweria, 'Webhook dipasang di Saweria', 'Lihat'], [d.status === 'buka', 'Donasi dibuka', 'Buka']];
      const terbaru = (nama, tujuan, isi, kosong) => `<section><div class="kepala-kartu"><h2>${nama}</h2><button data-ke-tab="${tujuan}">Lihat semua</button></div>${isi.length ? `<ul class="terbaru">${isi.join('')}</ul>` : `<p class="kosong">${kosong}</p>`}</section>`;
      return `${judul('Ringkasan')}<ul class="angka">
          <li><span>${ikon('download-simple')}Unduhan</span><b id="jumlah-unduhan">${aman(data.unduhan?.toLocaleString('id-ID'))}</b><small><span class="sembunyi">Termasuk </span>${aman(data.dariWeb?.toLocaleString('id-ID'))} dari web</small></li>
          <li><span>${ikon('chat-circle-text')}Komentar</span><b>${aman(data.jumlahKomentar?.toLocaleString('id-ID'))}</b></li>
          <li><span>${ikon('heart')}Donasi terkumpul</span><b>${rupiah(data.papan.total)}</b></li>
          <li><span>${ikon('users')}Donatur</span><b>${aman(data.papan.orang)}</b></li></ul>
        ${langkah.every((l) => l[0]) ? '' : `<section><h2>Membuka donasi</h2><ol class="langkah">${langkah.map(([s, n, t]) => `<li class="${s ? 'sudah' : ''}">${s ? ikon('check-circle') : '<i></i>'}${n}<span class="sembunyi">${s ? 'sudah' : 'belum'}</span>${s ? '' : `<button data-ke-tab="donasi">${t}</button>`}</li>`).join('')}</ol></section>`}
        <div class="berdua">${terbaru('Komentar terbaru', 'komentar', data.komentar.slice(0, 4).map((k) => `<li><b>${aman(k.nama)}</b><small>${waktu(k.waktu)}</small><p>${aman(k.isi)}</p></li>`), 'Belum ada komentar.')}
        ${terbaru('Donasi terbaru', 'donatur', data.donasi.slice(0, 4).map((d) => `<li><b>${aman(d.nama)}</b><span>${rupiah(d.jumlah)}</span><small>${waktu(d.waktu)}</small></li>`), 'Belum ada donasi.')}</div>
        <section><h2>Layanan lain</h2><ul class="layanan">${LAYANAN.map(([n, k, u]) => `<li><a href="${u}" target="_blank" rel="noopener"><b>${n}</b><small>${k}</small>${ikon('arrow-square-out')}</a></li>`).join('')}</ul></section>`;
    },
    donasi() {
      const j = [...kini.donasi.jumlah, ...Array(6).fill('')].slice(0, 6);
      return `${judul('Donasi')}<section>
          ${pilih('donasi.status', 'Tombol donasi', [['sembunyi', 'Sembunyi', 'eye-slash'], ['segera', 'Segera', 'lock-key'], ['buka', 'Dibuka', 'heart']])}
          ${isian('donasi.tautan', 'Alamat halaman Saweria', 'inputmode="url" maxlength="300" placeholder="https://saweria.co/nama" autocomplete="off"')}
          <fieldset class="kolom"><legend class="sembunyi">Pilihan jumlah</legend><b aria-hidden="true">Pilihan jumlah (rupiah)</b><div class="jumlah">${j.map((n, i) => `<input data-rp inputmode="numeric" aria-label="Pilihan ${i + 1}" value="${n ? n.toLocaleString('id-ID') : ''}">`).join('')}</div>${salahDi('donasi.jumlah')}</fieldset>
          ${pilih('donasi.baris', 'Baris di papan', [[5, '5'], [10, '10'], [20, '20']])}
          ${sakelar('donasi.total', 'Tampilkan jumlah terkumpul')}</section>
        <section><h2>Sambungan Saweria</h2>
          <form id="kunci" class="kolom"><label for="f-kunci">Kunci</label>${data.kunci ? `<p class="cocok">${ikon('check-circle')}Sudah terisi</p>` : ''}
            <div class="sebaris"><input id="f-kunci" type="password" autocomplete="off" placeholder="${data.kunci ? 'Tempel untuk mengganti' : 'Tempel alamat widget Alert'}"><button class="alat" aria-label="Simpan kunci" title="Simpan kunci">${ikon('floppy-disk')}</button></div>
            <small>Alamatnya ada di Saweria, bagian Overlay, Alert. Setelah disimpan, kuncinya tidak bisa dibaca lagi dari sini.</small></form>
          <div class="kolom"><label for="f-webhook">Webhook</label>
            <div class="sebaris"><input id="f-webhook" readonly value="${aman(WEBHOOK)}"><button class="alat" id="salin" aria-label="Salin" title="Salin">${ikon('copy')}</button></div>
            <small>Tempel di bagian Webhook di Saweria.</small></div></section>`;
    },
    donatur() {
      const l = data.donasi;   // server mengirim terbaru dulu, per halaman
      return `${judul('Donatur')}<section>
          <form class="tambah" id="tambah"><label for="t-nama">Donasi yang diterima langsung</label><input id="t-nama" maxlength="24" placeholder="Nama" autocomplete="off" required value="${aman(tambah.nama)}">
            <input id="t-jumlah" aria-label="Jumlah" data-rp inputmode="numeric" placeholder="Rp" required value="${aman(tambah.jumlah)}">
            <button class="alat" aria-label="Tambah" title="Tambah">${ikon('plus')}</button></form>
          ${l.length ? `<ul class="donatur">${l.map((d) => `<li class="${d.sembunyi ? 'tertutup' : ''}" data-id="${aman(d.id)}"><span class="nama"><b>${aman(d.nama)}</b><small>${new Date(d.waktu).toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' })}${d.langsung ? ', langsung' : ', Saweria'}</small></span><span class="rp">${rupiah(d.jumlah)}</span>
            <span class="aksi"><button class="alat" data-aksi="nama" aria-label="Ganti nama ${aman(d.nama)}" title="Ganti nama">${ikon('pencil-simple')}</button><button class="alat" data-aksi="sembunyi" aria-label="${d.sembunyi ? 'Tampilkan' : 'Sembunyikan'} ${aman(d.nama)}" title="${d.sembunyi ? 'Tampilkan' : 'Sembunyikan'}">${d.sembunyi ? ikon('eye-slash') : ikon('eye')}</button>${d.langsung ? `<button class="alat" data-aksi="hapus" aria-label="Hapus ${aman(d.nama)}" title="Hapus">${ikon('trash')}</button>` : ''}</span></li>`).join('')}</ul>`
          : '<p>Belum ada donasi. Yang masuk lewat Saweria muncul sendiri di sini.</p>'}
          ${data.kursorDonasi ? `<p class="lagi"><button data-donasi-lagi="1">Tampilkan yang lebih lama</button><small>Yang tampil ${l.length} dari ${aman(data.jumlahDonasi)}.</small></p>` : ''}</section>`;
    },
    komentar() {
      const tombol = (aksi, nama, i, k) => `<button class="alat" data-komentar="${aksi}" aria-label="${nama} komentar ${aman(k.nama)}" title="${nama}">${i}</button>`;
      return `${judul('Komentar')}<section>
          ${data.komentar.length ? `<ul class="komentar">${data.komentar.map((k) => `<li class="${k.sembunyi ? 'tertutup' : ''}" data-id="${k.id}">
            <div class="kepala-komentar">${k.jenis === 'kritik' ? ikon('megaphone') : ikon('lightbulb')}<span class="nama"><b>${aman(k.nama)}</b><small>${waktu(k.waktu)}, ${k.jenis}</small></span>
              <span class="aksi">${tombol('balas', 'Balas', ikon('arrow-bend-up-left'), k)}${k.sembunyi ? tombol('sembunyi', 'Tampilkan', ikon('eye-slash'), k) : tombol('sembunyi', 'Sembunyikan', ikon('eye'), k)}${tombol('hapus', 'Hapus', ikon('trash'), k)}</span></div>
            <p class="kata">${aman(k.isi)}</p>
            ${balas?.id === k.id ? `<form class="membalas" id="balas"><label for="f-balas">Balasan sebagai Haq Studio</label><textarea id="f-balas" maxlength="500">${aman(balas.isi)}</textarea><div><button class="utama">Kirim</button><button type="button" class="alat" data-komentar="batal" aria-label="Batal membalas" title="Batal">${ikon('x')}</button></div></form>`
              : k.balasan ? `<p class="kata balasan"><b>Haq Studio</b>\n${aman(k.balasan)}</p>` : ''}</li>`).join('')}</ul>${data.kursorKomentar ? `<p class="lagi"><button data-komentar-lagi="1">Tampilkan yang lebih lama</button><small>Yang tampil ${data.komentar.length} dari ${aman(data.jumlahKomentar)}.</small></p>` : ''}`
          : '<p>Belum ada komentar. Yang baru langsung muncul di sini.</p>'}</section>`;
    },
    laporan() {
      if (!laporanHp) return judul('Laporan HP') + '<section><p role="status">Memuat...</p></section>';
      const fps = (n) => (n ? `<b class="${n < 28 ? 'berat' : n < 45 ? 'sedang' : 'lancar'}">${n}</b> fps` : 'belum ada');
      const ukur = (nama, u) => (u ? `${nama} ${fps(u.fps)}, saat berat ${u.berat} fps` : '');
      const mutu = ['Rendah', 'Sedang', 'Tinggi', 'Ultra'];
      return `${judul('Laporan HP')}<section><p>Dikirim pemain lewat tombol Kirim laporan di game. Tidak ada nama atau alamatnya.</p>
          ${tabel(['Tipe HP', 'RAM', 'Laga', 'Jelajah', 'Laporan'], laporanHp.perHp.map((x) => [`<b>${aman(x.hp)}</b><small>${aman(x.gpu)}</small>`, `${aman(x.ram)} GB`, fps(x.laga), fps(x.jelajah), aman(x.kali)]), 'Belum ada laporan.')}</section>
        ${laporanHp.laporan.length ? `<section><h2>Satu per satu</h2><ul class="komentar">${laporanHp.laporan.map((l) => `<li data-id="${l.id}"><div class="kepala-komentar">${ikon('device-mobile')}<span class="nama"><b>${aman(l.hp)}</b><small>${waktu(l.waktu)}, versi ${aman(l.versi)}</small></span><span class="aksi"><button class="alat" data-laporan-hapus="${l.id}" aria-label="Hapus laporan ${aman(l.hp)}" title="Hapus">${ikon('trash')}</button></span></div>
            <p class="kata">${[ukur('Laga', l.laga), ukur('Jelajah', l.jelajah)].filter(Boolean).join('. ')}</p><p class="kata"><small>${aman([l.os, l.gpu, l.ram ? l.ram + ' GB' : '', l.layar, 'grafis ' + mutu[l.mutu], 'batas ' + l.batas].filter(Boolean).join(', '))}</small></p>${l.catatan ? `<p class="kata balasan">${aman(l.catatan)}</p>` : ''}</li>`).join('')}</ul></section>` : ''}`;
    },
    pengumuman() {
      const u = kini.pengumuman;
      return `${judul('Pengumuman')}<section class="umum-atur">${sakelar('pengumuman.tampil', 'Tampilkan pengumuman')}
          ${pilih('pengumuman.bentuk', 'Bentuk', [['modal', 'Modal', 'cards'], ['baris', 'Baris atas', 'megaphone']])}
          <div class="hanya-modal">${isian('pengumuman.judul', 'Judul', 'maxlength="60" placeholder="Pengumuman"')}</div>
          <div class="kolom"><label for="f-pengumuman.teks">Isi</label><textarea id="f-pengumuman.teks" data-isi="pengumuman.teks" maxlength="400">${aman(u.teks)}</textarea>${salahDi('pengumuman.teks')}</div>
          ${pilih('pengumuman.aksi', 'Tombol', [['tutup', 'Oke saja', 'check-circle'], ['unduh', 'Unduh game', 'download-simple'], ['donasi', 'Donasi', 'heart'], ['tautan', 'Tautan lain', 'arrow-square-out']])}
          <div class="hanya-tautan">${isian('pengumuman.tautan', 'Tautan', 'inputmode="url" maxlength="300" placeholder="https://" autocomplete="off"')}</div>
          <div class="hanya-modal">${isian('pengumuman.tombol', 'Tulisan di tombol', 'maxlength="24" placeholder="Boleh kosong"')}</div>
          <small class="hanya-modal">Pengumuman ini tayang di web dan di game sekaligus. Di game pemain membukanya dari ikon lonceng beranda online, yang bentuk modal tampil sekali saat masuk. Kalau isinya kamu ubah, muncul sekali lagi.</small></section>`;
    },
    rilis() {
      kini.update ??= { terbaru: '', android: '', pc: '', catatan: '' };
      const url = 'inputmode="url" maxlength="300" autocomplete="off"';
      return `${judul('Rilis')}<section class="play-atur"><h2>Play Store</h2>
          ${pilih('play.tahap', 'Sampai mana', [['tunggu', 'Ditinjau Google'], ['beta', 'Beta dibuka'], ['rilis', 'Sudah rilis']])}
          <small class="saat-tunggu">Kalau Google sudah meloloskan uji tertutupnya, pilih Beta dibuka lalu tempel tautannya.</small>
          <div class="saat-beta">${isian('play.beta', 'Tautan beta', `${url} placeholder="https://play.google.com/apps/testing/com.haqstudio.futsal27"`)}</div>
          <div class="saat-rilis">${isian('play.toko', 'Alamat di Play Store', `${url} placeholder="https://play.google.com/store/apps/details?id=com.haqstudio.futsal27"`)}</div>
          <div class="saat-rilis">${isian('play.versi', 'Versi yang tayang di Play Store', `maxlength="11" autocomplete="off" placeholder="${aman(data.atur.update.terbaru)}"`)}<small>Pemain dari Play Store wajib memakai versi ini untuk Online dan Ranked.</small></div>
          <small>Halaman beta, tombol di halaman depan, dan pengumuman otomatis ikut berubah. Pengumuman yang kamu tulis sendiri tidak diganti.</small></section>
          <section><h2>Update game</h2>
          <p class="cocok">${ikon('lock-key')}Wajib versi terbaru: ${aman(data.atur.update.terbaru)}</p>
          ${isian('update.android', 'Tautan unduh Android', 'inputmode="url" maxlength="300" placeholder="Kosong: haqstudio.my.id" autocomplete="off"')}
          ${isian('update.pc', 'Tautan unduh PC', 'inputmode="url" maxlength="300" placeholder="Kosong: haqstudio.my.id" autocomplete="off"')}
          <div class="kolom"><label for="f-update.catatan">Catatan perubahan</label><textarea id="f-update.catatan" data-isi="update.catatan" maxlength="400">${aman(kini.update?.catatan ?? '')}</textarea></div>
          <small>Ikut rilis terbaru dengan sendirinya. Versi yang lebih lama harus update dulu untuk main Online dan Ranked. Mode Offline tetap bisa main, dengan pengingat.</small></section>`;
    },
    email: () => {
      const s = surel, tab = `<fieldset class="tab"><legend class="sembunyi">Kotak email</legend>${KOTAK.map(([id, nama]) => `<label>${nama}<input type="radio" name="kotak" id="em-${id}" value="${id}"${s.kotak === id ? ' checked' : ''}></label>`).join('')}</fieldset>`;
      const atas = judul('Email', `<button class="alat" data-email="segar" aria-label="Segarkan" title="Segarkan">${ikon('arrows-clockwise')}</button><button class="utama" data-email="tulis">${ikon('pencil-simple')}Tulis</button>`) + tab;
      if (s.tulis) return `${judul('Tulis email')}<section><form id="em-tulis">
        ${s.milik.length > 1 ? `<div class="kolom"><label for="em-dari">Dari</label><select id="em-dari" data-surel="alamat">${s.milik.map((a) => `<option value="${aman(a.id)}"${a.id === Number(s.tulis.alamat) ? ' selected' : ''}>${aman(a.email)}</option>`).join('')}</select></div>` : ''}
        <div class="kolom"><label for="em-kepada">Kepada</label><input id="em-kepada" data-surel="kepada" type="text" inputmode="email" autocapitalize="none" autocomplete="off" spellcheck="false" maxlength="1000" required placeholder="nama@gmail.com" value="${aman(s.tulis.kepada)}"></div>
        <div class="kolom"><label for="em-judul">Judul</label><input id="em-judul" data-surel="judul" maxlength="200" required value="${aman(s.tulis.judul)}"></div>
        <div class="kolom"><label for="em-isi">Isi</label><textarea id="em-isi" data-surel="isi" rows="10" maxlength="20000" required>${aman(s.tulis.isi)}</textarea></div>
        <div class="lagi"><button class="utama">${ikon('paper-plane-right')}Kirim</button><button type="button" data-email="batal">Batal</button></div></form></section>`;
      if (s.buka) return layarBaca(s.buka);
      if (s.kotak === 'pemain') return `${atas}<section><p>Kabar untuk semua pemain yang sudah daftar akun. Dikirim pelan-pelan, satu kali untuk tiap orang.</p>${s.pemain === undefined ? '<p role="status">Memuat...</p>' : kartuSurat(s.pemain)}</section>`;
      return `${atas}<section>
        <div class="saring"><form id="em-cari" class="sebaris" role="search"><label class="sembunyi" for="em-kata">Cari email</label><input id="em-kata" type="search" maxlength="80" enterkeyhint="search" placeholder="Cari nama, alamat, atau isi" value="${aman(s.cari)}"><button class="alat" aria-label="Cari" title="Cari">${ikon('magnifying-glass')}</button></form>
        ${s.milik.length > 1 && s.kotak !== 'sampah' ? `<div><label class="sembunyi" for="em-alamat">Alamat</label><select id="em-alamat"><option value="0">Semua alamat</option>${s.milik.map((a) => `<option value="${aman(a.id)}"${a.id === s.alamat ? ' selected' : ''}>${aman(a.email)}</option>`).join('')}</select></div>` : ''}</div>
        ${s.galat ? `<p class="pesan" role="alert">${aman(s.galat)}</p>` : ''}
        ${!s.daftar ? (s.galat ? '' : '<p role="status">Memuat...</p>') : s.daftar.length ? `<ul class="surel">${s.daftar.map((x) => `<li${x.belum ? ' class="belum"' : ''}><button data-email="baca" data-id="${aman(x.id)}">
          <b>${x.belum ? '<span class="sembunyi">Belum dibaca: </span>' : ''}${aman(x.keluar ? 'Ke ' + x.kepada : x.nama || x.dari)}</b><time>${jamSurel(x.waktu)}</time>
          <span class="isi">${x.gagal ? '<span class="salah">Gagal terkirim</span>' : ''}<span class="judul-surel">${aman(x.judul || 'Tanpa judul')}</span><small>${aman(x.cuplik)}</small></span></button></li>`).join('')}</ul>`
          : `<p class="kosong">${s.cari ? 'Tidak ada email yang cocok.' : { masuk: 'Belum ada email masuk.', terkirim: 'Belum ada email terkirim.', sampah: 'Sampahnya kosong.' }[s.kotak]}</p>`}
        ${s.lanjut ? '<div class="lagi"><button data-email="lagi">Email yang lebih lama</button></div>' : ''}
        </section><small>Mau menambah alamat email baru? <a href="https://mail.haqstudio.my.id" target="_blank" rel="noopener">Buka setelan Cloud Mail</a>.</small>`;
    },
    game() {
      const segar = `<button data-game="segar">${ikon('arrows-clockwise')}Segarkan</button>`;
      if (!game) return `${judul('Server game', segar)}${kartuServer()}<section><p role="status">${aman(gameGalat || 'Memuat...')}</p></section>`;
      // daftar yang tidak dikirim server jangan membuat tab ini macet di "Memuat"
      for (const k of ['papanMobile', 'papanPc', 'laporan', 'turnamen', 'event', 'riwayat', 'misi', 'komunitas', 'laporanKomunitas']) if (!Array.isArray(game[k])) game[k] = [];
      game.musim ??= { nama: '', mulai: Date.now(), selesai: Date.now(), hadiah: {} };
      game.musim.hadiah ??= {};
      const papan = (isi) => tabel(['Peringkat', 'Pemain', 'Tingkat', 'Poin'], isi.map((x, i) => [i + 1, `<b>${aman(x.username)}</b>`, aman(x.tingkat), aman(x.poin)]), 'Belum ada.');
      const tanggal = (w) => new Date(w).toLocaleString('id-ID', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });
      const bagian = (id, isi) => `<div class="bagian-game" data-sub="${id}"${subGame === id ? '' : ' hidden'}>${isi}</div>`, aduan = game.laporan.length + game.laporanKomunitas.length;
      const daftarOnline = Array.isArray(game.daftarOnline)
        ? [...game.daftarOnline].filter((x) => x && x.username).sort((a, b) => String(a.username).localeCompare(String(b.username), 'id')) : null;
      const jumlahOnline = daftarOnline ? daftarOnline.length : (game.online ?? 0);
      const namaPlatform = (p) => p === 'mobile' ? 'HP' : p === 'pc' ? 'PC' : 'Platform tidak diketahui';
      return `${judul('Server game', segar)}${kartuServer()}
        <div class="tab" role="group" aria-label="Bagian server game">${[['umum', 'Umum'], ['aduan', `Laporan pemain${aduan ? ` (${aduan})` : ''}`], ['jadwal', 'Musim dan event'], ['hadiah', 'Gacha dan hadiah']].map(([id, nama]) => `<button data-ke-sub="${id}" aria-pressed="${subGame === id}">${nama}</button>`).join('')}</div>
        ${bagian('umum', `<ul class="angka"><li><span>${ikon('users')}Pemain online</span><b>${aman(jumlahOnline)}</b></li><li><span>${ikon('user')}Akun terdaftar</span><b>${aman(game.akun)}</b></li></ul>
        <section><h2>Sedang online</h2>${daftarOnline === null
          ? '<p class="kosong">Server game belum mengirim daftar pemain online. Angka di atas tetap dari server, daftar namanya muncul sesudah server diperbarui.</p>'
          : tabel(['Pemain', 'Platform'], daftarOnline.map((x) => [`<b>${aman(x.username)}</b>`, aman(namaPlatform(x.platform))]), 'Tidak ada pemain yang sedang online.')}</section>
        <div class="berdua"><section><h2>Leaderboard HP</h2>${papan(game.papanMobile)}</section><section><h2>Leaderboard PC</h2>${papan(game.papanPc)}</section></div>
        <section><h2>Riwayat laga online</h2>${tabel(['Waktu', 'Mode', 'Pemain', 'Lawan', 'Skor', 'Poin'], game.riwayat.slice(0, 50).map((r) => [tanggal(r.waktu), aman(r.mode), aman(r.username), aman(r.lawan), `${aman(r.skorSaya)}-${aman(r.skorLawan)}`, r.poin ? aman((r.poin > 0 ? '+' : '') + r.poin) : '']), 'Belum ada riwayat.')}</section>
        <section><h2>Akun GM</h2>${tabel(['Akun', 'Level', 'Koin di server', 'Versi save', 'Tim', ''], (game.gmAkun || []).map((g) => (g.ada ? [`<b>${aman(g.username)}</b>`, aman(g.level ?? '-'), aman(g.koin ?? '-'), aman(g.saveVersion), aman(g.tim || '-'), `<button data-game="paksa-gm" data-nama="${aman(g.username)}">Paksa koin penuh</button>`] : [`<b>${aman(g.username)}</b><small>Akunnya tidak ada di server</small>`, '-', '-', '-', '-', ''])), 'Belum ada akun GM yang dipasang di server.')}</section>`)}
        ${bagian('aduan', `<section><h2>Laporan chat</h2>${laporanGalat ? `<p class="salah" role="alert">${aman(laporanGalat)}</p>` : ''}${tabel(['Terlapor', 'Isi chat', 'Pelapor', 'Waktu', ''], game.laporan.map((r) => [`<b>${aman(r.terlapor)}</b>${r.dibisuSampai && r.dibisuSampai > Date.now() ? `<small>Dibisu sampai ${tanggal(r.dibisuSampai)}</small>` : ''}`, aman(r.teks), aman(r.pelapor), `${tanggal(r.waktu)}<small>${aman(r.ruang)}</small>`,
          r.dibisuSampai && r.dibisuSampai > Date.now() ? `<button data-game="buka-bisu" data-nama="${aman(r.terlapor)}">Buka bisu</button>` : `<button data-game="bisu" data-nama="${aman(r.terlapor)}">Bisu 24 jam</button>`]), 'Belum ada laporan.')}</section>
        <section><h2>Laporan komunitas</h2>${tabel(['Komunitas', 'Alasan', 'Pelapor', 'Waktu'], game.laporanKomunitas.map((r) => [`<b>${aman(r.nama)}</b>`, aman(r.alasan), aman(r.pelapor), tanggal(r.waktu)]), 'Belum ada laporan komunitas.')}</section>
        <section><h2>Komunitas pemain</h2>${tabel(['Komunitas', 'Klub', 'Ketua', 'Anggota', ''], game.komunitas.map((k) => [`<b>${aman(k.nama)}</b>${k.deskripsi ? `<small>${aman(k.deskripsi)}</small>` : ''}${k.papan?.length ? `<small>Papan: ${aman(k.papan[0].isi)}</small>` : ''}`, aman(k.klub?.nama || '-'), aman(k.ketua || '-'), `${aman(k.jumlahAnggota)}/${aman(k.batasAnggota)}<small>${k.terbuka ? 'terbuka' : 'tertutup'}</small>`, `<button data-game="hapus-komunitas" data-id="${aman(k.id)}">Hapus</button>`]), 'Belum ada komunitas.')}</section>`)}
        ${bagian('jadwal', `<section><h2>Musim ranked</h2><form id="game-musim"><div class="kolom"><label for="gm-nama">Nama musim</label><input id="gm-nama" maxlength="60" required value="${aman(game.musim.nama)}"></div>
        <div class="kolom"><label for="gm-mulai">Mulai</label><input id="gm-mulai" type="datetime-local" required value="${waktuLokal(game.musim.mulai)}"></div>
        <div class="kolom"><label for="gm-selesai">Selesai</label><input id="gm-selesai" type="datetime-local" required value="${waktuLokal(game.musim.selesai)}"></div>
        ${['Gang','Kampung','Kecamatan','Kota','Nusantara'].map((t) => `<div class="kolom"><label for="gm-${t}">Hadiah ${t} (koin)</label><input id="gm-${t}" type="number" min="0" max="100000" value="${aman(game.musim.hadiah[t] ?? 0)}"></div>`).join('')}
        <button class="utama">Simpan musim</button></form></section>
        <section><h2>Turnamen online</h2>${tabel(['Turnamen', 'Mulai', 'Platform', 'Peserta', ''], game.turnamen.map((x) => [`<b>${aman(x.nama)}</b>`, tanggal(x.mulai), aman(x.platform), aman(x.peserta?.length ?? 0), `<button data-game="hapus-turnamen" data-id="${aman(x.id)}">Hapus</button>`]), 'Belum ada jadwal.')}
        <form id="game-turnamen"><h3>Jadwalkan turnamen baru</h3><div class="kolom"><label for="gt-nama">Nama turnamen</label><input id="gt-nama" maxlength="60" required></div>
        <div class="kolom"><label for="gt-mulai">Mulai</label><input id="gt-mulai" type="datetime-local" required></div>
        <div class="kolom"><label for="gt-platform">Platform</label><select id="gt-platform"><option value="semua">Semua</option><option value="mobile">HP</option><option value="pc">PC</option></select></div>
        <button class="utama">Jadwalkan turnamen</button></form></section>
        <section><h2>Event</h2>${tabel(['Event', 'Status', 'Peserta', ''], game.event.map((e) => [`<b>${aman(e.judul)}</b>`, aman(e.status), aman(e.jumlahPeserta), `<button data-game="hapus-event" data-id="${aman(e.id)}">Hapus</button>`]), 'Belum ada event.')}
        <form id="game-event"><h3>Buat event baru</h3><div class="kolom"><label for="ge-judul">Judul event</label><input id="ge-judul" maxlength="60" required></div>
        <div class="kolom"><label for="ge-warna">Warna</label><input id="ge-warna" maxlength="20" value="emas"></div>
        <div class="kolom"><label for="ge-mulai">Mulai</label><input id="ge-mulai" type="datetime-local" required></div>
        <div class="kolom"><label for="ge-selesai">Selesai</label><input id="ge-selesai" type="datetime-local" required></div>
        <div class="kolom"><label for="ge-syarat">Syarat ikut</label><input id="ge-syarat" maxlength="300" placeholder="Main online 3 kali"></div>
        <div class="kolom"><label for="ge-target">Target</label><input id="ge-target" type="number" min="1" max="100" value="3"></div>
        <div class="kolom"><label for="ge-jenis">Jenis target</label><select id="ge-jenis"><option value="laga">Main online</option><option value="menang">Menang online</option><option value="gol">Gol online</option></select></div>
        <div class="kolom"><label for="ge-koin">Hadiah koin</label><input id="ge-koin" type="number" min="0" max="100000" value="500"></div>
        <div class="kolom"><label for="ge-perlengkapan">Hadiah perlengkapan</label><input id="ge-perlengkapan" maxlength="60" placeholder="Boleh kosong"></div>
        <button class="utama">Buat event</button></form></section>`)}
        ${bagian('hadiah', `<section><h2>Kirim hadiah</h2><form id="game-hadiah"><div class="kolom"><label for="gh-nama">Username pemain</label><input id="gh-nama" maxlength="24" required autocomplete="off"></div>
        <div class="kolom"><label for="gh-judul">Judul</label><input id="gh-judul" maxlength="60" required></div>
        <div class="kolom"><label for="gh-koin">Koin</label><input id="gh-koin" type="number" min="1" max="100000" value="100" required></div>
        <button class="utama">Kirim ke kotak hadiah</button></form></section>
        <section><h2>Gacha</h2><form id="game-gacha">
        <div class="kolom"><label for="gg-harga">Harga koin hasil main</label><input id="gg-harga" type="number" min="1" max="10000" required value="${aman(game.gacha?.harga ?? 100)}"></div>
        <div class="kolom"><label for="gg-pity">Pity jaminan Epik atau Legenda</label><input id="gg-pity" type="number" min="5" max="100" required value="${aman(game.gacha?.pityTarget ?? 25)}"></div>
        ${['biasa','langka','epik','legenda'].map((t) => `<div class="kolom"><label for="gg-${t}">Peluang ${t} persen</label><input id="gg-${t}" type="number" min="0" max="100" required value="${aman(game.gacha?.peluang?.[t] ?? 0)}"></div>`).join('')}
        <div class="kolom"><label for="gg-mulai">Mulai</label><input id="gg-mulai" type="datetime-local" value="${game.gacha?.mulai ? waktuLokal(game.gacha.mulai) : ''}"></div>
        <div class="kolom"><label for="gg-selesai">Selesai</label><input id="gg-selesai" type="datetime-local" value="${game.gacha?.selesai && game.gacha.selesai < 4102444800000 ? waktuLokal(game.gacha.selesai) : ''}"></div>
        <small>Status sekarang: ${(!game.gacha?.mulai || Date.now() >= game.gacha.mulai) && (!game.gacha?.selesai || Date.now() < game.gacha.selesai) ? 'aktif, pemain bisa putar' : 'tutup, tombol putar di game mati dan pesan tutup tampil jelas'}. Kosongkan Selesai supaya gacha selalu aktif.</small>
        <small>Isi bawaan kosmetik dan koleksi saja. Peluang wajib jumlah 100 persen, tampil jelas di game. Tidak ada uang asli dan tidak ada pembelian koin.</small>
        <button class="utama">Simpan gacha</button></form></section>
        <section><h2>Misi harian online</h2><form id="game-misi">${game.misi.map((m, i) => `<div class="kolom"><label for="gmi-${i}">Misi ${i + 1}</label><input id="gmi-${i}" maxlength="80" required value="${aman(m.judul)}"><small>${aman(m.jenis)} target ${aman(m.target)}, ${aman(m.koin)} koin</small></div>`).join('')}<button class="utama">Simpan judul misi</button></form></section>`)}`;
    },
    pemain() {
      const a = akun, status = (x) => [x.online && 'Online', x.blokir && 'Diblokir', x.bisuSampai && 'Dibisukan', !x.sah && 'Belum verifikasi'].filter(Boolean).join(', ');
      if (a.buka) return layarPemain(a.buka, status(a.buka));
      return `${judul('Pemain', `<button class="alat" data-akun="segar" aria-label="Segarkan" title="Segarkan">${ikon('arrows-clockwise')}</button>`)}<section>
        <form id="ak-cari" class="saring"><div class="sebaris"><input id="ak-kata" type="search" maxlength="100" placeholder="Cari username atau email" aria-label="Cari username atau email" value="${aman(a.cari)}"><button class="alat" aria-label="Cari" title="Cari">${ikon('magnifying-glass')}</button></div>
        <select id="ak-saring" aria-label="Tampilkan">${[['semua', 'Semua pemain'], ['online', 'Sedang online'], ['belum', 'Belum verifikasi email'], ['bisu', 'Sedang dibisukan'], ['blokir', 'Diblokir']].map(([v, n]) => `<option value="${v}"${a.saring === v ? ' selected' : ''}>${n}</option>`).join('')}</select></form>
        ${a.galat ? `<p class="pesan" role="alert">${aman(a.galat)}</p>` : ''}
        ${!a.daftar ? (a.galat ? '' : '<p role="status">Memuat...</p>') : a.daftar.length ? `<ul class="surel">${a.daftar.map((x) => `<li><button data-akun="lihat" data-nama="${aman(x.username)}">
          <span class="siapa"><b>${aman(x.username)}</b><time title="Waktu daftar">${jamSurel(x.dibuat)}</time></span><span class="isi"><span class="judul-surel">${aman(x.email)}</span><small>${status(x)}</small></span></button></li>`).join('')}</ul>${a.lanjut ? '<div class="lagi"><button data-akun="lagi">Tampilkan yang lebih lama</button></div>' : ''}`
        : `<p class="kosong">${a.cari || a.saring !== 'semua' ? 'Tidak ada yang cocok.' : 'Belum ada pemain yang daftar.'}</p>`}</section>`;
    },
    halaman() {
      const teks = (b) => teksAsal.filter((t) => t.bagian === b).map(({ kunci, asal }) => {
        const v = kini.teks[kunci] ?? asal, n = aman(namaTeks(kunci, asal));
        return `<div class="teks"><span><label for="x-${kunci}">${n}</label><button type="button" class="alat" data-asal="${kunci}" ${v === asal ? 'hidden' : ''} aria-label="Kembalikan ${n}" title="Kembalikan">${ikon('arrow-counter-clockwise')}</button></span>${asal.length > 48 ? `<textarea id="x-${kunci}" data-teks="${kunci}" maxlength="500">${aman(v)}</textarea>` : `<input id="x-${kunci}" data-teks="${kunci}" maxlength="120" value="${aman(v)}">`}</div>`;
      }).join('');
      const lain = {
        pembuka: () => isian('unduh', 'Tautan unduh', 'inputmode="url" maxlength="300" placeholder="Kosong: rilis terbaru di GitHub" autocomplete="off"') + sakelar('hitungan', 'Tampilkan jumlah unduhan') + sakelar('pc', 'Tampilkan versi PC'),
        kreator: () => {
          const baris = (v, aksi, redup = '') => `<li data-id="${v.id}" class="${redup}"><img src="https://i.ytimg.com/vi/${v.id}/default.jpg" alt="" width="96" height="54" loading="lazy" referrerpolicy="no-referrer"><span><b>${aman(v.judul)}</b><small>${aman(v.channel)}${v.tonton ? `, ${aman(v.tonton.toLocaleString('id-ID'))} kali ditonton` : ''}</small></span><span class="aksi">${aksi}</span></li>`;
          const alat = (aksi, i, nama, v) => `<button type="button" class="alat" data-video="${aksi}" aria-label="${nama} ${aman(v.judul)}" title="${nama}">${ikon(i)}</button>`;
          const t = data.temuan, baru = t.video.filter((v) => !kini.kreator.some((x) => x.id === v.id));
          return `<h3>Pilihanmu</h3><ul class="video">${kini.kreator.map((v, i) => baris(v, (i ? alat('naik', 'caret-down', 'Naikkan', v) : '') + alat('hapus', 'trash', 'Hapus', v))).join('')}</ul>
          ${kini.kreator.length < 12 ? `<form id="video" class="kolom"><label for="f-video">Tautan video YouTube</label><div class="sebaris"><input id="f-video" inputmode="url" maxlength="300" placeholder="https://youtu.be/..." autocomplete="off" required><button class="alat" aria-label="Tambah video" title="Tambah video">${ikon('plus')}</button></div></form>` : ''}
          <small>Video paling atas tampil di layar besar.</small>
          <h3>Ditemukan otomatis</h3>${sakelar('kreatorOtomatis', 'Langsung tampilkan video baru')}
          ${t.siap ? `<div class="lagi"><button type="button" data-video="cari">${ikon('arrows-clockwise')}Cari sekarang</button><small>${t.galat ? aman(t.galat) : `Dicari tiap 3 jam, terakhir ${waktu(t.dicek)}.`}</small></div>
          <ul class="video">${baru.map((v) => baris(v, (kini.kreator.length < 12 ? alat('pilih', 'caret-down', 'Pindahkan ke pilihan', v) : '') + (v.tolak ? alat('tampilkan', 'eye-slash', 'Tampilkan', v) : alat('tolak', 'eye', 'Sembunyikan', v)), v.tolak ? 'tertutup' : '')).join('')}</ul>
          ${baru.length ? '' : '<small>Belum ada video lain.</small>'}`
          : `<small>Butuh kunci gratis dari Google, sekali saja. Buka <a href="https://console.cloud.google.com/apis/library/youtube.googleapis.com" target="_blank" rel="noopener">Google Cloud</a>, aktifkan YouTube Data API v3, lalu buat Kunci API di menu Kredensial.</small>`}
          <form id="kunci-video" class="kolom"><label for="f-kunci-video">Kunci YouTube</label><div class="sebaris"><input id="f-kunci-video" type="password" autocomplete="off" placeholder="${t.siap ? 'Tempel untuk mengganti' : 'Tempel di sini'}" required><button class="alat" aria-label="Simpan kunci YouTube" title="Simpan kunci YouTube">${ikon('floppy-disk')}</button></div></form>`;
        },
        penalti: () => pilih('penalti.lapangan', 'Lapangan awal', [['arena', 'Arena'], ['gor', 'GOR'], ['gang', 'Gang sore'], ['gang_malam', 'Gang malam']]) + pilih('penalti.kiper', 'Kiper awal', [[0, 'Mudah'], [1, 'Normal'], [2, 'Sulit']]),
        seragam: () => pilihWarna('seragam.kaus', 'Kaus awal') + pilihWarna('seragam.celana', 'Celana awal') + pilihWarna('seragam.aksen', 'Aksen awal') + pilih('seragam.motif', 'Motif awal', [[0, 'Polos'], [1, 'Garis'], [2, 'Selempang'], [9, 'Kilat']]),
        kaki: () => SOSIAL.map(({ ikon: k, nama: n }) => `<div class="kolom"><div class="berikon">${ikon(k)}<input data-isi="sosial.${k}" aria-label="${n}" inputmode="url" maxlength="300" placeholder="Kosong: disembunyikan" autocomplete="off" value="${aman(kini.sosial[k])}"></div>${salahDi('sosial.' + k)}</div>`).join(''),
      };
      return `${judul('Halaman')}<section>
          <div>${BAGIAN.map((b) => `<details data-id="${b.id}" data-ke="${b.ke ?? '#' + b.id}" ${terbuka.has(b.id) ? 'open' : ''}><summary>${ikon(b.ikon)}${b.nama}${b.id in kini.bagian ? `<input type="checkbox" class="sakelar" data-isi="bagian.${b.id}" aria-label="Tampilkan ${b.nama}" ${kini.bagian[b.id] ? 'checked' : ''}>` : ''}<svg class="ik buka" aria-hidden="true"><use href="#i-caret-down"/></svg></summary><div>${teks(b.id)}${lain[b.id]?.() ?? ''}</div></details>`).join('')}</div>
          <small>Teks yang dikosongkan tidak ditampilkan.</small></section>`;
    },
  };
  const gambar = () => {
    const isi = $('#isi'), aktif = document.activeElement;
    let kunci = null, urutan = -1;
    if (aktif && isi.contains(aktif)) {
      const bisa = [...isi.querySelectorAll('a[href],button,input,select,textarea,summary,[tabindex]')].filter((e) => !e.disabled && e.offsetParent !== null);
      urutan = bisa.indexOf(aktif);
      const li = aktif.closest('li[data-id]')?.dataset.id;
      kunci = aktif.id ? `#${CSS.escape(aktif.id)}`
        : aktif.dataset.komentar ? `[data-komentar="${aktif.dataset.komentar}"]`
        : aktif.dataset.aksi ? `[data-aksi="${aktif.dataset.aksi}"]`
        : aktif.dataset.game ? `[data-game="${aktif.dataset.game}"]${aktif.dataset.id ? `[data-id="${CSS.escape(aktif.dataset.id)}"]` : aktif.dataset.nama ? `[data-nama="${CSS.escape(aktif.dataset.nama)}"]` : ''}`
        : aktif.dataset.email ? `[data-email="${aktif.dataset.email}"]${aktif.dataset.id ? `[data-id="${CSS.escape(aktif.dataset.id)}"]` : ''}`
        : aktif.dataset.donasiLagi ? '[data-donasi-lagi]'
        : aktif.dataset.komentarLagi ? '[data-komentar-lagi]'
        : aktif.dataset.laporanHapus ? `[data-laporan-hapus="${aktif.dataset.laporanHapus}"]`
        : aktif.dataset.asal ? `[data-asal="${aktif.dataset.asal}"]`
        : aktif.getAttribute('aria-label') ? `[aria-label="${CSS.escape(aktif.getAttribute('aria-label'))}"]` : null;
      if (li && (aktif.dataset.komentar || aktif.dataset.aksi)) kunci = `li[data-id="${CSS.escape(li)}"] ${kunci}`;
    }
    isi.innerHTML = LAYAR[tab]();
    $$('nav button').forEach((b) => { if (b.dataset.tab === tab) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current'); });
    $('#intip').hidden = !berpratinjau();
    if (berpratinjau() && matchMedia('(min-width:1181px)').matches) pasangBingkai();
    cekSimpan();
    perbarui();
    if (urutan >= 0 && document.activeElement === document.body) {
      const bisa = [...isi.querySelectorAll('a[href],button,input,select,textarea,summary,[tabindex]')].filter((e) => !e.disabled && e.offsetParent !== null);
      ((kunci && isi.querySelector(kunci)) || bisa[Math.min(urutan, bisa.length - 1)])?.focus();
    }
  };
  const jamTanggal = (w) => new Date(w).toLocaleString('id-ID', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });
  const kartuServer = () => {
    const s = server, form = `<form id="game-hook" class="kolom"><label for="f-hook">Alamat deploy hook</label><div class="sebaris"><input id="f-hook" type="password" maxlength="600" autocomplete="off" placeholder="${s?.siap ? 'Tempel untuk mengganti' : 'Tempel di sini'}" required><button class="alat" aria-label="Simpan alamat deploy hook" title="Simpan alamat deploy hook">${ikon('floppy-disk')}</button></div><small>Setelah disimpan, alamatnya tidak bisa dibaca lagi dari panel.</small></form>`;
    const [jenis, kata, ket] = !s ? ['', 'Memeriksa server...', ''] : s.galat ? ['mati', 'Belum bisa diperiksa', s.galat]
      : s.sedang ? ['sedang', 'Redeploy sedang berjalan', 'Halaman ini boleh ditinggal. Nanti ada kabar kalau sudah selesai.']
      : s.macet ? ['mati', 'Redeploy terakhir belum terlihat selesai', `Diminta ${jamTanggal(s.diminta)}. ${s.jalan ? 'Server yang lama masih jalan.' : 'Servernya tidak menjawab.'} Cek menu Deployments di Altare.`]
      : s.jalan ? ['jalan', 'Server jalan', s.mulai ? `Menyala sejak ${jamTanggal(s.mulai)}` : ''] : ['mati', 'Server tidak menjawab', 'Tekan Segarkan. Kalau tetap begini, coba Redeploy.'];
    return `<section id="kartu-server"><div class="server ${jenis}" role="status"><i></i><span><b>${kata}</b>${ket ? `<small>${aman(ket)}</small>` : ''}</span>${s?.siap ? `<button class="utama" data-game="redeploy"${s.sedang ? ' aria-disabled="true"' : ''}>${ikon('cloud-arrow-up')}Redeploy</button>` : ''}</div>
      ${!s || s.galat ? '' : s.siap ? `<details><summary>Ganti alamat deploy hook<svg class="ik buka" aria-hidden="true"><use href="#i-caret-down"/></svg></summary><div>${form}</div></details>`
        : `<h3>Redeploy dari sini, sekali sambung</h3><ol class="cara"><li>Di Altare, buka aplikasi server game, lalu <b>Deployments</b>, <b>Deploy hooks</b>.</li><li>Buat hook baru untuk cabang <b>main</b>.</li><li>Salin alamatnya, lalu tempel di bawah ini.</li></ol>${form}`}</section>`;
  };
  /** Isi bawaan email ke pemain; bisa diubah di formulirnya sebelum dikirim. */
  const SURAT = { tunggu: { judul: 'Yuk ikut open beta FUTSAL 27 di Play Store', tombol: 'Lihat cara ikut', tautan: 'https://haqstudio.my.id/beta/',
    isi: 'Makasih sudah main FUTSAL 27.\n\nGamenya sedang disiapkan masuk Play Store, dan kami butuh penguji. Gabung dulu ke grup Google kami pakai akun yang ada di Play Store HP kamu. Begitu Google meloloskan gamenya, tautan betanya dikirim ke email kamu lewat grup itu.\n\nVersi yang sekarang jangan dihapus dulu, karena simpanan offline tidak ikut pindah.\n\nAda pertanyaan? Tanya saja di grup Telegram kami, tautannya ada di halaman yang sama.' },
    beta: { judul: 'Open beta FUTSAL 27 sudah dibuka', tombol: 'Ikut beta', tautan: 'https://haqstudio.my.id/beta/',
    isi: 'Makasih sudah main FUTSAL 27.\n\nOpen betanya sudah dibuka di Play Store. Gabung dulu ke grup Google kami pakai akun yang ada di Play Store HP kamu, lalu buka tautan betanya dan tekan Jadi penguji.\n\nVersi yang sekarang jangan dihapus dulu, karena simpanan offline tidak ikut pindah.\n\nAda pertanyaan? Tanya saja di grup Telegram kami, tautannya ada di halaman yang sama.' },
    rilis: { judul: 'FUTSAL 27 sudah ada di Play Store', tombol: 'Buka halamannya', tautan: 'https://haqstudio.my.id/beta/',
    isi: 'Makasih sudah main FUTSAL 27.\n\nGamenya sekarang bisa dipasang langsung dari Play Store, jadi update-nya otomatis.\n\nVersi dari web itu aplikasi terpisah. Jangan dihapus dulu kalau masih ada simpanan offline, karena simpanannya tidak ikut pindah. Progres akun online tetap ikut.' } };
  const kartuSurat = (k) => {
    if (!k) return '<p>Belum bisa dipakai. Server gamenya perlu Redeploy dulu, tombolnya ada di tab Server game.</p>';
    if (!k.siap) return '<p>Pengirim email belum dipasang di server game.</p>';
    const s = k.surat, selesai = s?.status === 'selesai', angka = s && `${aman(s.terkirim)} terkirim${s.gagal ? `, ${aman(s.gagal)} gagal` : ''}`;
    if (s && !selesai) return `<p><b>${aman(s.judul)}</b><br>${angka}, ${aman(k.penerima)} menunggu giliran. ${s.status === 'jalan' ? `Hari ini ${aman(s.hariIni)} dari paling banyak ${aman(s.sehari)}.` : 'Sedang dihentikan.'}</p>
      ${s.galat ? `<p class="salah" role="alert">${aman(s.galat)}</p>` : ''}<button class="utama" data-game="surat-${s.status === 'jalan' ? 'berhenti">Hentikan' : 'lanjut">Lanjutkan'}</button>`;
    return `${s ? `<p>Email terakhir, ${aman(s.judul)}: ${angka}.</p>` : ''}<form id="game-surat">
      <div class="kolom"><label for="gs-judul">Judul</label><input id="gs-judul" maxlength="80" required value="${aman(SURAT[asli.play.tahap].judul)}"></div>
      <div class="kolom"><label for="gs-isi">Isi</label><textarea id="gs-isi" maxlength="1500" rows="9" required>${aman(SURAT[asli.play.tahap].isi)}</textarea></div>
      <div class="kolom"><label for="gs-tombol">Tulisan di tombol</label><input id="gs-tombol" maxlength="30" value="${aman(SURAT[asli.play.tahap].tombol)}"></div>
      <div class="kolom"><label for="gs-tautan">Tautan tombol</label><input id="gs-tautan" type="url" maxlength="300" value="${aman(SURAT[asli.play.tahap].tautan)}"></div>
      <div class="kolom"><label for="gs-sehari">Paling banyak sehari</label><input id="gs-sehari" type="number" min="1" max="5000" required value="50"><small>Resend gratis cuma 100 email sehari, termasuk kode verifikasi pemain baru. Jangan lebih dari 50 kalau masih paket gratis.</small></div>
      <div class="kolom"><label for="gs-nama">Kirim contoh ke username</label><input id="gs-nama" maxlength="24" autocomplete="off"></div>
      <button type="button" data-game="surat-contoh">Kirim contoh dulu</button>
      <button class="utama">Kirim ke ${aman(k.penerima)} pemain</button></form>`;
  };
  const isiSurat = (aksi) => ({ aksi, judul: $('#gs-judul').value, isi: $('#gs-isi').value, tombol: $('#gs-tombol').value, tautan: $('#gs-tautan').value, sehari: Number($('#gs-sehari').value) });
  // --- Email: baca, balas, tulis, dan kabar ke semua pemain di satu tempat. Lewat server game, jadi tanpa masuk kedua kali
  const KOTAK = [['masuk', 'Masuk'], ['terkirim', 'Terkirim'], ['sampah', 'Sampah'], ['pemain', 'Ke semua pemain']];
  const surelBaru = () => ({ kotak: 'masuk', alamat: 0, cari: '', milik: [], daftar: null, lanjut: null, galat: '', buka: null, tulis: null, draf: {}, pemain: undefined });
  let surel = surelBaru(), urutSurel = 0, gulirSurel = 0;
  const BUTUH_REDEPLOY = 'Server gamenya perlu Redeploy dulu. Tombolnya ada di tab Server game.';
  const mintaSurel = (perintah) => panggil('/game/kotak', 'POST', perintah);
  const jamSurel = (w) => { const d = new Date(w), n = new Date(); return d.toDateString() === n.toDateString() ? d.toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' })
    : d.toLocaleDateString('id-ID', { day: 'numeric', month: 'short', ...(d.getFullYear() === n.getFullYear() ? {} : { year: 'numeric' }) }); };
  const lencana = () => {
    if (surel.kotak !== 'masuk' || surel.cari || surel.alamat) return;      // hitungannya hanya dari kotak masuk utuh
    const n = (surel.daftar ?? []).filter((x) => x.belum).length, l = $('#em-lencana');
    l.hidden = !n; l.textContent = n > 9 ? '9+' : n;
    l.closest('button').setAttribute('aria-label', n ? `Email, ${n} belum dibaca` : 'Email');
    $('#menu').classList.toggle('ada-surel', n > 0);
  };
  // Isi email orang lain: tanpa skrip, tanpa formulir, dan gambar dari luar ditahan kebijakan halaman (CSP)
  const bingkaiSurel = (x) => `<!doctype html><meta name="referrer" content="no-referrer"><base target="_blank"><style>body{margin:0;padding:2px;font:16px/1.55 Arial,sans-serif;color:#1d1814;background:#fff;overflow-wrap:anywhere}img{max-width:100%;height:auto}</style>`
    + (x.html.trim() || `<div style="white-space:pre-wrap">${aman(x.teks)}</div>`);
  const layarBaca = (x) => `<section class="surel-buka"><div class="lagi"><button data-email="kembali">${ikon('arrow-left')}Kembali</button>
      ${x.memuat || x.galat ? '' : x.dibuang ? '<button data-email="pulih">Pulihkan</button><button data-email="musnah">Hapus selamanya</button>'
        : `<button data-email="hapus">${ikon('trash')}Hapus</button>${x.keluar ? '' : '<button data-email="belum">Tandai belum dibaca</button>'}`}</div>
    <h2>${aman(x.judul || 'Tanpa judul')}</h2>
    <p class="siapa"><span><b>${aman(x.nama || x.dari)}</b> ${x.nama ? aman(x.dari) : ''}<br>Ke ${aman(x.kepada || '-')}${x.tembusan ? `<br>Tembusan ${aman(x.tembusan)}` : ''}</span><time>${aman(new Date(x.waktu).toLocaleString('id-ID', { dateStyle: 'medium', timeStyle: 'short' }))}</time></p>
    ${x.gagal ? '<p class="salah">Email ini gagal terkirim.</p>' : ''}
    ${x.memuat ? '<p role="status">Memuat...</p>' : x.galat ? `<p class="pesan" role="alert">${aman(x.galat)}</p>` : `<iframe id="em-bingkai" title="Isi email" sandbox="allow-same-origin allow-popups allow-popups-to-escape-sandbox" srcdoc="${aman(bingkaiSurel(x))}"></iframe>
    ${/<img[^>]+src\s*=\s*["']?https?:\/\/(?!mail\.haqstudio\.my\.id\/)/i.test(x.html) ? '<small>Gambar dari luar tidak dimuat, supaya pengirimnya tidak bisa melacak kamu.</small>' : ''}${x.terpotong ? '<small>Emailnya panjang sekali, jadi bagian akhirnya dipotong.</small>' : ''}
    ${x.lampiran.length ? `<ul class="lampiran">${x.lampiran.map((l) => `<li><a href="${aman(l.tautan)}" target="_blank" rel="noopener noreferrer">${ikon('paperclip')}<span>${aman(l.nama)}</span><small>${l.ukuran >= 1e6 ? (l.ukuran / 1e6).toFixed(1).replace('.', ',') + ' MB' : Math.max(1, Math.round(l.ukuran / 1e3)) + ' KB'}</small></a></li>`).join('')}</ul>` : ''}
    ${x.keluar || x.dibuang ? '' : `<form id="em-balas"><div class="kolom"><label for="em-balasan">Balas ke ${aman(x.nama || x.dari)}</label><textarea id="em-balasan" rows="5" maxlength="20000" required>${aman(surel.draf[x.id] ?? '')}</textarea></div><button class="utama">${ikon('paper-plane-right')}Kirim balasan</button></form>`}`}</section>`;
  const gambarSurel = () => { lencana(); if (tab === 'email') gambar(); };
  const muatSurel = async ({ lagi = false, senyap = false } = {}) => {
    const s = surel, ke = ++urutSurel, r = await mintaSurel({ aksi: 'daftar', kotak: s.kotak, alamat: s.alamat, cari: s.cari, ...(lagi ? { sesudah: s.lanjut } : {}) });
    if (!data || $('#panel').hidden || s !== surel || ke !== urutSurel) return;      // sudah keluar, atau sudah pindah kotak
    if (!r.ok || r.siap === false) {
      if (senyap || r.sebab === 'masuk') return;
      s.galat = r.ok ? 'Pengirim email belum dipasang di server game.' : r.error === 'tidak_ditemukan' ? BUTUH_REDEPLOY : r.pesan;
      gambarSurel();
      return;
    }
    const baru = lagi ? [...s.daftar, ...r.surat.filter((x) => !s.daftar.some((y) => y.id === x.id))] : r.surat;
    if (senyap && !s.galat && sama(baru, s.daftar)) return;
    Object.assign(s, { galat: '', milik: r.alamat, daftar: baru, lanjut: r.lanjut });
    if (senyap && (s.buka || s.tulis || sedangMengetik())) lencana(); else gambarSurel();
  };
  const muatPemain = async () => {
    const s = surel, r = await panggil('/game/surat');
    if (!data || $('#panel').hidden || s !== surel) return;
    s.pemain = r.ok ? r : null;
    if (tab === 'email' && s.kotak === 'pemain' && !s.tulis) gambar();
  };
  const segarkanSurel = () => (surel.kotak === 'pemain' ? muatPemain() : muatSurel());
  const bukaSurel = async (id) => {
    const s = surel, k = s.daftar.find((x) => x.id === id);
    s.buka = { ...k, memuat: true }; gulirSurel = scrollY;
    gambar(); scrollTo(0, 0); $('[data-email=kembali]').focus();
    const r = await mintaSurel({ aksi: 'baca', id, keluar: k.keluar });
    if (s !== surel || s.buka?.id !== id) return;
    if (r.ok) { s.buka = { ...r.surat, dibuang: k.dibuang }; k.belum = false; } else s.buka = { ...k, galat: r.pesan };
    gambarSurel();
  };
  const tutupSurel = (buang) => {
    const id = surel.buka?.id;
    surel.buka = null;
    if (buang) surel.daftar = surel.daftar.filter((x) => x.id !== id);
    gambarSurel(); scrollTo(0, gulirSurel);
    ($(`[data-email=baca][data-id="${id}"]`) ?? $(`#em-${surel.kotak}`))?.focus({ preventScroll: true });
  };
  const klikSurel = async (b) => {
    const aksi = b.dataset.email, s = surel, x = s.buka;
    if (aksi === 'baca') return bukaSurel(Number(b.dataset.id));
    if (aksi === 'kembali') return tutupSurel();
    if (aksi === 'segar') { await segarkanSurel(); return kabar('Sudah terbaru', Boolean(surel.galat)); }
    if (aksi === 'lagi') return muatSurel({ lagi: true });
    if (aksi === 'tulis') { s.tulis = { kepada: '', judul: '', isi: '', alamat: s.alamat || s.milik[0]?.id || 0 }; gambar(); scrollTo(0, 0); return $('#em-kepada').focus(); }
    if (aksi === 'batal') { if ((s.tulis.isi || s.tulis.judul) && !confirm('Tulisannya akan hilang. Batal menulis?')) return; s.tulis = null; gambar(); return $('[data-email=tulis]').focus(); }
    if (aksi === 'musnah' && !confirm('Hapus email ini selamanya? Ini tidak bisa dibatalkan.')) return;
    const r = await mintaSurel({ aksi, id: x.id });
    if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); return; }
    if (aksi === 'belum') { const k = s.daftar.find((y) => y.id === x.id); if (k) k.belum = true; }
    if (s.buka === x) tutupSurel(aksi !== 'belum');
    kabar({ hapus: 'Dipindah ke Sampah', musnah: 'Dihapus selamanya', pulih: 'Dikembalikan', belum: 'Ditandai belum dibaca' }[aksi]);
  };
  const kirimSurel = async (isi) => {
    const r = await mintaSurel({ aksi: 'kirim', ...isi });
    if (r.ok || r.sebab === 'masuk') return r.ok;
    // jawaban yang putus di tengah jalan: emailnya mungkin sudah berangkat
    kabar(r.error ? r.pesan : 'Belum pasti terkirim. Cek kotak Terkirim dulu sebelum mengirim lagi.', true);
    return false;
  };
  $('#isi').addEventListener('input', (e) => {
    if (e.target.dataset.surel && surel.tulis) surel.tulis[e.target.dataset.surel] = e.target.value;      // tulisan tidak hilang saat pindah tab
    if (e.target.id === 'em-balasan' && surel.buka) surel.draf[surel.buka.id] = e.target.value;
  });
  $('#isi').addEventListener('change', (e) => {
    if (e.target.id === 'ak-saring') { Object.assign(akun, { saring: e.target.value, cari: $('#ak-kata').value.trim(), daftar: null, lanjut: null, galat: '' }); gambar(); muatAkun(); $('#ak-saring').focus(); return; }
    if (e.target.name === 'kotak') Object.assign(surel, { kotak: e.target.value, alamat: 0, cari: '' });
    else if (e.target.id === 'em-alamat') surel.alamat = Number(e.target.value);
    else return;
    Object.assign(surel, { daftar: null, lanjut: null, galat: '' });
    gambar(); segarkanSurel();
  });
  // gambar yang ditahan dibuang, lalu tinggi bingkai mengikuti isinya: tidak ada gulir di dalam gulir
  const ukurSurel = (f) => { f.style.height = 0; f.style.height = f.contentDocument.documentElement.scrollHeight + 4 + 'px'; };
  $('#isi').addEventListener('load', (e) => {
    if (e.target.id !== 'em-bingkai') return;
    for (const g of [...e.target.contentDocument.images]) if (!g.naturalWidth && !g.alt) g.remove();
    ukurSurel(e.target);
  }, true);
  addEventListener('resize', () => { const f = $('#em-bingkai'); if (f) ukurSurel(f); });      // HP diputar
  setInterval(() => { if (data && tab === 'email' && !document.hidden && !surel.buka && !surel.tulis && surel.kotak === 'masuk' && !surel.cari && surel.daftar && surel.daftar.length <= 30) muatSurel({ senyap: true }); }, 60_000);

  // --- akun pemain
  const akunBaru = () => ({ cari: '', saring: 'semua', daftar: null, lanjut: null, galat: '', buka: null, gulir: 0 });
  let akun = akunBaru(), urutAkun = 0;
  const layarPemain = (x, status) => {
    const isi = [['Email', aman(x.email)], ['Keadaan', status || 'Aktif'], x.bisuSampai && ['Dibisukan sampai', jamTanggal(x.bisuSampai)], ['Daftar', jamTanggal(x.dibuat)],
      ...(x.memuat ? [] : [['Terakhir menyimpan', x.disimpan ? jamTanggal(x.disimpan) : 'Belum pernah'], ['Level', aman(x.level ?? '-')], ['Koin', x.koin == null ? '-' : Number(x.koin).toLocaleString('id-ID')], ['Tim', aman(x.tim || '-')],
        ['Poin ranked', [x.poinHp != null && `${aman(x.poinHp)} di HP`, x.poinPc != null && `${aman(x.poinPc)} di PC`].filter(Boolean).join(', ') || 'Belum main'], ['Laga online', `${aman(x.laga)} laga, ${aman(x.menang)} menang, ${aman(x.gol)} gol`]])].filter(Boolean);
    const tombol = (aksi, i, n, kelas = '') => `<button data-akun="${aksi}"${kelas && ` class="${kelas}"`}>${ikon(i)}${n}</button>`;
    return `<div class="lagi"><button data-akun="kembali">${ikon('arrow-left')}Kembali</button></div>${judul(aman(x.username))}
      <section><dl class="rinci">${isi.map(([n, v]) => `<div><dt>${n}</dt><dd>${v}</dd></div>`).join('')}</dl>${x.memuat ? '<p role="status">Memuat...</p>' : ''}</section>
      <section><h2>Bantu pemain</h2><div class="lagi">${x.blokir ? '' : tombol('kode', 'key', x.sah ? 'Kirim kode ganti PIN' : 'Kirim kode verifikasi')}${tombol('tulis', 'envelope-simple', 'Tulis email')}</div>
        ${x.sah ? `<form id="ak-hadiah"><h3>Kirim hadiah</h3><div class="kolom"><label for="ah-judul">Judul</label><input id="ah-judul" maxlength="60" required></div><div class="kolom"><label for="ah-koin">Koin</label><input id="ah-koin" type="number" min="1" max="100000" value="100" required></div><button class="utama">${ikon('gift')}Kirim hadiah</button></form>` : ''}</section>
      <section><h2>Tindakan</h2><div class="lagi">${x.bisuSampai ? tombol('buka-bisu', 'speaker-high', 'Buka bisu') : tombol('bisu', 'speaker-slash', 'Bisukan chat 24 jam')}${tombol('keluarkan', 'sign-out', 'Keluarkan dari semua perangkat')}${x.blokir ? tombol('buka-blokir', 'check-circle', 'Buka blokir') : tombol('blokir', 'prohibit', 'Blokir akun', 'bahaya')}</div></section>`;
  };
  const muatAkun = async ({ lagi = false } = {}) => {
    const a = akun, ke = ++urutAkun, r = await panggil('/game/akun', 'POST', { aksi: 'daftar', cari: a.cari, saring: a.saring, ...(lagi ? { sesudah: a.lanjut } : {}) });
    if (!data || $('#panel').hidden || a !== akun || ke !== urutAkun) return;
    if (!r.ok) { if (r.sebab === 'masuk') return; a.galat = r.error === 'tidak_ditemukan' ? BUTUH_REDEPLOY : r.pesan; }
    else Object.assign(a, { galat: '', lanjut: r.lanjut, daftar: lagi ? [...a.daftar, ...r.pemain.filter((x) => !a.daftar.some((y) => y.username === x.username))] : r.pemain });
    if (tab === 'pemain' && !a.buka) gambar();
  };
  const lihatAkun = async (nama) => {
    const a = akun, r = await panggil('/game/akun', 'POST', { aksi: 'lihat', username: nama });
    if (a !== akun || a.buka?.username !== nama) return;
    if (!r.ok) { if (r.sebab !== 'masuk') { kabar(r.pesan, true); a.buka.memuat = false; } return; }
    a.buka = r.pemain;
    const i = a.daftar?.findIndex((x) => x.username === nama) ?? -1;
    if (i >= 0) a.daftar[i] = r.pemain;
    if (tab === 'pemain') { const fokus = document.activeElement?.dataset?.akun; gambar(); if (fokus) ($(`[data-akun="${fokus}"]`) ?? $('[data-akun=kembali]')).focus({ preventScroll: true }); }
  };
  const klikAkun = async (b) => {
    const aksi = b.dataset.akun, a = akun, x = a.buka;
    if (aksi === 'segar') { await muatAkun(); return kabar('Sudah terbaru', Boolean(akun.galat)); }
    if (aksi === 'lagi') return muatAkun({ lagi: true });
    if (aksi === 'lihat') { a.buka = { ...a.daftar.find((y) => y.username === b.dataset.nama), memuat: true }; a.gulir = scrollY; gambar(); scrollTo(0, 0); $('[data-akun=kembali]').focus(); return lihatAkun(b.dataset.nama); }
    if (aksi === 'kembali') { a.buka = null; gambar(); scrollTo(0, a.gulir); $(`[data-nama="${CSS.escape(x.username)}"]`)?.focus({ preventScroll: true }); return; }
    if (aksi === 'tulis') { if (surel.tulis && (surel.tulis.isi || surel.tulis.judul) && !confirm('Masih ada email yang belum dikirim. Ganti dengan yang baru?')) return; surel.buka = null; surel.tulis = { kepada: x.email, judul: '', isi: '', alamat: surel.alamat || surel.milik[0]?.id || 0 }; buka('email'); if (!surel.milik.length) muatSurel(); return $('#em-judul')?.focus(); }
    const tanya = { kode: `Kirim kode ke ${x.email}?`, keluarkan: `Keluarkan ${x.username} dari semua perangkat? Laga ranked yang sedang berjalan dihitung kalah.`, blokir: `Blokir ${x.username}? Akunnya tidak bisa dipakai masuk sampai kamu buka lagi.` }[aksi];
    if (tanya && !confirm(tanya)) return;
    const [jalan, isi, kata] = { kode: ['akun', { aksi: 'kode' }, 'Kode dikirim ke emailnya'], keluarkan: ['akun', { aksi: 'keluarkan' }, 'Sudah dikeluarkan'], bisu: ['mute', { menit: 1440 }, 'Dibisukan 24 jam'],
      'buka-bisu': ['unmute', {}, 'Bisunya dibuka'], blokir: ['disable', {}, 'Akunnya diblokir'], 'buka-blokir': ['enable', {}, 'Blokirnya dibuka'] }[aksi];
    const r = await panggil('/game/' + jalan, 'POST', { ...isi, username: x.username });
    if (r.sebab === 'masuk') return;
    kabar(r.ok ? kata : r.pesan, !r.ok);
    if (r.ok && aksi !== 'kode') await lihatAkun(x.username);
  };

  /** Kartu Server: selama Redeploy berjalan dilihat tiap 10 detik, juga saat tab lain dibuka. */
  let jamServer = 0;
  const gambarServer = () => { const k = $('#kartu-server'); if (k) k.outerHTML = kartuServer(); };
  const terimaServer = (r) => {
    clearTimeout(jamServer);
    const selesai = server?.sedang && !r.sedang && !r.macet && r.jalan;
    server = r; gambarServer();
    if (r.sedang) jamServer = setTimeout(muatServer, 10_000);
    if (selesai) { kabar('Redeploy selesai, server baru sudah jalan'); muatGame(); }
  };
  const muatServer = async () => {
    const r = await panggil('/server');
    if (!data || $('#panel').hidden) return;
    if (r.ok) return terimaServer(r);
    if (server?.sedang) { clearTimeout(jamServer); jamServer = setTimeout(muatServer, 10_000); return; }
    if (r.sebab !== 'masuk') { server = { galat: r.pesan }; gambarServer(); }
  };
  const muatGame = async () => {
    const [r, laporan] = await Promise.all([panggil('/game/overview'), panggil('/game/reports')]);
    if (!data || $('#panel').hidden) return;   // keluar selagi menunggu: jangan gambar lagi
    if (r.ok) { game = { ...r, laporan: laporan.ok ? (laporan.laporan ?? laporan.reports ?? []) : (game?.laporan ?? []) }; gameGalat = ''; laporanGalat = laporan.ok ? '' : 'Laporan chat belum termuat dari server game. Yang tampil di bawah bisa jadi bukan yang terbaru.'; }
    else { game = null; gameGalat = r.pesan || 'Kendali game belum tersambung.'; }
    if (tab === 'game') gambar();
  };
  let laporanHp = null;
  const muatLaporan = async () => {
    const r = await panggil('/laporan');
    if (!data || $('#panel').hidden) return;
    if (r.ok) laporanHp = r; else if (r.sebab !== 'masuk') kabar(r.pesan, true);
    if (tab === 'laporan') gambar();
  };
  const buka = (t, cobaTeks = false) => {
    tab = t; gambar(); scrollTo(0, 0);
    if (t === 'game') { muatGame(); muatServer(); }
    if (t === 'laporan') muatLaporan();
    if (t === 'pemain' && !akun.buka) muatAkun();
    if (t === 'email' && !surel.buka && !surel.tulis) segarkanSurel();
    if (t === 'halaman' && cobaTeks && !teksAsal.length)
      muatTeks().then((siap) => { if (tab !== 'halaman') return; gambar(); if (!siap) kabar('Teks halaman belum termuat. Cek internetmu, lalu buka tab ini lagi.', true); });
  };
  // --- menu samping di layar kecil
  const bukaMenu = (ya) => {
    document.body.classList.toggle('menu-buka', ya);
    $('#menu').setAttribute('aria-expanded', ya);
    $('#tirai').hidden = !ya;
  };
  $('#menu').onclick = () => { bukaMenu(!document.body.classList.contains('menu-buka')); if (document.body.classList.contains('menu-buka')) $('nav [aria-current]')?.focus(); };
  $('#tirai').onclick = () => bukaMenu(false);
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && document.body.classList.contains('menu-buka')) { bukaMenu(false); $('#menu').focus(); } });
  $('nav').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) { tutupIntip(); if ($('#menu').getAttribute('aria-expanded') === 'true') { bukaMenu(false); $('#menu').focus({ preventScroll: true }); } buka(b.dataset.tab, true); if (tab !== 'halaman') kirim({ ke: { ringkasan: '#atas', komentar: '#saran', pengumuman: '#atas', game: '#atas', pemain: '#atas', rilis: '#atas' }[tab] ?? '#donatur' }); } });
  $('#isi').addEventListener('toggle', (e) => { const d = e.target; if (d.dataset?.id && d.tagName === 'DETAILS') { if (d.open) { terbuka.add(d.dataset.id); kirim({ ke: d.dataset.ke }); } else terbuka.delete(d.dataset.id); } }, true);

  // --- tombol di dalam layar
  const urus = async (perintah, kata, berhasil) => {
    const r = await panggil('/donatur', 'POST', perintah);
    if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); return; }
    berhasil?.();
    gabungDonasi(r, perintah);
    data.papan = r.papan;
    gambar();
    kabar(kata);
  };
  const urusKomentar = async (perintah, kata) => {
    const r = await panggil('/komentar', 'POST', perintah);
    if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); return; }
    gabungKomentar(r, perintah);
    if (perintah.aksi === 'balas') balas = null;
    gambar();
    kabar(kata);
  };
  $('#isi').addEventListener('click', async (e) => {
    const b = e.target.closest('button');
    if (!b || b.getAttribute('aria-disabled')) return;
    // aksi ke server ditandai sibuk supaya klik ganda tidak mengirim dua kali;
    // klik pertama "Yakin hapus?" hanya mengganti tulisan, jadi tidak ditandai
    const yakinDulu = (b.dataset.game === 'hapus-event' || b.dataset.game === 'hapus-turnamen' || b.dataset.game === 'hapus-komunitas') && b.dataset.yakin !== '1';
    if (!yakinDulu && (b.dataset.game || b.dataset.aksi || b.dataset.donasiLagi || b.dataset.komentarLagi || b.dataset.komentar === 'sembunyi' || b.dataset.komentar === 'hapus' || b.dataset.email || b.dataset.akun))
      b.setAttribute('aria-disabled', 'true');
    if (b.dataset.akun) { try { await klikAkun(b); } finally { b.removeAttribute('aria-disabled'); } return; }
    if (b.dataset.email) { try { await klikSurel(b); } finally { b.removeAttribute('aria-disabled'); } return; }
    if (b.dataset.komentar) {
      const k = data.komentar.find((x) => x.id === Number(b.closest('li').dataset.id)), aksi = b.dataset.komentar;
      if (aksi === 'balas') { balas = { id: k.id, isi: k.balasan }; gambar(); $('#f-balas').focus(); }
      if (aksi === 'batal') { balas = null; gambar(); }
      if (aksi === 'sembunyi') await urusKomentar({ aksi, id: k.id, sembunyi: !k.sembunyi }, k.sembunyi ? 'Ditampilkan' : 'Disembunyikan');
      if (aksi === 'hapus' && confirm(`Hapus komentar ${k.nama}? Ini tidak bisa dibatalkan.`)) await urusKomentar({ aksi, id: k.id }, 'Dihapus');
      b.removeAttribute('aria-disabled');
      return;
    }
    if (b.dataset.game) {
      if (b.dataset.game === 'segar') await Promise.all([muatGame(), muatServer()]);
      const onlineKini = Array.isArray(game?.daftarOnline) ? game.daftarOnline.length : game?.online;
      if (b.dataset.game === 'redeploy' && confirm(`Pasang kode terbaru di server game?${onlineKini ? ` Sekarang ada ${onlineKini} pemain online, sambungannya bisa putus sebentar.` : ' Pemain yang sedang online bisa putus sebentar.'}`)) {
        const r = await panggil('/server', 'POST', { aksi: 'pasang' });
        if (r.ok) { terimaServer(r); kabar('Redeploy dimulai'); } else if (r.sebab !== 'masuk') kabar(r.pesan, true);
      }
      if (b.dataset.game === 'surat-contoh') { const r = await panggil('/game/surat', 'POST', { ...isiSurat('contoh'), username: $('#gs-nama').value }); kabar(r.ok ? 'Contoh terkirim. Cek emailnya' : r.pesan, !r.ok); }
      if (b.dataset.game === 'surat-berhenti' || b.dataset.game === 'surat-lanjut') { const r = await panggil('/game/surat', 'POST', { aksi: b.dataset.game.slice(6) }); kabar(r.ok ? 'Tersimpan' : r.pesan, !r.ok); await muatPemain(); }
      if (b.dataset.game === 'paksa-gm') { const r = await panggil('/game/gm-force', 'POST', { username: b.dataset.nama }); const g = (r.gmAkun || []).find((x) => x.username === b.dataset.nama); const beres = r.ok && g && g.koin === 999999 && g.paksaBerhasil !== false; kabar(beres ? 'Save GM ' + b.dataset.nama + ' dipaksa koin penuh, versi save ' + g.saveVersion : (r.pesan || 'Save GM belum berubah di server. Coba segarkan lalu paksa lagi.'), !beres); muatGame(); }
      if (b.dataset.game === 'bisu') { const r = await panggil('/game/mute', 'POST', { username: b.dataset.nama, menit: 1440 }); kabar(r.ok ? b.dataset.nama + ' dibisu 24 jam' : r.pesan, !r.ok); if (r.ok) muatGame(); }
      if (b.dataset.game === 'buka-bisu') { const r = await panggil('/game/unmute', 'POST', { username: b.dataset.nama }); kabar(r.ok ? 'Bisu ' + b.dataset.nama + ' dibuka' : r.pesan, !r.ok); if (r.ok) muatGame(); }
      if (b.dataset.game === 'hapus-event' && (b.dataset.yakin === '1' || (b.dataset.yakin = '1', b.textContent = 'Yakin hapus?', false))) { const r = await panggil('/game/event/delete', 'POST', { id: b.dataset.id }); kabar(r.ok ? 'Event dihapus' : r.pesan, !r.ok); if (r.ok) muatGame(); }
      if (b.dataset.game === 'hapus-komunitas' && (b.dataset.yakin === '1' || (b.dataset.yakin = '1', b.textContent = 'Yakin hapus?', false))) { const r = await panggil('/game/community/delete', 'POST', { id: b.dataset.id }); kabar(r.ok ? 'Komunitas dihapus' : r.pesan, !r.ok); if (r.ok) muatGame(); }
      if (b.dataset.game === 'hapus-turnamen' && (b.dataset.yakin === '1' || (b.dataset.yakin = '1', b.textContent = 'Yakin hapus?', false))) { const r = await panggil('/game/tournament/delete', 'POST', { id: b.dataset.id }); kabar(r.ok ? 'Turnamen dihapus' : r.pesan, !r.ok); if (r.ok) muatGame(); }
      b.removeAttribute('aria-disabled');
      return;
    }
    if (b.dataset.donasiLagi) {
      const r = await panggil('/donatur?kursor=' + encodeURIComponent(data.kursorDonasi));
      if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); }
      else {
        const ada = new Set(data.donasi.map((x) => x.id));
        data.donasi = [...data.donasi, ...r.donasi.filter((x) => !ada.has(x.id))];
        data.jumlahDonasi = r.jumlahDonasi;
        data.dariSaweria = r.dariSaweria;
        data.kursorDonasi = r.kursorDonasi;
        gambar();
        kabar(`Menampilkan ${data.donasi.length} dari ${aman(data.jumlahDonasi)} donasi`);
      }
      b.removeAttribute('aria-disabled');
      return;
    }
    if (b.dataset.komentarLagi) {
      const r = await panggil('/komentar?sebelum=' + encodeURIComponent(data.kursorKomentar));
      if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); }
      else {
        const ada = new Set(data.komentar.map((x) => x.id));
        data.komentar = [...data.komentar, ...r.komentar.filter((x) => !ada.has(x.id))];
        data.jumlahKomentar = r.jumlahKomentar;
        data.kursorKomentar = r.kursorKomentar;
        gambar();
        kabar(`Menampilkan ${data.komentar.length} dari ${aman(data.jumlahKomentar)} komentar`);
      }
      b.removeAttribute('aria-disabled');
      return;
    }
    if (b.dataset.laporanHapus) {
      const r = await panggil('/laporan', 'POST', { aksi: 'hapus', id: Number(b.dataset.laporanHapus) });
      if (r.ok) { laporanHp = r; gambar(); kabar('Dihapus'); } else if (r.sebab !== 'masuk') kabar(r.pesan, true);
      return;
    }
    if (b.dataset.video) {
      const aksi = b.dataset.video, id = b.closest('li')?.dataset.id;
      if (aksi === 'cari' || aksi === 'tolak' || aksi === 'tampilkan') {
        b.setAttribute('aria-disabled', 'true');
        const r = await panggil('/video', 'POST', aksi === 'cari' ? { aksi } : { aksi: 'tolak', id, tolak: aksi === 'tolak' });
        b.removeAttribute('aria-disabled');
        if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); return; }
        data.temuan = r.temuan;
        kabar(aksi === 'cari' ? 'Daftarnya sudah terbaru' : aksi === 'tolak' ? 'Disembunyikan' : 'Ditampilkan');
      } else if (aksi === 'pilih') {
        const { judul, channel, tautan } = data.temuan.video.find((v) => v.id === id);
        kini.kreator.push({ id, judul, channel, tautan });
      } else {
        const i = kini.kreator.findIndex((v) => v.id === id), [v] = kini.kreator.splice(i, 1);
        if (aksi === 'naik') kini.kreator.splice(i - 1, 0, v);
      }
      gambar();
      return;
    }
    if (b.dataset.keSub) {      // cuma ganti yang terlihat: isian yang belum disimpan tidak hilang
      subGame = b.dataset.keSub;
      for (const x of $$('[data-ke-sub]')) x.setAttribute('aria-pressed', x === b);
      for (const x of $$('[data-sub]')) x.hidden = x.dataset.sub !== subGame;
      b.scrollIntoView({ inline: 'nearest', block: 'nearest' });
      return;
    }
    if (b.dataset.keTab) { buka(b.dataset.keTab); $('nav [aria-current]')?.focus(); }
    if (b.dataset.asal) { const i = $(`[data-teks="${b.dataset.asal}"]`); i.value = teksAsal.find((t) => t.kunci === b.dataset.asal).asal; i.dispatchEvent(new Event('input', { bubbles: true })); i.focus(); }
    if (b.id === 'salin') { try { await navigator.clipboard.writeText(WEBHOOK); kabar('Tersalin'); } catch { $('#f-webhook').select(); } }
    const d = b.dataset.aksi && data.donasi.find((x) => x.id === b.closest('li').dataset.id);
    if (!d) return;
    if (b.dataset.aksi === 'sembunyi') await urus({ aksi: 'ubah', id: d.id, sembunyi: !d.sembunyi }, d.sembunyi ? 'Ditampilkan' : 'Disembunyikan');
    if (b.dataset.aksi === 'nama') { const n = prompt('Nama di papan', d.nama); if (n !== null && n.trim()) await urus({ aksi: 'ubah', id: d.id, nama: n }, 'Namanya diganti'); }
    if (b.dataset.aksi === 'hapus' && confirm(`Hapus donasi ${rupiah(d.jumlah)} dari ${d.nama}?`)) await urus({ aksi: 'hapus', id: d.id }, 'Dihapus');
    b.removeAttribute('aria-disabled');
  });
  $('#isi').addEventListener('submit', async (e) => {
    e.preventDefault();
    if (e.target.dataset.sibuk) return;
    e.target.dataset.sibuk = '1';
    const tombol = e.target.querySelector('button'); if (tombol) tombol.setAttribute('aria-disabled', 'true');
    try { await urusSubmit(e); } finally { delete e.target.dataset.sibuk; if (tombol) tombol.removeAttribute('aria-disabled'); }
  });
  const urusSubmit = async (e) => {
    // tanggal selesai sebelum mulai dan peluang gacha bukan 100 persen
    // ditolak di sini dengan pesan jelas, isian tidak hilang
    const rentangSalah = (mulai, selesai) => !(mulai < selesai) && (kabar('Tanggal selesai harus sesudah tanggal mulai.', true), true);
    if (e.target.id === 'game-musim') {
      const mulai = Date.parse($('#gm-mulai').value), selesai = Date.parse($('#gm-selesai').value);
      if (rentangSalah(mulai, selesai)) return;
      const hadiah = Object.fromEntries(['Gang','Kampung','Kecamatan','Kota','Nusantara'].map((t) => [t, Number($('#gm-' + t).value) || 0]));
      const r = await panggil('/game/season', 'POST', { nama: $('#gm-nama').value, mulai, selesai, hadiah });
      kabar(r.ok ? 'Musim tersimpan' : r.pesan, !r.ok); if (r.ok) muatGame();
    }
    if (e.target.id === 'game-turnamen') {
      const r = await panggil('/game/tournament', 'POST', { nama: $('#gt-nama').value, mulai: Date.parse($('#gt-mulai').value), platform: $('#gt-platform').value });
      kabar(r.ok ? 'Turnamen terjadwal' : r.pesan, !r.ok); if (r.ok) muatGame();
    }
    if (e.target.id === 'game-event') {
      const mulai = Date.parse($('#ge-mulai').value), selesai = Date.parse($('#ge-selesai').value);
      if (rentangSalah(mulai, selesai)) return;
      const r = await panggil('/game/event', 'POST', { judul: $('#ge-judul').value, warna: $('#ge-warna').value, mulai, selesai, syarat: $('#ge-syarat').value, target: Number($('#ge-target').value), jenis: $('#ge-jenis').value, hadiahKoin: Number($('#ge-koin').value), hadiahPerlengkapan: $('#ge-perlengkapan').value });
      kabar(r.ok ? 'Event dibuat' : r.pesan, !r.ok); if (r.ok) muatGame();
    }
    if (e.target.id === 'game-gacha') {
      const peluang = Object.fromEntries(['biasa','langka','epik','legenda'].map((t) => [t, Number($('#gg-' + t).value) || 0]));
      const jumlahPeluang = Object.values(peluang).reduce((a, b) => a + b, 0);
      if (jumlahPeluang !== 100) { kabar(`Peluang gacha jumlahnya ${jumlahPeluang} persen, harus 100 persen.`, true); return; }
      const mulai = $('#gg-mulai').value ? Date.parse($('#gg-mulai').value) : 0;
      const selesai = $('#gg-selesai').value ? Date.parse($('#gg-selesai').value) : 4102444800000;
      if (rentangSalah(mulai, selesai)) return;
      const r = await panggil('/game/gacha', 'POST', { harga: Number($('#gg-harga').value), pityTarget: Number($('#gg-pity').value), peluang, mulai, selesai });
      kabar(r.ok ? 'Gacha tersimpan' : r.pesan, !r.ok); if (r.ok) muatGame();
    }
    if (e.target.id === 'game-surat' && confirm(`Kirim email ini ke ${surel.pemain.penerima} pemain? Yang sudah terkirim tidak bisa ditarik.`)) {
      const r = await panggil('/game/surat', 'POST', isiSurat('mulai'));
      kabar(r.ok ? 'Mulai dikirim pelan-pelan' : r.pesan, !r.ok); if (r.ok) await muatPemain();
    }
    if (e.target.id === 'em-cari') { Object.assign(surel, { cari: $('#em-kata').value.trim(), daftar: null, lanjut: null, galat: '' }); gambar(); await muatSurel(); }
    if (e.target.id === 'em-balas') {
      const s = surel, x = s.buka, isi = $('#em-balasan').value;
      if (await kirimSurel({ balas: x.id, kepada: x.dari, judul: /^re:/i.test(x.judul) ? x.judul : 'Re: ' + x.judul, isi, alamat: s.milik.find((a) => x.kepada.toLowerCase().includes(a.email.toLowerCase()))?.id })) {
        delete s.draf[x.id]; if (s === surel && s.buka === x) gambar(); kabar('Balasan terkirim');
      }
    }
    if (e.target.id === 'em-tulis') { const s = surel; if (await kirimSurel({ ...s.tulis, alamat: Number(s.tulis.alamat) })) { s.tulis = null; gambar(); kabar('Email terkirim'); if (s.kotak === 'terkirim') muatSurel(); } }
    if (e.target.id === 'game-hadiah') {
      const r = await panggil('/game/reward', 'POST', { username: $('#gh-nama').value, judul: $('#gh-judul').value, koin: Number($('#gh-koin').value) });
      kabar(r.ok ? 'Hadiah terkirim ke kotak hadiah' : r.pesan, !r.ok); if (r.ok) muatGame();
    }
    if (e.target.id === 'game-misi') {
      const misi = game.misi.map((m, i) => ({ ...m, judul: $('#gmi-' + i).value }));
      const r = await panggil('/game/missions', 'POST', { misi });
      kabar(r.ok ? 'Misi tersimpan' : r.pesan, !r.ok); if (r.ok) muatGame();
    }
    if (e.target.id === 'tambah') await urus({ aksi: 'tambah', nama: $('#t-nama').value, jumlah: Number($('#t-jumlah').value.replace(/\D/g, '')) }, 'Tercatat di papan', () => { tambah = { nama: '', jumlah: '' }; });
    if (e.target.id === 'balas') await urusKomentar({ aksi: 'balas', id: balas.id, isi: balas.isi }, balas.isi.trim() ? 'Balasannya tayang' : 'Balasannya dihapus');
    if (e.target.id === 'video') {
      const r = await panggil('/video', 'POST', { tautan: $('#f-video').value });
      if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); return; }
      if (kini.kreator.some((v) => v.id === r.video.id)) { kabar('Video itu sudah ada di daftar.', true); return; }
      kini.kreator.push(r.video);
      gambar();
      $('#f-video')?.focus();
      kabar('Masuk daftar. Tekan Simpan supaya tayang.');
    }
    if (e.target.id === 'ak-cari') { Object.assign(akun, { cari: $('#ak-kata').value.trim(), daftar: null, lanjut: null, galat: '' }); gambar(); await muatAkun(); $('#ak-kata')?.focus(); }
    if (e.target.id === 'ak-hadiah') {
      const r = await panggil('/game/reward', 'POST', { username: akun.buka.username, judul: $('#ah-judul').value, koin: Number($('#ah-koin').value) });
      if (r.ok) { $('#ah-judul').value = ''; kabar('Masuk ke kotak hadiahnya'); } else if (r.sebab !== 'masuk') kabar(r.pesan, true);
    }
    if (e.target.id === 'game-hook') {
      const r = await panggil('/server', 'POST', { aksi: 'hook', hook: $('#f-hook').value });
      if (r.ok) { terimaServer(r); kabar('Tersimpan. Tombol Redeploy siap dipakai'); } else if (r.sebab !== 'masuk') kabar(r.pesan, true);
    }
    if (e.target.id === 'kunci-video') {
      const r = await panggil('/video', 'POST', { aksi: 'kunci', kunci: $('#f-kunci-video').value });
      if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); return; }
      data.temuan = r.temuan;
      gambar();
      kabar(`Kuncinya jalan. ${r.temuan.video.length} video ditemukan.`);
    }
    if (e.target.id === 'kunci') {
      const r = await panggil('/kunci', 'PUT', { kunci: $('#f-kunci').value });
      if (!r.ok) { if (r.sebab !== 'masuk') kabar(r.pesan, true); return; }
      data.kunci = true;
      gambar();
      kabar('Kuncinya tersimpan');
    }
  };

  mulai();
}
