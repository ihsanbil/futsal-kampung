// 29 gocekan yang diperagakan pemain dari gamenya. Tiap gocekan satu lembar gambar, diambil saat dipilih.
{
  const $ = (s) => document.querySelector(s);
  const kv = $('#peraga');
  const g = kv.getContext('2d');
  const D = window.GOCEKAN;
  const lembar = {};
  let kini = null, t = 0, lalu = 0, terlihat = false, jalan = false, lambat = false, putaran = 0;

  const gambar = (i) => {
    if (!lembar[kini.id]?.naturalWidth) return;
    const { kol, w, h, x, y, id } = kini;
    g.clearRect(0, 0, kv.width, kv.height);
    g.drawImage(lembar[id], (i % kol) * w, Math.floor(i / kol) * h, w, h, x, y, w, h);
  };
  const detak = (waktu) => {
    if (!terlihat || !lembar[kini.id].complete || !lembar[kini.id].naturalWidth) { jalan = false; return; }
    t += Math.min(0.1, (waktu - lalu) / 1000) * (lambat ? 0.35 : 0.8);
    lalu = waktu;
    const lama = kini.n / kini.fps, jeda = lambat ? 0.25 : 0.7;
    if (t > lama + jeda) { t = 0; putaran++; }
    gambar(Math.min(kini.n - 1, Math.floor(t * kini.fps)));
    if (TENANG && putaran) { jalan = false; return; }
    requestAnimationFrame(detak);
  };
  const mulai = () => {
    if (jalan || !terlihat || !kini || !lembar[kini.id].complete || !lembar[kini.id].naturalWidth) return;
    jalan = true;
    lalu = performance.now();
    requestAnimationFrame(detak);
  };
  const pilih = (d) => {
    kini = d;
    t = 0;
    putaran = 0;
    $('#g-nama').textContent = d.nama;
    $('#g-arti').textContent = d.arti + '.';
    document.querySelectorAll('#g-daftar button').forEach((b) => b.setAttribute('aria-pressed', b.dataset.id === d.id));
    if (!lembar[d.id]) {
      lembar[d.id] = new Image();
      lembar[d.id].onload = () => { if (kini === d) { gambar(0); mulai(); } };
      lembar[d.id].src = `aset/gocek/${d.id}.webp`;
    } else mulai();
  };
  $('#g-daftar').innerHTML = D.map((d, i) => `<li><button data-id="${d.id}" aria-pressed="${i === 0}">${d.nama}</button></li>`).join('');
  $('#g-daftar').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    pilih(D.find((d) => d.id === b.dataset.id));
  });
  $('#g-lambat').onclick = () => { lambat = !lambat; $('#g-lambat').setAttribute('aria-pressed', lambat); if (TENANG) { t = 0; putaran = 0; } mulai(); };
  new IntersectionObserver(([e]) => {
    terlihat = e.isIntersecting;
    if (terlihat) { if (kini) mulai(); else pilih(D[0]); }
  }, { rootMargin: '200px' }).observe(kv);
  $('#g-nama').textContent = D[0].nama;
  $('#g-arti').textContent = D[0].arti + '.';
}
