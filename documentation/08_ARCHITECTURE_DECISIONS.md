# LetNote Architecture Decision Records

## ADR-001: Offline-first local database
**Decision:** SQLite is the primary source of truth for core app data.  
**Reason:** Notes must remain usable without internet and must not depend on server uptime.  
**Consequence:** Any remote sync is optional and must handle retries, conflicts, and user consent.

## ADR-002: Flutter client
**Decision:** Use Flutter for the application UI.  
**Reason:** Shared UI implementation across supported device classes.  
**Consequence:** Platform-specific file, notification, and storage behavior still requires separate testing.

## ADR-003: Riverpod state management
**Decision:** Use Riverpod for state and dependency wiring.  
**Consequence:** Providers should delegate persistence to repositories rather than embedding SQL in widgets.

## ADR-004: Optional Spring Boot API
**Decision:** Include a Java 21 / Spring Boot API for authenticated remote storage and future sync workflows.  
**Consequence:** API availability must not block local app usage.

## ADR-005: Additive local migrations
**Decision:** Preserve user data with additive SQLite migrations.  
**Consequence:** Destructive schema changes require a documented export/backup and a tested migration plan.
