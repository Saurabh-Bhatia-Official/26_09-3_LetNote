package com.letnote.dto.note;

import com.letnote.model.Note;
import java.time.Instant;
import java.util.UUID;

public record NoteResponse(
    UUID id,
    UUID folderId,
    String title,
    String body,
    String noteType,
    boolean pinned,
    boolean favorite,
    boolean archived,
    Instant createdAt,
    Instant updatedAt,
    long version
) {
    public static NoteResponse from(Note note) {
        return new NoteResponse(
            note.getId(),
            note.getFolderId(),
            note.getTitle(),
            note.getBody(),
            note.getNoteType(),
            note.isPinned(),
            note.isFavorite(),
            note.isArchived(),
            note.getCreatedAt(),
            note.getUpdatedAt(),
            note.getVersion()
        );
    }
}