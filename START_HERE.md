# Start LetNote Offline Edition

This is the local SQLite-only version. The top-level `backend/` folder is intentionally retained as an empty placeholder. There is no server URL, API login, PostgreSQL setup, or cloud synchronization.

## Run

1. Open the `frontend` folder in Android Studio or VS Code.
2. Run `flutter pub get` once to resolve the Flutter packages.
3. Run `flutter run`.
4. On first launch, choose **Create account** and register with a username and password.
5. On later launches, use that username and password to log in.

The app itself does not need an internet connection after its Flutter dependencies are available locally.

## Database

SQLite file: `LetNote/letnote.db` under the app documents directory.

Attachments: `LetNote/Attachments` under the same documents directory.

The schema is version 4. Existing note data is preserved while legacy server-sync queue tables are removed.

## What changed

- Removed Spring Boot, PostgreSQL migration scripts, server API calls and network sync.
- Changed login to local username/password.
- Removed runtime Google Fonts fetching; the app uses local system fonts.
- Added an animated login/create-account experience.
- Added responsive dashboard cards and animated note-type infographic.
- Kept the existing local notes, folders, tags, checklist, search, trash, archive, favourites, version history and attachment features.

## Important build note

The package was checked for SQLite schema validity and stale API references. Flutter SDK was not available in the build environment, so `flutter analyze`, `flutter test` and platform builds could not be run here. Run those checks locally after `flutter pub get`.
