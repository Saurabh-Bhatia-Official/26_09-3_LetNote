package com.letnote.repository;

import com.letnote.model.Attachment;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AttachmentRepository
    extends JpaRepository<Attachment, UUID> {

    List<Attachment> findAllByNoteIdAndUserIdOrderByCreatedAtDesc(
        UUID noteId,
        UUID userId
    );

    Optional<Attachment> findByIdAndNoteIdAndUserId(
        UUID id,
        UUID noteId,
        UUID userId
    );
}