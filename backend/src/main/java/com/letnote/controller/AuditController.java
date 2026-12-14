package com.letnote.controller;

import com.letnote.dto.audit.AuditEventResponse;
import com.letnote.service.AuditService;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/audit")
public class AuditController {

    private final AuditService auditService;

    public AuditController(AuditService auditService) {
        this.auditService = auditService;
    }

    @GetMapping("/me")
    public Page<AuditEventResponse> getMyEvents(
        @AuthenticationPrincipal UUID userId,
        @PageableDefault(size = 20) Pageable pageable
    ) {
        return auditService.getForUser(userId, pageable);
    }
}