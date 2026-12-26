// Jembatan panel admin web ke server game Altare. Panel berkunci
// ADMIN_SANDI, token admin game hanya ada sebagai secret Worker
// GAME_ADMIN_TOKEN dan secret Altare ADMIN_TOKEN dengan nilai sama.
// Token itu tidak pernah dikirim ke peramban atau ke klien pemain.
import { isi, jawab } from './pintu.js';

export const GAME_SERVER = 'https://futsal-kampung.go.altare.global';
const JALUR = new Set([
  'GET /game/overview', 'GET /game/reports',
  'POST /game/season', 'POST /game/tournament', 'POST /game/tournament/delete',
  'POST /game/reward', 'POST /game/event', 'POST /game/event/delete', 'POST /game/gacha', 'POST /game/missions',
  'POST /game/mute', 'POST /game/unmute',
]);

export async function kendaliGame(req, env, jalan, fetchFn = fetch) {
  const rute = req.method + ' ' + jalan;
  if (!JALUR.has(rute)) return jawab(404, { pesan: 'Tidak ada' });
  if (!env.GAME_ADMIN_TOKEN || env.GAME_ADMIN_TOKEN.length < 24)
    return jawab(503, { sebab: 'token_game',
      pesan: 'Token admin game belum dipasang. Tambah secret GAME_ADMIN_TOKEN di Cloudflare futsal27 dengan nilai sama seperti ADMIN_TOKEN di Altare.' });
  const tujuan = jalan === '/game/reports' ? '/v1/admin/reports'
    : jalan === '/game/mute' ? '/v1/admin/mute'
    : jalan === '/game/unmute' ? '/v1/admin/unmute'
    : '/v1/admin' + jalan;
  const badan = req.method === 'POST' ? await isi(req) : null;
  if (req.method === 'POST' && !badan) return jawab(400, { pesan: 'Kirimannya rusak' });
  try {
    const r = await fetchFn(GAME_SERVER + tujuan, {
      method: req.method,
      headers: { 'content-type': 'application/json',
        authorization: 'Bearer ' + env.GAME_ADMIN_TOKEN },
      body: badan ? JSON.stringify(badan) : undefined,
      signal: AbortSignal.timeout(15000),
    });
    const d = await r.json().catch(() => ({}));
    return jawab(r.status, d);
  } catch {
    return jawab(502, { pesan: 'Server game tidak menjawab. Coba lagi sebentar lagi.' });
  }
}
