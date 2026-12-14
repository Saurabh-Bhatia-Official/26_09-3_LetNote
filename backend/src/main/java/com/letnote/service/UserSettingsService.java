package com.letnote.service;

import com.letnote.dto.settings.UpdateUserSettingsRequest;
import com.letnote.dto.settings.UserSettingsResponse;
import com.letnote.model.UserSettings;
import com.letnote.repository.UserSettingsRepository;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UserSettingsService {

    private final UserSettingsRepository userSettingsRepository;
    private final AuditService auditService;

    public UserSettingsService(
        UserSettingsRepository userSettingsRepository,
        AuditService auditService
    ) {
        this.userSettingsRepository = userSettingsRepository;
        this.auditService = auditService;
    }

    @Transactional
    public UserSettingsResponse get(UUID userId) {
        UserSettings settings = userSettingsRepository
            .findById(userId)
            .orElseGet(() ->
                userSettingsRepository.save(new UserSettings(userId))
            );

        return UserSettingsResponse.from(settings);
    }

    @Transactional
    public UserSettingsResponse update(
        UUID userId,
        UpdateUserSettingsRequest request
    ) {
        UserSettings settings = userSettingsRepository
            .findById(userId)
            .orElseGet(() ->
                userSettingsRepository.save(new UserSettings(userId))
            );

        settings.update(
            request.themeMode(),
            request.accentColor(),
            request.trashRetentionDays()
        );

        UserSettingsResponse response = UserSettingsResponse.from(
            userSettingsRepository.save(settings)
        );

        auditService.record(
            userId,
            "SETTINGS_UPDATED",
            "USER_SETTINGS",
            userId
        );

        return response;
    }
}