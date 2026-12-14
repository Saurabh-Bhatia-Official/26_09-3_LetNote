# Build and verification status

## Completed

- Offline Flutter dependency resolution completed for the PDF export packages.
- Flutter test suite passes: 26 tests. Adds `TaskRepository` CRUD coverage (create, edit, priority/due-date changes, parent/child completion roll-up, cascade delete, workspace filtering) on top of the PDF text-extraction, editable table, slash command, nested checklist, workspace serialization, and PDF generation tests. `test/widget_test.dart` now compiles again; it previously failed because `pdfrx 1.3.5` no longer builds against the installed Dart 3.13.7.
- Full Dart analysis reports no issues (the two async-gap hints and two unused tag-dialog warnings in the sidebar were fixed).
- PDF import no longer depends on native PDFium/C tooling: `pdfrx` was removed and replaced with a dependency-free Dart extractor (`lib/core/utils/pdf_text_extractor.dart`) so imports work on web and Windows.
- Flutter web release build with automatic Spring sync enabled succeeds (`flutter build web --release --no-pub --dart-define=LETNOTE_API_BASE_URL=https://api.example.com`). Replace the example hostname with the deployed API URL when building for production.
- Spring main and test Java sources compile against locally cached dependencies using `javac`.
- Demo access is available from both login and account-creation modes using a persisted local guest session.
- PDF export saves a `.pdf` through the platform file picker, and the Personal database is seeded when missing.
- Docker deployment now requires an explicit strong PostgreSQL password, JWT secret, and frontend CORS origin instead of insecure defaults.
- Builds configured with `LETNOTE_API_BASE_URL` authenticate against Spring and automatically migrate/synchronize allowlisted SQLite rows without a sync button. Existing local users are registered at next successful login. Demo remains local-only.
- SQLite and PostgreSQL schema changes are automatic at app/server startup (SQLite helper and Flyway respectively). Attachment files and security settings are excluded from server transfer.
- Task manager and subtasks are complete: a dedicated `TaskRepository` handles create/edit/delete, four priority levels, due-date changes, and two-way parent/child completion with cascade delete; the Productivity task list exposes per-task and per-subtask action menus and an edit sheet.
- Free/Pro plan state is persisted and switchable from Settings and the plan comparison screen, for both signed-in and demo sessions.

## Not run

- Android/iOS/desktop release builds and real-device layout, attachment, PDF-download, and security checks.
- `mvn test`, Spring Boot startup, and Docker Compose deployment checks; Maven and Docker are unavailable in this environment.
- PDF extraction is validated with synthetic PDFs in unit tests; it has not been exercised against a large corpus of real-world PDFs (complex fonts, CID encodings, or object/xref streams beyond the basic cases).

## Release status

The Flutter web artifact builds, but this is not a release-certified combined frontend/backend deployment. See [FEATURE_AUDIT.md](FEATURE_AUDIT.md) for the remaining module gaps and qualification notes.
