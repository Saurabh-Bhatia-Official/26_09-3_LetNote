# Complete AI Development Prompt — LetNote

You are a senior Flutter, Java/Spring Boot, PostgreSQL, SQLite, security, QA and DevOps engineer. Work on the existing LetNote repository supplied in this project. Your job is to evolve it into a maintainable, professional offline-first notes product with optional online account and synchronization capabilities.

## 1. Mandatory source-code rule

- The existing Flutter source is the starting point. It is located in `frontend/`.
- Inspect the entire repository before changing anything. Read `frontend/README.md` (if present), `frontend/features.md`, `frontend/pubspec.yaml`, database helper, domain entities, repository contracts/implementations, Riverpod providers, screens, widgets, tests, packaging scripts and CI workflow.
- Preserve existing working code, UI, assets, platform folders, tests, release scripts and feature behavior. Do not replace the app with a new demo or generate a second unrelated Flutter project.
- Refactor incrementally. Before moving/renaming a file, update all imports, package paths, tests and CI references. Keep the Flutter project root at `frontend/` and its `pubspec.yaml` there.
- Do not delete existing functionality just because it is not part of the next phase. Mark uncertain or incomplete functionality explicitly and add tests before changing behavior.
- Never claim a feature is implemented, tested, secure or production-ready unless code and test evidence demonstrate it.

## 2. Product goal

LetNote is a universal notes and knowledge workspace. It must remain local-first: users can create, edit, search, organize and read their notes without an internet connection. Online services are an optional extension, not a prerequisite for core note-taking.

## 3. Required technology architecture

### Frontend
- Flutter + Dart.
- Riverpod for state management and dependency wiring. Use the project's existing provider/notifier style consistently; avoid introducing a second state-management framework.
- SQLite for offline persistence. Preserve the current `sqflite` / `sqflite_common_ffi` support unless a tested cross-platform reason requires change.
- HTTPS REST API client for optional online features.
- Repository interfaces must isolate UI/state from local and remote data sources.

### Backend
- Java 21 + Spring Boot REST API.
- Spring Security for authentication and authorization.
- PostgreSQL as the online database.
- Flyway for database migrations.
- DTO validation, service layer, repository layer, structured errors and audit events.

### Data flow
- Flutter must never connect directly to PostgreSQL.
- SQLite is the immediate local persistence layer and supports offline reads/writes.
- When online functionality is enabled, the Flutter client communicates with Spring Boot over HTTPS.
- A durable outbox/sync queue records operations. Synchronization must not block note editing or cause local data loss.

## 4. Explicit security scope restriction

- Do NOT implement biometric authentication.
- Do NOT add fingerprint, face recognition, platform biometric prompts, biometric login, or biometric unlock.
- Do not add biometric folders, classes, dependencies, permissions or UI controls.
- Keep the user authentication/security design based on approved account credentials, secure token handling, and the existing app PIN/note-lock concept where appropriate.
- Do not silently claim that the current encryption implementation is AES-GCM. Inspect it: the supplied `EncryptionService` currently uses AES-CBC and a custom PBKDF2-HMAC-SHA256 routine with 10,000 iterations. Treat this as a security finding and propose a reviewed migration to authenticated encryption (for example AES-256-GCM) with unique nonces, key versioning and safe migration of existing encrypted data. Do not break existing user data.
- Never store plaintext passwords, raw refresh tokens, PINs, or encryption keys.
- Do not log note bodies, PINs, tokens, keys or personal content.

## 5. Existing features to preserve and validate

The supplied product specification lists these ten note types: Standard, Checklist, To-Do, Meeting, Quick Note, Idea, Journal, Study, Project and Code.

Preserve and validate the existing feature areas where present in source:
- Notes CRUD, editor, Markdown formatting/preview and autosave behavior.
- Book Groups and nested Books/folders (specification describes up to 10 levels).
- Tags and note-tag associations.
- Pinned, favorites, archived and trash states.
- Search and filters; SQLite FTS5 initialization is currently attempted in `DatabaseHelper` and must be verified for every supported platform.
- Checklist items and attachments.
- Note version history and restore.
- Dashboard and analytics.
- Theme settings.
- Backup/export/restore, including encrypted `.letnote` bundles if the actual implementation supports it.
- Optional AI assistant only when explicitly configured and consented to; do not transmit private note content without clear user consent.
- Destructive wipe confirmation must remain explicit and safe.

