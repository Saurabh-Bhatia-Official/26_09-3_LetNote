# 7. Security and RBAC Documentation

## 7.1 Existing security-related code
- `EncryptionService` derives a 256-bit key using a custom PBKDF2-HMAC-SHA256 routine with default 10,000 iterations.
- `encryptText` currently uses AES-CBC with a 16-byte IV and stores salt + IV + ciphertext in Base64.
- `hashPin` derives a value using the same PBKDF2 helper.
- Flutter dependency `flutter_secure_storage` is present.
- Security provider supports app PIN state, note lock/unlock and auto-lock configuration.

## 7.2 Critical review findings
The source implementation is AES-CBC, not AES-GCM. CBC encryption as shown does not add an authentication tag/MAC, so ciphertext integrity is not authenticated. The custom PBKDF2 iteration count is 10,000 and requires a modern security review and upgrade plan. The source should not be described as production-ready AES-256-GCM or Argon2. Verify PIN storage, salt persistence, key lifecycle, secure deletion, platform storage, backup encryption and error handling before release.

## 7.3 Target security controls
- Use TLS 1.2+ (prefer TLS 1.3) for all network traffic.
- Passwords: Argon2id or BCrypt with calibrated work factor; never reversible encryption.
- JWT access tokens short-lived; refresh tokens rotated, hashed at rest and revocable.
- Server-side authorization on every resource; never trust a client-supplied `user_id`.
- Use authenticated encryption such as AES-256-GCM with unique nonce per encryption and versioned key metadata.
- Store device keys using platform secure storage/keystore; avoid deriving high-value encryption keys directly from a short numeric PIN.
- Redact tokens, note content, PINs and secrets from logs.
- Add dependency scanning, secret scanning, audit events, rate limits and security tests.

## 7.4 Proposed RBAC matrix
| Action | Anonymous | User | Admin/support |
|---|---:|---:|---:|
| Register/login | Yes | Yes | Yes |
| Read own notes | No | Yes | No by default |
| Create/update/delete own notes | No | Yes | No by default |
| Manage own devices/sessions | No | Yes | No |
| Manage system configuration | No | No | Yes |
| Access another user's note content | No | No | No by default; break-glass only with explicit policy, approval and audit |

RBAC is a proposed backend capability; no server roles or Spring Security configuration exist in the uploaded source.

## 7.5 Privacy model decision
Choose between server-readable sync (server can process content) and end-to-end encryption (server stores ciphertext). E2EE changes search, recovery, sharing, previews and support workflows. Document recovery-key policy before implementation.
