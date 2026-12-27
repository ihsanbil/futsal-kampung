// Alamat klien di belakang proxy: entri X-Forwarded-For yang ditulis
// klien sendiri tidak boleh jadi kunci batas per alamat.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

const PIN = "84729163";
async function buatApp(overrides) {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-proxy-"));
  const app = await createApp({
    port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer: new CaptureMailer(),
    resendCooldownMs: 0, hasilMinMs: 0, registerMaxPerIp: 1,
    ...overrides,
  });
  const base = "http://127.0.0.1:" + (await app.listen()).port;
  const daftar = async (username, xff) => {
    const res = await fetch(base + "/v1/auth/register", {
      method: "POST",
      headers: { "content-type": "application/json",
        ...(xff ? { "x-forwarded-for": xff } : {}) },
      body: JSON.stringify({
        username, email: username + "@uji.example", pin: PIN }),
    });
    return res.status;
  };
  return { app, daftar };
}

test("TRUST_PROXY: alamat asli dari proxy, bukan klaim pertama klien", async () => {
  const { app, daftar } = await buatApp({ trustProxy: true });
  try {
    // Proxy tepercaya menambahkan alamat asli di ujung kanan; entri
    // kiri adalah klaim klien yang bisa dipalsukan bebas.
    assert.equal(await daftar("proxy_a", "203.0.113.9, 198.51.100.7"), 201);
    assert.equal(await daftar("proxy_b", "203.0.113.10, 198.51.100.7"), 429,
      "ganti klaim kiri tidak boleh melewati batas per alamat");
    assert.equal(await daftar("proxy_c", "203.0.113.9, 198.51.100.8"), 201,
      "alamat asli berbeda tidak ikut terblokir klaim yang sama");
    // Header rusak tidak dipercaya: jatuh ke alamat sambungan langsung.
    assert.equal(await daftar("proxy_d", "bukan-alamat"), 201);
    assert.equal(await daftar("proxy_e", "sampah-lain"), 429);
  } finally {
    await app.close();
  }
});

test("tanpa TRUST_PROXY header X-Forwarded-For diabaikan", async () => {
  const { app, daftar } = await buatApp({ trustProxy: false });
  try {
    assert.equal(await daftar("proxy_f", "198.51.100.1"), 201);
    assert.equal(await daftar("proxy_g", "198.51.100.2"), 429);
  } finally {
    await app.close();
  }
});

test("TRUST_PROXY_HOPS dua: alamat klien dua lompatan dari kanan", async () => {
  const { app, daftar } = await buatApp({ trustProxy: true, trustProxyHops: 2 });
  try {
    assert.equal(await daftar("proxy_h", "203.0.113.9, 198.51.100.7, 10.0.0.1"), 201);
    assert.equal(await daftar("proxy_i", "203.0.113.10, 198.51.100.7, 10.0.0.2"), 429);
    assert.equal(await daftar("proxy_j", "203.0.113.9, 198.51.100.8, 10.0.0.1"), 201);
  } finally {
    await app.close();
  }
});
