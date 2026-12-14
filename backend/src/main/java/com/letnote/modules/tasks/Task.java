package com.letnote.modules.tasks;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

/**
 * A user's task with optional subtask parent and priority.
 *
 * <p>
 * Every row is owned by exactly one account; no query ever crosses owner
 * boundaries. Completions cascade from parent to child so the hierarchy stays
 * consistent regardless of which client writes it.
 */
@Entity
@Table(name = "tasks", indexes = {
    @Index(name = "idx_tasks_owner_due", columnList = "owner_id,due_date"),
    @Index(name = "idx_tasks_owner_parent", columnList = "owner_id,parent_task_id")
})
public class Task {
  @Id
  @Column(name = "id", nullable = false, updatable = false)
  public UUID id = UUID.randomUUID();

  @Column(name = "owner_id", nullable = false, updatable = false)
  public UUID ownerId;

  @Column(name = "parent_task_id")
  public UUID parentTaskId;

  @Column(nullable = false, length = 300)
  public String title;

  @Column(nullable = false, length = 4000)
  public String description = "";

  @Column(name = "due_date")
  public Instant dueDate;

  /** 0 = low, 1 = medium, 2 = high, 3 = urgent. */
  @Column(nullable = false)
  public int priority = 1;

  @Column(name = "is_done", nullable = false)
  public boolean done = false;

  @Column(name = "completed_at")
  public Instant completedAt;

  @Column(name = "created_at", nullable = false)
  public Instant createdAt = Instant.now();

  @Column(name = "updated_at", nullable = false)
  public Instant updatedAt = Instant.now();

  protected Task() {
  }

  public Task(UUID ownerId, String title) {
    this.ownerId = ownerId;
    this.title = title;
  }
}
