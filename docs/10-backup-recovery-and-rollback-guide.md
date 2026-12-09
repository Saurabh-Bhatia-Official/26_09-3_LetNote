# 10. Backup, Recovery and Rollback Guide

## 10.1 Existing local capabilities
The project contains backup-related domain/repository/UI files and an encryption checksum helper. The feature specification describes encrypted `.letnote` export and Markdown/Text/JSON export. Validate implementation details and restore compatibility before relying on them operationally.

## 10.2 Backup policy (recommended)
- Local user-initiated encrypted export before major upgrades.
- Server-side PostgreSQL automated backups after backend launch: daily full + point-in-time recovery/WAL retention according to approved RPO/RTO.
- Encrypt backups; restrict access; log restore operations; test restoration regularly.
- Maintain versioned backup manifests and checksums.

## 10.3 Recovery procedure
1. Identify incident and affected environment/data range.
2. Stop destructive writes or isolate affected service.
3. Preserve logs and current database snapshot.
4. Restore backup into isolated recovery environment.
5. Validate schema, counts, checksums, ownership and sample records.
6. Obtain approval before production cutover.
7. Reconcile changes created after backup using sync cursors/idempotency records.
8. Document incident and recovery outcome.

## 10.4 Application rollback
Keep previous signed frontend packages and release metadata. Roll back application binaries only when database compatibility is preserved. Use expand/contract database migrations; do not assume a schema rollback is safe after data writes. Prefer forward-fix for destructive schema changes.

## 10.5 Required operational targets
Set RPO, RTO, retention, backup frequency, encryption key escrow/recovery, restore test cadence and ownership with the product owner. Values are intentionally not invented here.
