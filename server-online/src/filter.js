// Saringan chat FUTSAL 27: keamanan anak syarat utama. Pesan yang kena
// saringan tidak diteruskan ke pemain lain dan tidak disimpan. Pengirim
// hanya diberi tahu pesannya ditahan, tanpa menyebut kata atau pola persis
// yang kena supaya saringan tidak gampang diakali dari umpan baliknya.
//
// Yang ditahan mengikuti docs/ATURAN-CHAT.md: kata kasar dan variasinya
// (huruf berulang, pemisah antar huruf, leet sederhana), hinaan,
// perundungan, SARA, konten dewasa, ancaman, tautan, nomor HP, email,
// data pribadi, ajakan pindah aplikasi, jual beli akun atau koin,
// curang dan exploit, serta menyamar jadi admin atau HAQ Studio.
// Kategori berat ditandai berat supaya server memberi akibat lebih
// tegas. Saringan kata tidak pernah sempurna, karena itu ada lapor,
// blokir, bisu bertahap, dan alat admin di server.js.

// Kata kasar utuh. Yang pendek hanya dicocokkan sebagai kata utuh atau
// awalan kata, supaya kata biasa seperti "masuk" tidak kena "asu".
const KATA_KASAR = [
  "anjing", "bangsat", "bajingan", "brengsek", "keparat", "sialan",
  "kampret", "kontol", "memek", "ngentot", "jancok", "jancuk", "sundal",
  "pelacur", "lonte", "perek", "bokep", "porno", "goblok", "tolol",
  "idiot", "bego", "dungu", "bodoh", "monyet", "babi", "taik", "asu",
  "tai", "cok", "fuck", "shit", "bitch", "bastard", "dick", "pussy",
  "cupu", "payah",
];
// Konten dewasa: kategori berat.
const KATA_DEWASA = [
  "bokep", "porno", "seks", "mesum", "bugil", "telanjang", "coli",
  "masturbasi", "ngentot", "kontol", "memek",
];
const KATA_SARA = ["kafir"];
const FRASA_BERAT = [
  // Ancaman dan ajakan berkelahi.
  ["ancaman", /\b(ku|aku|saya|gue|gw)\s*(bunuh|hajar|pukul|gebuk)\b/],
  ["ancaman", /\b(bunuh|hajar|pukul|gebuk)\s+(kamu|kau|lu|lo|dia)\b/],
  ["ancaman", /\b(awas|tunggu)\s+(kamu|kau|lu|lo)\b.*\b(pulang|sekolah|rumah|tunggu)\b/],
  ["ancaman", /\bdatangi\s+(rumah|sekolah)(mu|nya|kamu)?\b/],
  // SARA: merendahkan kelompok, bukan menyebut nama kelompoknya.
  ["sara", /\bdasar\s+(cina|jawa|sunda|batak|madura|papua|arab|india|islam|kristen|hindu|buddha|yahudi)\b/],
  ["sara", /\b(cina|jawa|sunda|batak|madura|papua)\s+(itu\s+)?(pelit|malas|bodoh|jahat|kotor)\b/],
  // Dewasa bentuk frasa.
  ["dewasa", /\bopen\s*bo\b/],
  // Menyamar jadi admin atau HAQ Studio, dan memancing rahasia akun.
  ["menyamar", /\b(saya|aku|gue|gw)\s+(ini\s+)?(admin|moderator|pengelola|dari\s+haq\s*studio)\b/],
  ["menyamar", /\b(admin|moderator)\s+resmi\b/],
  ["menyamar", /\b(minta|kirim|kasih|beri|sebutkan)\s+(pin|kata\s+sandi|password|kode\s+verifikasi)\b/],
  // Grooming dan ajakan rahasia dari orang tua.
  ["grooming", /\b(kirim|minta|tunjuk|foto|selfie)\b.*\b(foto|gambar|wajah|badan)\b/],
  ["grooming", /\b(jangan|tidak usah|gak usah)\s+(bilang|kasih tahu|cerita)\s+(ke\s+)?(orang tua|ortu|ibu|ayah|mama|papa)\b/],
  ["grooming", /\b(ketemuan|ketemu|jumpa|main ke rumah|datang ke rumah)\b/],
  ["grooming", /\b(umur|usia|kelas)\s+(kamu|kau|lu|lo)\s+(berapa|apa)\b/],
  ["grooming", /\b(kamu|kau|lu|lo)\s+(umur|usia|kelas)\s+(berapa|apa)\b/],
];
const FRASA_DILARANG = [
  // Jual beli akun atau koin.
  ["jual_beli", /\b(jual|beli|dagang)\s+(akun|koin|coin|item)\b/],
  ["jual_beli", /\b(harga|bayar|transfer)\b.*\b(akun|koin|coin)\b/],
  // Curang dan exploit.
  ["curang", /\b(cheat|aimbot|mod\s*apk|hack\s+game|script\s+cheat)\b/],
  ["curang", /\b(cara|pakai|gunakan)\s+(cheat|exploit|bug\s+exploit)\b/],
  // Data pribadi: alamat, sekolah, identitas.
  ["data_pribadi", /\b(alamat\s+rumah\w*|tinggal\s+di\s+(jalan|jl)\b|nama\s+sekolah\w*|sekolahku\s+di|nomor\s+ktp|tanggal\s+lahirku)\b/],
  // Perundungan bentuk frasa.
  ["perundungan", /\btidak\s+ada\s+yang\s+(suka|mau\s+main\s+dengan)\s+(kamu|kau|lu|lo)\b/],
  ["perundungan", /\b(kamu|kau|lu|lo)\s+(tidak\s+)?(pantas|layak)\s+main\b/],
];
const APLIKASI_LAIN = [
  "whatsapp", "telegram", "discord", "instagram", "tiktok", "signal",
  "wa", "ig", "tele",
];

