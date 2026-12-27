-- Skema Postgres FUTSAL 27 online. Semua kueri di store-pg.js berparameter.
CREATE TABLE IF NOT EXISTS accounts (
  id              TEXT PRIMARY KEY,
  username        TEXT NOT NULL UNIQUE,
  email           TEXT NOT NULL UNIQUE,
  email_verified  BOOLEAN NOT NULL DEFAULT FALSE,
  pin_hash        TEXT NOT NULL,
  verify_code_hash TEXT,
  verify_expires_at BIGINT,
  reset_code_hash TEXT,
  reset_expires_at BIGINT,
  muted_until     BIGINT,
  disabled        BOOLEAN NOT NULL DEFAULT FALSE,
  created_at      BIGINT NOT NULL
);
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS muted_until BIGINT;
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS disabled BOOLEAN NOT NULL DEFAULT FALSE;
-- Aturan chat docs/ATURAN-CHAT.md: persetujuan tercatat per akun beserta
-- versi, bisu bertahap, dan pembatasan chat serta ranked pelanggaran berat.
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS chat_rules_version INTEGER NOT NULL DEFAULT 0;
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS chat_rules_accepted_at BIGINT;
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS chat_mute_count INTEGER NOT NULL DEFAULT 0;
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS chat_severe_count INTEGER NOT NULL DEFAULT 0;
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS chat_last_mute_at BIGINT;
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS chat_restricted_until BIGINT;
CREATE TABLE IF NOT EXISTS blocks (
  blocker_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  blocked_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  created_at BIGINT NOT NULL,
  PRIMARY KEY (blocker_id, blocked_id)
);
CREATE TABLE IF NOT EXISTS reports (
  id                TEXT PRIMARY KEY,
  pelapor_id        TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  terlapor_id       TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  username_terlapor TEXT NOT NULL,
  username_pelapor  TEXT NOT NULL,
  message_id        TEXT NOT NULL,
  teks              TEXT NOT NULL,
  ruang             TEXT NOT NULL,
  waktu_pesan       BIGINT NOT NULL,
  waktu_lapor       BIGINT NOT NULL
);
CREATE INDEX IF NOT EXISTS reports_waktu_idx ON reports(waktu_lapor);
CREATE TABLE IF NOT EXISTS sessions (
  token_hash  TEXT PRIMARY KEY,
  account_id  TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  platform    TEXT NOT NULL DEFAULT 'mobile',
  expires_at  BIGINT NOT NULL,
  created_at  BIGINT NOT NULL
);
ALTER TABLE sessions ADD COLUMN IF NOT EXISTS platform TEXT NOT NULL DEFAULT 'mobile';
CREATE INDEX IF NOT EXISTS sessions_account_idx ON sessions(account_id);
CREATE TABLE IF NOT EXISTS saves (
  account_id  TEXT PRIMARY KEY REFERENCES accounts(id) ON DELETE CASCADE,
  version     INTEGER NOT NULL,
  save        JSONB NOT NULL,
  updated_at  BIGINT NOT NULL
);
CREATE TABLE IF NOT EXISTS friendships (
  a_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  b_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  requested_by TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  status TEXT NOT NULL CHECK (status IN ('pending','accepted')),
  created_at BIGINT NOT NULL,
  updated_at BIGINT NOT NULL,
  PRIMARY KEY (a_id, b_id),
  CHECK (a_id < b_id)
);
CREATE INDEX IF NOT EXISTS friendships_b_idx ON friendships(b_id);
CREATE TABLE IF NOT EXISTS ranked_points (
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  platform TEXT NOT NULL CHECK (platform IN ('pc','mobile')),
  points INTEGER NOT NULL DEFAULT 1000,
  wins INTEGER NOT NULL DEFAULT 0,
  losses INTEGER NOT NULL DEFAULT 0,
  draws INTEGER NOT NULL DEFAULT 0,
  updated_at BIGINT NOT NULL,
  PRIMARY KEY (account_id, platform)
);
-- Menu online lanjutan dan panel admin satu pintu. Satu tabel fitur
-- generik: riwayat laga, kotak hadiah, misi, turnamen, musim, dan
-- cadangan username lama. Isi JSONB divalidasi server sebelum ditulis.
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS username_changed_at BIGINT;
CREATE TABLE IF NOT EXISTS feature_rows (
  kind TEXT NOT NULL,
  id TEXT NOT NULL,
  account_id TEXT REFERENCES accounts(id) ON DELETE CASCADE,
  data JSONB NOT NULL,
  updated_at BIGINT NOT NULL,
  PRIMARY KEY (kind, id)
);
CREATE INDEX IF NOT EXISTS feature_rows_account_idx ON feature_rows(kind, account_id, updated_at DESC);

-- Username dan email unik tanpa peduli huruf besar kecil. UNIQUE biasa
-- di tabel peka huruf, jadi daftar paralel "Budi" dan "budi" bisa sama
-- sama masuk dan pencarian lower(username) jadi ambigu. Indeks unik
-- ini juga melayani pencarian login. Bila migrasi ini gagal di
-- produksi, berarti sudah ada duplikat beda huruf yang harus
-- dibersihkan manual dulu.
CREATE UNIQUE INDEX IF NOT EXISTS accounts_username_lower_uidx ON accounts(lower(username));
CREATE UNIQUE INDEX IF NOT EXISTS accounts_email_lower_uidx ON accounts(lower(email));
CREATE INDEX IF NOT EXISTS ranked_points_platform_idx ON ranked_points(platform, points DESC);
