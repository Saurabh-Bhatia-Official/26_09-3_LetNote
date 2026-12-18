# LetNote API Reference

## Base URL
The Flutter client can be configured with `LETNOTE_API_BASE_URL`. The supplied README gives `http://localhost:8086` as a local example.

## Health
`GET /actuator/health`  
Expected use: operational health check. The README identifies the local API health URL as `http://localhost:8086/actuator/health`.

## Authentication and resource APIs
The README describes JWT authentication and generic user-scoped resource storage. Exact routes, request/response schemas, status codes, and pagination must be taken from the current Spring controller source or generated OpenAPI document. Do not invent endpoints.

## API requirements
- Validate request payloads.
- Return consistent error bodies.
- Enforce authorization at service/repository boundaries.
- Use pagination for collection endpoints.
- Version breaking API changes.
- Document idempotency for retryable writes.
- Do not send local notes automatically merely because a base URL is configured.

## Local development
Run the backend from `backend/` using `mvn spring-boot:run`. See `18_DEPLOYMENT_GUIDE.md`.
