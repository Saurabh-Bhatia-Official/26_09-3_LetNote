# LetNote Test Strategy

## Test levels
- Unit: domain logic, validators, formatters, task/habit calculations.
- Repository: SQLite CRUD, transactions, filtering, ordering, soft delete/restore.
- Migration: upgrade from supported prior schema versions with data preservation.
- Widget: loading, empty, success, validation, error, and responsive states.
- Integration: create/edit/reopen pages, tasks, calendar, attachments, export, settings.
- Backend: controller/service/repository tests, authentication, authorization, migrations.
- End-to-end: complete workflows on each supported target platform.

## Offline test suite
Disable network access and verify create/edit/search/favorite/trash/restore/export and other promised local functions.

## Data integrity
Test duplicate actions, interrupted saves, invalid parent relationships, orphan cleanup, and app restart persistence.

## Release gate
No module is marked Verified without repeatable test evidence and platform coverage.
