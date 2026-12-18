# LetNote Release Checklist

## Product
- [ ] 35 Free modules verified against acceptance matrix.
- [ ] Pro entitlement and graceful expiry behavior tested.
- [ ] No mock buttons or misleading success states.
- [ ] Help, privacy, and terms match the release behavior.

## Engineering
- [ ] `flutter pub get` succeeds.
- [ ] `flutter analyze` succeeds or documented exceptions are approved.
- [ ] `flutter test` succeeds.
- [ ] Backend `mvn test` succeeds.
- [ ] Supported platform builds succeed.
- [ ] SQLite migration and rollback rehearsed on copied data.
- [ ] No secrets committed.

## Quality
- [ ] Offline test suite passes.
- [ ] Accessibility and responsive checks pass.
- [ ] Performance tested with realistic page and task counts.
- [ ] Backup and restore verified.
- [ ] Regression suite passes.

## Operations
- [ ] Production environment and HTTPS configured.
- [ ] Database backup and monitoring configured.
- [ ] Incident and rollback contacts documented.
- [ ] Release notes and version number prepared.
