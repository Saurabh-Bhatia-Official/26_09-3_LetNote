package com.letnote.dto.note;

import com.letnote.model.NoteVersion;
import java.time.Instant;
import java.util.UUID;

public record NoteVersionResponse(
    UUID id,
    UUID noteId,
    UUID folderId,
    String title,
    String body,
    String noteType,
    boolean pinned,
    boolean favorite,
    boolean archived,
    long sourceVersion,
    Instant createdAt
) {
    public static NoteVersionResponse from(NoteVersion version) {
        return new NoteVersionResponse(
            version.getId(),
            version.getNoteId(),
            version.getFolderId(),
            version.getTitle(),
            version.getBody(),
            version.getNoteType(),
            version.isPinned(),
            version.isFavorite(),
            version.isArchived(),
            version.getSourceVersion(),
            version.getCreatedAt()
        );
    }
}