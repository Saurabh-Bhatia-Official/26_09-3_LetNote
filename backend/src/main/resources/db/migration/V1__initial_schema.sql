CREATE TABLE user_accounts (
 id UUID PRIMARY KEY, email VARCHAR(160) NOT NULL UNIQUE, password_hash VARCHAR(255) NOT NULL,
 display_name VARCHAR(100) NOT NULL, created_at TIMESTAMP WITH TIME ZONE NOT NULL
);
CREATE TABLE sync_resources (
 id UUID PRIMARY KEY, owner_id UUID NOT NULL REFERENCES user_accounts(id) ON DELETE CASCADE,
 resource_type VARCHAR(50) NOT NULL, client_id VARCHAR(100) NOT NULL, payload_json VARCHAR(1000000) NOT NULL,
 revision BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE,
 updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
 CONSTRAINT uq_sync_resource UNIQUE(owner_id,resource_type,client_id)
);
CREATE INDEX idx_sync_owner_type ON sync_resources(owner_id,resource_type);
CREATE INDEX idx_sync_updated ON sync_resources(updated_at);
