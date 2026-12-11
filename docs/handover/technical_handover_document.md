# Technical handover — LetNote offline edition

## Stack
- Flutter and Dart UI.
- Riverpod state management.
- SQLite local persistence through `sqflite` and desktop FFI support.
- Local username/password authentication with salted PBKDF2-HMAC-SHA256 password derivation.
- Secure local session storage through `flutter_secure_storage`.

## Key source locations
- `frontend/lib/auth/`: local account registration, login and session restoration.
- `frontend/lib/data/datasources/database_helper.dart`: SQLite creation, migration and legacy sync cleanup.
- `frontend/lib/data/repositories/`: local notes, folders, tags, backup and security operations.
- `frontend/lib/presentation/`: screens, widgets and Riverpod providers.
- `backend/`: intentionally empty placeholder; not part of runtime.

## Runtime boundaries
All note and account operations are local. There are no HTTP clients, API endpoints, cloud synchronization services or PostgreSQL connections in the active application.

## Verification status
SQLite DDL was executed against an in-memory SQLite database during package preparation. Flutter analysis, widget tests and platform builds still need to be run in an environment with the Flutter SDK installed.
