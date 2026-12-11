# Local backup, recovery and rollback guide

## Backup
1. Use the in-app backup/export tools where available.
2. Close LetNote before copying the raw database file.
3. Copy `LetNote/letnote.db` and the `LetNote/Attachments/` directory from the app documents directory.
4. Store the backup in a private location.

## Restore
1. Close LetNote.
2. Preserve a copy of the current database and attachments.
3. Restore the backed-up database and matching attachment directory to the app documents directory.
4. Reopen LetNote and verify notes, folders and attachments.

## Rollback
Install a compatible earlier application build only after backing up data. Database schema changes may not be reversible by an older build. Never clear app storage or uninstall the app before exporting data if the data must be retained.
