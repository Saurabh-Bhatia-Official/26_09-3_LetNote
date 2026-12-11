# Project sign-off checklist — LetNote offline edition

This checklist records the intended acceptance criteria. Each item should be checked by the project owner after running the application on the target platforms.

- [ ] Fresh launch opens the local account creation screen without contacting a server.
- [ ] Username registration and login work with valid and invalid credentials.
- [ ] Session restoration and logout work.
- [ ] Notes can be created, edited, searched, pinned, favourited, archived, trashed and restored.
- [ ] Folders, tags, checklists and version history work.
- [ ] Local attachments and backup/export workflows work.
- [ ] Dashboard metrics and note-type infographic reflect local data.
- [ ] Existing database content survives the schema upgrade.
- [ ] `flutter analyze` completes without errors.
- [ ] `flutter test` passes.
- [ ] Release build is tested on each supported target platform.

No backend or PostgreSQL sign-off is applicable to this local-only edition.
