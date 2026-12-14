# Start Here — LetNote

## Frontend (offline-first)
1. Install Flutter/Dart versions compatible with `frontend/pubspec.yaml` (Dart `^3.12.2`).
2. Open a terminal in `frontend/`.
3. Run `flutter pub get`.
4. Run `flutter analyze` and `flutter test`.
5. Start with `flutter run -d chrome --web-port=8085` or your target device.
6. On first launch, create a local account. Local sign-in does not require the API.

## Optional Spring API
Requires Java 21 and Maven 3.9+.
```bash
cd backend
mvn test
mvn spring-boot:run
```
The local API uses a persistent H2 file database and listens on port 8086. PostgreSQL and Docker instructions are in `backend/README.md`.

## Optional API client configuration
The Dart transport is in `frontend/lib/core/network/letnote_api_client.dart`. Set the API URL at launch:
```bash
flutter run -d chrome --web-port=8085 --dart-define=LETNOTE_API_BASE_URL=http://localhost:8086
```
This transport is not automatically wired into local authentication or automatic bidirectional sync. Existing SQLite data stays local unless an explicit sync feature calls the API.

## SQLite data
Native platforms store `LetNote/letnote.db` under the application documents directory. Browser builds use the web SQLite/IndexedDB adapter. Make an in-app backup before updating an existing installation. Schema version 6 uses additive table/column creation and preserves existing note records.

## Before production release
Run the Flutter analyzer, all tests and release build on the target platform. Run `mvn test` for the backend. Configure a strong JWT secret, HTTPS, PostgreSQL backups and production CORS origins. The current API is a generic JSON resource store, not a complete automatic sync engine.
