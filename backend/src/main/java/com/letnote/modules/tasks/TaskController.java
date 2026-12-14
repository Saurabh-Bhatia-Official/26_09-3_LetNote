package com.letnote.modules.tasks;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * REST surface for the task domain. Every operation is authenticated and
 * scoped to the caller; the owner id is taken from the verified JWT subject,
 * never from the request body.
 */
@RestController
@RequestMapping("/api/v1/tasks")
public class TaskController {
  private final TaskService service;

  public TaskController(TaskService service) {
    this.service = service;
  }

  public record CreateTaskRequest(
      @NotBlank @Size(max = 300) String title,
      @Size(max = 4000) String description,
      Instant dueDate,
      @Min(0) @Max(3) Integer priority,
      UUID parentId) {
  }

  public record UpdateTaskRequest(
      @Size(max = 300) String title,
      @Size(max = 4000) String description,
      Instant dueDate,
      Boolean clearDueDate,
      @Min(0) @Max(3) Integer priority,
      Boolean done) {
  }

  @GetMapping
  public List<TaskService.TaskView> list(Authentication authentication) {
    return service.list(owner(authentication));
  }

  @GetMapping("/{id}")
  public TaskService.TaskView get(@PathVariable UUID id, Authentication authentication) {
    return service.get(owner(authentication), id);
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public TaskService.TaskView create(
      @Valid @RequestBody CreateTaskRequest body, Authentication authentication) {
    return service.create(owner(authentication), body.title(), body.description(),
        body.dueDate(), body.priority(), body.parentId());
  }

  @PatchMapping("/{id}")
  public TaskService.TaskView update(
      @PathVariable UUID id,
      @Valid @RequestBody UpdateTaskRequest body,
      Authentication authentication) {
    return service.update(owner(authentication), id, new TaskService.TaskPatch(
        body.title(), body.description(), body.dueDate(), body.clearDueDate(),
        body.priority(), body.done(), null));
  }

  /** Convenience endpoint for checkbox toggles. */
  @PatchMapping("/{id}/complete")
  public TaskService.TaskView complete(
      @PathVariable UUID id,
      @RequestParam(defaultValue = "true") boolean done,
      Authentication authentication) {
    return service.setDone(owner(authentication), id, done);
  }

  @DeleteMapping("/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void delete(@PathVariable UUID id, Authentication authentication) {
    service.delete(owner(authentication), id);
  }

  private static UUID owner(Authentication authentication) {
    if (authentication == null) {
      throw new ResponseStatusException(HttpStatus.UNAUTHORIZED);
    }
    try {
      return UUID.fromString(authentication.getName());
    } catch (Exception e) {
      throw new ResponseStatusException(HttpStatus.UNAUTHORIZED);
    }
  }
}
