CREATE TABLE note_versions (
    id UUID PRIMARY KEY,
    note_id UUID NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    folder_id UUID,
    title VARCHAR(300) NOT NULL,
    body TEXT NOT NULL,
    note_type VARCHAR(50) NOT NULL,
    is_pinned BOOLEAN NOT NULL,
    is_favorite BOOLEAN NOT NULL,
    is_archived BOOLEAN NOT NULL,
    source_version BIGINT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL
);

CREATE INDEX idx_note_versions_note_user_created
    ON note_versions (note_id, user_id, created_at DESC);