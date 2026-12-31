// Video kreator di layar tancap. Daftarnya diatur dari panel; pemutar YouTube baru dimuat sesudah tombol putar ditekan.
{
  const $ = (s) => document.querySelector(s);
  const bagian = $('#kreator'), kain = $('#k-kain'), daftar = $('#k-daftar');
  let video = [], kini = '', tampil = '';

  const gambar = (v, besar) => {
    const g = new Image();
    g.alt = ''; g.loading = 'lazy'; g.decoding = 'async'; g.referrerPolicy = 'no-referrer';
    const biasa = `https://i.ytimg.com/vi/${v.id}/hqdefault.jpg`;
    if (besar) {
      // gambar tajam tidak ada di semua video: YouTube mengirim gambar 120 piksel sebagai gantinya
      g.onload = () => { if (g.naturalWidth <= 120 && g.src !== biasa) g.src = biasa; };
      g.onerror = () => { g.onerror = null; g.src = biasa; };
    }
    g.src = besar ? `https://i.ytimg.com/vi/${v.id}/maxresdefault.jpg` : biasa;
    return g;
  };
  const ringkas = new Intl.NumberFormat('id-ID', { notation: 'compact', maximumFractionDigits: 1 });
  const tonton = (v) => (v.tonton > 0 ? `${ringkas.format(v.tonton)} kali ditonton` : '');
  const keterangan = (v) => {
    $('#k-judul').textContent = v.judul;
    const c = $('#k-channel');
    c.querySelector('span').textContent = v.channel;
    $('#k-tonton').textContent = tonton(v);
    c.href = v.tautan || `https://www.youtube.com/watch?v=${v.id}`;
  };
  const tandai = () => daftar.querySelectorAll('button').forEach((b) => b.setAttribute('aria-pressed', b.dataset.id === kini));

  const pasang = (v) => {
    kini = v.id;
    const b = document.createElement('button');
    b.className = 'putar-video';
    b.setAttribute('aria-label', `Putar ${v.judul}, dari ${v.channel}`);
    b.append(gambar(v, true));
    b.insertAdjacentHTML('beforeend', `<i>${ikon('play')}</i>`);
    b.onclick = () => putar(v);
    kain.replaceChildren(b);
    keterangan(v);
    tandai();
  };
  const putar = (v) => {
    kini = v.id;
    const f = document.createElement('iframe');
    f.src = `https://www.youtube-nocookie.com/embed/${v.id}?autoplay=1&rel=0&playsinline=1`;
    f.title = v.judul;
    f.allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen';
    f.allowFullscreen = true;
    kain.replaceChildren(f);
    keterangan(v);
    tandai();
    f.focus();
  };

  document.addEventListener('atur', (e) => {
    video = e.detail.atur.kreator ?? [];
    bagian.hidden = !video.length || e.detail.atur.bagian.kreator === false;
    const isi = JSON.stringify(video.map(({ tonton: _, ...v }) => v));   // jumlah penonton yang berubah tidak perlu menggambar ulang
    if (bagian.hidden) { kain.replaceChildren(); tampil = ''; return; }
    if (isi === tampil) return;            // setelan yang sama datang dua kali: video yang sedang diputar jangan terputus
    tampil = isi;
    daftar.hidden = video.length < 2;
    daftar.replaceChildren(...video.map((v) => {
      const li = document.createElement('li'), b = document.createElement('button'), t = document.createElement('span'), c = document.createElement('small');
      b.dataset.id = v.id;
      t.textContent = v.judul;
      c.textContent = [v.channel, tonton(v)].filter(Boolean).join(', ');
      b.append(gambar(v), t, c);
      b.onclick = () => { putar(v); kain.scrollIntoView({ block: 'nearest', behavior: TENANG ? 'auto' : 'smooth' }); };
      li.append(b);
      return li;
    }));
    const sedang = kain.querySelector('iframe') && video.find((v) => v.id === kini);
    if (sedang) { keterangan(sedang); tandai(); } else pasang(video[0]);
  });
}
