# LetNote feature inventory

## Present in the supplied Flutter application
- Local username/password account flow and encrypted note locking/PIN services.
- SQLite notes, folders, tags, favorites, pinning, archive and trash.
- Markdown-oriented editor, interactive block editor, checklist items, code fences and version snapshots.
- Attachments metadata and local attachment storage.
- Search provider, dashboard, recent note presentation and theme/accent selection.
- Backup/export and restore flows.
- Productivity tasks, habits, goals and Pomodoro focus sessions.
- Calendar event and daily time-block persistence/UI added in schema 6 update.
- Optional HTTP API transport wrapper.

## Backend added
- Java 21 / Spring Boot REST API.
- BCrypt account registration/login and signed JWT bearer tokens.
- User-scoped generic resource CRUD, soft delete, revision conflict response and incremental change feed.
- H2 local profile and PostgreSQL profile with Flyway schema migration.
- Dockerfile and Docker Compose PostgreSQL deployment.

See [FEATURE_AUDIT.md](FEATURE_AUDIT.md) for the current 35-feature implementation status and remaining gaps. Status is based on real user flows, not on schema tables or generic API resource types alone.
