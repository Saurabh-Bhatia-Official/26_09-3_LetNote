# LetNote - Local run guide

## Requirements

- Flutter SDK compatible with Dart 3.12.2 or newer
- Chrome (for web) or Windows desktop tooling
- Internet access for the first package download only

## First-time setup for Chrome

Open PowerShell in `frontend/` and run:

```powershell
flutter clean
flutter pub get
dart run sqflite_common_ffi_web:setup
flutter analyze
flutter test
flutter run -d chrome
```

The `sqflite_common_ffi_web:setup` command is a one-time web asset setup. It creates
`web/sqlite3.wasm` and `web/sqflite_sw.js`, which are required for SQLite in Chrome.
Do not delete those generated files after setup.

## Windows desktop

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

If Windows reports that symbolic links are disabled, enable Windows Developer Mode
once in Windows Settings, then reopen the terminal.

## Local data

- Android/iOS/Windows/macOS/Linux: SQLite database in the app's application documents.
- Chrome: SQLite WebAssembly database persisted by the web adapter in browser storage
  (IndexedDB).
- The app does not require PostgreSQL, a remote server, or an internet connection
  after dependencies and web runtime assets are available.

## Notes

The web SQLite adapter is experimental upstream. Browser storage can be cleared by
the browser's site-data controls; export a backup before clearing browser data.
