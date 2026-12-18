# LetNote Technical Handover

## Supplied technical baseline
- Flutter + Riverpod frontend.
- Local SQLite persistence, documented schema version 6.
- Optional Java 21 / Spring Boot REST API.
- Maven backend build.
- H2 file database by default; PostgreSQL profile available.
- Flyway migrations.
- Optional API base URL: `LETNOTE_API_BASE_URL`.

## Commands
Frontend:
```bash
cd frontend
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8085
```

Backend:
```bash
cd backend
mvn test
mvn spring-boot:run
```

## Handover items
- Source repository URL and commit hash.
- Flutter/Dart, Java, and Maven versions.
- Environment variable inventory (names only; never include secret values).
- Database schema/migration status.
- Build/test logs.
- Outstanding defects and feature verification matrix.
- Backup location and restore test evidence.
- Deployment ownership and support contacts.

## Important
The README describes the API as optional. Keep SQLite usable independently of backend availability. Do not claim all 50 modules are complete without an audit.
