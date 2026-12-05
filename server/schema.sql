CREATE TABLE IF NOT EXISTS licenses (
  id TEXT PRIMARY KEY,
  key_hash TEXT NOT NULL UNIQUE,
  masked_key TEXT NOT NULL,
  note TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  expires_at INTEGER,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','revoked')),
  device_hash TEXT,
  activated_at INTEGER
);
CREATE INDEX IF NOT EXISTS idx_licenses_created ON licenses(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_licenses_status ON licenses(status);
