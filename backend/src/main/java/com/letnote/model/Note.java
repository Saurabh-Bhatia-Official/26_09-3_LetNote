package com.letnote.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "notes")
public class Note {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "folder_id")
    private UUID folderId;

    @Column(nullable = false, length = 300)
    private String title;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String body;

    @Column(name = "note_type", nullable = false, length = 50)
    private String noteType;

    @Column(name = "is_pinned", nullable = false)
    private boolean pinned;

    @Column(name = "is_favorite", nullable = false)
    private boolean favorite;

    @Column(name = "is_archived", nullable = false)
    private boolean archived;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Column(name = "deleted_at")
    private Instant deletedAt;

    @Version
    @Column(name = "entity_version", nullable = false)
    private long version;

    protected Note() {
    }

    public Note(
        UUID userId,
        UUID folderId,
        String title,
        String body,
        String noteType,
        boolean pinned,
        boolean favorite,
        boolean archived
    ) {
        this(
            UUID.randomUUID(),
            userId,
            folderId,
            title,
            body,
            noteType,
            pinned,
            favorite,
            archived
        );
    }

    public Note(
        UUID id,
        UUID userId,
        UUID folderId,
        String title,
        String body,
        String noteType,
        boolean pinned,
        boolean favorite,
        boolean archived
    ) {
        this.id = id;
        this.userId = userId;
        this.folderId = folderId;
        this.title = title;
        this.body = body;
        this.noteType = noteType;
        this.pinned = pinned;
        this.favorite = favorite;
        this.archived = archived;
    }

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        createdAt = now;
        updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = Instant.now();
    }

    public void update(
        UUID folderId,
        String title,
        String body,
        String noteType,
        boolean pinned,
        boolean favorite,
        boolean archived
    ) {
        this.folderId = folderId;
        this.title = title;
        this.body = body;
        this.noteType = noteType;
        this.pinned = pinned;
        this.favorite = favorite;
        this.archived = archived;
    }

    public void softDelete() {
        this.deletedAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public UUID getFolderId() {
        return folderId;
    }

    public String getTitle() {
        return title;
    }

    public String getBody() {
        return body;
    }

    public String getNoteType() {
        return noteType;
    }

    public boolean isPinned() {
        return pinned;
    }

    public boolean isFavorite() {
        return favorite;
    }

    public boolean isArchived() {
        return archived;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public Instant getDeletedAt() {
        return deletedAt;
    }

    public long getVersion() {
        return version;
    }
}