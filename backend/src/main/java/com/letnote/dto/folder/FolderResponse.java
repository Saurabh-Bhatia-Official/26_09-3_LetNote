package com.letnote.dto.folder;

import com.letnote.model.Folder;
import java.time.Instant;
import java.util.UUID;

public record FolderResponse(
    UUID id,
    UUID parentFolderId,
    String name,
    boolean isGroup,
    int sortOrder,
    Instant createdAt,
    Instant updatedAt
) {
    public static FolderResponse from(Folder folder) {
        return new FolderResponse(
            folder.getId(),
            folder.getParentFolderId(),
            folder.getName(),
            folder.isGroup(),
            folder.getSortOrder(),
            folder.getCreatedAt(),
            folder.getUpdatedAt()
        );
    }
}