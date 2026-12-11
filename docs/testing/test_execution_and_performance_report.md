# Test plan and execution status

## Core manual test cases
1. Fresh install opens local account creation without network access.
2. Registration rejects invalid usernames and passwords shorter than 8 characters.
3. Registration stores a password hash and salt, never the raw password.
4. Login succeeds with the correct username/password and fails with an incorrect password.
5. Relaunch restores the local session.
6. Logout returns to the login screen.
7. Create, edit, delete, restore and search notes while the device is offline.
8. Create folders, tags, checklists and version snapshots.
9. Dashboard counts, animated doughnut infographic and note-type breakdown reflect local SQLite data.
10. Upgrade an older database to schema version 4 without losing notes.

## Automated verification
Run `flutter analyze` and `flutter test` from `frontend/`. The current build environment used to prepare this package does not include the Flutter SDK, so Flutter compilation and automated tests could not be executed here. Do not treat the test plan as evidence that runtime tests have passed.
