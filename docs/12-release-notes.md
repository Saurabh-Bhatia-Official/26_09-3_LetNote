# 12. Release Notes

## 1.0.0+1 — Source package baseline

This is the version declared in the uploaded `frontend/pubspec.yaml` at the time this documentation package was assembled.

### Included in source
- Flutter multi-platform project structure.
- Riverpod-based providers/notifiers.
- SQLite local persistence and FTS5 table initialization attempt.
- Note, folder, tag, attachment, checklist, version, settings and sync-record data structures.
- Local encryption helper and PIN/note-lock flows.
- Dashboard, editor, search, settings, trash and related widgets/screens.
- Unit and widget test source files.
- Packaging scripts and GitHub Actions multi-platform build workflow.

### Known limitations / not verified
- No Spring Boot backend or PostgreSQL implementation in the uploaded source.
- No implemented remote sync protocol found.
- No test execution logs or performance benchmark results supplied.
- Security implementation requires review; current encryption utility uses AES-CBC and custom PBKDF2 at 10,000 iterations, not AES-GCM.

### Documentation package update
Adds 15 project/operations documents, root `feature.md` and `run.md`, feature-specific guides, and a monorepo backend scaffold while preserving the original Flutter project under `frontend/`.
