# LetNote Development and Deployment Guide

## Flutter frontend
Requirements: Flutter SDK release bundling Dart SDK 3.12.2 or newer, as stated by the supplied README.

```bash
cd frontend
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8085
```

Optional API URL:
```bash
flutter run -d chrome --web-port=8085 --dart-define=LETNOTE_API_BASE_URL=http://localhost:8086
```

## Spring Boot backend
Requirements: Java 21 and Maven 3.9+.

```bash
cd backend
mvn test
mvn spring-boot:run
```

Health check:
`http://localhost:8086/actuator/health`

## PostgreSQL profile
Configure values from `backend/.env.example` and run with the `postgres` profile. Never commit actual credentials.

## Production checklist
- Configure HTTPS, secrets, database backups, monitoring, and access controls.
- Run migrations in a controlled release process.
- Verify health checks and logs.
- Test frontend build for each supported platform.
- Keep offline functionality operational if the API is down.
