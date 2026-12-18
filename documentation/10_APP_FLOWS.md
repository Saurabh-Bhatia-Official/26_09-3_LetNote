# LetNote Application Flows

## First launch
1. Initialize Flutter bindings and local storage.
2. Open or create the local SQLite database.
3. Run pending additive migrations.
4. Load local settings and workspace state.
5. Show onboarding or dashboard without requiring API connectivity.

## Create and edit a page
1. User selects a workspace and creates a page.
2. UI validates title/content.
3. State/controller calls the page repository.
4. Repository commits the change to SQLite.
5. UI updates only after persistence result is known.
6. Autosave status reflects success or failure.

## Delete and restore
1. Delete marks the page as trashed (soft delete).
2. Trash lists recoverable records.
3. Restore clears the deletion marker and returns the page to its workspace.
4. Permanent cleanup follows the configured retention policy (30 days in the checklist).

## Optional account/API flow
1. User explicitly opens account or sync setup.
2. Client authenticates against configured API.
3. API validates JWT and scopes resources to the authenticated user.
4. No automatic local-note upload should occur unless a separately implemented and consented sync flow is enabled.
