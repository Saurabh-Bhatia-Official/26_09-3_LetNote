package com.letnote.dto.sync;

import java.util.UUID;

public record SyncNotePayload(
    UUID folderId,
    String title,
    String body,
    String noteType,
    Boolean pinned,
    Boolean favorite,
    Boolean archived
) {
}