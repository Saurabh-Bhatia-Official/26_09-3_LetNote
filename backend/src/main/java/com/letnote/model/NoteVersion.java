package com.letnote.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "note_versions")
public class NoteVersion {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "note_id", nullable = false)
    private UUID noteId;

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

    @Column(name = "source_version", nullable = false)
    private long sourceVersion;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected NoteVersion() {
    }

    public NoteVersion(Note note) {
        this.noteId = note.getId();
        this.userId = note.getUserId();
        this.folderId = note.getFolderId();
        this.title = note.getTitle();
        this.body = note.getBody();
        this.noteType = note.getNoteType();
        this.pinned = note.isPinned();
        this.favorite = note.isFavorite();
        this.archived = note.isArchived();
        this.sourceVersion = note.getVersion();
    }

    @PrePersist
    void onCreate() {
        if (createdAt == null) {
            createdAt = Instant.now();
        }
    }

    public UUID getId() {
        return id;
    }

    public UUID getNoteId() {
        return noteId;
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

    public long getSourceVersion() {
        return sourceVersion;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}