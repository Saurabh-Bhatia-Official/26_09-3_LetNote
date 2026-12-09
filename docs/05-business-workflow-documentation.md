# 5. Business Workflow Documentation

## 5.1 Create and edit a note (current local workflow)
1. User opens the note workspace and selects a note type.
2. Editor captures title and body.
3. Existing app uses Riverpod providers to coordinate UI state and repository operations.
4. Repository implementation persists note data through the SQLite database helper.
5. The notes list/dashboard can refresh from provider state.

The feature specification describes a 1,500 ms debounced auto-save target; confirm the exact implementation in the current editor before treating the timing as a guaranteed SLA.

## 5.2 Organize content
- Create Book Groups and nested Books/folders.
- Place notes into folders.
- Assign color-coded tags and filter by folder/tag/type.
- Use pinned, favorite, archived and trash states.

## 5.3 Search
User enters a query; search provider updates query/filter state; repository performs local search. The database helper attempts to create `notes_fts`. Validate triggers/index refresh and platform support before promising search coverage/performance.

## 5.4 Protect a note
User configures an app PIN and can lock a note. Security provider calls security repository and encryption utility. The existing implementation should be security-reviewed before production use (see security document).

## 5.5 Backup/export and restore
User initiates backup/export through backup UI/repository. The feature specification describes encrypted `.letnote` bundle and Markdown/Text/JSON export. Validate the actual implementation and restore behavior with real backup fixtures before release.

## 5.6 Online sync workflow (future)
Local change → outbox record → connectivity check → authenticated push → server validation/version check → acknowledgement → pull remote changes → local transaction → update checkpoint. Conflict must be surfaced or resolved by an explicit policy.
