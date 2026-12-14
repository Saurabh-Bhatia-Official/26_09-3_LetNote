package com.letnote.dto.audit;

import com.letnote.audit.AuditEvent;
import java.time.Instant;
import java.util.UUID;

public record AuditEventResponse(
    Long id,
    UUID userId,
    String eventType,
    String targetType,
    UUID targetId,
    Instant createdAt
) {
    public static AuditEventResponse from(AuditEvent event) {
        return new AuditEventResponse(
            event.getId(),
            event.getUserId(),
            event.getEventType(),
            event.getTargetType(),
            event.getTargetId(),
            event.getCreatedAt()
        );
    }
}