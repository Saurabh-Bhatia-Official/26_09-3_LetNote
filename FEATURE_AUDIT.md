# LetNote 35-feature audit

Status is based on implemented user flows, not only tables or API resources.

| # | Feature | Status | Remaining work / qualification |
|---:|---|---|---|
| 1 | Dashboard | Implemented | — |
| 2 | Workspaces | Partial | Personal/Study/Work filter notes, tasks, and focus history; custom workspace creation and independent workspace navigation remain. |
| 3 | Collapsible sidebar | Implemented | — |
| 4 | Pages and subpages | Partial | Folder hierarchy exists; nested note page create/move/reorder UI is incomplete. |
| 5 | Favorites | Implemented | — |
| 6 | Recent activity | Implemented with qualification | Note opens and edits are recorded locally and shown on the dashboard; task/activity events are not included. |
| 7 | Tags and categories | Implemented | Sidebar tag list supports create, rename, and delete (rename/delete via the row menu). |
| 8 | Trash | Implemented with qualification | Restore and 30-day cleanup exist; cross-platform cleanup/restore QA remains. |
| 9 | Rich text formatting | Partial | Markdown bold/italic/headings/lists; underline, text color, and highlight editing are incomplete. |
| 10 | Block editor | Implemented with qualification | Add, delete, reorder, checklist, code, and table blocks autosave through Markdown; separate `page_blocks` storage is not the editor source of truth. |
| 11 | Nested checklists | Implemented with qualification | Checklist rows support persisted indentation/outdent up to eight levels; parent/child completion semantics are not modeled. |
| 12 | Code editor | Partial | Language selection and copy work; syntax highlighting is not implemented. |
| 13 | Editable tables | Implemented with qualification | Markdown table cells, rows, and columns can be edited/added/deleted; rich cell formatting is not supported. |
| 14 | Slash commands | Implemented with qualification | Type a recognized command such as `/h1`, `/todo`, `/code`, or `/table` in a paragraph and press Enter; no live completion palette. |
| 15 | Autosave and history | Implemented | — |
| 16 | Task manager | Implemented | Tasks support create, edit (title, description, due date, priority), delete with confirmation, completion, and four priority levels (Low/Medium/High/Urgent) with color-coded icons. Persistence lives in `TaskRepository`. |
| 17 | Subtasks | Implemented | One subtask level with completion propagation in both directions (parent completes children; parent auto-completes only when all children are done), progress count per parent, and per-subtask edit/delete. Arbitrary-depth nesting is not supported. |
| 18 | Calendar | Implemented with qualification | Month grid, selected-day task/event agenda, today navigation, and event create/delete; recurring/editable events are absent. |
| 19 | Daily planner | Implemented with qualification | Day navigation, time blocks, and persisted drag reordering; duration/end-time editing and task linking remain. |
| 20 | Habit tracker | Implemented | Daily status, streak count, and month history calendar. |
| 21 | Goals | Implemented | — |
| 22 | Pomodoro | Implemented | 25/5 timer and persisted history. |
| 23 | Database manager | Implemented with qualification | A Personal database is created automatically when missing and opened first; local database/property/row CRUD supports text, number, date, and checkbox types; relation/rollup and delete/rename management remain. |
| 24 | Table view | Implemented with qualification | Editable rows, property sorting, and filtering; numeric sorting supported. |
| 25 | List and gallery views | Implemented with qualification | Switchable local views; gallery uses the first property as its card heading. |
| 26 | Templates | Implemented with qualification | Built-in note templates create prefilled notes; user-authored templates are not supported. |
| 27 | Global search | Implemented | Local content search with FTS fallback. |
| 28 | Light/dark theme | Implemented | System, light, and dark selections persist locally. |
| 29 | Customization | Implemented with qualification | Accent colors and 80–130% text scale persist; font families and per-screen styling are absent. |
| 30 | Responsive UI | Implemented with qualification | Adaptive layouts exist; device/accessibility QA is outstanding. |
| 31 | Offline mode | Implemented | SQLite remains primary and usable without a cloud account. |
| 32 | Attachments | Partial | Metadata/storage support exists; complete editor attach/open/share UX and file binary transfer in automatic server sync remain. |
| 33 | PDF export | Implemented with qualification | Paginated A4 PDF download includes headings, inline bold/italic/code, lists, quotes, code fences, and basic Markdown tables; built-in PDF fonts have limited Unicode coverage and advanced Markdown extensions are not rendered. |
| 34 | Markdown import/export | Implemented with qualification | `.md`/`.markdown` import and `.md` export work; non-Markdown formatting is not preserved. |
| 35 | Settings and security | Partial | PIN/encryption and backup flows exist; restore/settings/security failure-path QA and complete app-lock coverage remain. |

## Backend and validation

- The Spring Boot API provides account auth, JWT, generic user-scoped resource CRUD, revisions, and a change-feed endpoint. Builds configured with `LETNOTE_API_BASE_URL` authenticate to Spring and automatically migrate/sync allowlisted SQLite rows to PostgreSQL on startup, app resume, and a timer. Device-local security settings and attachment binaries are excluded; conflicts keep local content and retry using the newest server revision. The generic API is not a separate domain implementation for every feature.
- Flask was not added: the project already contains Spring Boot, and the requested app remains SQLite-first/offline-first.
- Free/Pro plan state is a real, persisted setting (`planProvider`, stored in secure storage) surfaced in Settings and the Free vs Pro comparison screen; the selector works for both real accounts and the offline demo. Module-level gating is driven by `FeatureCatalog`; billing/payment integration is intentionally not connected.
- Flutter tests: 26 passing. Adds `TaskRepository` coverage (create, edit priorities/due date, two-way parent/child completion roll-up, cascade delete, workspace filtering) to the PDF-text-extraction, editor table, slash-command, nested checklist, workspace serialization, and PDF generation checks.
- Dart analysis: full-project `flutter analyze` reports no issues.
- PDF import uses a built-in Dart parser instead of native PDFium, so it builds and runs on web and Windows without a C toolchain or downloaded binaries.
- Spring Maven tests, platform builds, and real-device attachment/security/responsive tests remain unrun.
