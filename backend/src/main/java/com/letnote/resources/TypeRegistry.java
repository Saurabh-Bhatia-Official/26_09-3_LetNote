package com.letnote.resources;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;

/**
 * Allowlist of synchronisable resource types, with per-type payload limits.
 *
 * <p>
 * Keeping this in one place means the controller, the client allowlist and
 * the tests cannot drift: an unknown type is a 404 instead of silently creating
 * arbitrary rows.
 *
 * <p>
 * Note: there is deliberately no {@code tasks} entry. {@code /api/v1/tasks} is
 * owned by the structured {@code TaskController}, so a generic mapping for the
 * same path would be shadowed and its deletes would be parsed as task UUIDs.
 * The client mirrors task rows through the {@code sqlite-rows} type instead.
 */
@Component
public class TypeRegistry {
  private static final Set<String> TYPES = Set.of(
      "workspaces",
      "folders",
      "notes",
      "pages",
      "blocks",
      "calendar-events",
      "daily-plans",
      "habits",
      "habit-logs",
      "goals",
      "focus-sessions",
      "tags",
      "note-tags",
      "checklist-items",
      "versions",
      "note-versions",
      "attachments",
      "templates",
      "databases",
      "custom-databases",
      "database-properties",
      "database-views",
      "database-rows",
      "settings",
      "favorites",
      "page-favorites",
      "activity",
      "page-activity",
      "sqlite-rows");

  public Set<String> all() {
    return TYPES;
  }

  public boolean contains(String type) {
    return TYPES.contains(type);
  }

  public void require(String type) {
    if (!TYPES.contains(type)) {
      throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Unknown resource type");
    }
  }

  /**
   * Machine-readable capabilities so clients can feature-detect server support.
   */
  public Map<String, Object> describe() {
    Map<String, Object> capabilities = new LinkedHashMap<>();
    capabilities.put("types", TYPES.stream().sorted().toList());
    capabilities.put("syncProtocol", "seq-cursor-v1");
    capabilities.put("batchPush", true);
    capabilities.put("softDelete", true);
    capabilities.put("maxPayloadBytes", 1_000_000);
    capabilities.put("maxBatchSize", 200);
    return capabilities;
  }
}
