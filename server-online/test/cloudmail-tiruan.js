// Cloud Mail tiruan untuk uji: bentuk jawaban, kode galat di badan, dan sifat
// jalurnya ditiru dari kode resminya. Tidak ada surat sungguhan.
const galat = (code, message) => ({ code, message, data: null });
export function cloudMailTiruan({ versiLama = false } = {}) {
  const akun = [
    { accountId: 5, email: "noreply@haqstudio.my.id", name: "noreply" },
    { accountId: 1, email: "admin@haqstudio.my.id", name: "admin" },
    { accountId: 2, email: "halo@haqstudio.my.id", name: "Haq Studio" },
  ];
  const d = { akun, surat: [], catat: [], token: "t1", masuk: 0, tolakKirim: null, putus: false, r2Domain: "" };
  d.tambah = (s) => { d.surat.push({ emailId: d.surat.length + 1, accountId: 1, type: 0, unread: 0, status: 0, isDel: 0, name: "", sendEmail: "", toEmail: "admin@haqstudio.my.id",
    subject: "", text: "", content: "", cc: "[]", recipient: "[]", createTime: "2027-01-01 03:04:05", attList: [], ...s }); return d.surat.at(-1); };
  const cocok = (r, jenis, kata) => {
    const isi = { subject: r.subject, content: r.text + r.content, sender: r.name, senderAddress: r.sendEmail, recipientAddress: r.toEmail }[jenis];
    return String(isi).toLowerCase().includes(kata.toLowerCase());
  };
  const jalur = {
    "GET /account/list": () => akun,
    "GET /setting/websiteConfig": () => ({ r2Domain: d.r2Domain }),
    "GET /email/list": (q) => {
      const n = (k) => Number(q.get(k) || 0), sampah = q.get("folder") === "trash" && !versiLama;
      const list = d.surat.filter((r) => r.isDel === (sampah ? 2 : 0) && (sampah || r.type === n("type")) && (sampah || n("allReceive") || r.accountId === n("accountId"))
        && (!n("emailId") || r.emailId < n("emailId")) && (!q.get("text") || cocok(r, q.get("searchType"), q.get("text"))))
        .sort((a, b) => b.emailId - a.emailId).slice(0, n("size"));
      return { list: list.map(({ content, text, attList, ...r }) => (versiLama ? { ...r, content, text, attList } : { ...r, summary: text.slice(0, 200) })) };
    },
    ...(versiLama ? {} : { "GET /email/message": (q) => d.surat.find((r) => r.emailId === Number(q.get("emailId"))) || galat(404, "mail not found") }),
    "PUT /email/read": (q, b) => { for (const r of d.surat) if (b.emailIds.includes(r.emailId)) r.unread = b.unread === 0 ? 0 : 1; },
    "DELETE /email/delete": (q) => { for (const r of d.surat) if (r.emailId === Number(q.get("emailIds"))) r.isDel = 2; },
    "DELETE /email/trashDelete": (q) => { for (const r of d.surat) if (r.emailId === Number(q.get("emailIds"))) r.isDel = 1; },
    "PUT /email/restore": (q, b) => { for (const r of d.surat) if (b.emailIds.includes(r.emailId)) r.isDel = 0; },
    "POST /email/send": (q, b) => d.tolakKirim ? galat(403, d.tolakKirim)
      : d.tambah({ type: 1, unread: 1, status: 1, accountId: b.accountId, sendEmail: akun.find((a) => a.accountId === b.accountId).email, toEmail: b.receiveEmail.join(","), subject: b.subject, text: b.text, content: b.content }),
  };
  d.jawab = (method, alamat, badan, token) => {
    const u = new URL(alamat), nama = `${method} ${u.pathname.replace(/^\/api/, "")}`;
    d.catat.push({ nama, q: Object.fromEntries(u.searchParams), badan });
    if (nama === "POST /login") { d.masuk++; d.token = "t" + (d.masuk + 1); return { code: 200, data: { token: d.token } }; }
    if (!jalur[nama]) return null;
    if (token !== d.token && nama !== "GET /setting/websiteConfig") return galat(401, "auth expired");
    const h = jalur[nama](u.searchParams, badan);
    return h?.code && h.data === null ? h : { code: 200, message: "success", data: h ?? null };
  };
  d.fetch = async (alamat, o) => {
    if (d.putus && o.method === "POST" && String(alamat).includes("/email/send")) throw new DOMException("timeout", "TimeoutError");
    const j = d.jawab(o.method, alamat, o.body && JSON.parse(o.body), o.headers.authorization);
    return j ? Response.json(j) : new Response("404 Not Found", { status: 404 });
  };
  return d;
}
