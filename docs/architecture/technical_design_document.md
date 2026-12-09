# Technical design — offline edition

## Stack
- Flutter / Dart for the client.
- Riverpod for state management.
- SQLite via `sqflite` and `sqflite_common_ffi` for desktop.
- `flutter_secure_storage` for the local session.
- `crypto` for password hashing.

## Authentication flow
1. Registration validates full name, username and password.
2. A random salt is generated locally.
3. The password is derived using PBKDF2-HMAC-SHA256 (120,000 iterations).
4. Only the hash, salt and iteration count are stored in `local_users`.
5. Login derives the hash again and compares it in constant time.
6. A successful login stores a small session object in secure platform storage.

## Data flow
The UI calls providers, providers call repository contracts, and local repository implementations use SQLite. Changes are committed to the local database directly.
