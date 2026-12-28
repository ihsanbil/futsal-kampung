// Pemain asli dari game, difoto dari 24 sisi. Tiap bagian seragam punya topeng abu-abu, diwarnai kartu grafis.
{
  const $ = (s) => document.querySelector(s);
  const SISI = 24;
  const WARNA = [['c8102e', 'Merah'], ['1f5fd1', 'Biru'], ['f2b705', 'Kuning'], ['1fa34a', 'Hijau'], ['f4f4f4', 'Putih'], ['1b1b20', 'Hitam'], ['ff7a00', 'Jingga'], ['7b2fd0', 'Ungu'], ['0fb5c9', 'Toska'], ['e83e8c', 'Merah muda']];
  const MOTIF = [[0, 'Polos'], [1, 'Garis'], [2, 'Selempang'], [9, 'Kilat']];
  const kini = Object.assign({ kaus: 'c8102e', celana: 'f4f4f4', aksen: 'f2b705', motif: 2 }, Simpan.baca('seragam', {}));
  const kv = $('#pemain');
  const gl = kv.getContext('webgl', { alpha: true, premultipliedAlpha: true });
  let sudut = 2, mulai = false, prog = null;

  const angka = (h) => [0, 2, 4].map((i) => parseInt(h.slice(i, i + 2), 16) / 255);
  const terang = (h) => { const [r, v, l] = angka(h); return r * 0.3 + v * 0.59 + l * 0.11; };

  const siapkan = () => {
    const rakit = (jenis, isi) => { const s = gl.createShader(jenis); gl.shaderSource(s, isi); gl.compileShader(s); return s; };
    prog = gl.createProgram();
    gl.attachShader(prog, rakit(gl.VERTEX_SHADER, 'attribute vec2 p; varying vec2 u; void main(){ u = vec2(p.x*.5+.5, .5-p.y*.5); gl_Position = vec4(p,0.,1.); }'));
    gl.attachShader(prog, rakit(gl.FRAGMENT_SHADER, `precision highp float; varying vec2 u; uniform vec2 petak;
      uniform sampler2D dasar, tKaus, tAksen, tCelana, tTulis; uniform vec3 kaus, aksen, celana, tulis;
      void main(){ vec2 q = (petak + u) / vec2(6., 4.);
        vec4 d = texture2D(dasar, q);
        vec3 k = vec3(texture2D(tKaus, q).r, texture2D(tAksen, q).r, texture2D(tCelana, q).r) * 2.2;
        float kain = smoothstep(.03, .3, k.x + k.y + k.z);      // kilap di kain dikecilkan supaya warnanya pekat
        vec3 c = d.rgb * (1. - .62 * kain) + kaus * k.x + aksen * k.y + celana * k.z;
        c = mix(c, tulis, texture2D(tTulis, q).r);
        gl_FragColor = vec4(min(c, 1.) * d.a, d.a); }`));
    gl.linkProgram(prog);
    gl.useProgram(prog);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.bindAttribLocation(prog, 0, 'p');
    gl.vertexAttribPointer(gl.getAttribLocation(prog, 'p'), 2, gl.FLOAT, false, 0, 0);
    ['dasar', 'tKaus', 'tAksen', 'tCelana', 'tTulis'].forEach((n, i) => gl.uniform1i(gl.getUniformLocation(prog, n), i));
  };

  const kain = {};
  const ambil = (n) => {
    if (kain[n] === undefined) {
      kain[n] = null;
      const i = new Image();
      i.onload = () => {
        const t = gl.createTexture();
        const f = n === 'dasar' ? gl.RGBA : gl.LUMINANCE;
        gl.bindTexture(gl.TEXTURE_2D, t);
        gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false);
        gl.texImage2D(gl.TEXTURE_2D, 0, f, f, gl.UNSIGNED_BYTE, i);
        for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
        kain[n] = t;
        gambar();
      };
      i.src = `aset/pemain-${n}.webp`;
    }
    return kain[n];
  };

  function gambar() {
    if (!gl || !mulai) return;
    if (!prog) siapkan();
    const t = ['dasar', `kaus${kini.motif}`, `aksen${kini.motif}`, 'celana', 'tulis'].map(ambil);
    if (t.some((x) => !x)) return;
    t.forEach((x, i) => { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, x); });
    const k = ((Math.round(sudut) % SISI) + SISI) % SISI;
    const isi = (n, v) => gl.uniform3fv(gl.getUniformLocation(prog, n), v);
    gl.uniform2f(gl.getUniformLocation(prog, 'petak'), k % 6, Math.floor(k / 6));
    isi('kaus', angka(kini.kaus));
    isi('aksen', angka(kini.aksen));
    isi('celana', angka(kini.celana));
    isi('tulis', terang(kini.kaus) > 0.55 ? [0.08, 0.09, 0.11] : [1, 1, 1]);
    gl.viewport(0, 0, kv.width, kv.height);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }

  const ganti = (bagian, nilai) => {
    kini[bagian] = nilai;
    Simpan.tulis('seragam', kini);
    tombol();
    gambar();
  };
  const palet = (bagian, nama) => `<fieldset><legend>${nama}</legend><div class="palet">${WARNA.map(([w, n]) => `<button data-b="${bagian}" data-n="${w}" style="background:#${w}" aria-label="${nama} ${n.toLowerCase()}"></button>`).join('')}</div></fieldset>`;
  $('#warna').innerHTML = palet('kaus', 'Kaus') + palet('celana', 'Celana') + palet('aksen', 'Aksen')
    + `<fieldset><legend>Motif</legend>${MOTIF.map(([i, n]) => `<button class="pil" data-b="motif" data-n="${i}">${n}</button>`).join('')}</fieldset>`;
  const tombol = () => document.querySelectorAll('#warna button').forEach((x) => x.setAttribute('aria-pressed', String(kini[x.dataset.b]) === x.dataset.n));
  $('#warna').addEventListener('click', (e) => { const x = e.target.closest('button'); if (x) ganti(x.dataset.b, x.dataset.b === 'motif' ? +x.dataset.n : x.dataset.n); });
  $('#acak').onclick = () => {
    const acak = () => WARNA[Math.floor(Math.random() * WARNA.length)][0];
    const kaus = acak();
    let aksen = acak();
    while (aksen === kaus) aksen = acak();
    Object.assign(kini, { kaus, aksen, celana: acak(), motif: MOTIF[Math.floor(Math.random() * MOTIF.length)][0] });
    Simpan.tulis('seragam', kini);
    tombol();
    gambar();
  };

  // warna awal dari panel admin, selama pengunjung belum mewarnai sendiri
  document.addEventListener('atur', (e) => {
    if (Simpan.baca('seragam', null) && !e.detail.pratinjau) return;
    Object.assign(kini, e.detail.atur.seragam);
    tombol();
    if (mulai) gambar();
  });

  // --- memutar: geser ke samping, meluncur sebentar setelah dilepas
  let pegang = null, laju = 0;
  kv.addEventListener('pointerdown', (e) => { pegang = [e.clientX, sudut, e.clientX]; laju = 0; kv.setPointerCapture(e.pointerId); });
  kv.addEventListener('pointermove', (e) => {
    if (!pegang) return;
    laju = (e.clientX - pegang[2]) / 16;
    pegang[2] = e.clientX;
    sudut = pegang[1] + (e.clientX - pegang[0]) / 16;
    gambar();
  });
  const lepas = () => {
    if (!pegang) return;
    pegang = null;
    const luncur = () => { if (TENANG || pegang || Math.abs(laju) < 0.03) return; sudut += laju; laju *= 0.92; gambar(); requestAnimationFrame(luncur); };
    luncur();
  };
  kv.addEventListener('pointerup', lepas);
  kv.addEventListener('pointercancel', lepas);
  kv.addEventListener('keydown', (e) => { if (e.key === 'ArrowRight') sudut++; else if (e.key === 'ArrowLeft') sudut--; else return; e.preventDefault(); gambar(); });

  tombol();
  new IntersectionObserver(([e], o) => {
    if (!e.isIntersecting) return;
    mulai = true;
    o.disconnect();
    gambar();
  }, { rootMargin: '400px' }).observe(kv);
}
