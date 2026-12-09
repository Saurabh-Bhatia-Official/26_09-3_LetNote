# 9. Production Deployment Guide

## 9.1 Current deployment assets
The existing frontend repository includes `.github/workflows/build_and_release.yml` and packaging scripts for Windows, macOS, iOS, Android and Linux. The workflow builds frontend packages; no backend deployment pipeline or production server configuration was present.

## 9.2 Frontend release
1. Review version/build number in `frontend/pubspec.yaml`.
2. Run `flutter pub get`, `flutter analyze`, and `flutter test`.
3. Build each supported target on its supported runner.
4. Sign release packages with managed secrets; never commit signing files.
5. Test installation, upgrade and uninstall on clean devices.
6. Publish checksums, release notes and artifacts.

## 9.3 Proposed backend production topology
Internet → managed load balancer/WAF → Spring Boot API instances → private PostgreSQL subnet. Use managed secrets, TLS certificates, health/readiness checks, centralized logs/metrics, database backups, migrations and restricted network access. Add object storage for attachments only after the storage and encryption design is approved.

## 9.4 Backend deployment checklist
- Provision supported JDK/runtime and PostgreSQL version.
- Configure DB credentials and JWT/signing secrets via secret manager.
- Apply reviewed Flyway migrations.
- Configure CORS allowlist, rate limits, request size limits and TLS.
- Run smoke tests and verify auth/ownership boundaries.
- Configure alerts, dashboards, backups and rollback plan.

## 9.5 Environment separation
Keep development, staging and production databases, keys, OAuth credentials and app identifiers separate. Do not use production user data in test environments.

**Status:** Backend production deployment is a future procedure; it cannot be executed until backend implementation and infrastructure exist.
