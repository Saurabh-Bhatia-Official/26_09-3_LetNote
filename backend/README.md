# LetNote Backend (prepared scaffold)

The current application runs locally and does **not** start or require a backend.
This directory reserves the planned Java 21 / Spring Boot structure for a future
online service. No server, PostgreSQL connection, API endpoint, or synchronization
feature is claimed as implemented.

## Planned modules

- `config/`: application configuration and environment profiles
- `common/`: API envelopes, validation and exception handling
- `security/`: credential verification, JWT lifecycle and authorization
- `modules/`: auth, users, notes, folders, tags, attachments, versions and settings
- `sync/`: push/pull protocol, idempotency, cursors and conflict handling
- `audit/`: security and administrative audit events
- `src/main/resources/db/migration/`: future Flyway migrations
- `src/test/`: backend unit and integration tests

## Future implementation sequence

1. Add a Maven Spring Boot project and pinned dependency versions.
2. Implement authentication and user ownership enforcement.
3. Implement REST modules and validation.
4. Add PostgreSQL schema migrations with Flyway.
5. Implement idempotent sync and conflict resolution.
6. Add tests before enabling any frontend network integration.

The Flutter app must continue to work with networking disabled. Never connect the
Flutter client directly to PostgreSQL.
