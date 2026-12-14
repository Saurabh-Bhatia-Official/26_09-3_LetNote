package com.letnote.repository;

import com.letnote.model.Note;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface NoteRepository extends JpaRepository<Note, UUID> {

    Page<Note> findAllByUserIdAndDeletedAtIsNull(
        UUID userId,
        Pageable pageable
    );

    Optional<Note> findByIdAndUserIdAndDeletedAtIsNull(
        UUID id,
        UUID userId
    );

    Optional<Note> findByIdAndUserId(UUID id, UUID userId);

    @Query("""
        SELECT n FROM Note n
        WHERE n.userId = :userId
          AND n.deletedAt IS NULL
          AND (
              CAST(:q AS string) IS NULL
              OR LOWER(n.title) LIKE LOWER(CONCAT('%', CAST(:q AS string), '%'))
              OR LOWER(n.body) LIKE LOWER(CONCAT('%', CAST(:q AS string), '%'))
          )
          AND (
              CAST(:noteType AS string) IS NULL
              OR LOWER(n.noteType) = LOWER(CAST(:noteType AS string))
          )
          AND (:folderId IS NULL OR n.folderId = :folderId)
          AND (:pinned IS NULL OR n.pinned = :pinned)
          AND (:favorite IS NULL OR n.favorite = :favorite)
          AND (:archived IS NULL OR n.archived = :archived)
        """)
    Page<Note> searchNotes(
        @Param("userId") UUID userId,
        @Param("q") String q,
        @Param("noteType") String noteType,
        @Param("folderId") UUID folderId,
        @Param("pinned") Boolean pinned,
        @Param("favorite") Boolean favorite,
        @Param("archived") Boolean archived,
        Pageable pageable
    );
}