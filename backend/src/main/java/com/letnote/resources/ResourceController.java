package com.letnote.resources;

import com.fasterxml.jackson.databind.JsonNode;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
public class ResourceController {
  private static final int MAX_BATCH_SIZE = 200;

  private final ResourceService service;
  private final TypeRegistry types;

  public ResourceController(ResourceService service, TypeRegistry types) {
    this.service = service;
    this.types = types;
  }

  public record SaveRequest(
      @NotBlank @Size(max = 100) String clientId,
      @NotNull JsonNode data,
      Long baseRevision) {
  }

  public record BatchSaveRequest(
      @Size(max = MAX_BATCH_SIZE) List<SaveRequest> upserts,
      @Size(max = MAX_BATCH_SIZE) List<String> deletes) {
  }

  @GetMapping("/meta")
  public Map<String, Object> meta() {
    return types.describe();
  }

  @GetMapping("/{type}")
  public List<ResourceService.SaveResult> list(
      @PathVariable String type, Authentication authentication) {
    types.require(type);
    return service.list(owner(authentication), type);
  }

  @PutMapping(value = "/{type}", params = "!batch")
  public ResourceService.SaveResult save(
      @PathVariable String type,
      @Valid @RequestBody SaveRequest body,
      Authentication authentication) {
    requireGenericType(type);
    return service.save(owner(authentication), type,
        new ResourceService.SaveCommand(body.clientId(), body.data(), body.baseRevision()));
  }

  /** Pushes many upserts and deletes for one type in a single round trip. */
  @PostMapping("/{type}/batch")
  public ResourceService.BatchResult batch(
      @PathVariable String type,
      @Valid @RequestBody BatchSaveRequest body,
      Authentication authentication) {
    types.require(type);
    List<ResourceService.SaveCommand> upserts = body.upserts() == null
        ? List.of()
        : body.upserts().stream()
            .map(item -> new ResourceService.SaveCommand(
                item.clientId(), item.data(), item.baseRevision()))
            .toList();
    return service.pushAll(owner(authentication), type,
        new ResourceService.BatchPush(upserts, body.deletes()));
  }

  @DeleteMapping("/{type}/{clientId}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void delete(
      @PathVariable String type,
      @PathVariable String clientId,
      Authentication authentication) {
    // The id is intentionally a String: client ids are opaque (hash keys such as
    // `notes:9f3c...`). Declaring UUID here made every delete fail with a 500
    // type-mismatch before the mapping could be read.
    types.require(type);
    service.delete(owner(authentication), type, clientId);
  }

  /**
   * Incremental change feed. Prefer {@code sinceSeq}; {@code since} (timestamp)
   * remains supported for older clients.
   */
  @GetMapping("/sync/changes")
  public ResourceService.ChangePage changes(
      @RequestParam(required = false) Long sinceSeq,
      @RequestParam(defaultValue = "500") int limit,
      Authentication authentication) {
    return service.changes(owner(authentication), sinceSeq == null ? 0 : sinceSeq, limit);
  }

  /** Cursor-only variant that returns just the current server sequence. */
  @GetMapping("/sync/cursor")
  public Map<String, Object> cursor(Authentication authentication) {
    return Map.of("cursor", service.currentSeq(owner(authentication)));
  }

  /** Full export of the signed-in user's records, for restoring a new device. */
  @GetMapping("/sync/export")
  public List<ResourceService.SaveResult> export(Authentication authentication) {
    return service.exportAll(owner(authentication));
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

  /**
   * Rejects paths owned by a structured controller with 405 rather than letting
   * them fall through as an unknown generic type (404): PUT /api/v1/tasks is a
   * real route only for the task domain, which does not accept it.
   */
  private void requireGenericType(String type) {
    if ("tasks".equals(type)) {
      throw new ResponseStatusException(HttpStatus.METHOD_NOT_ALLOWED);
    }
    types.require(type);
  }
}
