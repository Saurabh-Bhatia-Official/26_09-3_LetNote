package com.letnote.dto.attachment;

import com.letnote.model.Attachment;
import java.time.Instant;
import java.util.UUID;

public record AttachmentResponse(
    UUID id,
    UUID noteId,
    String originalFileName,
    String contentType,
    long sizeBytes,
    Instant createdAt
) {
    public static AttachmentResponse from(Attachment attachment) {
        return new AttachmentResponse(
            attachment.getId(),
            attachment.getNoteId(),
            attachment.getOriginalFileName(),
            attachment.getContentType(),
            attachment.getSizeBytes(),
            attachment.getCreatedAt()
        );
    }
}