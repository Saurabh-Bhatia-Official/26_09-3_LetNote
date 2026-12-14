# SQLite database documentation

The database file is `LetNote/letnote.db` in the platform application documents directory. Schema version: **4**.

## Main tables
- `local_users`: local profile, username, password hash, salt and iteration count.
- `notes`: note content, type, flags, timestamps and optional folder reference.
- `folders`: nested folders and groups.
- `tags` and `note_tags`: tag definitions and note/tag relationships.
- `checklist_items`: checklist rows belonging to notes.
- `attachments`: local attachment metadata and file paths.
- `note_versions`: saved note snapshots.
- `settings`: local preferences.
- `notes_fts`: optional FTS5 full-text search index.

## Relationships

```mermaid
erDiagram
  FOLDERS ||--o{ NOTES : contains
  NOTES ||--o{ NOTE_TAGS : has
  TAGS ||--o{ NOTE_TAGS : labels
  NOTES ||--o{ CHECKLIST_ITEMS : contains
  NOTES ||--o{ ATTACHMENTS : includes
  NOTES ||--o{ NOTE_VERSIONS : snapshots
  LOCAL_USERS ||--|| SETTINGS : owns
```

## Upgrade behaviour
Existing schema versions are upgraded in place. Version 4 removes legacy server-sync triggers and queue tables but keeps note, folder, tag, checklist and version content. Back up the database before manually replacing or deleting it.


## Schema version 6 additive productivity extension

Version 6 adds optional metadata columns to `notes` (`workspace_id`, `parent_note_id`, `sort_order`, `cover_path`) and `productivity_tasks` (`completed_at`, `estimated_minutes`). It adds `calendar_events`, `daily_plans`, `page_blocks`, `database_properties`, `database_views`, `page_activity`, `page_favorites` and `trash_cleanup_log`, plus indexes. Existing rows are not rebuilt or rewritten.

On database open, the app seeds Personal, Study and Work workspace records only when the workspace table is empty. Expired notes in Trash older than 30 days are permanently deleted with dependent SQLite rows; attachment files referenced by those expired notes are also removed where the filesystem is available.
