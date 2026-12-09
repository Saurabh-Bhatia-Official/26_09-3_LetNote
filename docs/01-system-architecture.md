# 1. System Architecture Document

## 1.1 Purpose
Define the current LetNote application architecture and the target extension for online multi-device use.

## 1.2 Current architecture (verified from uploaded source)
- Client: Flutter/Dart application.
- State management: `flutter_riverpod` 3.x dependency; providers and `Notifier`/`AsyncNotifier` classes are under `lib/presentation/providers/`.
- Persistence: SQLite via `sqflite` and `sqflite_common_ffi`; `DatabaseHelper` initializes the database in the application documents directory.
- Local search: database initialization attempts to create an FTS5 virtual table named `notes_fts` using `unicode61`.
- Domain/data/presentation separation: `lib/domain`, `lib/data`, and `lib/presentation`.
- Local encryption utility: `EncryptionService` in `lib/core/crypto/encryption_service.dart`.
- Desktop/mobile/web platform folders and packaging scripts are included in the frontend repository.

## 1.3 Target architecture (proposed)
Flutter/Riverpod client → HTTPS REST API → Spring Boot services → PostgreSQL. The client continues to use SQLite as the local source for immediate reads/writes. A durable outbox sends local changes when connectivity is available. The API validates identity, ownership, version and permissions before persisting remote changes.

## 1.4 Component responsibilities
| Component | Responsibility | Status |
|---|---|---|
| Flutter UI | Screens, editor, navigation and user interactions | Existing |
| Riverpod | UI/application state and async repository access | Existing |
| SQLite | Local notes, folders, tags, attachments metadata, versions, settings, sync records | Existing schema |
| Local encryption | Encrypt/decrypt note text and derive key material | Existing utility; security review required |
| Spring Boot | Online API, validation, auth, sync and business rules | Planned |
| PostgreSQL | Server-side durable multi-user store | Planned |
| Sync worker | Push/pull, retries, checkpoints and conflict UX | Partial local sync-record table; network sync not evidenced |

## 1.5 Architectural principles
Local-first writes; stable UUID identifiers; explicit sync status; idempotent API operations; per-user data isolation; migrations; encrypted transport; observability; recoverability.

## 1.6 Important constraints
The uploaded code is currently a local-first Flutter application. No Spring Boot or PostgreSQL implementation was found in the uploaded source. Do not represent the target architecture as already deployed.
