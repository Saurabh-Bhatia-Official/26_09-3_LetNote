# LetNote Feature Acceptance Matrix

## How to use
Set status only after inspecting the corresponding source and running acceptance tests. The uploaded checklist establishes requirements; the README establishes selected architecture facts. Neither proves all features are complete.

| Module range | Acceptance evidence required |
|---|---|
| 01–08 | Dashboard widgets; workspace isolation; sidebar navigation; nested page CRUD/reorder; favorites; activity events; tag filtering; trash/restore and 30-day cleanup. |
| 09–15 | Rich text formatting; persistent block CRUD/reorder; nested checklist state; code block copy/language; editable table; slash command insertion; autosave and undo/redo. |
| 16–22 | Task CRUD/status/due date/priority; subtask hierarchy/progress; calendar date navigation; daily time blocks; habit completion/streak; goal progress/targets; configurable focus timer and persisted history. |
| 23–29 | Database/property CRUD; table sorting/filtering; list/gallery rendering; template creation/application; offline full-text search; theme persistence; customization persistence. |
| 30–35 | Responsive layouts at target breakpoints; offline tests with network disabled; attachment lifecycle; valid PDF export; Markdown round trip; PIN/app lock and backup/restore. |
| 36–38 | Pro entitlement checks; advanced organization; workspace-specific cover/icon/color/layout persistence. |
| 39–45 | Reusable/synced blocks; graph navigation; revision restore/compare; Kanban/calendar/timeline views; automation triggers; grouped/saved filters; analytics correctness. |
| 46–50 | Weekly/Eisenhower planning; recurring task scheduling and reminders; bulk exports; secure sync/collaboration; advanced theme/font/dashboard preferences. |

## Status values
- Not started
- In progress
- Implemented, not verified
- Verified
- Blocked
- Deferred

## Evidence fields to record per module
Module ID, source file(s), database migration, test case IDs, platform(s), test result, known limitations, reviewer, verification date.
