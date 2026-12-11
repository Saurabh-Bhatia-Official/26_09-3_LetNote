# LetNote feature set — local edition

## Account and privacy
- Local profile registration and username login.
- Salted password hashing and secure local session storage.
- No server, cloud account, API calls, email login, password reset or biometric authentication.

## Notes and organisation
- Rich-text/Markdown note editing and multiple note types.
- Folders, tags, checklists, attachments metadata and version history.
- Pinned, favourite, archived and trashed notes.
- Full-text search where SQLite FTS5 is available.

## Dashboard and preferences
- Responsive animated note metrics, doughnut infographic, note-type breakdown and recent notes.
- Quick note creation and recent notes.
- Theme, accent colour and local settings.

## Storage
- SQLite database in the app documents directory.
- Local attachment files in the app documents directory.
- Existing data is preserved when the database upgrades to schema version 4; legacy sync queue tables are removed.
