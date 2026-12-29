/** Golongan galat gudang, tanpa isi pesannya: pesan mentah bisa memuat potongan data. Lengkapnya hanya di log Cloudflare. */
export function golongan(e) {
  const p = String(e?.message ?? '');
  const jatah = /exceeded allowed (duration|volume of requests|rows read|rows written|storage)/i.exec(p)?.[1];
  if (jatah || /free tier|daily limit|quota/i.test(p)) return `jatah ${jatah ?? ''}`.trim().toLowerCase();
  const sqlite = /SQLITE_[A-Z_]+/.exec(p)?.[0];
  if (sqlite) return `${/no such (table|column|index)|syntax error|disk|full|locked|constraint/i.exec(p)?.[0] ?? ''} ${sqlite}`.trim();
  return /internal error; reference = \w+|overloaded|code was updated|reset because|connection lost|timed? ?out|not found|exceeded its (cpu|memory) limit|too many|storage operation/i.exec(p)?.[0] ?? (e?.name || 'lain');
}
