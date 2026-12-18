# LetNote Logging and Troubleshooting

## Logging
- Log technical events, not private note bodies.
- Include operation context and correlation IDs where useful.
- Redact credentials, JWTs, and personal data.
- Separate user-facing errors from diagnostic details.

## Common development issues
### Flutter dependencies
Run `flutter pub get` from `frontend/`. If dependency resolution fails, inspect `pubspec.yaml` and the installed Flutter/Dart versions. A lockfile should normally be generated and committed for reproducible application builds.

### Analyzer or tests fail
Run `flutter analyze` and `flutter test`; fix the first root error and rerun. Do not suppress diagnostics without documenting why.

### Backend does not start
Check Java 21, Maven 3.9+, port 8086 availability, active profile, and database configuration. Check `http://localhost:8086/actuator/health` after startup.

### API unavailable
Local SQLite features should remain usable. Confirm the configured `LETNOTE_API_BASE_URL` only if testing account/remote API workflows.

### Data migration concern
Stop repeated attempts, preserve a copy of the database and attachments, capture logs, and test the migration on a copy before retrying.
