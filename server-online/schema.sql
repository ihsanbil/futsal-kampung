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
  created_at      BIGINT NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions (
  token_hash  TEXT PRIMARY KEY,
  account_id  TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  expires_at  BIGINT NOT NULL,
  created_at  BIGINT NOT NULL
);
CREATE INDEX IF NOT EXISTS sessions_account_idx ON sessions(account_id);
CREATE TABLE IF NOT EXISTS saves (
  account_id  TEXT PRIMARY KEY REFERENCES accounts(id) ON DELETE CASCADE,
  version     INTEGER NOT NULL,
  save        JSONB NOT NULL,
  updated_at  BIGINT NOT NULL
);
