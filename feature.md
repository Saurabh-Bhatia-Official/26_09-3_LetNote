# LetNote Feature Catalogue

This catalogue combines source-backed frontend features with planned online capabilities. For detailed original product specification, see `frontend/features.md`.

## Implemented/source-present frontend areas
- Ten note templates: Standard, Checklist, To-Do, Meeting, Quick Note, Idea, Journal, Study, Project and Code (documented in source feature specification).
- Notes, folders/Book Groups, tags, checklist items, attachments and note-version domain/data models.
- Editor, Markdown toolbar/preview components, notes list and dashboard screens.
- Search provider with query, folder, tag, note-type and archived filters; SQLite FTS5 table creation is attempted by database initialization.
- Favorites, pinning, archive/trash state fields in note schema and related UI flows.
- Security/PIN and note lock/unlock provider/repository flows.
- Backup/export repository and dialogs.
- Theme provider and optional AI assistant provider/repository.

## Planned online capabilities (not implemented in uploaded source)
- Spring Boot REST API and PostgreSQL persistence.
- User registration/login, JWT lifecycle and server-side RBAC.
- Multi-device push/pull synchronization, server cursors, conflict resolution and device management.
- Server audit logging, monitoring, production backup and deployment.

## Feature status rule
A source file or UI control does not by itself prove production readiness. Track each feature through implementation, tests, security review, documentation and acceptance.
