# System architecture — local-only LetNote

## Overview

LetNote is a single-device Flutter application. The presentation layer communicates with Riverpod providers and repository implementations. Repositories read and write directly to the local SQLite database through `DatabaseHelper`. There is no remote service or network synchronization layer.

```mermaid
flowchart TD
  A[Flutter UI] --> B[Riverpod Providers]
  B --> C[Domain Repositories]
  C --> D[SQLite DatabaseHelper]
  D --> E[(letnote.db)]
  C --> F[Local attachment files]
  G[Local Auth] --> D
  G --> H[Secure session storage]
```

## Runtime boundaries
- Authentication and app content stay on the device.
- No HTTP requests or API base URL are configured.
- No backend, PostgreSQL, Spring Boot, Docker or cloud sync is used.
- SQLite is the source of truth for user content.
