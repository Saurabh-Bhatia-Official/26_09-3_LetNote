# 3. Database Documentation and ER Diagram

## 3.1 Current SQLite schema (from `DatabaseHelper`)
Tables created in the uploaded source:

| Table | Key columns / purpose |
|---|---|
| `folders` | `id` PK, `parent_folder_id` self-reference, `name`, `is_group`, sort order and timestamps |
| `notes` | `id` PK, `folder_id` FK, title/body, type, flags, encrypted body, word/char counts, timestamps, `sync_version` |
| `tags` | `id` PK, unique name, color |
| `note_tags` | Composite PK (`note_id`, `tag_id`), many-to-many junction |
| `attachments` | `id` PK, `note_id` FK, file metadata, OCR text, encryption flag |
| `checklist_items` | `id` PK, `note_id` FK, content, checked flag, sort order |
| `note_versions` | `id` PK, `note_id` FK, title/body snapshots and timestamp |
| `settings` | `id` PK, unique key, value |
| `sync_records` | `id` PK, entity type/id, operation, payload, status, created timestamp |
| `notes_fts` | FTS5 virtual table attempt; `note_id`, title, body text, tag names, OCR text |

Foreign-key behavior in source: folder parent references folders with cascade; note folder reference sets null; note_tags, attachments, checklist items and note versions cascade when their parent is deleted. Foreign keys are enabled in `onConfigure`.

## 3.2 ER diagram (current local model)
```mermaid
erDiagram
  FOLDERS ||--o{ FOLDERS : parent_of
  FOLDERS ||--o{ NOTES : contains
  NOTES ||--o{ ATTACHMENTS : has
  NOTES ||--o{ CHECKLIST_ITEMS : has
  NOTES ||--o{ NOTE_VERSIONS : snapshots
  NOTES ||--o{ NOTE_TAGS : assigned
  TAGS ||--o{ NOTE_TAGS : labels
  NOTES ||--o{ SYNC_RECORDS : queued_as
  FOLDERS { string id PK string parent_folder_id FK string name int is_group }
  NOTES { string id PK string folder_id FK string title string body_delta string note_type int sync_version }
  TAGS { string id PK string name string color_hex }
  NOTE_TAGS { string note_id PK string tag_id PK }
  ATTACHMENTS { string id PK string note_id FK string file_name string file_path }
  CHECKLIST_ITEMS { string id PK string note_id FK string content int is_checked }
  NOTE_VERSIONS { string id PK string note_id FK string title_snapshot string created_at }
  SETTINGS { string id PK string key string value }
  SYNC_RECORDS { string id PK string entity_type string entity_id string operation string status }
```

## 3.3 Target PostgreSQL design (proposed)
Add server-side `users`, `devices`, `refresh_tokens` (hashed), `notes`, `folders`, `tags`, `note_tags`, `attachments`, `checklist_items`, `note_versions`, `user_settings`, `sync_operations`, `sync_cursors`, and `audit_logs`. Use UUID primary keys, `user_id` ownership columns, UTC timestamps, foreign keys, uniqueness constraints, indexes and soft-delete tombstones. Do not copy local schema blindly; review multi-user constraints and ownership.

## 3.4 Migration and integrity rules
- SQLite changes must use versioned migrations; current helper opens version 1 and attempts an `ALTER TABLE folders ADD COLUMN is_group` on open while swallowing errors. Replace this ad-hoc pattern with explicit migrations before production.
- PostgreSQL schema changes must use Flyway migrations.
- Keep UUIDs stable across devices and databases.
- Ensure every server query scopes records to the authenticated owner.
- Add indexes based on measured query plans, not assumptions.

## 3.5 Schema caveats
`user_id` exists in several local tables but no account/auth implementation is evident. `sync_records` exists, but the table alone does not establish working synchronization. FTS5 creation is wrapped in a catch; verify support and index maintenance on each target platform.
