-- V2: production sync engine
-- Adds a per-user monotonic sequence cursor, refresh-token rotation columns,
-- and an account enable flag. Existing rows keep working: seq defaults to 0
-- and is renumbered below.

ALTER TABLE sync_resources ADD COLUMN seq BIGINT NOT NULL DEFAULT 0;

CREATE UNIQUE INDEX uq_sync_owner_seq ON sync_resources(owner_id, seq);
CREATE INDEX idx_sync_owner_seq ON sync_resources(owner_id, seq);

ALTER TABLE user_accounts ADD COLUMN refresh_token_hash VARCHAR(64);
ALTER TABLE user_accounts ADD COLUMN refresh_token_expires_at TIMESTAMP WITH TIME ZONE;
ALTER TABLE user_accounts ADD COLUMN updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE user_accounts ADD COLUMN enabled BOOLEAN NOT NULL DEFAULT TRUE;

-- Per-user sequence counter used to allocate the next change sequence atomically.
CREATE TABLE sync_sequences (
  owner_id UUID PRIMARY KEY REFERENCES user_accounts(id) ON DELETE CASCADE,
  last_seq BIGINT NOT NULL
);

-- Backfill: renumber existing rows per owner in updated order so pre-V2 data is
-- visible to cursor-based clients on their next pull.
UPDATE sync_resources SET seq = renumbered.seq
FROM (
  SELECT id, ROW_NUMBER() OVER (PARTITION BY owner_id ORDER BY updated_at, id) AS seq
  FROM sync_resources
) AS renumbered
WHERE sync_resources.id = renumbered.id;

INSERT INTO sync_sequences(owner_id, last_seq)
SELECT owner_id, MAX(seq) FROM sync_resources GROUP BY owner_id;
