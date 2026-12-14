package com.letnote.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "user_settings")
public class UserSettings {

    @Id
    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "theme_mode", nullable = false, length = 10)
    private String themeMode = "DARK";

    @Column(name = "accent_color", nullable = false, length = 20)
    private String accentColor = "EMERALD";

    @Column(name = "trash_retention_days", nullable = false)
    private int trashRetentionDays = 30;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected UserSettings() {
        // JPA ko no-argument constructor chahiye
    }

    public UserSettings(UUID userId) {
        this.userId = userId;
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
        String themeMode,
        String accentColor,
        int trashRetentionDays
    ) {
        this.themeMode = themeMode;
        this.accentColor = accentColor;
        this.trashRetentionDays = trashRetentionDays;
    }

    public UUID getUserId() {
        return userId;
    }

    public String getThemeMode() {
        return themeMode;
    }

    public String getAccentColor() {
        return accentColor;
    }

    public int getTrashRetentionDays() {
        return trashRetentionDays;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}