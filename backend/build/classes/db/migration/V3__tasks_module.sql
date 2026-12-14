-- V3: domain tasks table.
-- Stores structured tasks/subtasks alongside the generic sync engine so the
-- server can validate and enforce hierarchy rules per feature.
CREATE TABLE tasks (
  id UUID PRIMARY KEY,
  owner_id UUID NOT NULL REFERENCES user_accounts(id) ON DELETE CASCADE,
  parent_task_id UUID REFERENCES tasks(id) ON DELETE CASCADE,
  title VARCHAR(300) NOT NULL,
  description VARCHAR(4000) NOT NULL DEFAULT '',
  due_date TIMESTAMP WITH TIME ZONE,
  priority INTEGER NOT NULL DEFAULT 1,
  is_done BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at TIMESTAMP WITH TIME ZONE,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL,
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL
);

CREATE INDEX idx_tasks_owner_due ON tasks(owner_id, due_date);
CREATE INDEX idx_tasks_owner_parent ON tasks(owner_id, parent_task_id);