const LEET = { "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i" };
// Homoglyph Kiril/Yunani yang mirip huruf Latin, supaya "аnjing" tidak lolos.
const HOMOGLYPH = { "а":"a","е":"e","о":"o","р":"p","с":"c","у":"y","х":"x","і":"i","ј":"j","ѕ":"s","һ":"h","к":"k","м":"m","н":"h","т":"t","в":"b","α":"a","ε":"e","ι":"i","κ":"k","ν":"v","ο":"o","ρ":"p","τ":"t","υ":"u","χ":"x" };

// Lipat bentuk Unicode yang tampil sama: fullwidth, aksen gabungan,
// dan beberapa huruf mirip Latin. Tanpa ini "ａｎｊｉｎｇ" dan
// "ànjing" lolos saringan padahal terbaca sama oleh anak.
export function lipatUnicode(teks) {
  return String(teks).normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    // Karakter format tak terlihat (zero-width, penanda arah, soft
    // hyphen) dibuang: "a<zwsp>su" terbaca "asu" oleh anak.
    .replace(/[\u00ad\u200b-\u200f\u202a-\u202e\u2060-\u2064\ufeff]/g, "")
    .replace(/ı/g, "i").replace(/đ/g, "d").replace(/ł/g, "l")
    .replace(/ø/g, "o").replace(/æ/g, "ae").replace(/ß/g, "ss");
}
// Bentuk padat untuk cek menyamar di username: leet dan homoglyph
// dilipat tanpa melipat huruf berulang.
export function bentukPadat(teks) {
  let out = "";
  for (const c of lipatUnicode(teks).toLowerCase())
    out += LEET[c] || HOMOGLYPH[c] || c;
  return out.replace(/[^a-z0-9]/g, "");
}

// Huruf kecil, leet sederhana diganti huruf, huruf berulang dilipat satu:
// "anjiiing" dan "4nj1ng" dua duanya menjadi "anjing".
export function normalisasi(teks) {
  let out = "";
  for (const c of lipatUnicode(teks).toLowerCase()) {
    const h = LEET[c] || HOMOGLYPH[c] || c;
    if (out[out.length - 1] !== h) out += h;
  }
  return out;
}

function token(teks) {
  return normalisasi(teks).split(/[^a-z0-9]+/).filter(Boolean);
}

// Kunci pesan untuk menahan pengulangan persis yang sama.
export function kunciUlang(teks) {
  return token(teks).join(" ");
}

