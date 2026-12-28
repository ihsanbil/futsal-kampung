// Sambungan langsung ke server (WebSocket): komentar, papan donatur, dan hitungan unduhan berubah sendiri di halaman yang sedang terbuka.
// Kalau putus, disambung lagi sendiri. Kalau jaringannya menolak WebSocket, kabarnya diambil tiap 15 detik.
// Yang berkepentingan mendengarkan kejadian 'kabar' di document.
{
  const pratinjau = parent !== self && location.search === '?pratinjau';
  let kabel = null, gagal = 0, jam;
  const sebar = (d) => document.dispatchEvent(new CustomEvent('kabar', { detail: d }));
  const ambil = () => fetch('api/kabar', { signal: AbortSignal.timeout(10_000) }).then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then(sebar).catch(() => { /* dicoba lagi nanti */ });
  const sambung = () => {
    clearTimeout(jam);
    if (pratinjau || kabel || document.hidden) return;
    try { kabel = new WebSocket(new URL('api/langsung', location.href).href.replace(/^http/, 'ws')); } catch { return; }
    const ini = kabel;
    ini.onmessage = (e) => { if (e.data === 'pong') return; try { const d = JSON.parse(e.data); gagal = 0; sebar(d); } catch { /* kabar rusak, abaikan */ } };
    ini.onclose = () => {
      if (kabel !== ini) return;
      kabel = null;
      if (++gagal > 2) ambil();
      jam = setTimeout(sambung, gagal > 2 ? 15_000 : 1000 * gagal + Math.random() * 1000);
    };
  };
  setInterval(() => { if (kabel?.readyState === 1 && !document.hidden) kabel.send('ping'); }, 45_000);
  document.addEventListener('visibilitychange', sambung);
  addEventListener('online', sambung);
  if (pratinjau) ambil();   // isi awal komentar/papan saja; setelan datang dari panel
  else if (document.readyState === 'complete') sambung(); else addEventListener('load', sambung);
}
