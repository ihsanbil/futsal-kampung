// Menjalankan web dan panelnya di komputer sendiri: npm run lokal, lalu buka http://localhost:8127/admin (sandi: sandi-percobaan)
import './pura-blob.mjs';
import { createServer } from 'node:http';
import { readFile, stat } from 'node:fs/promises';
import { extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';

process.env.ADMIN_SANDI ??= 'sandi-percobaan';
process.env.BLOB_READ_WRITE_TOKEN ??= 'pura-pura';
const AKAR = fileURLToPath(new URL('..', import.meta.url));
const JENIS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml', '.webp': 'image/webp', '.jpg': 'image/jpeg', '.png': 'image/png', '.woff2': 'font/woff2', '.mp3': 'audio/mpeg', '.mp4': 'video/mp4' };
const aturan = JSON.parse(await readFile(join(AKAR, 'vercel.json'))).headers.map((h) => [new RegExp(`^${h.source}$`), h.headers]);
const ada = (f) => stat(f).then((s) => s.isFile(), () => false);

createServer(async (req, res) => {
  const u = new URL(req.url, `http://${req.headers.host}`);
  for (const [pola, kepala] of aturan) if (pola.test(u.pathname)) for (const { key, value } of kepala) res.setHeader(key, value);
  const jalan = normalize(u.pathname).replace(/\/$/, '');
  if (jalan.startsWith('/api/') && !jalan.includes('/_')) {
    const f = [`${jalan}.js`, `${jalan}/index.js`].map((x) => join(AKAR, x));
    const naskah = (await ada(f[0])) ? f[0] : (await ada(f[1])) ? f[1] : null;
    const kerja = naskah && (await import(naskah))[req.method];
    if (!kerja) { res.writeHead(naskah ? 405 : 404).end(); return; }
    const bagian = [];
    for await (const b of req) bagian.push(b);
    const r = await kerja(new Request(u, { method: req.method, headers: req.headers, body: bagian.length ? Buffer.concat(bagian) : undefined }));
    r.headers.forEach((v, k) => res.setHeader(k, v));
    res.writeHead(r.status).end(Buffer.from(await r.arrayBuffer()));
    return;
  }
  const f = join(AKAR, (await ada(join(AKAR, jalan))) ? jalan : `${jalan}/index.html`);
  if (!f.startsWith(AKAR) || !(await ada(f))) { res.writeHead(404).end(); return; }
  res.setHeader('Content-Type', JENIS[extname(f)] ?? 'application/octet-stream');
  res.end(await readFile(f));
}).listen(Number(process.env.PORT ?? 8127), () => console.log('siap'));
