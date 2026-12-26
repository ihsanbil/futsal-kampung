// Tes pengirim Cloud Mail dengan penangkap uji lokal: fetch palsu yang
// meniru API Cloud Mail resmi. Tidak ada surat sungguhan terkirim dan
// tidak ada kredensial sungguhan dipakai.
import { test } from "node:test";
import assert from "node:assert/strict";
import { CaptureMailer, CloudMailMailer, createMailer } from "../src/mailer.js";

function fetchPalsu({ alamatAda = true, tokenPertamaDitolak = false } = {}) {
  const panggilan = [];
  let loginKe = 0;
  const fn = async (url, opts = {}) => {
    const path = new URL(url).pathname;
    const body = opts.body ? JSON.parse(opts.body) : null;
    panggilan.push({ path, method: opts.method || "GET", body,
      auth: opts.headers && opts.headers.authorization });
    const jawab = (data, status = 200) => ({
      ok: status < 300, status,
      async json() { return { code: status, message: "success", data }; },
    });
    if (path === "/api/login") {
      loginKe++;
      assert.equal(body.email, "admin@haqstudio.my.id");
      return jawab({ token: "token-uji-" + loginKe });
    }
    if (path === "/api/account/list")
      return jawab(alamatAda
        ? [{ accountId: 7, email: "noreply@haqstudio.my.id" }]
        : [{ accountId: 1, email: "admin@haqstudio.my.id" }]);
    if (path === "/api/account/add") {
      assert.equal(body.email, "noreply@haqstudio.my.id");
      return jawab({ accountId: 9, email: body.email });
    }
    if (path === "/api/email/send") {
      if (tokenPertamaDitolak && opts.headers.authorization === "token-uji-1")
        return jawab(null, 401);
      return jawab([{ emailId: 1, sendEmail: "noreply@haqstudio.my.id" }]);
    }
    return jawab(null, 404);
  };
  return { fn, panggilan };
}

test("Cloud Mail: login, cari alamat noreply, kirim kode ke email pemain", async () => {
  const { fn, panggilan } = fetchPalsu();
  const mailer = new CloudMailMailer({
    baseUrl: "https://mail.haqstudio.my.id",
    email: "admin@haqstudio.my.id", password: "rahasia-uji",
    from: "noreply@haqstudio.my.id", fetchFn: fn,
  });
  const ok = await mailer.send({
    to: "pemain@contoh.id", subject: "Kode verifikasi FUTSAL 27",
    text: "Kode kamu 123456",
  });
  assert.equal(ok, true);
  const kirim = panggilan.find((p) => p.path === "/api/email/send");
  assert.equal(kirim.body.accountId, 7);
  assert.deepEqual(kirim.body.receiveEmail, ["pemain@contoh.id"]);
  assert.match(kirim.body.text, /123456/);
  assert.equal(kirim.auth, "token-uji-1", "token tanpa awalan Bearer");
});

test("Cloud Mail: alamat noreply belum ada dibuat sekali milik IHSAN", async () => {
  const { fn, panggilan } = fetchPalsu({ alamatAda: false });
  const mailer = new CloudMailMailer({
    baseUrl: "https://mail.haqstudio.my.id",
    email: "admin@haqstudio.my.id", password: "rahasia-uji",
    from: "noreply@haqstudio.my.id", fetchFn: fn,
  });
  await mailer.send({ to: "pemain@contoh.id", subject: "Kode", text: "123456" });
  assert.ok(panggilan.some((p) => p.path === "/api/account/add"));
  const kirim = panggilan.find((p) => p.path === "/api/email/send");
  assert.equal(kirim.body.accountId, 9);
});

test("Cloud Mail: token ditolak masuk lagi sekali lalu kirim", async () => {
  const { fn, panggilan } = fetchPalsu({ tokenPertamaDitolak: true });
  const mailer = new CloudMailMailer({
    baseUrl: "https://mail.haqstudio.my.id",
    email: "admin@haqstudio.my.id", password: "rahasia-uji",
    from: "noreply@haqstudio.my.id", fetchFn: fn,
  });
  assert.equal(await mailer.send(
    { to: "pemain@contoh.id", subject: "Kode", text: "123456" }), true);
  assert.equal(panggilan.filter((p) => p.path === "/api/login").length, 2);
});

test("penangkap uji ditandai jelas dan capture dilarang produksi", async () => {
  const cap = new CaptureMailer();
  await cap.send({ to: "a@contoh.id", subject: "Kode", text: "123456" });
  assert.match(cap.sent[0].subject, /^\[UJI LOKAL\]/);
  const lamaMode = process.env.MAIL_MODE, lamaEnv = process.env.NODE_ENV;
  process.env.MAIL_MODE = "capture"; process.env.NODE_ENV = "production";
  assert.throws(() => createMailer(), /dilarang di produksi/);
  process.env.MAIL_MODE = lamaMode; process.env.NODE_ENV = lamaEnv;
});

test("tanpa kredensial Cloud Mail pengirim tidak terkonfigurasi", async () => {
  const simpan = { ...process.env };
  delete process.env.MAIL_MODE;
  delete process.env.CLOUD_MAIL_EMAIL;
  delete process.env.CLOUD_MAIL_PASSWORD;
  const mailer = createMailer();
  assert.equal(mailer.configured, false);
  assert.equal(await mailer.send(
    { to: "a@contoh.id", subject: "Kode", text: "123456" }), false);
  Object.assign(process.env, simpan);
});
