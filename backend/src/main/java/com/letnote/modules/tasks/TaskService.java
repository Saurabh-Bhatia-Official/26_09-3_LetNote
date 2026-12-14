package com.letnote.modules.tasks;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * Domain logic for tasks and subtasks.
 *
 * <p>
 * Mirrors the offline client's rules so server and device agree: completing a
 * parent completes its children, and a parent is completed only when all of its
 * subtasks are done. Subtasks cannot nest more than one level deep.
 */
@Service
public class TaskService {
  public static final int MIN_PRIORITY = 0;
  public static final int MAX_PRIORITY = 3;
  public static final int MAX_TITLE = 300;
  public static final int MAX_DESCRIPTION = 4000;

  private final TaskRepository tasks;

  public TaskService(TaskRepository tasks) {
    this.tasks = tasks;
  }

  public record TaskView(
      String id, String parentId, String title, String description, Instant dueDate,
      int priority, boolean done, Instant completedAt, Instant createdAt, Instant updatedAt,
      int subtaskCount, int subtaskDoneCount) {
  }

  /**
   * Partial update: null fields are left unchanged; {@code clearDueDate} wins.
   */
  public record TaskPatch(
      String title, String description, Instant dueDate, Boolean clearDueDate,
      Integer priority, Boolean done, String parentId) {
  }

  @Transactional(readOnly = true)
  public List<TaskView> list(UUID owner) {
    List<Task> all = tasks.findByOwnerIdOrderByDoneAscDueDateAscCreatedAtDesc(owner);
    List<TaskView> views = new ArrayList<>(all.size());
    for (Task task : all) {
      if (task.parentTaskId == null) {
        views.add(view(owner, task));
      }
    }
    // Subtasks are not listed at the top level; they appear inside their parent.
    return views;
  }

  @Transactional(readOnly = true)
  public TaskView get(UUID owner, UUID id) {
    return view(owner, require(owner, id));
  }

  @Transactional
  public TaskView create(UUID owner, String title, String description, Instant dueDate,
      Integer priority, UUID parentId) {
    String cleanTitle = requireTitle(title);
    Task task = new Task(owner, cleanTitle);
    task.description = clampDescription(description);
    task.dueDate = dueDate;
    task.priority = validatePriority(priority == null ? 1 : priority);
    if (parentId != null) {
      Task parent = require(owner, parentId);
      if (parent.parentTaskId != null) {
        throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
            "Subtasks cannot themselves have subtasks");
      }
      task.parentTaskId = parent.id;
    }
    return view(owner, tasks.save(task));
  }

  @Transactional
  public TaskView update(UUID owner, UUID id, TaskPatch patch) {
    Task task = require(owner, id);
    if (patch.title() != null) {
      task.title = requireTitle(patch.title());
    }
    if (patch.description() != null) {
      task.description = clampDescription(patch.description());
    }
    if (Boolean.TRUE.equals(patch.clearDueDate())) {
      task.dueDate = null;
    } else if (patch.dueDate() != null) {
      task.dueDate = patch.dueDate();
    }
    if (patch.priority() != null) {
      task.priority = validatePriority(patch.priority());
    }
    if (patch.done() != null) {
      setCompletion(owner, task, patch.done());
    }
    task.updatedAt = Instant.now();
    tasks.save(task);
    return view(owner, task);
  }

  @Transactional
  public void delete(UUID owner, UUID id) {
    Task task = require(owner, id);
    UUID parentId = task.parentTaskId;
    if (parentId == null) {
      // Delete the parent then its direct children (one level only).
      tasks.deleteByOwnerIdAndParentTaskId(owner, id);
    }
    tasks.delete(task);
    if (parentId != null) {
      syncParent(owner, parentId);
    }
  }

  @Transactional
  public TaskView setDone(UUID owner, UUID id, boolean done) {
    Task task = require(owner, id);
    setCompletion(owner, task, done);
    task.updatedAt = Instant.now();
    tasks.save(task);
    return view(owner, task);
  }

  private void setCompletion(UUID owner, Task task, boolean done) {
    task.done = done;
    task.completedAt = done ? Instant.now() : null;
    if (task.parentTaskId == null) {
      for (Task child : tasks.findByOwnerIdAndParentTaskId(owner, task.id)) {
        child.done = done;
        child.completedAt = done ? Instant.now() : null;
        child.updatedAt = Instant.now();
        tasks.save(child);
      }
    } else {
      syncParent(owner, task.parentTaskId);
    }
  }

  private void syncParent(UUID owner, UUID parentId) {
    tasks.findByIdAndOwnerId(parentId, owner).ifPresent(parent -> {
      List<Task> children = tasks.findByOwnerIdAndParentTaskId(owner, parentId);
      boolean allDone = !children.isEmpty() && children.stream().allMatch(child -> child.done);
      parent.done = allDone;
      parent.completedAt = allDone ? Instant.now() : null;
      parent.updatedAt = Instant.now();
      tasks.save(parent);
    });
  }

  private Task require(UUID owner, UUID id) {
    return tasks.findByIdAndOwnerId(id, owner)
        .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Task not found"));
  }

  private TaskView view(UUID owner, Task task) {
    List<Task> children = task.parentTaskId == null
        ? tasks.findByOwnerIdAndParentTaskId(owner, task.id)
        : List.of();
    int doneChildren = (int) children.stream().filter(child -> child.done).count();
    return new TaskView(
        task.id.toString(),
        task.parentTaskId == null ? null : task.parentTaskId.toString(),
        task.title,
        task.description,
        task.dueDate,
        task.priority,
        task.done,
        task.completedAt,
        task.createdAt,
        task.updatedAt,
        children.size(),
        doneChildren);
  }

  private static String requireTitle(String title) {
    if (title == null || title.isBlank()) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Task title is required");
    }
    String trimmed = title.trim();
    if (trimmed.length() > MAX_TITLE) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
          "Task title must be at most " + MAX_TITLE + " characters");
    }
    return trimmed;
  }

  private static String clampDescription(String description) {
    if (description == null)
      return "";
    return description.length() > MAX_DESCRIPTION
        ? description.substring(0, MAX_DESCRIPTION)
        : description;
  }

  private static int validatePriority(int priority) {
    if (priority < MIN_PRIORITY || priority > MAX_PRIORITY) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
          "Priority must be between " + MIN_PRIORITY + " and " + MAX_PRIORITY);
    }
    return priority;
  }
}