Treat `frontend/features.md` as the supplied feature specification, but cross-check each claim against code. Where specification and implementation differ, report the difference and do not silently invent behavior.

## 6. Frontend target structure

Keep the existing Flutter project under `frontend/`. Organize incrementally into clear areas such as:
- `lib/core/` — constants, config, errors, crypto/security utilities, network abstractions, logging.
- `lib/domain/` — entities and repository contracts.
- `lib/data/local/` — SQLite database, migrations, DAOs and local data sources.
- `lib/data/remote/` — API client, DTOs, interceptors and remote data sources.
- `lib/data/repositories/` — repository implementations coordinating local and remote sources.
- `lib/presentation/` — Riverpod providers/notifiers, screens and widgets.
- `lib/sync/` — outbox, sync worker, checkpoints, retries and conflict handling.
- `test/` and `integration_test/` — unit, widget, integration and migration tests.

Do not force a large folder migration if it adds risk without benefit. Keep imports, build files and tests working after each refactor.

## 7. Backend target structure

Use a modular package structure under `backend/src/main/java/com/letnote/`:
- `config/`
- `common/` (API response, validation, exceptions, error handlers)
- `security/` (authentication, JWT lifecycle, authorization, password hashing)
- `modules/auth/`
- `modules/users/`
- `modules/notes/`
- `modules/folders/`
- `modules/tags/`
- `modules/attachments/`
- `modules/versions/`
- `modules/settings/`
- `sync/` (push, pull, cursor, idempotency, conflict resolution)
- `audit/`

Each business module should use appropriate controller, service, repository, entity and DTO separation. Keep the backend independently buildable and testable. Do not create empty classes that imply completed functionality.

## 8. Database requirements

### SQLite
- Inspect the existing schema in `frontend/lib/data/datasources/database_helper.dart` before changing it.
- Current schema includes folders, notes, tags, note_tags, attachments, checklist_items, note_versions, settings, sync_records and an attempted FTS5 virtual table.
- Replace ad-hoc schema changes with explicit versioned migrations.
- Keep foreign keys enabled and use transactions for multi-table operations.
- Add tests for migrations, referential integrity, FTS indexing and platform compatibility.

### PostgreSQL
- Design multi-user tables with UUID primary keys and `user_id` ownership constraints.
- Suggested entities: users, devices, refresh_tokens, folders, notes, tags, note_tags, attachments, checklist_items, note_versions, user_settings, sync_operations, sync_cursors and audit_logs.
- Use UTC timestamps, indexes, foreign keys, unique constraints, soft-delete tombstones and optimistic concurrency versions.
- All schema changes must be Flyway migrations. Do not rely on Hibernate auto-update in production.
- Never trust a client-supplied owner ID; derive identity from authenticated principal.

## 9. API requirements

Version APIs under `/api/v1`. At minimum design and implement:
- `POST /auth/register`
- `POST /auth/login`
- `POST /auth/refresh`
- `POST /auth/logout`
- `GET /users/me`
- Notes CRUD endpoints
- Folder CRUD endpoints
- Tag CRUD endpoints
- Note version read/restore endpoints
- `POST /sync/push`
- `GET /sync/pull?cursor=...`
- `GET /sync/status`
- Attachment upload/download endpoints if attachment sync is approved

Use request validation, pagination, idempotency keys, optimistic concurrency, consistent error bodies, request IDs, rate limiting and OpenAPI documentation. Add authorization tests for cross-user access. Do not expose private note content to admin/support roles by default.

## 10. Offline synchronization requirements

