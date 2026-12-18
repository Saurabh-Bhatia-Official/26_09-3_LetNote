# LetNote Technical Design

## Client
- Framework: Flutter.
- State management: Riverpod.
- Local database: SQLite.
- Local-first repositories: feature repositories should expose asynchronous operations and map database errors into domain-level results.
- API transport: optional client configured through `LETNOTE_API_BASE_URL`.

## Backend
- Runtime: Java 21.
- Framework: Spring Boot.
- Build: Maven.
- Persistence: Spring Data JPA as applicable to the backend implementation.
- Migrations: Flyway.
- Authentication: JWT-based authentication is described by the supplied project README.
- Default profile: H2 file database under `backend/data/`.
- PostgreSQL: optional `postgres` profile.

## Layering
Presentation -> Riverpod state/controller -> domain service -> repository interface -> SQLite/API adapter.

Backend: Controller -> service -> repository -> database.

## Engineering constraints
- Avoid direct SQL in widgets.
- Keep database transactions short.
- Use parameterized queries.
- Validate user input at UI and domain boundaries.
- Keep API DTOs separate from local database entities.
- Do not assume local SQLite schema is identical to server schema.
- Add tests for migration from the previous schema version.
