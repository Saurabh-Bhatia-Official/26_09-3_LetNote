package com.letnote.dto.note;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.UUID;

public record UpdateNoteRequest(
    @NotBlank @Size(max = 300) String title,
    @NotNull String body,
    @NotBlank @Size(max = 50) String noteType,
    UUID folderId,
    boolean pinned,
    boolean favorite,
    boolean archived
) {}