package com.letnote.dto.settings;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record UpdateUserSettingsRequest(
    @NotBlank
    @Pattern(regexp = "LIGHT|DARK|SYSTEM")
    String themeMode,

    @NotBlank
    @Pattern(regexp = "EMERALD|INDIGO|VIOLET|AMBER|ROSE")
    String accentColor,

    @Min(1)
    @Max(365)
    int trashRetentionDays
) {
}