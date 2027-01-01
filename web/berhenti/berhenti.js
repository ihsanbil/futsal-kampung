// Tautannya dari email. Berhenti baru dijalankan sesudah tombolnya ditekan, karena beberapa layanan email membuka sendiri semua tautan di dalam surat.
{
  const tombol = document.querySelector('#berhenti'), hasil = document.querySelector('#hasil');
  tombol.onclick = async () => {
    tombol.disabled = true;
    let ok = false;
    try {
      const r = await fetch('/api/pemain/berhenti', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ kunci: new URLSearchParams(location.search).get('k') ?? '' }) });
      ok = r.ok;
      hasil.textContent = (await r.json()).pesan;
    } catch { hasil.textContent = 'Belum tersambung. Periksa internetmu, lalu coba lagi.'; }
    tombol.hidden = ok;
    tombol.disabled = false;
  };
}
