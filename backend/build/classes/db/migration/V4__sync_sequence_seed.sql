-- V4: guarantee every account has a sync sequence counter row.
--
-- V2 only seeded sync_sequences from owners that already had sync_resources,
-- so an account created before this migration but with no rows had no counter.
-- Sequence allocation is UPDATE-first, and the fallback INSERT previously ran
-- inside the caller's transaction; on PostgreSQL a lost insert race aborts that
-- transaction and the whole write fails. Seeding here removes the race for all
-- existing accounts, and the service now creates the row in its own
-- transaction for any account that still reaches the fallback.
INSERT INTO sync_sequences(owner_id, last_seq)
SELECT ua.id,
       COALESCE((SELECT MAX(sr.seq) FROM sync_resources sr WHERE sr.owner_id = ua.id), 0)
FROM user_accounts ua
WHERE NOT EXISTS (SELECT 1 FROM sync_sequences ss WHERE ss.owner_id = ua.id);
