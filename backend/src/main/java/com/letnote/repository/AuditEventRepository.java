package com.letnote.repository;

import com.letnote.audit.AuditEvent;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AuditEventRepository
    extends JpaRepository<AuditEvent, Long> {

    Page<AuditEvent> findAllByUserIdOrderByCreatedAtDesc(
        UUID userId,
        Pageable pageable
    );
}