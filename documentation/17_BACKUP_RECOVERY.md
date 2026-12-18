# LetNote Backup, Recovery, and Rollback

## Backup
- Back up the SQLite database and any associated attachment directory together.
- Use a consistent snapshot or close/flush the database before copying.
- Store backups in a user-selected secure location.
- Do not upload backups unless the user explicitly enables a supported remote backup feature.
- Record backup timestamp, app/schema version, and integrity result.

## Restore
1. Verify the backup file and expected format.
2. Preserve the current database as a pre-restore backup.
3. Restore into a temporary location.
4. Run integrity checks and schema migration.
5. Confirm attachment references resolve.
6. Replace the active data only after validation.
7. Show a clear result and recovery path.

## Rollback
Never delete the only copy of the user's data. If an app upgrade fails, preserve the original database and provide a documented recovery route.
