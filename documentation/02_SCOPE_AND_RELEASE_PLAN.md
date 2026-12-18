# LetNote Scope and Release Plan

## Release principles
- Preserve the existing application and user data.
- Do not replace working features with mock screens.
- Implement features in small vertical slices: UI, state, repository, SQLite/API, tests.
- Keep Free offline functionality independent of subscription or server availability.
- Treat the 50-module checklist as planned scope, not an implementation report.

## Suggested phases
1. **Baseline**: inventory source tree, SDKs, dependencies, current build/test results, and database version.
2. **Core workspace**: dashboard, workspaces, sidebar, pages, favorites, activity, tags, trash.
3. **Editor**: rich text, blocks, checklist, code, tables, slash commands, autosave/history.
4. **Productivity**: tasks, subtasks, calendar, daily planner, habits, goals, focus timer.
5. **Structured data**: database manager, table/list/gallery views, filtering, templates, search.
6. **Polish and offline**: themes, customization, responsive layouts, attachments, export, settings/security.
7. **Pro capabilities**: advanced blocks, knowledge graph, history, database views/automation, analytics, planning, reminders, exports, optional sync/collaboration.
8. **Release hardening**: migration tests, regression tests, accessibility, performance, backup/restore, deployment and sign-off.

## Definition of done
A module is complete when:
- User flows work end to end.
- Data persists after restart.
- Offline behavior is correct where promised.
- Validation and empty/error/loading states are implemented.
- No duplicate or orphaned records are introduced.
- Analyzer, unit/widget/integration tests and target builds pass.
- Acceptance criteria are demonstrated and documented.

## Release stages
- **V1.0**: complete and stabilize the 35 Free modules.
- **V1.5**: introduce the 15 Pro modules and enforce plan entitlements.
- **V2.0**: optional cloud sync and collaboration, only after conflict handling, security, and operational readiness are complete.
