CREATE TABLE notes (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id),
    folder_id UUID,
    title VARCHAR(300) NOT NULL,
    body TEXT NOT NULL,
    note_type VARCHAR(50) NOT NULL,
    is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
    is_favorite BOOLEAN NOT NULL DEFAULT FALSE,
    is_archived BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    deleted_at TIMESTAMPTZ,
    entity_version BIGINT NOT NULL DEFAULT 0
);

CREATE INDEX idx_notes_user_updated
    ON notes(user_id, updated_at DESC)
    WHERE deleted_at IS NULL;

CREATE INDEX idx_notes_user_folder
    ON notes(user_id, folder_id)
    WHERE deleted_at IS NULL;