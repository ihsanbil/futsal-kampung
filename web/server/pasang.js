// Kartu Server di panel: keadaan server game dan tombol Redeploy.
// Redeploy memakai deploy hook Altare, alamat rahasia yang memasang kode terbaru dari GitHub.
// Alamatnya disimpan di gudang dan tidak pernah dikirim balik ke peramban.
import { GAME_SERVER } from './game.js';
import { isi, jawab } from './pintu.js';

export const JEDA = 2 * 60_000, LAMA = 15 * 60_000;      // jarak dua Redeploy, dan batas menunggu server barunya menyala

/** Alamat hook dari isian panel: boleh alamatnya saja, boleh seluruh perintah curl dari Altare. Selain alamat hook Altare ditolak. */
export function ambilHook(v) {
  const m = typeof v === 'string' && v.length <= 600 && /(?:^|[\s"'])(https:\/\/console\.altare\.(?:gg|global)\/api\/deploy-hooks\/[\w-]{1,100}\/[\w-]{8,200})\/?(?=$|[\s"'])/.exec(v);
  return m ? m[1] : '';
}

/** `mulai` diisi server game saat menyala, jadi server yang baru dipasang terlihat dari waktunya yang lebih baru. */
async function keadaan(gudang, ambil) {
  const diminta = await gudang.pasangTerakhir(), siap = Boolean(await gudang.hook()), kini = Date.now();
  const d = await ambil(GAME_SERVER + '/healthz', { signal: AbortSignal.timeout(8000) }).then((r) => (r.ok ? r.json() : null)).catch(() => null);
  const mulai = Number.isSafeInteger(d?.mulai) ? d.mulai : 0, tunggu = diminta > 0 && mulai < diminta;
  return { siap, jalan: d?.ok === true, mulai, diminta, sedang: tunggu && kini - diminta < LAMA, macet: tunggu && kini - diminta >= LAMA };
}

export async function urusServer(req, env, gudang, ambil = fetch) {
  if (req.method === 'GET') return jawab(200, await keadaan(gudang, ambil));
  const d = await isi(req);
  if (d?.aksi === 'hook') {
    const hook = ambilHook(d.hook);
    if (!hook) return jawab(422, { pesan: 'Itu bukan alamat deploy hook Altare. Salin seluruhnya dari Altare.' });
    await gudang.simpanHook(hook);
    return jawab(200, await keadaan(gudang, ambil));
  }
  if (d?.aksi !== 'pasang') return jawab(422, { pesan: 'Perintahnya tidak dikenal' });
  const hook = await gudang.hook();
  if (!hook) return jawab(422, { pesan: 'Tempel dulu alamat deploy hook dari Altare.' });
  if (!(await gudang.mintaPasang(Date.now(), JEDA))) return jawab(429, { pesan: 'Baru saja diminta. Tunggu dua menit sebelum Redeploy lagi.' });
  let status = 0;
  try { status = (await ambil(hook, { method: 'POST', redirect: 'manual', signal: AbortSignal.timeout(12_000) })).status; } catch { /* dijawab di bawah */ }
  console.log(JSON.stringify({ kejadian: 'redeploy', status }));
  if (status >= 200 && status < 300) return jawab(200, await keadaan(gudang, ambil));
  // tanpa jawaban belum tentu gagal, jadi jedanya dibiarkan; yang jelas ditolak boleh langsung dicoba lagi
  if (!status) return jawab(502, { pesan: 'Altare tidak menjawab. Lihat kartu ini dua menit lagi sebelum mencoba lagi.' });
  await gudang.batalPasang();
  return jawab(502, { pesan: [401, 403, 404, 410].includes(status) ? 'Altare tidak mengenal alamat hook itu. Buat yang baru, lalu tempel di sini.' : `Altare menolak Redeploy (kode ${status}). Coba lagi sebentar lagi.` });
}