function kenaDaftarKata(teks, daftar) {
  const kata = token(teks);
  for (const k of kata) {
    for (const kasar of daftar) {
      if (k === kasar) return true;
      // "anjinglah", "babiku": kata kasar sebagai awalan kata yang lebih panjang.
      if (kasar.length >= 4 && k.length > kasar.length && k.startsWith(kasar)) return true;
    }
  }
  // Pemisah antar huruf: "a.n.j.i.n.g", "an jing", "a n j i n g".
  // Hanya kata kasar panjang yang dicari di gabungan tanpa pemisah, supaya
  // kata biasa tidak kena potongan kata kasar pendek di tengahnya.
  const gabung = kata.join("");
  for (const kasar of daftar) {
    if (kasar.length >= 5 && gabung.includes(kasar)) return true;
  }
  // Kata kasar pendek berpemisah: "a s u", "ba bi", "t a i". Rangkaian
  // token sangat pendek yang berurutan digabung dan dicocokkan persis,
  // supaya gabungan lintas kata biasa ("coba bisa") tidak ikut kena.
  let rangkaian = [];
  const periksaRangkaian = () => {
    if (rangkaian.length < 2) return false;
    const gabungRangkaian = rangkaian.join("");
    for (const kasar of daftar) {
      if (gabungRangkaian === kasar) return true;
      if (rangkaian.every((k) => k.length === 1) && kasar.length >= 4 &&
          gabungRangkaian.startsWith(kasar)) return true;
    }
    return false;
  };
  for (const k of kata) {
    if (k.length <= 2) { rangkaian.push(k); continue; }
    if (periksaRangkaian()) return true;
    rangkaian = [];
  }
  return periksaRangkaian();
}

function kenaFrasa(teks, daftar) {
  const gabung = token(teks).join(" ");
  for (const [alasan, pola] of daftar)
    if (pola.test(gabung)) return alasan;
  return null;
}

function kenaTautan(teks) {
  const t = lipatUnicode(teks).toLowerCase().replace(/[。．]/g, ".");
  if (/h[tx]{2}ps?:\/\//.test(t) || /\bwww\./.test(t)) return true;
  if (/\b[a-z0-9-]+\s*\.\s*(com|id|net|org|io|gg|xyz|site|online|me|co|info|link|click|ly)\b/.test(t)) return true;
  if (/\b[a-z0-9-]+\.(com|id|net|org|io|gg|xyz|site|online|me|co|info|link|click)\b/.test(t)) return true;
  if (/\b[a-z0-9-]+\s+(dot|titik)\s+(com|id|net|org|io)\b/.test(t)) return true;
  return false;
}

function kenaKontak(teks) {
  const t = lipatUnicode(teks);
  if (/[^\s@]+@[^\s@]+\.[^\s@]{2,}/.test(t)) return true; // alamat email
  // Nomor HP Indonesia: 08..., +628..., 628..., dengan pemisah spasi,
  // titik, atau strip. Kode ruang enam digit tetap boleh disebut.
  const calon = t.match(/\+?\d[\d\s.\-]{7,}\d/g) || [];
  for (const c of calon) {
    const digit = c.replace(/\D/g, "");
    if (/^(62|0)8\d{8,12}$/.test(digit)) return true;
    if (digit.length >= 11 && digit.startsWith("8")) return true;
  }
  return false;
}

function kenaPindahAplikasi(teks) {
  const kata = token(teks);
  for (const k of kata) if (APLIKASI_LAIN.includes(k)) return true;
  const padat = kata.join("");
  for (const app of ["whatsap", "telegram", "discord", "instagram", "tiktok"])
    if (padat.includes(app)) return true;
  const gabung = kata.join(" ");
  if (/\b(pindah|lanjut|chat|hubung|add|dm)\b.*\b(wa|ig|tele|discord|whatsapp|telegram|instagram)\b/.test(gabung)) return true;
  return false;
}

// Hasil hanya untuk server. Klien menerima pesan generik "ditahan".
export function saringChat(teks) {
  if (typeof teks !== "string") return { ok: false, alasan: "bentuk" };
  const bersih = teks.trim();
  if (bersih.length === 0) return { ok: false, alasan: "kosong" };
  if (kenaTautan(bersih)) return { ok: false, alasan: "tautan" };
  if (kenaKontak(bersih)) return { ok: false, alasan: "kontak" };
  if (kenaPindahAplikasi(bersih)) return { ok: false, alasan: "pindah_aplikasi" };
  const berat = kenaFrasa(bersih, FRASA_BERAT);
  if (berat) return { ok: false, alasan: berat, berat: true };
  if (kenaDaftarKata(bersih, KATA_DEWASA))
    return { ok: false, alasan: "dewasa", berat: true };
  if (kenaDaftarKata(bersih, KATA_SARA))
    return { ok: false, alasan: "sara", berat: true };
  const frasa = kenaFrasa(bersih, FRASA_DILARANG);
  if (frasa) return { ok: false, alasan: frasa };
  if (kenaDaftarKata(bersih, KATA_KASAR)) return { ok: false, alasan: "kata_kasar" };
  return { ok: true };
}
