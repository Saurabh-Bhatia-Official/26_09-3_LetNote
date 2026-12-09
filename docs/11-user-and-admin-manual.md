# 11. User and Admin Manual

## 11.1 User guide (existing frontend)
- Launch LetNote and open the notes workspace.
- Create a note using one of the documented note templates: Standard, Checklist, To-Do, Meeting, Quick Note, Idea, Journal, Study, Project or Code.
- Organize notes using Book Groups/Books (folders), tags and filters.
- Use the editor toolbar for supported Markdown formatting and preview.
- Search notes using the search screen and available filters.
- Pin, favorite, archive or move notes to trash as appropriate.
- Use version history to inspect and restore saved snapshots where available.
- Configure PIN/security options from settings; keep PIN private.
- Use backup/export controls and verify the exported file before deleting local data.

## 11.2 Data deletion warning
The feature specification describes a Danger Zone flow requiring the literal `DELETE` confirmation and PIN challenge. Permanent deletion is destructive. Export and verify a backup first.

## 11.3 Administrator guide (future backend)
No admin console or backend administration functions were found in the uploaded source. Once implemented, admins should manage service health, accounts, device sessions, role assignments, rate limits, backup status and audit logs. Admin access to note content should be denied by default and require a documented break-glass policy.

## 11.4 Support troubleshooting
For local issues, capture app version, OS, reproduction steps and non-sensitive logs. Never send PINs, access tokens or private note content to support. For data loss, stop writing to the affected storage before attempting recovery.
