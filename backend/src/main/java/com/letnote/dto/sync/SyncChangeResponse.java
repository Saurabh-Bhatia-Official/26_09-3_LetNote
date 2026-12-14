package com.letnote.dto.sync;

import com.letnote.sync.SyncChange;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;

public record SyncChangeResponse(
    Long cursor,
    UUID deviceId,
    UUID operationId,
    String entityType,
    UUID entityId,
    String operation,
    Long baseVersion,
    Map<String, Object> payload,
    Instant createdAt
) {
    public static SyncChangeResponse from(SyncChange change) {
        return new SyncChangeResponse(
            change.getId(),
            change.getDeviceId(),
            change.getOperationId(),
            change.getEntityType(),
            change.getEntityId(),
            change.getOperation(),
            change.getBaseVersion(),
            change.getPayload(),
            change.getCreatedAt()
        );
    }
}