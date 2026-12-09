# Local business workflow

1. The user creates a profile on the device with a username and password.
2. The app derives and stores a salted password hash in SQLite.
3. The user logs in locally; no remote authentication request is made.
4. The user creates and edits notes. Repository operations commit changes to SQLite.
5. Dashboard metrics and search read the local database.
6. Logout clears the session but does not delete local notes.
