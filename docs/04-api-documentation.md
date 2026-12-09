# 4. API Documentation (Proposed Contract)

**Status:** No REST API implementation was present in the uploaded source. The endpoints below are a design proposal and must be implemented, versioned and tested before client integration.

Base path: `/api/v1`; transport: HTTPS; content type: `application/json`; authentication: bearer access token after sign-in.

| Method | Endpoint | Purpose |
|---|---|---|
| POST | `/auth/register` | Create account |
| POST | `/auth/login` | Authenticate and issue token pair |
| POST | `/auth/refresh` | Rotate refresh token |
| POST | `/auth/logout` | Revoke current refresh session |
| GET | `/users/me` | Current account profile |
| GET/POST | `/notes` | List/create notes |
| GET/PUT/DELETE | `/notes/{id}` | Read/update/delete one note |
| GET/POST | `/folders` | List/create folders |
| GET/POST | `/tags` | List/create tags |
| GET | `/notes/{id}/versions` | List note versions |
| POST | `/sync/push` | Submit queued client changes |
| GET | `/sync/pull?cursor={cursor}` | Fetch changes after cursor |
| GET | `/sync/status` | Return device sync status |
| POST | `/attachments` | Upload encrypted attachment |

## 4.1 Example request: create note
```json
{
  "id": "client-generated-uuid",
  "title": "Meeting notes",
  "body": "Encrypted payload or plaintext only if the approved security model permits it",
  "noteType": "meeting",
  "folderId": null,
  "clientVersion": 1,
  "updatedAt": "2026-12-09T10:00:00Z"
}
```

## 4.2 Response conventions
Use consistent envelopes with `data`, optional `meta`, and structured `error` (`code`, safe `message`, `traceId`). Suggested statuses: 200 success, 201 created, 204 deleted, 400 validation, 401 unauthenticated, 403 forbidden, 404 missing/not visible, 409 version conflict, 413 payload too large, 429 rate limited, 500 unexpected server error.

## 4.3 Contract requirements
Pagination; stable UUIDs; idempotency key for sync writes; optimistic concurrency (`baseVersion`/ETag); per-user ownership; field validation; upload limits; rate limits; request IDs; OpenAPI specification; no sensitive note content in logs. Do not treat a 404 as a generic network failure.
