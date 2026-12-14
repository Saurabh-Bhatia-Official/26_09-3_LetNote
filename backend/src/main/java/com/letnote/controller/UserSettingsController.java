package com.letnote.controller;

import com.letnote.dto.settings.UpdateUserSettingsRequest;
import com.letnote.dto.settings.UserSettingsResponse;
import com.letnote.service.UserSettingsService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/users/me/settings")
public class UserSettingsController {

    private final UserSettingsService userSettingsService;

    public UserSettingsController(
        UserSettingsService userSettingsService
    ) {
        this.userSettingsService = userSettingsService;
    }

    @GetMapping
    public UserSettingsResponse get(
        @AuthenticationPrincipal UUID userId
    ) {
        return userSettingsService.get(userId);
    }

    @PutMapping
    public UserSettingsResponse update(
        @AuthenticationPrincipal UUID userId,
        @Valid @RequestBody UpdateUserSettingsRequest request
    ) {
        return userSettingsService.update(userId, request);
    }
}