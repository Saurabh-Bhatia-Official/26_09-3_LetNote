package com.letnote.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "folders")
public class Folder {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "parent_folder_id")
    private UUID parentFolderId;

    @Column(nullable = false, length = 120)
    private String name;

    @Column(name = "is_group", nullable = false)
    private boolean group;

    @Column(name = "sort_order", nullable = false)
    private int sortOrder;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected Folder() {}

    public Folder(
        UUID userId,
        UUID parentFolderId,
        String name,
        boolean group,
        int sortOrder
    ) {
        this.userId = userId;
        this.parentFolderId = parentFolderId;
        this.name = name;
        this.group = group;
        this.sortOrder = sortOrder;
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
        UUID parentFolderId,
        String name,
        boolean group,
        int sortOrder
    ) {
        this.parentFolderId = parentFolderId;
        this.name = name;
        this.group = group;
        this.sortOrder = sortOrder;
    }

    public UUID getId() { return id; }
    public UUID getUserId() { return userId; }
    public UUID getParentFolderId() { return parentFolderId; }
    public String getName() { return name; }
    public boolean isGroup() { return group; }
    public int getSortOrder() { return sortOrder; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}