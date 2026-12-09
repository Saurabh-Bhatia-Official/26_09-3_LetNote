# 2. Technical Design Document

## 2.1 Technology baseline
| Layer | Current source | Target online extension |
|---|---|---|
| UI | Flutter / Dart | unchanged |
| State | Riverpod (`Notifier`, `AsyncNotifier`, providers) | Riverpod + repository abstractions |
| Local storage | SQLite (`sqflite`, `sqflite_common_ffi`) | unchanged; consider SQLCipher after platform validation |
| Search | SQLite FTS5 creation attempt | PostgreSQL full-text search only if server search is required |
| Backend | None in uploaded source | Java 21 + Spring Boot REST |
| Server DB | None in uploaded source | PostgreSQL |
| Transport | No remote API client found in uploaded source | HTTPS REST + JSON |

## 2.2 Existing frontend layers
- `lib/domain/entities/`: Note, Folder, Tag, Attachment, ChecklistItem, NoteVersion, BackupManifest.
- `lib/domain/repositories/`: repository contracts.
- `lib/data/datasources/database_helper.dart`: SQLite creation, pragmas and table setup.
- `lib/data/models/`: persistence models.
- `lib/data/repositories/`: repository implementations for notes, folders, tags, backup, security and AI assistant.
- `lib/presentation/providers/`: Riverpod state notifiers/providers.
- `lib/presentation/screens/` and `widgets/`: UI.

## 2.3 Proposed backend module design
Each module should use controller → service → repository → entity, with request/response DTOs and mapper where needed. Modules: auth, users, notes, folders/books, tags, attachments, versions, sync, audit, settings.

## 2.4 Proposed API client design
Add a remote data source and API client in the Flutter frontend. Keep repositories as the boundary: local writes first; remote calls are queued and do not block note editing. Use typed DTOs, request timeouts, cancellation where appropriate, structured error mapping and safe logging (no note body, token or PIN logs).

## 2.5 Sync record design
Current SQLite `sync_records` table fields: `id`, `entity_type`, `entity_id`, `operation`, `payload`, `status`, `created_at`. Before production, add attempt count, last error code, updated timestamp, idempotency key, base version, and retry scheduling via a migration.

## 2.6 Technical decisions still required
- Account model and device registration.
- End-to-end encryption vs server-readable content. E2EE prevents ordinary server-side plaintext search and content processing.
- Conflict policy for simultaneous edits.
- Attachment storage location and encryption format.
- Token lifecycle and account recovery.
- Data retention, export, deletion and legal/privacy requirements.
