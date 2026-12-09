# Current SQLite Schema Reference

This reference is transcribed from `frontend/lib/data/datasources/database_helper.dart`. Treat that Dart file as the implementation source of truth.

- `folders(id, user_id, parent_folder_id, name, is_group, sort_order, created_at, updated_at)`
- `notes(id, user_id, folder_id, title, body_delta, note_type, is_pinned, is_favorite, is_archived, is_locked, is_important, is_template, encrypted_body, word_count, char_count, created_at, updated_at, deleted_at, sync_version)`
- `tags(id, user_id, name, color_hex)`
- `note_tags(note_id, tag_id)`
- `attachments(id, note_id, file_name, file_path, mime_type, size_bytes, ocr_text, is_encrypted, created_at)`
- `checklist_items(id, note_id, content, is_checked, sort_order)`
- `note_versions(id, note_id, title_snapshot, body_delta_snapshot, created_at)`
- `settings(id, user_id, key, value)`
- `sync_records(id, entity_type, entity_id, operation, payload, status, created_at)`
- `notes_fts` FTS5 virtual table (creation is attempted inside try/catch).
