// WebSocket RFC 6455 sisi server, pustaka bawaan saja.
// Hanya yang dibutuhkan ruang kode: teks JSON kendali kecil dan biner laga
// kecil, tanpa fragmentasi masuk (ditolak), ping dibalas pong, close rapi.
import { createHash } from "node:crypto";
import { EventEmitter } from "node:events";

const GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";

export function acceptUpgrade(req, socket, maxPayload = 4096, batasFrame = {}) {
  const key = req.headers["sec-websocket-key"];
  if (!key) return null;
  const accept = createHash("sha1").update(key + GUID).digest("base64");
  socket.write(
    "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n" +
      `Sec-WebSocket-Accept: ${accept}\r\n\r\n`
  );
  socket.setNoDelay(true);
  return new WsConn(socket, maxPayload, batasFrame);
}

export class WsConn extends EventEmitter {
  constructor(socket, maxPayload = 4096,
    { frameRatePerSec = 240, frameBurst = 480 } = {}) {
    super();
    this.socket = socket;
    this.maxPayload = maxPayload;
    this.buf = Buffer.alloc(0);
    this.closed = false;
    // Batas laju semua frame, termasuk ping dan pong kendali yang
    // tidak melewati batas pesan teks/biner di server: flood ping
    // tidak boleh memaksa server membalas pong tanpa batas.
    this.frameRatePerSec = frameRatePerSec;
    this.frameBurst = frameBurst;
    this.frameTokens = frameBurst;
    this.frameRefillAt = Date.now();
    socket.on("data", (d) => this.onData(d));
    socket.on("close", () => this.emitClose());
    socket.on("error", () => this.emitClose());
  }
  emitClose() {
    if (this.closed) return;
    this.closed = true;
    this.emit("close");
  }
  onData(d) {
    this.buf = Buffer.concat([this.buf, d]);
    for (;;) {
      const frame = this.parseFrame();
      if (!frame) return;
      if (frame.error) return this.close(frame.error, "format");
      const kini = Date.now();
      this.frameTokens = Math.min(this.frameBurst, this.frameTokens +
        ((kini - this.frameRefillAt) / 1000) * this.frameRatePerSec);
      this.frameRefillAt = kini;
      if (this.frameTokens < 1) return this.close(1008, "terlalu cepat");
      this.frameTokens -= 1;
      const { fin, opcode, payload } = frame;
      if (!fin) return this.close(1003, "fragmentasi tidak didukung");
      if (opcode === 0x8) {
        if (payload.length === 1) return this.close(1002, "close tidak sah");
        this.sendFrame(0x8, payload.subarray(0, 2));
        this.socket.end();
        return this.emitClose();
      }
      if (opcode === 0x9) {
        this.sendFrame(0xa, payload);
        continue;
      }
      if (opcode === 0xa) continue;
      if (opcode === 0x1) {
        let teks;
        try { teks = new TextDecoder("utf-8", { fatal: true }).decode(payload); }
        catch { return this.close(1007, "teks bukan utf-8"); }
        this.emit("text", teks);
      }
      else if (opcode === 0x2) this.emit("binary", payload);
      else return this.close(1003, "opcode tidak dikenal");
      if (this.closed) return;
    }
  }
  parseFrame() {
    const b = this.buf;
    if (b.length < 2) return null;
    const fin = (b[0] & 0x80) !== 0;
    const opcode = b[0] & 0x0f;
    // Bit RSV hanya sah bila ekstensi dinegosiasikan; server ini
    // tidak menawarkan ekstensi apa pun.
    if (b[0] & 0x70) return { error: 1002 };
    const masked = (b[1] & 0x80) !== 0;
    let len = b[1] & 0x7f;
    let off = 2;
    if (len === 126) {
      if (b.length < off + 2) return null;
      len = b.readUInt16BE(off);
      off += 2;
    } else if (len === 127) {
      if (b.length < off + 8) return null;
      const big = b.readBigUInt64BE(off);
      if (big > BigInt(this.maxPayload)) return { error: 1009 };
      len = Number(big);
      off += 8;
    }
    // Tolak dari kepala frame saja: klien tidak bisa menahan buffer
    // server dengan mengumumkan frame besar lalu mengirim separuh.
    if (len > this.maxPayload) return { error: 1009 };
    // Frame kendali RFC 6455 maksimal 125 bait dan tidak terfragmentasi.
    if (opcode >= 0x8 && len > 125) return { error: 1002 };
    if (!masked) return { error: 1002 }; // klien wajib mask menurut RFC 6455
    if (b.length < off + 4 + len) return null;
    const mask = b.subarray(off, off + 4);
    off += 4;
    const payload = Buffer.from(b.subarray(off, off + len));
    for (let i = 0; i < payload.length; i++) payload[i] ^= mask[i % 4];
    this.buf = b.subarray(off + len);
    return { fin, opcode, payload };
  }
  sendFrame(opcode, payload) {
    if (this.closed || this.socket.destroyed) return;
    // Pembaca lambat tidak boleh menumpuk buffer tanpa batas di
    // server: putus koneksi yang antreannya sudah terlalu panjang.
    if (this.socket.writableLength > 256 * 1024) {
      this.socket.destroy();
      return this.emitClose();
    }
    const len = payload.length;
    let head;
    if (len < 126) {
      head = Buffer.from([0x80 | opcode, len]);
    } else if (len < 65536) {
      head = Buffer.alloc(4);
      head[0] = 0x80 | opcode;
      head[1] = 126;
      head.writeUInt16BE(len, 2);
    } else {
      head = Buffer.alloc(10);
      head[0] = 0x80 | opcode;
      head[1] = 127;
      head.writeBigUInt64BE(BigInt(len), 2);
    }
    this.socket.write(Buffer.concat([head, payload]));
  }
  sendText(s) {
    this.sendFrame(0x1, Buffer.from(s, "utf8"));
  }
  sendBinary(buf) {
    this.sendFrame(0x2, buf);
  }
  close(code = 1000, reason = "") {
    if (this.closed) return;
    const r = Buffer.from(reason.slice(0, 60), "utf8");
    const p = Buffer.alloc(2 + r.length);
    p.writeUInt16BE(code, 0);
    r.copy(p, 2);
    this.sendFrame(0x8, p);
    this.socket.end();
    this.emitClose();
  }
}
