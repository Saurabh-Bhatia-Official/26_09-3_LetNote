package com.letnote.controller;

import com.letnote.dto.sync.SyncPullResponse;
import com.letnote.dto.sync.SyncPushRequest;
import com.letnote.dto.sync.SyncPushResponse;
import com.letnote.service.SyncService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/sync")
public class SyncController {

    private final SyncService syncService;

    public SyncController(SyncService syncService) {
        this.syncService = syncService;
    }

    @PostMapping("/push")
    public SyncPushResponse push(
        @AuthenticationPrincipal UUID userId,
        @Valid @RequestBody SyncPushRequest request
    ) {
        return syncService.push(userId, request);
    }

    @GetMapping("/pull")
    public SyncPullResponse pull(
        @AuthenticationPrincipal UUID userId,
        @RequestParam(name = "cursor", required = false) Long cursor
    ) {
        return syncService.pull(userId, cursor);
    }
}
