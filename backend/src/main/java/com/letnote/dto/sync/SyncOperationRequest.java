package com.letnote.dto.sync;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import java.util.Map;
import java.util.UUID;

public record SyncOperationRequest(
    @NotNull UUID operationId,

    @NotBlank
    @Pattern(regexp = "NOTE")
    String entityType,

    @NotNull UUID entityId,

    @NotBlank
    @Pattern(regexp = "CREATE|UPDATE|DELETE")
    String operation,

    @PositiveOrZero Long baseVersion,

    @NotNull
    @Size(max = 30)
    Map<String, Object> payload
) {
}