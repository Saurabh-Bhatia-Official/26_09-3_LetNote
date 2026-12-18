# LetNote Backend Data Model

## Scope
The optional Spring API provides authenticated remote storage and future sync workflows. The README describes user-scoped resource storage, JWT authentication, Flyway migrations, and H2/PostgreSQL profiles.

## Conceptual entities
The exact server schema is defined by the active Flyway SQL migrations, not by this conceptual list.
- User/account: identity, password hash, status, timestamps.
- Resource: user-owned remote resource payload and metadata.
- Audit/security event: only where implemented and required.
- Subscription/entitlement: only if a real billing and entitlement module is present.

## Required invariants
- Every user-owned resource must be scoped to the authenticated principal.
- A user must not read, update, or delete another user's resource by changing an identifier.
- Passwords must never be stored in plaintext.
- Secrets must be environment-configured and excluded from source control.
- Server migrations must be forward-only after release; do not edit applied migrations.

## Database profiles
The supplied README identifies H2 file storage as the default profile and PostgreSQL as an optional profile. Confirm the active profile and schema before deployment.
