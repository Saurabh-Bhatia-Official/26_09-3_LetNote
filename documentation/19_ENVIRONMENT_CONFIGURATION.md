# LetNote Environment Configuration

## Frontend
- `LETNOTE_API_BASE_URL`: optional API base URL supplied at Flutter run/build time.
- If omitted, core local functionality must continue to work.
- Do not embed production credentials or private keys in Flutter assets or source.

## Backend
- Use environment variables or a protected deployment secret store for database credentials, JWT secrets, and external service credentials.
- H2 file database is the documented default profile.
- PostgreSQL is enabled through the `postgres` profile.
- Keep `.env` files out of version control; commit only safe `.env.example` templates.

## Configuration validation
Fail fast with a clear message for missing required backend configuration. Do not fail the local-only client because optional API configuration is absent.
