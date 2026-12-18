# Offline and Synchronization Design

## Offline behavior
Core LetNote data is stored locally in SQLite. The app must remain usable with networking disabled for all features that are designated offline-capable.

## Current evidence
The README says SQLite remains the primary source of truth and the API client does not automatically upload local notes. It describes the API as optional and suitable for authenticated remote storage/future sync workflows.

## Sync is not assumed
Do not claim automatic bidirectional sync, conflict-safe merging, background sync, or attachment synchronization unless these are implemented and tested in the current source.

## Future sync requirements
If sync is introduced:
1. Obtain explicit user opt-in and explain what data is transferred.
2. Use stable record IDs and per-record versions.
3. Queue local changes durably.
4. Make push operations idempotent.
5. Pull changes using a durable cursor.
6. Define conflict resolution and surface unresolved conflicts.
7. Handle deletes with tombstones and retention.
8. Retry with backoff and expose sync status.
9. Protect transport with HTTPS and authenticated authorization.
10. Test offline edits, reconnect, duplicate requests, conflicts, and interrupted transfers.

## Attachments
Binary attachment upload/download is not evidenced by the README and must be treated as a separate capability.
