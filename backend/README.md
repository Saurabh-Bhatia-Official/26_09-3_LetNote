# LetNote Backend (planned scaffold)

This folder is reserved for the online service layer: Java + Spring Boot REST API, PostgreSQL persistence, authentication, authorization, audit logging, and synchronization endpoints.

**Status:** starter structure only. The uploaded source ZIP did not contain a Java backend. No controllers, services, entities, JWT implementation, migrations, or running API are included yet.

## Intended request flow

Flutter client → HTTPS REST API → Spring Security authentication/authorization → controller → service → repository → PostgreSQL.

## Initial setup (after implementation)

1. Install JDK 21 and Maven.
2. Configure PostgreSQL and environment variables (`DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET`).
3. Implement Flyway migrations and API modules before starting the service.
4. Run `mvn test`, then `mvn spring-boot:run`.

Never commit real credentials or production encryption keys.
