# LetNote Database Migration Guide

## Current documented baseline
The supplied README states that the Flutter SQLite schema has advanced additively to version 6 and that existing notes, folders, tags, attachments, checklist items, versions, settings, and local users are not dropped or rewritten by that migration.

## Procedure
1. Record current app version and database schema version.
2. Ask users to close active editing sessions.
3. Create a verified backup of the database and attachment storage.
4. Apply additive migration in a transaction where possible.
5. Validate schema version, foreign keys, and key record counts.
6. Run repository smoke tests.
7. Keep rollback backup until the release is accepted.

## Rules
- Never delete the database to resolve a migration error.
- Never edit a migration already applied to a released database.
- Add a new migration for each schema change.
- Test fresh install and upgrade paths.
