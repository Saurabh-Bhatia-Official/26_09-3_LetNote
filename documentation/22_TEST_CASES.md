# LetNote Core Test Cases

| ID | Scenario | Expected result |
|---|---|---|
| LN-001 | Launch with network disabled | Dashboard opens from local data. |
| LN-002 | Create a workspace | Workspace persists after restart. |
| LN-003 | Create nested page | Parent-child relationship is retained. |
| LN-004 | Move a page | Page and descendants remain accessible in the destination. |
| LN-005 | Favorite/unfavorite page | Favorite state updates and persists. |
| LN-006 | Add/remove tag | Tag assignment and filtering are correct. |
| LN-007 | Trash and restore page | Page is recoverable with content intact. |
| LN-008 | Edit page and wait for autosave | Saved state is visible and content survives restart. |
| LN-009 | Reorder blocks | Block order persists after reopening. |
| LN-010 | Create task with due date | Task appears in task list and relevant calendar date. |
| LN-011 | Complete all subtasks | Parent completion follows the defined rule. |
| LN-012 | Complete habit for a day | Completion and streak calculation are correct. |
| LN-013 | Run focus session | Session is recorded in focus history. |
| LN-014 | Export page to PDF | File is created, opens, and contains expected content. |
| LN-015 | Import/export Markdown | Supported content round-trips with documented limitations. |
| LN-016 | Upgrade local schema | Existing notes, folders, tags, attachments, checklist items, versions, settings, and local users remain intact. |
| LN-017 | API unavailable | Local-only workflows remain functional. |
| LN-018 | User A requests User B resource | API denies access. |
| LN-019 | Restore from backup | Database and attachments are consistent. |
| LN-020 | Expired Pro entitlement | Local content remains accessible; Pro-only actions are gated. |