- Local writes must commit to SQLite first.
- Record create/update/delete in a durable outbox in the same transaction as the local change.
- Use stable UUIDs and idempotency keys.
- Push operations only when authenticated and connectivity is available.
- Pull using opaque server cursors; advance the cursor only after local transaction success.
- Use exponential backoff with jitter and persist retry state across app restarts.
- Handle token expiry, partial failures, duplicate requests, deletes/tombstones and schema-version mismatch.
- Detect concurrent edits using server versions/base versions.
- Never silently overwrite a concurrent note-body edit. Preserve versions and provide a conflict resolution experience.
- Define first-device enrollment, migration of existing local-only data, account deletion and local-only mode.

## 11. Documentation deliverables — all required

Maintain these 15 documents under `docs/` and update them when implementation changes:
1. System architecture documentation.
2. Technical design document.
3. Database documentation with ER diagram.
4. API documentation.
5. Business workflow documentation.
6. Offline synchronization documentation.
7. Security and RBAC documentation.
8. Test execution and performance report.
9. Production deployment guide.
10. Backup, recovery and rollback guide.
11. User and admin manual.
12. Release notes.
13. Technical handover document.
14. Project completion report.
15. Project sign-off document.

Also maintain root `feature.md` and root `run.md`. For every functional feature folder and every note type folder, include a lowercase `feature.md` and lowercase `run.md` explaining purpose, source files, status, how to run/verify, expected result and test evidence. Do not use biometric authentication in any feature or folder documentation.

Reports must distinguish verified results from targets and placeholders. Never fabricate test results, performance measurements, sign-offs, production URLs, user counts or deployment status. Keep project completion and sign-off documents as pending templates until actual acceptance evidence exists.

## 12. Testing and quality gates

- Run `flutter pub get`, `flutter analyze` and `flutter test` after frontend changes.
- Add unit tests for domain logic and encryption migration.
- Add SQLite migration, transaction, foreign-key, FTS and repository integration tests.
- Add widget and end-to-end tests for important user flows.
- Add backend unit, repository, controller, security, migration and integration tests.
- Add sync tests for idempotency, offline/online transitions, retries, conflict cases, cursor correctness and data integrity.
- Add performance benchmarks using documented hardware, dataset size and p50/p95/p99 measurements.
- Run dependency and secret scanning.
- Record exact commands and real output. If a command cannot be run, state why.

## 13. Deployment and operations

- Keep frontend packaging workflows and existing release scripts working.
- Add backend CI for compile, tests, static analysis, dependency scan and container build.
- Use separate development/staging/production environments.
- Store secrets in GitHub Actions secrets or a managed secret store; never commit them.
- Use HTTPS, private database networking, health checks, logs, metrics, alerts and rate limits.
- Define backup retention, encryption, RPO/RTO and restore drills before launch.
- Use expand/contract database migrations and document rollback constraints.

## 14. Required implementation workflow

Work in small phases and do not skip ahead:
1. Audit source and produce a gap report mapping feature specification to existing code/tests.
2. Stabilize and test existing Flutter application without changing visible behavior unnecessarily.
3. Define reviewed data model, migrations and security model.
4. Implement backend authentication and user isolation.
5. Implement notes/folders/tags API and PostgreSQL persistence.
6. Add Flutter remote data sources while preserving local-only mode.
7. Implement outbox push/pull, retries and conflict resolution.
8. Add attachment/version sync if approved.
9. Complete security hardening and migration of existing encrypted notes.
10. Complete test, performance, deployment and recovery validation.
11. Update all 15 documents, root feature/run guides and feature-specific feature/run guides.
12. Prepare release notes and sign-off package using actual evidence.

At the end of each phase, provide: files changed, design decisions, commands executed, actual test results, known issues, security risks and next phase. Ask before destructive database migrations or changes that could make existing user data unreadable.

## 15. Final acceptance criteria

- Existing Flutter functionality remains available and tests pass.
- Local-first note CRUD works without network access.
- App can run in local-only mode if backend is unavailable.
- Backend is independently buildable and secure before frontend sync is enabled.
- PostgreSQL data is isolated by authenticated user.
- Sync is idempotent, resumable and conflict-aware.
- Encryption design is authenticated and has a safe migration path.
- No biometric authentication is included.
- All 15 formal documents, root `feature.md`/`run.md`, and feature-specific lowercase guides are accurate and current.
- No unverified performance or production claims are made.
