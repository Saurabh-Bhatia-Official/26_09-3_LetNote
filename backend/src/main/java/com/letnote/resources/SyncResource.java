package com.letnote.resources;

import jakarta.persistence.*;

import java.time.Instant;
import java.util.UUID;

/**
 * A single client-owned record stored server-side as opaque JSON.
 *
 * <p>
 * Rows are identified by {@code (ownerId, resourceType, clientId)}. Each row
 * carries a per-user monotonic {@code seq} that is allocated on every write, so
 * clients can pull changes with a stable cursor even when multiple rows share
 * the same millisecond timestamp. {@code deleted} is a soft-delete tombstone.
 */
@Entity
@Table(name = "sync_resources", indexes = {
    @Index(name = "idx_sync_owner_type", columnList = "owner_id,resource_type"),
    @Index(name = "idx_sync_owner_seq", columnList = "owner_id,seq"),
    @Index(name = "idx_sync_updated", columnList = "updated_at")
}, uniqueConstraints = @UniqueConstraint(name = "uq_sync_resource", columnNames = { "owner_id", "resource_type",
    "client_id" }))
public class SyncResource {
  @Id
  public UUID id = UUID.randomUUID();

  @Column(name = "owner_id", nullable = false)
  public UUID ownerId;

  @Column(name = "resource_type", nullable = false, length = 50)
  public String resourceType;

  @Column(name = "client_id", nullable = false, length = 100)
  public String clientId;

  @Column(name = "payload_json", nullable = false, length = 1_000_000)
  public String payloadJson;

  @Column(nullable = false)
  public long revision = 1;

  /**
   * Per-user monotonic change sequence. Unique per owner; used as sync cursor.
   */
  @Column(nullable = false)
  public long seq;

  @Column(nullable = false)
  public boolean deleted = false;

  @Column(name = "updated_at", nullable = false)
  public Instant updatedAt = Instant.now();

  protected SyncResource() {
  }

  public SyncResource(UUID owner, String type, String clientId, String json) {
    this.ownerId = owner;
    this.resourceType = type;
    this.clientId = clientId;
    this.payloadJson = json;
  }
}
