package com.letnote.dto.sync;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

public record SyncPushRequest(
    @NotNull UUID deviceId,

    @NotEmpty
    @Size(max = 500)
    List<@Valid SyncOperationRequest> operations
) {
}