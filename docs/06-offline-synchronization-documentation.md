# 6. Offline Synchronization Documentation

## 6.1 Current state
SQLite includes a `sync_records` table with operation, payload, status and creation time. Notes include a `sync_version` column. No remote API client, push/pull endpoint or server implementation was found in the uploaded source. Therefore the app is locally persistent/offline-capable, but production multi-device synchronization is not yet evidenced.

## 6.2 Proposed outbox lifecycle
`PENDING → IN_PROGRESS → SYNCED`; on transient failure, return to `PENDING` with retry metadata; permanent validation failures become `FAILED` and require user/admin action. Persist state before network calls.

## 6.3 Push protocol
Each operation should include `operationId` (idempotency key), entity type/id, operation, base version, client timestamp, schema version and payload. Server authenticates user/device, checks ownership and base version, commits atomically, then returns accepted version and operation result.

## 6.4 Pull protocol
Use opaque server cursor, not local wall-clock timestamps alone. Pull must be repeatable; apply each page in a local SQLite transaction; advance cursor only after successful commit. Use tombstones for deletes so offline devices can learn about removals.

## 6.5 Conflict strategy
- Detect update/update conflict using base version.
- Merge only independent fields where semantics are safe.
- Preserve a recoverable version before resolving content conflicts.
- For simultaneous edits to the same body, retain both versions and ask user or apply a clearly documented last-writer policy only if approved.
- Never silently overwrite a newer remote edit.

## 6.6 Retry and reliability
Exponential backoff with jitter; cap retry interval; pause on authentication expiry; resume after token refresh; handle 429 and server errors; avoid retrying permanent 4xx errors blindly. Include connectivity transitions, app restarts and partial upload tests.

## 6.7 Data migration
Before sync launch, define account ownership for existing local notes, first-device enrollment, duplicate resolution, upload consent, local-only content behavior and account deletion.
