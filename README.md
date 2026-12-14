# LetNote — Offline-first productivity workspace

LetNote is a Flutter + Riverpod + SQLite application. Local SQLite remains the primary source of truth and the application continues to work with networking disabled. An optional Java 21 / Spring Boot API is included for authenticated remote storage and future sync workflows.

## Project structure
- `frontend/` — Flutter application, local SQLite storage, editor, productivity tools and optional API client.
- `backend/` — Spring Boot REST API, JWT authentication, user-scoped resource storage, Flyway migrations and PostgreSQL/H2 profiles.
- `docs/` — architecture, installation, backup, security and handover documentation.

## Run the Flutter application
Install a Flutter SDK release that bundles Dart SDK 3.12.2 or newer, then:
```bash
cd frontend
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8085
```
The API client is optional. To configure its base URL at build/run time:
```bash
flutter run -d chrome --web-port=8085 --dart-define=LETNOTE_API_BASE_URL=http://localhost:8086
```
The client does not automatically upload local notes. SQLite remains offline-first; call `LetNoteApiClient` from an explicitly enabled account/sync flow.

## Run the Spring API
Requirements: Java 21 and Maven 3.9+.
```bash
cd backend
mvn test
mvn spring-boot:run
```
The default profile uses a local H2 file database at `backend/data/`. API health: `http://localhost:8086/actuator/health`. For PostgreSQL, configure the variables in `backend/.env.example` and run with the `postgres` profile. See `backend/README.md`.

## Database compatibility and preservation
The Flutter SQLite schema has been advanced additively to version 6. Existing notes, folders, tags, attachments, checklist items, versions, settings and local users are not dropped or rewritten by this migration. Always make a backup before upgrading an existing installation.

## Important release qualification
The supplied source includes a wide range of offline note and productivity modules. This package adds calendar and daily planning persistence/UI plus a working optional Spring REST service and client transport. It is not represented as a certified implementation of every advanced item in the 35-point specification: run the Flutter analyzer/tests/build and complete the feature audit on the target machine before production delivery. The backend API provides generic user-scoped resource storage; automatic conflict-safe bidirectional synchronization, refresh tokens, password recovery, email verification, binary attachment streaming and production deployment hardening remain separate release tasks.
