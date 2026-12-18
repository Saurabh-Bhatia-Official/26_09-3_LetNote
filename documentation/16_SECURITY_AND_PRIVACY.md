# LetNote Security and Privacy

## Principles
- Local-first data handling.
- Data minimization.
- No hidden upload of notes.
- Clear consent for optional remote features.
- Least-privilege access to files and platform permissions.

## Local application
- Protect local authentication secrets using platform-appropriate secure storage where available.
- Do not treat a client-side PIN as strong encryption unless database/file encryption is actually implemented.
- Keep logs free of note content, passwords, tokens, and sensitive file paths.
- Protect backups because they may contain the full note library.

## Backend
- Use HTTPS in production.
- Hash passwords with a modern password-hashing function.
- Validate JWT signature, issuer/audience as configured, expiry, and authorization.
- Scope every resource operation to the authenticated user.
- Store secrets outside source control.
- Apply dependency and vulnerability updates.

## Privacy disclosures
The final privacy policy must match actual telemetry, analytics, crash reporting, cloud storage, and third-party SDK behavior. Do not publish claims until verified against the release build.
