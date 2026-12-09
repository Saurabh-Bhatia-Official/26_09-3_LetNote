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
