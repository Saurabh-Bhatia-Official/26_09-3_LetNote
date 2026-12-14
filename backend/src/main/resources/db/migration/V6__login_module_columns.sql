-- V6: complete login module columns on user_accounts.
-- Adds normalized username and last_login_at tracking for PostgreSQL and H2.

ALTER TABLE user_accounts ADD COLUMN username VARCHAR(64);
ALTER TABLE user_accounts ADD COLUMN last_login_at TIMESTAMP WITH TIME ZONE;

CREATE UNIQUE INDEX idx_user_accounts_username ON user_accounts(username);
