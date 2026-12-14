package com.letnote.repository;

import com.letnote.model.NoteVersion;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NoteVersionRepository
    extends JpaRepository<NoteVersion, UUID> {

    List<NoteVersion> findAllByNoteIdAndUserIdOrderByCreatedAtDesc(
        UUID noteId,
        UUID userId
    );

    Optional<NoteVersion> findByIdAndNoteIdAndUserId(
        UUID id,
        UUID noteId,
        UUID userId
    );
}