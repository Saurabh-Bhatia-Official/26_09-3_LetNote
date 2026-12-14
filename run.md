# Run LetNote

## Flutter client
```powershell
cd frontend
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter run -d chrome --web-port=8085 --dart-define=LETNOTE_API_BASE_URL=http://localhost:8086
```
For native run, replace `-d chrome` with the connected target device. The application uses local SQLite and does not require the API for local notes.

## Spring Boot API
Requires Java 21 (Maven Wrapper is included in `backend/`):
```powershell
cd backend
.\mvnw.cmd test
.\mvnw.cmd spring-boot:run
```
On Linux/macOS, use `./mvnw test` and `./mvnw spring-boot:run`.
API health endpoint: `http://localhost:8086/actuator/health`.

For PostgreSQL/Docker, set `POSTGRES_PASSWORD`, `LETNOTE_JWT_SECRET` (at least 32 random bytes) and `LETNOTE_CORS_ORIGINS`, then:
```powershell
cd backend
docker compose up --build -d
```
See `backend/README.md` and `START_HERE.md` for details.
