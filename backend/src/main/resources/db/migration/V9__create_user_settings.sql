CREATE TABLE user_settings (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    theme_mode VARCHAR(10) NOT NULL DEFAULT 'DARK',
    accent_color VARCHAR(20) NOT NULL DEFAULT 'EMERALD',
    trash_retention_days INTEGER NOT NULL DEFAULT 30,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_user_settings_theme_mode
        CHECK (theme_mode IN ('SYSTEM', 'LIGHT', 'DARK')),

    CONSTRAINT chk_user_settings_accent_color
        CHECK (accent_color IN ('EMERALD', 'INDIGO', 'VIOLET', 'AMBER', 'ROSE')),

    CONSTRAINT chk_user_settings_trash_retention_days
        CHECK (trash_retention_days BETWEEN 1 AND 365)
);