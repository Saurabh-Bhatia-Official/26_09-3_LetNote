
# LetNote Backend

## Overview

LetNote backend is based on Java 21 and Spring Boot. It is designed to provide REST APIs, authentication, authorization, database persistence, audit logging and synchronization functionality.

The Flutter frontend is designed to support offline-first functionality and must continue working when networking is disabled.

## Technology Stack

- Java 21
- Spring Boot
- Spring Security
- PostgreSQL
- JWT Authentication
- Maven
- Flyway Database Migration

## Backend Architecture

Flutter Client → HTTPS REST API → Spring Security → Controller → Service → Repository → PostgreSQL.

## Project Structure

The backend is organized into the following modules:

- `config/`: Application configuration and environment profiles.
- `common/`: API responses, validation and exception handling.
- `security/`: Authentication, JWT lifecycle and authorization.
- `modules/auth/`: Registration and login functionality.
- `modules/users/`: User management.
- `modules/notes/`: Notes management.
- `modules/folders/`: Folder management.
- `modules/tags/`: Tag management.
- `modules/attachments/`: Attachment management.
- `modules/versions/`: Note version history.
- `modules/settings/`: User settings.
- `sync/`: Push/pull synchronization, idempotency and conflict handling.
- `audit/`: Security and administrative audit events.
- `src/main/resources/db/migration/`: Flyway database migrations.
- `src/test/`: Backend unit and integration tests.

## Implementation Status

The backend directory contains the prepared Spring Boot project structure and is intended for the online service layer.

Backend APIs, database connectivity, authentication, synchronization and other features should only be considered implemented after their actual code and tests are completed.

## Setup Requirements

1. Install JDK 21.
2. Install Maven.
3. Install and configure PostgreSQL.
4. Configure environment variables:

   - `DB_URL`
   - `DB_USERNAME`
   - `DB_PASSWORD`
   - `JWT_SECRET`

5. Configure database migrations using Flyway.
6. Implement and test the required backend modules.

## Run Backend

After the Spring Boot Maven project is configured:

```bash
mvn test
mvn spring-boot:run
```

Refer to `run.md` for project-specific execution instructions.

## Future Implementation Sequence

1. Configure the Spring Boot Maven project and dependencies.
2. Implement registration and login APIs.
3. Implement JWT authentication and authorization.
4. Implement user ownership and access control.
5. Implement notes, folders, tags and attachments APIs.
6. Configure PostgreSQL and Flyway migrations.
7. Implement synchronization and conflict resolution.
8. Add unit and integration tests.
9. Integrate frontend APIs.

## Security Guidelines

- Never commit database passwords.
- Never commit JWT secrets or production encryption keys.
- Use environment variables for sensitive configuration.
- Never connect the Flutter application directly to PostgreSQL.
- All database access must happen through secured backend APIs.

## Development Guidelines

The frontend and backend are maintained as separate modules.

The Flutter application should retain its offline-first functionality while backend integration is developed independently.
