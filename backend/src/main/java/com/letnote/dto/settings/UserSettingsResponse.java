package com.letnote.dto.settings;

import com.letnote.model.UserSettings;
import java.time.Instant;

public record UserSettingsResponse(
    String themeMode,
    String accentColor,
    int trashRetentionDays,
    Instant createdAt,
    Instant updatedAt
) {
    public static UserSettingsResponse from(UserSettings settings) {
        return new UserSettingsResponse(
            settings.getThemeMode(),
            settings.getAccentColor(),
            settings.getTrashRetentionDays(),
            settings.getCreatedAt(),
            settings.getUpdatedAt()
        );
    }
}