# LetNote — Professional Monorepo

This package preserves the uploaded Flutter application under `frontend/` and adds a planned Spring Boot backend scaffold, architecture documentation, operational guides, and feature/run guides.

## Current implementation vs planned architecture

**Present in the uploaded source:** Flutter/Dart UI; Riverpod providers/notifiers; SQLite persistence using `sqflite` and `sqflite_common_ffi`; FTS5 table creation attempt; note/folder/tag/attachment/checklist/version/settings/sync-record tables; local encryption utility; backup/export-related repositories and UI; platform packaging scripts; GitHub Actions build/release workflow; three test files.

**Not present in the uploaded source at the time of packaging:** Spring Boot application, PostgreSQL schema/migrations, REST controllers, JWT authentication, server-side RBAC, production synchronization API, server deployment configuration. The `backend/` directory is a starter scaffold and the related API/database/deployment docs describe a proposed implementation, not deployed functionality.

## Repository layout

- `frontend/` — original Flutter project, retained with its existing `lib/`, `assets/`, platform folders, tests, packaging scripts, workflow and original `features.md`.
- `backend/` — proposed Java/Spring Boot REST API scaffold.
- `database/` — current SQLite schema reference and proposed PostgreSQL design.
- `docs/` — 15 requested project documents.
- `feature.md` and `run.md` — root-level feature catalogue and run guide.
- `docs/feature-guides/` — feature-specific `feature.md` and `run.md` files for implemented frontend areas and note types.

## Run the existing Flutter frontend

See [`run.md`](run.md). In brief: install a compatible Flutter SDK, run `cd frontend`, `flutter pub get`, `flutter test`, then `flutter run`.

## Backend status

See [`backend/README.md`](backend/README.md). The backend is not wired into the frontend yet. Do not configure the Flutter app to call it until the API, authentication, sync protocol, and data migration strategy are implemented and tested.
