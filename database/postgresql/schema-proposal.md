# Proposed PostgreSQL Schema (Design Only)

Recommended core tables: `users`, `devices`, `refresh_tokens`, `folders`, `notes`, `tags`, `note_tags`, `attachments`, `checklist_items`, `note_versions`, `user_settings`, `sync_operations`, `sync_cursors`, `audit_logs`.

All user-owned records should carry a non-null `user_id` foreign key. Use UUID primary keys shared with clients, `timestamptz` UTC timestamps, optimistic version numbers, soft-delete tombstones and indexes for ownership + common filters. Store refresh token hashes, not raw refresh tokens. Store attachment object keys rather than arbitrary client paths. This is a proposal; implement only through reviewed Flyway migrations.
