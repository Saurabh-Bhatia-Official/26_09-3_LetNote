CREATE TABLE folders (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    parent_folder_id UUID REFERENCES folders(id) ON DELETE SET NULL,
    name VARCHAR(120) NOT NULL,
    is_group BOOLEAN NOT NULL DEFAULT FALSE,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    CONSTRAINT chk_folder_not_own_parent
        CHECK (parent_folder_id IS NULL OR parent_folder_id <> id)
);

CREATE INDEX idx_folders_user_parent
    ON folders(user_id, parent_folder_id);

ALTER TABLE notes
    ADD CONSTRAINT fk_notes_folder
    FOREIGN KEY (folder_id)
    REFERENCES folders(id)
    ON DELETE SET NULL;