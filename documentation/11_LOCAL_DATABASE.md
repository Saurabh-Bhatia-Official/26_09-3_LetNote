# LetNote Local Database Documentation

## Source of truth
The uploaded README states that local SQLite schema is version 6 and that local data includes notes, folders, tags, attachments, checklist items, versions, settings, and local users. It describes the migration as additive and intended to preserve existing records.

## Data areas
The exact table and column names must be confirmed from the current `frontend` migration/schema source. Conceptual areas include:
- Users and local authentication settings.
- Workspaces and workspace preferences.
- Pages and parent/child relationships.
- Blocks and block ordering.
- Tags and page-tag relationships.
- Favorites and recent activity.
- Tasks, subtasks, habits, goals, focus sessions, and calendar items.
- Attachments and local file references.
- Page revisions and app settings.

## Data integrity
- Use foreign keys where supported and enable them for each SQLite connection.
- Use transactions for multi-record operations.
- Add indexes for common workspace, parent-page, updated-time, and search queries.
- Avoid storing large binary content directly in rows when file storage is more appropriate.
- Ensure deletion/restore behavior does not orphan child records.

## Migration rules
- Increment schema version for changes.
- Never drop or rewrite user data as a shortcut.
- Test upgrades from every supported prior schema.
- Back up before upgrade.
- Validate row counts, foreign keys, and representative records after migration.

## Search
The exact search implementation must be verified. If SQLite FTS is used, document tokenizer, indexed fields, rebuild strategy, and migration behavior.
