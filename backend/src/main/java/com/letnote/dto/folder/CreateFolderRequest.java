package com.letnote.dto.folder;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.UUID;

public record CreateFolderRequest(
    @NotBlank @Size(max = 120) String name,
    UUID parentFolderId,
    boolean isGroup,
    int sortOrder
) {}