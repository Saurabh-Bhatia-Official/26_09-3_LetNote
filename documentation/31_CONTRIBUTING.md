# LetNote Contribution Guide

## Workflow
1. Create a focused feature or bug-fix branch.
2. Inspect existing behavior and tests before editing.
3. Keep changes scoped and preserve user data.
4. Add/update tests and documentation.
5. Run Flutter analyzer/tests and backend tests when relevant.
6. Submit a pull request with summary, screenshots where useful, migration notes, and test evidence.

## Coding practices
- Keep widgets focused on presentation.
- Use Riverpod providers for dependency/state management.
- Route persistence through repositories.
- Use additive SQLite and Flyway migrations.
- Handle loading, empty, error, and success states.
- Never commit secrets, user databases, or personal files.
