// Pengganti @vercel/blob dan @vercel/functions untuk uji dan untuk menjalankan web di komputer sendiri. Isinya hilang saat dimatikan.
import { registerHooks } from 'node:module';
const isi = `
  const rak = (globalThis.RAK ??= new Map()); let n = 0;
  export class BlobPreconditionFailedError extends Error {}
  export async function get(k) { const b = rak.get(k); return b ? { stream: new Response(b.isi).body, blob: { etag: b.etag } } : null; }
  export async function put(k, v, o) {
    const b = rak.get(k);
    if (o.access !== 'private') throw new Error('harus tertutup');
    if (o.ifMatch ? o.ifMatch !== b?.etag : false) throw new BlobPreconditionFailedError('berubah');
    if (!o.ifMatch && b && !o.allowOverwrite) throw new Error('This blob already exists');
    rak.set(k, { isi: v, etag: String(++n) });
  }`;
const fungsi = 'export const invalidateByTag = async (t) => { (globalThis.BUANG ??= []).push(t); };';
const PURA = { '@vercel/blob': isi, '@vercel/functions': fungsi };
registerHooks({
  resolve: (s, k, lanjut) => (s in PURA ? { url: 'pura:' + s, shortCircuit: true } : lanjut(s, k)),
  load: (u, k, lanjut) => (u.startsWith('pura:') ? { format: 'module', source: PURA[u.slice(5)], shortCircuit: true } : lanjut(u, k)),
});
