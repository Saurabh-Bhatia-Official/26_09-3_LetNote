# Local installation and deployment guide

## Requirements
- Flutter SDK compatible with `frontend/pubspec.yaml`.
- Android Studio and Android SDK for Android, Xcode for iOS, or the matching desktop toolchain.

## Development run

```bash
cd frontend
flutter pub get
flutter analyze
flutter test
flutter run
```

No API server, PostgreSQL, Maven, Docker, or internet connection is required at runtime. Package resolution may require internet the first time unless dependencies are already cached.

## Release builds
Use the relevant Flutter release command for the target platform, for example `flutter build apk --release` for Android or `flutter build windows --release` for Windows. Sign releases using the platform's normal signing process.

## Data location
SQLite and attachment files live in the application's documents directory under `LetNote/`. Back up user data before replacing an installation or moving to another device.
