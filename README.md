
# LetNote

LetNote is an offline-first notes application built with Flutter, Riverpod and SQLite.

## Project Overview

LetNote provides a local-first note-taking and knowledge management experience with a Flutter frontend and a Spring Boot backend module.

## Project Structure

- `frontend/`: Flutter application, local SQLite data layer, screens and tests.
- `backend/`: Spring Boot backend application and related modules.
- `docs/`: Architecture, database, deployment and implementation documentation.
- `.github/workflows/`: GitHub Actions CI/CD workflows.

## Key Features

- Offline-first note-taking.
- Local SQLite database.
- Dark and light theme support.
- Dashboard and authentication screens.
- Note and folder management.
- Search and note organization.
- Flutter-based cross-platform application.

## Technology Stack

| Component | Technology |
|---|---|
| Frontend | Flutter |
| Programming Language | Dart |
| State Management | Riverpod |
| Local Database | SQLite |
| Backend | Java, Spring Boot |
| Database (Backend) | As configured in backend |
| Version Control | Git and GitHub |

## Getting Started

### Frontend Setup

Navigate to the frontend directory:

```bash
cd frontend
flutter pub get
flutter run
```

### Backend Setup

Navigate to the backend directory:

```bash
cd backend
```

Refer to `backend/run.md` for backend configuration and execution instructions.

## Project Documentation

- [Frontend Documentation](frontend/README.md)
- [Backend Documentation](backend/README.md)
- [Backend Run Instructions](backend/run.md)
- [Project Features](features.md)
- [Architecture Documentation](docs/architecture/)
- [Database Documentation](docs/database/)

## Development

The frontend and backend are maintained as separate modules.

Frontend development focuses on the Flutter application, while backend development focuses on Spring Boot APIs, authentication, business logic and database connectivity.

## Contribution

All development work should be committed to the respective working branches before being merged into the main project branch.
