# LetNote Run Guide

## Prerequisites
- Flutter SDK compatible with `frontend/pubspec.yaml` (`environment: sdk: ^3.12.2`).
- Dart SDK supplied by the compatible Flutter installation.
- Platform-specific toolchains for the target (Android Studio/SDK, Xcode for Apple platforms, Visual Studio for Windows desktop, or Linux desktop build dependencies).

## Run the existing frontend
```bash
cd frontend
flutter --version
flutter pub get
flutter test
flutter run
```

Choose a device with `flutter devices`; run `flutter run -d <device-id>` when multiple devices are available.

## Static checks
```bash
cd frontend
flutter analyze
flutter test
```

## Build examples
```bash
cd frontend
flutter build apk --release
flutter build appbundle --release
flutter build windows --release
flutter build macos --release
flutter build linux --release
```

The repository also contains packaging scripts under `frontend/packaging/` and its existing GitHub Actions workflow under `frontend/.github/workflows/`.

## Backend scaffold status
The backend folder is a starter scaffold only. It is not yet a working API. After implementing controllers, security, migrations and tests, use JDK 21 and Maven:
```bash
cd backend
mvn test
mvn spring-boot:run
```

Configure `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` and later the approved JWT secret through environment variables/secret management. Do not use the placeholder database password in production.
