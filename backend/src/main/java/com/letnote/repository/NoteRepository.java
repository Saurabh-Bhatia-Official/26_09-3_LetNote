package com.letnote.repository;

import com.letnote.model.Note;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NoteRepository extends JpaRepository<Note, UUID> {

    Page<Note> findAllByUserIdAndDeletedAtIsNull(
        UUID userId,
        Pageable pageable
    );

    Optional<Note> findByIdAndUserIdAndDeletedAtIsNull(
        UUID id,
        UUID userId
    );
}