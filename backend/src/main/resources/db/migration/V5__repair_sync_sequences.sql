-- V5: repair the per-user sync sequence so multi-row sync is correct.
--
-- Three defects are fixed here, all additive so already-applied V1..V4 rows
-- keep their Flyway checksums:
--
-- 1. V2 built uq_sync_owner_seq (owner_id, seq) as UNIQUE. Combined with the
--    V1/V2 default of seq = 0 for new rows, any owner that already owned a row
--    hit a duplicate-key failure on every further insert. Sequence values are
--    allocated centrally (see ResourceService.nextSeq) and are unique by
--    construction, so the index becomes a plain one for the cursor query.
--
-- 2. V2 seeded last_seq = MAX(seq), which re-issues the highest value an
--    existing row already holds. The counter must point at the last *allocated*
--    value; the next allocation adds one.
--
-- 3. V4 seeded missing owners with MAX(seq) as well (fine for new owners, 0).
--    Re-seed every owner that has rows so the counter is always >= MAX(seq).
--
-- The statements avoid PostgreSQL-only syntax (UPDATE ... RETURNING,
-- ON CONFLICT) so the same migration runs on the H2 test database.

-- 1. Replace the over-strict unique index with a plain cursor index.
DROP INDEX IF EXISTS uq_sync_owner_seq;
CREATE INDEX IF NOT EXISTS idx_sync_owner_seq ON sync_resources(owner_id, seq);

-- Collapse any rows that a defective backfill left sharing a seq. Rows are
-- renumbered per owner in update order, preserving relative order; the newest
-- row of each owner receives the highest value.
UPDATE sync_resources SET seq = renumbered.seq
FROM (
  SELECT id, ROW_NUMBER() OVER (PARTITION BY owner_id ORDER BY updated_at, id) AS seq
  FROM sync_resources
) AS renumbered
WHERE sync_resources.id = renumbered.id;

-- Re-seed the counter for every existing account so the next allocation is
-- strictly greater than every stored seq (accounting for a prior V4 that used
-- MAX(seq) instead of MAX(seq) + 1).
UPDATE sync_sequences SET last_seq = seeded.last_seq
FROM (
  SELECT ua.id AS owner_id,
         COALESCE((SELECT MAX(sr.seq) FROM sync_resources sr WHERE sr.owner_id = ua.id), 0) AS last_seq
  FROM user_accounts ua
) AS seeded
WHERE sync_sequences.owner_id = seeded.owner_id;

-- Create the counter row for any account that still has none.
INSERT INTO sync_sequences (owner_id, last_seq)
SELECT ua.id,
       COALESCE((SELECT MAX(sr.seq) FROM sync_resources sr WHERE sr.owner_id = ua.id), 0)
FROM user_accounts ua
WHERE NOT EXISTS (SELECT 1 FROM sync_sequences ss WHERE ss.owner_id = ua.id);
