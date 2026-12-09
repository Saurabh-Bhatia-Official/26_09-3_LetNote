# 13. Technical Handover Document

## 13.1 Delivered source
Original Flutter project preserved under `frontend/`. The original `features.md`, platform folders, assets, tests, packaging scripts and GitHub Actions workflow are retained.

## 13.2 Key code locations
| Area | Location |
|---|---|
| App entry point | `frontend/lib/main.dart` |
| SQLite initialization/schema | `frontend/lib/data/datasources/database_helper.dart` |
| Encryption utility | `frontend/lib/core/crypto/encryption_service.dart` |
| Domain entities | `frontend/lib/domain/entities/` |
| Repository contracts | `frontend/lib/domain/repositories/` |
| Repository implementations | `frontend/lib/data/repositories/` |
| Riverpod providers | `frontend/lib/presentation/providers/` |
| Screens/widgets | `frontend/lib/presentation/` |
| Tests | `frontend/test/` |
| CI packaging | `frontend/.github/workflows/build_and_release.yml` |

## 13.3 Backend handover status
`backend/` contains a starter Maven project and package layout only. It requires implementation, security review, database migrations, tests and deployment automation.

## 13.4 Handover checklist
- Confirm repository access and branch protection.
- Share development environment and dependency versions.
- Store signing keys/secrets in approved secret manager.
- Review schema and migration ownership.
- Run tests and record results.
- Review security findings and remediation plan.
- Confirm backup/restore runbook and escalation contacts.
- Obtain product owner acceptance before production release.

## 13.5 Outstanding decisions
E2EE vs server-readable data; account/device lifecycle; sync conflict policy; server hosting; PostgreSQL retention; attachment storage; RPO/RTO; release signing; privacy policy.
