# LetNote local edition release notes

## Offline SQLite edition
- Removed Spring Boot/API login and server sync from the active application.
- Local registration and username login now use SQLite.
- Removed PostgreSQL migration tooling from this edition.
- Added animated sign-in/create-account presentation.
- Added responsive dashboard metric cards and a note-type infographic.
- Added SQLite schema version 4 cleanup for legacy sync queue tables while preserving note data.
