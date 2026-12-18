# LetNote System Architecture

## 1. Overview
LetNote is offline-first. Flutter is the client, Riverpod manages application state, and SQLite is the primary local persistence layer. A Java 21 / Spring Boot REST API is included as an optional remote service. The API is not required for ordinary local note-taking.

## 2. Logical architecture
```mermaid
flowchart TD
  UI[Flutter UI] --> STATE[Riverpod providers]
  STATE --> DOMAIN[Feature and domain services]
  DOMAIN --> REPO[Repository interfaces]
  REPO --> SQLITE[(Local SQLite)]
  DOMAIN -. optional authenticated requests .-> CLIENT[API client]
  CLIENT --> API[Spring Boot REST API]
  API --> AUTH[JWT authentication]
  API --> SERVICE[User-scoped services]
  SERVICE --> DB[(H2 default / PostgreSQL profile)]
  API --> FLYWAY[Flyway migrations]
```

## 3. Client responsibilities
- Render responsive UI and handle user input.
- Keep core feature behavior available offline.
- Persist notes and supported productivity data locally.
- Use repositories to separate UI state from persistence.
- Call remote API only from explicitly enabled account/sync workflows.

## 4. Backend responsibilities
- Provide authenticated REST endpoints and user-scoped remote resource storage.
- Apply authorization checks to every user-owned resource.
- Use Flyway for server database schema evolution.
- Expose health information for operations.

## 5. Data ownership
Local SQLite remains the source of truth for offline use. The README states the API client does not automatically upload local notes. Do not assume automatic synchronization, conflict resolution, or binary attachment upload exists.

## 6. Failure boundaries
- API unavailable: local notes and offline features continue to work.
- SQLite failure: show a recoverable error and protect existing database files.
- Authentication failure: do not expose another user's data.
- Migration failure: stop safely, preserve the old database, and provide recovery instructions.
