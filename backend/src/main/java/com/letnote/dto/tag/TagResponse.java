package com.letnote.dto.tag;

import com.letnote.model.Tag;

import java.time.Instant;
import java.util.UUID;

public class TagResponse {

    private UUID id;
    private String name;
    private String color;
    private Instant createdAt;
    private Instant updatedAt;

    public TagResponse() {
    }

    public TagResponse(
            UUID id,
            String name,
            String color,
            Instant createdAt,
            Instant updatedAt
    ) {
        this.id = id;
        this.name = name;
        this.color = color;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public static TagResponse from(Tag tag) {
        return new TagResponse(
                tag.getId(),
                tag.getName(),
                tag.getColor(),
                tag.getCreatedAt(),
                tag.getUpdatedAt()
        );
    }

    public UUID getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getColor() {
        return color;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}