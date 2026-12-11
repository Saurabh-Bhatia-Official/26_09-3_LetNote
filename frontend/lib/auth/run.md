# Authentication flow

The login and registration screens use `LocalAuthService`, which reads and writes the `local_users` SQLite table. No network service is required. Create the first local account from the registration tab, then sign in with its username and password.
