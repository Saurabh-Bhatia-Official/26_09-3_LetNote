package com.letnote.service;

import com.letnote.audit.AuditEvent;
import com.letnote.dto.audit.AuditEventResponse;
import com.letnote.repository.AuditEventRepository;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuditService {

    private final AuditEventRepository auditEventRepository;

    public AuditService(AuditEventRepository auditEventRepository) {
        this.auditEventRepository = auditEventRepository;
    }

    @Transactional
    public void record(
        UUID userId,
        String eventType,
        String targetType,
        UUID targetId
    ) {
        auditEventRepository.save(
            new AuditEvent(userId, eventType, targetType, targetId)
        );
    }

    @Transactional(readOnly = true)
    public Page<AuditEventResponse> getForUser(
        UUID userId,
        Pageable pageable
    ) {
        return auditEventRepository
            .findAllByUserIdOrderByCreatedAtDesc(userId, pageable)
            .map(AuditEventResponse::from);
    }
}