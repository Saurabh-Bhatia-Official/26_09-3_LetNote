# Security and local authentication

- Login uses a username, not an email address.
- Passwords are not stored as plain text. The app stores a salted PBKDF2-HMAC-SHA256 derived hash.
- Session details are stored using `flutter_secure_storage`.
- The app has no server login, network sync, remote database or cloud account.
- App-level note PIN/encryption features remain separate from account login.

## Limitations
A local account is tied to this app installation and its local database. It is not a cloud identity and cannot be used to sign in on another device. Anyone with filesystem-level access to an unprotected device may still be able to access application data; protect the device and maintain backups.
