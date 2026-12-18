# LetNote Admin and Support Guide

## Support triage
Collect app version, platform, Flutter build identifier, steps to reproduce, expected/actual behavior, and sanitized logs. Never request passwords, JWT tokens, or private note contents.

## Data-loss reports
1. Ask the user to stop repeated destructive actions.
2. Preserve database and attachment files before troubleshooting.
3. Determine whether the issue followed an upgrade, restore, or sync attempt.
4. Reproduce using a copy of the user's data.
5. Do not ask the user to delete their database as a first-line fix.

## API support
Check backend health, active profile, database connectivity, authentication expiry, and authorization scope. Local-only functionality should not be blocked by API downtime.

## Escalation
Escalate suspected data corruption, cross-user data exposure, credential leakage, or failed migrations as security/reliability incidents.
